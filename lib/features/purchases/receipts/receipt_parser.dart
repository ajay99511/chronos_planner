import 'package:flutter/foundation.dart';

import 'package:chronosky/features/purchases/data/purchase_model.dart';
import 'package:chronosky/features/purchases/receipts/retailer_templates.dart';
import 'package:chronosky/features/purchases/data/store_presets.dart';
import 'package:chronosky/domain/calendar_date.dart';

/// One line item found on a receipt or invoice.
@immutable
class ParsedReceiptItem {
  const ParsedReceiptItem({
    required this.name,
    this.quantity = 1,
    this.priceCents,
    this.startDate,
    this.returnBy,
    this.awaitingDelivery = false,
    this.seller,
    this.warranty,
  });

  /// Cleaned item name, trimmed to [PurchaseLimits.maxItemName].
  final String name;

  final int quantity;

  /// Line price in cents, when one was printed next to the item.
  final int? priceCents;

  /// When this item's return window starts, when the receipt says so for
  /// this item specifically — an order page groups items under "Delivered
  /// November 24". Null means the receipt's own date applies.
  final CalendarDate? startDate;

  /// The last day to return this item, when the receipt prints it
  /// ("Eligible through January 31, 2027"). A printed date is a fact, so it
  /// beats any typical window.
  final CalendarDate? returnBy;

  /// Listed under "Arriving" or "Expected": bought but not yet delivered, so
  /// a window that counts from delivery has not started.
  final bool awaitingDelivery;

  /// Who sold it, from "Sold by: …", when that is not the store itself: an
  /// Amazon marketplace seller.
  final String? seller;

  /// A warranty printed for this item ("1 Year Limited Warranty"), or stated
  /// in its name ("… with 2-Year Warranty").
  final PolicyLength? warranty;

  @override
  bool operator ==(Object other) =>
      other is ParsedReceiptItem &&
      other.name == name &&
      other.quantity == quantity &&
      other.priceCents == priceCents &&
      other.startDate == startDate &&
      other.returnBy == returnBy &&
      other.awaitingDelivery == awaitingDelivery &&
      other.seller == seller &&
      other.warranty == warranty;

  @override
  int get hashCode => Object.hash(
        name,
        quantity,
        priceCents,
        startDate,
        returnBy,
        awaitingDelivery,
        seller,
        warranty,
      );

  @override
  String toString() => 'ParsedReceiptItem($name x$quantity, $priceCents'
      '${startDate == null ? '' : ', from $startDate'}'
      '${returnBy == null ? '' : ', return by $returnBy'}'
      '${awaitingDelivery ? ', awaiting delivery' : ''}'
      '${seller == null ? '' : ', sold by $seller'}'
      '${warranty == null ? '' : ', warranty ${warranty!.label}'})';
}

/// What could be read from a receipt. Every field is a suggestion for the
/// review screen, never a saved fact: receipt text is noisy and the user
/// confirms everything before a purchase is created.
@immutable
class ParsedReceipt {
  const ParsedReceipt({
    required this.items,
    this.store,
    this.date,
    this.orderNumber,
    this.returnWindowDays,
    this.returnBy,
    this.warranty,
  });

  /// Recognised retailer, using the same name as its [StorePreset], or null.
  final String? store;

  /// Delivery date when printed with a year, otherwise the order or
  /// transaction date.
  final CalendarDate? date;

  final String? orderNumber;
  final List<ParsedReceiptItem> items;

  /// A return window the receipt states for everything on it ("90 DAY
  /// RETURN POLICY", "Returns accepted within 30 days").
  final int? returnWindowDays;

  /// A last day to return printed for the whole receipt ("Return by
  /// 03/01/2027"), not under any one item.
  final CalendarDate? returnBy;

  /// A warranty stated for the whole receipt, away from any item.
  final PolicyLength? warranty;

  /// The typical window for [store], or null when the store is unknown.
  StorePreset? get preset => store == null ? null : storePresetFor(store!);

  bool get isEmpty =>
      items.isEmpty && store == null && date == null && orderNumber == null;
}

/// Reads a retailer, a date, an order number and line items out of receipt
/// or invoice text — rows rebuilt from OCR of a photo or a scanned PDF, text
/// extracted from a PDF, or an order email or order page pasted in.
///
/// ## How much this can promise
/// Heuristics, deliberately. Receipts have no standard: a Walmart till slip
/// prints `GV MILK 007874235187 F 3.62 N`, an Amazon order page wraps a name
/// over three lines above "Sold by" and the price, and OCR adds its own
/// noise. So the parser recognises the shapes the major US retailers
/// actually print, prefers missing an item over inventing one, and leaves
/// every decision to the review screen.
///
/// ## Structure
/// One engine for the shapes all receipts share, plus a [RetailerTemplate]
/// per retailer for what is specific to it; see `retailer_templates.dart`
/// for how to add one. A blank line in [text] is a paragraph break, which
/// `rowsFromFragments` emits for OCR and an email already has: it is how a
/// wrapped item name is told apart from the line printed above it.
///
/// Dates are read as US month-first, matching the US-only store presets.
///
/// Pure and synchronous, so the rules are unit-tested against real receipt
/// layouts without a device.
/// Which rules [parseReceipt] follows. Bump it with any change to what the
/// parser reads, so findings (plan 0003) can tell an old parser's gaps from
/// a new one's.
const int receiptParserVersion = 2;

ParsedReceipt parseReceipt(String text, {required CalendarDate today}) {
  final lines = _normaliseLines(text);
  final content = [
    for (final line in lines)
      if (line.isNotEmpty) line,
  ];
  final template = detectRetailer(content.join('\n'));
  final date = _detectDate(content, today);
  final reader = _ItemReader(
    lines: lines,
    template: template,
    today: today,
    reference: date ?? today,
  );
  final items = reader.read();
  final policy = reader.receiptPolicy();
  return ParsedReceipt(
    store: template?.store,
    date: date,
    orderNumber: _detectOrderNumber(content, template),
    items: items,
    returnWindowDays: policy.returnWindowDays,
    returnBy: policy.returnBy,
    warranty: policy.warranty,
  );
}

/// Collapses whitespace and runs of blank lines, keeping one empty string
/// wherever a paragraph break was.
List<String> _normaliseLines(String text) {
  final lines = <String>[];
  for (final raw in text.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split(
        '\n',
      )) {
    final line = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (line.isEmpty && (lines.isEmpty || lines.last.isEmpty)) continue;
    lines.add(line);
  }
  if (lines.isNotEmpty && lines.last.isEmpty) lines.removeLast();
  return lines;
}

// ---------------------------------------------------------------------------
// Dates

const Map<String, int> _months = {
  'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'may': 5, 'jun': 6, //
  'jul': 7, 'aug': 8, 'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12,
};

const String _monthName =
    r'(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|'
    r'aug(?:ust)?|sep(?:t(?:ember)?)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)';

final RegExp _monthFirst = RegExp(
  '\\b$_monthName\\.?\\s+(\\d{1,2})(?:st|nd|rd|th)?,?\\s+(\\d{4})\\b',
  caseSensitive: false,
);
final RegExp _dayFirst = RegExp(
  '\\b(\\d{1,2})(?:st|nd|rd|th)?\\s+$_monthName\\.?,?\\s+(\\d{4})\\b',
  caseSensitive: false,
);
final RegExp _isoDate = RegExp(r'\b(\d{4})-(\d{2})-(\d{2})\b');
final RegExp _usNumeric =
    RegExp(r'\b(\d{1,2})[/-](\d{1,2})[/-](\d{2}|\d{4})\b');

/// "November 24" with no year, as order pages print delivery dates.
final RegExp _monthDay = RegExp(
  '\\b$_monthName\\.?\\s+(\\d{1,2})(?:st|nd|rd|th)?\\b(?!,?\\s*\\d)',
  caseSensitive: false,
);

/// Labels in priority order: the return window usually counts from delivery,
/// so a printed delivery date beats the order date.
final List<RegExp> _dateLabels = [
  RegExp(r'\bdelivered\b', caseSensitive: false),
  RegExp(
    r'\border(?:ed)?\b|\bplaced\b|\bpurchased?\b|\btransaction\b|\binvoice date\b',
    caseSensitive: false,
  ),
];

/// "Arriving", "estimated", "expected" and return-by dates are about the
/// future, not when the item was bought or arrived.
final RegExp _futureLabel = RegExp(
  r'arriv|estimated|expected|by\s*$|return (?:by|window)|ships|eligible|'
  r'through|until',
  caseSensitive: false,
);

CalendarDate? _detectDate(List<String> lines, CalendarDate today) {
  for (final label in _dateLabels) {
    for (var i = 0; i < lines.length; i++) {
      if (!label.hasMatch(lines[i]) || _futureLabel.hasMatch(lines[i])) {
        continue;
      }
      // The date is on the labelled line, or on the line after it when an
      // email lays out "Order placed" above "December 1, 2026".
      final date = _fullDate(lines[i], today) ??
          (i + 1 < lines.length && !_futureLabel.hasMatch(lines[i + 1])
              ? _fullDate(lines[i + 1], today)
              : null);
      if (date != null) return date;
    }
  }
  for (final line in lines) {
    if (_futureLabel.hasMatch(line)) continue;
    final date = _fullDate(line, today);
    if (date != null) return date;
  }
  return null;
}

/// Every date with a year in [line], in the order the formats are tried.
Iterable<CalendarDate> _datesIn(String line) sync* {
  for (final m in _monthFirst.allMatches(line)) {
    final date = _exact(
      int.parse(m.group(3)!),
      _monthOf(m.group(1)!),
      int.parse(m.group(2)!),
    );
    if (date != null) yield date;
  }
  for (final m in _dayFirst.allMatches(line)) {
    final date = _exact(
      int.parse(m.group(3)!),
      _monthOf(m.group(2)!),
      int.parse(m.group(1)!),
    );
    if (date != null) yield date;
  }
  for (final m in _isoDate.allMatches(line)) {
    final date = CalendarDate.tryParse(m.group(0)!);
    if (date != null) yield date;
  }
  for (final m in _usNumeric.allMatches(line)) {
    var year = int.parse(m.group(3)!);
    if (year < 100) year += 2000;
    final date = _exact(year, int.parse(m.group(1)!), int.parse(m.group(2)!));
    if (date != null) yield date;
  }
}

/// The first date with a year in [line] that could be a purchase date.
CalendarDate? _fullDate(String line, CalendarDate today) {
  for (final date in _datesIn(line)) {
    if (_plausible(date, today)) return date;
  }
  return null;
}

/// A date in the past, read from [line] with or without a year: a delivery.
///
/// A missing year is the one that puts the date on or just after
/// [reference] (the order date): an order placed December 28th and
/// "Delivered January 3" arrived the following year.
CalendarDate? _pastDate(
  String line,
  CalendarDate reference,
  CalendarDate today,
) {
  final full = _fullDate(line, today);
  if (full != null) return full;
  final m = _monthDay.firstMatch(line);
  if (m == null) return null;
  final month = _monthOf(m.group(1)!);
  final day = int.parse(m.group(2)!);
  var date = _exact(reference.year, month, day);
  if (date == null) return null;
  if (date.isBefore(reference.addDays(-_yearlessSlackDays))) {
    date = _exact(reference.year + 1, month, day);
  }
  if (date != null && date.isAfter(today)) {
    date = _exact(date.year - 1, month, day);
  }
  return date != null && _plausible(date, today) ? date : null;
}

/// A date on or after [start], read from [line] with or without a year: a
/// last day to return. Anything beyond the longest window accepted is a
/// misread, not a deadline.
CalendarDate? _futureDate(String line, CalendarDate start) {
  bool inRange(CalendarDate d) {
    final days = start.daysUntil(d);
    return days >= PurchaseLimits.minReturnWindowDays &&
        days <= PurchaseLimits.maxReturnWindowDays;
  }

  for (final date in _datesIn(line)) {
    if (inRange(date)) return date;
  }
  final m = _monthDay.firstMatch(line);
  if (m == null) return null;
  final month = _monthOf(m.group(1)!);
  final day = int.parse(m.group(2)!);
  var date = _exact(start.year, month, day);
  if (date != null && !date.isAfter(start)) {
    date = _exact(start.year + 1, month, day);
  }
  return date != null && inRange(date) ? date : null;
}

/// How far before the order date a yearless date may fall and still be read
/// in the order's year: a receipt's own dates do not precede the order.
const int _yearlessSlackDays = 7;

int _monthOf(String name) => _months[name.substring(0, 3).toLowerCase()]!;

/// The date, or null when it does not exist (Feb 30th, month 13).
CalendarDate? _exact(int year, int month, int day) {
  if (month < 1 || month > 12 || day < 1 || day > 31) return null;
  final date = CalendarDate(year, month, day);
  return date.month == month && date.day == day ? date : null;
}

/// Not in the future, and no older than the longest warranty accepted.
bool _plausible(CalendarDate date, CalendarDate today) =>
    date.compareTo(today) <= 0 &&
    date.compareTo(CalendarDate(today.year - 20, today.month, today.day)) >= 0;

// ---------------------------------------------------------------------------
// Order number

final RegExp _labelledOrder = RegExp(
  r'\border\s*(?:#|no\.?|number|id)\s*[:#.]?\s*#?\s*([A-Z0-9][A-Z0-9-]{4,})',
  caseSensitive: false,
);

String? _detectOrderNumber(List<String> lines, RetailerTemplate? template) {
  final own = template?.orderNumber;
  if (own != null) {
    for (final line in lines) {
      final match = own.firstMatch(line);
      if (match != null) return match.group(1);
    }
  }
  for (final line in lines) {
    final match = _labelledOrder.firstMatch(line);
    // Must contain a digit: "Order Number: Pending" is not a number.
    if (match != null && match.group(1)!.contains(RegExp(r'\d'))) {
      return match.group(1);
    }
  }
  return null;
}

// ---------------------------------------------------------------------------
// Items: the shapes every retailer shares

/// A price at the end of a line, optionally followed by the tax flag a till
/// prints (`N`, `T`, `X`, `F`, `NF`, `A`…).
final RegExp _trailingPrice = RegExp(
  r'^(.*?)[\s:]+(-?)\$?\s?(\d{1,3}(?:,\d{3})*|\d+)\.(\d{2})(?:\s+[A-Z]{1,2})?$',
);

/// A line that is nothing but a price: the email and order-page layout,
/// where the price sits on its own line under the item.
final RegExp _priceOnly = RegExp(
  r'^(?:price:?\s*)?\$\s?(\d{1,3}(?:,\d{3})*|\d+)\.(\d{2})$',
  caseSensitive: false,
);

/// Lines that carry a price but are not an item.
final RegExp _notAnItem = RegExp(
  r'sub-?\s?total|\btotal\b|\btax\b|\bvat\b|shipping|delivery|handling|'
  r'discount|savings|\bsaved?\b|coupon|promo|rebate|\bchange\b|\bcash\b|'
  r'\bvisa\b|mastercard|\bamex\b|american express|\bdebit\b|\bcredit\b|'
  r'balance|\btip\b|payment|\bpaid\b|refund|gift ?card|tender|\bauth\b|'
  r'\bfee\b|deposit|reward|points|before tax|estimated|grand|amount|'
  r'^items?\s*(?:\(\d+\))?\s*:|\bqty\b|quantity|\bea\b\s*@|@\s*\$?\d|'
  r'^\d+\s*(?:items?|pcs?)\b|order\s*(?:#|no|number)|invoice',
  caseSensitive: false,
);

/// Lines between an item name and its price that describe the item.
final RegExp _detailLine = RegExp(
  r'^(?:qty|quantity|sold by|sold and shipped by|ships? from|fulfilled by|'
  r'seller|condition|colou?r|size|style|item\s*(?:#|number)|sku|model|'
  r'gift|price|each|unit price|\$|\d+\s*@)',
  caseSensitive: false,
);

/// Delivery chatter every carrier prints: never part of an item name.
final RegExp _deliveryNoise = RegExp(
  r'package was|your package|left (?:near|in|at|with)|parcel locker|'
  r'front door|mailbox|signed for|handed directly|previously expected|'
  r'sorry for the delay|out for delivery|track(?:ing)? (?:package|number)',
  caseSensitive: false,
);

/// A heading saying when the items under it arrived.
final RegExp _deliveredHeading =
    RegExp(r'^(?:delivered|arrived)\b', caseSensitive: false);

/// A heading for items bought but not yet delivered.
final RegExp _pendingHeading = RegExp(
  r'^(?:now\s+)?(?:arriving|expected|estimated delivery|delivery estimate|'
  r'on the way|out for delivery|shipped|not yet shipped|preparing (?:for )?'
  r'shipment|in transit)\b',
  caseSensitive: false,
);

/// A heading for items no longer held: nothing to track.
final RegExp _closedHeading = RegExp(
  r'^(?:return(?:ed)?\s+(?:complete|received)|refund(?:ed|\s+issued)|'
  r'cancell?ed)\b',
  caseSensitive: false,
);

/// A printed last day to return: "Return or replace items: Eligible through
/// January 31, 2027", "Return by 01/12/2027", "Returnable until Dec 30".
final RegExp _returnBy = RegExp(
  r'\b(?:return|eligible|refund)\w*\b.*?\b(?:through|by|until|till|before|'
  r'closes(?:\s+on)?)\b',
  caseSensitive: false,
);

final RegExp _quantityLine =
    RegExp(r'^(?:qty|quantity)\s*[:.]?\s*(\d{1,3})\b', caseSensitive: false);
final RegExp _ofPrefix =
    RegExp(r'^(\d{1,3})\s*(?:of:|x\b|×)\s*', caseSensitive: false);

/// A line ending a sentence is prose, not the first line of a wrapped name.
final RegExp _sentenceEnd = RegExp(r'[.!?:]$');

/// Most lines an item name wraps over: three on an Amazon order page.
const int _maxNameLines = 3;

/// How far above a bare price the reader looks for its item.
const int _maxLookBack = 10;

/// The section of an order page an item sits in.
class _Section {
  const _Section({this.date, this.pending = false, this.closed = false});

  final CalendarDate? date;
  final bool pending;
  final bool closed;
}

class _ItemReader {
  _ItemReader({
    required this.lines,
    required this.template,
    required this.today,
    required this.reference,
  });

  final List<String> lines;
  final RetailerTemplate? template;
  final CalendarDate today;

  /// The receipt's own date, which a yearless date is read against.
  final CalendarDate reference;

  /// Lines read as part of an item (its name, details and price), so a
  /// receipt-wide policy is only looked for in the lines left over.
  final Set<int> _used = {};

  bool _isNoise(String line) =>
      _deliveryNoise.hasMatch(line) ||
      (template?.noise.any((p) => p.hasMatch(line)) ?? false);

  bool _isDetail(String line) =>
      _detailLine.hasMatch(line) ||
      _isWarrantyLine(line) ||
      (template?.details.any((p) => p.hasMatch(line)) ?? false);

  _Section? _heading(String line) {
    if (_closedHeading.hasMatch(line)) return const _Section(closed: true);
    if (_pendingHeading.hasMatch(line)) return const _Section(pending: true);
    if (_deliveredHeading.hasMatch(line)) {
      return _Section(date: _pastDate(line, reference, today));
    }
    return null;
  }

  CalendarDate? _returnDate(String line, CalendarDate start) =>
      _returnBy.hasMatch(line) ? _futureDate(line, start) : null;

  /// The seller named on a "Sold by" line, or null when there is none or
  /// it is the store itself ("Sold by: Amazon.com Services LLC").
  String? _sellerIn(String line) {
    final m = _soldBy.firstMatch(line);
    if (m == null) return null;
    final seller = m.group(1)!.trim();
    final store = template?.store.toLowerCase();
    if (seller.isEmpty ||
        (store != null && seller.toLowerCase().contains(store))) {
      return null;
    }
    return seller.length > PurchaseLimits.maxSeller
        ? seller.substring(0, PurchaseLimits.maxSeller).trimRight()
        : seller;
  }

  List<ParsedReceiptItem> read() {
    final items = <ParsedReceiptItem>[];
    var section = const _Section();

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (line.isEmpty) continue;

      final heading = _heading(line);
      if (heading != null) {
        section = heading;
        continue;
      }

      ParsedReceiptItem? item;
      final priceOnly = _priceOnly.firstMatch(line);
      final detailPrice = priceOnly == null ? _detailWithPrice(line) : null;
      if (priceOnly != null) {
        item = _blockAbove(
          i,
          _cents(priceOnly.group(1)!, priceOnly.group(2)!),
          section,
        );
      } else if (detailPrice != null) {
        // "Sold by: X Return or replace items: Eligible through … $9.99":
        // a PDF text layer that merged an item's details with its price.
        // The name is above, as for a bare price; this line is a detail.
        item = _blockAbove(
          i,
          _cents(detailPrice.group(3)!, detailPrice.group(4)!),
          section,
          inlineDetail: line,
        );
      } else {
        item = _singleLine(i, section);
      }
      if (item != null && !section.closed) items.add(item);
    }
    return _merge(items);
  }

  /// A return window, return date or warranty stated for the whole receipt:
  /// on a line that is not part of any item. Call after [read].
  ({int? returnWindowDays, CalendarDate? returnBy, PolicyLength? warranty})
      receiptPolicy() {
    int? window;
    CalendarDate? returnBy;
    PolicyLength? warranty;
    for (var i = 0; i < lines.length; i++) {
      if (_used.contains(i)) continue;
      final line = lines[i];
      if (line.isEmpty) continue;
      window ??= _statedWindow(line);
      returnBy ??= _returnDate(line, reference);
      warranty ??= _warrantyIn(line);
    }
    return (returnWindowDays: window, returnBy: returnBy, warranty: warranty);
  }

  /// [line] when it is an item's detail ("Sold by", a return date) with the
  /// item's price at its end, as the price match; otherwise null.
  RegExpMatch? _detailWithPrice(String line) {
    if (!(_isDetail(line) || _returnBy.hasMatch(line))) return null;
    final priced = _trailingPrice.firstMatch(line);
    if (priced == null || priced.group(2)!.isNotEmpty) return null;
    return priced;
  }

  /// A name, details and price on one line: a till slip or an invoice row.
  ParsedReceiptItem? _singleLine(int at, _Section section) {
    final line = lines[at];
    final priced = _trailingPrice.firstMatch(line);
    // A negative amount is a discount or a refund, never a thing bought.
    if (priced == null ||
        priced.group(2)!.isNotEmpty ||
        _notAnItem.hasMatch(line) ||
        _isNoise(line)) {
      return null;
    }
    var quantity = 1;
    var raw = priced.group(1)!;
    final of = _ofPrefix.firstMatch(raw);
    if (of != null) {
      quantity = int.parse(of.group(1)!);
      raw = raw.substring(of.end);
    }
    final name = _cleanName(raw);
    if (name == null) return null;
    _used.add(at);
    final below = _below(at, section);
    return ParsedReceiptItem(
      name: name,
      quantity: below.quantity ?? quantity,
      priceCents: _cents(priced.group(3)!, priced.group(4)!),
      startDate: section.date,
      returnBy: below.returnBy,
      awaitingDelivery: section.pending,
      seller: below.seller,
      warranty: below.warranty ?? _warrantyIn(raw),
    );
  }

  /// Looks back from a bare price for the item it belongs to: up through
  /// details (quantity, seller, a return date, a warranty) to the name,
  /// which may wrap over several lines, and stops at anything that is not
  /// part of it.
  ParsedReceiptItem? _blockAbove(
    int priceAt,
    int cents,
    _Section section, {
    String? inlineDetail,
  }) {
    final names = <String>[];
    final block = <int>[priceAt];
    var quantity = 1;
    String? returnLine =
        inlineDetail != null && _returnBy.hasMatch(inlineDetail)
            ? inlineDetail
            : null;
    String? seller = inlineDetail == null ? null : _sellerIn(inlineDetail);
    PolicyLength? warranty;
    // The summary label the block stopped at, when it is cut off mid-phrase.
    String? openLabel;

    for (var j = priceAt - 1; j >= 0 && j >= priceAt - _maxLookBack; j--) {
      final line = lines[j];
      if (line.isEmpty) {
        // A gap between the name and its details is layout; a gap above the
        // name is the end of the item.
        if (names.isNotEmpty) break;
        continue;
      }
      if (_heading(line) != null || _isNoise(line)) break;
      final qty = _quantityLine.firstMatch(line);
      final isReturn = _returnBy.hasMatch(line);
      if (qty != null || isReturn || _isDetail(line)) {
        // Details sit between a name and its price, never above the name.
        if (names.isNotEmpty) break;
        block.add(j);
        if (qty != null) quantity = int.parse(qty.group(1)!);
        if (isReturn) returnLine = line;
        seller ??= _sellerIn(line);
        warranty ??= _isWarrantyLine(line) ? _warrantyIn(line) : null;
        continue;
      }
      if (_notAnItem.hasMatch(line) &&
          !_trailingPrice.hasMatch(line) &&
          !_priceOnly.hasMatch(line)) {
        openLabel = line;
        break;
      }
      if (_notAnItem.hasMatch(line) ||
          _trailingPrice.hasMatch(line) ||
          _priceOnly.hasMatch(line) ||
          _fullDate(line, today) != null) {
        break;
      }
      if (names.isNotEmpty && _sentenceEnd.hasMatch(line)) break;
      names.insert(0, line);
      block.add(j);
      if (names.length == _maxNameLines) break;
    }
    if (names.isEmpty) return null;
    // "Estimated tax to be" / "collected:" / "$5.02": a summary label that
    // wrapped, whose last words sit where a name would. A label ends in a
    // colon; an item name does not. And a label line with no amount of its
    // own is cut off mid-phrase, so the lines under it finish it.
    if (names.last.endsWith(':') ||
        (openLabel != null && !openLabel.endsWith(':') && names.length == 1)) {
      return null;
    }

    var raw = _joinWrapped(names);
    final of = _ofPrefix.firstMatch(raw);
    if (of != null) {
      quantity = int.parse(of.group(1)!);
      raw = raw.substring(of.end);
    }
    final name = _cleanName(raw);
    if (name == null) return null;

    _used.addAll(block);
    final start = section.date ?? reference;
    final below = _below(priceAt, section);
    return ParsedReceiptItem(
      name: name,
      quantity: below.quantity ?? quantity,
      priceCents: cents,
      startDate: section.date,
      returnBy: (returnLine == null ? null : _returnDate(returnLine, start)) ??
          below.returnBy,
      awaitingDelivery: section.pending,
      seller: seller ?? below.seller,
      warranty: warranty ?? below.warranty ?? _warrantyIn(raw),
    );
  }

  /// A quantity, return date, seller or warranty printed just under an
  /// item's price.
  ({
    int? quantity,
    CalendarDate? returnBy,
    String? seller,
    PolicyLength? warranty,
  }) _below(int at, _Section section) {
    int? quantity;
    CalendarDate? returnBy;
    String? seller;
    PolicyLength? warranty;
    for (var j = at + 1; j < lines.length && j <= at + 2; j++) {
      final line = lines[j];
      if (line.isEmpty) break;
      final qty = _quantityLine.firstMatch(line);
      if (qty != null) {
        quantity ??= int.parse(qty.group(1)!);
        _used.add(j);
        continue;
      }
      final returnDate = _returnDate(line, section.date ?? reference);
      if (returnDate != null) {
        returnBy ??= returnDate;
        _used.add(j);
        continue;
      }
      if (!_isDetail(line)) break;
      _used.add(j);
      seller ??= _sellerIn(line);
      if (_isWarrantyLine(line)) warranty ??= _warrantyIn(line);
    }
    return (
      quantity: quantity,
      returnBy: returnBy,
      seller: seller,
      warranty: warranty,
    );
  }
}

// ---------------------------------------------------------------------------
// Policies printed on a receipt

/// "Sold by: X" or "Sold and shipped by X", up to whatever a PDF text layer
/// merged after it (a return line, a price).
final RegExp _soldBy = RegExp(
  r'^(?:sold(?:\s+and\s+shipped)?\s+by)\s*:?\s*(.+?)'
  r'(?:\s+(?:return or replace|eligible|returnable)\b.*|\s+\$\s?\d.*)?$',
  caseSensitive: false,
);

const String _countWord =
    r'one|two|three|four|five|six|seven|eight|nine|ten|twelve|fifteen|'
    r'eighteen|twenty|thirty|sixty|ninety';

const Map<String, int> _countWords = {
  'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5, 'six': 6, //
  'seven': 7, 'eight': 8, 'nine': 9, 'ten': 10, 'twelve': 12,
  'fifteen': 15, 'eighteen': 18, 'twenty': 20, 'thirty': 30, 'sixty': 60,
  'ninety': 90,
};

const String _length =
    '(\\d{1,4}|$_countWord)[\\s-]*(days?|months?|mos?\\.?|years?|yrs?\\.?)';

/// "1 Year Limited Warranty", "90-day manufacturer warranty", "3 YR
/// PROTECTION PLAN".
final RegExp _lengthThenWarranty = RegExp(
  '\\b$_length[\\s-]+'
  r"(?:(?:limited|manufacturer'?s?|mfr\.?|extended|full|parts|and|&|labou?r)"
  r'\s+)*(?:warranty|guarantee|protection(?:\s+plan)?)\b',
  caseSensitive: false,
);

/// "Warranty: 90 days", "Warranty period 2 years".
final RegExp _warrantyThenLength = RegExp(
  '\\b(?:warranty|guarantee)(?:\\s+period)?\\s*[:\\-]?\\s*$_length\\b',
  caseSensitive: false,
);

/// A warranty stated in [text] with a length that can be tracked, or null.
/// "Lifetime warranty" has no length, and more than twenty years is a
/// misread; both are null.
PolicyLength? _warrantyIn(String text) {
  for (final pattern in [_lengthThenWarranty, _warrantyThenLength]) {
    final m = pattern.firstMatch(text);
    if (m == null) continue;
    final raw = m.group(1)!.toLowerCase();
    final amount = int.tryParse(raw) ?? _countWords[raw];
    final word = m.group(2)!.toLowerCase();
    final unit = word.startsWith('d')
        ? DurationUnit.day
        : word.startsWith('y')
            ? DurationUnit.year
            : DurationUnit.month;
    if (amount == null) continue;
    final length = PolicyLength(amount, unit);
    if (length.isValidWarranty) return length;
  }
  return null;
}

/// A line that is a warranty statement and nothing else, so it is an item's
/// detail rather than part of its name.
bool _isWarrantyLine(String line) {
  for (final pattern in [_lengthThenWarranty, _warrantyThenLength]) {
    final m = pattern.firstMatch(line);
    if (m == null) continue;
    final rest = line.replaceRange(m.start, m.end, '');
    if (RegExp('[A-Za-z]').allMatches(rest).length <= 3) return true;
  }
  return false;
}

/// "90 DAY RETURN POLICY", "within 30 days", "14 days to return", "Return
/// window: 45 days".
final List<RegExp> _windowStatements = [
  RegExp(
    r'\b(\d{1,3})[\s-]*days?\s+(?:return|refund|exchange)',
    caseSensitive: false,
  ),
  RegExp(
    r'\b(?:return|refund|exchange)\w*\b.*?\bwithin\s+(\d{1,3})\s+days?\b',
    caseSensitive: false,
  ),
  RegExp(
    r'\b(\d{1,3})\s+days?\s+to\s+(?:return|refund|exchange)',
    caseSensitive: false,
  ),
  RegExp(
    r'\breturn\s+(?:window|period)\s*[:\-]?\s*(\d{1,3})\s+days?\b',
    caseSensitive: false,
  ),
];

/// The return window, in days, that [line] states for the receipt, or null.
int? _statedWindow(String line) {
  for (final pattern in _windowStatements) {
    final m = pattern.firstMatch(line);
    if (m == null) continue;
    final days = int.parse(m.group(1)!);
    if (days >= PurchaseLimits.minReturnWindowDays &&
        days <= PurchaseLimits.maxReturnWindowDays) {
      return days;
    }
  }
  return null;
}

/// The lines of a wrapped name as one: "Button-" then "Type" is
/// "Button-Type", not "Button- Type".
String _joinWrapped(List<String> lines) {
  final out = StringBuffer(lines.first);
  for (final line in lines.skip(1)) {
    final prev = out.toString();
    final hyphenated = RegExp(r'[A-Za-z]-$').hasMatch(prev) &&
        RegExp('^[A-Za-z]').hasMatch(line);
    out.write(hyphenated ? line : ' $line');
  }
  return out.toString();
}

/// Codes printed beside an item: UPCs, Target's DPCI, Costco's item number,
/// Best Buy SKUs. They identify the product to the till, not to a person.
final RegExp _codes = RegExp(
  r'\b\d{3}-\d{2}-\d{4}\b|\b\d{6,14}\b|\bsku\s*[:#]?\s*\d+\b',
  caseSensitive: false,
);

/// Till flags printed between an item and its price: tax codes and benefit
/// eligibility (Walmart's `F`, Target's `NF`, Costco's `A`/`E`).
final RegExp _tillFlags = RegExp(r'(?:\s+(?:NF|NT|TF|FN|N|T|X|F|A|E))+$');

String? _cleanName(String raw) {
  // On a till slip everything after a product code is till metadata, and
  // everything before it is the name — unless the code comes first, as on
  // Target and Costco slips, in which case the name follows it.
  var text = raw;
  final code = _codes.firstMatch(raw);
  if (code != null) {
    final before = raw.substring(0, code.start);
    text = RegExp('[A-Za-z]').allMatches(before).length >= 3
        ? before
        : raw.substring(code.end).replaceFirst(_tillFlags, '');
  }
  var name = text
      .replaceAll(_codes, ' ')
      .replaceAll(RegExp(r'[\s*#:|,]+$'), '')
      .replaceAll(RegExp(r'^[\s*#:|\-]+'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  // A name must read as words: at least three letters in total, and not
  // mostly digits and punctuation.
  final letters = RegExp('[A-Za-z]').allMatches(name).length;
  if (letters < 3 || letters < name.length / 3) return null;
  if (name.length > PurchaseLimits.maxItemName) {
    name = name.substring(0, PurchaseLimits.maxItemName).trimRight();
  }
  return name;
}

int _cents(String whole, String fraction) =>
    int.parse(whole.replaceAll(',', '')) * 100 + int.parse(fraction);

/// Folds repeats of the same item into one with a summed quantity: a till
/// prints each scan on its own line, and three identical purchases are
/// noise on the review screen.
List<ParsedReceiptItem> _merge(List<ParsedReceiptItem> items) {
  final merged = <String, ParsedReceiptItem>{};
  for (final item in items) {
    final key = item.name.toLowerCase();
    final seen = merged[key];
    merged[key] = seen == null
        ? item
        : ParsedReceiptItem(
            name: seen.name,
            quantity: seen.quantity + item.quantity,
            priceCents: seen.priceCents,
            startDate: seen.startDate,
            returnBy: seen.returnBy,
            awaitingDelivery: seen.awaitingDelivery,
            seller: seen.seller,
            warranty: seen.warranty,
          );
  }
  return merged.values.toList();
}
