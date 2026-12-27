import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/design_system/discard_guard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// A page under a guard whose dirtiness the test controls.
  Future<ValueNotifier<bool>> pumpGuarded(WidgetTester tester) async {
    final dirty = ValueNotifier(false);
    addTearDown(dirty.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => DiscardGuard(
                  changes: dirty,
                  isDirty: () => dirty.value,
                  child: const Scaffold(body: Text('form')),
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return dirty;
  }

  testWidgets('back with nothing changed leaves without asking',
      (tester) async {
    await pumpGuarded(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('discard-dialog')), findsNothing);
    expect(find.text('form'), findsNothing);
  });

  testWidgets('back with changes asks; dismissing the question keeps them',
      (tester) async {
    final dirty = await pumpGuarded(tester);
    dirty.value = true;
    await tester.pump();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('discard-dialog')), findsOneWidget);

    // A tap outside the dialog is not a decision to discard.
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('discard-dialog')), findsNothing);
    expect(find.text('form'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('discard-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('form'), findsNothing);
  });

  testWidgets('the question meets the contrast and tap-target guidelines',
      (tester) async {
    final dirty = await pumpGuarded(tester);
    dirty.value = true;
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    final handle = tester.ensureSemantics();
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    handle.dispose();
  });
}
