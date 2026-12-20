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
}
