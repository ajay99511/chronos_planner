import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/features/diagnostics/services/diagnostics_log.dart';

/// Copies the recent-problems report for a bug report, or clears it. The
/// settings section frames it. Nothing is sent anywhere: the user pastes
/// the report where they choose.
class DiagnosticsControl extends StatelessWidget {
  const DiagnosticsControl({super.key, this.platform, this.clock});

  /// The device line in the report. Injectable for tests.
  final String? platform;
  final DateTime Function()? clock;

  static String _thisDevice() => kIsWeb
      ? 'web'
      : '${Platform.operatingSystem} ${Platform.operatingSystemVersion}';

  Future<void> _copy(BuildContext context, DiagnosticsLog log) async {
    final messenger = ScaffoldMessenger.of(context);
    final text = log.report(
      platform: platform ?? _thisDevice(),
      now: (clock ?? DateTime.now)(),
    );
    try {
      await Clipboard.setData(ClipboardData(text: text));
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Copied. Paste it into your message when you report a problem.',
          ),
        ),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text("Couldn't copy. Please try again.")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final log = context.watch<DiagnosticsLog?>();
    final secondary =
        AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary);
    if (log == null) {
      return Text('Diagnostics are not available.', style: secondary);
    }
    final count = log.problemCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          count == 0
              ? 'No problems recorded.'
              : count == 1
                  ? '1 problem recorded.'
                  : '$count problems recorded.',
          key: const Key('diagnostics-count'),
          style: secondary,
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            OutlinedButton.icon(
              key: const Key('diagnostics-copy'),
              onPressed: () => _copy(context, log),
              icon: const Icon(Icons.copy_rounded, size: 18),
              label: const Text('Copy diagnostics'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.accentText,
                side: BorderSide(
                  color: AppColors.neonBlue.withValues(alpha: 0.4),
                ),
              ),
            ),
            TextButton(
              key: const Key('diagnostics-clear'),
              onPressed: count == 0 ? null : log.clear,
              // The theme's indigo is too dim as text on this card.
              style: TextButton.styleFrom(
                foregroundColor: AppColors.accentText,
              ),
              child: const Text('Clear'),
            ),
          ],
        ),
      ],
    );
  }
}
