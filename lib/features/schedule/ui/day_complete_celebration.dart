import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/features/schedule/data/task_model.dart';
import 'package:chronosky/features/schedule/state/schedule_state_provider.dart';
import 'package:chronosky/design_system/motion.dart';
import 'package:chronosky/features/schedule/ui/task_type_style.dart';

/// The selected day's progress, as the celebration compares it.
@immutable
class DayProgress {
  const DayProgress({
    required this.date,
    required this.done,
    required this.total,
  });

  factory DayProgress.of(ScheduleStateProvider p) {
    final day = p.selectedDay;
    return DayProgress(
      date: DateUtils.dateOnly(day.date),
      done: day.tasks.where((t) => t.completed).length,
      total: day.tasks.length,
    );
  }

  final DateTime date;
  final int done;
  final int total;

  bool get isComplete => total > 0 && done == total;

  /// Whether going from [previous] to this is the moment a day was finished.
  ///
  /// Same day only: switching to a day that is already complete is not an
  /// achievement, and neither is the first load. Deleting the last open task
  /// does count, since the user's day is now done either way.
  bool completes(DayProgress? previous) =>
      previous != null &&
      previous.date == date &&
      !previous.isComplete &&
      isComplete;

  @override
  bool operator ==(Object other) =>
      other is DayProgress &&
      other.date == date &&
      other.done == done &&
      other.total == total;

  @override
  int get hashCode => Object.hash(date, done, total);
}

/// Confetti and a "Day complete" pill when the last task of the selected day
/// is ticked off.
///
/// Watches state rather than taps, so every way of completing a task (the
/// card's circle, the detail panel, the bottom sheet) celebrates, including
/// ones added later. Sits over the schedule and ignores pointers.
///
/// With reduce motion on, the pill appears without confetti or scaling; it
/// is a live region either way, so TalkBack announces it.
class DayCompleteCelebration extends StatefulWidget {
  const DayCompleteCelebration({super.key});

  static const Duration duration = Duration(milliseconds: 2400);

  @override
  State<DayCompleteCelebration> createState() => _DayCompleteCelebrationState();
}

class _DayCompleteCelebrationState extends State<DayCompleteCelebration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: DayCompleteCelebration.duration,
  )..addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        setState(() => _showing = false);
      }
    });

  DayProgress? _previous;
  bool _showing = false;
  int _seed = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onProgress(DayProgress current) {
    final celebrate = current.completes(_previous);
    _previous = current;
    if (!celebrate) return;
    // After this frame: starting an animation and calling setState from
    // inside a build is not allowed.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _showing = true;
        _seed++;
      });
      HapticFeedback.mediumImpact();
      _controller.forward(from: 0);
    });
  }

  @override
  Widget build(BuildContext context) {
    _onProgress(
      context.select<ScheduleStateProvider, DayProgress>(
        DayProgress.of,
      ),
    );
    if (!_showing) return const SizedBox.shrink();

    final reduced = context.prefersReducedMotion;
    // The announcement sits above IgnorePointer, which drops its subtree
    // from the semantics tree: inside it, TalkBack never heard a thing.
    return Semantics(
      liveRegion: true,
      container: true,
      label: 'Day complete. Every task is done.',
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final t = _controller.value;
            // In for the first 12%, out over the last 20%.
            final opacity = t < 0.12
                ? t / 0.12
                : t > 0.8
                    ? (1 - t) / 0.2
                    : 1.0;
            final scale = reduced
                ? 1.0
                : Curves.elasticOut.transform(
                    (t / 0.3).clamp(0.0, 1.0),
                  );
            return Stack(
              fit: StackFit.expand,
              children: [
                if (!reduced)
                  CustomPaint(
                    key: const Key('confetti'),
                    painter: _ConfettiPainter(progress: t, seed: _seed),
                  ),
                Align(
                  alignment: const Alignment(0, -0.35),
                  child: Opacity(
                    opacity: opacity.clamp(0.0, 1.0),
                    child: Transform.scale(
                      scale: 0.6 + 0.4 * scale,
                      child: const _CompletePill(),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _CompletePill extends StatelessWidget {
  const _CompletePill();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(color: AppColors.health, width: 1.5),
          boxShadow: AppShadows.neonGlow(AppColors.health, intensity: 0.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🎉', style: TextStyle(fontSize: 22)),
            const SizedBox(width: 10),
            Text(
              'Day complete!',
              style: AppTextStyles.heading3.copyWith(fontSize: 18),
            ),
          ],
        ),
      ),
    );
  }
}

/// Confetti in the task-category colours, falling and fading.
///
/// Positions come from a seeded generator so a repaint mid-flight draws the
/// same pieces, and each celebration (new seed) scatters differently.
class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter({required this.progress, required this.seed});

  final double progress;
  final int seed;

  static const int _count = 70;
  static final List<Color> _palette = [
    for (final type in TaskType.values) ...[type.color, type.glowColor],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(seed);
    final paint = Paint();
    final fade = progress > 0.75 ? (1 - progress) / 0.25 : 1.0;

    for (var i = 0; i < _count; i++) {
      // Burst from a point above centre, then fall under "gravity".
      final angle = -math.pi / 2 + (random.nextDouble() - 0.5) * math.pi * 1.4;
      final speed = 0.35 + random.nextDouble() * 0.55;
      final spin = (random.nextDouble() - 0.5) * 18;
      final w = 5 + random.nextDouble() * 6;
      final h = w * (0.4 + random.nextDouble() * 0.5);
      paint.color = _palette[i % _palette.length]
          .withValues(alpha: (0.9 * fade).clamp(0.0, 1.0));

      final t = progress;
      final origin = Offset(size.width / 2, size.height * 0.32);
      final dx = math.cos(angle) * speed * size.width * 0.6 * t;
      final dy = math.sin(angle) * speed * size.height * 0.5 * t +
          0.9 * size.height * t * t;

      canvas
        ..save()
        ..translate(origin.dx + dx, origin.dy + dy)
        ..rotate(spin * t)
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: w, height: h),
            const Radius.circular(1.5),
          ),
          paint,
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) =>
      old.progress != progress || old.seed != seed;
}
