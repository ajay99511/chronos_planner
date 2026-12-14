import 'package:chronosky/app/home_screen.dart';
import 'package:chronosky/design_system/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/mocks.dart';
import '../helpers/populated_screen.dart';

/// The bottom bar's labels, measured from the colours it is built with.
///
/// The screenshot-based contrast guideline did not flag the selected label
/// at 2.8:1: the bar is translucent over a blur, which defeats pixel
/// sampling. So this computes WCAG contrast from the declared colours.
void main() {
  setUpAll(registerCommonFallbacks);

  double contrast(Color a, Color b) {
    final la = a.computeLuminance(), lb = b.computeLuminance();
    final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
    return (hi + 0.05) / (lo + 0.05);
  }

  testWidgets('selected and unselected tab labels meet WCAG AA',
      (tester) async {
    await pumpPopulatedScreen(
      tester,
      build: () => const ChronosHome(),
      size: const Size(411, 731),
      textScale: 1,
    );
    final bar = tester.widget<BottomNavigationBar>(
      find.byType(BottomNavigationBar),
    );
    // The bar is 80% background over the page background, so the page
    // background is what the labels sit on.
    expect(
      contrast(bar.selectedItemColor!, AppColors.background),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      contrast(bar.unselectedItemColor!, AppColors.background),
      greaterThanOrEqualTo(4.5),
    );
  });
}
