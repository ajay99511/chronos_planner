import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'package:chronosky/core/logger.dart';
import 'package:chronosky/features/notifications/services/scheduled_notification.dart';
import 'package:chronosky/features/notifications/services/scheduled_notifier.dart';
import 'package:chronosky/domain/reminder_sound.dart';
import 'package:chronosky/domain/reminder_tone.dart';

/// Schedules notifications through `flutter_local_notifications`.
///
/// Thin by design: every decision about *which* notifications to schedule and
/// what identity they get lives in `scheduled_notification.dart`,
/// `task_reminders.dart` and `purchase_reminders.dart`, and is unit-tested. What is left here is platform
/// wiring, which needs a device to verify — see docs/decisions/0010.
///
/// Delivery also depends on two receivers being declared in
/// `android/app/src/main/AndroidManifest.xml`. Without them the OS fires the
/// broadcast and nothing listens, so nothing is ever shown — a failure no test
/// in this repo can see. See docs/TASK_REMINDERS_DESIGN.md §2.
class LocalScheduledNotifier implements ScheduledNotifier {
  LocalScheduledNotifier(
    this._logger, {
    FlutterLocalNotificationsPlugin? plugin,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final Logger _logger;
  final FlutterLocalNotificationsPlugin _plugin;

  bool _initialised = false;

  /// Alarms: maximum importance, and the system treats them as alarm-category.
  static const AndroidNotificationChannel _alarmChannel =
      AndroidNotificationChannel(
    'chronos_alarms',
    'Alarms',
    description: 'Scheduled alarms you set in Chronos.',
    importance: Importance.max,
    playSound: true,
    enableVibration: true,
  );

  /// Return and warranty deadlines: their own channel per tone.
  ///
  /// **Not the task-reminder channel**, though both are nudges and share the
  /// chosen tone: someone who mutes task reminders in Android's settings must
  /// not silently lose a return deadline as a side effect, and that failure
  /// would be invisible. **One per tone** for the same reason reminders are:
  /// a channel's sound is fixed once it exists.
  @visibleForTesting
  static AndroidNotificationChannel deadlineChannel(ReminderSound sound) =>
      AndroidNotificationChannel(
        deadlineChannelIdFor(sound),
        'Return & warranty deadlines',
        description: 'Nudges before a return window or a warranty ends.',
        importance: Importance.high,
        playSound: true,
        enableVibration: true,
        sound: channelSound(sound),
        audioAttributesUsage: AudioAttributesUsage.notification,
      );

  /// What a channel for [sound] plays: a bundled tone's raw resource, the
  /// chosen sound's `content://` address, or null for the phone's default.
  @visibleForTesting
  static AndroidNotificationSound? channelSound(ReminderSound sound) {
    if (sound.isCustom) return UriAndroidNotificationSound(sound.uri);
    final resource = sound.tone!.resource;
    return resource == null
        ? null
        : RawResourceAndroidNotificationSound(resource);
  }

  /// The tone-independent deadline channel used by development builds before
  /// deadlines followed the reminder tone. Never released; removed so it does
  /// not linger in a test device's settings.
  static const String _legacyDeadlineChannelId = 'chronos_deadlines_v1';

  /// The channel a notification of [kind] is posted on.
  ///
  /// Exhaustive on purpose: a new kind fails to compile here until someone
  /// decides where it belongs, rather than falling silently onto whichever
  /// channel a boolean happened to default to.
  @visibleForTesting
  static AndroidNotificationChannel channelFor(
    ScheduledNotificationKind kind,
    ReminderSound reminderSound,
  ) =>
      switch (kind) {
        ScheduledNotificationKind.alarm ||
        ScheduledNotificationKind.timer =>
          _alarmChannel,
        ScheduledNotificationKind.reminder ||
        ScheduledNotificationKind.reminderEnd ||
        ScheduledNotificationKind.calendarEvent ||
        ScheduledNotificationKind.calendarEventEnd =>
          _reminderChannel(reminderSound),
        ScheduledNotificationKind.returnLead ||
        ScheduledNotificationKind.returnLastDay ||
        ScheduledNotificationKind.warrantyEnd =>
          deadlineChannel(reminderSound),
      };

  /// The reminder channel id used before tones existed.
  ///
  /// Removed on first run of this build so it stops cluttering the user's
  /// notification settings. Kept as a literal because the id is history: it
  /// can never be derived from the current scheme.
  static const String _legacyReminderChannelId = 'chronos_reminders';

  /// The reminder sound whose channels are currently in place, if any.
  ///
  /// Tracked so [sync] can skip the channel churn when nothing changed, which
  /// is the common case — it runs on every repository emission.
  ReminderSound? _installedSound;

  /// Reminders: a separate channel per tone, deliberately.
  ///
  /// Two things are going on here.
  ///
  /// **Separate from alarms** because Android's per-channel settings are the
  /// user's own control surface, and that is what lets someone mute task
  /// nudges while keeping alarms loud. One shared channel takes that away.
  ///
  /// **One channel per tone** because a channel's sound is immutable once
  /// created — the user owns it, and re-creating the same id updates only the
  /// name and description. Changing the reminder sound therefore means a new
  /// channel, not an edited one. See `reminder_tone.dart`.
  static AndroidNotificationChannel _reminderChannel(ReminderSound sound) =>
      AndroidNotificationChannel(
        reminderChannelIdFor(sound),
        'Task reminders',
        description: 'Nudges before a scheduled task starts.',
        importance: Importance.high,
        playSound: true,
        enableVibration: true,
        sound: channelSound(sound),
        // `notification`, not `alarm`: alarm usage plays through the alarm
        // stream, which pierces silent mode and Do Not Disturb. That is right
        // for an alarm clock and wrong for a nudge about a calendar block —
        // a reminder that overrides DND during a meeting is the behaviour
        // that gets an app muted permanently. Flip this to
        // AudioAttributesUsage.alarm if reminders should be unmissable.
        audioAttributesUsage: AudioAttributesUsage.notification,
      );

  /// Installs the reminder and deadline channels for [sound] and removes
  /// every other reminder or deadline channel this app has.
  ///
  /// The teardown matters: without it every sound the user ever tried would
  /// remain listed under "Task reminders" in Android's settings, each with its
  /// own volume and vibration switches, which is incomprehensible. The cost is
  /// that per-channel tweaks on an abandoned sound are lost — acceptable,
  /// because the user has just chosen a different one.
  ///
  /// The installed channels are listed rather than derived from the tones,
  /// because a sound the user chose names its channel by its address, which
  /// nothing here remembers once another is chosen.
  Future<void> _installReminderChannel(ReminderSound sound) async {
    final android = _android;
    if (android == null) return;
    if (_installedSound == sound) return;

    await android.createNotificationChannel(_reminderChannel(sound));
    await android.createNotificationChannel(deadlineChannel(sound));
    final keep = {reminderChannelIdFor(sound), deadlineChannelIdFor(sound)};
    final List<String> stale;
    try {
      stale = [
        for (final c in await android.getNotificationChannels() ??
            const <AndroidNotificationChannel>[])
          if (isReplaceableSoundChannel(c.id) && !keep.contains(c.id)) c.id,
      ];
    } catch (e) {
      // Leaving an old channel listed is untidy, not broken.
      _logger.debug('Could not list notification channels: $e');
      _installedSound = sound;
      return;
    }
    for (final id in stale) {
      try {
        await android.deleteNotificationChannel(channelId: id);
      } catch (e) {
        _logger.debug('Could not delete channel $id: $e');
      }
    }
    _installedSound = sound;
  }

  /// Whether [id] is a reminder or deadline channel that follows the chosen
  /// sound, and so is removed when another sound is chosen. Never the alarm
  /// channel.
  @visibleForTesting
  static bool isReplaceableSoundChannel(String id) =>
      id.startsWith('chronos_reminders_') ||
      id.startsWith('chronos_deadlines_');

  @override
  Future<void> initialise() async {
    if (_initialised || kIsWeb) return;

    // zonedSchedule needs a real IANA zone. Without it tz.local is UTC and
    // every notification fires at the wrong wall-clock time; a fixed offset
    // would be wrong twice a year instead, which is worse because it looks
    // correct.
    tz_data.initializeTimeZones();
    await _resolveLocalZone();

    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/launcher_icon'),
        iOS: DarwinInitializationSettings(),
        macOS: DarwinInitializationSettings(),
        linux: LinuxInitializationSettings(defaultActionName: 'Open Chronos'),
        windows: WindowsInitializationSettings(
          appName: 'Chronos',
          appUserModelId: 'io.github.ajay99511.chronos_planner',
          guid: 'd4f7a1e2-8c3b-4a59-9f2d-6b1e7c0a5d38',
        ),
      ),
    );

    // The alarm channel here. The reminder and deadline channels depend on
    // the tone the user has chosen, which sync() knows and initialise() does
    // not.
    final android = _android;
    if (android != null) {
      await android.createNotificationChannel(_alarmChannel);
      // An earlier build used a single un-versioned reminder channel with no
      // custom sound. It is not referenced any more, but a channel the app
      // stops using does not disappear — it stays listed under the app's
      // notification settings forever, and a stale channel with no sound is
      // exactly the thing to blame when a tone seems not to work.
      for (final id in [
        _legacyReminderChannelId,
        _legacyDeadlineChannelId,
        for (final suffix in retiredToneChannelSuffixes) ...[
          'chronos_reminders_${suffix}_$reminderChannelVersion',
          'chronos_deadlines_${suffix}_$reminderChannelVersion',
        ],
      ]) {
        try {
          await android.deleteNotificationChannel(channelId: id);
        } catch (e) {
          _logger.debug('No legacy channel $id to remove: $e');
        }
      }
    }
    _initialised = true;
  }

  /// Re-reads the device timezone and points `tz.local` at it.
  ///
  /// Called on every [sync] rather than once at startup: a user who flies
  /// across zones keeps the same process alive, and a reminder resolved
  /// against the old zone fires at the wrong local time with nothing to
  /// indicate why.
  Future<void> _resolveLocalZone() async {
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } catch (e, stackTrace) {
      // Leaves tz.local as whatever it was (UTC on a first failure). Logged
      // loudly because notifications will be offset, which is a correctness
      // failure rather than a cosmetic one.
      _logger.error('Could not resolve the device timezone', e, stackTrace);
    }
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  @override
  Future<bool> hasPermission() async {
    if (kIsWeb) return false;
    final android = _android;
    if (android == null) return true; // Desktop and iOS need no equivalent.
    return await android.areNotificationsEnabled() ?? false;
  }

  @override
  Future<bool> requestPermission() async {
    if (kIsWeb) return false;
    final android = _android;
    if (android == null) return hasPermission();

    // Two separate grants on modern Android: delivery, and the right to be
    // exact. An inexact alarm can be deferred by Doze for minutes or longer,
    // which is useless for an alarm clock and not much better for a reminder
    // whose whole value is arriving before the task starts.
    final granted = await android.requestNotificationsPermission() ?? false;
    try {
      await android.requestExactAlarmsPermission();
    } catch (e) {
      // Not fatal: on API 33+ USE_EXACT_ALARM is granted at install, so this
      // call is only meaningful on 31-32.
      _logger.warning('Exact-alarm permission request failed: $e');
    }
    try {
      // Android 14+ only lets an app show an alarm over the lock screen with
      // this grant. Refused, an alarm still rings — as a heads-up
      // notification instead of a full-screen one.
      await android.requestFullScreenIntentPermission();
    } catch (e) {
      _logger.warning('Full-screen alert permission request failed: $e');
    }
    return granted;
  }

  @override
  Future<void> sync(
    List<ScheduledNotification> items, {
    ReminderSound reminderSound = ReminderSound.fallback,
  }) async {
    if (kIsWeb) return;
    await initialise();
    // The zone can change without the process restarting, and a stale zone
    // silently offsets everything scheduled below.
    await _resolveLocalZone();
    await _installReminderChannel(reminderSound);
    await cancelAll();

    var scheduled = 0;
    for (final item in items) {
      try {
        await _plugin.zonedSchedule(
          id: item.notificationId,
          title: item.title,
          body: item.body,
          scheduledDate: tz.TZDateTime.from(item.fireAt, tz.local),
          // exactAllowWhileIdle is the point of the exercise: anything else is
          // subject to Doze batching.
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          payload: '${item.kind.name}:${item.ownerId}',
          notificationDetails: _detailsFor(item, reminderSound),
        );
        scheduled++;
      } catch (e, stackTrace) {
        // One bad item must not stop the rest from being scheduled.
        _logger.error(
          'Could not schedule ${item.kind.name} ${item.ownerId}',
          e,
          stackTrace,
        );
      }
    }
    _logger.info('Scheduled $scheduled notification(s) with the OS');
  }

  NotificationDetails _detailsFor(
    ScheduledNotification item,
    ReminderSound reminderSound,
  ) {
    // A ringing item reaches this notifier only where nothing can ring it
    // (desktop, or no ringer wired): it still goes out as an alarm, so a task
    // reminder set to ring is never quieter than one set to notify.
    final isAlarm = item.rings || item.kind == ScheduledNotificationKind.alarm;
    final channel =
        isAlarm ? _alarmChannel : channelFor(item.kind, reminderSound);
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channel.id,
        channel.name,
        channelDescription: channel.description,
        importance: channel.importance,
        priority: isAlarm ? Priority.high : Priority.defaultPriority,
        category: isAlarm
            ? AndroidNotificationCategory.alarm
            : AndroidNotificationCategory.reminder,
        // An alarm the user can brush away by accident is not an alarm. A
        // reminder that cannot be brushed away is an annoyance, so the two
        // differ here on purpose.
        ongoing: isAlarm,
        autoCancel: !isAlarm,
      ),
      // timeSensitive for both, not `critical` for alarms: critical needs an
      // Apple entitlement this app does not hold, and requesting a level that
      // is refused is worse than the level below it.
      iOS: const DarwinNotificationDetails(
        interruptionLevel: InterruptionLevel.timeSensitive,
      ),
      macOS: const DarwinNotificationDetails(),
    );
  }

  @override
  Future<void> previewReminderSound({
    required ReminderSound reminderSound,
  }) async {
    if (kIsWeb) return;
    await initialise();
    // The channel has to exist, and carry this sound, before anything
    // posted against it can make a noise.
    await _installReminderChannel(reminderSound);

    final label = reminderSound.label;
    try {
      await _plugin.show(
        id: notificationIdFor('preview:${reminderSound.channelSuffix}'),
        title: 'Reminder sound',
        body: reminderSound.isCustom
            ? '$label — plays once; swipe this away to stop it.'
            : reminderSound.ringsForTenSeconds
                ? '$label — rings for about ten seconds.'
                : '$label — the short sound your phone uses.',
        payload: 'preview:${reminderSound.channelSuffix}',
        notificationDetails: _detailsFor(
          ScheduledNotification(
            kind: ScheduledNotificationKind.reminder,
            ownerId: 'preview',
            title: 'Reminder sound',
            body: '',
            fireAt: DateTime.now(),
          ),
          reminderSound,
        ),
      );
    } catch (e, stackTrace) {
      _logger.error('Could not show the tone preview', e, stackTrace);
    }
  }

  @override
  Future<void> cancelAll() async {
    if (kIsWeb) return;
    try {
      await _plugin.cancelAll();
    } catch (e, stackTrace) {
      _logger.error('Could not clear scheduled notifications', e, stackTrace);
    }
  }
}
