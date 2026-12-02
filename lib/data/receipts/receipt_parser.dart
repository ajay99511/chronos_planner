import 'package:flutter/foundation.dart';

import 'package:chronosky/data/models/purchase_model.dart';
import 'package:chronosky/data/seeds/store_presets.dart';
import 'package:chronosky/domain/calendar_date.dart';

/// One line item found on a receipt or invoice.
@immutable
class ParsedReceiptItem {
  const ParsedReceiptItem({
    required this.name,
    this.quantity = 1,
    this.priceCents,
  });

  /// Cleaned item name, trimmed to [PurchaseLimits.maxItemName].
  final String name;

  final int quantity;

  /// Line price in cents, when one was printed next to the item.
  final int? priceCents;

  @override
  bool operator ==(Object other) =>
      other is ParsedReceiptItem &&
      other.name == name &&
      other.quantity == quantity &&
      other.priceCents == priceCents;

  @override
  int get hashCode => Object.hash(name, quantity, priceCents);

  @override
  String toString() => 'ParsedReceiptItem($name x$quantity, $priceCents)';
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
  });

  /// Recognised retailer, using the same name as its [StorePreset], or null.
  final String? store;

  /// Delivery date when printed, otherwise the order or transaction date.
  final CalendarDate? date;

  final String? orderNumber;
  final List<ParsedReceiptItem> items;

  /// The typical window for [store], or null when the store is unknown.
  StorePreset? get preset => store == null ? null : storePresetFor(store!);

  bool get isEmpty =>
      items.isEmpty && store == null && date == null && orderNumber == null;
}

/// Reads a retailer, a date, an order number and line items out of receipt
/// or invoice text — from OCR of a photo, text extracted from a PDF, or an
/// order-confirmation email pasted in.
///
/// ## How much this can promise
/// Heuristics, deliberately. Receipts have no standard: a Walmart till slip
/// prints `GV MILK 007874235187 F 3.62 N`, an Amazon email puts the name, the
/// quantity and the price on three separate lines, and OCR adds its own noise.
/// So the parser is tuned to recognise the shapes that the major US
/// retailers actually print, to prefer missing an item over inventing one,
/// and to leave every decision to the review screen.
///
/// Dates are read as US month-first, matching the US-only store presets.
///
/// Pure and synchronous, so the rules are unit-tested against real receipt
/// layouts without a device.
ParsedReceipt parseReceipt(String text, {required CalendarDate today}) {
  final lines = _normaliseLines(text);
  return ParsedReceipt(
    store: _detectStore(lines),
    date: _detectDate(lines, today),
    orderNumber: _detectOrderNumber(lines),
    items: _detectItems(lines),
  );
}

List<String> _normaliseLines(String text) => [
      for (final raw in text.replaceAll('\r', '\n').split('\n'))
        if (raw.replaceAll(RegExp(r'\s+'), ' ').trim() case final line
            when line.isNotEmpty)
          line,
    ];

// ---------------------------------------------------------------------------
// Store

/// Signatures per preset store, most specific first. Each pattern must be
/// distinctive enough not to fire on ordinary prose: "target" alone appears
/// in plenty of sentences, "target.com" does not.
final List<(String, RegExp)> _storeSignatures = [
  (
    'Amazon',
    RegExp(r'amazon\.|\bamazon\b|\b\d{3}-\d{7}-\d{7}\b', caseSensitive: false)
  ),
  (
    'Walmart',
    RegExp(r'walmart|wal-mart|save money\. ?live better', caseSensitive: false)
  ),
  ('Costco', RegExp(r'costco', caseSensitive: false)),
  ('Best Buy', RegExp(r'best ?buy', caseSensitive: false)),
  ('Home Depot', RegExp(r'home ?depot', caseSensitive: false)),
  ("Lowe's", RegExp(r"\blowe'?s\b|lowes\.com", caseSensitive: false)),
  ('Apple', RegExp(r'apple\.com|\bapple store\b', caseSensitive: false)),
  (
    'Target',
    RegExp(
      r'target\.com|^target$|expect more\. ?pay less|target circle',
      caseSensitive: false,
      multiLine: true,
    ),
  ),
];

String? _detectStore(List<String> lines) {
  final text = lines.join('\n');
  // Earliest match wins: the retailer's own name is near the top of a
  // receipt or email, while a later mention ("sold by Amazon", a product
  // called "Apple Watch band") is more likely to be incidental.
  String? best;
  var bestAt = text.length + 1;
  for (final (store, pattern) in _storeSignatures) {
    final match = pattern.firstMatch(text);
    if (match != null && match.start < bestAt) {
      best = store;
      bestAt = match.start;
    }
  }
  return best;
}

// ---------------------------------------------------------------------------
// Date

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

/// Labels in priority order: the return window usually counts from delivery,
/// so a printed delivery date beats the order date.
final List<RegExp> _dateLabels = [
  RegExp(r'\bdelivered\b', caseSensitive: false),
  RegExp(
    r'\border(?:ed)?\b|\bplaced\b|\bpurchased?\b|\btransaction\b|\binvoice date\b',
    caseSensitive: false,
  ),
];

/// "Arriving", "estimated" and "expected" dates are promises about the
/// future, not when the item arrived.
final RegExp _futureLabel = RegExp(
  r'arriv|estimated|expected|by\s*$|return (?:by|window)|ships',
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
      final date = _firstDate(lines[i], today) ??
          (i + 1 < lines.length && !_futureLabel.hasMatch(lines[i + 1])
              ? _firstDate(lines[i + 1], today)
              : null);
      if (date != null) return date;
    }
  }
  for (final line in lines) {
    if (_futureLabel.hasMatch(line)) continue;
    final date = _firstDate(line, today);
    if (date != null) return date;
  }
  return null;
}

CalendarDate? _firstDate(String line, CalendarDate today) {
  final candidates = <CalendarDate?>[];
  for (final m in _monthFirst.allMatches(line)) {
    candidates.add(
      _exact(
        int.parse(m.group(3)!),
        _monthOf(m.group(1)!),
        int.parse(m.group(2)!),
      ),
    );
  }
  for (final m in _dayFirst.allMatches(line)) {
    candidates.add(
      _exact(
        int.parse(m.group(3)!),
        _monthOf(m.group(2)!),
        int.parse(m.group(1)!),
      ),
    );
  }
  for (final m in _isoDate.allMatches(line)) {
    candidates.add(CalendarDate.tryParse(m.group(0)!));
  }
  for (final m in _usNumeric.allMatches(line)) {
    var year = int.parse(m.group(3)!);
    if (year < 100) year += 2000;
    candidates.add(
      _exact(year, int.parse(m.group(1)!), int.parse(m.group(2)!)),
    );
  }
  for (final date in candidates) {
    if (date != null && _plausible(date, today)) return date;
  }
  return null;
}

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

final RegExp _amazonOrder = RegExp(r'\b(\d{3}-\d{7}-\d{7})\b');
final RegExp _labelledOrder = RegExp(
  r'\border\s*(?:#|no\.?|number|id)\s*[:#.]?\s*#?\s*([A-Z0-9][A-Z0-9-]{4,})',
  caseSensitive: false,
);

String? _detectOrderNumber(List<String> lines) {
  for (final line in lines) {
    final amazon = _amazonOrder.firstMatch(line);
    if (amazon != null) return amazon.group(1);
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
// Items

/// A price at the end of a line, optionally followed by the tax flag a till
/// prints (`N`, `T`, `X`, `F`, `NF`, `A`…).
final RegExp _trailingPrice = RegExp(
  r'^(.*?)[\s:]+(-?)\$?\s?(\d{1,3}(?:,\d{3})*|\d+)\.(\d{2})(?:\s+[A-Z]{1,2})?$',
);

/// A line that is nothing but a price: the email layout, where the price
/// sits on its own line under the item.
final RegExp _priceOnly = RegExp(
  r'^(?:price:?\s*)?\$\s?(\d{1,3}(?:,\d{3})*|\d+)\.(\d{2})$',
  caseSensitive: false,
);

/// Lines that carry a price but are not an item.
final RegExp _notAnItem = RegExp(
  r'sub-?\s?total|\btotal\b|\btax\b|\bvat\b|shipping|delivery|handling|'
  r'discount|savings|\bsaved?\b|coupon|promo|rebate|\bchange\b|\bcash\b|'
  r'\bvisa\b|mastercard|\bamex\b|american express|\bdebit\b|\bcredit\b|'
  r'balance due|\btip\b|payment|\bpaid\b|refund|gift ?card|tender|\bauth\b|'
  r'\bfee\b|deposit|reward|points|before tax|estimated|grand|amount|'
  r'^items?\s*(?:\(\d+\))?\s*:|\bqty\b|quantity|\bea\b\s*@|@\s*\$?\d|'
  r'^\d+\s*(?:items?|pcs?)\b|order\s*(?:#|no|number)|invoice',
  caseSensitive: false,
);

/// Lines between an item name and its price in an email layout. Skipped
/// when looking back for the name.
final RegExp _detailLine = RegExp(
  r'^(?:qty|quantity|sold by|seller|condition|colou?r|size|style|'
  r'item\s*(?:#|number)|sku|model|return|eligible|arriv|deliver|ship|'
  r'gift|price|each|unit price|\$|\d+\s*@)',
  caseSensitive: false,
);

final RegExp _quantityLine =
    RegExp(r'^(?:qty|quantity)\s*[:.]?\s*(\d{1,3})\b', caseSensitive: false);
final RegExp _ofPrefix =
    RegExp(r'^(\d{1,3})\s*(?:of:|x\b|×)\s*', caseSensitive: false);

/// Codes printed beside an item: UPCs, Target's DPCI, Costco's item number,
/// Best Buy SKUs. They identify the product to the till, not to a person.
final RegExp _codes = RegExp(
  r'\b\d{3}-\d{2}-\d{4}\b|\b\d{6,14}\b|\bsku\s*[:#]?\s*\d+\b',
  caseSensitive: false,
);

List<ParsedReceiptItem> _detectItems(List<String> lines) {
  final items = <ParsedReceiptItem>[];

  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];

    final priceOnly = _priceOnly.firstMatch(line);
    if (priceOnly != null) {
      final found = _nameAbove(lines, i);
      if (found != null) {
        items.add(
          ParsedReceiptItem(
            name: found.name,
            quantity: found.quantity,
            priceCents: _cents(priceOnly.group(1)!, priceOnly.group(2)!),
          ),
        );
      }
      continue;
    }

    final priced = _trailingPrice.firstMatch(line);
    // A negative amount is a discount or a refund, never a thing bought.
    if (priced == null ||
        priced.group(2)!.isNotEmpty ||
        _notAnItem.hasMatch(line)) {
      continue;
    }
    var quantity = 1;
    var raw = priced.group(1)!;
    final of = _ofPrefix.firstMatch(raw);
    if (of != null) {
      quantity = int.parse(of.group(1)!);
      raw = raw.substring(of.end);
    }
    final name = _cleanName(raw);
    if (name == null) continue;
    items.add(
      ParsedReceiptItem(
        name: name,
        quantity: _quantityBelow(lines, i) ?? quantity,
        priceCents: _cents(priced.group(3)!, priced.group(4)!),
      ),
    );
  }
  return _merge(items);
}

/// Looks back from a bare price for the item it belongs to, collecting a
/// quantity on the way.
({String name, int quantity})? _nameAbove(List<String> lines, int priceAt) {
  var quantity = 1;
  for (var j = priceAt - 1; j >= 0 && j >= priceAt - 4; j--) {
    final line = lines[j];
    final qty = _quantityLine.firstMatch(line);
    if (qty != null) {
      quantity = int.parse(qty.group(1)!);
      continue;
    }
    if (_detailLine.hasMatch(line)) continue;
    if (_notAnItem.hasMatch(line) || _trailingPrice.hasMatch(line)) {
      return null;
    }
    var raw = line;
    final of = _ofPrefix.firstMatch(raw);
    if (of != null) {
      quantity = int.parse(of.group(1)!);
      raw = raw.substring(of.end);
    }
    final name = _cleanName(raw);
    return name == null ? null : (name: name, quantity: quantity);
  }
  return null;
}

int? _quantityBelow(List<String> lines, int at) {
  for (var j = at + 1; j < lines.length && j <= at + 2; j++) {
    final qty = _quantityLine.firstMatch(lines[j]);
    if (qty != null) return int.parse(qty.group(1)!);
  }
  return null;
}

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
      .replaceAll(RegExp(r'[\s*#:|]+$'), '')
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
          );
  }
  return merged.values.toList();
}
