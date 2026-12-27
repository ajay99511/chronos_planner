import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'package:chronosky/design_system/app_theme.dart';

/// One place for anything in the app to tell the user something went wrong,
/// as a short toast, without needing a `BuildContext` (ADR 0008 amendment).
///
/// The rule it supports: a failure stays inside the feature it happened in.
/// The feature keeps the rest of the app running and says what failed here;
/// it never throws into the app around it. Services and global handlers
/// that have no context call [error]; screens may keep using their own
/// ScaffoldMessenger as before.
///
/// Repeats are dropped: the same message within [repeatWindow] shows once,
/// so a failing stream that retries five times does not stack five toasts.
abstract final class AppNotices {
  /// Given to `MaterialApp.scaffoldMessengerKey`.
  static final GlobalKey<ScaffoldMessengerState> messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  /// How long an identical message is suppressed after it is shown.
  static const Duration repeatWindow = Duration(seconds: 6);

  /// What an unexpected error says. It cannot name the feature, so it says
  /// what matters: the rest of the app is fine.
  static const String unexpectedMessage =
      'Something went wrong there. The rest of Chronos still works.';

  static final Map<String, DateTime> _lastShown = {};

  /// Overridable clock, for tests.
  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  /// Shows [message] as an error toast. Returns whether it was shown: false
  /// when it repeats one shown moments ago, or there is no app to show it in
  /// yet (before the first frame, or in a test without the key).
  static bool error(
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final now = clock();
    final last = _lastShown[message];
    if (last != null && now.difference(last) < repeatWindow) return false;
    final messenger = messengerKey.currentState;
    if (messenger == null) return false;
    _lastShown[message] = now;
    // Never mid-frame: an error reported while building or laying out would
    // otherwise call setState during build and throw a second error about
    // the first.
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.idle ||
        phase == SchedulerPhase.postFrameCallbacks) {
      _show(messenger, message, actionLabel, onAction);
    } else {
      SchedulerBinding.instance.addPostFrameCallback(
        (_) => _show(messenger, message, actionLabel, onAction),
      );
    }
    return true;
  }

  static void _show(
    ScaffoldMessengerState messenger,
    String message,
    String? actionLabel,
    VoidCallback? onAction,
  ) {
    if (!messenger.mounted) return;
    messenger.showSnackBar(
      SnackBar(
        backgroundColor: AppColors.surfaceLight,
        content: Row(
          children: [
            const ExcludeSemantics(
              child: Icon(
                Icons.error_outline_rounded,
                color: Colors.orangeAccent,
                size: 20,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: Text(message)),
          ],
        ),
        action: actionLabel != null && onAction != null
            ? SnackBarAction(label: actionLabel, onPressed: onAction)
            : null,
        duration: const Duration(seconds: 5),
      ),
    );
  }

  /// For errors nobody caught: the global handlers call this.
  static bool unexpected() => error(unexpectedMessage);

  /// Whether an uncaught framework error should also be toasted.
  ///
  /// Not for build errors (the widget that failed already shows
  /// `SectionErrorView` in its place) nor layout ones (a debug-only overflow
  /// warning is not the user's problem). Yes for the rest — a tap handler or
  /// platform call that threw — which would otherwise fail without a trace.
  static bool shouldToast(FlutterErrorDetails details) {
    final library = details.library ?? '';
    return !details.silent &&
        library != 'widgets library' &&
        library != 'rendering library' &&
        library != 'image resource service';
  }

  @visibleForTesting
  static void reset() {
    _lastShown.clear();
    clock = DateTime.now;
  }
}
