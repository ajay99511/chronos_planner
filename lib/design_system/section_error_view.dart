import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'package:chronosky/design_system/app_theme.dart';

/// What a widget that failed to build shows instead of itself.
///
/// Installed as `ErrorWidget.builder`. Flutter already confines a build
/// error to the widget that threw — its parent, siblings and the rest of the
/// screen keep working — but the default stand-in is a red screen in debug
/// and a blank grey box in release, which reads as the whole app being
/// broken. This says, in the space that failed, that only this part did.
///
/// Built from basic widgets only, with no theme or `MediaQuery` lookups: it
/// may be built where those are missing or are what failed.
class SectionErrorView extends StatelessWidget {
  const SectionErrorView({super.key, this.details});

  /// The error text, shown in debug builds only: users get a plain sentence,
  /// developers get the cause without opening the log.
  final String? details;

  static const String message =
      "This part couldn't be shown. The rest of Chronos still works.";

  /// The `ErrorWidget.builder` to install.
  static Widget builder(FlutterErrorDetails details) => SectionErrorView(
        details: kDebugMode ? details.exceptionAsString() : null,
      );

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        margin: const EdgeInsets.all(4),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0x33FF9800),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: const Color(0x99FF9800)),
        ),
        child: Semantics(
          liveRegion: true,
          label: message,
          child: ExcludeSemantics(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '⚠️ $message',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13,
                    decoration: TextDecoration.none,
                  ),
                ),
                if (details != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      details!,
                      maxLines: 6,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
