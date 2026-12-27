import 'package:flutter/material.dart';

import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/features/schedule/data/task_model.dart';

/// How a task category looks, everywhere it appears.
///
/// The card, the detail panel, the category picker and Insights each had
/// their own switch from [TaskType] to a colour (and two to an icon and a
/// label), so restyling a category meant finding all of them. This is the
/// one place; a new [TaskType] fails to compile here until it is styled.
extension TaskTypeStyle on TaskType {
  /// The category's base colour: strips, chart segments, borders.
  Color get color => switch (this) {
        TaskType.work => AppColors.work,
        TaskType.personal => AppColors.personal,
        TaskType.health => AppColors.health,
        TaskType.leisure => AppColors.leisure,
      };

  /// The far end of the category's gradient.
  Color get glowColor => switch (this) {
        TaskType.work => AppColors.workGlow,
        TaskType.personal => AppColors.personalGlow,
        TaskType.health => AppColors.healthGlow,
        TaskType.leisure => AppColors.leisureGlow,
      };

  /// Base to glow, top-left to bottom-right.
  LinearGradient get gradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [color, glowColor],
      );

  /// Shown beside the category's name. Decorative: wrap it in
  /// [ExcludeSemantics], since the label already says what it means.
  String get emoji => switch (this) {
        TaskType.work => '💼',
        TaskType.personal => '🏡',
        TaskType.health => '💪',
        TaskType.leisure => '🌴',
      };

  IconData get icon => switch (this) {
        TaskType.work => Icons.work_outline_rounded,
        TaskType.personal => Icons.home_outlined,
        TaskType.health => Icons.favorite_outline_rounded,
        TaskType.leisure => Icons.coffee_outlined,
      };

  /// Short name, for chips and pickers.
  String get label => switch (this) {
        TaskType.work => 'Work',
        TaskType.personal => 'Personal',
        TaskType.health => 'Health',
        TaskType.leisure => 'Leisure',
      };

  /// Full name, where there is room (the detail panel).
  String get longLabel => switch (this) {
        TaskType.work => 'Work',
        TaskType.personal => 'Personal',
        TaskType.health => 'Health & Wellness',
        TaskType.leisure => 'Leisure & Recreation',
      };
}

/// A category's emoji on a soft disc of its gradient: the card's badge.
class TaskTypeBadge extends StatelessWidget {
  const TaskTypeBadge({super.key, required this.type, this.size = 28});

  final TaskType type;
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
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              type.color.withValues(alpha: 0.35),
              type.glowColor.withValues(alpha: 0.2),
            ],
          ),
          border: Border.all(color: type.color.withValues(alpha: 0.5)),
        ),
        child: Text(type.emoji, style: TextStyle(fontSize: size * 0.5)),
      ),
    );
  }
}

/// How an energy level looks, on the card, the panel and the picker.
extension TaskEnergyStyle on TaskEnergyLevel {
  Color get color => switch (this) {
        TaskEnergyLevel.low => AppColors.health,
        TaskEnergyLevel.medium => AppColors.leisure,
        TaskEnergyLevel.high => AppColors.neonPurple,
      };

  IconData get icon => switch (this) {
        TaskEnergyLevel.low => Icons.battery_charging_full_rounded,
        TaskEnergyLevel.medium => Icons.bolt_rounded,
        TaskEnergyLevel.high => Icons.flash_on_rounded,
      };

  /// Decorative, like [TaskTypeStyle.emoji].
  String get emoji => switch (this) {
        TaskEnergyLevel.low => '🔋',
        TaskEnergyLevel.medium => '⚡',
        TaskEnergyLevel.high => '🔥',
      };

  String get label => switch (this) {
        TaskEnergyLevel.low => 'Low',
        TaskEnergyLevel.medium => 'Medium',
        TaskEnergyLevel.high => 'High',
      };

  String get longLabel => '$label Energy';
}

/// How a priority looks, on the panel and the picker.
extension TaskPriorityStyle on TaskPriority {
  Color get color => switch (this) {
        TaskPriority.low => AppColors.health,
        TaskPriority.medium => AppColors.leisure,
        TaskPriority.high => Colors.redAccent,
      };

  IconData get icon => switch (this) {
        TaskPriority.low => Icons.keyboard_arrow_down_rounded,
        TaskPriority.medium => Icons.remove_rounded,
        TaskPriority.high => Icons.keyboard_arrow_up_rounded,
      };

  String get label => switch (this) {
        TaskPriority.low => 'Low',
        TaskPriority.medium => 'Medium',
        TaskPriority.high => 'High',
      };

  String get longLabel => '$label Priority';
}
