import 'package:chronosky/ui/screens/home_screen.dart';
import 'package:chronosky/ui/navigation/feature_tabs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/mocks.dart';
import '../helpers/populated_screen.dart';

/// Flutter's accessibility guidelines, on every primary destination.
///
/// `accessibility_test.dart` held only the Schedule tab to them, so the other
/// four tabs drifted: text at 2.2:1 contrast, a 16px unlabelled remove button.
/// Each tab is pumped populated (a task with a reminder, long purchases) and
/// at a common Android phone size, because that is what ships and what the
/// guidelines should measure.
void main() {
  setUpAll(registerCommonFallbacks);

  const phone = Size(411, 731);

  final screens = <String, Widget Function()>{
    'App shell': () => const ChronosHome(),
    for (final tab in appFeatureTabs) tab.label: () => tab.screen,
  };

  final guidelines = <String, AccessibilityGuideline>{
    'tap targets are at least 48dp': androidTapTargetGuideline,
    'text meets WCAG AA contrast': textContrastGuideline,
    'every tappable target is labelled': labeledTapTargetGuideline,
  };

  for (final screen in screens.entries) {
    group(screen.key, () {
      for (final guideline in guidelines.entries) {
        testWidgets(guideline.key, (tester) async {
          final handle = tester.ensureSemantics();
          await pumpPopulatedScreen(
            tester,
            build: screen.value,
            size: phone,
            textScale: 1.0,
          );
          await expectLater(tester, meetsGuideline(guideline.value));
          handle.dispose();
        });
      }
    });
  }
}
