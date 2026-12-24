import 'dart:async';
import 'package:chronosky/core/result.dart';
import 'package:chronosky/core/logger.dart';
import 'package:chronosky/features/schedule/data/day_plan_model.dart';
import 'package:chronosky/features/work_plans/data/default_plan_templates.dart';
import 'package:chronosky/features/schedule/data/task_model.dart';
import 'package:chronosky/features/work_plans/data/plan_template_model.dart';
import 'package:chronosky/features/schedule/data/schedule_repository.dart';
import 'package:chronosky/features/work_plans/data/template_repository.dart';
import 'package:chronosky/persistence/preference_repository.dart';
import 'package:chronosky/features/schedule/state/schedule_state_provider.dart';
import 'package:chronosky/features/settings/state/settings_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockScheduleRepo extends Mock implements ScheduleRepository {}

class MockTemplateRepo extends Mock implements TemplateRepository {}

class MockPrefRepo extends Mock implements PreferenceRepository {}

class MockLogger extends Mock implements Logger {}

class FakeTask extends Fake implements Task {}

class FakeTemplate extends Fake implements PlanTemplate {}

void main() {
  late ScheduleStateProvider provider;
  late MockScheduleRepo mockScheduleRepo;
  late MockTemplateRepo mockTemplateRepo;
  late MockPrefRepo mockPrefRepo;
  late MockLogger mockLogger;

  setUpAll(() {
    registerFallbackValue(FakeTask());
    registerFallbackValue(FakeTemplate());
    registerFallbackValue(DateTime.now());
    registerFallbackValue(<Task>[]);
  });

  setUp(() {
    mockScheduleRepo = MockScheduleRepo();
    mockTemplateRepo = MockTemplateRepo();
    mockPrefRepo = MockPrefRepo();
    mockLogger = MockLogger();

    // Default successes
    when(() => mockScheduleRepo.getUpcomingDays(any())).thenAnswer(
      (_) async =>
          Success([DayPlan(id: 'd1', date: DateTime.now(), tasks: [])]),
    );
    when(() => mockTemplateRepo.getAllTemplates()).thenAnswer(
      (_) async => const Success(<PlanTemplate>[]),
    ); // Non-const for mutability
    when(() => mockPrefRepo.get(any()))
        .thenAnswer((_) async => const Success(null));
    when(() => mockPrefRepo.set(any(), any()))
        .thenAnswer((_) async => const Success(null));
    when(() => mockTemplateRepo.addTemplate(any()))
        .thenAnswer((_) async => const Success(null));
  });

  group('ScheduleStateProvider', () {
    test('initial data load populates weekPlan', () async {
      provider = ScheduleStateProvider(
        scheduleRepo: mockScheduleRepo,
        templateRepo: mockTemplateRepo,
        prefRepo: mockPrefRepo,
        logger: mockLogger,
      );

      await provider.loadData();

      expect(provider.weekPlan.length, 1);
      expect(provider.weekPlan[0].id, 'd1');
    });

    test('addTask optimistically updates UI', () async {
      final now = DateTime.now();
      final day = DayPlan(id: 'd1', date: now, tasks: []);
      when(() => mockScheduleRepo.getUpcomingDays(any()))
          .thenAnswer((_) async => Success([day]));

      final completer = Completer<Result<void>>();
      when(() => mockScheduleRepo.addTaskToDate(any(), any()))
          .thenAnswer((_) => completer.future);

      provider = ScheduleStateProvider(
        scheduleRepo: mockScheduleRepo,
        templateRepo: mockTemplateRepo,
        prefRepo: mockPrefRepo,
        logger: mockLogger,
      );
      await provider.loadData();

      final task = Task(
        id: 't1',
        title: 'New Task',
        startTime: '09:00',
        endTime: '10:00',
        type: TaskType.work,
      );

      final future = provider.addTask(task);

      expect(provider.weekPlan[0].tasks.length, 1);
      expect(provider.weekPlan[0].tasks[0].id, 't1');

      completer.complete(const Success(null));
      await future;
    });

    test('deleteTask triggers rollback on repository failure', () async {
      final now = DateTime.now();
      final task = Task(
        id: 't1',
        title: 'T1',
        startTime: '09:00',
        endTime: '10:00',
        type: TaskType.work,
      );
      final day = DayPlan(id: 'd1', date: now, tasks: [task]);

      when(() => mockScheduleRepo.getUpcomingDays(any()))
          .thenAnswer((_) async => Success([day]));
      when(() => mockScheduleRepo.deleteTask(any(), any())).thenAnswer(
        (_) async => const Failure(DatabaseFailure('Delete failed')),
      );

      provider = ScheduleStateProvider(
        scheduleRepo: mockScheduleRepo,
        templateRepo: mockTemplateRepo,
        prefRepo: mockPrefRepo,
        logger: mockLogger,
      );
      await provider.loadData();

      await provider.deleteTask('t1');

      expect(provider.weekPlan[0].tasks.length, 1);
      // Operation failures surface transiently (a snackbar) and must NOT set
      // the fatal errorMessage, which would blank the whole schedule screen.
      expect(provider.errorMessage, isNull);
      expect(provider.takeTransientError(), 'Delete failed');
    });

    test('refreshIfDateChanged is a no-op when the date has not changed',
        () async {
      provider = ScheduleStateProvider(
        scheduleRepo: mockScheduleRepo,
        templateRepo: mockTemplateRepo,
        prefRepo: mockPrefRepo,
        logger: mockLogger,
      );
      await provider.loadData();

      clearInteractions(mockScheduleRepo);

      // Same calendar day → must not re-hit the repository.
      await provider.refreshIfDateChanged();

      verifyNever(() => mockScheduleRepo.getUpcomingDays(any()));
    });

    // getSortedTasks is called from a Selector, so before memoization it did
    // an O(n log n) copy-and-sort on every notify and every parent rebuild.
    // The observable contract is that the same instance comes back until
    // something it depends on changes.
    group('getSortedTasks memoization', () {
      late DayPlan day;

      Future<ScheduleStateProvider> loaded() async {
        final now = DateTime.now();
        day = DayPlan(
          id: 'd1',
          date: DateTime(now.year, now.month, now.day),
          tasks: [
            Task(
              id: 'late',
              title: 'Late',
              startTime: '17:00',
              endTime: '18:00',
              type: TaskType.work,
            ),
            Task(
              id: 'early',
              title: 'Early',
              startTime: '08:00',
              endTime: '09:00',
              type: TaskType.work,
            ),
          ],
        );
        when(() => mockScheduleRepo.getUpcomingDays(any()))
            .thenAnswer((_) async => Success([day]));
        when(() => mockPrefRepo.set(any(), any()))
            .thenAnswer((_) async => const Success(null));
        final p = ScheduleStateProvider(
          scheduleRepo: mockScheduleRepo,
          templateRepo: mockTemplateRepo,
          prefRepo: mockPrefRepo,
          logger: mockLogger,
        );
        await p.loadData();
        return p;
      }

      test('sorts ascending by start time', () async {
        provider = await loaded();

        expect(
          provider.getSortedTasks(provider.selectedDay).map((t) => t.id),
          ['early', 'late'],
        );
      });

      test('returns the same instance on a repeat call', () async {
        provider = await loaded();
        final first = provider.getSortedTasks(provider.selectedDay);

        expect(provider.getSortedTasks(provider.selectedDay), same(first));
      });

      test('recomputes when the sort order changes', () async {
        provider = await loaded();
        final ascending = provider.getSortedTasks(provider.selectedDay);

        await provider.toggleSortOrder();
        final descending = provider.getSortedTasks(provider.selectedDay);

        expect(descending, isNot(same(ascending)));
        expect(descending.map((t) => t.id), ['late', 'early']);
      });

      test('recomputes when the day is replaced by a mutation', () async {
        provider = await loaded();
        final before = provider.getSortedTasks(provider.selectedDay);

        when(() => mockScheduleRepo.addTaskToDate(any(), any()))
            .thenAnswer((_) async => const Success(null));
        await provider.addTask(
          Task(
            id: 'midday',
            title: 'Midday',
            startTime: '12:00',
            endTime: '13:00',
            type: TaskType.work,
          ),
        );

        final after = provider.getSortedTasks(provider.selectedDay);
        expect(after, isNot(same(before)));
        expect(after.map((t) => t.id), ['early', 'midday', 'late']);
      });

      test('hands back a list the caller cannot corrupt', () async {
        provider = await loaded();
        final sorted = provider.getSortedTasks(provider.selectedDay);

        // The same instance is returned repeatedly, so an in-place mutation
        // would poison every later reader.
        expect(() => sorted.sort(), throwsUnsupportedError);
      });
    });

    test('applyTemplateToDays maps weekday indices to the correct dates',
        () async {
      // Rolling week starting today — whatever weekday that is.
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final week = List.generate(
        7,
        (i) => DayPlan(
          id: 'd$i',
          date: today.add(Duration(days: i)),
          tasks: [],
        ),
      );
      when(() => mockScheduleRepo.getUpcomingDays(any()))
          .thenAnswer((_) async => Success(week));

      final appliedDates = <DateTime>[];
      when(() => mockScheduleRepo.addTasksToDate(any(), any()))
          .thenAnswer((inv) async {
        appliedDates.add(inv.positionalArguments[0] as DateTime);
        return const Success(null);
      });

      provider = ScheduleStateProvider(
        scheduleRepo: mockScheduleRepo,
        templateRepo: mockTemplateRepo,
        prefRepo: mockPrefRepo,
        logger: mockLogger,
      );
      await provider.loadData();

      final template = PlanTemplate(
        id: 'tmpl1',
        name: 'Plan',
        description: '',
        tasks: [
          TemplateTask(
            id: 'tt1',
            templateId: 'tmpl1',
            title: 'Task',
            startTime: '09:00',
            endTime: '10:00',
            type: TaskType.work,
          ),
        ],
      );

      // Select Monday (0) and Wednesday (2) — the dialog's day-chip encoding.
      await provider.applyTemplateToDays(template, [0, 2]);

      expect(appliedDates.length, 2);
      expect(
        appliedDates.map((d) => d.weekday).toSet(),
        {DateTime.monday, DateTime.wednesday},
      );
    });

    test('applying a template carries its reminder settings onto the tasks',
        () async {
      // A plan is the main way tasks get created, so dropping reminder state
      // here would mean the user re-arms every reminder after every apply.
      final added = <Task>[];
      when(() => mockScheduleRepo.addTasksToDate(any(), any()))
          .thenAnswer((inv) async {
        added.addAll(inv.positionalArguments[1] as List<Task>);
        return const Success(null);
      });

      final template = PlanTemplate(
        id: 'tmpl-1',
        name: 'Weekday Essentials',
        description: '',
        tasks: [
          TemplateTask(
            id: 'tt-1',
            templateId: 'tmpl-1',
            title: 'Deep work block',
            startTime: '09:00',
            endTime: '11:00',
            type: TaskType.work,
            reminderEnabled: true,
            reminderLeadMinutes: 30,
            endReminderEnabled: true,
            endReminderLeadMinutes: 5,
          ),
        ],
      );

      provider = ScheduleStateProvider(
        scheduleRepo: mockScheduleRepo,
        templateRepo: mockTemplateRepo,
        prefRepo: mockPrefRepo,
        logger: mockLogger,
      );
      await provider.loadData();

      await provider.applyTemplate(template, 0);

      expect(added, hasLength(1));
      expect(added.single.reminderEnabled, isTrue);
      expect(added.single.reminderLeadMinutes, 30);
      expect(added.single.endReminderEnabled, isTrue);
      expect(added.single.endReminderLeadMinutes, 5);
    });

    group('hidden sample plans', () {
      /// A recurring template, optionally flagged as sample content.
      PlanTemplate recurringTemplate({required bool isDemo}) => PlanTemplate(
            id: isDemo ? 'sample' : 'mine',
            name: isDemo ? 'Weekday Essentials' : 'My plan',
            description: '',
            isDemo: isDemo,
            // Every weekday index, so it applies whatever today is.
            activeDays: const [0, 1, 2, 3, 4, 5, 6],
            tasks: [
              TemplateTask(
                id: 'tt-${isDemo ? 'sample' : 'mine'}',
                templateId: isDemo ? 'sample' : 'mine',
                title: 'Block',
                startTime: '09:00',
                endTime: '10:00',
                type: TaskType.work,
              ),
            ],
          );

      Future<List<Task>> loadWith({
        required bool isDemo,
        required bool demoVisible,
      }) async {
        when(() => mockTemplateRepo.getAllTemplates()).thenAnswer(
          (_) async => Success([recurringTemplate(isDemo: isDemo)]),
        );
        when(() => mockPrefRepo.get(SettingsProvider.demoVisiblePrefKey))
            .thenAnswer((_) async => Success(demoVisible.toString()));

        final applied = <Task>[];
        when(() => mockScheduleRepo.addTasksToDate(any(), any()))
            .thenAnswer((inv) async {
          applied.addAll(inv.positionalArguments[1] as List<Task>);
          return const Success(null);
        });

        provider = ScheduleStateProvider(
          scheduleRepo: mockScheduleRepo,
          templateRepo: mockTemplateRepo,
          prefRepo: mockPrefRepo,
          logger: mockLogger,
        );
        await provider.loadData();
        await pumpEventQueue();
        return applied;
      }

      test('a hidden sample plan stops writing tasks into the week', () async {
        // The plan is gone from the library, so tasks appearing from it have
        // no traceable source — the user cannot find what creates them.
        final applied = await loadWith(isDemo: true, demoVisible: false);

        expect(applied, isEmpty);
      });

      test('a visible sample plan still recurs', () async {
        final applied = await loadWith(isDemo: true, demoVisible: true);

        expect(applied, isNotEmpty);
      });

      test('your own recurring plan is never suppressed', () async {
        final applied = await loadWith(isDemo: false, demoVisible: false);

        expect(applied, isNotEmpty);
      });
    });

    group('starter templates', () {
      test('an empty library on a first run is seeded once', () async {
        final seeded = <PlanTemplate>[];
        when(() => mockTemplateRepo.addTemplate(any())).thenAnswer((inv) async {
          seeded.add(inv.positionalArguments.first as PlanTemplate);
          return const Success(null);
        });

        provider = ScheduleStateProvider(
          scheduleRepo: mockScheduleRepo,
          templateRepo: mockTemplateRepo,
          prefRepo: mockPrefRepo,
          logger: mockLogger,
        );
        await provider.loadData();
        // Seeding is fired without awaiting so the first frame is not held
        // behind it.
        await Future<void>.delayed(Duration.zero);

        expect(seeded.length, defaultPlanTemplates().length);
        // Never recurring: a seeded recurring plan would write itself into the
        // user's week on first launch without being asked.
        expect(seeded.every((t) => t.isRecurring), isFalse);
        verify(() => mockPrefRepo.set('templates_seeded', any())).called(1);
      });

      test('an empty library is not re-seeded once the flag is set', () async {
        when(() => mockPrefRepo.get('templates_seeded'))
            .thenAnswer((_) async => const Success('true'));

        provider = ScheduleStateProvider(
          scheduleRepo: mockScheduleRepo,
          templateRepo: mockTemplateRepo,
          prefRepo: mockPrefRepo,
          logger: mockLogger,
        );
        await provider.loadData();
        await Future<void>.delayed(Duration.zero);

        // Deleting every plan is a decision, not missing data.
        verifyNever(() => mockTemplateRepo.addTemplate(any()));
      });

      test('an unreadable flag is treated as already seeded', () async {
        when(() => mockPrefRepo.get('templates_seeded')).thenAnswer(
          (_) async => const Failure(DatabaseFailure('pref read failed')),
        );

        provider = ScheduleStateProvider(
          scheduleRepo: mockScheduleRepo,
          templateRepo: mockTemplateRepo,
          prefRepo: mockPrefRepo,
          logger: mockLogger,
        );
        await provider.loadData();
        await Future<void>.delayed(Duration.zero);

        verifyNever(() => mockTemplateRepo.addTemplate(any()));
      });
    });

    group('week paging', () {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      List<DayPlan> week(DateTime from, {String tag = 'w', Task? first}) => [
            for (var i = 0; i < 7; i++)
              DayPlan(
                id: '$tag$i',
                date: DateTime(from.year, from.month, from.day + i),
                tasks: i == 0 && first != null ? [first] : const [],
              ),
          ];

      late ScheduleStateProvider paged;

      setUp(() async {
        when(() => mockScheduleRepo.getUpcomingDays(any()))
            .thenAnswer((_) async => Success(week(today, tag: 'now')));
        when(() => mockScheduleRepo.getDaysFrom(any(), any())).thenAnswer(
          (i) async => Success(
            week(i.positionalArguments[0] as DateTime, tag: 'other'),
          ),
        );
        paged = ScheduleStateProvider(
          scheduleRepo: mockScheduleRepo,
          templateRepo: mockTemplateRepo,
          prefRepo: mockPrefRepo,
          logger: mockLogger,
        );
        await paged.loadData();
      });

      test('next week reads the seven days after this one', () async {
        await paged.nextWeek();

        expect(paged.weekOffset, 1);
        expect(paged.weekPlan.first.date, today.add(const Duration(days: 7)));
        expect(paged.weekStart, paged.weekPlan.first.date);
        expect(paged.selectedDayIndex, 0);
        final asked = verify(
          () => mockScheduleRepo.getDaysFrom(captureAny(), 7),
        ).captured.single as DateTime;
        expect(asked, DateTime(today.year, today.month, today.day + 7));
      });

      test('this week stays available to screens about now', () async {
        await paged.previousWeek();

        expect(paged.weekPlan.first.id, startsWith('other'));
        expect(paged.thisWeek.first.id, 'now0');

        await paged.showThisWeek();
        expect(paged.weekOffset, 0);
        expect(identical(paged.thisWeek, paged.weekPlan), isTrue);
      });

      test('stepping past either end of a week crosses into the next',
          () async {
        paged.selectDay(6);
        await paged.stepDay(1);
        expect(paged.weekOffset, 1);
        expect(paged.selectedDayIndex, 0);

        await paged.stepDay(-1);
        expect(paged.weekOffset, 0);
        expect(paged.selectedDayIndex, 6);
      });

      test('the old week stays on screen while the next is read', () async {
        final pending = Completer<Result<List<DayPlan>>>();
        when(() => mockScheduleRepo.getDaysFrom(any(), any()))
            .thenAnswer((_) => pending.future);

        final moving = paged.nextWeek();
        expect(paged.isChangingWeek, isTrue);
        expect(paged.weekPlan.first.id, 'now0');

        pending.complete(Success(week(today.add(const Duration(days: 7)))));
        await moving;
        expect(paged.isChangingWeek, isFalse);
        expect(paged.weekOffset, 1);
      });

      test('a failed read keeps the week and reports it', () async {
        when(() => mockScheduleRepo.getDaysFrom(any(), any())).thenAnswer(
          (_) async => const Failure(DatabaseFailure('locked')),
        );

        await paged.nextWeek();

        expect(paged.weekOffset, 0);
        expect(paged.weekPlan.first.id, 'now0');
        expect(paged.takeTransientError(), 'locked');
      });

      test('undo after changing week restores onto the right day', () async {
        final task = Task(
          id: 'gone',
          title: 'Gone',
          startTime: '09:00',
          endTime: '10:00',
          type: TaskType.work,
        );
        when(() => mockScheduleRepo.getUpcomingDays(any())).thenAnswer(
          (_) async => Success(week(today, tag: 'now', first: task)),
        );
        when(() => mockScheduleRepo.deleteTask(any(), any()))
            .thenAnswer((_) async => const Success(null));
        when(() => mockScheduleRepo.addTaskToDate(any(), any()))
            .thenAnswer((_) async => const Success(null));
        await paged.loadData();

        await paged.deleteTask('gone');
        await paged.nextWeek();
        await paged.undo();

        final restoredOn = verify(
          () => mockScheduleRepo.addTaskToDate(captureAny(), any()),
        ).captured.single as DateTime;
        expect(restoredOn, today);
      });

      test('a recurring plan never fills a day already gone', () async {
        final plan = PlanTemplate(
          id: 'daily',
          name: 'Daily',
          description: '',
          tasks: [
            TemplateTask(
              id: 'tt',
              templateId: 'daily',
              title: 'Stretch',
              startTime: '07:00',
              endTime: '07:15',
              type: TaskType.health,
            ),
          ],
          activeDays: const [0, 1, 2, 3, 4, 5, 6],
        );
        when(() => mockTemplateRepo.getAllTemplates())
            .thenAnswer((_) async => Success([plan]));
        when(() => mockScheduleRepo.addTasksToDate(any(), any()))
            .thenAnswer((_) async => const Success(null));
        await paged.loadData();
        clearInteractions(mockScheduleRepo);

        await paged.previousWeek();

        verifyNever(() => mockScheduleRepo.addTasksToDate(any(), any()));
      });
    });
  });
}
