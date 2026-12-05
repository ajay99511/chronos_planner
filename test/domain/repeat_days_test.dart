import 'package:chronosky/domain/repeat_days.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads as people say it', () {
    expect(RepeatDays.everyDay.label, 'Every day');
    expect(RepeatDays.weekdays.label, 'Weekdays');
    expect(RepeatDays.weekend.label, 'Weekends');
    expect(RepeatDays.never.label, 'Once');
    expect(
      RepeatDays.of([DateTime.monday, DateTime.wednesday]).label,
      'Mon, Wed',
    );
  });

  test('the stored bits are fixed: Monday is bit 0, Sunday bit 6', () {
    expect(RepeatDays.of([DateTime.monday]).mask, 1);
    expect(RepeatDays.of([DateTime.sunday]).mask, 64);
    expect(RepeatDays.weekdays.mask, 31);
  });

  test('toggling a day switches only that day', () {
    final days = RepeatDays.weekdays.toggled(DateTime.friday);
    expect(days.days, [1, 2, 3, 4]);
    expect(days.toggled(DateTime.friday), RepeatDays.weekdays);
  });

  test('a corrupt stored value reads as one-shot', () {
    expect(RepeatDays.fromStored(-1), RepeatDays.never);
    expect(RepeatDays.fromStored(999), RepeatDays.never);
  });

  group('occurrences', () {
    // Saturday 5 December 2026, 06:00.
    final from = DateTime(2026, 12, 5, 6);

    test('weekdays at 07:30 over the next week', () {
      final at = RepeatDays.weekdays.occurrences(
        hour: 7,
        minute: 30,
        from: from,
        until: DateTime(2026, 12, 11, 23, 59),
      );
      expect(at, [
        DateTime(2026, 12, 7, 7, 30),
        DateTime(2026, 12, 8, 7, 30),
        DateTime(2026, 12, 9, 7, 30),
        DateTime(2026, 12, 10, 7, 30),
        DateTime(2026, 12, 11, 7, 30),
      ]);
    });

    test("today counts only if its time hasn't passed", () {
      List<DateTime> at(int hour) => RepeatDays.everyDay.occurrences(
            hour: hour,
            minute: 0,
            from: from,
            until: DateTime(2026, 12, 5, 23, 59),
          );
      expect(at(7), [DateTime(2026, 12, 5, 7)]);
      expect(at(5), isEmpty);
    });

    test('a one-shot set has no occurrences', () {
      expect(
        RepeatDays.never.occurrences(
          hour: 7,
          minute: 0,
          from: from,
          until: DateTime(2027),
        ),
        isEmpty,
      );
    });
  });
}
