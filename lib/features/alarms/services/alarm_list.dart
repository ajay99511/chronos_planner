import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import 'package:chronosky/features/notifications/services/scheduled_notification.dart';
import 'package:chronosky/features/task_reminders/services/task_reminders.dart';
import 'package:chronosky/features/schedule/data/day_plan_model.dart';
import 'package:chronosky/features/schedule/data/task_model.dart';
import 'package:chronosky/features/schedule/ui/calendar_events.dart';
import 'package:chronosky/features/workspace/data/todo_item_model.dart';
import 'package:chronosky/domain/reminder_style.dart';
import 'package:chronosky/features/workspace/state/todo_provider.dart'
    show AlarmSort;

/// What a row in the Alarms list is: [event] is a phone-calendar event's
/// reminder.
enum AlarmEntryKind { alarm, reminder, event, timer }

/// Which rows the Alarms list shows.
enum AlarmFilter {
  all('All'),
  alarms('Alarms'),
  reminders('Reminders'),
  timers('Timers');

  const AlarmFilter(this.label);
  final String label;

  bool admits(AlarmEntryKind kind) => switch (this) {
        AlarmFilter.all => true,
        AlarmFilter.alarms => kind == AlarmEntryKind.alarm,
        // A meeting's reminder is a reminder, wherever the meeting lives.
        AlarmFilter.reminders =>
          kind == AlarmEntryKind.reminder || kind == AlarmEntryKind.event,
        AlarmFilter.timers => kind == AlarmEntryKind.timer,
      };
}

/// When an entry next rings, relative to today, for the list's headings.
enum AlarmGroup {
  today('Today'),
  tomorrow('Tomorrow'),
  later('Later'),
  off('Off');

  const AlarmGroup(this.label);
  final String label;
}

/// One row of the Alarms list: a regular alarm, a task's reminder, or a
/// running timer, in the one shape the list renders.
///
/// The three stay distinguishable — kind, badge, subtitle — because they are
/// different things: an alarm is set for itself, a reminder belongs to a task
/// and moves with it, a timer counts down.
@immutable
class AlarmEntry {
  const AlarmEntry({
    required this.kind,
    required this.id,
    required this.title,
    required this.detail,
    required this.nextAt,
    required this.enabled,
    required this.rings,
    this.createdAt,
    this.alarm,
    this.task,
    this.day,
    this.event,
    this.atEnd = false,
  });

  final AlarmEntryKind kind;

  /// The alarm, task or timer id.
  final String id;
  final String title;

  /// One line saying what it is: "Weekdays", "Deep work starts 09:30 ·
  /// 15 min before", "Timer".
  final String detail;

  /// When it rings next, or null if it will not ring again (switched off, or
  /// a one-shot alarm whose time has passed).
  final DateTime? nextAt;
  final bool enabled;

  /// Whether it rings like an alarm rather than notifying.
  final bool rings;
  final DateTime? createdAt;

  /// The source item, for an alarm or a timer.
  final TodoItem? alarm;

  /// The source task, for a reminder.
  final Task? task;

  /// The day the task is on, for a reminder.
  final DateTime? day;

  /// The calendar event, for an event's reminder.
  final ScheduleCalendarEvent? event;

  /// Whether this is the reminder before the task or event *ends*. Its [id]
  /// is then the owner's id with [endSuffix], so the two rows stay apart.
  final bool atEnd;

  /// Appended to an owner's id for its end reminder's row.
  static const String endSuffix = '#end';

  /// Whether it is armed and will ring.
  bool get active => enabled && nextAt != null;

  AlarmGroup groupOn(DateTime now) {
    final at = nextAt;
    if (!active || at == null) return AlarmGroup.off;
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(at.year, at.month, at.day);
    final days = day.difference(today).inDays;
    if (days <= 0) return AlarmGroup.today;
    if (days == 1) return AlarmGroup.tomorrow;
    return AlarmGroup.later;
  }
}

/// Every row the Alarms list shows, before filtering and sorting. Pure.
///
/// - Every regular alarm the user made (sample alarms too while they are
///   shown — the list is where they would be switched off).
/// - Each task in the loaded week with a reminder on, whose reminder is
///   still ahead and which is not done. [keepIds] keeps a task's row after
///   its reminder is switched off from this list, so the switch does not
///   make the row vanish under the user's finger.
/// - Each phone-calendar event in [events] with a reminder on and still
///   ahead, kept by [keepIds] the same way. An event on several days is
///   listed once.
/// - Each timer that is running.
List<AlarmEntry> buildAlarmEntries({
  required List<TodoItem> alarms,
  required List<TodoItem> timers,
  required List<DayPlan> days,
  required DateTime now,
  List<ScheduleCalendarEvent> events = const [],
  Set<String> keepIds = const {},
}) {
  final entries = <AlarmEntry>[
    for (final alarm in alarms)
      AlarmEntry(
        kind: AlarmEntryKind.alarm,
        id: alarm.id,
        title: alarm.title,
        detail: alarm.repeats ? alarm.repeat.label : 'Once',
        nextAt: nextAlarmTime(alarm, now),
        enabled: alarm.enabled,
        rings: true,
        createdAt: alarm.createdAt,
        alarm: alarm,
      ),
  ];

  for (final day in days) {
    for (final task in day.tasks) {
      if (task.completed) continue;
      if (!task.reminderEnabled && !keepIds.contains(task.id)) continue;
      final fireAt = reminderFireTime(
        task.copyWith(reminderEnabled: true),
        day.date,
      );
      if (fireAt == null || !fireAt.isAfter(now)) continue;
      entries.add(
        AlarmEntry(
          kind: AlarmEntryKind.reminder,
          id: task.id,
          title: task.title,
          detail:
              '${task.reminderLeadMinutes == 0 ? 'At start' : '${task.reminderLeadMinutes} min before'}'
              ' · starts ${task.startTime}',
          nextAt: task.reminderEnabled ? fireAt : null,
          enabled: task.reminderEnabled,
          rings: task.reminderStyle == ReminderStyle.ring,
          task: task,
          day: day.date,
        ),
      );
    }
    for (final task in day.tasks) {
      if (task.completed) continue;
      final rowId = '${task.id}${AlarmEntry.endSuffix}';
      if (!task.endReminderEnabled && !keepIds.contains(rowId)) continue;
      final fireAt = endReminderFireTime(
        task.copyWith(endReminderEnabled: true),
        day.date,
      );
      if (fireAt == null || !fireAt.isAfter(now)) continue;
      final lead = task.endReminderLeadMinutes;
      entries.add(
        AlarmEntry(
          kind: AlarmEntryKind.reminder,
          id: rowId,
          title: task.title,
          detail: '${lead == 0 ? 'At end' : '$lead min before end'}'
              ' · ends ${task.endTime}',
          nextAt: task.endReminderEnabled ? fireAt : null,
          enabled: task.endReminderEnabled,
          rings: task.reminderStyle == ReminderStyle.ring,
          task: task,
          day: day.date,
          atEnd: true,
        ),
      );
    }
  }

  final seenEvents = <String>{};
  final hm = DateFormat.Hm();
  for (final event in events) {
    if (event.allDay || !seenEvents.add(event.id)) continue;
    final alert = event.alert;
    final day = DateTime(event.start.year, event.start.month, event.start.day);

    if (alert.enabled || keepIds.contains(event.id)) {
      final fireAt = event.start.subtract(Duration(minutes: alert.leadMinutes));
      if (fireAt.isAfter(now)) {
        entries.add(
          AlarmEntry(
            kind: AlarmEntryKind.event,
            id: event.id,
            title: event.displayTitle,
            detail:
                '${alert.leadMinutes == 0 ? 'At start' : '${alert.leadMinutes} min before'}'
                ' · starts ${hm.format(event.start)} · ${event.calendarName}',
            nextAt: alert.enabled ? fireAt : null,
            enabled: alert.enabled,
            rings: alert.rings,
            day: day,
            event: event,
          ),
        );
      }
    }

    final endRow = '${event.id}${AlarmEntry.endSuffix}';
    if (alert.endEnabled || keepIds.contains(endRow)) {
      final fireAt =
          event.end.subtract(Duration(minutes: alert.endLeadMinutes));
      if (fireAt.isAfter(now)) {
        entries.add(
          AlarmEntry(
            kind: AlarmEntryKind.event,
            id: endRow,
            title: event.displayTitle,
            detail:
                '${alert.endLeadMinutes == 0 ? 'At end' : '${alert.endLeadMinutes} min before end'}'
                ' · ends ${hm.format(event.end)} · ${event.calendarName}',
            nextAt: alert.endEnabled ? fireAt : null,
            enabled: alert.endEnabled,
            rings: alert.rings,
            day: day,
            event: event,
            atEnd: true,
          ),
        );
      }
    }
  }

  for (final timer in timers) {
    final endsAt = timer.timerEndsAt;
    if (endsAt == null || !endsAt.isAfter(now)) continue;
    entries.add(
      AlarmEntry(
        kind: AlarmEntryKind.timer,
        id: timer.id,
        title: timer.title,
        detail: 'Timer · ${timer.durationMinutes} min',
        nextAt: endsAt,
        enabled: true,
        rings: true,
        createdAt: timer.createdAt,
        alarm: timer,
      ),
    );
  }
  return entries;
}

/// [entries] filtered by [filter] and [query] and ordered by [sort]. Pure.
///
/// Whatever the order, rows that will not ring sit after those that will:
/// a list whose top is full of switched-off alarms hides the one that is
/// about to go off.
List<AlarmEntry> arrangeAlarmEntries(
  List<AlarmEntry> entries, {
  required AlarmFilter filter,
  required AlarmSort sort,
  String query = '',
}) {
  final q = query.trim().toLowerCase();
  final shown = [
    for (final entry in entries)
      if (filter.admits(entry.kind) &&
          (q.isEmpty ||
              entry.title.toLowerCase().contains(q) ||
              entry.detail.toLowerCase().contains(q)))
        entry,
  ];

  int byNext(AlarmEntry a, AlarmEntry b) {
    final at = a.nextAt;
    final bt = b.nextAt;
    if (at == null && bt == null) return a.title.compareTo(b.title);
    if (at == null) return 1;
    if (bt == null) return -1;
    return at.compareTo(bt);
  }

  int minuteOfDay(AlarmEntry e) {
    final at = e.nextAt ?? e.alarm?.scheduledAt;
    return at == null ? 24 * 60 : at.hour * 60 + at.minute;
  }

  int byAdded(AlarmEntry a, AlarmEntry b, {required bool newest}) {
    final at = a.createdAt;
    final bt = b.createdAt;
    if (at == null && bt == null) return byNext(a, b);
    if (at == null) return 1;
    if (bt == null) return -1;
    return newest ? bt.compareTo(at) : at.compareTo(bt);
  }

  int compare(AlarmEntry a, AlarmEntry b) {
    if (a.active != b.active) return a.active ? -1 : 1;
    return switch (sort) {
      AlarmSort.upcomingAsc => byNext(a, b),
      AlarmSort.upcomingDesc => -byNext(a, b),
      AlarmSort.timeOfDay => minuteOfDay(a).compareTo(minuteOfDay(b)) != 0
          ? minuteOfDay(a).compareTo(minuteOfDay(b))
          : byNext(a, b),
      AlarmSort.addedDesc => byAdded(a, b, newest: true),
      AlarmSort.addedAsc => byAdded(a, b, newest: false),
    };
  }

  return shown..sort(compare);
}
