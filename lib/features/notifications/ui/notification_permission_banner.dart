import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:chronosky/features/notifications/services/notification_coordinator.dart';
import 'package:chronosky/design_system/app_theme.dart';

/// Warns that the OS will not deliver, and offers the fix inline.
///
/// Without notification permission every scheduled alarm and reminder is
/// silently useless, so a screen that lets the user arm one must not also let
/// them believe it is set. Reporting the problem without the remedy would just
/// relocate the dead end, hence the button.
///
/// One widget rather than a copy per screen: the Tasks tab and the Schedule
/// tab show the same banner about the same permission, and two copies would
/// drift in wording the moment either is touched.
///
/// Renders nothing when delivery is permitted, so callers can place it
/// unconditionally.
class NotificationPermissionBanner extends StatelessWidget {
  const NotificationPermissionBanner({super.key, required this.message});

  /// What the user loses while permission is denied, in their terms.
  ///
  /// Passed in rather than fixed because the stakes differ by screen: an alarm
  /// that will not go off is a different sentence from a reminder that will
  /// not arrive.
  final String message;

  /// What the banner says when [message] will not fit in two lines.
  static const String shortMessage = 'Notifications are off.';

  /// [text] followed by the underlined "Allow" that names the tap.
  static TextSpan _sentence(String text) => TextSpan(
        children: [
          TextSpan(text: '$text '),
          const TextSpan(
            text: 'Allow',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              decoration: TextDecoration.underline,
              decorationColor: Colors.orangeAccent,
            ),
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final coordinator = context.watch<NotificationCoordinator>();
    if (!coordinator.notificationsBlocked) return const SizedBox.shrink();

    const orange = Colors.orangeAccent;
    final radius = BorderRadius.circular(AppRadius.md);
    final style = AppTextStyles.bodySmall.copyWith(color: orange);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppResponsive.pagePadding(context),
        0,
        AppResponsive.pagePadding(context),
        AppSpacing.sm,
      ),
      // The whole banner is the button, and "Allow" ends the sentence rather
      // than taking a column of its own: a separate button squeezed the
      // message until it was cut mid-word ("Notifications are off — dea…").
      child: Semantics(
        button: true,
        label: '$message Allow notifications.',
        excludeSemantics: true,
        // The child's own tap action is excluded with its semantics, so
        // the wrapper carries it, or a screen reader could not activate it.
        onTap: coordinator.requestNotificationPermission,
        child: Material(
          color: orange.withValues(alpha: 0.12),
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(color: orange.withValues(alpha: 0.4)),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: const Key('notification-permission-allow'),
            onTap: coordinator.requestNotificationPermission,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.notifications_off_rounded,
                    color: orange,
                    size: 18,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        // At most two lines: the Schedule and Alarms tabs
                        // have no height to spare on a 320x568 phone at
                        // large text. When the whole sentence will not fit,
                        // a short one that still says what is wrong and how
                        // to fix it, rather than one cut mid-word; a screen
                        // reader hears the whole sentence either way.
                        final scaler = MediaQuery.textScalerOf(context);
                        final full = _sentence(message);
                        final fits = !(TextPainter(
                          text: TextSpan(style: style, children: [full]),
                          textScaler: scaler,
                          textDirection: Directionality.of(context),
                          maxLines: 2,
                        )..layout(maxWidth: constraints.maxWidth))
                            .didExceedMaxLines;
                        // The banner's own orange: 7.6:1 against the
                        // composited tint, where the theme's accent
                        // measured 2.18:1.
                        return Text.rich(
                          fits ? full : _sentence(shortMessage),
                          key: const Key('notification-permission-text'),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: style,
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
