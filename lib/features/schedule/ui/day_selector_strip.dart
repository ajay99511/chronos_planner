// Schedule tab: the strip of seven day cards across the top, with each
// day's progress and the selected day highlighted.

import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/design_system/motion.dart';
import 'package:chronosky/design_system/strings.dart';
import 'package:chronosky/features/schedule/data/day_plan_model.dart';
import 'package:flutter/material.dart';

/// Horizontal strip of day cards for the rolling window.
class DaySelectorStrip extends StatelessWidget {
  const DaySelectorStrip({
    super.key,
    required this.weekPlan,
    required this.selectedIndex,
    required this.onSelect,
  });

  final List<DayPlan> weekPlan;
  final int selectedIndex;
  final void Function(int index) onSelect;

  @override
  Widget build(BuildContext context) {
    // Derived from the text scale, not fixed at 90: the card holds a weekday,
    // a date and a progress indicator, so at 1.5 a hard 90 clipped its own
    // contents — and at 1.0 it overflowed by exactly 1px, which is how close
    // the original guess was.
    return SizedBox(
      // Scales with text, but capped: past ~112 the strip starts taking room
      // the task list needs, and on a 568-tall phone at 1.5 the chrome would
      // leave nothing below it. The card's own FittedBox absorbs the rest.
      height: AppResponsive.scaled(context, 90).clamp(90.0, 112.0),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= AppResponsive.mediumWidth;
          // 5.5 cards visible, so the strip reads as scrollable rather than
          // looking like it holds exactly as many days as there are.
          final gutter = AppResponsive.pagePadding(context) * 2;
          final narrowItemWidth =
              (constraints.maxWidth - gutter - (8 * 4)) / 5.5;
          final itemWidth =
              isWide ? 70.0 : narrowItemWidth.clamp(44.0, 70.0).toDouble();
          final lastIndex = weekPlan.length - 1;

          if (isWide) {
            return Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < weekPlan.length; i++)
                  DayCard(
                    day: weekPlan[i],
                    isSelected: i == selectedIndex,
                    width: itemWidth,
                    isLast: i == lastIndex,
                    onTap: () => onSelect(i),
                  ),
              ],
            );
          }
          return ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(
              horizontal: AppResponsive.pagePadding(context),
              vertical: 8,
            ),
            itemCount: weekPlan.length,
            itemBuilder: (context, index) => DayCard(
              day: weekPlan[index],
              isSelected: index == selectedIndex,
              width: itemWidth,
              isLast: index == lastIndex,
              onTap: () => onSelect(index),
            ),
          );
        },
      ),
    );
  }
}

class DayCard extends StatelessWidget {
  const DayCard({
    super.key,
    required this.day,
    required this.isSelected,
    required this.width,
    required this.isLast,
    required this.onTap,
  });

  final DayPlan day;
  final bool isSelected;
  final double width;
  final bool isLast;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasTasks = day.tasks.isNotEmpty;
    final completedCount = day.tasks.where((t) => t.completed).length;
    final progress = hasTasks ? completedCount / day.tasks.length : 0.0;
    final shortDate = day.dateStr.split(' ').length > 1
        ? day.dateStr.split(' ')[1]
        : day.dateStr;

    return Semantics(
      button: true,
      selected: isSelected,
      label: AppStrings.daySummary(
        dayOfWeek: day.dayOfWeek,
        dateLabel: day.dateStr,
        completed: completedCount,
        total: day.tasks.length,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          focusColor: AppColors.neonBlue.withValues(alpha: 0.15),
          child: AnimatedContainer(
            duration: context.motion(const Duration(milliseconds: 250)),
            curve: Curves.easeOutCubic,
            width: width,
            margin: EdgeInsets.only(right: isLast ? 0 : 8),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              gradient: isSelected
                  ? const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [AppColors.neonBlue, Color(0xFF6366F1)],
                    )
                  : null,
              color: isSelected ? null : AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(
                color: isSelected
                    ? Colors.white.withValues(alpha: 0.2)
                    : AppColors.glassBorder,
              ),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: AppColors.neonBlue.withValues(alpha: 0.4),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : [],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  day.dayOfWeek.substring(0, 3).toUpperCase(),
                  style: TextStyle(
                    fontSize: AppTextStyles.minFontSize,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                    color: isSelected
                        ? Colors.white.withValues(alpha: 0.9)
                        : AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                // Flexible + FittedBox so a scaled date shrinks to fit rather
                // than pushing the progress indicator out of the card.
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      shortDate,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color:
                            isSelected ? Colors.white : AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                if (isSelected && hasTasks)
                  SizedBox(
                    width: 24,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(
                        value: progress,
                        backgroundColor: Colors.black26,
                        color: Colors.white.withValues(alpha: 0.8),
                        minHeight: 3,
                      ),
                    ),
                  )
                else if (!isSelected && hasTasks)
                  Container(
                    width: 5,
                    height: 5,
                    decoration: const BoxDecoration(
                      color: AppColors.neonPurple,
                      shape: BoxShape.circle,
                    ),
                  )
                else
                  const SizedBox(height: 5),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
