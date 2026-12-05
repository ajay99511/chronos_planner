import 'package:chronosky/core/services/notification_source.dart';
import 'package:chronosky/core/services/scheduled_notification.dart';
import 'package:chronosky/data/models/day_plan_model.dart';
import 'package:chronosky/data/models/task_model.dart';
import 'package:chronosky/data/repositories/schedule_repository.dart';
import 'package:chronosky/domain/clock_time.dart';
import 'package:chronosky/domain/reminder_style.dart';
import 'package:chronosky/ui/strings.dart';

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

/// Reminders the OS should hold for the loaded schedule window.
///
/// Pure, so every exclusion below is testable without a device:
/// - reminder not switched on → nothing,
/// - task already completed → nothing, because nudging someone about finished
///   work is the fastest way to lose their trust in the feature,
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
    );
