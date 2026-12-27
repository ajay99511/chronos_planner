import 'package:chronosky/features/notifications/services/scheduled_notification.dart';
import 'package:chronosky/features/task_reminders/services/task_reminders.dart';
import 'package:chronosky/persistence/local/app_database.dart';
import 'package:chronosky/features/schedule/data/day_plan_model.dart' as domain;
import 'package:chronosky/features/schedule/data/task_model.dart' as domain;
import 'package:chronosky/features/schedule/data/local_schedule_repository.dart';
import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// `watchUpcomingDays` against a real SQLite database.
///
/// ## Why this is the test that was missing
/// This query is the entire link between "the user changed a task" and "the OS
/// notification schedule was updated". Everything on either side of it is
/// covered: the projection rules are pure and unit-tested, and
/// `NotificationCoordinator` is tested against a hand-fed stream.
///
/// But a hand-fed stream proves nothing about whether drift actually *emits*.
/// The query is raw SQL with a hand-written `readsFrom` set, and if either were
/// wrong — a typo in the join, the wrong tables named — then completing a task
/// would simply never cancel its reminder, and no other test in the repo could
/// tell. A mock cannot confirm this, because the mock is what emits.
void main() {
  late AppDatabase db;
  late LocalScheduleRepository repository;

  setUp(() {
    db = AppDatabase.forTesting(DatabaseConnection(NativeDatabase.memory()));
    repository = LocalScheduleRepository(db.dayPlanDao, db.taskDao);
  });

  tearDown(() async {
    await db.close();
  });

  DateTime today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  domain.Task task({
    String id = 't1',
    String start = '23:30',
    bool completed = false,
    bool reminderEnabled = true,
  }) =>
      domain.Task(
        id: id,
        title: 'Deep work',
        startTime: start,
        endTime: '23:59',
        type: domain.TaskType.work,
        completed: completed,
        reminderEnabled: reminderEnabled,
      );

  /// Creates today's plan row and returns its id.
  Future<String> seedToday() async {
    await repository.getUpcomingDays(1);
    final plans = await db.dayPlanDao.getDayPlansFrom(today(), 1);
    return plans.single.id;
  }

  group('emission', () {
    test('emits once the window is subscribed', () async {
      await seedToday();

      final first = await repository.watchUpcomingDays(7).first;

      expect(first, isA<List<domain.DayPlan>>());
    });

    test('re-emits when a task is added', () async {
      await seedToday();
      final emissions = <List<domain.DayPlan>>[];
      final sub = repository.watchUpcomingDays(7).listen(emissions.add);
      addTearDown(sub.cancel);
      await pumpEventQueue();

      await repository.addTaskToDate(today(), task());
      await pumpEventQueue();

      expect(emissions.length, greaterThanOrEqualTo(2));
      expect(emissions.last.single.tasks.single.id, 't1');
    });

    test('re-emits when a task is completed', () async {
      // The one that matters: completing a task is how a reminder gets
      // cancelled, and it only works if this query notices an UPDATE.
      final planId = await seedToday();
      await repository.addTaskToDate(today(), task());

      final emissions = <List<domain.DayPlan>>[];
      final sub = repository.watchUpcomingDays(7).listen(emissions.add);
      addTearDown(sub.cancel);
      await pumpEventQueue();
      expect(emissions.last.single.tasks.single.completed, isFalse);

      await repository.updateTask(planId, 't1', task(completed: true));
      await pumpEventQueue();

      expect(emissions.last.single.tasks.single.completed, isTrue);
    });

    test('re-emits when a task is deleted', () async {
      final planId = await seedToday();
      await repository.addTaskToDate(today(), task());

      final emissions = <List<domain.DayPlan>>[];
      final sub = repository.watchUpcomingDays(7).listen(emissions.add);
      addTearDown(sub.cancel);
      await pumpEventQueue();

      await repository.deleteTask(planId, 't1');
      await pumpEventQueue();

      // The day drops out entirely once it holds no tasks: this query is
      // read-only and omits empty days, which is documented on the interface.
      expect(emissions.last, isEmpty);
    });
  });

  group('what it carries', () {
    test('reminder fields survive the round trip', () async {
      // The columns are new in schema v11; a mapper that dropped them would
      // leave every reminder looking switched off to the scheduler.
      await seedToday();
      await repository.addTaskToDate(
        today(),
        domain.Task(
          id: 't1',
          title: 'Deep work',
          startTime: '23:30',
          endTime: '23:59',
          type: domain.TaskType.work,
          reminderEnabled: true,
          reminderLeadMinutes: 30,
        ),
      );

      final days = await repository.watchUpcomingDays(7).first;
      final loaded = days.single.tasks.single;

      expect(loaded.reminderEnabled, isTrue);
      expect(loaded.reminderLeadMinutes, 30);
    });

    test('the emitted week projects into a reminder', () async {
      // End to end through the real query: a stored task comes back out as a
      // notification the OS could hold.
      await seedToday();
      await repository.addTaskToDate(today(), task(start: '23:30'));

      final days = await repository.watchUpcomingDays(7).first;
      final reminders = reminderNotifications(
        days,
        DateTime(today().year, today().month, today().day, 8),
      );

      expect(reminders, hasLength(1));
      expect(reminders.single.kind, ScheduledNotificationKind.reminder);
      expect(reminders.single.ownerId, 't1');
    });

    test('a completed task projects to nothing', () async {
      final planId = await seedToday();
      await repository.addTaskToDate(today(), task());
      await repository.updateTask(planId, 't1', task(completed: true));

      final days = await repository.watchUpcomingDays(7).first;

      expect(
        reminderNotifications(
          days,
          DateTime(today().year, today().month, today().day, 8),
        ),
        isEmpty,
      );
    });
  });
}
