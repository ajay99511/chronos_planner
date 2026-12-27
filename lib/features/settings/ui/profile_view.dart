import 'package:flutter/material.dart';

import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/features/analytics/ui/insights_summary_card.dart';
import 'package:chronosky/features/settings/ui/settings_sections.dart';

/// The Profile tab: how the week went, then the app's settings.
///
/// Named for where it is going rather than what it holds today. There are no
/// accounts yet; when sign-in arrives it lands at the top of this screen, and
/// the tab will not have to be renamed under users who already know it.
///
/// Insights is a summary card here rather than inline charts: roughly 500
/// lines of charts above the settings would bury them. The card opens the
/// full screen.
class ProfileView extends StatelessWidget {
  const ProfileView({super.key});

  @override
  Widget build(BuildContext context) {
    final padding = AppResponsive.pagePadding(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ListView(
        padding: EdgeInsets.fromLTRB(padding, padding, padding, AppSpacing.xl),
        children: [
          Text(
            'Profile',
            style: AppTextStyles.heading1.copyWith(
              fontSize: AppResponsive.heading1Size(context),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Your week, reminders and sample content.',
            style: AppTextStyles.subtitle,
          ),
          const SizedBox(height: AppSpacing.lg),
          const InsightsSummaryCard(),
          const SizedBox(height: AppSpacing.xl),
          Text(
            'SETTINGS',
            style: AppTextStyles.label.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.md),
          const SettingsSections(),
        ],
      ),
    );
  }
}
