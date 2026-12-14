// Schedule tab: the selected day's tasks as cards or a list, the empty-day
// state, and the TaskActions callbacks every card shares.

import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/design_system/strings.dart';
import 'package:chronosky/features/schedule/data/task_model.dart';
import 'package:chronosky/features/schedule/ui/task_card.dart';
import 'package:flutter/material.dart';

/// The five things a task card can do, grouped so [TaskListArea] does not
/// need five separate callback parameters.
@immutable
class TaskActions {
  const TaskActions({
    required this.onToggle,
    required this.onDelete,
    required this.onEdit,
    required this.onDuplicate,
    required this.onTap,
  });

  final void Function(Task task) onToggle;
  final void Function(Task task) onDelete;
  final void Function(Task task) onEdit;
  final void Function(Task task) onDuplicate;
  final void Function(Task task) onTap;
}

/// Task list for the selected day: a wrapped grid on wide card layouts, a
/// plain list otherwise, with an empty state and horizontal day swiping.
class TaskListArea extends StatelessWidget {
  const TaskListArea({
    super.key,
    required this.tasks,
    required this.dayLabel,
    required this.viewMode,
    required this.actions,
    required this.onSwipe,
  });

  final List<Task> tasks;
  final String dayLabel;
  final TaskCardViewMode viewMode;
  final TaskActions actions;

  /// Called with -1 or 1 when the user swipes to an adjacent day.
  final void Function(int delta) onSwipe;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        if (velocity.abs() < 300) return;
        onSwipe(velocity < 0 ? 1 : -1);
      },
      child: tasks.isEmpty ? EmptyDay(dayLabel: dayLabel) : _buildList(),
    );
  }

  Widget _buildList() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final pagePadding = AppResponsive.pagePadding(context);
        final padding = EdgeInsets.fromLTRB(pagePadding, 0, pagePadding, 100);
        final isWide = constraints.maxWidth >= 800;

        if (isWide && viewMode == TaskCardViewMode.card) {
          final cols = constraints.maxWidth >= 1200 ? 3 : 2;
          final cardWidth =
              (constraints.maxWidth - pagePadding * 2 - (16 * (cols - 1))) /
                  cols;
          return SingleChildScrollView(
            padding: padding,
            physics: const BouncingScrollPhysics(),
            child: Wrap(
              spacing: 16,
              // TaskCard already carries a bottom margin.
              runSpacing: 0,
              children: [
                for (final task in tasks)
                  SizedBox(
                    // One pixel narrower, so rounding cannot force an extra
                    // wrap and drop a card onto its own row.
                    width: cardWidth - 1,
                    child: _card(task),
                  ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: padding,
          physics: const BouncingScrollPhysics(),
          itemCount: tasks.length,
          itemBuilder: (context, index) => _card(tasks[index]),
        );
      },
    );
  }

  Widget _card(Task task) => TaskCard(
        task: task,
        viewMode: viewMode,
        onToggle: () => actions.onToggle(task),
        onDelete: () => actions.onDelete(task),
        onEdit: () => actions.onEdit(task),
        onDuplicate: () => actions.onDuplicate(task),
        onTap: () => actions.onTap(task),
      );
}

class EmptyDay extends StatelessWidget {
  const EmptyDay({super.key, required this.dayLabel});

  final String dayLabel;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.surface.withValues(alpha: 0.5),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.calendar_today_outlined,
              size: 48,
              color: Colors.white.withValues(alpha: 0.1),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            AppStrings.noPlansFor(dayLabel),
            style: const TextStyle(color: Colors.white60, fontSize: 16),
          ),
        ],
      ),
    );
  }
}
