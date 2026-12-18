import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'package:chronosky/design_system/app_theme.dart';

/// Shown instead of the app when its data cannot be opened at startup.
///
/// Everything in Chronos reads the local database, so there is no partial
/// app to fall back to. What there must not be is a blank window: this says
/// what happened, that nothing was deleted, and offers to try again.
class StartupFailureApp extends StatelessWidget {
  const StartupFailureApp({
    super.key,
    required this.error,
    required this.onRetry,
  });

  final Object error;

  /// Runs startup again.
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Chronos',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      home: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const ExcludeSemantics(
                      child: Text('🗂️', style: TextStyle(fontSize: 48)),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      "Chronos couldn't open your data",
                      textAlign: TextAlign.center,
                      style: AppTextStyles.heading3,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Nothing has been deleted. Try again; if it keeps '
                      'happening, restart your device and open Chronos '
                      'again.',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.body
                          .copyWith(color: AppColors.textSecondary),
                    ),
                    if (kDebugMode) ...[
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        '$error',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.bodySmall
                            .copyWith(color: AppColors.textSecondary),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.lg),
                    FilledButton.icon(
                      key: const Key('startup-retry'),
                      onPressed: onRetry,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Try again'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
