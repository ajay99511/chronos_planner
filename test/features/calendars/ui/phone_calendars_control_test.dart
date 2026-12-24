import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chronosky/domain/reminder_style.dart';
import 'package:chronosky/domain/event_alert.dart';
import 'package:provider/provider.dart';

import 'package:chronosky/core/logger.dart';
import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/features/calendars/services/device_calendars.dart';
import 'package:chronosky/features/calendars/state/phone_calendars_provider.dart';
import 'package:chronosky/features/calendars/ui/phone_calendars_control.dart';

import '../../../helpers/fake_device_calendars.dart';

void main() {
  const work = PhoneCalendar(id: 'w', name: 'Work', accountName: 'a@x.example');
  const home =
      PhoneCalendar(id: 'h', name: 'Family', accountName: 'b@y.example');

  Future<PhoneCalendarsProvider> pump(
    WidgetTester tester,
    FakeDeviceCalendars phone,
  ) async {
    final provider = PhoneCalendarsProvider(
      device: phone,
      logger: const NoOpLogger(),
    );
    addTearDown(provider.dispose);
    await provider.load();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const Scaffold(
            body: SingleChildScrollView(child: PhoneCalendarsControl()),
          ),
        ),
      ),
    );
    return provider;
  }

  testWidgets('offers to show calendars, then lists each account',
      (tester) async {
    final phone = FakeDeviceCalendars(calendars: const [work, home]);
    await pump(tester, phone);

    await tester.tap(find.byKey(const Key('calendars-connect')));
    await tester.pumpAndSettle();

    expect(find.text('a@x.example'), findsOneWidget);
    expect(find.text('b@y.example'), findsOneWidget);
    expect(find.text('Work'), findsOneWidget);
    expect(find.text('Family'), findsOneWidget);
  });

  testWidgets('a calendar can be switched off', (tester) async {
    final phone = FakeDeviceCalendars(calendars: const [work, home]);
    final provider = await pump(tester, phone);
    await provider.connect();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('calendar-w')));
    await tester.pumpAndSettle();

    expect(provider.isVisible(work), isFalse);
    expect(provider.isVisible(home), isTrue);
  });

  testWidgets('a permanent refusal points to Settings', (tester) async {
    final phone = FakeDeviceCalendars(current: CalendarAccess.denied);
    await pump(tester, phone);

    await tester.tap(find.byKey(const Key('calendars-connect')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Turn it on in Settings'), findsOneWidget);
    await tester.tap(find.text('Settings'));
    expect(phone.settingsOpened, 1);
  });

  testWidgets('says plainly where there are no phone calendars',
      (tester) async {
    await pump(
      tester,
      FakeDeviceCalendars(current: CalendarAccess.unavailable),
    );
    expect(find.textContaining('Android and iPhone'), findsOneWidget);
    expect(find.byKey(const Key('calendars-connect')), findsNothing);
  });

  test('a calendar default reads as one line', () {
    expect(alertSummary(EventAlert.off), 'No reminder');
    expect(
      alertSummary(const EventAlert(enabled: true, leadMinutes: 10)),
      'Notifies 10 minutes before',
    );
    expect(
      alertSummary(
        const EventAlert(
          enabled: true,
          leadMinutes: 0,
          endEnabled: true,
          style: ReminderStyle.ring,
        ),
      ),
      'Rings at start and at end',
    );
    expect(
      alertSummary(
        const EventAlert(enabled: false, endEnabled: true, endLeadMinutes: 5),
      ),
      'Notifies 5 minutes before the end',
    );
  });
}
