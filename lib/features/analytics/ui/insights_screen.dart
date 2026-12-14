import 'package:flutter/material.dart';

import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/features/analytics/ui/analytics_view.dart';

/// The full Insights screen, opened from the Profile tab.
///
/// [AnalyticsView] was written as a tab body: it has no [Scaffold] of its own
/// and relies on the shell's. Pushed as a route on its own it would have no
/// back affordance on desktop (no system back button) and no Material
/// background behind its translucent cards. This supplies both, and nothing
/// else — the view itself is unchanged, so Insights behaves exactly as it did
/// when it was a tab.
class InsightsScreen extends StatelessWidget {
  const InsightsScreen({super.key});

  /// The route that opens this screen, so callers do not each build their own.
  static Route<void> route() => MaterialPageRoute<void>(
        settings: const RouteSettings(name: 'insights'),
        builder: (_) => const InsightsScreen(),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        // The view's own heading names the screen; repeating it here would
        // stack two titles on a phone.
        leading: const BackButton(),
      ),
      body: const SafeArea(top: false, child: AnalyticsView()),
    );
  }
}
