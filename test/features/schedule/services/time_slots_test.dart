import 'package:chronosky/domain/clock_time.dart';
import 'package:chronosky/features/schedule/data/task_model.dart';
import 'package:chronosky/features/schedule/services/time_slots.dart';
import 'package:flutter_test/flutter_test.dart';

TimeRange range(String a, String b) => TimeRange.tryParse(a, b)!;
ClockTime at(String t) => ClockTime.tryParse(t)!;

void main() {
  test('durations read the way people say them', () {
    expect(durationLabel(15), '15 min');
    expect(durationLabel(60), '1 h');
    expect(durationLabel(90), '1 h 30');
    expect(durationLabel(120), '2 h');
  });

  group('keptMinutes', () {
    test('keeps the current block length', () {
      expect(keptMinutes(range('09:00', '10:30')), 90);
      expect(keptMinutes(range('23:30', '00:15')), 45, reason: 'overnight');
    });

    test('an hour when there is no usable block', () {
      expect(keptMinutes(null), 60);
      expect(keptMinutes(range('09:00', '09:00')), 60, reason: 'a whole day');
    });
  });

  group('nearestFreeStart', () {
    test('the preferred time, when it is free', () {
      expect(
        nearestFreeStart(
          preferred: at('10:00'),
          minutes: 60,
          busy: [range('08:00', '09:00'), range('11:00', '12:00')],
        ),
        at('10:00'),
      );
    });

    test('the nearest free half-hour around a clash, later first', () {
      // 10:00, 10:30 and 09:30 all overlap 10:00-11:00; 11:00 and 09:00
      // are equally near, and later wins.
      expect(
        nearestFreeStart(
          preferred: at('10:00'),
          minutes: 60,
          busy: [range('10:00', '11:00')],
        ),
        at('11:00'),
      );
    });

    test('back-to-back is not a clash', () {
      expect(
        nearestFreeStart(
          preferred: at('11:00'),
          minutes: 30,
          busy: [range('10:00', '11:00'), range('11:30', '12:00')],
        ),
        at('11:00'),
      );
    });

    test('stays within the day, and says so when nothing fits', () {
      expect(
        nearestFreeStart(
          preferred: at('09:00'),
          minutes: 60,
          busy: [range('07:00', '22:00')],
        ),
        isNull,
      );
      // A 2-hour block cannot start at 21:00: it would end after 22:00.
      expect(
        nearestFreeStart(
          preferred: at('20:00'),
          minutes: 120,
          busy: [range('19:00', '20:30')],
        ),
        at('17:00'),
      );
    });
  });

  group('overlappingTaskIds', () {
    Task t(String id, String a, String b, {bool done = false}) => Task(
          id: id,
          title: id,
          startTime: a,
          endTime: b,
          type: TaskType.work,
          completed: done,
        );

    test('marks both sides of a clash, and only them', () {
      expect(
        overlappingTaskIds([
          t('a', '09:00', '10:00'),
          t('b', '09:30', '10:30'),
          t('c', '10:30', '11:00'),
        ]),
        {'a', 'b'},
      );
    });

    test('back-to-back and finished tasks are not clashes', () {
      expect(
        overlappingTaskIds([
          t('a', '09:00', '10:00'),
          t('b', '10:00', '11:00'),
          t('c', '09:15', '09:45', done: true),
        ]),
        isEmpty,
      );
    });

    test('an overnight task clashes with the early morning', () {
      expect(
        overlappingTaskIds([
          t('night', '23:00', '01:00'),
          t('late', '23:30', '23:45'),
        ]),
        {'night', 'late'},
      );
    });
  });
}
