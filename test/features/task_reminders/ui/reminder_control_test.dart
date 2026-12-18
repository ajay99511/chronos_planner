import 'package:chronosky/core/logger.dart';
import 'package:chronosky/features/notifications/services/notification_coordinator.dart';
import 'package:chronosky/features/task_reminders/services/task_reminders.dart';
import 'package:chronosky/features/notifications/services/scheduled_notification.dart';
import 'package:chronosky/features/notifications/services/scheduled_notifier.dart';
import 'package:chronosky/domain/reminder_tone.dart';
import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/features/schedule/data/task_model.dart';
import 'package:chronosky/domain/reminder_style.dart';
import 'package:chronosky/features/task_reminders/ui/reminder_control.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../helpers/mocks.dart';

/// Records whether the control asked the OS for permission.
class _FakeNotifier implements ScheduledNotifier {
  int requestCount = 0;
  bool permitted = true;
  bool grantOnRequest = true;

  @override
  Future<void> initialise() async {}

  @override
  Future<bool> hasPermission() async => permitted;

  @override
  Future<bool> requestPermission() async {
    requestCount++;
    permitted = grantOnRequest;
    return grantOnRequest;
  }

  @override
  Future<void> sync(
    List<ScheduledNotification> items, {
    ReminderTone reminderTone = ReminderTone.fallback,
  }) async {}

  @override
  Future<void> previewReminderTone({
    required ReminderTone reminderTone,
  }) async {}

  @override
  Future<void> cancelAll() async {}
}

void main() {
  late MockTodoRepository todoRepo;
  late MockScheduleRepository scheduleRepo;
  late _FakeNotifier notifier;

  setUpAll(registerCommonFallbacks);

  setUp(() {
    todoRepo = MockTodoRepository();
    scheduleRepo = MockScheduleRepository();
    stubTodoRepoEmpty(todoRepo);
    stubScheduleRepoSuccess(scheduleRepo);
    notifier = _FakeNotifier();
  });

  /// Tomorrow, so a fixed clock time on it is always still in the future.
  ///
  /// Not `now + 2 hours` formatted as "HH:mm" on today's date: run after 22:00
  /// that wraps past midnight and lands in the past, so the control correctly
  /// disabled itself and the test failed. A flake that only appears in the
  /// evening is worse than one that always fails.
  DateTime tomorrow() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
  }

  /// A task that can still be reminded about, paired with [tomorrow].
  Task futureTask({
    bool reminderEnabled = false,
    int leadMinutes = 10,
    bool completed = false,
  }) =>
      taskFixture(
        startTime: '12:00',
        endTime: '23:59',
        completed: completed,
        reminderEnabled: reminderEnabled,
        reminderLeadMinutes: leadMinutes,
      );

  Future<List<Task>> pumpControl(
    WidgetTester tester, {
    required Task task,
    DateTime? date,
  }) async {
    final changes = <Task>[];
    final coordinator = NotificationCoordinator(
      sources: [
        alarmNotificationSource(todoRepo),
        taskReminderSource(scheduleRepo),
      ],
      logger: const NoOpLogger(),
      notifier: notifier,
    );
    addTearDown(coordinator.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<NotificationCoordinator>.value(
        value: coordinator,
        child: MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: ReminderControl(
              task: task,
              date: date ?? tomorrow(),
              onChanged: changes.add,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return changes;
  }

  group('turning a reminder on', () {
    testWidgets('reports the task with the reminder enabled', (tester) async {
      final changes = await pumpControl(tester, task: futureTask());

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      expect(changes, hasLength(1));
      expect(changes.single.reminderEnabled, isTrue);
    });

    testWidgets('asks for delivery permission at that moment', (tester) async {
      notifier.permitted = false;
      await pumpControl(tester, task: futureTask());

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      // Asked here, not at launch: this is the first point the request has a
      // reason the user can see.
      expect(notifier.requestCount, 1);
    });

    testWidgets('a refusal says the reminder will not arrive', (tester) async {
      notifier.permitted = false;
      notifier.grantOnRequest = false;
      await pumpControl(tester, task: futureTask());

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      // The setting is still saved — the user asked for it — but they are
      // told it cannot be delivered rather than left believing it is armed.
      expect(
        find.textContaining('notifications are off'),
        findsOneWidget,
      );
    });

    testWidgets('does not prompt a user who has already granted',
        (tester) async {
      await pumpControl(tester, task: futureTask());

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      expect(notifier.requestCount, 0);
      expect(find.textContaining('notifications are off'), findsNothing);
    });
  });

  group('turning a reminder off', () {
    testWidgets('keeps the chosen lead time', (tester) async {
      // So switching back on restores the user's choice instead of silently
      // resetting to the default.
      final changes = await pumpControl(
        tester,
        task: futureTask(reminderEnabled: true, leadMinutes: 30),
      );

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      expect(changes.single.reminderEnabled, isFalse);
      expect(changes.single.reminderLeadMinutes, 30);
    });

    testWidgets('does not ask for permission', (tester) async {
      notifier.permitted = false;
      await pumpControl(
        tester,
        task: futureTask(reminderEnabled: true),
      );

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      expect(notifier.requestCount, 0);
    });
  });

  group('lead time', () {
    testWidgets('choices only appear once the reminder is on', (tester) async {
      await pumpControl(tester, task: futureTask());

      expect(find.text('At start'), findsNothing);

      await pumpControl(tester, task: futureTask(reminderEnabled: true));

      expect(find.text('At start'), findsOneWidget);
    });

    testWidgets('picking one reports it', (tester) async {
      final changes = await pumpControl(
        tester,
        task: futureTask(reminderEnabled: true),
      );

      await tester.tap(find.text('30 minutes before'));
      await tester.pumpAndSettle();

      expect(changes.single.reminderLeadMinutes, 30);
      expect(changes.single.reminderEnabled, isTrue);
    });
  });

  group('a task that cannot be reminded about', () {
    testWidgets('a past task disables the switch and says why', (tester) async {
      await pumpControl(
        tester,
        task: taskFixture(startTime: '00:01', endTime: '23:59'),
        date: DateTime.now().subtract(const Duration(days: 1)),
      );

      final toggle = tester.widget<Switch>(find.byType(Switch));
      expect(toggle.onChanged, isNull);
      expect(find.textContaining('already started'), findsOneWidget);
    });

    testWidgets('a completed task says there is nothing to remind of',
        (tester) async {
      await pumpControl(
        tester,
        task: taskFixture(
          startTime: '00:01',
          endTime: '23:59',
          completed: true,
        ),
        date: DateTime.now().subtract(const Duration(days: 1)),
      );

      expect(find.textContaining('nothing to remind you of'), findsOneWidget);
    });

    testWidgets('an armed-but-past reminder does not render as on',
        (tester) async {
      // The honest-state rule: a switch showing "on" for something that can
      // never fire is worse than no switch.
      await pumpControl(
        tester,
        task: taskFixture(
          startTime: '00:01',
          endTime: '23:59',
          reminderEnabled: true,
        ),
        date: DateTime.now().subtract(const Duration(days: 1)),
      );

      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
    });
  });

  group('notify or ring', () {
    testWidgets('choosing Ring reports it and offers a song', (tester) async {
      final changes = await pumpControl(
        tester,
        task: futureTask(reminderEnabled: true),
      );
      expect(find.byKey(const Key('song-field-pick')), findsNothing);

      await tester.tap(find.text('Ring'));
      await tester.pumpAndSettle();

      expect(changes.single.reminderStyle, ReminderStyle.ring);
    });

    testWidgets("a ringing reminder shows its song, the device's by default",
        (tester) async {
      await pumpControl(
        tester,
        task: futureTask(reminderEnabled: true)
            .copyWith(reminderStyle: ReminderStyle.ring),
      );
      expect(find.text("Default · Device's alarm sound"), findsOneWidget);
      expect(find.byKey(const Key('song-field-pick')), findsOneWidget);
    });

    testWidgets('clearing the song falls back to the device sound',
        (tester) async {
      final changes = await pumpControl(
        tester,
        task: futureTask(reminderEnabled: true).copyWith(
          reminderStyle: ReminderStyle.ring,
          reminderSound: 'sounds/abc.mp3',
        ),
      );
      expect(find.text('Your song'), findsOneWidget);

      await tester.tap(find.byKey(const Key('song-field-clear')));
      await tester.pumpAndSettle();

      expect(changes.single.reminderSound, '');
      expect(changes.single.reminderStyle, ReminderStyle.ring);
    });
  });
}
