import 'package:flutter/material.dart';
import 'package:chronosky/features/schedule/ui/task_detail_cards.dart';
import 'package:chronosky/features/schedule/ui/task_type_style.dart';
import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/features/schedule/data/task_model.dart';
import 'package:chronosky/features/task_reminders/ui/reminder_control.dart';

/// Premium task detail panel widget.
///
/// Displays comprehensive task information in an elegant,
/// paragraph-style format with visual hierarchy.
///
/// Features:
/// - Full task description with formatting
/// - Visual timeline bar
/// - Metadata cards (energy, cost, priority)
/// - Quick actions (complete, edit, delete)
class TaskDetailPanel extends StatelessWidget {
  final Task task;
  final VoidCallback onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onClose;
  final bool isCompleted;

  /// The day [task] is scheduled on.
  ///
  /// The task itself only carries a clock time, so the reminder control needs
  /// the date to work out whether its moment has already passed.
  final DateTime date;

  /// Called with the task as its reminder settings should now be.
  final ValueChanged<Task> onReminderChanged;

  const TaskDetailPanel({
    super.key,
    required this.task,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
    required this.onClose,
    required this.date,
    required this.onReminderChanged,
    this.isCompleted = false,
  });

  @override
  Widget build(BuildContext context) {
    final typeColor = task.type.color;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 20,
            offset: const Offset(-4, 0),
          ),
        ],
      ),
      child: Column(
        children: [
          // Header with gradient accent
          Container(
            height: 4,
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: task.completed
                    ? [
                        Colors.grey.withValues(alpha: 0.3),
                        Colors.grey.withValues(alpha: 0.1),
                      ]
                    : [typeColor, task.type.glowColor],
              ),
            ),
          ),

          // App bar
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Task Details',
                  style: AppTextStyles.heading3.copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Row(
                  children: [
                    _IconButton(
                      icon: Icons.close_rounded,
                      onTap: onClose,
                      tooltip: 'Close',
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    _IconButton(
                      icon: isCompleted
                          ? Icons.check_circle_rounded
                          : Icons.check_circle_outline_rounded,
                      onTap: onToggle,
                      tooltip: isCompleted
                          ? 'Mark as incomplete'
                          : 'Mark as complete',
                      color: AppColors.health,
                    ),
                  ],
                ),
              ],
            ),
          ),

          const Divider(height: 1, color: Colors.white10),

          // Scrollable content
          Expanded(
            child: ListView(
              padding: EdgeInsets.all(
                AppResponsive.isCompact(context)
                    ? AppSpacing.md
                    : AppSpacing.lg,
              ),
              children: [
                // Task Title Card
                TaskTitleCard(task: task),

                const SizedBox(height: AppSpacing.lg),

                // Timeline Visualization
                TaskTimelineCard(task: task),

                const SizedBox(height: AppSpacing.lg),

                // Description Section
                if (task.description.isNotEmpty)
                  TaskDescriptionCard(task: task),

                const SizedBox(height: AppSpacing.lg),

                // Metadata Grid
                ReminderControl(
                  task: task,
                  date: date,
                  onChanged: onReminderChanged,
                ),
                const SizedBox(height: AppSpacing.lg),
                TaskMetadataGrid(task: task),

                const SizedBox(height: AppSpacing.lg),

                // Additional Info
                TaskAdditionalInfoCard(task: task),

                const SizedBox(height: AppSpacing.xl),

                // Action Buttons
                _buildActionButtons(context),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(BuildContext context) {
    return Column(
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final stack = constraints.maxWidth < 340;
            final edit = OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.accentText,
                side: BorderSide(
                  color: AppColors.neonBlue.withValues(alpha: 0.3),
                ),
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
              ),
              onPressed: onEdit,
              icon: const Icon(Icons.edit_rounded, size: 18),
              label: const Text('Edit Task'),
            );
            final delete = OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.redAccent,
                side:
                    BorderSide(color: Colors.redAccent.withValues(alpha: 0.3)),
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
              ),
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline_rounded, size: 18),
              label: const Text('Delete'),
            );
            if (stack) {
              return Column(
                children: [
                  SizedBox(width: double.infinity, child: edit),
                  const SizedBox(height: AppSpacing.sm),
                  SizedBox(width: double.infinity, child: delete),
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: edit),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: delete),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _IconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final String tooltip;
  final Color? color;

  const _IconButton({
    required this.icon,
    required this.onTap,
    required this.tooltip,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onTap,
      icon: Icon(icon, size: 20, color: color ?? AppColors.textSecondary),
      tooltip: tooltip,
      style: IconButton.styleFrom(
        backgroundColor:
            (color ?? AppColors.textSecondary).withValues(alpha: 0.1),
        padding: const EdgeInsets.all(8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
    );
  }
}
