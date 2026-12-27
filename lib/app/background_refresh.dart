import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:workmanager/workmanager.dart';

import 'package:chronosky/app/notification_sources.dart';
import 'package:chronosky/core/logger.dart';
import 'package:chronosky/features/alarm_audio/state/default_ring_sound.dart';
import 'package:chronosky/features/calendars/services/calendar_background_refresh.dart';
import 'package:chronosky/features/calendars/services/device_calendars.dart';
import 'package:chronosky/features/calendars/state/phone_calendars_provider.dart';
import 'package:chronosky/features/notifications/services/alarm_ringer.dart';
import 'package:chronosky/features/notifications/services/local_scheduled_notifier.dart';
import 'package:chronosky/features/notifications/services/notification_coordinator.dart';
import 'package:chronosky/features/notifications/services/package_alarm_ringer.dart';
import 'package:chronosky/features/notifications/services/scheduled_notifier.dart';
import 'package:chronosky/features/purchases/data/local_purchase_repository.dart';
import 'package:chronosky/features/schedule/data/local_schedule_repository.dart';
import 'package:chronosky/features/workspace/data/local_todo_repository.dart';
import 'package:chronosky/persistence/local/app_database.dart';
import 'package:chronosky/persistence/local_preference_repository.dart';

/// The background job's name, as WorkManager hands it back.
const String calendarRefreshTask = 'chronos.calendarRefresh';

/// The one periodic job's unique name, so scheduling it twice keeps one.
const String calendarRefreshJob = 'chronos-calendar-refresh';

/// How often the phone's calendars are re-read while Chronos is closed.
///
/// An hour: reminders go out at most an hour before an event, so an event
/// added an hour or more ahead is still reminded about. Android may run it
/// later than asked under Doze; the minimum it allows is 15 minutes.
const Duration calendarRefreshEvery = Duration(hours: 1);

/// Entry point WorkManager starts in a background isolate, with no UI.
@pragma('vm:entry-point')
void backgroundDispatcher() {
  Workmanager().executeTask((task, _) async {
    if (task != calendarRefreshTask) return true;
    return runBackgroundRefresh();
  });
}

/// Re-reads the phone's calendars and re-arms the whole notification
/// schedule from them and from Chronos's own data (ADR 0020, amendment
/// "background refresh", 2026-12-23).
///
/// The whole schedule, because a sync replaces all of it: re-arming only
/// the calendar alerts would cancel every alarm and reminder. It waits for
/// every source before syncing, and changes nothing if one stays silent.
///
/// Returns false on a failure WorkManager should retry. The parameters are
/// for tests; in the job they are the real ones.
Future<bool> runBackgroundRefresh({
  AppDatabase? database,
  DeviceCalendars? device,
  ScheduledNotifier? notifier,
  AlarmRinger? ringer,
  Logger? logger,
  Duration timeout = const Duration(seconds: 30),
}) async {
  final log = logger ?? createLogger(debugMode: kDebugMode);
  final db = database ?? AppDatabase.separateConnection();
  PhoneCalendarsProvider? calendars;
  NotificationCoordinator? coordinator;
  try {
    final prefRepo = LocalPreferenceRepository(db.preferenceDao);
    calendars = PhoneCalendarsProvider(
      device: device ?? PluginDeviceCalendars.forThisPlatform(),
      prefRepo: prefRepo,
      logger: log,
    );
    // Reads the saved choices and, when calendars are on, the events.
    await calendars.load();
    if (!calendars.alertsWanted) {
      // Turned off since the job was scheduled; the app stops it next time
      // it opens. Nothing here needs re-arming.
      log.info('Background refresh: no calendar reminders, nothing to do');
      return true;
    }

    final ring = ringer ?? PackageAlarmRinger(log);
    await ring.initialise();
    final defaultRingSound = DefaultRingSound(prefRepo: prefRepo, logger: log);
    await defaultRingSound.load();

    coordinator = NotificationCoordinator(
      sources: appNotificationSources(
        todoRepo: LocalTodoRepository(db.todoItemDao),
        scheduleRepo: LocalScheduleRepository(db.dayPlanDao, db.taskDao),
        purchaseRepo: LocalPurchaseRepository(db.purchaseDao),
        calendars: calendars,
      ),
      prefRepo: prefRepo,
      logger: log,
      notifier: notifier ?? LocalScheduledNotifier(log),
      ringer: ring,
      defaultRingSound: defaultRingSound,
      autoSync: false,
    );
    final synced = await coordinator.syncWhenAllHeard(timeout: timeout);
    log.info('Background refresh: ${synced ? 'schedule re-armed' : 'skipped'}');
    return synced;
  } catch (e, stackTrace) {
    log.error('Background refresh failed', e, stackTrace);
    return false;
  } finally {
    coordinator?.dispose();
    calendars?.dispose();
    // Its own connection in this isolate: closing checkpoints the WAL.
    if (database == null) await db.close();
  }
}

/// [CalendarBackgroundRefresh] over Android's WorkManager.
///
/// Android only for now: iOS background refresh needs a BGTaskScheduler
/// identifier in Info.plist and AppDelegate registration, and runs at the
/// system's discretion; it is left for when iOS is verified on a device.
class WorkmanagerCalendarRefresh implements CalendarBackgroundRefresh {
  WorkmanagerCalendarRefresh._();

  /// The real job where it can run, nothing elsewhere.
  static Future<CalendarBackgroundRefresh> forThisPlatform(
    Logger logger,
  ) async {
    if (kIsWeb || !Platform.isAndroid) {
      return const NoCalendarBackgroundRefresh();
    }
    try {
      await Workmanager().initialize(backgroundDispatcher);
      return WorkmanagerCalendarRefresh._();
    } catch (e, stackTrace) {
      logger.error('Background refresh unavailable', e, stackTrace);
      return const NoCalendarBackgroundRefresh();
    }
  }

  @override
  Future<void> start() => Workmanager().registerPeriodicTask(
        calendarRefreshJob,
        calendarRefreshTask,
        frequency: calendarRefreshEvery,
        // Keep: re-registering on every launch must not push the next run
        // back by an hour each time.
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      );

  @override
  Future<void> stop() => Workmanager().cancelByUniqueName(calendarRefreshJob);
}
