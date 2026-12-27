import 'package:chronosky/design_system/app_theme.dart';
import 'package:flutter/material.dart';

/// A phone's screen in logical pixels (a common 6.1" Android phone).
const Size phoneScreen = Size(393, 852);

/// A 10" tablet in landscape, in logical pixels.
const Size tabletScreen = Size(1280, 800);

/// The real app (its theme, navigator and overlays) running inside a box of
/// [size], as if that box were the device's whole display.
///
/// A nested [MaterialApp] gives the screen its own navigator, so sheets and
/// dialogs open inside the device, not over the marketing card around it.
/// The status bar is the clean "demo mode" one: 9:41, full battery, no
/// notifications.
class AppOnDevice extends StatelessWidget {
  const AppOnDevice({
    super.key,
    required this.home,
    this.size = phoneScreen,
    this.navigatorKey,
    this.statusBarHeight = 32,
    this.gestureBarHeight = 18,
  });

  final Widget home;
  final Size size;
  final GlobalKey<NavigatorState>? navigatorKey;
  final double statusBarHeight;
  final double gestureBarHeight;

  @override
  Widget build(BuildContext context) {
    final padding = EdgeInsets.only(
      top: statusBarHeight,
      bottom: gestureBarHeight,
    );
    return SizedBox.fromSize(
      size: size,
      child: ClipRect(
        child: Stack(
          children: [
            Positioned.fill(
              child: MaterialApp(
                navigatorKey: navigatorKey,
                debugShowCheckedModeBanner: false,
                // The app's theme, plus the emoji fallback Android applies
                // by itself (see loadSnapshotFonts).
                theme: AppTheme.dark.copyWith(
                  textTheme: AppTheme.dark.textTheme
                      .apply(fontFamilyFallback: const ['NotoColorEmoji']),
                ),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    size: size,
                    padding: padding,
                    viewPadding: padding,
                    viewInsets: EdgeInsets.zero,
                    textScaler: TextScaler.noScaling,
                    disableAnimations: true,
                  ),
                  child: child!,
                ),
                home: home,
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: statusBarHeight,
              child: const _StatusBar(),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: gestureBarHeight,
              child: Center(
                child: Container(
                  width: size.width < 600 ? 120 : 180,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(2),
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

class _StatusBar extends StatelessWidget {
  const _StatusBar();

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(
      fontFamily: AppTextStyles.fontFamily,
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: Colors.white,
      decoration: TextDecoration.none,
    );
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 22),
      child: Row(
        children: [
          Text('9:41', style: style),
          Spacer(),
          Icon(Icons.signal_cellular_alt, size: 16, color: Colors.white),
          SizedBox(width: 4),
          Icon(Icons.wifi, size: 16, color: Colors.white),
          SizedBox(width: 4),
          Icon(Icons.battery_full, size: 16, color: Colors.white),
          SizedBox(width: 2),
          Text('100%', style: style),
        ],
      ),
    );
  }
}

/// A modern phone's body around [child]: thin dark bezel, rounded corners,
/// a soft glow in the brand colour.
class PhoneBezel extends StatelessWidget {
  const PhoneBezel({super.key, required this.child, this.radius = 44});

  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: const Color(0xFF05070D),
        borderRadius: BorderRadius.circular(radius + 9),
        border: Border.all(color: const Color(0xFF2A3350), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: AppColors.neonBlue.withValues(alpha: 0.45),
            blurRadius: 60,
            spreadRadius: 2,
          ),
          const BoxShadow(
            color: Color(0x99000000),
            blurRadius: 24,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: child,
      ),
    );
  }
}

/// A tablet's body: the same look, proportioned for a landscape slate.
class TabletBezel extends StatelessWidget {
  const TabletBezel({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => PhoneBezel(radius: 28, child: child);
}
