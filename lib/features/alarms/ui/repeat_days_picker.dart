import 'package:flutter/material.dart';

import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/domain/repeat_days.dart';

/// Picks the weekdays an alarm repeats on: one toggle per day, Monday first,
/// plus the three sets people actually use. No days means "once".
class RepeatDaysPicker extends StatelessWidget {
  const RepeatDaysPicker({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final RepeatDays value;
  final ValueChanged<RepeatDays> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Seven circles must fit a 320px screen at a large text scale, so
        // each takes the smaller of its scaled size and an even share.
        LayoutBuilder(
          builder: (context, constraints) {
            const gap = 4.0;
            final share = (constraints.maxWidth - gap * 6) / 7;
            final wanted = AppResponsive.scaled(context, 36);
            final size = wanted < share ? wanted : share;
            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var day = DateTime.monday; day <= DateTime.sunday; day++)
                  _DayToggle(
                    key: Key('repeat-day-$day'),
                    letter: RepeatDays.initials[day - 1],
                    name: RepeatDays.shortNames[day - 1],
                    size: size,
                    selected: value.includes(day),
                    onTap: () => onChanged(value.toggled(day)),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            for (final preset in const [
              RepeatDays.never,
              RepeatDays.weekdays,
              RepeatDays.weekend,
              RepeatDays.everyDay,
            ])
              ChoiceChip(
                label: Text(
                  preset.label,
                  style: const TextStyle(fontSize: 12),
                ),
                selected: value == preset,
                onSelected: (_) => onChanged(preset),
              ),
          ],
        ),
      ],
    );
  }
}

class _DayToggle extends StatelessWidget {
  const _DayToggle({
    super.key,
    required this.letter,
    required this.name,
    required this.size,
    required this.selected,
    required this.onTap,
  });

  final String letter;
  final String name;
  final double size;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      toggled: selected,
      label: 'Repeat on $name',
      excludeSemantics: true,
      // The child's own tap action is excluded with its semantics, so
      // the wrapper carries it, or a screen reader could not activate it.
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: selected ? AppColors.neonBlue : Colors.transparent,
            border: Border.all(
              color: selected ? AppColors.neonBlue : AppColors.textTertiary,
            ),
          ),
          child: FittedBox(
            child: Text(
              letter,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: selected ? Colors.white : Colors.white70,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
