import 'dart:async';
import 'dart:io';

import 'package:alarm/alarm.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:chronosky/features/notifications/services/alarm_ringer.dart';
import 'package:chronosky/core/logger.dart';
import 'package:chronosky/features/notifications/services/scheduled_notification.dart';

/// Rings alarms with `package:alarm`: `AlarmManager.setAlarmClock` to wake
/// the device on time (exempt from Doze), and a foreground service that loops
/// the sound at alarm volume over the lock screen until it is stopped.
///
/// Platform wiring only, verified on a device rather than in tests: what to
/// arm, keep and replace is decided by [planRingerSync].
///
/// ## Sounds
/// A song is passed as the path `AudioStore` stored, relative to the
/// documents directory, which is how the plugin resolves a relative path on
/// both platforms. A song whose file has gone is armed with no path, so the
/// device's own alarm sound plays: an alarm that rings with the wrong sound
/// is a nuisance, one that is silent is a missed morning.
class PackageAlarmRinger implements AlarmRinger {
  PackageAlarmRinger(this._logger);

  final Logger _logger;
  Future<void>? _initialising;

  @override
  bool get isSupported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  @override
  Future<void> initialise() {
    if (!isSupported) return Future.value();
    return _initialising ??= Alarm.init();
  }

  @override
  Stream<List<RingingAlarm>> get ringing {
    if (!isSupported) return const Stream.empty();
    return Alarm.ringing.map(
      (set) => [
        for (final settings in set.alarms)
          if (_toRinging(settings) case final alarm?) alarm,
      ],
    );
  }

  RingingAlarm? _toRinging(AlarmSettings settings) {
    final payload = RingerPayload.decode(settings.payload);
    return RingingAlarm(
      id: settings.id,
      kind: payload?.kind ?? ScheduledNotificationKind.alarm,
      ownerId: payload?.ownerId ?? '',
      title: settings.notificationSettings.title,
      body: settings.notificationSettings.body,
      originalFireAt: payload?.originalFireAt,
    );
  }

  @override
  Future<void> sync(
    List<ScheduledNotification> items, {
    OrphanCheck? isOrphaned,
  }) async {
    if (!isSupported) return;
    await initialise();

    final current = await Alarm.getAlarms();
    final ringingIds = {
      for (final settings in Alarm.ringing.value.alarms) settings.id,
    };
    final plan = planRingerSync(
      armed: [
        for (final settings in current)
          ArmedAlarm(
            id: settings.id,
            dateTime: settings.dateTime,
            payload: RingerPayload.decode(settings.payload),
            signature: _signatureOf(settings),
          ),
      ],
      wanted: items,
      ringingIds: ringingIds,
      now: DateTime.now(),
      isOrphaned: isOrphaned,
    );

    for (final id in plan.stop) {
      try {
        await Alarm.stop(id);
      } catch (e, stackTrace) {
        _logger.error('Could not disarm alarm $id', e, stackTrace);
      }
    }
    var armed = 0;
    for (final item in plan.arm) {
      try {
        await Alarm.set(alarmSettings: await _settingsFor(item));
        armed++;
      } catch (e, stackTrace) {
        // One bad item must not stop the rest from being armed.
        _logger.error(
          'Could not arm ${item.kind.name} ${item.ownerId}',
          e,
          stackTrace,
        );
      }
    }
    _logger.info(
      'Ringer: ${plan.stop.length} disarmed, $armed armed, '
      '${items.length - plan.arm.length} unchanged',
    );
  }

  /// The signature [ringerSignature] gives an item, rebuilt from what the
  /// platform stored for it.
  String _signatureOf(AlarmSettings settings) {
    final n = settings.notificationSettings;
    return armedSignature(
      title: n.title,
      body: n.body,
      soundPath: RingerPayload.decode(settings.payload)?.soundPath ?? '',
      snoozable: n.androidSnoozeButton != null,
    );
  }

  Future<AlarmSettings> _settingsFor(ScheduledNotification item) async {
    return AlarmSettings(
      id: item.notificationId,
      dateTime: item.fireAt,
      assetAudioPath: await _playablePath(item.soundPath),
      loopAudio: true,
      vibrate: true,
      // Starts quiet and rises: the clock-app behaviour, and kinder than a
      // full-volume song at 6 a.m.
      volumeSettings: VolumeSettings.fade(
        fadeDuration: const Duration(seconds: 15),
      ),
      notificationSettings: NotificationSettings(
        title: item.title,
        body: item.body,
        stopButton: 'Stop',
        androidSnoozeButton: item.snoozable ? 'Snooze' : null,
        // android/app/src/main/res/drawable/ic_stat_alarm.xml; the launcher
        // icon is not monochrome, so Android drew it as a blank square.
        icon: 'ic_stat_alarm',
      ),
      androidSnoozeDuration: item.snoozable ? snoozeDuration : null,
      // Swiping Chronos out of recents must not silence a ringing alarm.
      androidStopAlarmOnTermination: false,
      // Two items due in the same second (an alarm and a task reminder at
      // 07:00) must both ring; by default the second would replace the first.
      allowSameSecondScheduling: true,
      // The iOS warning that a killed app may not ring. Android needs no
      // warning: the alarm is armed with the OS and rings regardless.
      warningNotificationOnKill: Platform.isIOS,
      payload: RingerPayload(
        kind: item.kind,
        ownerId: item.ownerId,
        originalFireAt: item.fireAt,
        soundPath: item.soundPath,
      ).encode(),
    );
  }

  /// [stored] if its file still exists, else null for the device's default
  /// alarm sound.
  Future<String?> _playablePath(String stored) async {
    if (stored.isEmpty) return null;
    try {
      final base = await getApplicationDocumentsDirectory();
      if (await File(p.join(base.path, stored)).exists()) return stored;
      _logger.warning('Alarm sound $stored is missing; using the default');
    } catch (e) {
      _logger.warning('Could not check the alarm sound $stored: $e');
    }
    return null;
  }

  @override
  Future<void> stop(int id) async {
    if (!isSupported) return;
    try {
      await Alarm.stop(id);
    } catch (e, stackTrace) {
      _logger.error('Could not stop alarm $id', e, stackTrace);
    }
  }

  @override
  Future<void> snooze(RingingAlarm alarm, Duration delay) async {
    if (!isSupported) return;
    try {
      final settings = await Alarm.getAlarm(alarm.id);
      if (settings == null) return;
      // Re-arming the same id stops the ring. The payload keeps the original
      // due time, which is how sync recognises a snooze and leaves it be.
      await Alarm.set(
        alarmSettings: settings.copyWith(dateTime: DateTime.now().add(delay)),
      );
    } catch (e, stackTrace) {
      _logger.error('Could not snooze alarm ${alarm.id}', e, stackTrace);
      await stop(alarm.id);
    }
  }
}
