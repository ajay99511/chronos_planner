import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/domain/clock_time.dart';
import 'package:flutter_test/flutter_test.dart';

/// Return windows are counted in calendar days. Every case below is a place
/// where instant-based arithmetic gives an answer that is a day wrong.
void main() {
  group('parsing', () {
    test('round-trips a zero-padded date', () {
      expect(CalendarDate.tryParse('2026-03-09')!.iso, '2026-03-09');
    });

    test('rejects impossible dates rather than normalising them', () {
      expect(CalendarDate.tryParse('2026-02-30'), isNull);
      expect(CalendarDate.tryParse('2026-13-01'), isNull);
      expect(CalendarDate.tryParse('2025-02-29'), isNull);
    });

    test('accepts a leap day in a leap year', () {
      expect(CalendarDate.tryParse('2028-02-29'), CalendarDate(2028, 2, 29));
    });

    test('rejects other shapes', () {
      for (final raw in ['2026-3-9', '20260309', '', '2026-03-09T00:00']) {
        expect(CalendarDate.tryParse(raw), isNull, reason: raw);
      }
    });
  });

  group('addDays', () {
    test('crosses month and year ends', () {
      expect(CalendarDate(2026, 12, 1).addDays(30), CalendarDate(2026, 12, 31));
      expect(CalendarDate(2026, 12, 15).addDays(30), CalendarDate(2027, 1, 14));
    });

    test('is exact across a DST change', () {
      // Clocks change in the US on 2027-03-14 and in the EU on 2027-03-28. A
      // Duration of 24h × n lands an hour short on one side of these.
      expect(CalendarDate(2027, 3, 10).addDays(7), CalendarDate(2027, 3, 17));
      expect(CalendarDate(2027, 3, 25).addDays(7), CalendarDate(2027, 4, 1));
      expect(CalendarDate(2026, 10, 30).addDays(5), CalendarDate(2026, 11, 4));
    });

    test('goes backwards for negative days', () {
      expect(CalendarDate(2027, 1, 2).addDays(-3), CalendarDate(2026, 12, 30));
    });
  });

  group('addMonths', () {
    test('clamps to the end of a shorter month', () {
      expect(CalendarDate(2027, 1, 31).addMonths(1), CalendarDate(2027, 2, 28));
      expect(CalendarDate(2028, 1, 31).addMonths(1), CalendarDate(2028, 2, 29));
      expect(CalendarDate(2026, 8, 31).addMonths(1), CalendarDate(2026, 9, 30));
    });

    test('a leap day plus a year is Feb 28', () {
      expect(CalendarDate(2028, 2, 29).addMonths(12), CalendarDate(2029, 2, 28));
    });

    test('crosses years', () {
      expect(CalendarDate(2026, 11, 15).addMonths(3), CalendarDate(2027, 2, 15));
      expect(CalendarDate(2026, 12, 1).addMonths(240), CalendarDate(2046, 12, 1));
    });
  });

  group('daysUntil', () {
    test('counts whole calendar days, signed', () {
      final a = CalendarDate(2026, 12, 1);
      expect(a.daysUntil(CalendarDate(2026, 12, 31)), 30);
      expect(a.daysUntil(a), 0);
      expect(a.daysUntil(CalendarDate(2026, 11, 30)), -1);
    });

    test('is exact across a DST change', () {
      expect(
        CalendarDate(2027, 3, 13).daysUntil(CalendarDate(2027, 3, 15)),
        2,
      );
      expect(
        CalendarDate(2026, 10, 31).daysUntil(CalendarDate(2026, 11, 2)),
        2,
      );
    });
  });

  test('at() builds the local wall-clock moment', () {
    final at = CalendarDate(2027, 3, 14).at(ClockTime.tryParse('09:00')!);
    expect(at.isUtc, isFalse);
    expect([at.year, at.month, at.day, at.hour, at.minute], [2027, 3, 14, 9, 0]);
  });

  test('fromDateTime takes the local calendar day', () {
    expect(
      CalendarDate.fromDateTime(DateTime(2026, 12, 31, 23, 59)),
      CalendarDate(2026, 12, 31),
    );
  });

  test('orders chronologically', () {
    final dates = [
      CalendarDate(2027, 1, 1),
      CalendarDate(2026, 12, 31),
      CalendarDate(2026, 2, 1),
    ]..sort();
    expect(dates.map((d) => d.iso), ['2026-02-01', '2026-12-31', '2027-01-01']);
  });
}
