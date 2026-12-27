import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chronosky/app/startup_failure_app.dart';

void main() {
  testWidgets('says the data could not be opened, and offers a retry',
      (tester) async {
    var retries = 0;
    await tester.pumpWidget(
      StartupFailureApp(
        error: StateError('database is locked'),
        onRetry: () => retries++,
      ),
    );

    expect(find.text("Chronos couldn't open your data"), findsOneWidget);
    expect(find.textContaining('Nothing has been deleted'), findsOneWidget);
    await tester.tap(find.byKey(const Key('startup-retry')));
    expect(retries, 1);
  });
}
