import 'package:flutter/foundation.dart';

import 'package:chronosky/features/notifications/services/alarm_ringer.dart';
import 'package:chronosky/features/notifications/services/notification_source.dart';
import 'package:chronosky/features/workspace/data/todo_item_model.dart';
import 'package:chronosky/features/workspace/data/todo_repository.dart';

/// What a scheduled notification is *for*, which decides how it presents.
///
/// An alarm and a reminder are different products and must not be collapsed
/// into one: an alarm wakes you and rings until dismissed, a reminder nudges
/// you and is swiped away. They get separate channels so the user can silence
/// one without silencing the other — see docs/TASK_REMINDERS_DESIGN.md §3.
enum ScheduledNotificationKind {
  /// A todo alarm. Rings, undismissable by a swipe, alarm category.
  alarm,

  /// A lead-time nudge before a scheduled task starts.
  reminder,

  /// A purchase's return deadline is a few days away.
  returnLead,

  /// Today is the last day to return a purchase.
  returnLastDay,

  /// A purchase's warranty is about to end.
  warrantyEnd,

  /// A running countdown timer has reached zero.
  timer,

  /// An event on one of the phone's calendars is about to start (ADR 0020,
  /// amendment 2026-12-23). Notifies on the reminder channel, or rings.
  calendarEvent,

  /// A scheduled task is about to end. Its own kind, not an occurrence of
  /// [reminder], so a task's start and end reminders never share an id and
  /// a ringing one says which it is.
  reminderEnd,

  /// A phone-calendar event is about to end.
  calendarEventEnd,
}

/// One thing the operating system should show at one moment.
///
/// The platform layer takes a list of these and nothing else, so every source
/// of notifications — todo alarms, task reminders, whatever comes next —
/// converges on one type before it reaches a platform call. That is what makes
/// a single owner of the OS schedule possible, which [ScheduledNotifier.sync]
/// requires to be correct.
@immutable
class ScheduledNotification {
  const ScheduledNotification({
    required this.kind,
    required this.ownerId,
    required this.title,
    required this.body,
    required this.fireAt,
    this.soundPath = '',
    this.rings = false,
    this.occurrence,
  });

  final ScheduledNotificationKind kind;

  /// Id of the task, todo item or purchase this belongs to.
  ///
  /// Always the entity's own id, never decorated: where one entity has more
  /// than one notification, they differ by [kind], which keeps the payload a
  /// plain `kind:id` that a tap handler can route.
  ///
  /// Carried so a notification can be traced back to what created it, and so
  /// the payload can route a tap.
  final String ownerId;

  final String title;
  final String body;

  /// Local wall-clock moment to fire.
  ///
  /// Resolved against the device's IANA zone at schedule time, never stored as
  /// an offset: an offset is wrong twice a year, and wrong in a way that looks
  /// correct.
  final DateTime fireAt;

  /// Sound to loop when this [rings], as stored by `AudioStore` (a path
  /// relative to the documents directory). Empty means the app's default
  /// ring sound, which `NotificationCoordinator` fills in before arming; it
  /// stays empty, for the device's own alarm sound, when there is none.
  final String soundPath;

  /// This notification ringing [sound] instead.
  ScheduledNotification withSound(String sound) => ScheduledNotification(
        kind: kind,
        ownerId: ownerId,
        title: title,
        body: body,
        fireAt: fireAt,
        soundPath: sound,
        rings: rings,
        occurrence: occurrence,
      );

  /// Whether this rings like an alarm clock — a looping sound, over the lock
  /// screen, until stopped — rather than posting a notification.
  ///
  /// True for alarms and timers, and for a task reminder whose style is
  /// "ring". Where the platform cannot ring (desktop, tests), a ringing item
  /// falls back to a notification on the alarm channel, so it is never lost.
  final bool rings;

  /// Which occurrence of a repeating item this is, such as `2026-12-07`, or
  /// null for a one-off. Part of the identity, so each occurrence of a
  /// weekday alarm is armed separately and none replaces another.
  final String? occurrence;

  /// Whether the alert offers a snooze. A finished timer does not: snoozing
  /// "time is up" means nothing.
  bool get snoozable => rings && kind != ScheduledNotificationKind.timer;

  /// Stable 31-bit identity, namespaced by [kind].
  ///
  /// The namespace is the point. Hashing a bare entity id means a task's alarm
  /// and that same task's reminder produce the *same* notification id by
  /// construction, so scheduling one cancels the other — and two different
  /// entity types that happen to share an id collide too. Including the kind
  /// makes the collision impossible rather than unlikely.
  ///
  /// Kind names are therefore part of the identity and of the payload: treat
  /// them as stored values and do not rename them.
  int get notificationId => notificationIdFor(
        occurrence == null
            ? '${kind.name}:$ownerId'
            : '${kind.name}:$ownerId@$occurrence',
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ScheduledNotification &&
          runtimeType == other.runtimeType &&
          kind == other.kind &&
          ownerId == other.ownerId &&
          title == other.title &&
          body == other.body &&
          fireAt == other.fireAt &&
          soundPath == other.soundPath &&
          rings == other.rings &&
          occurrence == other.occurrence;

  @override
  int get hashCode => Object.hash(
        kind,
        ownerId,
        title,
        body,
        fireAt,
        soundPath,
        rings,
        occurrence,
      );

  @override
  String toString() =>
      'ScheduledNotification(${kind.name}:$ownerId at $fireAt)';
}

/// Stable 31-bit identity for a notification key.
///
/// Notification ids are integers while the app's ids are UUIDs, and the
/// mapping has to survive a restart or a scheduled notification can never be
/// cancelled. FNV-1a rather than [String.hashCode], which Dart does not
/// guarantee to be stable across versions.
///
/// Prefer [ScheduledNotification.notificationId] over calling this directly:
/// it applies the kind namespace that keeps the two features from colliding.
int notificationIdFor(String key) {
  var hash = 0x811c9dc5;
  for (final unit in key.codeUnits) {
    hash ^= unit;
    // 16777619, applied with 32-bit wraparound.
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  // Masked to 31 bits: Android notification ids are signed 32-bit ints.
  return hash & 0x7fffffff;
}

/// The default ceiling on pending notifications held with the OS.
///
/// iOS keeps at most **64** pending local notifications and silently discards
/// the rest; recent Android versions cap an app's alarms in the hundreds. A
/// full week of plans with reminders on every block can reach either, so the
/// schedule is capped here rather than discovered to be truncated on a device.
/// Below iOS's limit deliberately, leaving room for alarms alongside.
const int maxPendingNotifications = 48;

/// The notifications the OS should hold, given the clock.
///
/// Pure, so the rule is testable without a platform: still in the future, and
/// soonest first up to [maxPending]. Scheduling a past moment either fires
/// immediately or is dropped depending on the platform — neither is wanted.
///
/// Sorting before truncating matters: if the list has to be cut, the ones kept
/// must be the ones about to happen.
List<ScheduledNotification> schedulableNotifications(
  List<ScheduledNotification> items,
  DateTime now, {
  int maxPending = maxPendingNotifications,
}) {
  final future = [
    for (final item in items)
      if (item.fireAt.isAfter(now)) item,
  ]..sort((a, b) => a.fireAt.compareTo(b.fireAt));

  if (future.length <= maxPending) return future;
  return future.sublist(0, maxPending);
}

/// How far ahead each occurrence of a repeating alarm is armed, in days.
///
/// Neither platform repeats an alarm by itself here, so every occurrence is
/// armed individually and topped up whenever the app syncs. Two weeks means
/// a weekday alarm keeps ringing for a fortnight even if the app is never
/// opened, while a daily alarm still costs only 14 of the
/// `NotificationCoordinator.maxArmedAlarms` slots.
const int repeatingAlarmHorizonDays = 14;

/// The alarms that should hold an OS-level schedule, given the clock.
///
/// Pure, so the rule is testable without a platform: not sample content,
/// enabled, has a time, and — for a one-shot alarm — that time is still in
/// the future. A repeating alarm never runs out.
///
/// Demo rows are excluded unconditionally — not merely while the demo-data
/// switch is off. A sample alarm that rings is indefensible for content the
/// user did not create, and making it conditional would mean this rule had to
/// know about a UI setting. Someone who wants an alarm creates one.
List<TodoItem> schedulableAlarms(List<TodoItem> alarms, DateTime now) => [
      for (final alarm in alarms)
        if (!alarm.isDemo &&
            alarm.enabled &&
            alarm.scheduledAt != null &&
            (alarm.repeats || alarm.scheduledAt!.isAfter(now)))
          alarm,
    ];

/// When [alarm] rings next, or null if it never will again.
DateTime? nextAlarmTime(TodoItem alarm, DateTime now) {
  final at = alarm.scheduledAt;
  if (at == null || !alarm.enabled) return null;
  if (!alarm.repeats) return at.isAfter(now) ? at : null;
  return alarmOccurrences(alarm, now, horizonDays: 7).firstOrNull;
}

/// The moments a repeating [alarm] rings within [horizonDays] of [now]:
/// on each of its days at the time of day of its [TodoItem.scheduledAt],
/// never before that anchor.
List<DateTime> alarmOccurrences(
  TodoItem alarm,
  DateTime now, {
  int horizonDays = repeatingAlarmHorizonDays,
}) {
  final anchor = alarm.scheduledAt;
  if (anchor == null || !alarm.repeats) return const [];
  // Starting a second before the anchor lets the anchor itself count.
  final startAt = anchor.subtract(const Duration(seconds: 1));
  final from = startAt.isAfter(now) ? startAt : now;
  return alarm.repeat.occurrences(
    hour: anchor.hour,
    minute: anchor.minute,
    from: from,
    until: DateTime(now.year, now.month, now.day + horizonDays, 23, 59),
  );
}

/// Projects todo alarms onto the common notification type: one item for a
/// one-shot alarm, one per upcoming occurrence for a repeating one.
List<ScheduledNotification> alarmNotifications(
  List<TodoItem> alarms,
  DateTime now,
) =>
    [
      for (final alarm in schedulableAlarms(alarms, now))
        if (alarm.repeats)
          for (final at in alarmOccurrences(alarm, now))
            _alarmItem(alarm, at, occurrence: _dateKey(at))
        else
          _alarmItem(alarm, alarm.scheduledAt!),
    ];

ScheduledNotification _alarmItem(
  TodoItem alarm,
  DateTime at, {
  String? occurrence,
}) =>
    ScheduledNotification(
      kind: ScheduledNotificationKind.alarm,
      ownerId: alarm.id,
      title: alarm.title,
      body: alarm.description.isEmpty ? 'Alarm' : alarm.description,
      fireAt: at,
      soundPath: alarm.audioFilePath,
      rings: true,
      occurrence: occurrence,
    );

String _dateKey(DateTime at) => '${at.year.toString().padLeft(4, '0')}-'
    '${at.month.toString().padLeft(2, '0')}-'
    '${at.day.toString().padLeft(2, '0')}';

/// Todo alarms as a [NotificationSource]: every alarm item, projected by
/// [alarmNotifications].
NotificationSource alarmNotificationSource(TodoRepository repo) =>
    StreamNotificationSource<List<TodoItem>>(
      name: 'alarm',
      watch: () => repo.watchByType(TodoItemType.alarm),
      project: alarmNotifications,
      initial: const [],
      exists: alarmStillExists,
    );

/// Whether the alarm behind a ringing alarm's [payload] still wants it.
///
/// A one-shot alarm is switched off once it rings, and its snooze must still
/// ring, so for one it is enough that it exists. A repeating alarm stays on
/// between rings, so switching one off is the user saying stop.
bool? alarmStillExists(List<TodoItem> alarms, RingerPayload payload) {
  if (payload.kind != ScheduledNotificationKind.alarm) return null;
  for (final alarm in alarms) {
    if (alarm.id == payload.ownerId) return !alarm.repeats || alarm.enabled;
  }
  return false;
}

/// Running timers: each rings when it reaches zero, app open or not.
///
/// Sample timers are excluded for the same reason sample alarms are.
List<ScheduledNotification> timerNotifications(
  List<TodoItem> timers,
  DateTime now,
) =>
    [
      for (final timer in timers)
        if (!timer.isDemo &&
            timer.timerEndsAt != null &&
            timer.timerEndsAt!.isAfter(now))
          ScheduledNotification(
            kind: ScheduledNotificationKind.timer,
            ownerId: timer.id,
            title: timer.title,
            body: "Time's up",
            fireAt: timer.timerEndsAt!,
            soundPath: timer.audioFilePath,
            rings: true,
          ),
    ];

/// Timers as a [NotificationSource], projected by [timerNotifications].
NotificationSource timerNotificationSource(TodoRepository repo) =>
    StreamNotificationSource<List<TodoItem>>(
      name: 'timer',
      watch: () => repo.watchByType(TodoItemType.timer),
      project: timerNotifications,
      initial: const [],
    );
