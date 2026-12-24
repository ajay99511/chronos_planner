import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:chronosky/features/notifications/services/notification_coordinator.dart';
import 'package:chronosky/features/task_reminders/services/task_reminders.dart';
import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/features/schedule/data/task_model.dart';
import 'package:chronosky/domain/reminder_lead.dart';
import 'package:chronosky/design_system/strings.dart';
import 'package:chronosky/features/alarm_audio/ui/song_picker.dart';

/// The reminders on one task: before it starts and before it ends, each
/// with its own switch and lead time, sharing Notify / Ring and the song.
///
/// ## Honest state
/// A switch that renders as "on" while the OS has no permission to deliver is
/// worse than no switch at all: the user walks away believing they will be
/// told, and the first they learn otherwise is the meeting they missed. So
/// enabling a reminder goes through
/// [NotificationCoordinator.ensureNotificationPermission] first, and a refusal
/// is reported rather than swallowed.
///
/// A reminder whose moment has already passed cannot fire, so its switch is
/// disabled and says why instead of accepting a setting that will never
/// fire. The two are judged apart: a task under way can still be reminded
/// of its end.
class ReminderControl extends StatelessWidget {
  const ReminderControl({
    super.key,
    required this.task,
    required this.date,
    required this.onChanged,
  });

  final Task task;

  /// The day [task] is scheduled on, needed to tell past from future.
  final DateTime date;

  /// Called with the task as it should now be. The caller persists it.
  final ValueChanged<Task> onChanged;

  /// Whether a start reminder could still fire. Uses the scheduler's own
  /// arithmetic, so what the UI offers and what the OS would accept cannot
  /// disagree.
  bool get _startInFuture {
    if (task.completed) return false;
    final at = reminderFireTime(task.copyWith(reminderEnabled: true), date);
    return at != null && at.isAfter(DateTime.now());
  }

  /// Whether an end reminder could still fire, at the least lead ("at
  /// end"): a shorter lead is always offered while that one is.
  bool get _endInFuture {
    if (task.completed) return false;
    final at = taskEndTime(task, date);
    return at != null && at.isAfter(DateTime.now());
  }

  /// Turns one reminder on or off, asking for delivery permission first
  /// when it is turned on.
  Future<void> _toggle(
    BuildContext context, {
    required bool wanted,
    required Task Function(bool on) apply,
  }) async {
    if (!wanted) {
      // Turning it off keeps the chosen lead time, so switching back on
      // restores the user's choice rather than resetting to the default.
      onChanged(apply(false));
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    final coordinator = context.read<NotificationCoordinator>();
    // Asked at the first reminder, not at launch: this is the first moment
    // the request has a reason the user can see.
    final granted = await coordinator.ensureNotificationPermission();

    onChanged(apply(true));
    if (granted) return;
    messenger.showSnackBar(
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
    final canStart = _startInFuture;
    final canEnd = _endInFuture;
    final startOn = task.reminderEnabled && canStart;
    final endOn = task.endReminderEnabled && canEnd;
    final secondary =
        AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary);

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
                    ? Icons.notifications_active_rounded
                    : Icons.notifications_none_rounded,
                size: 18,
                color: AppColors.accentText,
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                'Reminders',
                style: AppTextStyles.label.copyWith(
                  color: AppColors.accentText,
                ),
              ),
            ],
          ),
          if (task.completed) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'This task is done, so there is nothing to remind you of.',
              style: secondary,
            ),
          ],
          _ReminderRow(
            key: const Key('reminder-start'),
            switchKey: const Key('reminder-start-switch'),
            title: 'Before it starts',
            on: startOn,
            possible: canStart,
            semanticsLabel: AppStrings.reminderToggleLabel(
              taskTitle: task.title,
              enabled: startOn,
              leadMinutes: task.reminderLeadMinutes,
            ),
            unavailable: task.completed
                ? null
                : 'This task has already started, so a reminder cannot '
                    'reach you in time.',
            off: 'Off. Turn it on to be notified before this task starts, '
                'even with the app closed.',
            lead: task.reminderLeadMinutes,
            leadLabel: AppStrings.reminderLeadLabel,
            onToggle: (v) => _toggle(
              context,
              wanted: v,
              apply: (on) => task.copyWith(reminderEnabled: on),
            ),
            onLead: (m) => onChanged(task.copyWith(reminderLeadMinutes: m)),
          ),
          _ReminderRow(
            key: const Key('reminder-end'),
            switchKey: const Key('reminder-end-switch'),
            title: 'Before it ends',
            on: endOn,
            possible: canEnd,
            semanticsLabel: endOn
                ? 'End reminder on, '
                    '${AppStrings.endReminderLeadLabel(task.endReminderLeadMinutes).toLowerCase()}, '
                    'for ${task.title}'
                : 'End reminder off for ${task.title}',
            unavailable: task.completed ? null : 'This task has already ended.',
            off: 'Off. Turn it on to be told when this task is wrapping up.',
            lead: task.endReminderLeadMinutes,
            leadLabel: AppStrings.endReminderLeadLabel,
            onToggle: (v) => _toggle(
              context,
              wanted: v,
              apply: (on) => task.copyWith(endReminderEnabled: on),
            ),
            onLead: (m) => onChanged(task.copyWith(endReminderLeadMinutes: m)),
          ),
          if (startOn || endOn) ...[
            const SizedBox(height: AppSpacing.md),
            ReminderStylePicker(
              style: task.reminderStyle,
              sound: task.reminderSound,
              onChanged: (style, sound) => onChanged(
                task.copyWith(reminderStyle: style, reminderSound: sound),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// One reminder of a task's two: a switch, then its lead times when on, or
/// why it is off or unavailable.
class _ReminderRow extends StatelessWidget {
  const _ReminderRow({
    super.key,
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

  /// Why it cannot be set, or null to say nothing (a done task, said once
  /// above both rows).
  final String? unavailable;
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
            if (unavailable != null)
              Text(unavailable!, style: secondary)
            else
              const SizedBox.shrink()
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
