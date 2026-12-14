import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/design_system/empty_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(WidgetTester tester, {bool reduceMotion = false}) =>
      tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(disableAnimations: reduceMotion),
              child: const Scaffold(
                body: EmptyState(
                  emoji: '🌤️',
                  title: 'No plans for Monday',
                  message: 'Add a task with +.',
                ),
              ),
            ),
          ),
        ),
      );

  testWidgets('settles: the bob plays a few times, then rests', (tester) async {
    await pump(tester);
    // pumpAndSettle throws if anything is still animating after its
    // timeout, so returning at all is the assertion.
    await tester.pumpAndSettle();
    expect(find.text('No plans for Monday'), findsOneWidget);
  });

  testWidgets('screen readers hear the words, not the emoji', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('🌤️'), findsNothing);
    expect(find.bySemanticsLabel('No plans for Monday'), findsOneWidget);
    expect(find.bySemanticsLabel('Add a task with +.'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('holds still under reduce motion', (tester) async {
    await pump(tester, reduceMotion: true);
    await tester.pump(const Duration(milliseconds: 650));
    final offsets = tester
        .widgetList<Transform>(
          find.descendant(
            of: find.byType(EmptyState),
            matching: find.byType(Transform),
          ),
        )
        .map((t) => t.transform.getTranslation().y);
    expect(offsets, everyElement(0.0));
  });
}
