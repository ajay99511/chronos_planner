// Schedule tab: a phone-calendar event drawn among the day's tasks, in the
// same three view modes as TaskCard, so a meeting reads like a time block.

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/design_system/strings.dart';
import 'package:chronosky/features/schedule/ui/calendar_events.dart';
import 'package:chronosky/features/schedule/ui/task_card.dart';

/// "09:00 - 10:30" in the tasks' own 24-hour form; "All day"; "Until 10:30"
/// for one that began on an earlier day.
String eventTimeLabel(ScheduleCalendarEvent event, DateTime day) {
  if (event.allDay) return 'All day';
  final hm = DateFormat.Hm();
  final midnight = DateTime(day.year, day.month, day.day);
  if (event.start.isBefore(midnight)) return 'Until ${hm.format(event.end)}';
  return '${hm.format(event.start)} - ${hm.format(event.end)}';
}

/// The colour a calendar event is drawn in: its calendar's own, or cyan.
Color eventColor(ScheduleCalendarEvent event) =>
    event.color ?? AppColors.neonCyan;

/// One calendar event on a schedule day.
///
/// Shaped like [TaskCard] — strip, badge, title, pills — so the day reads
/// as one list. It differs where it must: no done checkbox (Chronos does
/// not own the event), a calendar badge, and the calendar's colour.
class CalendarEventCard extends StatelessWidget {
  const CalendarEventCard({
    super.key,
    required this.event,
    required this.day,
    required this.onTap,
    this.viewMode = TaskCardViewMode.card,
  });

  final ScheduleCalendarEvent event;

  /// The day it is shown on, which decides "Until …" for a multi-day event.
  final DateTime day;
  final VoidCallback onTap;
  final TaskCardViewMode viewMode;

  String get _time => eventTimeLabel(event, day);

  String get _semanticLabel {
    final a = event.alert;
    final verb = a.rings ? 'rings' : 'reminds';
    final alert = [
      if (a.enabled && !event.allDay)
        ', $verb ${AppStrings.reminderLeadLabel(a.leadMinutes).toLowerCase()}',
      if (a.endEnabled && !event.allDay)
        ', $verb ${AppStrings.endReminderLeadLabel(a.endLeadMinutes).toLowerCase()} the end',
    ].join();
    return 'Calendar event: ${event.displayTitle}, $_time, '
        'from ${event.source}$alert';
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: _semanticLabel,
      onTapHint: 'open event details',
      child: ExcludeSemantics(
        child: switch (viewMode) {
          TaskCardViewMode.card => _card(),
          TaskCardViewMode.list => _listRow(),
          TaskCardViewMode.minimal => _minimal(),
        },
      ),
    );
  }

  Color get _wash => Color.alphaBlend(
        eventColor(event).withValues(alpha: 0.12),
        AppColors.surface,
      );

  Widget _card() {
    final color = eventColor(event);
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [_wash, AppColors.surface.withValues(alpha: 0.7)],
        ),
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: color.withValues(alpha: 0.25)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: Key('calendar-event-${event.id}'),
          borderRadius: BorderRadius.circular(AppRadius.xl),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // A dashed feel by opacity: the event is someone else's,
                  // so its strip is quieter than a task's glowing one.
                  Container(
                    width: 5,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.8),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            CalendarBadge(color: color),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                event.displayTitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.body.copyWith(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            const Padding(
                              padding: EdgeInsets.only(left: 8),
                              child: Icon(
                                Icons.chevron_right_rounded,
                                color: AppColors.textTertiary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _pill(
                              Icons.access_time_rounded,
                              _time,
                              AppColors.neonCyan,
                            ),
                            _pill(
                              Icons.event_rounded,
                              event.calendarName.toUpperCase(),
                              color,
                            ),
                            if (event.alert.enabled && !event.allDay)
                              _pill(
                                event.alert.rings
                                    ? Icons.alarm_rounded
                                    : Icons.notifications_active_rounded,
                                AppStrings.reminderLeadShort(
                                  event.alert.leadMinutes,
                                ),
                                AppColors.neonBlue,
                              ),
                            if (event.alert.endEnabled && !event.allDay)
                              _pill(
                                Icons.flag_rounded,
                                AppStrings.endReminderLeadShort(
                                  event.alert.endLeadMinutes,
                                ),
                                AppColors.neonBlue,
                              ),
                          ],
                        ),
                        if (event.accountName.isNotEmpty &&
                            event.accountName != event.calendarName) ...[
                          const SizedBox(height: 8),
                          Text(
                            event.accountName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _listRow() {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border(
          left: BorderSide(color: eventColor(event), width: 3),
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: ListTile(
          key: Key('calendar-event-${event.id}'),
          onTap: onTap,
          leading: SizedBox(
            width: 48,
            child: Center(child: CalendarBadge(color: eventColor(event))),
          ),
          title: Text(
            event.displayTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: AppColors.textPrimary),
          ),
          subtitle: Text(
            '$_time • ${event.calendarName}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.bodySmall,
          ),
          trailing: event.alert.anyOn && !event.allDay
              ? Icon(
                  event.alert.rings
                      ? Icons.alarm_rounded
                      : Icons.notifications_active_rounded,
                  size: 18,
                  color: AppColors.accentText,
                )
              : null,
        ),
      ),
    );
  }

  Widget _minimal() {
    return InkWell(
      key: Key('calendar-event-${event.id}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Icon(Icons.event_rounded, size: 10, color: eventColor(event)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                event.displayTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            Text(
              event.allDay ? 'All day' : DateFormat.Hm().format(event.start),
              style: AppTextStyles.label
                  .copyWith(fontSize: AppTextStyles.minFontSize),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pill(IconData icon, String label, Color color) {
    final fill = Color.alphaBlend(color.withValues(alpha: 0.12), _wash);
    final ink = AppColors.readable(color, on: fill);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: ink),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.chip.copyWith(
                color: ink,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The round badge a calendar event wears where a task wears its category.
class CalendarBadge extends StatelessWidget {
  const CalendarBadge({super.key, required this.color, this.size = 28});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withValues(alpha: 0.22),
          border: Border.all(color: color.withValues(alpha: 0.5)),
        ),
        child: Text('📅', style: TextStyle(fontSize: size * 0.5)),
      ),
    );
  }
}
