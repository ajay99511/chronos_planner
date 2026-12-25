import 'package:flutter/foundation.dart';

import 'package:chronosky/domain/calendar_date.dart';

/// The unit a return window or warranty is stated in.
///
/// Persisted by [name] for warranties (the SQL CHECK in `tables.dart` lists
/// [warrantyUnits]), so renaming one needs a migration.
enum DurationUnit {
  day,

  /// Return windows only: entered as weeks, stored as days.
  week,
  month,
  year;

  /// The units a warranty may be stored in.
  static const List<DurationUnit> warrantyUnits = [day, month, year];

  /// The units a return window may be entered in; it is stored as days.
  static const List<DurationUnit> returnUnits = [day, week, month];

  /// A stored unit, or null for null or anything unknown.
  static DurationUnit? fromStored(String? raw) {
    for (final unit in values) {
      if (unit.name == raw) return unit;
    }
    return null;
  }

  /// "day" or "days", for [amount].
  String noun(int amount) => amount == 1 ? name : '${name}s';
}

/// A length of time as a receipt or a person states it: "90 days",
/// "18 months", "2 years".
///
/// Kept in its own unit rather than converted, so the deadline it gives is
/// exact in that unit and is always derived from a start date: changing a
/// purchase's date moves the deadline with it (ADR 0015 amendment).
@immutable
class PolicyLength {
  const PolicyLength(this.amount, this.unit);

  final int amount;
  final DurationUnit unit;

  /// Twenty years, the longest warranty accepted, in each unit.
  static const Map<DurationUnit, int> maxWarranty = {
    DurationUnit.day: 7305,
    DurationUnit.month: 240,
    DurationUnit.year: 20,
  };

  /// The day this length ends when counted from [start], inclusive: days and
  /// weeks add days; months and years add calendar months, so a year from
  /// February 29th ends on February 28th, as twelve months would.
  CalendarDate after(CalendarDate start) => switch (unit) {
        DurationUnit.day => start.addDays(amount),
        DurationUnit.week => start.addDays(amount * 7),
        DurationUnit.month => start.addMonths(amount),
        DurationUnit.year => start.addMonths(amount * 12),
      };

  /// Whether this can be stored as a warranty.
  bool get isValidWarranty {
    final max = maxWarranty[unit];
    return max != null && amount >= 1 && amount <= max;
  }

  /// "1 year", "90 days".
  String get label => '$amount ${unit.noun(amount)}';

  @override
  bool operator ==(Object other) =>
      other is PolicyLength && other.amount == amount && other.unit == unit;

  @override
  int get hashCode => Object.hash(amount, unit);

  @override
  String toString() => 'PolicyLength($label)';
}
