import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'package:chronosky/design_system/app_theme.dart';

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
    this.accountName = '',
    this.color,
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
  final String calendarName;
  final String accountName;

  /// The calendar's own colour, when it has one.
  final Color? color;

  @override
  bool operator ==(Object other) =>
      other is ScheduleCalendarEvent &&
      other.id == id &&
      other.title == title &&
      other.start == start &&
      other.end == end &&
      other.allDay == allDay &&
      other.calendarName == calendarName &&
      other.accountName == accountName &&
      other.color == color;

  @override
  int get hashCode => Object.hash(
        id,
        title,
        start,
        end,
        allDay,
        calendarName,
        accountName,
        color,
      );
}

/// The calendar events the schedule shows, by day.
///
/// Like `ScheduleDeadlines`, the schedule does not know where these come
/// from: the app shell registers an implementation (the calendars feature),
/// so `schedule` never imports it.
abstract interface class ScheduleCalendarEvents {
  /// What is on [date]'s calendar day, all-day events first, then by start.
  List<ScheduleCalendarEvent> on(DateTime date);

  /// Opens [event] in the calendar it lives in. Reports its own failure.
  Future<void> open(ScheduleCalendarEvent event);
}

/// Read-only rows for the phone-calendar events on [date]. Nothing when
/// there are none, or when no [ScheduleCalendarEvents] is registered.
///
/// Read-only on purpose: Chronos shows a meeting so the day can be planned
/// around it. Tapping one opens it in the calendar it lives in, to edit
/// there.
class CalendarEventsStrip extends StatelessWidget {
  const CalendarEventsStrip({super.key, required this.date});

  final DateTime date;

  /// More than this and the rest collapse into "+N more", so a busy work
  /// calendar does not push the day's own tasks off screen.
  static const int maxShown = 4;

  @override
  Widget build(BuildContext context) {
    final ScheduleCalendarEvents source;
    try {
      source = context.watch<ScheduleCalendarEvents>();
    } on ProviderNotFoundException {
      return const SizedBox.shrink();
    }
    final events = source.on(date);
    if (events.isEmpty) return const SizedBox.shrink();
    final shown = events.take(maxShown).toList();
    final hidden = events.length - shown.length;

    return Padding(
      padding: AppResponsive.horizontalPadding(context)
          .add(const EdgeInsets.only(top: AppSpacing.sm)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final event in shown)
            _EventRow(event, onTap: () => source.open(event)),
          if (hidden > 0)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                '+$hidden more in your calendar',
                style: AppTextStyles.bodySmall
                    .copyWith(color: AppColors.textSecondary),
              ),
            ),
        ],
      ),
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow(this.event, {required this.onTap});

  final ScheduleCalendarEvent event;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final time = event.allDay
        ? 'All day'
        : '${DateFormat.jm().format(event.start)} – '
            '${DateFormat.jm().format(event.end)}';
    final source =
        event.accountName.isEmpty || event.accountName == event.calendarName
            ? event.calendarName
            : '${event.calendarName} · ${event.accountName}';
    final dot = event.color ?? AppColors.neonCyan;

    return Semantics(
      container: true,
      button: true,
      label: 'Calendar event: ${event.title}, $time, from $source',
      hint: 'Opens in your calendar',
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: Material(
            color: AppColors.surfaceLight.withValues(alpha: 0.25),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: Key('calendar-event-${event.id}'),
              onTap: onTap,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  border: Border(left: BorderSide(color: dot, width: 3)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.event_outlined,
                      size: 14,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            event.title.isEmpty ? '(No title)' : event.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.bodySmall
                                .copyWith(color: AppColors.textPrimary),
                          ),
                          Text(
                            '$time · $source',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
