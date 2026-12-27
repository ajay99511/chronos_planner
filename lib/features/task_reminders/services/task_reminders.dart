import 'package:chronosky/features/notifications/services/alarm_ringer.dart';
import 'package:chronosky/features/notifications/services/notification_source.dart';
import 'package:chronosky/features/notifications/services/scheduled_notification.dart';
import 'package:chronosky/features/schedule/data/day_plan_model.dart';
import 'package:chronosky/features/schedule/data/task_model.dart';
import 'package:chronosky/features/schedule/data/schedule_repository.dart';
import 'package:chronosky/domain/clock_time.dart';
import 'package:chronosky/domain/reminder_style.dart';
import 'package:chronosky/design_system/strings.dart';

/// The wall-clock moment a reminder for [task] on [date] should fire, or null
/// if the task has no reminder or its stored time cannot be parsed.
///
/// An unparseable time is skipped, never defaulted. The three call sites
/// `ClockTime` replaced each invented a different fallback, and a silent 00:00
/// turns a corrupt row into a 3 a.m. notification that looks legitimate.
DateTime? reminderFireTime(Task task, DateTime date) {
  if (!task.reminderEnabled) return null;
  final start = ClockTime.tryParse(task.startTime);
  if (start == null) return null;
  return DateTime(
    date.year,
    date.month,
    date.day,
    start.hour,
    start.minute,
  ).subtract(Duration(minutes: task.reminderLeadMinutes));
}

/// The wall-clock moment [task] on [date] ends: its end time that day, or
/// the next day for a task that runs past midnight (end before start).
/// Null if a stored time cannot be parsed.
DateTime? taskEndTime(Task task, DateTime date) {
  final start = ClockTime.tryParse(task.startTime);
  final end = ClockTime.tryParse(task.endTime);
  if (start == null || end == null) return null;
  final overnight = end.minutesSinceMidnight < start.minutesSinceMidnight;
  return DateTime(
    date.year,
    date.month,
    date.day + (overnight ? 1 : 0),
    end.hour,
    end.minute,
  );
}

/// The moment an end reminder for [task] on [date] should fire, or null if
/// it has none or its times cannot be parsed.
DateTime? endReminderFireTime(Task task, DateTime date) {
  if (!task.endReminderEnabled) return null;
  return taskEndTime(task, date)
      ?.subtract(Duration(minutes: task.endReminderLeadMinutes));
}

/// Reminders the OS should hold for the loaded schedule window.
///
/// Pure, so every exclusion below is testable without a device:
/// - reminder not switched on → nothing,
/// - task already completed → nothing, because nudging someone about finished
///   work is the fastest way to lose their trust in the feature (its end
///   reminder included: finished early is still finished),
/// - an end reminder is a second, independent notification of its own kind,
/// - unparseable clock time → skipped rather than defaulted,
/// - fire time already past → dropped by [schedulableNotifications], since a
///   past schedule either fires at once or is discarded by the platform.
///
/// The window itself is the horizon: [days] is the rolling week the schedule
/// already loads, so nothing beyond it can be reminded about and nothing
/// needs a separate cap on how far ahead to look. The count is still capped —
/// see [maxPendingNotifications].
List<ScheduledNotification> reminderNotifications(
  List<DayPlan> days,
  DateTime now, {
  int maxPending = maxPendingNotifications,
}) {
  final candidates = <ScheduledNotification>[];
  for (final day in days) {
    for (final task in day.tasks) {
      if (task.completed) continue;
      final fireAt = reminderFireTime(task, day.date);
      if (fireAt == null) continue;
      candidates.add(
        ScheduledNotification(
          kind: ScheduledNotificationKind.reminder,
          ownerId: task.id,
          title: task.title,
          body: AppStrings.reminderBody(
            start: task.startTime,
            leadMinutes: task.reminderLeadMinutes,
          ),
          fireAt: fireAt,
          rings: task.reminderStyle == ReminderStyle.ring,
          soundPath: task.reminderSound,
        ),
      );
    }
    for (final task in day.tasks) {
      if (task.completed) continue;
      final fireAt = endReminderFireTime(task, day.date);
      if (fireAt == null) continue;
      candidates.add(
        ScheduledNotification(
          kind: ScheduledNotificationKind.reminderEnd,
          ownerId: task.id,
          title: task.title,
          body: AppStrings.reminderEndBody(
            end: task.endTime,
            leadMinutes: task.endReminderLeadMinutes,
          ),
          fireAt: fireAt,
          rings: task.reminderStyle == ReminderStyle.ring,
          soundPath: task.reminderSound,
        ),
      );
    }
  }
  return schedulableNotifications(candidates, now, maxPending: maxPending);
}

/// How far ahead task reminders are scheduled, in days.
///
/// Matches the rolling window the schedule screen loads: there is nothing
/// beyond it to remind about, and `NotificationCoordinator.refresh`
/// re-subscribes at a day rollover so the horizon moves with the calendar.
const int taskReminderHorizonDays = 7;

/// Task reminders as a [NotificationSource]: the rolling window of upcoming
/// days, projected by [reminderNotifications].
///
/// The window is read through a fresh `watchUpcomingDays` call on every
/// subscribe, because a drift watch binds its date parameter at subscription
/// time — re-subscribing is the only way to move the horizon past midnight.
NotificationSource taskReminderSource(
  ScheduleRepository repo, {
  int horizonDays = taskReminderHorizonDays,
}) =>
    StreamNotificationSource<List<DayPlan>>(
      name: 'schedule',
      watch: () => repo.watchUpcomingDays(horizonDays),
      project: reminderNotifications,
      initial: const [],
      exists: reminderStillExists,
    );

/// Whether the task behind a ringing reminder's [payload] still wants it:
/// true while it is in [days] with its reminder on and not done.
///
/// A task missing from [days] counts as deleted only when its reminder fell
/// inside the window [days] covers. One from before it — a snooze running
/// across midnight, after the window moved on — cannot be told from a
/// deleted one, so it is left to ring rather than silenced on a guess.
bool? reminderStillExists(List<DayPlan> days, RingerPayload payload) {
  final atEnd = payload.kind == ScheduledNotificationKind.reminderEnd;
  if (payload.kind != ScheduledNotificationKind.reminder && !atEnd) {
    return null;
  }
  for (final day in days) {
    for (final task in day.tasks) {
      if (task.id == payload.ownerId) {
        final on = atEnd ? task.endReminderEnabled : task.reminderEnabled;
        return on && !task.completed;
      }
    }
  }
  if (days.isEmpty) return null;
  final windowStart =
      days.map((d) => d.date).reduce((a, b) => a.isBefore(b) ? a : b);
  final firedOn = DateTime(
    payload.originalFireAt.year,
    payload.originalFireAt.month,
    payload.originalFireAt.day,
  );
  return firedOn.isBefore(windowStart) ? null : false;
}
