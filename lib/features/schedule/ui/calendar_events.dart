import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import 'package:chronosky/domain/event_alert.dart';

/// An event from one of the phone's calendars, shown on a schedule day.
@immutable
class ScheduleCalendarEvent {
  const ScheduleCalendarEvent({
    required this.id,
    required this.title,
    required this.start,
    required this.end,
    required this.allDay,
    required this.calendarName,
    this.calendarId = '',
    this.accountName = '',
    this.color,
    this.alert = EventAlert.off,
    this.alertIsCustom = false,
  });

  /// Stable per occurrence, for keys.
  final String id;
  final String title;

  /// Local wall-clock times. For an all-day event, the day it starts.
  final DateTime start;
  final DateTime end;
  final bool allDay;

  /// The calendar it is on, and the account that calendar belongs to
  /// (usually an email address), so two Google accounts read apart.
  final String calendarId;
  final String calendarName;
  final String accountName;

  /// The calendar's own colour, when it has one.
  final Color? color;

  /// The alert in force: this event's own, or else its calendar's default.
  final EventAlert alert;

  /// Whether [alert] was set on this event rather than inherited.
  final bool alertIsCustom;

  /// "Work · me@example.com", or just the calendar's name when the account
  /// adds nothing.
  String get source => accountName.isEmpty || accountName == calendarName
      ? calendarName
      : '$calendarName · $accountName';

  String get displayTitle => title.isEmpty ? '(No title)' : title;

  /// Minutes after midnight of [day] that this event starts, for ordering
  /// it among the day's tasks: 0 when it began on an earlier day.
  int startMinuteOn(DateTime day) {
    final midnight = DateTime(day.year, day.month, day.day);
    if (start.isBefore(midnight)) return 0;
    return start.hour * 60 + start.minute;
  }

  /// Whether an alert for this event can still fire: timed, and its alert
  /// moment (with [leadMinutes]) still ahead of [now].
  bool canAlert(DateTime now, {required int leadMinutes}) =>
      !allDay && start.subtract(Duration(minutes: leadMinutes)).isAfter(now);

  /// The same for an alert before it ends.
  bool canAlertEnd(DateTime now, {required int leadMinutes}) =>
      !allDay && end.subtract(Duration(minutes: leadMinutes)).isAfter(now);

  @override
  bool operator ==(Object other) =>
      other is ScheduleCalendarEvent &&
      other.id == id &&
      other.title == title &&
      other.start == start &&
      other.end == end &&
      other.allDay == allDay &&
      other.calendarId == calendarId &&
      other.calendarName == calendarName &&
      other.accountName == accountName &&
      other.color == color &&
      other.alert == alert &&
      other.alertIsCustom == alertIsCustom;

  @override
  int get hashCode => Object.hash(
        id,
        title,
        start,
        end,
        allDay,
        calendarId,
        calendarName,
        accountName,
        color,
        alert,
        alertIsCustom,
      );
}

/// How many days from today calendar-event alerts are armed for. The
/// calendars feature always reads at least these, so anything listing the
/// upcoming alerts can ask [ScheduleCalendarEvents.on] for each of them.
const int calendarAlertHorizonDays = 21;

/// The calendar events the schedule shows, by day, and what it may ask of
/// them.
///
/// Like `ScheduleDeadlines`, the schedule does not know where these come
/// from: the app shell registers an implementation (the calendars feature),
/// so `schedule` never imports it.
abstract interface class ScheduleCalendarEvents {
  /// What is on [date]'s calendar day, all-day events first, then by start.
  List<ScheduleCalendarEvent> on(DateTime date);

  /// Opens [event] in the calendar it lives in. Reports its own failure.
  Future<void> open(ScheduleCalendarEvent event);

  /// Sets [event]'s own alert, or with null goes back to its calendar's
  /// default.
  Future<void> setAlert(ScheduleCalendarEvent event, EventAlert? alert);

  /// The days `[from, to)` are on screen: read their events if they are not
  /// already. The window around today is always kept, for alerts.
  void showRange(DateTime from, DateTime to);
}

/// The registered [ScheduleCalendarEvents], or null when calendars are not
/// wired in (tests, or a host without the feature). [listen] as for
/// `Provider.of`.
ScheduleCalendarEvents? maybeCalendarEvents(
  BuildContext context, {
  bool listen = true,
}) {
  try {
    return Provider.of<ScheduleCalendarEvents>(context, listen: listen);
  } on ProviderNotFoundException {
    return null;
  }
}
