import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';

import 'package:flutter_localizations/flutter_localizations.dart';

import 'package:chronosky/features/notifications/services/alarm_ringer.dart';
import 'package:chronosky/features/alarms/services/alarm_scheduler_service.dart';
import 'package:chronosky/features/alarm_audio/services/audio_store.dart';
import 'package:chronosky/features/alarm_audio/state/default_ring_sound.dart';
import 'package:chronosky/features/calendars/services/device_calendars.dart';
import 'package:chronosky/app/background_refresh.dart';
import 'package:chronosky/app/notification_sources.dart';
import 'package:chronosky/features/calendars/services/calendar_background_refresh.dart';
import 'package:chronosky/features/calendars/state/calendar_providers.dart';
import 'package:chronosky/features/calendars/state/phone_calendars_provider.dart';
import 'package:chronosky/features/diagnostics/services/diagnostics_log.dart';
import 'package:chronosky/features/notifications/services/device_sounds.dart';
import 'package:chronosky/features/notifications/services/local_scheduled_notifier.dart';
import 'package:chronosky/features/purchases/services/device_receipt_capture.dart';
import 'package:chronosky/core/logger.dart';
import 'package:chronosky/features/purchases/services/receipt_capture.dart';
import 'package:chronosky/features/notifications/services/notification_coordinator.dart';
import 'package:chronosky/features/notifications/services/package_alarm_ringer.dart';
import 'package:chronosky/features/purchases/services/purchase_schedule_deadlines.dart';
import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/design_system/app_notices.dart';
import 'package:chronosky/design_system/section_error_view.dart';
import 'package:chronosky/app/startup_failure_app.dart';
import 'package:chronosky/persistence/local/app_database.dart';
import 'package:chronosky/persistence/local/migration_helper.dart';
import 'package:chronosky/persistence/local_preference_repository.dart';
import 'package:chronosky/features/purchases/data/local_purchase_repository.dart';
import 'package:chronosky/features/schedule/data/local_schedule_repository.dart';
import 'package:chronosky/features/work_plans/data/local_template_repository.dart';
import 'package:chronosky/features/workspace/data/local_todo_repository.dart';
import 'package:chronosky/persistence/preference_repository.dart';
import 'package:chronosky/features/purchases/data/purchase_repository.dart';
import 'package:chronosky/features/workspace/data/todo_repository.dart';
import 'package:chronosky/features/purchases/data/demo_purchases.dart';
import 'package:chronosky/features/schedule/state/schedule_state_provider.dart';
import 'package:chronosky/features/analytics/state/analytics_provider.dart';
import 'package:chronosky/features/purchases/state/purchase_provider.dart';
import 'package:chronosky/features/purchases/state/store_policy_provider.dart';
import 'package:chronosky/features/purchases/data/local_store_policy_repository.dart';
import 'package:chronosky/features/purchases/data/store_policy_repository.dart';
import 'package:chronosky/features/purchases/data/local_receipt_finding_repository.dart';
import 'package:chronosky/features/purchases/data/receipt_finding_repository.dart';
import 'package:chronosky/features/settings/state/settings_provider.dart';
import 'package:chronosky/features/schedule/ui/deadline_chips.dart';
import 'package:chronosky/features/workspace/state/todo_provider.dart';
import 'package:chronosky/app/home_screen.dart';

/// Wired object graph, so the composition can be built and inspected without
/// mounting the app.
@immutable
class AppDependencies {
  const AppDependencies({
    required this.db,
    required this.logger,
    required this.scheduleRepo,
    required this.todoRepo,
    required this.prefRepo,
    required this.purchaseRepo,
    required this.storePolicyRepo,
    required this.findingRepo,
    required this.scheduleStateProvider,
  });

  final AppDatabase db;
  final Logger logger;
  final LocalScheduleRepository scheduleRepo;
  final TodoRepository todoRepo;
  final PreferenceRepository prefRepo;
  final PurchaseRepository purchaseRepo;
  final StorePolicyRepository storePolicyRepo;
  final ReceiptFindingRepository findingRepo;
  final ScheduleStateProvider scheduleStateProvider;
}

/// Opens the database, runs the one-time SharedPreferences migration and
/// wires the repositories and providers.
///
/// Separated from [main] so a test can build the same graph over an in-memory
/// database: previously main() reached for the AppDatabase singleton directly,
/// leaving startup and migration -- the riskiest path in the app -- with no
/// way to be exercised together.
@visibleForTesting
Future<AppDependencies> composeDependencies({
  AppDatabase? database,
  Logger? logger,
}) async {
  final resolvedLogger = logger ?? createLogger(debugMode: kDebugMode);
  final db = database ?? AppDatabase.instance;

  await MigrationHelper.migrateIfNeeded(db, resolvedLogger);

  final scheduleRepo = LocalScheduleRepository(db.dayPlanDao, db.taskDao);
  final templateRepo = LocalTemplateRepository(db.templateDao);
  final prefRepo = LocalPreferenceRepository(db.preferenceDao);
  final todoRepo = LocalTodoRepository(db.todoItemDao);
  final purchaseRepo = LocalPurchaseRepository(db.purchaseDao);
  final storePolicyRepo = LocalStorePolicyRepository(db.storePolicyDao);
  final findingRepo = LocalReceiptFindingRepository(
    db.receiptFindingDao,
    logger: resolvedLogger,
  );

  return AppDependencies(
    db: db,
    logger: resolvedLogger,
    scheduleRepo: scheduleRepo,
    todoRepo: todoRepo,
    prefRepo: prefRepo,
    purchaseRepo: purchaseRepo,
    storePolicyRepo: storePolicyRepo,
    findingRepo: findingRepo,
    scheduleStateProvider: ScheduleStateProvider(
      scheduleRepo: scheduleRepo,
      templateRepo: templateRepo,
      prefRepo: prefRepo,
      logger: resolvedLogger,
    ),
  );
}

/// The diagnostics log in the app's private support directory, or in
/// memory when that cannot be opened.
Future<DiagnosticsLog> _openDiagnostics() async {
  if (kIsWeb) return DiagnosticsLog.inMemory();
  try {
    return await DiagnosticsLog.open(await getApplicationSupportDirectory());
  } catch (e) {
    debugPrint('Diagnostics log unavailable, keeping it in memory: $e');
    return DiagnosticsLog.inMemory();
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  AppTheme.registerFontLicenses();

  // Problems are also kept on the phone, for "Copy diagnostics" in Profile
  // (plan 0002, phase 3). If its file cannot be opened it keeps them in
  // memory: diagnostics must never be why the app fails to start.
  final diagnostics = await _openDiagnostics();
  diagnostics.startSession(DateTime.now());
  final logger = RecordingLogger(
    createLogger(debugMode: kDebugMode),
    diagnostics,
  );

  // Nothing may fail silently. Several write paths are fired from UI callbacks
  // without awaiting, so a throw that escapes a repository surfaces here and
  // nowhere else — previously it was discarded and the user was left looking
  // at an optimistic update that never persisted.
  //
  // And nothing may take the rest of the app down with it (ADR 0008
  // amendment): a widget that fails to build shows SectionErrorView in its
  // own space, and anything else uncaught is logged and told to the user as
  // a toast, while every other screen keeps working.
  FlutterError.onError = (details) {
    logger.error(
      'Uncaught framework error',
      details.exception,
      details.stack,
    );
    FlutterError.presentError(details);
    if (AppNotices.shouldToast(details)) AppNotices.unexpected();
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    logger.error('Uncaught async error', error, stack);
    AppNotices.unexpected();
    return true; // handled: reporting it is the recovery
  };
  ErrorWidget.builder = SectionErrorView.builder;

  logger.info('App starting...');

  if (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
    await windowManager.ensureInitialized();
    WindowOptions windowOptions = const WindowOptions(
      size: Size(1200, 800),
      minimumSize: Size(800, 600),
      center: true,
      backgroundColor: Colors.transparent,
      skipTaskbar: false,
      titleBarStyle: TitleBarStyle.hidden,
    );
    await windowManager.waitUntilReadyToShow(windowOptions, () async {
      await windowManager.show();
      await windowManager.focus();
    });
    // Intercept the close so pending state (recurring dismissals) is flushed
    // to disk before the process exits; the handler destroys the window once
    // the flush completes.
    await windowManager.setPreventClose(true);
  }

  // Opening the database is the one failure nothing can work without. It
  // used to leave a blank window; now it says so and offers to try again.
  final AppDependencies deps;
  try {
    deps = await composeDependencies(logger: logger);
  } catch (e, stackTrace) {
    logger.error('Could not open Chronos data at startup', e, stackTrace);
    runApp(StartupFailureApp(error: e, onRetry: main));
    return;
  }

  if (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
    windowManager.addListener(
      _WindowHandler(deps.scheduleStateProvider, deps.db, logger),
    );
  }

  final audioStore = AudioStore(logger);

  // The app-wide ring sound. Loaded before the first frame so the first sync
  // arms alarms with it rather than re-arming them a moment later.
  final defaultRingSound =
      DefaultRingSound(prefRepo: deps.prefRepo, logger: logger);
  await defaultRingSound.load();

  // Rings alarms, timers and ringing reminders with the OS (ADR 0017).
  // Initialised before the first frame so that when an alarm opens the app
  // over the lock screen, the ringing alarm is already known and the alarm
  // screen shows at once. A failure is logged, not fatal: the app still runs,
  // and the coordinator logs every arm that fails.
  // Re-reads phone calendars while Chronos is closed, when a calendar
  // reminder is set (Android; ADR 0020). Never fatal.
  final calendarRefresh = await WorkmanagerCalendarRefresh.forThisPlatform(
    logger,
  );

  final ringer = PackageAlarmRinger(logger);
  try {
    await ringer.initialise();
  } catch (e, stackTrace) {
    logger.error('Could not initialise the alarm ringer', e, stackTrace);
  }

  // Reclaims sounds nothing points at any more. Deliberately after startup
  // rather than on delete: sounds are content-addressed, so several tasks can
  // share one file and "delete mine" would take it from the others. Fired
  // without awaiting — the app must not wait on housekeeping to show a frame.
  unawaited(
    _sweepUnusedSounds(
      deps.todoRepo,
      deps.db,
      deps.prefRepo,
      audioStore,
      logger,
    ),
  );

  // Sample purchases for the Receipts tab, once per install. Here rather than
  // in SettingsProvider beside the Workspace samples so that settings does
  // not have to depend on the purchases feature just to write three rows.
  unawaited(
    seedDemoPurchasesIfNeeded(
      purchaseRepo: deps.purchaseRepo,
      prefRepo: deps.prefRepo,
      logger: logger,
    ),
  );

  runApp(
    MyApp(
      scheduleStateProvider: deps.scheduleStateProvider,
      scheduleRepo: deps.scheduleRepo,
      todoRepo: deps.todoRepo,
      prefRepo: deps.prefRepo,
      purchaseRepo: deps.purchaseRepo,
      storePolicyRepo: deps.storePolicyRepo,
      findingRepo: deps.findingRepo,
      audioStore: audioStore,
      defaultRingSound: defaultRingSound,
      diagnostics: diagnostics,
      ringer: ringer,
      calendarRefresh: calendarRefresh,
      logger: logger,
    ),
  );
}

/// Deletes saved sounds nothing references: no todo item (alarms, timers),
/// no task or plan task's ringing reminder, and not the default ring sound.
///
/// Reads once rather than subscribing: this is a one-off at startup, and a
/// long-lived subscription would re-sweep on every edit for no benefit.
/// Failures are logged and swallowed — reclaiming disk space must never stop
/// the app from starting, and a sound kept by mistake costs only space.
Future<void> _sweepUnusedSounds(
  TodoRepository todoRepo,
  AppDatabase db,
  PreferenceRepository prefRepo,
  AudioStore audioStore,
  Logger logger,
) async {
  try {
    // Read from storage, not from the live setting: if it cannot be read the
    // sweep is skipped, because deleting the user's default song by mistake
    // is worse than keeping a few unused files until the next launch.
    final defaultSound = await prefRepo.get(DefaultRingSound.storedPrefKey);
    final keepDefault = defaultSound.fold(
      onSuccess: (value) => value ?? '',
      onFailure: (_) => null,
    );
    if (keepDefault == null) {
      logger.warning('Skipped the sound sweep: default ring sound unreadable');
      return;
    }
    final items = await todoRepo.watchTodos().first;
    final reminderSounds = await db.referencedReminderSounds();
    await audioStore.sweepUnreferenced([
      ...items.map((item) => item.audioFilePath),
      ...reminderSounds,
      keepDefault,
    ]);
  } catch (e, stackTrace) {
    logger.error('Could not sweep unused sounds', e, stackTrace);
  }
}

class _WindowHandler extends WindowListener {
  final ScheduleStateProvider stateProvider;
  final AppDatabase db;
  final Logger logger;
  _WindowHandler(this.stateProvider, this.db, this.logger);

  @override
  void onWindowClose() async {
    // preventClose is enabled, so the window stays open until we explicitly
    // destroy it — giving the async flush time to finish.
    if (await windowManager.isPreventClose()) {
      try {
        await stateProvider.flushState();
        // Closing checkpoints the WAL. Without it even a clean exit left one
        // behind, to be recovered on the next launch.
        await db.close();
      } catch (e, stackTrace) {
        // Never block the close on a failed flush: the window must still go
        // away, and the error is worth a record rather than a hang.
        logger.error('Failed to flush state on window close', e, stackTrace);
      } finally {
        await windowManager.setPreventClose(false);
        await windowManager.destroy();
      }
    }
  }

  // Re-focusing the window is the desktop equivalent of an app "resume": if the
  // app was left open past midnight, advance the rolling week so recurring
  // templates repopulate the new day. No-ops when the date is unchanged.
  @override
  void onWindowFocus() {
    stateProvider.refreshIfDateChanged();
  }
}

class MyApp extends StatelessWidget {
  final ScheduleStateProvider scheduleStateProvider;
  final LocalScheduleRepository scheduleRepo;
  final TodoRepository todoRepo;
  final PreferenceRepository prefRepo;
  final PurchaseRepository purchaseRepo;
  final StorePolicyRepository storePolicyRepo;
  final ReceiptFindingRepository findingRepo;
  final AudioStore audioStore;
  final DefaultRingSound defaultRingSound;
  final DiagnosticsLog diagnostics;
  final AlarmRinger ringer;
  final CalendarBackgroundRefresh calendarRefresh;
  final Logger logger;

  const MyApp({
    super.key,
    required this.scheduleStateProvider,
    required this.scheduleRepo,
    required this.todoRepo,
    required this.prefRepo,
    required this.purchaseRepo,
    required this.storePolicyRepo,
    required this.findingRepo,
    required this.audioStore,
    required this.defaultRingSound,
    required this.diagnostics,
    required this.ringer,
    this.calendarRefresh = const NoCalendarBackgroundRefresh(),
    required this.logger,
  });

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // One store for the whole app: the pick sites save through it and the
        // alarm service resolves through it, so both agree on where a sound
        // lives.
        Provider<AudioStore>.value(value: audioStore),
        // What everything set to Ring plays when it has no song of its own.
        // The alarm service and the coordinator get it as a plain
        // ValueListenable, so neither imports the alarm-audio feature.
        ChangeNotifierProvider<DefaultRingSound>.value(value: defaultRingSound),
        ChangeNotifierProvider<DiagnosticsLog>.value(value: diagnostics),
        // The phone's calendars on the schedule (ADR 0020).
        ...calendarProviders(
          device: PluginDeviceCalendars.forThisPlatform(),
          prefRepo: prefRepo,
          logger: logger,
          background: calendarRefresh,
        ),
        // Camera, photo and PDF receipt reading for the Receipts tab. Created
        // here because it is platform wiring: the feature sees only the
        // interface, and tests supply a fake.
        Provider<ReceiptCapture>(create: (_) => DeviceReceiptCapture(logger)),
        Provider<ReceiptFindingRepository>.value(value: findingRepo),
        // The phone's own sounds, for the reminder sound (Profile). Platform
        // wiring like the above: Settings sees only the interface.
        Provider<DeviceSounds>(
          create: (_) => ChannelDeviceSounds.forThisPlatform(),
        ),
        ChangeNotifierProvider.value(value: scheduleStateProvider),
        ChangeNotifierProvider(
          create: (_) => AnalyticsProvider(scheduleStateProvider, scheduleRepo),
        ),
        ChangeNotifierProvider(
          create: (_) => TodoProvider(todoRepo, prefRepo: prefRepo),
        ),
        ChangeNotifierProvider(
          create: (_) => PurchaseProvider(purchaseRepo),
        ),
        ChangeNotifierProvider(
          create: (_) => StorePolicyProvider(storePolicyRepo, logger: logger),
        ),
        ChangeNotifierProvider(
          // Not lazy: it seeds the Workspace samples on a first run, and the
          // user may open any tab first.
          create: (_) {
            final settings = SettingsProvider(
              prefRepo: prefRepo,
              todoRepo: todoRepo,
              logger: logger,
            );
            unawaited(settings.seedDemoItemsIfNeeded());
            return settings;
          },
          lazy: false,
        ),
        // Return and warranty deadlines on the schedule. Bridged here so that
        // `schedule` never imports `purchases` (plan 0001, D4): the schedule
        // knows only ScheduleDeadlines. Rebuilt when the purchases or the
        // sample-content switch change, the same filter the Receipts tab uses.
        ProxyProvider2<PurchaseProvider, SettingsProvider, ScheduleDeadlines>(
          update: (_, purchases, settings, __) => PurchaseScheduleDeadlines(
            purchases.purchases,
            includeDemo: settings.demoVisible,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => AlarmSchedulerService(
            todoRepo,
            logger,
            audioStore: audioStore,
            ringer: ringer,
            defaultRingSound: defaultRingSound,
          ),
          lazy: false, // Alarms must arm at startup, not on first UI access.
        ),
        ChangeNotifierProvider(
          // The single owner of the OS notification schedule: every source
          // leaves through here, because replacing the schedule wholesale only
          // stays correct with one caller. Sources are assembled here, the one
          // place allowed to import every feature.
          create: (context) => NotificationCoordinator(
            // The same list the background refresh builds (ADR 0020).
            sources: appNotificationSources(
              todoRepo: todoRepo,
              scheduleRepo: scheduleRepo,
              purchaseRepo: purchaseRepo,
              calendars: context.read<PhoneCalendarsProvider>(),
            ),
            prefRepo: prefRepo,
            logger: logger,
            notifier: LocalScheduledNotifier(logger),
            ringer: ringer,
            defaultRingSound: defaultRingSound,
          ),
          // Must arm at startup, not on first UI access: a user who never
          // opens the Tasks tab still expects their reminders.
          lazy: false,
        ),
      ],
      child: MaterialApp(
        title: 'Chronos',
        debugShowCheckedModeBanner: false,
        // Lets services and global handlers show an error toast without a
        // BuildContext (AppNotices).
        scaffoldMessengerKey: AppNotices.messengerKey,
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [
          Locale('en', 'US'),
        ],
        theme: AppTheme.dark,
        // Applied here rather than per screen because `builder` wraps every
        // route, including dialogs and bottom sheets, which build in their own
        // subtree and would otherwise escape the cap. See
        // AppResponsive.maxTextScale for why there is a cap at all.
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: AppResponsive.clampedTextScaler(context),
          ),
          child: child ?? const SizedBox.shrink(),
        ),
        home: const ChronosHome(),
      ),
    );
  }
}
