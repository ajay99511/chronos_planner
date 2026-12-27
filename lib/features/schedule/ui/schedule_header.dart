// Schedule tab: the selected day's title and the toolbar (undo, search the
// week, sort, save the day as a plan, card or list view).

import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/design_system/glass_container.dart';
import 'package:chronosky/features/schedule/state/schedule_state_provider.dart';
import 'package:chronosky/features/schedule/ui/task_card.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Selected day's title block plus the toolbar, stacking on narrow widths.
class ScheduleHeader extends StatelessWidget {
  const ScheduleHeader({
    super.key,
    required this.provider,
    required this.currentViewMode,
    required this.onToggleViewMode,
    required this.onSearch,
    required this.onAddTask,
    required this.onSaveTemplate,
  });

  final ScheduleStateProvider provider;
  final TaskCardViewMode currentViewMode;
  final VoidCallback onToggleViewMode;
  final VoidCallback onSearch;
  final VoidCallback onAddTask;
  final VoidCallback onSaveTemplate;

  /// Below this content width the title stacks over the toolbar, and the
  /// header, sized by the toolbar, sits centred on the page.
  static const double compactWidth = 520;

  /// Whether the header is in its stacked, centred layout at this width.
  static bool isCompact(BuildContext context) =>
      MediaQuery.sizeOf(context).width -
          AppResponsive.horizontalPadding(context).horizontal <
      compactWidth;

  @override
  Widget build(BuildContext context) {
    // Watched rather than selected: the toolbar reflects sortOrder and
    // canUndo as well as the day, and a title plus a button row is cheap to
    // rebuild. The expensive sections above and below use Selectors instead.
    final dayPlan = context.watch<ScheduleStateProvider>().selectedDay;
    return Padding(
      padding: AppResponsive.horizontalPadding(context),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < compactWidth;
          final titleBlock = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                dayPlan.dayOfWeek.toUpperCase(),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.4,
                  // Not neonBlue: it fails AA at this size. See accentText.
                  color: AppColors.accentText,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                dayPlan.dateStr,
                style: TextStyle(
                  fontSize: isCompact ? 24 : 28,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  letterSpacing: 0,
                ),
              ),
            ],
          );
          final toolbar = ScheduleToolbar(
            provider: provider,
            currentViewMode: currentViewMode,
            onToggleViewMode: onToggleViewMode,
            onSearch: onSearch,
            onAddTask: onAddTask,
            onSaveTemplate: onSaveTemplate,
          );

          if (isCompact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                titleBlock,
                const SizedBox(height: AppSpacing.md),
                toolbar,
              ],
            );
          }
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: titleBlock),
              const SizedBox(width: AppSpacing.md),
              toolbar,
            ],
          );
        },
      ),
    );
  }
}

class ScheduleToolbar extends StatelessWidget {
  final ScheduleStateProvider provider;
  final TaskCardViewMode currentViewMode;
  final VoidCallback onToggleViewMode;
  final VoidCallback onAddTask;
  final VoidCallback onSaveTemplate;
  final VoidCallback onSearch;

  const ScheduleToolbar({
    super.key,
    required this.provider,
    required this.currentViewMode,
    required this.onToggleViewMode,
    required this.onAddTask,
    required this.onSaveTemplate,
    required this.onSearch,
  });

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (provider.canUndo)
              ActionButton(
                icon: Icons.undo,
                color: AppColors.neonBlue,
                onTap: () {
                  provider.undo();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Action undone'),
                      duration: Duration(seconds: 2),
                    ),
                  );
                },
                tooltip: 'Undo',
              ),
            if (provider.canUndo) const SizedBox(width: 4),
            ActionButton(
              icon: Icons.search_rounded,
              color: AppColors.neonCyan,
              onTap: onSearch,
              tooltip: 'Search This Week',
            ),
            const SizedBox(width: 4),
            ActionButton(
              icon: provider.sortOrder == SortOrder.asc
                  ? Icons.arrow_upward
                  : Icons.arrow_downward,
              color: AppColors.neonCyan,
              onTap: provider.toggleSortOrder,
              tooltip: provider.sortOrder == SortOrder.asc
                  ? 'Sorted: Earliest First'
                  : 'Sorted: Latest First',
            ),
            const SizedBox(width: 4),
            ActionButton(
              icon: Icons.save_outlined,
              color: AppColors.neonPurple,
              onTap: onSaveTemplate,
              tooltip: 'Save Template',
            ),
            const SizedBox(width: 4),
            ActionButton(
              icon: currentViewMode == TaskCardViewMode.card
                  ? Icons.view_list_rounded
                  : Icons.grid_view_rounded,
              color: AppColors.neonPurple,
              onTap: onToggleViewMode,
              tooltip: currentViewMode == TaskCardViewMode.card
                  ? 'Switch to List View'
                  : 'Switch to Card View',
            ),
            const SizedBox(width: 4),
            Container(
              width: 1,
              height: 24,
              color: Colors.white10,
              margin: const EdgeInsets.symmetric(horizontal: 8),
            ),
            Tooltip(
              message: 'Add Task',
              child: TextButton.icon(
                onPressed: onAddTask,
                icon: const Icon(Icons.add, color: Colors.white, size: 18),
                label: const Text(
                  'ADD TASK',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: TextButton.styleFrom(
                  backgroundColor: AppColors.neonBlue,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ActionButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final String tooltip;

  const ActionButton({
    super.key,
    required this.icon,
    required this.color,
    required this.onTap,
    required this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onTap,
      icon: Icon(icon, size: 20, color: color),
      tooltip: tooltip,
      // The icon stays 20px, but the hit area must reach 48x48: these sit in a
      // tight toolbar row and rendered at 40x40, below the minimum target size
      // on every platform's guidelines.
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      style: IconButton.styleFrom(
        backgroundColor: color.withValues(alpha: 0.1),
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
    );
  }
}
