import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/features/schedule/data/task_model.dart';
import 'package:chronosky/features/schedule/ui/task_type_style.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

/// Every accent the app tints a chip or pill with.
final _accents = <String, Color>{
  'neonBlue': AppColors.neonBlue,
  'neonPurple': AppColors.neonPurple,
  'neonCyan': AppColors.neonCyan,
  for (final t in TaskType.values) 'type ${t.name}': t.color,
  for (final e in TaskEnergyLevel.values) 'energy ${e.name}': e.color,
  for (final p in TaskPriority.values) 'priority ${p.name}': p.color,
};

void main() {
  test('readable() clears AA on surface for every accent', () {
    for (final MapEntry(:key, :value) in _accents.entries) {
      expect(
        _contrast(AppColors.readable(value), AppColors.surface),
        greaterThanOrEqualTo(4.5),
        reason: key,
      );
    }
  });

  test('a pill label clears AA on its real, doubly tinted fill', () {
    // The card is surface with a 12% wash of the task's category; the pill
    // adds a 12% tint of its own colour. That is lighter than plain
    // surface, so it is the background that has to pass.
    for (final type in TaskType.values) {
      final card = Color.alphaBlend(
        type.color.withValues(alpha: 0.12),
        AppColors.surface,
      );
      for (final MapEntry(:key, :value) in _accents.entries) {
        final pill = Color.alphaBlend(value.withValues(alpha: 0.12), card);
        expect(
          _contrast(AppColors.readable(value, on: pill), pill),
          greaterThanOrEqualTo(4.5),
          reason: '$key pill on a ${type.name} card',
        );
      }
    }
  });

  test('readable() leaves a colour that already passes unchanged', () {
    expect(AppColors.readable(AppColors.neonCyan), AppColors.neonCyan);
  });
}
