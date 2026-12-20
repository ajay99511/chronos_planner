import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/features/diagnostics/services/diagnostics_log.dart';
import 'package:chronosky/features/diagnostics/ui/diagnostics_control.dart';

void main() {
  final at = DateTime.utc(2026, 12, 19, 9);

  late String? copied;
  setUp(() {
    copied = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Future<DiagnosticsLog> pump(WidgetTester tester) async {
    final log = DiagnosticsLog.inMemory();
    addTearDown(log.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: ChangeNotifierProvider.value(
            value: log,
            child: DiagnosticsControl(platform: 'android 15', clock: () => at),
          ),
        ),
      ),
    );
    return log;
  }

  testWidgets('says when nothing went wrong, and Clear is off', (tester) async {
    await pump(tester);

    expect(find.text('No problems recorded.'), findsOneWidget);
    final clear =
        tester.widget<TextButton>(find.byKey(const Key('diagnostics-clear')));
    expect(clear.onPressed, isNull);
  });

  testWidgets('counts a new problem as it happens', (tester) async {
    final log = await pump(tester);

    log.record('ERROR', 'could not save', now: at);
    await tester.pump();

    expect(find.text('1 problem recorded.'), findsOneWidget);
  });

  testWidgets('copies the report and says so', (tester) async {
    final log = await pump(tester);
    log.record('ERROR', 'could not save', now: at);
    await tester.pump();

    await tester.tap(find.byKey(const Key('diagnostics-copy')));
    await tester.pump();

    expect(copied, contains('Device: android 15'));
    expect(copied, contains('ERROR could not save'));
    expect(find.textContaining('Copied.'), findsOneWidget);
  });

  testWidgets('clear forgets them', (tester) async {
    final log = await pump(tester);
    log.record('ERROR', 'x', now: at);
    await tester.pump();

    await tester.tap(find.byKey(const Key('diagnostics-clear')));
    await tester.pump();

    expect(log.entries, isEmpty);
    expect(find.text('No problems recorded.'), findsOneWidget);
  });

  testWidgets('without a log it says so instead of failing', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: DiagnosticsControl())),
    );

    expect(find.text('Diagnostics are not available.'), findsOneWidget);
  });
}
