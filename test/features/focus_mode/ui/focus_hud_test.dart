import 'package:chronosky/features/focus_mode/ui/focus_hud.dart';
import 'package:chronosky/features/schedule/data/task_model.dart';
import 'package:chronosky/features/schedule/state/schedule_state_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/mocks.dart';
import '../../../helpers/widget_harness.dart';

void main() {
  late ScheduleStateProvider provider;

  setUpAll(registerCommonFallbacks);
  tearDown(() => provider.dispose());

  Future<void> pump(
    WidgetTester tester, {
    required List<Task> tasks,
    VoidCallback? onExit,
  }) async {
    final scheduleRepo = MockScheduleRepository();
    final templateRepo = MockTemplateRepository();
    final prefRepo = MockPreferenceRepository();
    stubTemplateAndPrefsSuccess(templateRepo, prefRepo);
    stubScheduleRepoSuccess(
      scheduleRepo,
      days: sevenEmptyDays(tasksOnFirstDay: tasks),
    );
    provider = scheduleProviderWith(
      scheduleRepo: scheduleRepo,
      templateRepo: templateRepo,
      prefRepo: prefRepo,
    );
    await pumpWithProviders(
      tester,
      FocusHudWidget(onExit: onExit ?? () {}),
      scheduleProvider: provider,
      // The HUD is a corner panel on desktop.
      surfaceSize: const Size(360, 220),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows the first unfinished task, skipping done ones',
      (tester) async {
    await pump(
      tester,
      tasks: [
        taskFixture(id: 'a', title: 'Stand-up', completed: true),
        taskFixture(id: 'b', title: 'Deep work'),
      ],
    );
    expect(find.text('Deep work'), findsOneWidget);
    expect(find.text('Stand-up'), findsNothing);
  });

  testWidgets('Complete marks that task done and moves on', (tester) async {
    await pump(
      tester,
      tasks: [
        taskFixture(id: 'a', title: 'Deep work'),
        taskFixture(id: 'b', title: 'Review'),
      ],
    );
    await tester.tap(find.text('Complete'));
    await tester.pumpAndSettle();

    expect(
      provider.selectedDay.tasks.firstWhere((t) => t.id == 'a').completed,
      isTrue,
    );
    expect(find.text('Review'), findsOneWidget);
  });

  testWidgets('says so when the day is done', (tester) async {
    await pump(
      tester,
      tasks: [taskFixture(id: 'a', title: 'Deep work', completed: true)],
    );
    expect(find.text('🎉 All caught up!'), findsOneWidget);
    expect(find.text('Complete'), findsNothing);
  });

  testWidgets('an empty day is caught up too, not an error', (tester) async {
    await pump(tester, tasks: const []);
    expect(find.text('🎉 All caught up!'), findsOneWidget);
  });

  testWidgets('the exit button is labelled and calls onExit', (tester) async {
    var exited = false;
    await pump(
      tester,
      tasks: const [],
      onExit: () => exited = true,
    );
    await tester.tap(find.byTooltip('Exit focus mode'));
    expect(exited, isTrue);
  });
}
