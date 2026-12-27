import 'package:chronosky/core/logger.dart';
import 'package:chronosky/core/result.dart';
import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/features/analytics/state/analytics_provider.dart';
import 'package:chronosky/features/notifications/services/notification_coordinator.dart';
import 'package:chronosky/features/notifications/services/scheduled_notifier.dart';
import 'package:chronosky/features/purchases/data/purchase_model.dart';
import 'package:chronosky/features/purchases/data/store_policy.dart';
import 'package:chronosky/features/purchases/state/purchase_provider.dart';
import 'package:chronosky/features/purchases/state/store_policy_provider.dart';
import 'package:chronosky/features/schedule/data/day_plan_model.dart';
import 'package:chronosky/features/schedule/data/task_model.dart';
import 'package:chronosky/features/schedule/state/schedule_state_provider.dart';
import 'package:chronosky/features/work_plans/data/default_plan_templates.dart';
import 'package:chronosky/features/workspace/data/todo_item_model.dart';
import 'package:chronosky/features/workspace/state/todo_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/fake_purchase_repository.dart';
import '../../helpers/fake_store_policy_repository.dart';
import '../../helpers/mocks.dart';
import '../../helpers/widget_harness.dart';

// Everything the store screenshots show, invented: no real people, stores,
// brands or receipts (AGENTS.md, private data). Dates are relative to the
// day the snapshots are made, so deadlines always read as "in 5 days".

DateTime get _today {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

/// A full, believable day: some done, some ahead, reminders armed.
List<Task> _tasksFor(int dayOffset) {
  // Insights counts the whole visible week. A believable good week: most of
  // it done, today under way.
  final tasks = _plannedFor(dayOffset);
  if (dayOffset == 0) return tasks;
  return [
    for (final (i, task) in tasks.indexed)
      i == 0 && dayOffset == 3 ? task : task.copyWith(completed: true),
  ];
}

List<Task> _plannedFor(int dayOffset) {
  Task t(
    String id,
    String title,
    String start,
    String end,
    TaskType type, {
    bool done = false,
    bool reminder = false,
    TaskPriority priority = TaskPriority.medium,
    TaskEnergyLevel energy = TaskEnergyLevel.medium,
    String description = '',
  }) =>
      Task(
        id: '$id-$dayOffset',
        title: title,
        startTime: start,
        endTime: end,
        type: type,
        completed: done,
        priority: priority,
        energyLevel: energy,
        description: description,
        reminderEnabled: reminder,
        reminderLeadMinutes: 10,
      );

  switch (dayOffset) {
    case 0:
      return [
        t(
          'run',
          'Morning run',
          '06:45',
          '07:30',
          TaskType.health,
          done: true,
          energy: TaskEnergyLevel.high,
        ),
        t(
          'deep',
          'Deep work: launch plan',
          '09:00',
          '11:00',
          TaskType.work,
          reminder: true,
          priority: TaskPriority.high,
          energy: TaskEnergyLevel.high,
        ),
        t(
          'review',
          'Design review with Maya',
          '11:30',
          '12:15',
          TaskType.work,
          reminder: true,
        ),
        t(
          'walk',
          'Lunch walk in the park',
          '13:00',
          '13:30',
          TaskType.health,
          energy: TaskEnergyLevel.low,
        ),
        t(
          'write',
          'Write chapter three',
          '15:00',
          '16:30',
          TaskType.personal,
          reminder: true,
          priority: TaskPriority.high,
        ),
        t(
          'guitar',
          'Guitar practice',
          '19:00',
          '19:45',
          TaskType.leisure,
          reminder: true,
          energy: TaskEnergyLevel.low,
        ),
      ];
    case 1:
      return [
        t('yoga', 'Sunrise yoga', '07:00', '07:40', TaskType.health),
        t(
          'sprint',
          'Sprint planning',
          '10:00',
          '11:00',
          TaskType.work,
          reminder: true,
        ),
        t('read', 'Read for 30 minutes', '21:00', '21:30', TaskType.leisure),
      ];
    case 2:
      return [
        t('gym', 'Strength training', '07:00', '08:00', TaskType.health),
        t(
          'client',
          'Client call: Orion team',
          '14:00',
          '15:00',
          TaskType.work,
          reminder: true,
        ),
      ];
    case 4:
      return [
        t('market', "Farmers' market", '09:30', '10:30', TaskType.personal),
        t('hike', 'Hike Ridgeback trail', '13:00', '16:00', TaskType.leisure),
      ];
    default:
      return [
        t('focus', 'Focus block', '09:00', '11:00', TaskType.work),
      ];
  }
}

List<DayPlan> _week(DateTime from) => [
      for (var i = 0; i < 7; i++)
        DayPlan(
          id: 'day-$i-${from.day}',
          date: from.add(Duration(days: i)),
          tasks: _tasksFor(from.difference(_today).inDays + i),
        ),
    ];

/// Ninety days of finished tasks, clustered in the mornings and mid
/// afternoon, so the energy chart has a shape worth showing.
List<Task> _history() {
  final hours = [6, 7, 7, 9, 9, 9, 10, 10, 10, 10, 11, 14, 15, 15, 16, 19];
  return [
    for (var d = 0; d < 40; d++)
      for (final (i, h) in hours.indexed)
        if ((d + i) % 3 != 0)
          Task(
            id: 'h-$d-$i',
            title: 'Done',
            startTime: '${h.toString().padLeft(2, '0')}:00',
            endTime: '${(h + 1).toString().padLeft(2, '0')}:00',
            type: TaskType.values[i % TaskType.values.length],
            completed: true,
          ),
  ];
}

List<Purchase> _purchases() {
  final today = CalendarDate.fromDateTime(_today);
  final now = DateTime.now();
  Purchase p(
    String id,
    String item,
    String store,
    int daysAgo, {
    int? window,
    PolicyLength? warranty,
    int? cents,
    String? receipt,
    PurchaseStatus status = PurchaseStatus.open,
  }) =>
      Purchase(
        id: id,
        itemName: item,
        store: store,
        startDate: today.addDays(-daysAgo),
        returnWindowDays: window,
        warranty: warranty,
        priceCents: cents,
        receiptId: receipt,
        status: status,
        createdAt: now,
        updatedAt: now,
      );

  return [
    p(
      'shoes',
      'Trail running shoes',
      'Pinecrest Outdoors',
      25,
      window: 30,
      cents: 12900,
    ),
    p(
      'phones',
      'Noise-cancelling headphones',
      'Northwind Electronics',
      9,
      window: 30,
      warranty: const PolicyLength(1, DurationUnit.year),
      cents: 24900,
      receipt: 'r1',
    ),
    p(
      'charger',
      'Fast charger, 65 W',
      'Northwind Electronics',
      9,
      window: 30,
      warranty: const PolicyLength(2, DurationUnit.year),
      cents: 3999,
      receipt: 'r1',
    ),
    p(
      'espresso',
      'Espresso machine',
      'Harbor Home',
      4,
      window: 60,
      warranty: const PolicyLength(2, DurationUnit.year),
      cents: 38900,
    ),
    p(
      'lamp',
      'Smart desk lamp',
      'Lumen & Co.',
      16,
      window: 14,
      warranty: const PolicyLength(18, DurationUnit.month),
      cents: 5900,
    ),
    p(
      'jacket',
      'Rain shell jacket',
      'Pinecrest Outdoors',
      2,
      window: 45,
      cents: 17900,
    ),
    p(
      'kettle',
      'Gooseneck kettle',
      'Harbor Home',
      120,
      warranty: const PolicyLength(3, DurationUnit.year),
      cents: 6900,
      status: PurchaseStatus.kept,
    ),
  ];
}

List<TodoItem> _todos() {
  final now = DateTime.now();
  final created = now.subtract(const Duration(days: 3));
  DateTime at(int h, int m) =>
      DateTime(now.year, now.month, now.day, h, m).add(const Duration(days: 1));
  return [
    TodoItem(
      id: 'alarm-wake',
      title: 'Wake up',
      createdAt: created,
      itemType: TodoItemType.alarm,
      scheduledAt: at(6, 30),
      repeatDays: 0x1F, // weekdays
    ),
    TodoItem(
      id: 'alarm-gym',
      title: 'Leave for the gym',
      createdAt: created,
      itemType: TodoItemType.alarm,
      scheduledAt: at(17, 45),
      repeatDays: 0x15,
    ),
    TodoItem(
      id: 'alarm-weekend',
      title: 'Weekend sleep-in',
      createdAt: created,
      itemType: TodoItemType.alarm,
      scheduledAt: at(8, 30),
      repeatDays: 0x60,
      enabled: false,
    ),
    TodoItem(
      id: 'timer-focus',
      title: 'Focus sprint',
      createdAt: created,
      itemType: TodoItemType.timer,
      durationMinutes: 25,
    ),
    TodoItem(
      id: 'timer-tea',
      title: 'Green tea',
      createdAt: created,
      itemType: TodoItemType.timer,
      durationMinutes: 3,
    ),
    TodoItem(
      id: 'list-groceries',
      title: 'Groceries',
      createdAt: created,
      itemType: TodoItemType.list,
      checklist: const [
        ChecklistItem(text: 'Oat milk', done: true),
        ChecklistItem(text: 'Blueberries', done: true),
        ChecklistItem(text: 'Sourdough loaf'),
        ChecklistItem(text: 'Basil'),
      ],
    ),
    TodoItem(
      id: 'list-trip',
      title: 'Weekend trip',
      createdAt: created,
      itemType: TodoItemType.list,
      checklist: const [
        ChecklistItem(text: 'Book the cabin', done: true),
        ChecklistItem(text: 'Pack rain gear', done: true),
        ChecklistItem(text: 'Download offline maps'),
      ],
    ),
    TodoItem(
      id: 'note-ideas',
      title: 'Launch ideas',
      description: 'Short demo video for the landing page. Ask Maya about '
          'the onboarding copy. Weekly review every Friday at four.',
      createdAt: created,
    ),
  ];
}

const _policies = [
  StorePolicy(store: 'Northwind Electronics', returnWindowDays: 30),
  StorePolicy(
    store: 'Harbor Home',
    returnWindowDays: 60,
    warranty: PolicyLength(2, DurationUnit.year),
  ),
];

/// A notifier that reports permission granted, so no "notifications are
/// off" banner covers the screenshot.
class _GrantedNotifier extends NoOpScheduledNotifier {
  const _GrantedNotifier();

  @override
  Future<bool> hasPermission() async => true;
}

/// Every provider the app needs, filled with the invented data above.
class SyntheticWorld {
  SyntheticWorld._(
    this.schedule,
    this.analytics,
    this.todos,
    this.purchases,
    this.policies,
    this.coordinator,
  );

  factory SyntheticWorld.create() {
    final scheduleRepo = MockScheduleRepository();
    final templateRepo = MockTemplateRepository();
    final prefRepo = MockPreferenceRepository();
    final todoRepo = MockTodoRepository();

    stubScheduleRepoSuccess(scheduleRepo, days: _week(_today));
    when(() => scheduleRepo.watchUpcomingDays(any()))
        .thenAnswer((_) => Stream.value(_week(_today)));
    when(() => scheduleRepo.getDaysFrom(any(), any())).thenAnswer((i) async {
      final from = i.positionalArguments[0] as DateTime;
      return Success(_week(DateTime(from.year, from.month, from.day)));
    });
    when(() => scheduleRepo.getTaskHistory(any()))
        .thenAnswer((_) async => Success(_history()));
    stubTemplateAndPrefsSuccess(templateRepo, prefRepo);
    when(() => templateRepo.getAllTemplates())
        .thenAnswer((_) async => Success(defaultPlanTemplates()));

    stubTodoRepoEmpty(todoRepo);
    final todos = _todos();
    when(todoRepo.watchTodos).thenAnswer((_) => Stream.value(todos));
    for (final type in TodoItemType.values) {
      when(() => todoRepo.watchByType(type)).thenAnswer(
        (_) => Stream.value([
          for (final t in todos)
            if (t.itemType == type) t,
        ]),
      );
    }

    final schedule = scheduleProviderWith(
      scheduleRepo: scheduleRepo,
      templateRepo: templateRepo,
      prefRepo: prefRepo,
    );
    final coordinator = NotificationCoordinator(
      sources: const [],
      logger: const NoOpLogger(),
      notifier: const _GrantedNotifier(),
    );
    final world = SyntheticWorld._(
      schedule,
      AnalyticsProvider(schedule, scheduleRepo),
      TodoProvider(todoRepo, prefRepo: prefRepo),
      PurchaseProvider(FakePurchaseRepository(_purchases())),
      StorePolicyProvider(FakeStorePolicyRepository(_policies)),
      coordinator,
    );
    addTearDown(world._dispose);
    return world;
  }

  final ScheduleStateProvider schedule;
  final AnalyticsProvider analytics;
  final TodoProvider todos;
  final PurchaseProvider purchases;
  final StorePolicyProvider policies;
  final NotificationCoordinator coordinator;

  void _dispose() {
    todos.dispose();
    purchases.dispose();
    policies.dispose();
    analytics.dispose();
    schedule.dispose();
    coordinator.dispose();
  }
}
