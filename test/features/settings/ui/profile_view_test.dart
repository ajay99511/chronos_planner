import 'package:chronosky/features/analytics/state/analytics_provider.dart';
import 'package:chronosky/features/analytics/ui/analytics_view.dart';
import 'package:chronosky/features/analytics/ui/insights_screen.dart';
import 'package:chronosky/features/settings/ui/profile_view.dart';
import 'package:chronosky/features/analytics/ui/insights_summary_card.dart';
import 'package:chronosky/features/settings/ui/settings_sections.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/mocks.dart';
import '../../../helpers/widget_harness.dart';

/// Insights moved from a primary tab to Profile. These pin that nothing was
/// lost in the move: the week is still summarised, the full screen is still
/// one tap away and can be left again, and every setting is still there.
void main() {
  setUpAll(registerCommonFallbacks);

  Future<void> pumpProfile(WidgetTester tester) async {
    final scheduleRepo = MockScheduleRepository();
    final templateRepo = MockTemplateRepository();
    final prefRepo = MockPreferenceRepository();
    stubScheduleRepoSuccess(
      scheduleRepo,
      days: sevenEmptyDays(
        tasksOnFirstDay: [
          taskFixture(title: 'Done', completed: true),
          taskFixture(id: 't2', title: 'Not yet'),
        ],
      ),
    );
    stubTemplateAndPrefsSuccess(templateRepo, prefRepo);
    final schedule = scheduleProviderWith(
      scheduleRepo: scheduleRepo,
      templateRepo: templateRepo,
      prefRepo: prefRepo,
    );
    addTearDown(schedule.dispose);
    await pumpWithProviders(
      tester,
      const ProfileView(),
      scheduleProvider: schedule,
      analyticsProvider: AnalyticsProvider(schedule),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows the weekly summary above the settings', (tester) async {
    await pumpProfile(tester);

    expect(find.byType(InsightsSummaryCard), findsOneWidget);
    expect(find.byType(SettingsSections), findsOneWidget);
    // One of two tasks completed.
    expect(find.text('50%'), findsOneWidget);
    expect(
      tester.getTopLeft(find.byType(InsightsSummaryCard)).dy,
      lessThan(tester.getTopLeft(find.byType(SettingsSections)).dy),
    );
  });

  testWidgets('every setting from the old Settings tab is still present',
      (tester) async {
    await pumpProfile(tester);

    for (final title in [
      'Reminder sound',
      'Default reminder time',
      'Sample content',
    ]) {
      await tester.scrollUntilVisible(find.text(title), 200);
      expect(find.text(title), findsOneWidget, reason: title);
    }
  });

  testWidgets('the summary opens full Insights, and back returns to Profile',
      (tester) async {
    await pumpProfile(tester);

    await tester.tap(find.byType(InsightsSummaryCard));
    await tester.pumpAndSettle();

    expect(find.byType(InsightsScreen), findsOneWidget);
    expect(find.byType(AnalyticsView), findsOneWidget);
    expect(find.byType(BackButton), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    expect(find.byType(InsightsScreen), findsNothing);
    expect(find.byType(ProfileView), findsOneWidget);
  });

  testWidgets('the summary is announced as one button', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpProfile(tester);

    expect(
      find.bySemanticsLabel(RegExp(r'^Weekly insights: 50% efficiency')),
      findsOneWidget,
    );
    handle.dispose();
  });
}
