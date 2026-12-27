import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import 'package:chronosky/design_system/strings.dart';
import 'package:chronosky/domain/event_alert.dart';
import 'package:chronosky/features/notifications/services/alarm_ringer.dart';
import 'package:chronosky/features/notifications/services/notification_source.dart';
import 'package:chronosky/features/notifications/services/scheduled_notification.dart';

/// One calendar event that should alert, as last read from the phone.
@immutable
class PendingEventAlert {
  const PendingEventAlert({
    required this.eventId,
    required this.title,
    required this.start,
    required this.calendarName,
    required this.alert,
    DateTime? end,
  }) : end = end ?? start;

  /// The occurrence's id: a repeating event has one per day it happens.
  final String eventId;
  final String title;
  final DateTime start;

  /// When the event ends, for an end alert.
  final DateTime end;
  final String calendarName;
  final EventAlert alert;

  /// When the start alert fires.
  DateTime get fireAt => start.subtract(Duration(minutes: alert.leadMinutes));

  /// When the end alert fires.
  DateTime get endFireAt =>
      end.subtract(Duration(minutes: alert.endLeadMinutes));

  @override
  bool operator ==(Object other) =>
      other is PendingEventAlert &&
      other.eventId == eventId &&
      other.title == title &&
      other.start == start &&
      other.end == end &&
      other.calendarName == calendarName &&
      other.alert == alert;

  @override
  int get hashCode =>
      Object.hash(eventId, title, start, end, calendarName, alert);
}

/// What the calendars feature tells the notification schedule: the events
/// that alert, and the days it has read, so a missing event can be told
/// from one it simply has not looked at.
@immutable
class CalendarAlerts {
  const CalendarAlerts({
    required this.ready,
    this.alerts = const [],
    this.from,
    this.to,
  });

  /// Nothing read yet, or calendars off: says nothing either way.
  static const CalendarAlerts unknown = CalendarAlerts(ready: false);

  /// Whether this is a real reading of the phone's calendars.
  final bool ready;
  final List<PendingEventAlert> alerts;

  /// The days `[from, to)` that were read.
  final DateTime? from;
  final DateTime? to;

  @override
  bool operator ==(Object other) =>
      other is CalendarAlerts &&
      other.ready == ready &&
      other.from == from &&
      other.to == to &&
      listEquals(other.alerts, alerts);

  @override
  int get hashCode => Object.hash(ready, from, to, Object.hashAll(alerts));
}

/// The notifications and rings [state] asks for, as of [now]: for each
/// event, its start alert and its end alert, each while still ahead.
List<ScheduledNotification> calendarEventNotifications(
  CalendarAlerts state,
  DateTime now,
) {
  if (!state.ready) return const [];
  final hm = DateFormat.Hm();
  return [
    for (final a in state.alerts) ...[
      if (a.alert.enabled && a.fireAt.isAfter(now))
        ScheduledNotification(
          kind: ScheduledNotificationKind.calendarEvent,
          ownerId: a.eventId,
          title: a.title.isEmpty ? '(No title)' : a.title,
          body: '${AppStrings.reminderBody(
            start: hm.format(a.start),
            leadMinutes: a.alert.leadMinutes,
          )} · ${a.calendarName}',
          fireAt: a.fireAt,
          rings: a.alert.rings,
          soundPath: a.alert.sound,
        ),
      if (a.alert.endEnabled && a.endFireAt.isAfter(now))
        ScheduledNotification(
          kind: ScheduledNotificationKind.calendarEventEnd,
          ownerId: a.eventId,
          title: a.title.isEmpty ? '(No title)' : a.title,
          body: '${AppStrings.reminderEndBody(
            end: hm.format(a.end),
            leadMinutes: a.alert.endLeadMinutes,
          )} · ${a.calendarName}',
          fireAt: a.endFireAt,
          rings: a.alert.rings,
          soundPath: a.alert.sound,
        ),
    ],
  ];
}

/// Whether the event behind a ringing alert's [payload] still wants it.
///
/// Null — never silence — unless calendars were read and the alert's day is
/// among the days read: an event outside them cannot be told from one that
/// was deleted, and a meeting must not be silenced on a guess.
bool? calendarEventStillExists(CalendarAlerts state, RingerPayload payload) {
  final atEnd = payload.kind == ScheduledNotificationKind.calendarEventEnd;
  if (payload.kind != ScheduledNotificationKind.calendarEvent && !atEnd) {
    return null;
  }
  if (!state.ready) return null;
  for (final a in state.alerts) {
    if (a.eventId == payload.ownerId) {
      return atEnd ? a.alert.endEnabled : a.alert.enabled;
    }
  }
  final from = state.from;
  final to = state.to;
  if (from == null || to == null) return null;
  final at = payload.originalFireAt;
  return at.isBefore(from) || !at.isBefore(to) ? null : false;
}

/// Phone-calendar event alerts as a [NotificationSource].
///
/// [watch] opens a fresh stream on each call, as the source contract asks:
/// the coordinator re-subscribes after an error and at a day rollover.
NotificationSource calendarEventSource(
  Stream<CalendarAlerts> Function() watch,
) =>
    StreamNotificationSource<CalendarAlerts>(
      name: 'calendar',
      watch: watch,
      project: calendarEventNotifications,
      initial: CalendarAlerts.unknown,
      exists: calendarEventStillExists,
    );
