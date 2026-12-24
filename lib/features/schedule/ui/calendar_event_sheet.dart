// Schedule tab: what tapping a calendar event opens — when and where it is,
// its alert, and the way to the calendar app that owns it.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/design_system/strings.dart';
import 'package:chronosky/domain/event_alert.dart';
import 'package:chronosky/domain/reminder_lead.dart';
import 'package:chronosky/features/alarm_audio/ui/song_picker.dart';
import 'package:chronosky/features/notifications/services/notification_coordinator.dart';
import 'package:chronosky/features/schedule/ui/calendar_event_card.dart';
import 'package:chronosky/features/schedule/ui/calendar_events.dart';

/// Opens [event]'s detail sheet over the schedule.
Future<void> showCalendarEventSheet(
  BuildContext context, {
  required ScheduleCalendarEvent event,
  required DateTime day,
  required ScheduleCalendarEvents events,
}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) =>
          CalendarEventSheet(event: event, day: day, events: events),
    );

/// Detail for one calendar event: time, calendar, alert, and "Open in
/// Calendar" for anything else (Chronos never edits the event itself).
class CalendarEventSheet extends StatefulWidget {
  const CalendarEventSheet({
    super.key,
    required this.event,
    required this.day,
    required this.events,
  });

  final ScheduleCalendarEvent event;
  final DateTime day;
  final ScheduleCalendarEvents events;

  @override
  State<CalendarEventSheet> createState() => _CalendarEventSheetState();
}

class _CalendarEventSheetState extends State<CalendarEventSheet> {
  // This sheet's own copy: the snapshot behind it is replaced on every
  // change, and the switch must move as soon as it is tapped.
  late EventAlert _alert = widget.event.alert;
  late bool _custom = widget.event.alertIsCustom;

  ScheduleCalendarEvent get _event => widget.event;

  void _setAlert(EventAlert alert) {
    setState(() {
      _alert = alert;
      _custom = true;
    });
    widget.events.setAlert(_event, alert);
  }

  Future<void> _useCalendarDefault() async {
    await widget.events.setAlert(_event, null);
    if (!mounted) return;
    // Read back what the calendar's default resolves to, from the current
    // snapshot: the one this sheet was opened with is immutable.
    final current =
        maybeCalendarEvents(context, listen: false) ?? widget.events;
    final fresh =
        current.on(widget.day).where((e) => e.id == _event.id).firstOrNull;
    setState(() {
      _custom = false;
      _alert = fresh?.alert ?? EventAlert.off;
    });
  }

  @override
  Widget build(BuildContext context) {
    final color = eventColor(_event);
    final bottom = MediaQuery.viewPaddingOf(context).bottom;

    return Container(
      margin: const EdgeInsets.only(top: 48),
      decoration: const BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.lg + bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.textTertiary,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CalendarBadge(color: color, size: 40),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _event.displayTitle,
                        style: AppTextStyles.heading3
                            .copyWith(color: AppColors.textPrimary),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _event.source,
                        style: AppTextStyles.bodySmall
                            .copyWith(color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            _InfoRow(
              icon: Icons.access_time_rounded,
              text: eventTimeLabel(_event, widget.day),
            ),
            const SizedBox(height: AppSpacing.lg),
            EventAlertEditor(
              alert: _alert,
              canAlert: (lead) =>
                  _event.canAlert(DateTime.now(), leadMinutes: lead),
              canAlertEnd: (lead) =>
                  _event.canAlertEnd(DateTime.now(), leadMinutes: lead),
              unavailableReason: _event.allDay
                  ? 'All-day events have no start time to remind you of.'
                  : 'This event has already started, so a reminder cannot '
                      'reach you in time.',
              endUnavailableReason: _event.allDay
                  ? 'All-day events have no end time to remind you of.'
                  : 'This event has already ended.',
              onChanged: _setAlert,
              footer: _custom
                  ? TextButton.icon(
                      key: const Key('event-alert-use-default'),
                      onPressed: _useCalendarDefault,
                      icon: const Icon(Icons.undo_rounded, size: 16),
                      label: Text('Use ${_event.calendarName}\'s default'),
                    )
                  : Text(
                      'From ${_event.calendarName}\'s default. Change it '
                      'here for just this event, or for the whole '
                      'calendar in Profile → Calendars.',
                      style: AppTextStyles.bodySmall
                          .copyWith(color: AppColors.textSecondary),
                    ),
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton.icon(
              key: const Key('event-open-in-calendar'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.action,
                foregroundColor: AppColors.onAction,
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: () {
                Navigator.of(context).maybePop();
                widget.events.open(_event);
              },
              icon: const Icon(Icons.open_in_new_rounded, size: 18),
              label: const Text('Open in Calendar'),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Edit or delete it in your calendar app; Chronos shows it as '
              'it is there.',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySmall
                  .copyWith(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Icon(icon, size: 18, color: AppColors.textSecondary),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              text,
              style: AppTextStyles.body.copyWith(color: AppColors.textPrimary),
            ),
          ),
        ],
      );
}

/// The alerts for an [EventAlert] — before it starts and before it ends,
/// each with a switch and a lead time, sharing Notify / Ring — for one
/// event, or a calendar's default. The same choices a task's reminders offer.
///
/// Turning one on asks for notification permission first, and says so when
/// it is refused, for the reason `ReminderControl` gives: a switch that
/// looks on while the phone drops everything is the dishonest state.
class EventAlertEditor extends StatelessWidget {
  const EventAlertEditor({
    super.key,
    required this.alert,
    required this.onChanged,
    this.canAlert,
    this.canAlertEnd,
    this.unavailableReason = '',
    this.endUnavailableReason = '',
    this.title = 'Reminder',
    this.footer,
  });

  final EventAlert alert;
  final ValueChanged<EventAlert> onChanged;

  /// Whether a start alert can still fire; null means always (a calendar's
  /// default, which applies to future events).
  final bool Function(int leadMinutes)? canAlert;

  /// The same for the end alert.
  final bool Function(int leadMinutes)? canAlertEnd;

  /// Said instead of a row's controls when it cannot fire.
  final String unavailableReason;
  final String endUnavailableReason;
  final String title;
  final Widget? footer;

  Future<void> _turnOn(BuildContext context, EventAlert next) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    NotificationCoordinator? coordinator;
    try {
      coordinator = context.read<NotificationCoordinator>();
    } on ProviderNotFoundException {
      coordinator = null;
    }
    final granted = await coordinator?.ensureNotificationPermission() ?? true;
    onChanged(next);
    if (granted) return;
    messenger?.showSnackBar(
      const SnackBar(
        content: Text(
          'Reminder saved, but notifications are off so it will not arrive. '
          'Enable them in system settings.',
        ),
        duration: Duration(seconds: 6),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canStart = canAlert?.call(0) ?? true;
    final canEnd = canAlertEnd?.call(0) ?? true;
    final startOn = alert.enabled && canStart;
    final endOn = alert.endEnabled && canEnd;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                startOn || endOn
                    ? (alert.rings
                        ? Icons.alarm_rounded
                        : Icons.notifications_active_rounded)
                    : Icons.notifications_none_rounded,
                size: 18,
                color: AppColors.accentText,
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                title,
                style:
                    AppTextStyles.label.copyWith(color: AppColors.accentText),
              ),
            ],
          ),
          _AlertRow(
            switchKey: const Key('event-alert-switch'),
            title: 'Before it starts',
            on: startOn,
            possible: canStart,
            semanticsLabel: startOn
                ? 'Start reminder on, '
                    '${AppStrings.reminderLeadLabel(alert.leadMinutes).toLowerCase()}'
                : 'Start reminder off',
            unavailable: unavailableReason,
            off: 'Off. Turn it on to be notified, or rung like an alarm, '
                'before it starts — even with the app closed.',
            lead: alert.leadMinutes,
            leadLabel: AppStrings.reminderLeadLabel,
            onToggle: (v) => v
                ? _turnOn(context, alert.copyWith(enabled: true))
                : onChanged(alert.copyWith(enabled: false)),
            onLead: (m) => onChanged(alert.copyWith(leadMinutes: m)),
          ),
          _AlertRow(
            switchKey: const Key('event-alert-end-switch'),
            title: 'Before it ends',
            on: endOn,
            possible: canEnd,
            semanticsLabel: endOn
                ? 'End reminder on, '
                    '${AppStrings.endReminderLeadLabel(alert.endLeadMinutes).toLowerCase()}'
                : 'End reminder off',
            unavailable: endUnavailableReason,
            off: 'Off. Turn it on to be told when it is wrapping up.',
            lead: alert.endLeadMinutes,
            leadLabel: AppStrings.endReminderLeadLabel,
            onToggle: (v) => v
                ? _turnOn(context, alert.copyWith(endEnabled: true))
                : onChanged(alert.copyWith(endEnabled: false)),
            onLead: (m) => onChanged(alert.copyWith(endLeadMinutes: m)),
          ),
          if (startOn || endOn) ...[
            const SizedBox(height: AppSpacing.md),
            ReminderStylePicker(
              style: alert.style,
              sound: alert.sound,
              onChanged: (style, sound) =>
                  onChanged(alert.copyWith(style: style, sound: sound)),
            ),
          ],
          if (footer != null) ...[
            const SizedBox(height: AppSpacing.sm),
            footer!,
          ],
        ],
      ),
    );
  }
}

/// One of an event's two alerts: its switch, then its lead times when on,
/// or why it is off or unavailable.
class _AlertRow extends StatelessWidget {
  const _AlertRow({
    required this.switchKey,
    required this.title,
    required this.on,
    required this.possible,
    required this.semanticsLabel,
    required this.unavailable,
    required this.off,
    required this.lead,
    required this.leadLabel,
    required this.onToggle,
    required this.onLead,
  });

  final Key switchKey;
  final String title;
  final bool on;
  final bool possible;
  final String semanticsLabel;
  final String unavailable;
  final String off;
  final int lead;
  final String Function(int minutes) leadLabel;
  final ValueChanged<bool> onToggle;
  final ValueChanged<int> onLead;

  @override
  Widget build(BuildContext context) {
    final secondary =
        AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: AppTextStyles.body.copyWith(
                    fontSize: 14,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Semantics(
                label: semanticsLabel,
                child: Switch(
                  key: switchKey,
                  value: on,
                  onChanged: possible ? onToggle : null,
                ),
              ),
            ],
          ),
          if (!possible)
            Text(unavailable, style: secondary)
          else if (!on)
            Text(off, style: secondary)
          else
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final minutes in reminderLeadChoices)
                  ChoiceChip(
                    label: Text(
                      leadLabel(minutes),
                      style: const TextStyle(fontSize: 12),
                    ),
                    selected: lead == minutes,
                    onSelected: (selected) {
                      if (selected) onLead(minutes);
                    },
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
