import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chronosky/design_system/app_notices.dart';
import 'package:chronosky/design_system/app_theme.dart';

void main() {
  tearDown(AppNotices.reset);

  Future<void> pumpApp(WidgetTester tester, {Widget? body}) =>
      tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          scaffoldMessengerKey: AppNotices.messengerKey,
          home: Scaffold(body: body ?? const SizedBox()),
        ),
      );

  testWidgets('shows an error as a toast without a context', (tester) async {
    await pumpApp(tester);

    expect(AppNotices.error('Could not read your calendars.'), isTrue);
    await tester.pump();

    expect(find.text('Could not read your calendars.'), findsOneWidget);
  });

  testWidgets('the same message moments later is not repeated', (tester) async {
    var now = DateTime(2026, 12, 18, 9);
    AppNotices.clock = () => now;
    await pumpApp(tester);

    expect(AppNotices.error('Retrying'), isTrue);
    expect(AppNotices.error('Retrying'), isFalse);
    now = now.add(AppNotices.repeatWindow);
    expect(AppNotices.error('Retrying'), isTrue);
  });

  testWidgets('an action runs when tapped', (tester) async {
    await pumpApp(tester);
    var retried = 0;

    AppNotices.error('Failed', actionLabel: 'Retry', onAction: () => retried++);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retry'));
    await tester.pump();

    expect(retried, 1);
  });

  testWidgets('reported during a build, it waits for the frame to end',
      (tester) async {
    await pumpApp(
      tester,
      body: Builder(
        builder: (_) {
          AppNotices.unexpected();
          return const SizedBox();
        },
      ),
    );
    expect(
      tester.takeException(),
      isNull,
      reason: 'no setState-during-build on top of the original error',
    );
    await tester.pump();

    expect(find.text(AppNotices.unexpectedMessage), findsOneWidget);
  });

  test('without an app to show it in, it reports that it could not', () {
    expect(AppNotices.error('Too early'), isFalse);
  });

  test('build and layout errors are not toasted; the rest are', () {
    FlutterErrorDetails from(String library, {bool silent = false}) =>
        FlutterErrorDetails(
          exception: StateError('x'),
          library: library,
          silent: silent,
        );
    expect(AppNotices.shouldToast(from('widgets library')), isFalse);
    expect(AppNotices.shouldToast(from('rendering library')), isFalse);
    expect(AppNotices.shouldToast(from('gesture')), isTrue);
    expect(AppNotices.shouldToast(from('services library')), isTrue);
    expect(AppNotices.shouldToast(from('gesture', silent: true)), isFalse);
  });
}
