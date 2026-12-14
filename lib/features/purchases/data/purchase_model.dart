import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import 'package:chronosky/core/result.dart';
import 'package:chronosky/domain/calendar_date.dart';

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
  static const int maxNotes = 1000;
  static const int minReturnWindowDays = 1;
  static const int maxReturnWindowDays = 365;
  static const int minWarrantyMonths = 1;
  static const int maxWarrantyMonths = 240;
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
  required int? returnWindowDays,
  required int? warrantyMonths,
  required int returnLeadDays,
}) {
  final name = itemName.trim();
  if (name.isEmpty || name.length > PurchaseLimits.maxItemName) {
    return const ValidationFailure('Give the item a name (up to 200 characters).');
  }
  if (store.length > PurchaseLimits.maxStore) {
    return const ValidationFailure('Store name is too long (100 characters max).');
  }
  if (notes.length > PurchaseLimits.maxNotes) {
    return const ValidationFailure('Notes are too long (1000 characters max).');
  }
  if (returnWindowDays == null && warrantyMonths == null) {
    return const ValidationFailure(
      'Add a return window or a warranty — there is nothing to track otherwise.',
    );
  }
  if (returnWindowDays != null &&
      (returnWindowDays < PurchaseLimits.minReturnWindowDays ||
          returnWindowDays > PurchaseLimits.maxReturnWindowDays)) {
    return const ValidationFailure('Return window must be 1 to 365 days.');
  }
  if (warrantyMonths != null &&
      (warrantyMonths < PurchaseLimits.minWarrantyMonths ||
          warrantyMonths > PurchaseLimits.maxWarrantyMonths)) {
    return const ValidationFailure('Warranty must be 1 to 240 months.');
  }
  if (returnLeadDays < PurchaseLimits.minLeadDays ||
      returnLeadDays > PurchaseLimits.maxLeadDays) {
    return const ValidationFailure('Reminder lead must be 1 to 30 days.');
  }
  return null;
}

/// Something bought that may need returning, or is under warranty.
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
    this.returnWindowDays,
    this.warrantyMonths,
    this.notes = '',
    this.status = PurchaseStatus.open,
    this.remindersEnabled = true,
    this.returnLeadDays = PurchaseLimits.defaultLeadDays,
    this.isDemo = false,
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
    int? returnWindowDays,
    int? warrantyMonths,
    String notes = '',
    bool remindersEnabled = true,
    int returnLeadDays = PurchaseLimits.defaultLeadDays,
    bool isDemo = false,
    DateTime? now,
  }) {
    final failure = validatePurchaseFields(
      itemName: itemName,
      store: store.trim(),
      notes: notes,
      returnWindowDays: returnWindowDays,
      warrantyMonths: warrantyMonths,
      returnLeadDays: returnLeadDays,
    );
    if (failure != null) return Failure(failure);
    final stamp = now ?? DateTime.now();
    return Success(
      Purchase(
        id: const Uuid().v4(),
        itemName: itemName.trim(),
        store: store.trim(),
        startDate: startDate,
        returnWindowDays: returnWindowDays,
        warrantyMonths: warrantyMonths,
        notes: notes,
        remindersEnabled: remindersEnabled,
        returnLeadDays: returnLeadDays,
        isDemo: isDemo,
        createdAt: stamp,
        updatedAt: stamp,
      ),
    );
  }

  final String id;
  final String itemName;
  final String store;

  /// The day the return window and warranty count from: purchase **or
  /// delivery** date, since many online retailers count from delivery.
  final CalendarDate startDate;

  /// Days allowed for a return, or null if no return is being tracked.
  final int? returnWindowDays;

  /// Warranty length in months, or null if none is being tracked.
  final int? warrantyMonths;

  /// Order number, size, where the receipt is — whatever helps at the counter.
  final String notes;
  final PurchaseStatus status;

  /// Whether this purchase may notify at all.
  final bool remindersEnabled;

  /// Days before [returnBy] that the first return nudge arrives.
  final int returnLeadDays;
  final bool isDemo;
  final DateTime createdAt;
  final DateTime updatedAt;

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
  CalendarDate? get warrantyEndsOn {
    final months = warrantyMonths;
    return months == null ? null : startDate.addMonths(months);
  }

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
    CalendarDate? startDate,
    int? Function()? returnWindowDays,
    int? Function()? warrantyMonths,
    String? notes,
    PurchaseStatus? status,
    bool? remindersEnabled,
    int? returnLeadDays,
    bool? isDemo,
    DateTime? updatedAt,
  }) {
    return Purchase(
      id: id,
      itemName: itemName ?? this.itemName,
      store: store ?? this.store,
      startDate: startDate ?? this.startDate,
      returnWindowDays:
          returnWindowDays != null ? returnWindowDays() : this.returnWindowDays,
      warrantyMonths:
          warrantyMonths != null ? warrantyMonths() : this.warrantyMonths,
      notes: notes ?? this.notes,
      status: status ?? this.status,
      remindersEnabled: remindersEnabled ?? this.remindersEnabled,
      returnLeadDays: returnLeadDays ?? this.returnLeadDays,
      isDemo: isDemo ?? this.isDemo,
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
          startDate == other.startDate &&
          returnWindowDays == other.returnWindowDays &&
          warrantyMonths == other.warrantyMonths &&
          notes == other.notes &&
          status == other.status &&
          remindersEnabled == other.remindersEnabled &&
          returnLeadDays == other.returnLeadDays &&
          isDemo == other.isDemo &&
          createdAt == other.createdAt &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode => Object.hash(
        id,
        itemName,
        store,
        startDate,
        returnWindowDays,
        warrantyMonths,
        notes,
        status,
        remindersEnabled,
        returnLeadDays,
        isDemo,
        createdAt,
        updatedAt,
      );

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
