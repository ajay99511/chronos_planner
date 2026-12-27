import 'package:chronosky/features/schedule/state/schedule_state_provider.dart';
import 'package:chronosky/features/schedule/ui/day_complete_celebration.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/mocks.dart';
import '../../../helpers/widget_harness.dart';

void main() {
  group('DayProgress.completes', () {
    final day = DateTime(2026, 12, 13);
    DayProgress p(int done, int total, [DateTime? date]) =>
        DayProgress(date: date ?? day, done: done, total: total);

    test('fires when the last task of the same day is done', () {
      expect(p(2, 2).completes(p(1, 2)), isTrue);
    });

    test('does not fire on first load, even for a finished day', () {
      expect(p(2, 2).completes(null), isFalse);
    });

    test('does not fire when switching to a day already finished', () {
      expect(p(2, 2).completes(p(0, 3, DateTime(2026, 12, 14))), isFalse);
    });

    test('does not fire for an empty day', () {
      expect(p(0, 0).completes(p(0, 1)), isFalse);
    });

    test('does not fire again while the day stays complete', () {
      expect(p(2, 2).completes(p(2, 2)), isFalse);
    });

    test('fires when deleting the only open task finishes the day', () {
      expect(p(1, 1).completes(p(1, 2)), isTrue);
    });
  });

  group('DayCompleteCelebration', () {
    late ScheduleStateProvider provider;

    setUpAll(registerCommonFallbacks);
    tearDown(() => provider.dispose());

    Future<void> pump(WidgetTester tester, {bool reduceMotion = false}) async {
      final scheduleRepo = MockScheduleRepository();
      final templateRepo = MockTemplateRepository();
      final prefRepo = MockPreferenceRepository();
      stubTemplateAndPrefsSuccess(templateRepo, prefRepo);
      stubScheduleRepoSuccess(
        scheduleRepo,
        days: sevenEmptyDays(
          tasksOnFirstDay: [
            taskFixture(id: 'a', title: 'Gym', completed: true),
            taskFixture(id: 'b', title: 'Write'),
          ],
        ),
      );
      provider = scheduleProviderWith(
        scheduleRepo: scheduleRepo,
        templateRepo: templateRepo,
        prefRepo: prefRepo,
      );
      await pumpWithProviders(
        tester,
        const Stack(
          children: [Positioned.fill(child: DayCompleteCelebration())],
        ),
        scheduleProvider: provider,
        reduceMotion: reduceMotion,
      );
      await tester.pumpAndSettle();
    }

    Future<void> completeLastTask(WidgetTester tester) async {
      final task = provider.selectedDay.tasks.firstWhere((t) => t.id == 'b');
      await provider.updateTask('b', task.copyWith(completed: true));
      await tester.pump(); // rebuild, schedule the post-frame start
      await tester.pump(const Duration(milliseconds: 400));
    }

    testWidgets('stays hidden until the day is finished', (tester) async {
      await pump(tester);
      expect(find.text('Day complete!'), findsNothing);
    });

    testWidgets('celebrates, announces, then clears itself', (tester) async {
      final semantics = tester.ensureSemantics();
      await pump(tester);
      await completeLastTask(tester);

      expect(find.byKey(const Key('confetti')), findsOneWidget);
      expect(
        find.bySemanticsLabel('Day complete. Every task is done.'),
        findsOneWidget,
      );

      await tester.pump(DayCompleteCelebration.duration);
      await tester.pumpAndSettle();
      expect(find.text('Day complete!'), findsNothing);
      semantics.dispose();
    });

    testWidgets('finishing the day gives a firm haptic tap', (tester) async {
      final calls = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            calls.add(call.arguments as String);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await pump(tester);
      await completeLastTask(tester);
      expect(calls, contains('HapticFeedbackType.mediumImpact'));
      await tester.pump(DayCompleteCelebration.duration);
      await tester.pumpAndSettle();
    });

    testWidgets('with reduce motion: the message, no confetti', (tester) async {
      await pump(tester, reduceMotion: true);
      await completeLastTask(tester);

      expect(find.text('Day complete!'), findsOneWidget);
      expect(find.byKey(const Key('confetti')), findsNothing);
      await tester.pump(DayCompleteCelebration.duration);
      await tester.pumpAndSettle();
    });
  });
}
