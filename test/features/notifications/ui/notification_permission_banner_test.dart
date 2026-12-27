import 'package:chronosky/core/logger.dart';
import 'package:chronosky/features/notifications/services/notification_coordinator.dart';
import 'package:chronosky/features/notifications/services/scheduled_notification.dart';
import 'package:chronosky/features/notifications/services/scheduled_notifier.dart';
import 'package:chronosky/features/notifications/ui/notification_permission_banner.dart';
import 'package:chronosky/features/task_reminders/services/task_reminders.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/mocks.dart';
import '../../../helpers/widget_harness.dart';

/// Denies permission and counts the prompts.
class _DeniedNotifier extends NoOpScheduledNotifier {
  int requests = 0;

  @override
  Future<bool> requestPermission() async {
    requests++;
    return false;
  }
}

void main() {
  setUpAll(() async {
    registerCommonFallbacks();
    // The app's own font, not the test font's square glyphs: what fits on
    // two lines is the thing under test.
    final inter = FontLoader('Inter');
    for (final weight in ['Regular', 'Bold']) {
      inter.addFont(rootBundle.load('assets/fonts/Inter-$weight.ttf'));
    }
    await inter.load();
  });

  const message = 'Notifications are off — alarms and reminders will not go '
      'off.';

  Future<_DeniedNotifier> pump(
    WidgetTester tester, {
    required Size size,
    required double scale,
  }) async {
    final notifier = _DeniedNotifier();
    final todoRepo = MockTodoRepository();
    final scheduleRepo = MockScheduleRepository();
    final templateRepo = MockTemplateRepository();
    final prefRepo = MockPreferenceRepository();
    stubTodoRepoEmpty(todoRepo);
    stubScheduleRepoSuccess(scheduleRepo);
    stubTemplateAndPrefsSuccess(templateRepo, prefRepo);
    final coordinator = NotificationCoordinator(
      sources: [
        alarmNotificationSource(todoRepo),
        taskReminderSource(scheduleRepo),
      ],
      logger: const NoOpLogger(),
      notifier: notifier,
    );
    addTearDown(coordinator.dispose);
    final schedule = scheduleProviderWith(
      scheduleRepo: scheduleRepo,
      templateRepo: templateRepo,
      prefRepo: prefRepo,
    );
    addTearDown(schedule.dispose);

    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpWithProviders(
      tester,
      const Column(
        children: [NotificationPermissionBanner(message: message)],
      ),
      scheduleProvider: schedule,
      notificationCoordinator: coordinator,
      surfaceSize: size,
    );
    await tester.pumpAndSettle();
    return notifier;
  }

  /// The banner's sentence as drawn, and whether any of it was cut.
  (String, bool) drawn(WidgetTester tester) {
    final text = tester.renderObject<RenderParagraph>(
      find.descendant(
        of: find.byType(NotificationPermissionBanner),
        // Not the icon, which is drawn as a glyph in a RichText too.
        matching: find.byWidgetPredicate(
          (w) => w is RichText && w.text.toPlainText().contains('off'),
        ),
      ),
    );
    return (text.text.toPlainText(), text.didExceedMaxLines);
  }

  testWidgets('says the whole sentence where it fits', (tester) async {
    await pump(tester, size: const Size(411, 900), scale: 1);
    final (text, cut) = drawn(tester);
    expect(text, '$message Allow');
    expect(cut, isFalse);
  });

  testWidgets(
      'on the narrowest phone at the largest text, says a short sentence '
      'whole rather than cutting the long one', (tester) async {
    await pump(tester, size: const Size(320, 568), scale: 1.5);
    final (text, cut) = drawn(tester);
    expect(text, '${NotificationPermissionBanner.shortMessage} Allow');
    expect(cut, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a tap anywhere on it asks for permission', (tester) async {
    final notifier = await pump(tester, size: const Size(411, 900), scale: 1);
    await tester.tap(find.byKey(const Key('notification-permission-allow')));
    await tester.pumpAndSettle();
    expect(notifier.requests, 1);
  });

  testWidgets('is one labelled button that meets the guidelines',
      (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, size: const Size(320, 568), scale: 1.5);
    expect(
      find.bySemanticsLabel('$message Allow notifications.'),
      findsOneWidget,
    );
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });
}
