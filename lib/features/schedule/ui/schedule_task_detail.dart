// Schedule tab: a task's details -- a side panel on wide screens
// (TaskDetailOverlay), a bottom sheet on phones (TaskDetailSheet).

import 'dart:math' as math;

import 'package:chronosky/features/schedule/data/task_model.dart';
import 'package:chronosky/features/schedule/state/schedule_state_provider.dart';
import 'package:chronosky/features/schedule/ui/task_detail_panel.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Side panel shown over the schedule on wide layouts, with a tap-to-dismiss
/// scrim behind it.
/// The task detail panel as a bottom sheet, on a compact screen.
///
/// Stateful only so the reminder switch can show its new position: the sheet
/// is pushed with one task instance and the provider's later emission does not
/// reach inside a route built from a captured value, so without local state a
/// toggle would persist and then appear to snap straight back.
class TaskDetailSheet extends StatefulWidget {
  const TaskDetailSheet({
    super.key,
    required this.task,
    required this.date,
    required this.onEdit,
  });

  final Task task;
  final DateTime date;

  /// Given the task as it currently stands, so an edit opened after a reminder
  /// change does not reinstate the old settings.
  final void Function(Task current) onEdit;

  @override
  State<TaskDetailSheet> createState() => _TaskDetailSheetState();
}

class _TaskDetailSheetState extends State<TaskDetailSheet> {
  late Task _task = widget.task;

  @override
  Widget build(BuildContext context) {
    final provider = context.read<ScheduleStateProvider>();
    return TaskDetailPanel(
      task: _task,
      isCompleted: _task.completed,
      date: widget.date,
      onReminderChanged: (updated) {
        provider.updateTask(updated.id, updated);
        setState(() => _task = updated);
      },
      onToggle: () {
        provider.updateTask(
          _task.id,
          _task.copyWith(completed: !_task.completed),
        );
        Navigator.pop(context);
      },
      onEdit: () => widget.onEdit(_task),
      onDelete: () {
        provider.deleteTask(_task.id);
        Navigator.pop(context);
      },
      onClose: () => Navigator.pop(context),
    );
  }
}

class TaskDetailOverlay extends StatelessWidget {
  const TaskDetailOverlay({
    super.key,
    required this.task,
    required this.onDismiss,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
    required this.date,
    required this.onReminderChanged,
  });

  final Task task;
  final VoidCallback onDismiss;
  final VoidCallback onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final DateTime date;
  final ValueChanged<Task> onReminderChanged;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            onTap: onDismiss,
            child: Container(color: Colors.black.withValues(alpha: 0.5)),
          ),
        ),
        Positioned(
          right: 0,
          top: 0,
          bottom: 0,
          child: SizedBox(
            width: math
                .min(420, MediaQuery.sizeOf(context).width * 0.88)
                .toDouble(),
            child: TaskDetailPanel(
              task: task,
              isCompleted: task.completed,
              onToggle: onToggle,
              onEdit: onEdit,
              onDelete: onDelete,
              onClose: onDismiss,
              date: date,
              onReminderChanged: onReminderChanged,
            ),
          ),
        ),
      ],
    );
  }
}
