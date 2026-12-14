import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'package:chronosky/features/notifications/services/scheduled_notification.dart';

/// Rings alarms the way the phone's own clock does: a looping sound at alarm
/// volume, over the lock screen, with Stop and Snooze, whether or not the app
/// is running and after a reboot.
///
/// ## Why this is separate from `ScheduledNotifier`
/// A notification is posted and forgotten; its sound is the channel's, short,
/// and cannot be a song the user picked. An alarm clock needs a foreground
/// service playing audio until someone stops it, which is a different
/// mechanism (`package:alarm` on Android and iOS). `NotificationCoordinator`
/// still owns the whole schedule and splits it: items that [ScheduledNotification.rings]
/// come here, everything else goes to the notifier. See ADR 0017.
///
/// A seam, so what is armed, kept and replaced is unit-tested without a
/// device: the decisions live in [planRingerSync], the platform calls in
/// `PackageAlarmRinger`.
abstract interface class AlarmRinger {
  /// Whether this platform can ring at all. When false the coordinator sends
  /// ringing items to the notifier instead, as alarm-channel notifications.
  bool get isSupported;

  /// Prepares the platform. Safe to call more than once.
  Future<void> initialise();

  /// Makes the armed set match [items], every one of which rings.
  ///
  /// Like `ScheduledNotifier.sync`, exactly one object may call this. Unlike
  /// it, an alarm that is ringing or snoozed is left alone even when [items]
  /// no longer contains it — see [planRingerSync] — unless [isOrphaned] says
  /// what armed it is gone, such as an alarm deleted while snoozed.
  Future<void> sync(
    List<ScheduledNotification> items, {
    OrphanCheck? isOrphaned,
  });

  /// What is ringing right now, for the in-app alarm screen.
  Stream<List<RingingAlarm>> get ringing;

  /// Stops the alarm with notification id [id].
  Future<void> stop(int id);

  /// Stops [alarm] and rings it again after [delay].
  Future<void> snooze(RingingAlarm alarm, Duration delay);
}

/// How long a snooze lasts, from the in-app screen and the notification.
const Duration snoozeDuration = Duration(minutes: 10);

/// An alarm that is ringing, as the in-app alarm screen shows it.
@immutable
class RingingAlarm {
  const RingingAlarm({
    required this.id,
    required this.kind,
    required this.ownerId,
    required this.title,
    required this.body,
    this.originalFireAt,
  });

  /// The ringer's id for it, which [AlarmRinger.stop] takes.
  final int id;
  final ScheduledNotificationKind kind;

  /// The alarm, task or timer it belongs to.
  final String ownerId;
  final String title;
  final String body;

  /// When it was first due, before any snooze.
  final DateTime? originalFireAt;

  /// Whether the alarm screen offers a snooze.
  bool get snoozable => kind != ScheduledNotificationKind.timer;

  @override
  bool operator ==(Object other) =>
      other is RingingAlarm &&
      other.id == id &&
      other.kind == kind &&
      other.ownerId == ownerId &&
      other.title == title &&
      other.body == body &&
      other.originalFireAt == originalFireAt;

  @override
  int get hashCode =>
      Object.hash(id, kind, ownerId, title, body, originalFireAt);

  @override
  String toString() => 'RingingAlarm(${kind.name}:$ownerId #$id)';
}

/// What the ringer stores with each armed alarm, so that an alarm read back
/// from the platform — after a restart, after a reboot — can still be traced
/// to what created it and to when it was first due.
@immutable
class RingerPayload {
  const RingerPayload({
    required this.kind,
    required this.ownerId,
    required this.originalFireAt,
    this.soundPath = '',
  });

  final ScheduledNotificationKind kind;
  final String ownerId;

  /// The sound as `ScheduledNotification.soundPath` carried it. The platform
  /// holds the resolved path, which is empty when the file was missing, so
  /// the original is kept here to tell an edited sound from an unchanged one.
  final String soundPath;

  /// When the alarm was first due. A snooze moves the platform's time but
  /// never this, which is how a snoozed alarm is recognised.
  final DateTime originalFireAt;

  String encode() => jsonEncode({
        'k': kind.name,
        'o': ownerId,
        'at': originalFireAt.millisecondsSinceEpoch,
        if (soundPath.isNotEmpty) 's': soundPath,
      });

  /// Null for anything this app did not write.
  static RingerPayload? decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final json = jsonDecode(raw);
      if (json is! Map<String, dynamic>) return null;
      final kindName = json['k'];
      final owner = json['o'];
      final at = json['at'];
      final sound = json['s'] ?? '';
      if (kindName is! String ||
          owner is! String ||
          at is! int ||
          sound is! String) {
        return null;
      }
      final kind = ScheduledNotificationKind.values
          .where((k) => k.name == kindName)
          .firstOrNull;
      if (kind == null) return null;
      return RingerPayload(
        kind: kind,
        ownerId: owner,
        originalFireAt: DateTime.fromMillisecondsSinceEpoch(at),
        soundPath: sound,
      );
    } on FormatException {
      return null;
    }
  }
}

/// One alarm as the platform currently holds it.
@immutable
class ArmedAlarm {
  const ArmedAlarm({
    required this.id,
    required this.dateTime,
    required this.payload,
    required this.signature,
  });

  final int id;
  final DateTime dateTime;
  final RingerPayload? payload;

  /// Everything else that decides how it rings — title, body, sound — so an
  /// edit is noticed even when the time is unchanged.
  final String signature;
}

/// The [ArmedAlarm.signature] [item] would be armed with.
String ringerSignature(ScheduledNotification item) => armedSignature(
      title: item.title,
      body: item.body,
      soundPath: item.soundPath,
      snoozable: item.snoozable,
    );

/// The signature of an alarm with these properties: one function for both
/// sides of the comparison, so they cannot drift apart.
String armedSignature({
  required String title,
  required String body,
  required String soundPath,
  required bool snoozable,
}) =>
    [title, body, soundPath, '$snoozable'].join('\u0000');

/// How long after its due time an armed alarm is left for the platform to
/// ring, even if nothing wants it any more. See [planRingerSync].
const Duration dueGrace = Duration(minutes: 2);

/// Whether the alarm armed with this payload has lost what armed it: the
/// alarm deleted, the task removed or its reminder switched off. False when
/// that cannot be told, so an alarm is only ever silenced on evidence.
typedef OrphanCheck = bool Function(RingerPayload payload);

/// What [AlarmRinger.sync] has to do.
@immutable
class RingerSyncPlan {
  const RingerSyncPlan({required this.stop, required this.arm});

  /// Ids to disarm.
  final List<int> stop;

  /// Items to arm, replacing any alarm with the same id.
  final List<ScheduledNotification> arm;
}

/// Decides how to move from what the platform holds ([armed]) to what should
/// be armed ([wanted]). Pure, so every rule is tested without a device.
///
/// - Wanted and already armed identically: left alone. Re-arming would stop
///   and restart it for nothing, and the platform replaces by id.
/// - Wanted but different, or not armed: armed.
/// - Armed but no longer wanted: stopped, **unless** it is ringing now (its
///   one-shot alarm was just disarmed, or its time just passed) or it was
///   snoozed (its time has moved from the one it was first armed for, and is
///   still ahead), or it fell due within [dueGrace]. Stopping any of those
///   would silence an alarm the user is in the middle of dealing with — the
///   last because a one-shot alarm is switched off, and a timer's moment
///   passes, in the second before the platform starts the sound.
///
/// A snooze is the exception to the exception: once [isOrphaned] says what
/// armed it is gone, it is stopped, so deleting a snoozed alarm means it
/// does not ring again ten minutes later.
RingerSyncPlan planRingerSync({
  required List<ArmedAlarm> armed,
  required List<ScheduledNotification> wanted,
  required Set<int> ringingIds,
  required DateTime now,
  OrphanCheck? isOrphaned,
}) {
  final byId = {for (final item in wanted) item.notificationId: item};
  final stop = <int>[];
  final keep = <int>{};

  for (final alarm in armed) {
    final item = byId[alarm.id];
    if (item != null) {
      if (alarm.dateTime == item.fireAt &&
          alarm.signature == ringerSignature(item)) {
        keep.add(alarm.id);
      }
      continue;
    }
    if (ringingIds.contains(alarm.id)) continue;
    final justDue = !alarm.dateTime.isAfter(now) &&
        alarm.dateTime.isAfter(now.subtract(dueGrace));
    if (justDue) continue;
    final payload = alarm.payload;
    final snoozed = payload != null &&
        alarm.dateTime != payload.originalFireAt &&
        alarm.dateTime.isAfter(now);
    if (snoozed && !(isOrphaned?.call(payload) ?? false)) continue;
    stop.add(alarm.id);
  }

  return RingerSyncPlan(
    stop: stop,
    arm: [
      for (final item in wanted)
        if (!keep.contains(item.notificationId)) item,
    ],
  );
}

/// An [AlarmRinger] for platforms that cannot ring: nothing is supported, so
/// the coordinator falls back to notifications.
class NoOpAlarmRinger implements AlarmRinger {
  const NoOpAlarmRinger();

  @override
  bool get isSupported => false;

  @override
  Future<void> initialise() async {}

  @override
  Future<void> sync(
    List<ScheduledNotification> items, {
    OrphanCheck? isOrphaned,
  }) async {}

  @override
  Stream<List<RingingAlarm>> get ringing => const Stream.empty();

  @override
  Future<void> stop(int id) async {}

  @override
  Future<void> snooze(RingingAlarm alarm, Duration delay) async {}
}
