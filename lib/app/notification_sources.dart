import 'package:chronosky/features/calendars/services/calendar_event_alerts.dart';
import 'package:chronosky/features/calendars/state/phone_calendars_provider.dart';
import 'package:chronosky/features/notifications/services/notification_source.dart';
import 'package:chronosky/features/notifications/services/scheduled_notification.dart';
import 'package:chronosky/features/purchases/data/purchase_repository.dart';
import 'package:chronosky/features/purchases/services/purchase_reminders.dart';
import 'package:chronosky/features/schedule/data/schedule_repository.dart';
import 'package:chronosky/features/task_reminders/services/task_reminders.dart';
import 'package:chronosky/features/workspace/data/todo_repository.dart';

/// Every source of the OS notification schedule, in one list.
///
/// The running app and the background refresh both build the schedule, and
/// each replaces it wholesale: a source missing from either list would be
/// erased by every sync it made. One function keeps the two the same.
List<NotificationSource> appNotificationSources({
  required TodoRepository todoRepo,
  required ScheduleRepository scheduleRepo,
  required PurchaseRepository purchaseRepo,
  required PhoneCalendarsProvider calendars,
}) =>
    [
      alarmNotificationSource(todoRepo),
      timerNotificationSource(todoRepo),
      taskReminderSource(scheduleRepo),
      purchaseNotificationSource(purchaseRepo),
      // Phone-calendar events set to remind or ring (ADR 0020).
      calendarEventSource(calendars.watchAlerts),
    ];
