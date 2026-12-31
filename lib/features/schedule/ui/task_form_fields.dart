// The add/edit task sheet's form fields: the category, priority and energy
// pickers (each option in its own colour) and the small date and time
// controls. Stateless: the sheet owns the values and passes callbacks.

import 'package:flutter/material.dart';

import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/features/schedule/data/task_model.dart';
import 'package:chronosky/features/schedule/ui/task_type_style.dart';

/// The small uppercase heading above each group of fields.
class FormSectionLabel extends StatelessWidget {
  const FormSectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: AppTextStyles.minFontSize,
        color: AppColors.textSecondary,
        fontWeight: FontWeight.bold,
      ),
    );
  }
}

/// One chip per option, each in its own colour.
///
/// The selected fill is a dark blend of the option's colour rather than the
/// colour itself, so the white label keeps AA contrast for every option.
class ColorChoiceChips<T> extends StatelessWidget {
  const ColorChoiceChips({
    super.key,
    required this.values,
    required this.selected,
    required this.onSelected,
    required this.colorOf,
    required this.labelOf,
    this.emojiOf,
  });

  final List<T> values;
  final T selected;
  final ValueChanged<T> onSelected;
  final Color Function(T) colorOf;
  final String Function(T) labelOf;
  final String Function(T)? emojiOf;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final value in values)
          ChoiceChip(
            avatar: emojiOf == null
                ? null
                : ExcludeSemantics(child: Text(emojiOf!(value))),
            label: Text(
              labelOf(value).toUpperCase(),
              style: const TextStyle(
                fontSize: AppTextStyles.minFontSize,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            selected: value == selected,
            onSelected: (_) => onSelected(value),
            showCheckmark: false,
            backgroundColor: AppColors.surface,
            selectedColor: Color.alphaBlend(
              colorOf(value).withValues(alpha: 0.4),
              AppColors.surface,
            ),
            side: BorderSide(
              color: value == selected ? colorOf(value) : Colors.white10,
            ),
          ),
      ],
    );
  }
}

/// Picks a task's category; each chip previews the category's colour.
class CategoryPicker extends StatelessWidget {
  const CategoryPicker({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final TaskType selected;
  final ValueChanged<TaskType> onSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const FormSectionLabel('CATEGORY'),
        const SizedBox(height: 8),
        ColorChoiceChips<TaskType>(
          values: TaskType.values,
          selected: selected,
          onSelected: onSelected,
          colorOf: (t) => t.color,
          labelOf: (t) => t.label,
          emojiOf: (t) => t.emoji,
        ),
      ],
    );
  }
}

class PriorityPicker extends StatelessWidget {
  const PriorityPicker({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final TaskPriority selected;
  final ValueChanged<TaskPriority> onSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const FormSectionLabel('PRIORITY'),
        const SizedBox(height: 8),
        ColorChoiceChips<TaskPriority>(
          values: TaskPriority.values,
          selected: selected,
          onSelected: onSelected,
          colorOf: (p) => p.color,
          labelOf: (p) => p.label,
        ),
      ],
    );
  }
}

/// Picks a task's energy level, with a shortcut to suggest a time slot that
/// suits it.
class EnergyPicker extends StatelessWidget {
  const EnergyPicker({
    super.key,
    required this.selected,
    required this.onSelected,
    this.onSuggestTime,
  });

  final TaskEnergyLevel selected;
  final ValueChanged<TaskEnergyLevel> onSelected;

  /// Shows a "Suggest Optimal Time" button here when set. The task form
  /// puts its suggestion beside the times instead.
  final VoidCallback? onSuggestTime;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            const FormSectionLabel('ENERGY LEVEL'),
            if (onSuggestTime != null)
              TextButton(
                onPressed: onSuggestTime,
                child: const Text(
                  'Suggest Optimal Time',
                  style: TextStyle(
                    fontSize: AppTextStyles.minFontSize,
                    color: AppColors.neonCyan,
                  ),
                ),
              ),
          ],
        ),
        ColorChoiceChips<TaskEnergyLevel>(
          values: TaskEnergyLevel.values,
          selected: selected,
          onSelected: onSelected,
          colorOf: (e) => e.color,
          labelOf: (e) => e.label,
          emojiOf: (e) => e.emoji,
        ),
      ],
    );
  }
}

class DateModeButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const DateModeButton({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // A two-way toggle: announced as a button with its selected state, and
    // at least 48dp tall (it was 39).
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.neonBlue.withValues(alpha: 0.22)
                : Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AppColors.neonBlue : Colors.white10,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? Colors.white : AppColors.textSecondary,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    color: selected ? Colors.white : AppColors.textSecondary,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class QuickDayButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const QuickDayButton({
    super.key,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.neonCyan,
        side: BorderSide(color: AppColors.neonCyan.withValues(alpha: 0.35)),
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      ),
      child: Text(label, style: const TextStyle(fontSize: 11)),
    );
  }
}

class PickerRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const PickerRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppColors.neonBlue, size: 18),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: AppTextStyles.minFontSize,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  value,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
