import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/features/analytics/state/analytics_provider.dart';
import 'package:chronosky/features/analytics/ui/insights_screen.dart';
import 'package:chronosky/design_system/glass_container.dart';

/// This week at a glance, and the way into the full Insights screen.
///
/// Insights used to be a primary tab. It moved under Profile to make room for
/// Returns, and this card is what keeps it one tap away rather than buried:
/// the three numbers people actually glance at, with the charts behind it.
///
/// Reads the same [AnalyticsProvider] as the full screen, so the summary and
/// the detail can never disagree.
class InsightsSummaryCard extends StatelessWidget {
  const InsightsSummaryCard({super.key});

  @override
  Widget build(BuildContext context) {
    final analytics = context.watch<AnalyticsProvider>();
    final efficiency = '${analytics.efficiency.toStringAsFixed(0)}%';
    final focus = '${analytics.totalFocusHours.toStringAsFixed(1)}h';
    final peak = analytics.peakHourLabel;

    return Semantics(
      button: true,
      label: 'Weekly insights: $efficiency efficiency, $focus of focus, '
          'peak hour $peak. Open insights.',
      excludeSemantics: true,
      // The child's own tap action is excluded with its semantics, so
      // the wrapper carries it, or a screen reader could not activate it.
      onTap: () => Navigator.of(context).push(InsightsScreen.route()),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          // InkWell rather than GlassContainer.onTap: it is focusable and
          // activates from the keyboard, which a bare GestureDetector is not.
          borderRadius: BorderRadius.circular(AppRadius.xl),
          onTap: () => Navigator.of(context).push(InsightsScreen.route()),
          child: GlassContainer(
            padding: const EdgeInsets.all(AppSpacing.lg),
            borderGradientColors: AppColors.gradientBlue,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.pie_chart_outline,
                      size: 18,
                      color: AppColors.neonBlue,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'THIS WEEK',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.label
                            .copyWith(color: AppColors.accentText),
                      ),
                    ),
                    Text(
                      'Insights',
                      style: AppTextStyles.bodySmall
                          .copyWith(color: AppColors.accentText),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: AppColors.accentText,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: _Stat(value: efficiency, label: 'Efficiency'),
                    ),
                    Expanded(child: _Stat(value: focus, label: 'Focus')),
                    Expanded(child: _Stat(value: peak, label: 'Peak hour')),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // FittedBox: three stats share a 320px row, and at text scale 1.5 a
        // value like "12.5h" would otherwise clip.
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            maxLines: 1,
            style: AppTextStyles.heading2.copyWith(
              fontSize: AppResponsive.heading2Size(context),
            ),
          ),
        ),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.bodySmall.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}
