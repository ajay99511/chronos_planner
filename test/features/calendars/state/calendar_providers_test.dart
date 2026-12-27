import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:chronosky/core/logger.dart';
import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/features/calendars/services/device_calendars.dart';
import 'package:chronosky/features/calendars/state/calendar_providers.dart';
import 'package:chronosky/features/calendars/state/phone_calendars_provider.dart';
import 'package:chronosky/features/schedule/ui/calendar_events.dart';
import 'package:chronosky/features/schedule/ui/schedule_task_list.dart';
import 'package:chronosky/features/schedule/ui/task_card.dart';

import '../../../helpers/fake_device_calendars.dart';

/// The wiring the app uses, end to end: the schedule's day list reading the
/// calendars feature through the seam. The first version passed every unit
/// test and threw on the real schedule; this is the test that would have
/// caught it.
void main() {
  final today = DateTime.now();
  final day = DateTime(today.year, today.month, today.day);

  testWidgets('the schedule shows events once calendars are connected',
      (tester) async {
    final phone = FakeDeviceCalendars(
      calendars: const [PhoneCalendar(id: 'w', name: 'Work')],
      events: [
        PhoneCalendarEvent(
          id: 'standup',
          calendarId: 'w',
          title: 'Standup',
          start: day.add(const Duration(hours: 9)),
          end: day.add(const Duration(hours: 10)),
          allDay: false,
        ),
      ],
    );
    late BuildContext context;
    await tester.pumpWidget(
      MultiProvider(
        providers: calendarProviders(
          device: phone,
          logger: const NoOpLogger(),
        ),
        child: MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: Builder(
              builder: (c) {
                context = c;
                return TaskListArea(
                  tasks: const [],
                  events: maybeCalendarEvents(c)?.on(day) ?? const [],
                  day: day,
                  dayLabel: 'Today',
                  viewMode: TaskCardViewMode.card,
                  actions: TaskActions(
                    onToggle: (_) {},
                    onDelete: (_) {},
                    onEdit: (_) {},
                    onDuplicate: (_) {},
                    onTap: (_) {},
                  ),
                  onSwipe: (_) {},
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Standup'), findsNothing, reason: 'off until asked');

    await context.read<PhoneCalendarsProvider>().connect();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Standup'), findsOneWidget);
  });
}
