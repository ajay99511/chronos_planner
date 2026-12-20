import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/features/schedule/ui/calendar_events_strip.dart';

class _Events implements ScheduleCalendarEvents {
  _Events(this.events);
  final List<ScheduleCalendarEvent> events;

  final List<String> opened = [];

  @override
  List<ScheduleCalendarEvent> on(DateTime date) => events;

  @override
  Future<void> open(ScheduleCalendarEvent event) async => opened.add(event.id);
}

void main() {
  final day = DateTime(2026, 12, 18);
  ScheduleCalendarEvent event(String id, {bool allDay = false}) =>
      ScheduleCalendarEvent(
        id: id,
        title: 'Event $id',
        start: DateTime(2026, 12, 18, 9),
        end: DateTime(2026, 12, 18, 10),
        allDay: allDay,
        calendarName: 'Work',
        accountName: 'me@work.example',
      );

  Future<void> pump(WidgetTester tester, Widget child) => tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(body: child),
        ),
      );

  testWidgets('nothing when calendars are not registered', (tester) async {
    await pump(tester, CalendarEventsStrip(date: day));
    expect(find.byType(Text), findsNothing);
  });

  testWidgets('shows each event with its time and account', (tester) async {
    await pump(
      tester,
      Provider<ScheduleCalendarEvents>.value(
        value: _Events([event('a', allDay: true), event('b')]),
        child: CalendarEventsStrip(date: day),
      ),
    );

    expect(find.text('Event a'), findsOneWidget);
    expect(
      find.textContaining('All day · Work · me@work.example'),
      findsOneWidget,
    );
    expect(find.textContaining('9:00'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('Calendar event: Event b')),
      findsOneWidget,
    );
  });

  testWidgets('tapping an event opens it in the calendar', (tester) async {
    final events = _Events([event('a'), event('b')]);
    await pump(
      tester,
      Provider<ScheduleCalendarEvents>.value(
        value: events,
        child: CalendarEventsStrip(date: day),
      ),
    );

    await tester.tap(find.byKey(const Key('calendar-event-b')));
    await tester.pump();

    expect(events.opened, ['b']);
  });

  testWidgets('a busy day collapses the rest', (tester) async {
    await pump(
      tester,
      Provider<ScheduleCalendarEvents>.value(
        value: _Events([for (var i = 0; i < 6; i++) event('$i')]),
        child: CalendarEventsStrip(date: day),
      ),
    );

    expect(find.textContaining('Event '), findsNWidgets(4));
    expect(find.text('+2 more in your calendar'), findsOneWidget);
  });
}
