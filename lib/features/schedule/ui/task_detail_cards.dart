// A task's details, one card each: title, timeline, description, energy
// and priority, and the extra fields. Shown inside TaskDetailPanel.

import 'package:flutter/material.dart';
import 'package:chronosky/features/schedule/ui/task_type_style.dart';
import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/features/schedule/data/task_model.dart';
import 'package:chronosky/domain/clock_time.dart';

/// Category, completion and the title.
class TaskTitleCard extends StatelessWidget {
  const TaskTitleCard({super.key, required this.task});

  final Task task;

  @override
  Widget build(BuildContext context) {
    final typeColor = task.type.color;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            typeColor.withValues(alpha: 0.15),
            typeColor.withValues(alpha: 0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(
          color: typeColor.withValues(alpha: 0.2),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              TaskTypeBadge(type: task.type, size: 40),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.type.longLabel,
                      style: AppTextStyles.label.copyWith(
                        color: typeColor,
                        letterSpacing: 1.2,
                      ),
                    ),
                    if (task.completed) ...[
                      const SizedBox(height: 2),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.health.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.check_circle_rounded,
                              size: 12,
                              color: AppColors.health,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Completed',
                              style: AppTextStyles.chip.copyWith(
                                color: AppColors.health,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            task.title,
            style: AppTextStyles.heading2.copyWith(
              fontSize: 22,
              decoration: task.completed ? TextDecoration.lineThrough : null,
              decorationColor: Colors.grey.withValues(alpha: 0.5),
              decorationThickness: 2,
            ),
          ),
        ],
      ),
    );
  }
}

/// Start, end and duration.
class TaskTimelineCard extends StatelessWidget {
  const TaskTimelineCard({super.key, required this.task});

  final Task task;

  @override
  Widget build(BuildContext context) {
    final typeColor = task.type.color;
    final duration = _calculateDuration();
    // A task whose stored end time is unparseable is never treated as
    // overdue. The previous version called int.parse directly here, outside
    // any guard, so a malformed value threw during build.
    final endTime = ClockTime.tryParse(task.endTime);
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final isOverdue = endTime != null &&
        todayStart
            .add(Duration(minutes: endTime.minutesSinceMidnight))
            .isBefore(now) &&
        !task.completed;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(
          color: isOverdue
              ? Colors.redAccent.withValues(alpha: 0.3)
              : Colors.white10,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.schedule_rounded,
                size: 18,
                color: isOverdue ? Colors.redAccent : AppColors.neonCyan,
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                'Timeline',
                style: AppTextStyles.label.copyWith(
                  color: isOverdue ? Colors.redAccent : AppColors.neonCyan,
                ),
              ),
              if (isOverdue) ...[
                const SizedBox(width: AppSpacing.xs),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.redAccent.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    'Overdue',
                    style: AppTextStyles.chip.copyWith(
                      color: Colors.redAccent,
                      fontSize: AppTextStyles.minFontSize,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Start Time',
                      style: AppTextStyles.bodySmall,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Icons.access_time_rounded,
                          size: 14,
                          color: typeColor,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          task.startTime,
                          style: AppTextStyles.body.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                width: 1,
                height: 40,
                color: Colors.white10,
                margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'End Time',
                      style: AppTextStyles.bodySmall,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Icons.event_available_rounded,
                          size: 14,
                          color: typeColor,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          task.endTime,
                          style: AppTextStyles.body.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: typeColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.timer_outlined,
                  size: 16,
                  color: typeColor,
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  'Duration: $duration',
                  style: AppTextStyles.body.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _calculateDuration() {
    final range = TimeRange.tryParse(task.startTime, task.endTime);
    if (range == null) return 'Unknown';
    final hours = range.duration.inHours;
    final minutes = range.duration.inMinutes % 60;

    if (hours > 0) return '${hours}h ${minutes}m';
    return '${minutes}m';
  }
}

/// The task's notes.
class TaskDescriptionCard extends StatelessWidget {
  const TaskDescriptionCard({super.key, required this.task});

  final Task task;

  @override
  Widget build(BuildContext context) {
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
              const Icon(
                Icons.notes_rounded,
                size: 18,
                color: AppColors.neonPurple,
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                'Description',
                style: AppTextStyles.label.copyWith(
                  color: AppColors.neonPurple,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            task.description,
            style: AppTextStyles.body.copyWith(
              height: 1.6,
              color: AppColors.textPrimary.withValues(alpha: 0.9),
            ),
          ),
        ],
      ),
    );
  }
}

/// Energy and priority, side by side when there is room.
class TaskMetadataGrid extends StatelessWidget {
  const TaskMetadataGrid({super.key, required this.task});

  final Task task;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Task Metadata',
          style: AppTextStyles.label.copyWith(
            color: AppColors.textSecondary,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        LayoutBuilder(
          builder: (context, constraints) {
            final stack = constraints.maxWidth < 340;
            final energy = _buildMetadataCard(
              icon: task.energyLevel.icon,
              iconColor: task.energyLevel.color,
              label: task.energyLevel.longLabel,
              sublabel: 'Required energy',
              typeColor: task.energyLevel.color,
            );
            final priority = _buildMetadataCard(
              icon: task.priority.icon,
              iconColor: task.priority.color,
              label: task.priority.longLabel,
              sublabel: 'Importance level',
              typeColor: task.priority.color,
            );
            if (stack) {
              return Column(
                children: [
                  energy,
                  const SizedBox(height: AppSpacing.md),
                  priority,
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: energy),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: priority),
              ],
            );
          },
        ),
        if (task.estimatedCost > 0) ...[
          const SizedBox(height: AppSpacing.md),
          _buildMetadataCard(
            icon: Icons.attach_money_rounded,
            iconColor: AppColors.health,
            label: '\$${task.estimatedCost.toStringAsFixed(2)}',
            sublabel: 'Estimated cost',
            typeColor: AppColors.health,
            isFullWidth: true,
          ),
        ],
      ],
    );
  }

  Widget _buildMetadataCard({
    required IconData icon,
    required Color iconColor,
    required String label,
    required String sublabel,
    required Color typeColor,
    bool isFullWidth = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            typeColor.withValues(alpha: 0.1),
            typeColor.withValues(alpha: 0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: typeColor.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: iconColor, size: 20),
          const SizedBox(height: AppSpacing.sm),
          Text(
            label,
            style: AppTextStyles.body.copyWith(
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            sublabel,
            style: AppTextStyles.bodySmall
                .copyWith(fontSize: AppTextStyles.minFontSize),
          ),
        ],
      ),
    );
  }
}

/// Cost and the remaining fields.
class TaskAdditionalInfoCard extends StatelessWidget {
  const TaskAdditionalInfoCard({super.key, required this.task});

  final Task task;

  @override
  Widget build(BuildContext context) {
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
              const Icon(
                Icons.info_outline_rounded,
                size: 18,
                color: AppColors.neonBlue,
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                'Additional Information',
                style: AppTextStyles.label.copyWith(
                  color: AppColors.accentText,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _buildInfoRow(
            icon: Icons.tag_rounded,
            label: 'Source',
            value: task.sourceTemplateId.isNotEmpty
                ? 'From Template'
                : 'Manual Entry',
            iconColor: AppColors.neonPurple,
          ),
          const SizedBox(height: AppSpacing.sm),
          _buildInfoRow(
            icon: task.completed
                ? Icons.check_circle_outline_rounded
                : Icons.radio_button_unchecked_rounded,
            label: 'Status',
            value: task.completed ? 'Completed' : 'Pending',
            iconColor: task.completed ? AppColors.health : AppColors.leisure,
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow({
    required IconData icon,
    required String label,
    required String value,
    required Color iconColor,
  }) {
    return Row(
      children: [
        Icon(icon, size: 16, color: iconColor),
        const SizedBox(width: AppSpacing.sm),
        Text(
          label,
          style: AppTextStyles.bodySmall,
        ),
        const SizedBox(width: AppSpacing.xs),
        Text(
          ':',
          style: AppTextStyles.bodySmall,
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            value,
            style: AppTextStyles.body.copyWith(
              fontWeight: FontWeight.w600,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
