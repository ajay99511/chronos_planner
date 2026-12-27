import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'package:chronosky/design_system/empty_state.dart';
import 'package:chronosky/features/alarms/services/alarm_list.dart';
import 'package:chronosky/features/notifications/services/notification_coordinator.dart';
import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/features/schedule/data/task_model.dart';
import 'package:chronosky/features/schedule/ui/calendar_event_sheet.dart';
import 'package:chronosky/features/schedule/ui/calendar_events.dart';
import 'package:chronosky/features/workspace/data/todo_item_model.dart'
    as domain;
import 'package:chronosky/domain/repeat_days.dart';
import 'package:chronosky/features/schedule/state/schedule_state_provider.dart';
import 'package:chronosky/features/workspace/state/todo_provider.dart';
import 'package:chronosky/features/timers/ui/timer_view.dart';
import 'package:chronosky/design_system/glass_container.dart';
import 'package:chronosky/features/notifications/ui/notification_permission_banner.dart';
import 'package:chronosky/features/task_reminders/ui/reminder_control.dart';
import 'package:chronosky/features/alarms/ui/repeat_days_picker.dart';
import 'package:chronosky/features/alarm_audio/ui/song_picker.dart';

/// Everything that will ring or remind, in one list: regular alarms, the
/// reminders on scheduled tasks, and running timers.
///
/// ## One list, three kinds
/// They share a list because the question the user is asking is the same —
/// "what is going to go off, and when?" — and they share a switch because
/// the answer to "not this one" is the same. They stay visibly different
/// (icon, badge, detail line) because they behave differently: an alarm is
/// its own thing, a reminder belongs to a task and moves with it, a timer
/// counts down. Filter chips narrow to one kind.
///
/// The rows come from [buildAlarmEntries] and are ordered by
/// [arrangeAlarmEntries], both pure and unit-tested.
class AlarmsPanel extends StatefulWidget {
  const AlarmsPanel({super.key, this.query = ''});

  /// The Tasks tab's search text.
  final String query;

  @override
  State<AlarmsPanel> createState() => _AlarmsPanelState();
}

class _AlarmsPanelState extends State<AlarmsPanel> {
  AlarmFilter _filter = AlarmFilter.all;

  /// Tasks whose reminder was switched off from this list. Kept on screen
  /// for the rest of the visit so the row does not vanish under the switch.
  final Set<String> _keepIds = {};

  /// Moves the countdowns ("in 12m") along while the list is on screen.
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  /// Asks for permission to deliver when something is switched on — the
  /// moment the request has a reason the user can see — and says plainly if
  /// it was refused, rather than showing a switch that lies.
  Future<void> _ensureDelivery() async {
    final messenger = ScaffoldMessenger.of(context);
    final granted = await context
        .read<NotificationCoordinator>()
        .ensureNotificationPermission();
    if (granted) return;
    messenger.showSnackBar(
      const SnackBar(
        content: Text(
          'Saved, but notifications are off so it will not go off. '
          'Enable them in system settings.',
        ),
        duration: Duration(seconds: 6),
      ),
    );
  }

  Future<void> _toggle(AlarmEntry entry, bool on) async {
    final todos = context.read<TodoProvider>();
    final schedule = context.read<ScheduleStateProvider>();
    final now = DateTime.now();
    switch (entry.kind) {
      case AlarmEntryKind.alarm:
        var alarm = entry.alarm!;
        // Switching on a one-shot alarm whose time has passed means "again,
        // at that time": the next one, as a clock app does — not an alarm
        // that is instantly switched back off as already rung.
        final at = alarm.scheduledAt;
        if (on && !alarm.repeats && at != null && !at.isAfter(now)) {
          var next = DateTime(now.year, now.month, now.day, at.hour, at.minute);
          if (!next.isAfter(now)) {
            next =
                DateTime(now.year, now.month, now.day + 1, at.hour, at.minute);
          }
          alarm = alarm.copyWith(scheduledAt: next);
        }
        await todos.updateTodo(
          alarm.copyWith(enabled: on, updatedAt: DateTime.now()),
        );
      case AlarmEntryKind.reminder:
        final task = entry.task!;
        setState(() => _keepIds.add(entry.id));
        await schedule.updateTask(
          task.id,
          entry.atEnd
              ? task.copyWith(endReminderEnabled: on)
              : task.copyWith(reminderEnabled: on),
        );
      case AlarmEntryKind.event:
        final event = entry.event!;
        setState(() => _keepIds.add(entry.id));
        // Sets this event's own reminder; its calendar's default is left
        // alone, so one meeting can be silenced without the rest.
        await maybeCalendarEvents(context, listen: false)?.setAlert(
          event,
          entry.atEnd
              ? event.alert.copyWith(endEnabled: on)
              : event.alert.copyWith(enabled: on),
        );
      case AlarmEntryKind.timer:
        // A running timer's switch only turns it off: the timer is reset.
        if (!on) {
          await todos.updateTodo(
            entry.alarm!.copyWith(clearTimer: true, updatedAt: DateTime.now()),
          );
        }
    }
    if (on && mounted) await _ensureDelivery();
  }

  Future<void> _open(AlarmEntry entry) async {
    switch (entry.kind) {
      case AlarmEntryKind.alarm:
        await AlarmEditSheet.show(context, entry.alarm!);
      case AlarmEntryKind.reminder:
        await _editReminder(entry.task!, entry.day!);
      case AlarmEntryKind.event:
        final events = maybeCalendarEvents(context, listen: false);
        if (events == null) return;
        await showCalendarEventSheet(
          context,
          event: entry.event!,
          day: entry.day!,
          events: events,
        );
      case AlarmEntryKind.timer:
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => TimerView(timer: entry.alarm!),
          ),
        );
    }
  }

  /// The task's own reminder control, in a sheet: the one place reminder
  /// settings are edited, reached from the list.
  Future<void> _editReminder(Task task, DateTime day) {
    final schedule = context.read<ScheduleStateProvider>();
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      builder: (sheetContext) {
        var current = task;
        return StatefulBuilder(
          builder: (context, setSheetState) => SafeArea(
            child: SingleChildScrollView(
              padding: AppResponsive.screenPadding(context),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(current.title, style: AppTextStyles.heading3),
                  const SizedBox(height: AppSpacing.md),
                  ReminderControl(
                    task: current,
                    date: day,
                    onChanged: (updated) {
                      setSheetState(() => current = updated);
                      // Keep both rows on screen while their switches
                      // move, as the list's own switch does.
                      setState(() {
                        if (!updated.reminderEnabled) {
                          _keepIds.add(updated.id);
                        }
                        if (!updated.endReminderEnabled) {
                          _keepIds.add('${updated.id}${AlarmEntry.endSuffix}');
                        }
                      });
                      unawaited(schedule.updateTask(updated.id, updated));
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final todos = context.watch<TodoProvider>();
    final schedule = context.watch<ScheduleStateProvider>();
    final now = DateTime.now();
    final calendar = maybeCalendarEvents(context);
    final today = DateTime(now.year, now.month, now.day);
    final entries = arrangeAlarmEntries(
      buildAlarmEntries(
        alarms: todos.alarms,
        timers: todos.timers,
        days: schedule.thisWeek,
        // Every day calendar alerts are armed for, not just this week: the
        // list answers "what will go off", and those will.
        events: [
          if (calendar != null)
            for (var d = 0; d < calendarAlertHorizonDays; d++)
              ...calendar.on(DateTime(today.year, today.month, today.day + d)),
        ],
        now: now,
        keepIds: _keepIds,
      ),
      filter: _filter,
      sort: todos.alarmSort,
      query: widget.query,
    );
    final grouped = todos.alarmSort == AlarmSort.upcomingAsc;
    final pad = AppResponsive.pagePadding(context);

    final children = <Widget>[];
    AlarmGroup? lastGroup;
    for (final entry in entries) {
      final group = entry.groupOn(now);
      if (grouped && group != lastGroup) {
        children.add(_GroupHeading(group.label));
        lastGroup = group;
      }
      children.add(
        _AlarmEntryCard(
          key: Key('alarm-entry-${entry.kind.name}-${entry.id}'),
          entry: entry,
          now: now,
          onToggle: (on) => _toggle(entry, on),
          onTap: () => _open(entry),
          onDelete: entry.kind == AlarmEntryKind.alarm
              ? () => todos.deleteTodo(entry.id)
              : null,
        ),
      );
    }

    return Column(
      children: [
        const NotificationPermissionBanner(
          message: 'Notifications are off — alarms and reminders will not go '
              'off.',
        ),
        SizedBox(
          height: AppResponsive.scaled(context, 40),
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: pad),
            children: [
              for (final filter in AlarmFilter.values)
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.sm),
                  child: ChoiceChip(
                    key: Key('alarm-filter-${filter.name}'),
                    label: Text(filter.label),
                    selected: _filter == filter,
                    onSelected: (_) => setState(() => _filter = filter),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(pad, AppSpacing.xs, pad, AppSpacing.sm),
          child: Row(
            children: [
              const Icon(
                Icons.sort_rounded,
                size: 16,
                color: AppColors.textTertiary,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: PopupMenuButton<AlarmSort>(
                  key: const Key('alarm-sort'),
                  initialValue: todos.alarmSort,
                  color: AppColors.surface,
                  tooltip: 'Sort',
                  onSelected: todos.setAlarmSort,
                  itemBuilder: (context) => [
                    for (final sort in AlarmSort.values)
                      PopupMenuItem(
                        value: sort,
                        child: Text(
                          sort.label,
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                  ],
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          todos.alarmSort.label,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.bodySmall
                              .copyWith(color: AppColors.textSecondary),
                        ),
                      ),
                      const Icon(
                        Icons.arrow_drop_down_rounded,
                        color: AppColors.textTertiary,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: entries.isEmpty
              ? _EmptyState(
                  searching: widget.query.trim().isNotEmpty,
                  filter: _filter,
                )
              : ListView(
                  padding: EdgeInsets.fromLTRB(pad, 0, pad, AppSpacing.xl),
                  children: children,
                ),
        ),
      ],
    );
  }
}

class _GroupHeading extends StatelessWidget {
  const _GroupHeading(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(
          top: AppSpacing.sm,
          bottom: AppSpacing.sm,
        ),
        child: Text(
          label.toUpperCase(),
          style: AppTextStyles.label.copyWith(color: AppColors.textSecondary),
        ),
      );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.searching, required this.filter});
  final bool searching;
  final AlarmFilter filter;

  @override
  Widget build(BuildContext context) {
    final message = searching
        ? 'No matches'
        : switch (filter) {
            AlarmFilter.all => 'Nothing set to go off. Add an alarm, or turn '
                'on a reminder on a task.',
            AlarmFilter.alarms => 'No alarms yet',
            AlarmFilter.reminders =>
              'No upcoming reminders. Turn one on from a task, or from a '
                  'calendar event.',
            AlarmFilter.timers => 'No timers running',
          };
    final emoji = searching
        ? '🔍'
        : switch (filter) {
            AlarmFilter.all => '😴',
            AlarmFilter.alarms => '⏰',
            AlarmFilter.reminders => '🔔',
            AlarmFilter.timers => '⏱️',
          };
    return Center(
      child: SingleChildScrollView(
        child: EmptyState(
          emoji: emoji,
          title: message,
          accent: AppColors.neonPurple,
        ),
      ),
    );
  }
}

class _AlarmEntryCard extends StatelessWidget {
  const _AlarmEntryCard({
    super.key,
    required this.entry,
    required this.now,
    required this.onToggle,
    required this.onTap,
    this.onDelete,
  });

  final AlarmEntry entry;
  final DateTime now;
  final ValueChanged<bool> onToggle;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  IconData get _icon => switch (entry.kind) {
        AlarmEntryKind.alarm => Icons.alarm_rounded,
        AlarmEntryKind.reminder => entry.rings
            ? Icons.notifications_active_rounded
            : Icons.notifications_none_rounded,
        AlarmEntryKind.event => Icons.event_rounded,
        AlarmEntryKind.timer => Icons.timer_rounded,
      };

  String get _badge => switch (entry.kind) {
        AlarmEntryKind.alarm => 'Alarm',
        AlarmEntryKind.reminder =>
          entry.rings ? 'Reminder · Rings' : 'Reminder · Notifies',
        AlarmEntryKind.event =>
          entry.rings ? 'Calendar · Rings' : 'Calendar · Notifies',
        AlarmEntryKind.timer => 'Timer',
      };

  Color get _accent => switch (entry.kind) {
        AlarmEntryKind.alarm => AppColors.neonBlue,
        AlarmEntryKind.reminder => AppColors.neonPurple,
        AlarmEntryKind.event => AppColors.neonCyan,
        AlarmEntryKind.timer => AppColors.health,
      };

  String _countdown(DateTime at) {
    final diff = at.difference(now);
    if (diff.inMinutes < 1) return 'in under a minute';
    if (diff.inHours < 1) return 'in ${diff.inMinutes}m';
    if (diff.inDays < 1) return 'in ${diff.inHours}h ${diff.inMinutes % 60}m';
    return 'in ${diff.inDays}d ${diff.inHours % 24}h';
  }

  String get _when {
    final at = entry.nextAt;
    if (at == null) {
      final anchor = entry.alarm?.scheduledAt;
      final time = anchor == null ? '' : '${DateFormat.Hm().format(anchor)} · ';
      return entry.enabled ? '${time}Passed' : '${time}Off';
    }
    return '${DateFormat('EEE, MMM d • HH:mm').format(at)} · ${_countdown(at)}';
  }

  @override
  Widget build(BuildContext context) {
    final active = entry.active;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassContainer(
        onTap: onTap,
        child: Row(
          children: [
            Icon(
              _icon,
              color:
                  active ? AppColors.readable(_accent) : AppColors.textTertiary,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: active ? Colors.white : AppColors.textTertiary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _when,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodySmall,
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: _accent.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Text(
                          _badge,
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.readable(
                              _accent,
                              on: Color.alphaBlend(
                                _accent.withValues(alpha: 0.15),
                                AppColors.surface,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Text(
                        entry.detail,
                        style: AppTextStyles.bodySmall
                            .copyWith(color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Switch(
              key: Key('alarm-toggle-${entry.id}'),
              value: entry.enabled,
              activeThumbColor: _accent,
              onChanged: onToggle,
            ),
            if (onDelete != null)
              IconButton(
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 20,
                  color: AppColors.textTertiary,
                ),
                tooltip: 'Delete alarm',
                onPressed: onDelete,
              ),
          ],
        ),
      ),
    );
  }
}

/// Edits an alarm: its time (and date, if it rings once), repeat days and
/// song.
class AlarmEditSheet extends StatefulWidget {
  const AlarmEditSheet({super.key, required this.alarm});

  final domain.TodoItem alarm;

  static Future<void> show(BuildContext context, domain.TodoItem alarm) {
    // Handed through explicitly: a sheet's route is a sibling of the page,
    // so a provider scoped to the page would otherwise not reach it.
    final todos = context.read<TodoProvider>();
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      builder: (_) => ChangeNotifierProvider<TodoProvider>.value(
        value: todos,
        child: AlarmEditSheet(alarm: alarm),
      ),
    );
  }

  @override
  State<AlarmEditSheet> createState() => _AlarmEditSheetState();
}

class _AlarmEditSheetState extends State<AlarmEditSheet> {
  late DateTime _date;
  late TimeOfDay _time;
  late RepeatDays _repeat;
  late String _sound;
  String? _error;

  @override
  void initState() {
    super.initState();
    final at = widget.alarm.scheduledAt ?? DateTime.now();
    _date = DateTime(at.year, at.month, at.day);
    _time = TimeOfDay.fromDateTime(at);
    _repeat = widget.alarm.repeat;
    _sound = widget.alarm.audioFilePath;
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _time);
    if (picked != null && mounted) setState(() => _time = picked);
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.isBefore(now) ? now : _date,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _save() async {
    final now = DateTime.now();
    final repeats = _repeat.isNotEmpty;
    // A repeating alarm is anchored on today, so it starts ringing at once.
    final day = repeats ? DateTime(now.year, now.month, now.day) : _date;
    final at = DateTime(day.year, day.month, day.day, _time.hour, _time.minute);
    if (!repeats && !at.isAfter(now)) {
      setState(() => _error = 'Pick a time in the future.');
      return;
    }
    final navigator = Navigator.of(context);
    await context.read<TodoProvider>().updateTodo(
          widget.alarm.copyWith(
            scheduledAt: at,
            repeatDays: _repeat.mask,
            audioFilePath: _sound,
            enabled: true,
            updatedAt: now,
          ),
        );
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final repeats = _repeat.isNotEmpty;
    return SafeArea(
      child: SingleChildScrollView(
        padding: AppResponsive.screenPadding(context).copyWith(
          bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.alarm.title, style: AppTextStyles.heading3),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('alarm-edit-time'),
                    onPressed: _pickTime,
                    icon: const Icon(Icons.access_time_rounded),
                    label: Text(_time.format(context)),
                  ),
                ),
                if (!repeats) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('alarm-edit-date'),
                      onPressed: _pickDate,
                      icon: const Icon(Icons.calendar_today_rounded),
                      label: Text(
                        DateFormat('EEE, MMM d').format(_date),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            Text('Repeat', style: AppTextStyles.subtitle),
            const SizedBox(height: AppSpacing.sm),
            RepeatDaysPicker(
              value: _repeat,
              onChanged: (days) => setState(() => _repeat = days),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text('Sound', style: AppTextStyles.subtitle),
            SongField(
              stored: _sound,
              onChanged: (stored) => setState(() => _sound = stored),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Text(
                  _error!,
                  key: const Key('alarm-edit-error'),
                  style: const TextStyle(color: Colors.redAccent),
                ),
              ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton(
              key: const Key('alarm-edit-save'),
              onPressed: _save,
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
