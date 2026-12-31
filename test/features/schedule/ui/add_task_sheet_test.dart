import 'package:chronosky/features/schedule/data/task_model.dart';
import 'package:chronosky/features/analytics/state/analytics_provider.dart';
import 'package:chronosky/features/schedule/ui/add_task_sheet.dart';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/mocks.dart';
import '../../../helpers/widget_harness.dart';

void main() {
  late MockScheduleRepository scheduleRepo;
  late MockTemplateRepository templateRepo;
  late MockPreferenceRepository prefRepo;

  setUpAll(registerCommonFallbacks);

  setUp(() {
    scheduleRepo = MockScheduleRepository();
    templateRepo = MockTemplateRepository();
    prefRepo = MockPreferenceRepository();
    stubScheduleRepoSuccess(scheduleRepo);
    stubTemplateAndPrefsSuccess(templateRepo, prefRepo);
  });

  Future<void> pumpSheet(WidgetTester tester, {required Task editing}) async {
    final provider = scheduleProviderWith(
      scheduleRepo: scheduleRepo,
      templateRepo: templateRepo,
      prefRepo: prefRepo,
    );
    addTearDown(provider.dispose);

    await pumpWithProviders(
      tester,
      AddTaskSheet(
        editingTask: editing,
        showDateControls: false,
        onAdd: (_, __) {},
        onUpdate: (_) {},
      ),
      scheduleProvider: provider,
      analyticsProvider: AnalyticsProvider(provider),
      surfaceSize: const Size(500, 1400),
    );
    await tester.pumpAndSettle();
  }

  group('editing a task', () {
    testWidgets('the save button\'s label is readable on its fill',
        (tester) async {
      await pumpSheet(tester, editing: taskFixture());

      final label = find.text('SAVE CHANGES');
      final drawn =
          tester.renderObject<RenderParagraph>(label).text.style!.color!;
      final button = tester.widget<ElevatedButton>(
        find.ancestor(of: label, matching: find.byType(ElevatedButton)),
      );
      final fill = button.style!.backgroundColor!.resolve({})!;

      double contrast(Color a, Color b) {
        final la = a.computeLuminance(), lb = b.computeLuminance();
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05);
      }

      expect(contrast(drawn, fill), greaterThanOrEqualTo(4.5));
    });

    testWidgets('shows the task\'s own start and end time', (tester) async {
      await pumpSheet(
        tester,
        editing: taskFixture(startTime: '14:30', endTime: '16:45'),
      );

      expect(find.text('14:30'), findsOneWidget);
      expect(find.text('16:45'), findsOneWidget);
    });

    testWidgets('the time picker opens on the task\'s time, not a default',
        (tester) async {
      // The defect: initialTime was a hardcoded 09:00, so every edit opened
      // the dial on a time the task did not have — which reads as the time
      // having been lost, and invites confirming 09:00 over it.
      await pumpSheet(
        tester,
        editing: taskFixture(startTime: '14:30', endTime: '16:45'),
      );

      await tester.tap(find.text('14:30'));
      await tester.pumpAndSettle();
      // Confirm without touching the dial. Asserting the outcome rather than
      // the dial's own labels keeps this independent of 12- vs 24-hour
      // rendering, and it is the consequence that actually bites: accepting
      // the picker unchanged used to silently rewrite 14:30 to 09:00.
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(find.text('14:30'), findsOneWidget);
      expect(find.text('09:00'), findsNothing);
    });
  });

  group('times', () {
    final day = DateTime(2026, 12, 30);

    /// The sheet for a new task on [day], with [existing] already there,
    /// and what it saved.
    Future<List<Task>> pumpNew(
      WidgetTester tester, {
      List<Task> existing = const [],
      Task? editing,
    }) async {
      final provider = scheduleProviderWith(
        scheduleRepo: scheduleRepo,
        templateRepo: templateRepo,
        prefRepo: prefRepo,
      );
      addTearDown(provider.dispose);
      final saved = <Task>[];
      await pumpWithProviders(
        tester,
        AddTaskSheet(
          editingTask: editing,
          defaultDate: day,
          showDateControls: false,
          existingTasksOn: (d) => d == day ? existing : const [],
          onAdd: (t, _) => saved.add(t),
          onUpdate: saved.add,
        ),
        scheduleProvider: provider,
        analyticsProvider: AnalyticsProvider(provider),
        surfaceSize: const Size(500, 1600),
      );
      await tester.pumpAndSettle();
      return saved;
    }

    testWidgets('a duration is one tap, and the end follows the start',
        (tester) async {
      await pumpNew(tester);
      expect(find.text('09:00'), findsOneWidget);
      await tester.tap(find.byKey(const Key('duration-90')));
      await tester.pump();
      expect(find.text('10:30'), findsOneWidget);
      final chip =
          tester.widget<ChoiceChip>(find.byKey(const Key('duration-90')));
      expect(chip.selected, isTrue);
    });

    testWidgets('a clash shows before saving; back-to-back does not',
        (tester) async {
      await pumpNew(
        tester,
        existing: [
          taskFixture(
            id: 'standup',
            title: 'Standup',
            startTime: '09:30',
            endTime: '09:45',
          ),
        ],
      );
      expect(find.byKey(const Key('time-clash')), findsOneWidget);
      expect(find.textContaining('Standup'), findsOneWidget);

      // 09:00-09:30 ends as the standup starts: not a clash.
      await tester.tap(find.byKey(const Key('duration-30')));
      await tester.pump();
      expect(find.byKey(const Key('time-clash')), findsNothing);
    });

    testWidgets('editing a task never clashes with itself', (tester) async {
      final task = taskFixture(id: 'me', startTime: '09:00', endTime: '10:00');
      await pumpNew(tester, existing: [task], editing: task);
      expect(find.byKey(const Key('time-clash')), findsNothing);
    });

    testWidgets('a suggestion keeps the length, avoids a clash, and says so',
        (tester) async {
      // No history: medium energy suggests 14:00, which is taken.
      await pumpNew(
        tester,
        existing: [
          taskFixture(
            id: 'review',
            title: 'Review',
            startTime: '14:00',
            endTime: '15:00',
          ),
        ],
      );
      await tester.tap(find.byKey(const Key('duration-45')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('suggest-time')));
      await tester.pump();

      // 13:30-14:15 and 14:30 clash; 15:00-15:45 is the nearest free.
      expect(find.text('15:00'), findsOneWidget);
      expect(find.text('15:45'), findsOneWidget);
      expect(find.byKey(const Key('time-clash')), findsNothing);
      expect(
        find.textContaining('nearest free time to 14:00'),
        findsOneWidget,
      );
      expect(
        find.textContaining('learns from tasks you complete'),
        findsOneWidget,
        reason: 'no history yet, and it says so',
      );
    });
  });
}
