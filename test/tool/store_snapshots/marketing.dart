import 'dart:math' as math;
import 'dart:typed_data';

import 'package:chronosky/design_system/app_theme.dart';
import 'package:flutter/material.dart';

import 'device_frame.dart';

// The store-listing frame around the real app: a brand backdrop, a category
// pill, a two-line benefit headline and a subtitle above a device. Colours
// are the app's own tokens (AppColors), so the listing and the app match.

const _deep = Color(0xFF0B1022);
const _indigo = Color(0xFF1E1B4B);
const _violet = Color(0xFF2E1065);

/// Light ends of the headline accent: both read at more than 7:1 on the
/// backdrop, so the gradient never costs contrast.
const _accentA = AppColors.action; // sky
const _accentB = Color(0xFFC4B5FD); // lavender

TextStyle _inter(
  double size,
  FontWeight weight,
  Color color, {
  double spacing = 0,
  double height = 1.1,
}) =>
    TextStyle(
      fontFamily: AppTextStyles.fontFamily,
      fontSize: size,
      fontWeight: weight,
      color: color,
      letterSpacing: spacing,
      height: height,
      decoration: TextDecoration.none,
    );

/// The deep gradient, glowing orbs and a faint dial pattern behind every
/// card. [seed] shifts the orbs so neighbouring screenshots do not repeat.
class Backdrop extends StatelessWidget {
  const Backdrop({super.key, required this.child, this.seed = 0});

  final Widget child;
  final int seed;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_deep, _indigo, _violet, _deep],
          stops: [0, 0.45, 0.8, 1],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(painter: _BackdropPainter(seed)),
          child,
        ],
      ),
    );
  }
}

class _BackdropPainter extends CustomPainter {
  _BackdropPainter(this.seed);

  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.Random(seed * 7919 + 17);
    void orb(Offset c, double radius, Color color, double alpha) {
      canvas.drawCircle(
        c,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [
              color.withValues(alpha: alpha),
              color.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: c, radius: radius)),
      );
    }

    final w = size.width;
    final h = size.height;
    orb(
      Offset(w * (0.15 + r.nextDouble() * 0.2), h * 0.12),
      w * 0.7,
      AppColors.neonBlue,
      0.45,
    );
    orb(
      Offset(w * (0.7 + r.nextDouble() * 0.25), h * 0.55),
      w * 0.8,
      AppColors.neonPurple,
      0.32,
    );
    orb(
      Offset(w * (0.2 + r.nextDouble() * 0.3), h * 0.95),
      w * 0.6,
      AppColors.neonCyan,
      0.22,
    );

    // Concentric dial rings: the clock in the Chronos mark, very faint.
    final centre = Offset(w * (seed.isEven ? 0.92 : 0.08), h * 0.18);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: 0.05);
    for (var i = 1; i <= 6; i++) {
      canvas.drawCircle(centre, w * 0.09 * i, ring);
    }
    final tick = Paint()
      ..strokeWidth = 1.4
      ..color = Colors.white.withValues(alpha: 0.07);
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6;
      final inner = w * 0.5;
      final outer = w * 0.54;
      canvas.drawLine(
        centre + Offset(math.cos(a) * inner, math.sin(a) * inner),
        centre + Offset(math.cos(a) * outer, math.sin(a) * outer),
        tick,
      );
    }

    // A sparse dot grid, fading out toward the bottom.
    final dot = Paint();
    final step = w / 18;
    for (var y = step / 2; y < h; y += step) {
      for (var x = step / 2; x < w; x += step) {
        final fade = (1 - y / h) * 0.06;
        dot.color = Colors.white.withValues(alpha: fade);
        canvas.drawCircle(Offset(x, y), 0.8, dot);
      }
    }
  }

  @override
  bool shouldRepaint(_BackdropPainter old) => old.seed != seed;
}

/// "RETURNS & WARRANTIES": what the screenshot is about, in one glance.
class CategoryPill extends StatelessWidget {
  const CategoryPill(this.label, {super.key, this.icon, this.scale = 1});

  final String label;
  final IconData? icon;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: 10 * scale,
        vertical: 4.5 * scale,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: _accentB.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11 * scale, color: _accentA),
            SizedBox(width: 5 * scale),
          ],
          Text(
            label.toUpperCase(),
            style: _inter(
              9 * scale,
              FontWeight.w700,
              Colors.white,
              spacing: 1.4 * scale,
            ),
          ),
        ],
      ),
    );
  }
}

/// Two short lines: the first white, the second in the accent gradient.
class Headline extends StatelessWidget {
  const Headline(
    this.first,
    this.second, {
    super.key,
    this.size = 27,
    this.align = TextAlign.center,
  });

  final String first;
  final String second;
  final double size;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    final style = _inter(
      size,
      FontWeight.w800,
      Colors.white,
      spacing: -0.6,
      height: 1.08,
    );
    final cross = align == TextAlign.center
        ? CrossAxisAlignment.center
        : CrossAxisAlignment.start;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: cross,
      children: [
        Text(first, style: style, textAlign: align, maxLines: 1),
        ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (bounds) => const LinearGradient(
            colors: [_accentA, _accentB],
          ).createShader(bounds),
          child: Text(second, style: style, textAlign: align, maxLines: 1),
        ),
      ],
    );
  }
}

class _Subtitle extends StatelessWidget {
  const _Subtitle(
    this.text, {
    this.size = 11.5,
    this.align,
    this.maxLines = 2,
  });

  final String text;
  final double size;
  final TextAlign? align;
  final int maxLines;

  @override
  Widget build(BuildContext context) => Text(
        text,
        textAlign: align ?? TextAlign.center,
        maxLines: maxLines,
        style: _inter(
          size,
          FontWeight.w500,
          const Color(0xFFCBD5E1),
          height: 1.35,
        ),
      );
}

/// A 9:16 phone screenshot card: 360 × 640 logical, captured at 3× for
/// 1080 × 1920. The top ~22 % is copy, the rest the phone.
class PhoneCard extends StatelessWidget {
  const PhoneCard({
    super.key,
    required this.pill,
    required this.pillIcon,
    required this.first,
    required this.second,
    required this.subtitle,
    required this.device,
    this.seed = 0,
  });

  static const Size size = Size(360, 640);

  final String pill;
  final IconData pillIcon;
  final String first;
  final String second;
  final String subtitle;
  final Widget device;
  final int seed;

  @override
  Widget build(BuildContext context) {
    return SizedBox.fromSize(
      size: size,
      child: Backdrop(
        seed: seed,
        child: Column(
          children: [
            const SizedBox(height: 22),
            CategoryPill(pill, icon: pillIcon),
            const SizedBox(height: 10),
            Headline(first, second),
            const SizedBox(height: 7),
            // Two lines' room whatever the copy, so every phone in the
            // set sits at the same size and height.
            SizedBox(
              height: 32,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 30),
                child: _Subtitle(subtitle),
              ),
            ),
            const SizedBox(height: 14),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Center(
                  child: AspectRatio(
                    aspectRatio:
                        (phoneScreen.width + 18) / (phoneScreen.height + 18),
                    child: FittedBox(child: PhoneBezel(child: device)),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A 16:10 tablet card: 960 × 600 logical, captured at 2× for 1920 × 1200.
class TabletCard extends StatelessWidget {
  const TabletCard({
    super.key,
    required this.pill,
    required this.pillIcon,
    required this.first,
    required this.second,
    required this.subtitle,
    required this.device,
    required this.deviceSize,
    this.seed = 0,
  });

  static const Size size = Size(960, 600);

  final String pill;
  final IconData pillIcon;
  final String first;
  final String second;
  final String subtitle;
  final Widget device;
  final Size deviceSize;
  final int seed;

  @override
  Widget build(BuildContext context) {
    return SizedBox.fromSize(
      size: size,
      child: Backdrop(
        seed: seed,
        child: Row(
          children: [
            SizedBox(
              width: 236,
              child: Padding(
                padding: const EdgeInsets.only(left: 40, right: 4),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CategoryPill(pill, icon: pillIcon),
                    const SizedBox(height: 14),
                    _StackedHeadline(first, second),
                    const SizedBox(height: 12),
                    _Subtitle(
                      subtitle,
                      size: 13,
                      align: TextAlign.start,
                      maxLines: 3,
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 30, 30, 30),
                child: Center(
                  child: AspectRatio(
                    aspectRatio:
                        (deviceSize.width + 18) / (deviceSize.height + 18),
                    child: FittedBox(child: TabletBezel(child: device)),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The tablet card's headline: left-aligned, lines allowed to wrap.
class _StackedHeadline extends StatelessWidget {
  const _StackedHeadline(this.first, this.second);

  final String first;
  final String second;

  @override
  Widget build(BuildContext context) {
    final style =
        _inter(30, FontWeight.w800, Colors.white, spacing: -0.7, height: 1.1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(first, style: style),
        ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (bounds) => const LinearGradient(
            colors: [_accentA, _accentB],
          ).createShader(bounds),
          child: Text(second, style: style),
        ),
      ],
    );
  }
}

/// The 1024 × 500 feature graphic (512 × 250 logical, at 2×): the mark,
/// the promise, three capabilities, and two tilted screens.
class FeatureGraphic extends StatelessWidget {
  const FeatureGraphic({
    super.key,
    required this.icon,
    required this.back,
    required this.front,
  });

  static const Size size = Size(512, 250);

  /// The launcher icon's foreground, drawn on a white tile like the icon.
  final Uint8List icon;
  final Widget back;
  final Widget front;

  @override
  Widget build(BuildContext context) {
    Widget tilted(Widget device, double angle, double width) =>
        Transform.rotate(
          angle: angle,
          child: SizedBox(
            width: width,
            child: AspectRatio(
              aspectRatio: (phoneScreen.width + 18) / (phoneScreen.height + 18),
              child: FittedBox(child: PhoneBezel(child: device)),
            ),
          ),
        );

    return SizedBox.fromSize(
      size: size,
      child: Backdrop(
        seed: 3,
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned(
              left: 30,
              top: 0,
              bottom: 0,
              width: 270,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(9),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.neonBlue.withValues(alpha: 0.6),
                              blurRadius: 16,
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.all(3),
                        child: Image.memory(icon),
                      ),
                      const SizedBox(width: 9),
                      Text(
                        'Chronos',
                        style: _inter(
                          21,
                          FontWeight.w800,
                          Colors.white,
                          spacing: -0.4,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Headline(
                    'Plan your days.',
                    'Keep every receipt.',
                    size: 23,
                    align: TextAlign.start,
                  ),
                  const SizedBox(height: 14),
                  const Wrap(
                    spacing: 5,
                    runSpacing: 5,
                    children: [
                      CategoryPill(
                        'Alarms that ring',
                        icon: Icons.alarm,
                        scale: 0.92,
                      ),
                      CategoryPill(
                        'Return reminders',
                        icon: Icons.receipt_long,
                        scale: 0.92,
                      ),
                      CategoryPill(
                        'Works offline',
                        icon: Icons.lock_outline,
                        scale: 0.92,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Positioned(
              right: 88,
              top: 34,
              child: tilted(back, -0.10, 120),
            ),
            Positioned(
              right: -6,
              top: 16,
              child: tilted(front, 0.08, 128),
            ),
          ],
        ),
      ),
    );
  }
}
