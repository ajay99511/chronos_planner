import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/design_system/motion.dart';

/// What a list shows when there is nothing in it: an emoji on a glowing disc,
/// a title, and optionally a line saying what to do next.
///
/// One look for every empty list in the app; before this, each tab drew its
/// own, and two of them at 10% opacity, where an empty screen read as a
/// broken one. The emoji bobs a few times on arrival, then rests; under
/// reduce motion it holds still.
/// It is decorative: screen readers hear the title and message only.
class EmptyState extends StatefulWidget {
  const EmptyState({
    super.key,
    required this.emoji,
    required this.title,
    this.message,
    this.accent = AppColors.neonBlue,
  });

  final String emoji;
  final String title;
  final String? message;

  /// Tints the disc and its glow.
  final Color accent;

  @override
  State<EmptyState> createState() => _EmptyStateState();
}

class _EmptyStateState extends State<EmptyState>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bob = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.prefersReducedMotion) {
      _bob.stop();
      _bob.value = 0;
    } else if (!_bob.isAnimating && _bob.value == 0) {
      // A few bobs to draw the eye, then rest: an idle screen should not
      // move forever (and a test's pumpAndSettle would never settle).
      _bob.repeat(count: 3).whenCompleteOrCancel(() {
        if (mounted) _bob.value = 0;
      });
    }
  }

  @override
  void dispose() {
    _bob.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disc = Container(
      width: 88,
      height: 88,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            widget.accent.withValues(alpha: 0.28),
            widget.accent.withValues(alpha: 0.06),
          ],
        ),
        border: Border.all(color: widget.accent.withValues(alpha: 0.35)),
        boxShadow: AppShadows.neonGlow(widget.accent, intensity: 0.25),
      ),
      child: Text(widget.emoji, style: const TextStyle(fontSize: 38)),
    );

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: AnimatedBuilder(
              animation: _bob,
              builder: (context, child) => Transform.translate(
                offset: Offset(0, math.sin(_bob.value * 2 * math.pi) * 5),
                child: child,
              ),
              child: disc,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            widget.title,
            textAlign: TextAlign.center,
            style: AppTextStyles.heading3.copyWith(fontSize: 18),
          ),
          if (widget.message != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              widget.message!,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySmall
                  .copyWith(color: AppColors.textSecondary, height: 1.4),
            ),
          ],
        ],
      ),
    );
  }
}
