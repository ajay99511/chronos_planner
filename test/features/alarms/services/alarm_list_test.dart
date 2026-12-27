import 'package:chronosky/features/alarms/services/alarm_list.dart';
import 'package:chronosky/features/workspace/data/todo_item_model.dart';
import 'package:chronosky/domain/event_alert.dart';
import 'package:chronosky/domain/reminder_style.dart';
import 'package:chronosky/features/schedule/ui/calendar_events.dart';
import 'package:chronosky/features/workspace/state/todo_provider.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/mocks.dart';

/// The Alarms list: regular alarms, task reminders and running timers as
/// one list, filtered, sorted and grouped.
void main() {
  // Saturday 5 December 2026, 06:00.
  final now = DateTime(2026, 12, 5, 6);

  TodoItem alarm(
    String id, {
    required DateTime at,
    int repeatDays = 0,
    bool enabled = true,
    DateTime? created,
  }) =>
      TodoItem(
        id: id,
        title: 'Alarm $id',
        createdAt: created ?? DateTime(2026, 1, 1),
        itemType: TodoItemType.alarm,
        scheduledAt: at,
        repeatDays: repeatDays,
        enabled: enabled,
      );

  TodoItem timer(String id, {DateTime? endsAt}) => TodoItem(
        id: id,
        title: 'Timer $id',
        createdAt: DateTime(2026, 1, 2),
        itemType: TodoItemType.timer,
        durationMinutes: 10,
        timerEndsAt: endsAt,
      );

  final today = DateTime(2026, 12, 5);
  final tomorrow = DateTime(2026, 12, 6);

  List<AlarmEntry> entries({
    List<TodoItem> alarms = const [],
    List<TodoItem> timers = const [],
    bool reminderOn = true,
    ReminderStyle style = ReminderStyle.notify,
    Set<String> keep = const {},
  }) =>
      buildAlarmEntries(
        alarms: alarms,
        timers: timers,
        days: [
          dayPlanFixture(
            date: tomorrow,
            tasks: [
              taskFixture(
                id: 'deep',
                title: 'Deep work',
                startTime: '09:30',
                endTime: '11:00',
                reminderEnabled: reminderOn,
                reminderLeadMinutes: 15,
              ).copyWith(reminderStyle: style),
              taskFixture(
                id: 'quiet',
                startTime: '12:00',
                endTime: '13:00',
              ),
            ],
          ),
        ],
        now: now,
        keepIds: keep,
      );

  group('building the list', () {
    test('alarms, reminders and running timers, each as its own kind', () {
      final list = entries(
        alarms: [alarm('a', at: today.add(const Duration(hours: 7)))],
        timers: [
          timer('t', endsAt: now.add(const Duration(minutes: 5))),
          timer('idle'),
        ],
      );
      expect(
        {for (final e in list) e.id: e.kind},
        {
          'a': AlarmEntryKind.alarm,
          'deep': AlarmEntryKind.reminder,
          't': AlarmEntryKind.timer,
        },
        reason: 'a task without a reminder and an idle timer are not listed',
      );
    });

    test('a reminder rings at its lead time, and says how it alerts', () {
      final reminder = entries(style: ReminderStyle.ring).single;
      expect(reminder.nextAt, DateTime(2026, 12, 6, 9, 15));
      expect(reminder.rings, isTrue);
      expect(reminder.detail, '15 min before · starts 09:30');
    });

    test('a reminder switched off from the list stays on it, off', () {
      expect(entries(reminderOn: false), isEmpty);
      final kept = entries(reminderOn: false, keep: {'deep'}).single;
      expect(kept.enabled, isFalse);
      expect(kept.active, isFalse);
    });

    test('a repeating alarm shows its days and its next ring', () {
      final weekday = entries(
        alarms: [
          alarm('w', at: DateTime(2026, 11, 2, 7, 30), repeatDays: 0x1f),
        ],
      ).firstWhere((e) => e.id == 'w');
      expect(weekday.detail, 'Weekdays');
      expect(weekday.nextAt, DateTime(2026, 12, 7, 7, 30), reason: 'Monday');
    });

    test('a passed one-shot alarm will not ring again', () {
      final passed = entries(
        alarms: [alarm('p', at: now.subtract(const Duration(hours: 1)))],
      ).firstWhere((e) => e.id == 'p');
      expect(passed.nextAt, isNull);
      expect(passed.groupOn(now), AlarmGroup.off);
    });
  });

  group('arranging the list', () {
    late List<AlarmEntry> all;

    setUp(() {
      all = entries(
        alarms: [
          alarm(
            'late',
            at: DateTime(2026, 12, 9, 6, 0),
            created: DateTime(2026, 12, 1),
          ),
          alarm(
            'soon',
            at: today.add(const Duration(hours: 8)),
            created: DateTime(2026, 11, 1),
          ),
          alarm('off', at: today.add(const Duration(hours: 1)), enabled: false),
        ],
        timers: [timer('t', endsAt: now.add(const Duration(minutes: 5)))],
      );
    });

    List<String> ids(AlarmFilter filter, AlarmSort sort, [String q = '']) => [
          for (final e
              in arrangeAlarmEntries(all, filter: filter, sort: sort, query: q))
            e.id,
        ];

    test('next to ring: soonest first, switched-off rows last', () {
      expect(
        ids(AlarmFilter.all, AlarmSort.upcomingAsc),
        ['t', 'soon', 'deep', 'late', 'off'],
      );
    });

    test('time of day puts the morning together across dates', () {
      expect(
        ids(AlarmFilter.all, AlarmSort.timeOfDay),
        // 06:00, 06:05, 08:00, 09:15 — then the one that is off.
        ['late', 't', 'soon', 'deep', 'off'],
      );
    });

    test('recently added: newest alarms, then the rest by time', () {
      expect(
        ids(AlarmFilter.alarms, AlarmSort.addedDesc),
        ['late', 'soon', 'off'],
      );
    });

    test('filters narrow to one kind; search matches title or detail', () {
      expect(ids(AlarmFilter.reminders, AlarmSort.upcomingAsc), ['deep']);
      expect(ids(AlarmFilter.timers, AlarmSort.upcomingAsc), ['t']);
      expect(ids(AlarmFilter.all, AlarmSort.upcomingAsc, 'deep'), ['deep']);
      expect(ids(AlarmFilter.all, AlarmSort.upcomingAsc, 'weekdays'), isEmpty);
    });

    test('groups by when it rings next', () {
      final byId = {for (final e in all) e.id: e.groupOn(now)};
      expect(byId['soon'], AlarmGroup.today);
      expect(byId['deep'], AlarmGroup.tomorrow);
      expect(byId['late'], AlarmGroup.later);
      expect(byId['off'], AlarmGroup.off);
    });
  });

  group('calendar events', () {
    ScheduleCalendarEvent meeting(
      String id, {
      EventAlert alert = const EventAlert(
        enabled: true,
        leadMinutes: 10,
        style: ReminderStyle.ring,
      ),
      bool allDay = false,
      int hour = 9,
    }) =>
        ScheduleCalendarEvent(
          id: id,
          title: 'Meeting $id',
          start: DateTime(2026, 12, 6, hour),
          end: DateTime(2026, 12, 6, hour + 1),
          allDay: allDay,
          calendarName: 'Work',
          alert: alert,
        );

    List<AlarmEntry> withEvents(
      List<ScheduleCalendarEvent> events, {
      Set<String> keep = const {},
    }) =>
        buildAlarmEntries(
          alarms: const [],
          timers: const [],
          days: const [],
          events: events,
          now: now,
          keepIds: keep,
        );

    test('an event with a reminder on is listed, once, as it will go off', () {
      final m = meeting('m');
      final entry = withEvents([m, m]).single;

      expect(entry.kind, AlarmEntryKind.event);
      expect(entry.nextAt, DateTime(2026, 12, 6, 8, 50));
      expect(entry.rings, isTrue);
      expect(entry.detail, '10 min before · starts 09:00 · Work');
      expect(entry.event, m);
    });

    test('off, all-day and already-passed events are left out', () {
      expect(
        withEvents([
          meeting('off', alert: EventAlert.off),
          meeting('allday', allDay: true),
          ScheduleCalendarEvent(
            id: 'past',
            title: 'Past',
            start: DateTime(2026, 12, 5, 5),
            end: DateTime(2026, 12, 5, 6),
            allDay: false,
            calendarName: 'Work',
            alert: const EventAlert(enabled: true),
          ),
        ]),
        isEmpty,
      );
    });

    test('switched off from the list, it stays as an off row', () {
      final entry = withEvents(
        [meeting('m', alert: const EventAlert(enabled: false))],
        keep: {'m'},
      ).single;
      expect(entry.enabled, isFalse);
      expect(entry.nextAt, isNull);
    });

    test('an event alerting at both ends has two rows', () {
      final entries = withEvents([
        meeting(
          'm',
          alert: const EventAlert(
            enabled: true,
            endEnabled: true,
            endLeadMinutes: 5,
          ),
        ),
      ]);
      expect(entries.map((e) => e.id), ['m', 'm#end']);
      expect(entries.last.atEnd, isTrue);
      expect(entries.last.nextAt, DateTime(2026, 12, 6, 9, 55));
      expect(entries.last.detail, '5 min before end · ends 10:00 · Work');
    });

    test('the Reminders filter includes calendar events', () {
      expect(AlarmFilter.reminders.admits(AlarmEntryKind.event), isTrue);
      expect(AlarmFilter.alarms.admits(AlarmEntryKind.event), isFalse);
    });
  });

  group('end reminders', () {
    List<AlarmEntry> withTask(dynamic task, {Set<String> keep = const {}}) =>
        buildAlarmEntries(
          alarms: const [],
          timers: const [],
          days: [
            dayPlanFixture(date: tomorrow, tasks: [task]),
          ],
          now: now,
          keepIds: keep,
        );

    test('a task reminding at both ends has two rows', () {
      final entries = withTask(
        taskFixture(
          id: 'deep',
          startTime: '09:00',
          endTime: '11:00',
          reminderEnabled: true,
        ).copyWith(endReminderEnabled: true, endReminderLeadMinutes: 5),
      );

      expect(entries.map((e) => e.id), ['deep', 'deep#end']);
      final end = entries.last;
      expect(end.atEnd, isTrue);
      expect(end.nextAt, DateTime(2026, 12, 6, 10, 55));
      expect(end.detail, '5 min before end · ends 11:00');
    });

    test('switched off from the list, the end row stays, off', () {
      final entries = withTask(
        taskFixture(id: 'deep', startTime: '09:00', endTime: '11:00'),
        keep: {'deep#end'},
      );
      expect(entries.single.id, 'deep#end');
      expect(entries.single.enabled, isFalse);
    });
  });
}
