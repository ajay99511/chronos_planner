import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chronosky/design_system/section_error_view.dart';

class _Broken extends StatelessWidget {
  const _Broken();

  @override
  Widget build(BuildContext context) => throw StateError('broken section');
}

void main() {
  testWidgets('one section failing leaves the rest of the screen working',
      (tester) async {
    final original = ErrorWidget.builder;
    ErrorWidget.builder = SectionErrorView.builder;
    var tapped = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              const _Broken(),
              TextButton(
                onPressed: () => tapped++,
                child: const Text('Still works'),
              ),
            ],
          ),
        ),
      ),
    );
    expect(tester.takeException(), isStateError);

    expect(find.textContaining(SectionErrorView.message), findsOneWidget);
    await tester.tap(find.text('Still works'));
    await tester.pump();
    expect(tapped, 1);
    // Restored in the body: the binding checks it before teardowns run.
    ErrorWidget.builder = original;
  });

  testWidgets('shows the cause only when given one', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: SectionErrorView(details: 'Bad state: x')),
    );
    expect(find.text('Bad state: x'), findsOneWidget);

    await tester.pumpWidget(const MaterialApp(home: SectionErrorView()));
    expect(find.text('Bad state: x'), findsNothing);
  });
}
