import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import 'package:chronosky/core/result.dart';
import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/features/purchases/data/policy_length.dart';

export 'package:chronosky/features/purchases/data/policy_length.dart';

/// Where a purchase stands with respect to its return.
///
/// Persisted by [name]; the values are a one-way door once shipped (the SQL
/// CHECK lists them), so renaming one needs a migration.
enum PurchaseStatus {
  /// Still deciding. Return reminders are live.
  open,

  /// Taken back. Nothing about it is reminded any more, warranty included —
  /// there is no product left to be under warranty.
  returned,

  /// Decided to keep it. Return reminders stop; the warranty still matters.
  kept;

  /// Parses a stored value, falling back to [open] for anything unknown.
  ///
  /// Open is the safe fallback: it can at worst produce a reminder the user
  /// can dismiss, where a wrong "returned" would silently drop a warranty.
  static PurchaseStatus fromName(String raw) => PurchaseStatus.values
      .firstWhere((s) => s.name == raw, orElse: () => PurchaseStatus.open);
}

/// Field limits, shared by the model, the form and (as literals) the SQL
/// CHECKs in `tables.dart`, which a test keeps in step.
abstract final class PurchaseLimits {
  static const int maxItemName = 200;
  static const int maxStore = 100;
  static const int maxSeller = 100;
  static const int maxNotes = 1000;
  static const int maxOrderNumber = 64;
  static const int minQuantity = 1;
  static const int maxQuantity = 999;

  /// $1,000,000 in cents: a sanity bound, not a policy.
  static const int maxPriceCents = 100000000;
  static const int minReturnWindowDays = 1;
  static const int maxReturnWindowDays = 365;
  static const int minLeadDays = 1;
  static const int maxLeadDays = 30;

  /// Days before the last return day that the first nudge arrives.
  static const int defaultLeadDays = 3;

  /// Days before a warranty ends that its nudge arrives.
  static const int warrantyLeadDays = 30;
}

/// Returns the first problem with these fields, or null when they are valid.
///
/// The single statement of the rules: [Purchase.create], the repository and
/// the add sheet all go through here, and the SQL CHECKs mirror it (ADR 0004).
ValidationFailure? validatePurchaseFields({
  required String itemName,
  required String store,
  required String notes,
  String seller = '',
  required int? returnWindowDays,
  required PolicyLength? warranty,
  required int returnLeadDays,
  String orderNumber = '',
  int quantity = 1,
  int? priceCents,
}) =>
    validatePurchaseFieldsAt(
      itemName: itemName,
      store: store,
      notes: notes,
      seller: seller,
      returnWindowDays: returnWindowDays,
      warranty: warranty,
      returnLeadDays: returnLeadDays,
      orderNumber: orderNumber,
      quantity: quantity,
      priceCents: priceCents,
    )?.$2;

/// The field a [validatePurchaseFieldsAt] problem belongs to, so a form can
/// mark that field rather than only report the message.
enum PurchaseField {
  itemName,
  store,
  notes,

  /// Also where "add a return window or a warranty" is reported.
  returnWindow,
  warranty,
  reminderLead,
  orderNumber,
  quantity,
  price,
}

/// [validatePurchaseFields], with the field each problem belongs to.
(PurchaseField, ValidationFailure)? validatePurchaseFieldsAt({
  required String itemName,
  required String store,
  required String notes,
  String seller = '',
  required int? returnWindowDays,
  required PolicyLength? warranty,
  required int returnLeadDays,
  String orderNumber = '',
  int quantity = 1,
  int? priceCents,
}) {
  final name = itemName.trim();
  if (name.isEmpty || name.length > PurchaseLimits.maxItemName) {
    return (
      PurchaseField.itemName,
      const ValidationFailure('Give the item a name (up to 200 characters).')
    );
  }
  if (store.length > PurchaseLimits.maxStore) {
    return (
      PurchaseField.store,
      const ValidationFailure('Store name is too long (100 characters max).')
    );
  }
  if (seller.length > PurchaseLimits.maxSeller) {
    return (
      PurchaseField.store,
      const ValidationFailure('Seller name is too long (100 characters max).')
    );
  }
  if (notes.length > PurchaseLimits.maxNotes) {
    return (
      PurchaseField.notes,
      const ValidationFailure('Notes are too long (1000 characters max).')
    );
  }
  if (returnWindowDays == null && warranty == null) {
    return (
      PurchaseField.returnWindow,
      const ValidationFailure(
        'Add a return window or a warranty — there is nothing to track otherwise.',
      ),
    );
  }
  if (returnWindowDays != null &&
      (returnWindowDays < PurchaseLimits.minReturnWindowDays ||
          returnWindowDays > PurchaseLimits.maxReturnWindowDays)) {
    return (
      PurchaseField.returnWindow,
      const ValidationFailure('Return window must be 1 to 365 days.')
    );
  }
  if (warranty != null && !warranty.isValidWarranty) {
    return (
      PurchaseField.warranty,
      const ValidationFailure(
        'Warranty must be 1 day to 20 years (240 months).',
      ),
    );
  }
  if (returnLeadDays < PurchaseLimits.minLeadDays ||
      returnLeadDays > PurchaseLimits.maxLeadDays) {
    return (
      PurchaseField.reminderLead,
      const ValidationFailure('Reminder lead must be 1 to 30 days.')
    );
  }
  if (orderNumber.length > PurchaseLimits.maxOrderNumber) {
    return (
      PurchaseField.orderNumber,
      const ValidationFailure('Order number is too long (64 max).')
    );
  }
  if (quantity < PurchaseLimits.minQuantity ||
      quantity > PurchaseLimits.maxQuantity) {
    return (
      PurchaseField.quantity,
      const ValidationFailure('Quantity must be 1 to 999.')
    );
  }
  if (priceCents != null &&
      (priceCents < 0 || priceCents > PurchaseLimits.maxPriceCents)) {
    return (
      PurchaseField.price,
      const ValidationFailure('Price must be between 0 and 1,000,000.')
    );
  }
  return null;
}

/// One product on a receipt, which may need returning or is under warranty.
///
/// Called a purchase in code and storage (those names ship to devices); the
/// app calls the screen Receipts. Items from one receipt share a
/// [receiptId]; each keeps its own date, window, warranty and status, so one
/// product can go back while another is kept.
///
/// Deadlines are **derived**, never stored: [returnBy] and [warrantyEndsOn]
/// are computed from [startDate], so editing the window can never leave a
/// stale deadline behind.
@immutable
class Purchase {
  const Purchase({
    required this.id,
    required this.itemName,
    required this.startDate,
    required this.createdAt,
    required this.updatedAt,
    this.store = '',
    this.seller = '',
    this.returnWindowDays,
    this.warranty,
    this.notes = '',
    this.status = PurchaseStatus.open,
    this.remindersEnabled = true,
    this.returnLeadDays = PurchaseLimits.defaultLeadDays,
    this.isDemo = false,
    this.receiptId,
    this.orderNumber = '',
    this.quantity = 1,
    this.priceCents,
  });

  /// Validates and builds a new purchase with a fresh id.
  ///
  /// [itemName] and [store] are trimmed: a trailing space from a phone
  /// keyboard is not part of the name, and would otherwise count against the
  /// length limit.
  static Result<Purchase> create({
    required String itemName,
    required CalendarDate startDate,
    String store = '',
    String seller = '',
    int? returnWindowDays,
    PolicyLength? warranty,
    String notes = '',
    bool remindersEnabled = true,
    int returnLeadDays = PurchaseLimits.defaultLeadDays,
    bool isDemo = false,
    String? receiptId,
    String orderNumber = '',
    int quantity = 1,
    int? priceCents,
    DateTime? now,
  }) {
    final failure = validatePurchaseFields(
      itemName: itemName,
      store: store.trim(),
      seller: seller.trim(),
      notes: notes,
      returnWindowDays: returnWindowDays,
      warranty: warranty,
      returnLeadDays: returnLeadDays,
      orderNumber: orderNumber.trim(),
      quantity: quantity,
      priceCents: priceCents,
    );
    if (failure != null) return Failure(failure);
    final stamp = now ?? DateTime.now();
    return Success(
      Purchase(
        id: const Uuid().v4(),
        itemName: itemName.trim(),
        store: store.trim(),
        seller: seller.trim(),
        startDate: startDate,
        returnWindowDays: returnWindowDays,
        warranty: warranty,
        notes: notes,
        remindersEnabled: remindersEnabled,
        returnLeadDays: returnLeadDays,
        isDemo: isDemo,
        receiptId: receiptId,
        orderNumber: orderNumber.trim(),
        quantity: quantity,
        priceCents: priceCents,
        createdAt: stamp,
        updatedAt: stamp,
      ),
    );
  }

  final String id;
  final String itemName;
  final String store;

  /// Who sold it when that is not [store] itself: an Amazon marketplace
  /// seller ("Sold by: …"). Empty when the store sold it.
  final String seller;

  /// The day the return window and warranty count from: purchase **or
  /// delivery** date, since many online retailers count from delivery.
  final CalendarDate startDate;

  /// Days allowed for a return, or null if no return is being tracked.
  final int? returnWindowDays;

  /// How long the warranty runs from [startDate], in the unit it was stated
  /// in, or null if none is being tracked.
  final PolicyLength? warranty;

  /// Order number, size, where the receipt is — whatever helps at the counter.
  final String notes;
  final PurchaseStatus status;

  /// Whether this purchase may notify at all.
  final bool remindersEnabled;

  /// Days before [returnBy] that the first return nudge arrives.
  final int returnLeadDays;
  final bool isDemo;

  /// The receipt this item was bought on, shared by every item from it; null
  /// for an item that is a receipt of its own. Use [receiptKey] to group.
  final String? receiptId;

  /// The retailer's order or receipt number, for the returns desk.
  final String orderNumber;

  /// How many of this product were bought.
  final int quantity;

  /// What was paid for this line — every unit of it — in cents, or null
  /// when not recorded. A line price because that is what receipts print
  /// next to an item. For the returns desk and a receipt's total; nothing
  /// that matters depends on it.
  final int? priceCents;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// What items from one receipt share: [receiptId], or this item's own id
  /// when it has none — so an item can start a receipt others join.
  String get receiptKey => receiptId ?? id;

  /// The last day a return is accepted, **inclusive**, or null.
  ///
  /// A 30-day window from December 1st ends on December 31st: "within 30 days
  /// of purchase" is read as day 30 counted after the purchase day, which is
  /// how retailers and their receipts state it.
  CalendarDate? get returnBy {
    final window = returnWindowDays;
    return window == null ? null : startDate.addDays(window);
  }

  /// The last day of warranty cover, inclusive, or null.
  CalendarDate? get warrantyEndsOn => warranty?.after(startDate);

  /// Days from [today] until [returnBy]: 0 on the last day, negative once
  /// past it, null when no return is tracked.
  int? returnDaysLeft(CalendarDate today) {
    final deadline = returnBy;
    return deadline == null ? null : today.daysUntil(deadline);
  }

  /// Days from [today] until [warrantyEndsOn], or null.
  int? warrantyDaysLeft(CalendarDate today) {
    final end = warrantyEndsOn;
    return end == null ? null : today.daysUntil(end);
  }

  /// Whether a return is still possible and still undecided.
  bool isReturnOpen(CalendarDate today) {
    final left = returnDaysLeft(today);
    return status == PurchaseStatus.open && left != null && left >= 0;
  }

  /// Whether the warranty is still running and still relevant.
  bool hasLiveWarranty(CalendarDate today) {
    final left = warrantyDaysLeft(today);
    return status != PurchaseStatus.returned && left != null && left >= 0;
  }

  /// Whether anything about this purchase still needs attention.
  bool isActive(CalendarDate today) =>
      isReturnOpen(today) || hasLiveWarranty(today);

  /// The soonest deadline that still matters, or null when none does.
  CalendarDate? nextDeadline(CalendarDate today) {
    if (isReturnOpen(today)) return returnBy;
    if (hasLiveWarranty(today)) return warrantyEndsOn;
    return null;
  }

  Purchase copyWith({
    String? itemName,
    String? store,
    String? seller,
    CalendarDate? startDate,
    int? Function()? returnWindowDays,
    PolicyLength? Function()? warranty,
    String? notes,
    PurchaseStatus? status,
    bool? remindersEnabled,
    int? returnLeadDays,
    bool? isDemo,
    String? Function()? receiptId,
    String? orderNumber,
    int? quantity,
    int? Function()? priceCents,
    DateTime? updatedAt,
  }) {
    return Purchase(
      id: id,
      itemName: itemName ?? this.itemName,
      store: store ?? this.store,
      seller: seller ?? this.seller,
      startDate: startDate ?? this.startDate,
      returnWindowDays:
          returnWindowDays != null ? returnWindowDays() : this.returnWindowDays,
      warranty: warranty != null ? warranty() : this.warranty,
      notes: notes ?? this.notes,
      status: status ?? this.status,
      remindersEnabled: remindersEnabled ?? this.remindersEnabled,
      returnLeadDays: returnLeadDays ?? this.returnLeadDays,
      isDemo: isDemo ?? this.isDemo,
      receiptId: receiptId != null ? receiptId() : this.receiptId,
      orderNumber: orderNumber ?? this.orderNumber,
      quantity: quantity ?? this.quantity,
      priceCents: priceCents != null ? priceCents() : this.priceCents,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Purchase &&
          id == other.id &&
          itemName == other.itemName &&
          store == other.store &&
          seller == other.seller &&
          startDate == other.startDate &&
          returnWindowDays == other.returnWindowDays &&
          warranty == other.warranty &&
          notes == other.notes &&
          status == other.status &&
          remindersEnabled == other.remindersEnabled &&
          returnLeadDays == other.returnLeadDays &&
          isDemo == other.isDemo &&
          receiptId == other.receiptId &&
          orderNumber == other.orderNumber &&
          quantity == other.quantity &&
          priceCents == other.priceCents &&
          createdAt == other.createdAt &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode => Object.hashAll([
        id,
        itemName,
        store,
        seller,
        startDate,
        returnWindowDays,
        warranty,
        notes,
        status,
        remindersEnabled,
        returnLeadDays,
        isDemo,
        receiptId,
        orderNumber,
        quantity,
        priceCents,
        createdAt,
        updatedAt,
      ]);

  @override
  String toString() => 'Purchase($id, $itemName, ${status.name})';
}

/// Orders purchases for the list: those needing attention first, soonest
/// deadline first; then the rest, most recently changed first.
///
/// Ties break on name then id so the order is stable — a list that reshuffles
/// identical rows on every rebuild looks broken.
List<Purchase> sortPurchases(Iterable<Purchase> purchases, CalendarDate today) {
  final active = <Purchase>[];
  final closed = <Purchase>[];
  for (final p in purchases) {
    (p.isActive(today) ? active : closed).add(p);
  }
  int byName(Purchase a, Purchase b) {
    final name = a.itemName.toLowerCase().compareTo(b.itemName.toLowerCase());
    return name != 0 ? name : a.id.compareTo(b.id);
  }

  active.sort((a, b) {
    final byDeadline = a.nextDeadline(today)!.compareTo(b.nextDeadline(today)!);
    return byDeadline != 0 ? byDeadline : byName(a, b);
  });
  closed.sort((a, b) {
    final byRecent = b.updatedAt.compareTo(a.updatedAt);
    return byRecent != 0 ? byRecent : byName(a, b);
  });
  return [...active, ...closed];
}

/// The items of one receipt, in list order.
@immutable
class ReceiptGroup {
  const ReceiptGroup(this.items);

  /// Never empty.
  final List<Purchase> items;

  String get key => items.first.receiptKey;
  String get store => items.first.store;
  String get orderNumber => items
      .map((p) => p.orderNumber)
      .firstWhere((o) => o.isNotEmpty, orElse: () => '');

  /// The earliest date on the receipt.
  CalendarDate get date => items
      .map((p) => p.startDate)
      .reduce((a, b) => a.compareTo(b) <= 0 ? a : b);

  /// Units across every item: two of one product and one of another is 3.
  int get unitCount => items.fold(0, (n, p) => n + p.quantity);

  /// Sum of the priced lines, or null when no line has a price.
  int? get totalCents {
    int? total;
    for (final p in items) {
      final line = p.priceCents;
      if (line != null) total = (total ?? 0) + line;
    }
    return total;
  }

  /// Whether some item has no price, so [totalCents] is a partial sum.
  bool get totalIsPartial =>
      totalCents != null && items.any((p) => p.priceCents == null);
}

/// Groups an already-sorted list by receipt, keeping its order: a receipt
/// sits where its first item sorts, and its items keep their relative order.
List<ReceiptGroup> groupByReceipt(Iterable<Purchase> sorted) {
  final groups = <String, List<Purchase>>{};
  for (final p in sorted) {
    groups.putIfAbsent(p.receiptKey, () => []).add(p);
  }
  return [for (final items in groups.values) ReceiptGroup(items)];
}
