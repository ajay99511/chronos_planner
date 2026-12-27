import 'package:intl/intl.dart';

import 'package:chronosky/features/notifications/services/notification_source.dart';
import 'package:chronosky/features/notifications/services/scheduled_notification.dart';
import 'package:chronosky/features/purchases/data/purchase_model.dart';
import 'package:chronosky/features/purchases/data/purchase_repository.dart';
import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/domain/clock_time.dart';
import 'package:chronosky/design_system/strings.dart';

/// The time of day deadline nudges arrive.
///
/// Morning, so there is still a day in which to act on "last day to return".
/// A constant for now; a setting on Profile is a deliberate later step.
final ClockTime deadlineNudgeTime = ClockTime.tryParse('09:00')!;

/// The notifications the OS should hold for [purchases].
///
/// Pure, so every rule is testable without a device:
/// - sample purchases never notify, unconditionally — a sample that buzzes the
///   user's phone is indefensible, exactly as for demo alarms;
/// - reminders switched off → nothing;
/// - returned → nothing, warranty included: there is no product left;
/// - kept → no return nudges, but the warranty nudge stays;
/// - per open return: a lead nudge `returnLeadDays` before the last day, and
///   one on the last day. The lead nudge is skipped if it would land on or
///   before the purchase date — a nudge about a deadline the user has only
///   just entered is noise;
/// - per warranty: one nudge [PurchaseLimits.warrantyLeadDays] before it
///   ends, or on the last day itself if the warranty is shorter than that;
/// - anything already past is dropped by [schedulableNotifications], so a
///   purchase entered late gets only the nudges still ahead of it. Nothing
///   fires "now" to make up for a missed one: the list already says it.
///
/// No horizon: a warranty a year out is projected too, and the shared cap
/// keeps the soonest. It reaches the OS on a later sync as nearer ones pass.
List<ScheduledNotification> purchaseNotifications(
  List<Purchase> purchases,
  DateTime now, {
  ClockTime? at,
}) {
  final time = at ?? deadlineNudgeTime;
  final format = DateFormat.MMMEd();
  String show(CalendarDate d) => format.format(DateTime(d.year, d.month, d.day));

  final out = <ScheduledNotification>[];
  for (final p in purchases) {
    if (p.isDemo || !p.remindersEnabled) continue;
    if (p.status == PurchaseStatus.returned) continue;

    final returnBy = p.returnBy;
    if (p.status == PurchaseStatus.open && returnBy != null) {
      final leadDay = returnBy.addDays(-p.returnLeadDays);
      if (leadDay.isAfter(p.startDate)) {
        out.add(
          ScheduledNotification(
            kind: ScheduledNotificationKind.returnLead,
            ownerId: p.id,
            title: AppStrings.returnLeadTitle(p.itemName),
            body: AppStrings.returnLeadBody(
              store: p.store,
              lastDay: show(returnBy),
            ),
            fireAt: leadDay.at(time),
          ),
        );
      }
      out.add(
        ScheduledNotification(
          kind: ScheduledNotificationKind.returnLastDay,
          ownerId: p.id,
          title: AppStrings.returnLastDayTitle(p.itemName),
          body: AppStrings.returnLastDayBody(p.store),
          fireAt: returnBy.at(time),
        ),
      );
    }

    final warrantyEnds = p.warrantyEndsOn;
    if (warrantyEnds != null) {
      final early = warrantyEnds.addDays(-PurchaseLimits.warrantyLeadDays);
      final onLastDay = !early.isAfter(p.startDate);
      out.add(
        ScheduledNotification(
          kind: ScheduledNotificationKind.warrantyEnd,
          ownerId: p.id,
          title: AppStrings.warrantyEndTitle(p.itemName),
          body: AppStrings.warrantyEndBody(
            endsOn: show(warrantyEnds),
            endsToday: onLastDay,
          ),
          fireAt: (onLastDay ? warrantyEnds : early).at(time),
        ),
      );
    }
  }
  return schedulableNotifications(out, now);
}

/// Purchases as a [NotificationSource], for the composition root.
NotificationSource purchaseNotificationSource(PurchaseRepository repo) =>
    StreamNotificationSource<List<Purchase>>(
      name: 'purchases',
      watch: repo.watchAll,
      project: (purchases, now) => purchaseNotifications(purchases, now),
      initial: const [],
    );
