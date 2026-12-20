import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chronosky/design_system/app_notices.dart';

/// Pumps a bare app wired to [AppNotices], so a test of a service or
/// provider can check the toast the user would see when it fails.
///
/// Resets [AppNotices] when the test ends: its repeat filter is global, and
/// one test's toast must not silence the next test's.
Future<void> pumpNoticeHost(WidgetTester tester) async {
  addTearDown(AppNotices.reset);
  await tester.pumpWidget(
    MaterialApp(
      scaffoldMessengerKey: AppNotices.messengerKey,
      home: const Scaffold(body: SizedBox()),
    ),
  );
}
