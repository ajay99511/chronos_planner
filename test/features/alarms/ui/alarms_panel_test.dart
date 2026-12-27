import 'dart:async';

import 'package:chronosky/core/result.dart';
import 'package:chronosky/features/schedule/data/day_plan_model.dart';
import 'package:chronosky/features/schedule/data/task_model.dart';
import 'package:chronosky/features/workspace/data/todo_item_model.dart';
import 'package:chronosky/features/workspace/state/todo_provider.dart';
import 'package:chronosky/features/alarms/ui/alarms_panel.dart';
import 'package:chronosky/domain/event_alert.dart';
import 'package:chronosky/domain/reminder_style.dart';
import 'package:chronosky/features/schedule/ui/calendar_events.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';

import '../../../helpers/mocks.dart';
import '../../../helpers/widget_harness.dart';

/// The Alarms list as the user meets it: alarms and task reminders side by
/// side, each with a working switch, narrowed by the filter chips.
class _Calendar implements ScheduleCalendarEvents {
  _Calendar(this.event);
  final ScheduleCalendarEvent event;
  final List<EventAlert?> set = [];

  @override
  List<ScheduleCalendarEvent> on(DateTime date) =>
      DateUtils.isSameDay(date, event.start) ? [event] : const [];

  @override
  Future<void> open(ScheduleCalendarEvent event) async {}

  @override
  Future<void> setAlert(ScheduleCalendarEvent event, EventAlert? alert) async =>
      set.add(alert);

  @override
  void showRange(DateTime from, DateTime to) {}
}

void main() {
  setUpAll(registerCommonFallbacks);

  late MockTodoRepository todoRepo;
  late MockScheduleRepository scheduleRepo;
  late StreamController<List<TodoItem>> alarmStream;

  final tomorrow = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    DateTime.now().day + 1,
  );

  TodoItem alarm({
    String id = 'wake',
    required DateTime at,
    bool enabled = true,
  }) =>
      TodoItem(
        id: id,
        title: 'Wake up',
        createdAt: DateTime(2026, 1, 1),
        itemType: TodoItemType.alarm,
        scheduledAt: at,
        enabled: enabled,
      );

  Future<void> pump(
    WidgetTester tester, {
    List<TodoItem> alarms = const [],
    ScheduleCalendarEvents? calendar,
  }) async {
    todoRepo = MockTodoRepository();
    scheduleRepo = MockScheduleRepository();
    stubTodoRepoEmpty(todoRepo);
    alarmStream = StreamController<List<TodoItem>>.broadcast();
    addTearDown(alarmStream.close);
    when(() => todoRepo.watchByType(TodoItemType.alarm))
        .thenAnswer((_) => Stream.value(alarms));

    final days = sevenEmptyDays();
    final withTask = [
      for (final day in days)
        day.date == tomorrow
            ? DayPlan(
                id: day.id,
                date: day.date,
                tasks: [
                  taskFixture(
                    id: 'deep',
                    title: 'Deep work',
                    startTime: '09:30',
                    endTime: '11:00',
                    reminderEnabled: true,
                    reminderLeadMinutes: 15,
                  ),
                ],
              )
            : day,
    ];
    stubScheduleRepoSuccess(scheduleRepo, days: withTask);
    final templateRepo = MockTemplateRepository();
    final prefRepo = MockPreferenceRepository();
    stubTemplateAndPrefsSuccess(templateRepo, prefRepo);

    final schedule = scheduleProviderWith(
      scheduleRepo: scheduleRepo,
      templateRepo: templateRepo,
      prefRepo: prefRepo,
    );
    addTearDown(schedule.dispose);
    final todos = TodoProvider(todoRepo, prefRepo: prefRepo);
    addTearDown(todos.dispose);

    await pumpWithProviders(
      tester,
      ChangeNotifierProvider<TodoProvider>.value(
        value: todos,
        child: calendar == null
            ? const Scaffold(body: AlarmsPanel())
            : Provider<ScheduleCalendarEvents>.value(
                value: calendar,
                child: const Scaffold(body: AlarmsPanel()),
              ),
      ),
      scheduleProvider: schedule,
      surfaceSize: const Size(411, 900),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('an alarm and a task reminder are listed together, labelled',
      (tester) async {
    await pump(
      tester,
      alarms: [alarm(at: tomorrow.add(const Duration(hours: 7)))],
    );

    expect(find.byKey(const Key('alarm-entry-alarm-wake')), findsOneWidget);
    expect(find.byKey(const Key('alarm-entry-reminder-deep')), findsOneWidget);
    expect(find.text('Alarm'), findsOneWidget);
    expect(find.text('Reminder · Notifies'), findsOneWidget);
    expect(find.text('TOMORROW'), findsOneWidget);
  });

  testWidgets('the filter chips narrow the list to one kind', (tester) async {
    await pump(
      tester,
      alarms: [alarm(at: tomorrow.add(const Duration(hours: 7)))],
    );

    await tester.tap(find.byKey(const Key('alarm-filter-reminders')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('alarm-entry-alarm-wake')), findsNothing);
    expect(find.byKey(const Key('alarm-entry-reminder-deep')), findsOneWidget);
  });

  testWidgets('switching a reminder off saves the task and keeps its row',
      (tester) async {
    await pump(tester);

    await tester.tap(find.byKey(const Key('alarm-toggle-deep')));
    await tester.pumpAndSettle();

    final saved = verify(
      () => scheduleRepo.updateTask(any(), 'deep', captureAny()),
    ).captured.single as Task;
    expect(saved.reminderEnabled, isFalse);
    expect(find.byKey(const Key('alarm-entry-reminder-deep')), findsOneWidget);
  });

  testWidgets('switching on a passed one-shot alarm sets it for next time',
      (tester) async {
    final yesterday = tomorrow.subtract(const Duration(days: 2));
    await pump(
      tester,
      alarms: [
        alarm(at: yesterday.add(const Duration(hours: 7)), enabled: false),
      ],
    );

    await tester.tap(find.byKey(const Key('alarm-toggle-wake')));
    await tester.pumpAndSettle();

    final saved = verify(() => todoRepo.updateTodo(captureAny()))
        .captured
        .single as TodoItem;
    expect(saved.enabled, isTrue);
    expect(saved.scheduledAt!.isAfter(DateTime.now()), isTrue);
    expect(saved.scheduledAt!.hour, 7);
  });

  testWidgets('editing an alarm can make it repeat', (tester) async {
    await pump(
      tester,
      alarms: [alarm(at: tomorrow.add(const Duration(hours: 7)))],
    );
    when(() => todoRepo.updateTodo(any()))
        .thenAnswer((_) async => const Success(null));

    await tester.tap(find.text('Wake up'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Weekdays'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('alarm-edit-save')));
    await tester.tap(find.byKey(const Key('alarm-edit-save')));
    await tester.pumpAndSettle();

    final saved = verify(() => todoRepo.updateTodo(captureAny()))
        .captured
        .single as TodoItem;
    expect(saved.repeatDays, 0x1f);
    expect(saved.scheduledAt!.hour, 7);
  });

  testWidgets(
      "a calendar event's reminder is listed, and its switch "
      "sets that event's own", (tester) async {
    final calendar = _Calendar(
      ScheduleCalendarEvent(
        id: 'standup',
        title: 'Standup',
        start: tomorrow.add(const Duration(hours: 10)),
        end: tomorrow.add(const Duration(hours: 11)),
        allDay: false,
        calendarName: 'Work',
        alert: const EventAlert(enabled: true, style: ReminderStyle.ring),
      ),
    );
    await pump(tester, calendar: calendar);

    expect(find.text('Standup'), findsOneWidget);
    expect(find.text('Calendar · Rings'), findsOneWidget);

    await tester.tap(find.byKey(const Key('alarm-toggle-standup')));
    await tester.pumpAndSettle();

    expect(calendar.set.single?.enabled, isFalse);
    expect(calendar.set.single?.rings, isFalse);
  });
}
