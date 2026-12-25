import 'package:chronosky/core/result.dart';
import 'dart:io';

import 'package:chronosky/features/alarm_audio/services/alarm_output.dart';
import 'package:chronosky/features/alarms/services/alarm_scheduler_service.dart';
import 'package:chronosky/features/alarm_audio/services/audio_store.dart';
import 'package:chronosky/features/alarm_audio/state/default_ring_sound.dart';
import 'package:chronosky/features/calendars/state/phone_calendars_provider.dart';
import 'package:chronosky/core/logger.dart';
import 'package:chronosky/features/notifications/services/notification_coordinator.dart';
import 'package:chronosky/features/purchases/services/receipt_capture.dart';
import 'package:chronosky/features/task_reminders/services/task_reminders.dart';
import 'package:chronosky/features/notifications/services/scheduled_notification.dart';
import 'package:chronosky/features/notifications/services/scheduled_notifier.dart';
import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/features/analytics/state/analytics_provider.dart';
import 'package:chronosky/features/purchases/state/purchase_provider.dart';
import 'package:chronosky/features/purchases/state/store_policy_provider.dart';
import 'package:chronosky/features/purchases/data/receipt_finding_repository.dart';
import 'package:chronosky/features/schedule/state/schedule_state_provider.dart';
import 'package:chronosky/features/settings/state/settings_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';

import 'fake_device_calendars.dart';
import 'fake_purchase_repository.dart';
import 'fake_receipt_finding_repository.dart';
import 'fake_store_policy_repository.dart';
import 'mocks.dart';

/// Mounts a widget inside the providers and Material ancestors the real app
/// supplies, so screens can be pumped without reproducing `main.dart`.
///
/// A [Scaffold] wrapper is deliberate: several screens call
/// `ScaffoldMessenger.of(context).showSnackBar`, which needs somewhere to
/// render, and the snackbar is the surface under test for error reporting.
Future<void> pumpWithProviders(
  WidgetTester tester,
  Widget child, {
  required ScheduleStateProvider scheduleProvider,
  AnalyticsProvider? analyticsProvider,
  NotificationCoordinator? notificationCoordinator,
  SettingsProvider? settingsProvider,
  AlarmSchedulerService? alarmSchedulerService,
  PurchaseProvider? purchaseProvider,
  StorePolicyProvider? storePolicyProvider,
  ReceiptFindingRepository? findingRepository,
  ReceiptCapture? receiptCapture,
  DefaultRingSound? defaultRingSound,
  PhoneCalendarsProvider? phoneCalendars,
  Size surfaceSize = const Size(1200, 900),
  bool reduceMotion = false,
}) async {
  await tester.binding.setSurfaceSize(surfaceSize);
  addTearDown(() => tester.binding.setSurfaceSize(null));

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        // The sound pickers read this. Pointed at a temp directory so no test
        // reaches the real documents directory or writes outside its sandbox.
        Provider<AudioStore>.value(value: _inertAudioStore()),
        // The Profile tab's ring-sound setting and every song field read
        // this. The default is the device's sound, as on a fresh install.
        ChangeNotifierProvider<DefaultRingSound>.value(
          value: defaultRingSound ?? _inertDefaultRingSound(),
        ),
        // The Profile tab's calendars section reads this. The default has
        // never been turned on, as on a fresh install.
        ChangeNotifierProvider<PhoneCalendarsProvider>.value(
          value: phoneCalendars ?? _inertPhoneCalendars(),
        ),
        // The Returns tab offers receipt import. Inert unless a test supplies
        // a fake, so nothing reaches a real picker.
        // Where confirmed imports are recorded; in memory unless the test
        // supplies one to inspect.
        Provider<ReceiptFindingRepository>.value(
          value: findingRepository ?? FakeReceiptFindingRepository(),
        ),
        Provider<ReceiptCapture>.value(
          value: receiptCapture ?? const UnsupportedReceiptCapture(),
        ),
        ChangeNotifierProvider<ScheduleStateProvider>.value(
          value: scheduleProvider,
        ),
        ChangeNotifierProvider<AnalyticsProvider>.value(
          value: analyticsProvider ?? AnalyticsProvider(scheduleProvider),
        ),
        // The schedule and task screens read notification permission from
        // here, so it has to be present even for tests about something else.
        // The default is backed by a no-op notifier, which reports no
        // permission — so the banner shows, which is the honest default for a
        // test that has not said otherwise.
        ChangeNotifierProvider<NotificationCoordinator>.value(
          value: notificationCoordinator ?? _inertCoordinator(),
        ),
        // The Workspace and WorkPlans tabs read the demo-data switch, so this
        // has to be present even for tests about something else. The default
        // leaves samples visible, which is the shipped default and the harder
        // case to lay out.
        ChangeNotifierProvider<SettingsProvider>.value(
          value: settingsProvider ?? _inertSettings(),
        ),
        // Needed to pump the app shell itself, which shows the ringing-alarm
        // overlay. Backed by a silent output so no test reaches just_audio.
        ChangeNotifierProvider<AlarmSchedulerService>.value(
          value: alarmSchedulerService ?? _inertAlarmService(),
        ),
        // The Returns tab reads this; empty unless the test supplies one.
        ChangeNotifierProvider<PurchaseProvider>.value(
          value: purchaseProvider ?? _inertPurchases(),
        ),
        // The receipt review reads confirmed store policies; none unless
        // the test supplies some.
        ChangeNotifierProvider<StorePolicyProvider>.value(
          value: storePolicyProvider ?? _inertStorePolicies(),
        ),
      ],
      child: MaterialApp(
        // The app's real theme, so colour-dependent assertions (contrast in
        // particular) measure what ships rather than a default light Scaffold.
        theme: AppTheme.dark,
        home: Scaffold(
          body: reduceMotion
              // copyWith, not a fresh MediaQueryData: constructing one would
              // also reset size, padding and text scale, laying the tree out
              // against a zero-sized window and measuring something other
              // than the app. The Builder sits under MaterialApp so there is
              // data to copy.
              ? Builder(
                  builder: (context) => MediaQuery(
                    data: MediaQuery.of(context)
                        .copyWith(disableAnimations: true),
                    child: child,
                  ),
                )
              : child,
        ),
      ),
    ),
  );
}

/// A coordinator that reaches no platform and no database.
///
/// Built over fresh mocks rather than the caller's, because nothing in a
/// widget test should depend on what the notification schedule happens to
/// contain; tests that care construct their own and pass it in.
NotificationCoordinator _inertCoordinator() {
  final todoRepo = MockTodoRepository();
  final scheduleRepo = MockScheduleRepository();
  stubTodoRepoEmpty(todoRepo);
  stubScheduleRepoSuccess(scheduleRepo);
  final coordinator = NotificationCoordinator(
    sources: [
      alarmNotificationSource(todoRepo),
      taskReminderSource(scheduleRepo),
    ],
    logger: const NoOpLogger(),
    notifier: const NoOpScheduledNotifier(),
  );
  addTearDown(coordinator.dispose);
  return coordinator;
}

/// The device's alarm sound as the default, persisted nowhere.
DefaultRingSound _inertDefaultRingSound() {
  final sound = DefaultRingSound(logger: const NoOpLogger());
  addTearDown(sound.dispose);
  return sound;
}

/// Phone calendars that were never turned on, over an in-memory phone.
PhoneCalendarsProvider _inertPhoneCalendars() {
  final calendars = PhoneCalendarsProvider(
    device: FakeDeviceCalendars(),
    logger: const NoOpLogger(),
  );
  addTearDown(calendars.dispose);
  return calendars;
}

/// Purchases over an empty in-memory store.
PurchaseProvider _inertPurchases() {
  final provider = PurchaseProvider(FakePurchaseRepository());
  addTearDown(provider.dispose);
  return provider;
}

/// No confirmed store policies, in memory.
StorePolicyProvider _inertStorePolicies() {
  final provider = StorePolicyProvider(FakeStorePolicyRepository());
  addTearDown(provider.dispose);
  return provider;
}

/// An audio store confined to a temporary directory, removed afterwards.
AudioStore _inertAudioStore() {
  final dir = Directory.systemTemp.createTempSync('chronos_harness_audio');
  addTearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });
  return AudioStore(const NoOpLogger(), baseDirectory: dir);
}

/// Keeps `just_audio` and `window_manager` out of a widget test.
class _SilentAlarmOutput implements AlarmOutput {
  @override
  Future<void> playLooping(String path) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> bringToFront() async {}

  @override
  Future<void> dispose() async {}
}

/// An alarm service that watches nothing and can make no sound.
AlarmSchedulerService _inertAlarmService() {
  final todoRepo = MockTodoRepository();
  stubTodoRepoEmpty(todoRepo);
  final service = AlarmSchedulerService(
    todoRepo,
    const NoOpLogger(),
    output: _SilentAlarmOutput(),
  );
  addTearDown(service.dispose);
  return service;
}

/// Settings over fresh mocks, with nothing stored.
///
/// Seeding is not triggered: a widget test asserting on layout should not also
/// be writing twelve sample rows.
SettingsProvider _inertSettings() {
  final prefRepo = MockPreferenceRepository();
  final todoRepo = MockTodoRepository();
  stubTodoRepoEmpty(todoRepo);
  when(() => prefRepo.get(any())).thenAnswer((_) async => const Success(null));
  when(() => prefRepo.set(any(), any()))
      .thenAnswer((_) async => const Success(null));
  final settings = SettingsProvider(
    prefRepo: prefRepo,
    todoRepo: todoRepo,
    logger: const NoOpLogger(),
  );
  addTearDown(settings.dispose);
  return settings;
}

/// Builds a [ScheduleStateProvider] over mocks, already stubbed to succeed.
///
/// The provider loads in its constructor, so callers normally follow this with
/// `await tester.pumpAndSettle()` to reach the loaded state.
ScheduleStateProvider scheduleProviderWith({
  required MockScheduleRepository scheduleRepo,
  required MockTemplateRepository templateRepo,
  required MockPreferenceRepository prefRepo,
  Logger? logger,
}) {
  return ScheduleStateProvider(
    scheduleRepo: scheduleRepo,
    templateRepo: templateRepo,
    prefRepo: prefRepo,
    logger: logger ?? const NoOpLogger(),
  );
}
