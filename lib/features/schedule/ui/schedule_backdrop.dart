// Schedule tab: what shows behind or instead of the week -- the loading
// spinner, the load-error view with Retry, and the ambient glow backdrop.

import 'dart:ui';

import 'package:chronosky/design_system/app_theme.dart';
import 'package:flutter/material.dart';

class ScheduleLoading extends StatelessWidget {
  const ScheduleLoading({super.key});

  @override
  Widget build(BuildContext context) => const Center(
        child: CircularProgressIndicator(color: AppColors.neonBlue),
      );
}

class ScheduleErrorView extends StatelessWidget {
  const ScheduleErrorView({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline, color: Colors.redAccent, size: 48),
          const SizedBox(height: 16),
          Text(message, style: const TextStyle(color: Colors.white70)),
          const SizedBox(height: 16),
          ElevatedButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}

/// Ambient background glows. Depends on nothing, so a const instance lets
/// Flutter skip rebuilding it entirely.
class AmbientGlowBackdrop extends StatelessWidget {
  const AmbientGlowBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned(top: -100, right: -50, child: _glow(AppColors.neonPurple)),
        Positioned(top: 100, left: -100, child: _glow(AppColors.neonBlue)),
      ],
    );
  }

  Widget _glow(Color color) => ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: 60, sigmaY: 60),
        child: Container(
          width: 300,
          height: 300,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withValues(alpha: 0.15),
          ),
        ),
      );
}
