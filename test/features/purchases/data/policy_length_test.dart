import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/features/purchases/data/policy_length.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final dec1 = CalendarDate(2026, 12, 1);

  group('after', () {
    test('days and weeks count days; months and years count the calendar', () {
      expect(const PolicyLength(90, DurationUnit.day).after(dec1),
          CalendarDate(2027, 3, 1),);
      expect(const PolicyLength(2, DurationUnit.week).after(dec1),
          CalendarDate(2026, 12, 15),);
      expect(const PolicyLength(18, DurationUnit.month).after(dec1),
          CalendarDate(2028, 6, 1),);
      expect(const PolicyLength(2, DurationUnit.year).after(dec1),
          CalendarDate(2028, 12, 1),);
    });

    test('a year is twelve months, so a leap day clamps like a month does', () {
      final leap = CalendarDate(2028, 2, 29);
      expect(const PolicyLength(1, DurationUnit.year).after(leap),
          const PolicyLength(12, DurationUnit.month).after(leap),);
      expect(const PolicyLength(1, DurationUnit.year).after(leap),
          CalendarDate(2029, 2, 28),);
    });
  });

  group('warranty limits', () {
    test('accept up to twenty years in each unit, and no more', () {
      for (final (amount, unit, ok) in [
        (1, DurationUnit.day, true),
        (7305, DurationUnit.day, true),
        (7306, DurationUnit.day, false),
        (240, DurationUnit.month, true),
        (241, DurationUnit.month, false),
        (20, DurationUnit.year, true),
        (21, DurationUnit.year, false),
        (0, DurationUnit.month, false),
      ]) {
        expect(
          PolicyLength(amount, unit).isValidWarranty,
          ok,
          reason: '$amount ${unit.name}',
        );
      }
    });

    test('weeks are for return windows, not warranties', () {
      expect(
        const PolicyLength(4, DurationUnit.week).isValidWarranty,
        isFalse,
      );
    });
  });

  group('storage', () {
    test('round-trips through the stored unit name', () {
      for (final unit in DurationUnit.warrantyUnits) {
        expect(DurationUnit.fromStored(unit.name), unit);
      }
      expect(DurationUnit.fromStored('fortnight'), isNull);
      expect(DurationUnit.fromStored(null), isNull);
    });
  });

  test('reads as people say it', () {
    expect(const PolicyLength(1, DurationUnit.year).label, '1 year');
    expect(const PolicyLength(90, DurationUnit.day).label, '90 days');
    expect(const PolicyLength(18, DurationUnit.month).label, '18 months');
  });

  test('equal by amount and unit, not by the date they reach', () {
    expect(
      const PolicyLength(12, DurationUnit.month),
      isNot(const PolicyLength(1, DurationUnit.year)),
    );
    expect(
      const PolicyLength(12, DurationUnit.month),
      const PolicyLength(12, DurationUnit.month),
    );
  });
}
