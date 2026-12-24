import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/domain/event_alert.dart';
import 'package:chronosky/domain/reminder_style.dart';
import 'package:chronosky/features/schedule/ui/calendar_event_card.dart';
import 'package:chronosky/features/schedule/ui/calendar_event_sheet.dart';
import 'package:chronosky/features/schedule/ui/calendar_events.dart';
import 'package:chronosky/features/schedule/ui/schedule_task_list.dart';
import 'package:chronosky/features/schedule/ui/task_card.dart';

import '../../../helpers/mocks.dart';

class _Events implements ScheduleCalendarEvents {
  _Events(this.events);
  List<ScheduleCalendarEvent> events;

  final List<String> opened = [];
  final List<(String, EventAlert?)> alertsSet = [];

  @override
  List<ScheduleCalendarEvent> on(DateTime date) => events;

  @override
  Future<void> open(ScheduleCalendarEvent event) async => opened.add(event.id);

  @override
  Future<void> setAlert(ScheduleCalendarEvent event, EventAlert? alert) async =>
      alertsSet.add((event.id, alert));

  @override
  void showRange(DateTime from, DateTime to) {}
}

void main() {
  final day = DateTime(2026, 12, 18);
  ScheduleCalendarEvent event(
    String id, {
    int hour = 9,
    bool allDay = false,
    EventAlert alert = EventAlert.off,
    bool custom = false,
    DateTime? start,
  }) =>
      ScheduleCalendarEvent(
        id: id,
        title: 'Event $id',
        start: start ?? DateTime(2026, 12, 18, hour),
        end: DateTime(2026, 12, 18, hour + 1),
        allDay: allDay,
        calendarId: 'w',
        calendarName: 'Work',
        accountName: 'me@work.example',
        alert: alert,
        alertIsCustom: custom,
      );

  Future<void> pump(WidgetTester tester, Widget child) => tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(body: child),
        ),
      );

  group('eventTimeLabel', () {
    test('uses the tasks\' 24-hour form', () {
      expect(eventTimeLabel(event('a', hour: 14), day), '14:00 - 15:00');
    });

    test('all day, and "until" for one begun the day before', () {
      expect(eventTimeLabel(event('a', allDay: true), day), 'All day');
      expect(
        eventTimeLabel(event('a', start: DateTime(2026, 12, 17, 22)), day),
        'Until 10:00',
      );
    });
  });

  group('mergeDayEntries', () {
    final tasks = [
      taskFixture(id: 't8', startTime: '08:00', endTime: '09:00'),
      taskFixture(id: 't10', startTime: '10:00', endTime: '11:00'),
    ];
    String label(DayEntry e) => switch (e) {
          TaskEntry(:final task) => task.id,
          EventEntry(:final event) => event.id,
        };

    test('puts events between the tasks around them, all-day first', () {
      final merged = mergeDayEntries(
        tasks,
        [event('e11', hour: 11), event('e9'), event('all', allDay: true)],
        day,
      );
      expect(merged.map(label), ['all', 't8', 'e9', 't10', 'e11']);
    });

    test('follows a latest-first task order', () {
      final merged = mergeDayEntries(
        tasks.reversed.toList(),
        [event('e9'), event('e11', hour: 11)],
        day,
        descending: true,
      );
      expect(merged.map(label), ['e11', 't10', 'e9', 't8']);
    });
  });

  group('CalendarEventCard', () {
    testWidgets('reads like a task: title, time, calendar and reminder',
        (tester) async {
      await pump(
        tester,
        CalendarEventCard(
          event: event(
            'a',
            alert: const EventAlert(
              enabled: true,
              leadMinutes: 10,
              style: ReminderStyle.ring,
            ),
          ),
          day: day,
          onTap: () {},
        ),
      );

      expect(find.text('Event a'), findsOneWidget);
      expect(find.text('09:00 - 10:00'), findsOneWidget);
      expect(find.text('WORK'), findsOneWidget);
      expect(find.text('10M'), findsOneWidget);
      expect(find.byIcon(Icons.alarm_rounded), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          RegExp('Calendar event: Event a, 09:00 - 10:00, .*rings 10 minutes'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('shows an end pill for an end reminder', (tester) async {
      await pump(
        tester,
        CalendarEventCard(
          event: event(
            'a',
            alert: const EventAlert(enabled: false, endEnabled: true),
          ),
          day: day,
          onTap: () {},
        ),
      );
      expect(find.text('AT END'), findsOneWidget);
      expect(find.byIcon(Icons.flag_rounded), findsOneWidget);
    });

    testWidgets('has no done checkbox', (tester) async {
      await pump(
        tester,
        CalendarEventCard(event: event('a'), day: day, onTap: () {}),
      );
      expect(find.byIcon(Icons.radio_button_unchecked_rounded), findsNothing);
    });

    for (final mode in TaskCardViewMode.values) {
      testWidgets('taps through in ${mode.name} view', (tester) async {
        var taps = 0;
        await pump(
          tester,
          CalendarEventCard(
            event: event('a'),
            day: day,
            viewMode: mode,
            onTap: () => taps++,
          ),
        );
        await tester.tap(find.byKey(const Key('calendar-event-a')));
        expect(taps, 1);
      });
    }
  });

  group('TaskListArea', () {
    TaskActions actions() => TaskActions(
          onToggle: (_) {},
          onDelete: (_) {},
          onEdit: (_) {},
          onDuplicate: (_) {},
          onTap: (_) {},
        );

    testWidgets('a day with only events is not empty', (tester) async {
      await pump(
        tester,
        TaskListArea(
          tasks: const [],
          events: [event('a')],
          day: day,
          dayLabel: 'Friday',
          viewMode: TaskCardViewMode.card,
          actions: actions(),
          onSwipe: (_) {},
        ),
      );
      expect(find.text('Event a'), findsOneWidget);
      expect(find.textContaining('No plans'), findsNothing);
    });

    testWidgets('tapping an event hands it over', (tester) async {
      ScheduleCalendarEvent? tapped;
      await pump(
        tester,
        TaskListArea(
          tasks: [taskFixture()],
          events: [event('a', hour: 13)],
          day: day,
          dayLabel: 'Friday',
          viewMode: TaskCardViewMode.list,
          actions: actions(),
          onSwipe: (_) {},
          onEventTap: (e) => tapped = e,
        ),
      );
      await tester.tap(find.byKey(const Key('calendar-event-a')));
      expect(tapped?.id, 'a');
    });
  });

  group('CalendarEventSheet', () {
    // Far enough ahead that a reminder can always still fire.
    final future = DateTime.now().add(const Duration(days: 2));
    final upcoming = ScheduleCalendarEvent(
      id: 'u',
      title: 'Planning',
      start: future,
      end: future.add(const Duration(hours: 1)),
      allDay: false,
      calendarId: 'w',
      calendarName: 'Work',
    );

    Future<_Events> open(WidgetTester tester, ScheduleCalendarEvent e) async {
      final events = _Events([e]);
      await tester.pumpWidget(
        Provider<ScheduleCalendarEvents>.value(
          value: events,
          child: MaterialApp(
            theme: AppTheme.dark,
            home: Scaffold(
              body: CalendarEventSheet(
                event: e,
                day: e.start,
                events: events,
              ),
            ),
          ),
        ),
      );
      return events;
    }

    testWidgets('turning the reminder on sets this event\'s own',
        (tester) async {
      final events = await open(tester, upcoming);
      expect(find.textContaining('From Work\'s default'), findsOneWidget);

      await tester.tap(find.byKey(const Key('event-alert-switch')));
      await tester.pumpAndSettle();

      expect(events.alertsSet.single.$1, 'u');
      expect(events.alertsSet.single.$2?.enabled, isTrue);
      expect(find.byKey(const Key('event-alert-use-default')), findsOneWidget);
    });

    testWidgets('going back to the calendar\'s default clears the override',
        (tester) async {
      final events = await open(
        tester,
        ScheduleCalendarEvent(
          id: 'u',
          title: 'Planning',
          start: future,
          end: future.add(const Duration(hours: 1)),
          allDay: false,
          calendarName: 'Work',
          alert: const EventAlert(enabled: true),
          alertIsCustom: true,
        ),
      );

      await tester.ensureVisible(
        find.byKey(const Key('event-alert-use-default')),
      );
      await tester.tap(find.byKey(const Key('event-alert-use-default')));
      await tester.pumpAndSettle();

      expect(events.alertsSet.single, ('u', null));
    });

    testWidgets('the end reminder turns on by itself', (tester) async {
      final events = await open(tester, upcoming);

      await tester.tap(find.byKey(const Key('event-alert-end-switch')));
      await tester.pumpAndSettle();

      final set = events.alertsSet.single.$2!;
      expect(set.endEnabled, isTrue);
      expect(set.enabled, isFalse);
      expect(find.text('At end'), findsOneWidget);
    });

    testWidgets('an all-day event offers no reminder, and says why',
        (tester) async {
      await open(tester, event('a', allDay: true));
      final toggle = tester.widget<Switch>(
        find.byKey(const Key('event-alert-switch')),
      );
      expect(toggle.onChanged, isNull);
      expect(find.textContaining('no start time'), findsOneWidget);
      expect(
        tester
            .widget<Switch>(find.byKey(const Key('event-alert-end-switch')))
            .onChanged,
        isNull,
      );
    });

    testWidgets('"Open in Calendar" opens it there', (tester) async {
      final events = await open(tester, upcoming);
      await tester.ensureVisible(
        find.byKey(const Key('event-open-in-calendar')),
      );
      await tester.tap(find.byKey(const Key('event-open-in-calendar')));
      await tester.pump();
      expect(events.opened, ['u']);
    });
  });
}
