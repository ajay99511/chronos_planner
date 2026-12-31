import 'package:flutter/material.dart';

import 'package:chronosky/design_system/app_theme.dart';

// One-tap choices shared by every form: the receipt entry (dates, windows,
// warranties) and the task form (durations).

/// A selected choice chip: indigo with white text (6.3:1), a tick and a
/// border. The theme's purple measured 3.96:1 with white text, under the
/// WCAG AA 4.5:1 for text.
ChoiceChip choiceChip({
  Key? key,
  required String label,
  required bool selected,
  required ValueChanged<bool> onSelected,
  Widget? avatar,
  String? tooltip,
}) =>
    ChoiceChip(
      key: key,
      label: Text(label),
      avatar: selected ? null : avatar,
      selected: selected,
      showCheckmark: true,
      tooltip: tooltip,
      onSelected: onSelected,
      selectedColor: AppColors.neonBlue,
      checkmarkColor: Colors.white,
      labelStyle: AppTextStyles.body.copyWith(
        color: selected ? Colors.white : AppColors.textPrimary,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
      ),
      side: BorderSide(
        color: selected ? AppColors.neonBlue : AppColors.surfaceLight,
      ),
    );

/// A row of mutually exclusive one-tap choices.
///
/// Chips, not a dropdown: every option is visible at once and one tap
/// chooses it. The chosen chip has a tick as well as its colour, so the
/// choice never depends on colour alone, and a screen reader announces it
/// as selected.
class ChoiceRow<T> extends StatelessWidget {
  const ChoiceRow({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final List<Choice<T>> options;

  /// Whether [value] is the current choice.
  final bool Function(T value) selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        for (final option in options)
          choiceChip(
            key: option.key,
            label: option.label,
            avatar: option.icon == null ? null : Icon(option.icon, size: 18),
            selected: selected(option.value),
            tooltip: option.tooltip,
            onSelected: (_) => onSelected(option.value),
          ),
      ],
    );
  }
}

/// One option in a [ChoiceRow].
class Choice<T> {
  const Choice(this.label, this.value, {this.key, this.icon, this.tooltip});

  final String label;
  final T value;
  final Key? key;
  final IconData? icon;
  final String? tooltip;
}
