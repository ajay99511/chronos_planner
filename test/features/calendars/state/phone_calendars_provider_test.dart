import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:chronosky/core/logger.dart';
import 'package:chronosky/core/result.dart';
import 'package:chronosky/domain/event_alert.dart';
import 'package:chronosky/domain/reminder_style.dart';
import 'package:chronosky/features/calendars/services/calendar_background_refresh.dart';
import 'package:chronosky/features/calendars/services/calendar_event_alerts.dart';
import 'package:chronosky/features/calendars/services/device_calendars.dart';
import 'package:chronosky/features/calendars/state/phone_calendars_provider.dart';
import 'package:chronosky/features/schedule/ui/calendar_events.dart';

import '../../../helpers/fake_device_calendars.dart';
import '../../../helpers/mocks.dart';
import '../../../helpers/notice_host.dart';

class _Background implements CalendarBackgroundRefresh {
  final List<String> calls = [];

  @override
  Future<void> start() async => calls.add('start');

  @override
  Future<void> stop() async => calls.add('stop');
}

void main() {
  // Two Google accounts on one phone, one hidden calendar.
  const work = PhoneCalendar(
    id: 'w',
    name: 'Work',
    accountName: 'me@work.example',
    color: Color(0xFF3366FF),
  );
  const personal = PhoneCalendar(
    id: 'p',
    name: 'Personal',
    accountName: 'me@home.example',
  );
  const holidays = PhoneCalendar(
    id: 'h',
    name: 'Holidays',
    accountName: 'me@home.example',
    hiddenOnDevice: true,
  );
  final now = DateTime(2026, 12, 18, 8);
  PhoneCalendarEvent event(
    String id,
    String calendarId,
    DateTime start,
    DateTime end, {
    bool allDay = false,
  }) =>
      PhoneCalendarEvent(
        id: id,
        calendarId: calendarId,
        title: id,
        start: start,
        end: end,
        allDay: allDay,
      );

  late MockPreferenceRepository prefs;
  late Map<String, String> stored;
  late FakeDeviceCalendars phone;

  setUp(() {
    prefs = MockPreferenceRepository();
    stored = {};
    when(() => prefs.get(any()))
        .thenAnswer((i) async => Success(stored[i.positionalArguments[0]]));
    when(() => prefs.set(any(), any())).thenAnswer((i) async {
      stored[i.positionalArguments[0] as String] =
          i.positionalArguments[1] as String;
      return const Success(null);
    });
    phone = FakeDeviceCalendars(
      calendars: const [work, personal, holidays],
      events: [
        event(
          'standup',
          'w',
          DateTime(2026, 12, 18, 9),
          DateTime(2026, 12, 18, 9, 15),
        ),
        event(
          'dinner',
          'p',
          DateTime(2026, 12, 18, 19),
          DateTime(2026, 12, 18, 21),
        ),
        event(
          'trip',
          'p',
          DateTime(2026, 12, 18),
          DateTime(2026, 12, 20),
          allDay: true,
        ),
        event(
          'xmas',
          'h',
          DateTime(2026, 12, 25),
          DateTime(2026, 12, 26),
          allDay: true,
        ),
      ],
    );
  });

  PhoneCalendarsProvider subject() {
    final p = PhoneCalendarsProvider(
      device: phone,
      prefRepo: prefs,
      logger: const NoOpLogger(),
      clock: () => now,
    );
    addTearDown(p.dispose);
    return p;
  }

  test('is off until the user turns it on, and never prompts by itself',
      () async {
    final calendars = subject();
    await calendars.load();

    expect(calendars.enabled, isFalse);
    expect(phone.requests, 0);
    expect(calendars.on(DateTime(2026, 12, 18)), isEmpty);
  });

  test('connecting asks once, then shows every account', () async {
    final calendars = subject();
    await calendars.load();

    final access = await calendars.connect();

    expect(access, CalendarAccess.granted);
    expect(phone.requests, 1);
    expect(stored[PhoneCalendarsProvider.enabledPrefKey], 'true');
    expect(
      calendars.calendarsByAccount.keys,
      ['me@home.example', 'me@work.example'],
    );
    final today = calendars.on(DateTime(2026, 12, 18));
    expect(
      today.map((e) => e.id),
      ['trip', 'standup', 'dinner'],
      reason: 'all-day first, then by start',
    );
    expect(today[1].accountName, 'me@work.example');
    expect(today[1].color, const Color(0xFF3366FF));
  });

  test('a calendar the phone hides stays hidden until switched on', () async {
    final calendars = subject();
    await calendars.connect();

    expect(calendars.isVisible(holidays), isFalse);
    expect(calendars.on(DateTime(2026, 12, 25)), isEmpty);

    await calendars.setVisible(holidays, true);

    expect(calendars.on(DateTime(2026, 12, 25)).single.id, 'xmas');
  });

  test('switching a calendar off hides its events and is remembered', () async {
    final calendars = subject();
    await calendars.connect();

    await calendars.setVisible(work, false);

    expect(
      calendars.on(DateTime(2026, 12, 18)).map((e) => e.id),
      isNot(contains('standup')),
    );
    final again = subject();
    await again.load();
    expect(again.isVisible(work), isFalse);
    expect(again.enabled, isTrue);
  });

  test('a refusal turns nothing on', () async {
    phone.onRequest = CalendarAccess.denied;
    final calendars = subject();

    final access = await calendars.connect();

    expect(access, CalendarAccess.denied);
    expect(calendars.enabled, isFalse);
    expect(stored[PhoneCalendarsProvider.enabledPrefKey], isNull);
  });

  test('access revoked in settings shows nothing, and comes back', () async {
    final calendars = subject();
    await calendars.connect();

    phone.current = CalendarAccess.denied;
    await calendars.refresh();
    expect(calendars.on(DateTime(2026, 12, 18)), isEmpty);
    expect(calendars.enabled, isTrue, reason: 'the choice is kept');

    phone.current = CalendarAccess.granted;
    await calendars.refresh();
    expect(calendars.on(DateTime(2026, 12, 18)), isNotEmpty);
  });

  test('stopping clears the events and the choice', () async {
    final calendars = subject();
    await calendars.connect();

    await calendars.disconnect();

    expect(calendars.enabled, isFalse);
    expect(calendars.on(DateTime(2026, 12, 18)), isEmpty);
    expect(stored[PhoneCalendarsProvider.enabledPrefKey], 'false');
  });

  test('opening an event shows it, then re-reads the calendars', () async {
    final calendars = subject();
    await calendars.connect();
    phone.eventList = const [];

    await calendars.schedule.open(calendars.on(DateTime(2026, 12, 18))[1]);

    expect(phone.opened, ['standup']);
    expect(
      calendars.on(DateTime(2026, 12, 18)),
      isEmpty,
      reason: 'deleted in the calendar app while it was open',
    );
  });

  testWidgets('an event that cannot be opened says so', (tester) async {
    await pumpNoticeHost(tester);
    phone.openFails = true;
    final calendars = subject();
    await tester.runAsync(calendars.connect);

    await tester.runAsync(
      () => calendars.openEvent('standup'),
    );
    await tester.pump();

    expect(
      find.text(PhoneCalendarsProvider.openEventFailedMessage),
      findsOneWidget,
    );
  });

  testWidgets('a phone that will not open Settings says where to go',
      (tester) async {
    await pumpNoticeHost(tester);
    phone.settingsFail = true;
    final calendars = subject();

    await tester.runAsync(calendars.openSettings);
    await tester.pump();

    expect(
      find.text(PhoneCalendarsProvider.settingsUnavailableMessage),
      findsOneWidget,
    );
  });

  group('alerts', () {
    const ring10 = EventAlert(
      enabled: true,
      leadMinutes: 10,
      style: ReminderStyle.ring,
    );
    const notify5 = EventAlert(enabled: true, leadMinutes: 5);

    ScheduleCalendarEvent shown(PhoneCalendarsProvider c, String id) =>
        c.on(DateTime(2026, 12, 18)).firstWhere((e) => e.id == id);

    test('every calendar starts with no reminder', () async {
      final calendars = subject();
      await calendars.connect();

      expect(calendars.calendarAlert(work), EventAlert.off);
      expect(calendars.alerts.ready, isTrue);
      expect(calendars.alerts.alerts, isEmpty);
    });

    test("a calendar's default reaches its timed events only", () async {
      final calendars = subject();
      await calendars.connect();

      await calendars.setCalendarAlert(personal, ring10);

      expect(shown(calendars, 'dinner').alert, ring10);
      expect(shown(calendars, 'dinner').alertIsCustom, isFalse);
      expect(shown(calendars, 'standup').alert, EventAlert.off);
      expect(
        calendars.alerts.alerts.map((a) => a.eventId),
        ['dinner'],
        reason: 'the all-day trip has no start time to ring before',
      );
      expect(
        calendars.alerts.alerts.single.fireAt,
        DateTime(2026, 12, 18, 18, 50),
      );
    });

    test("an event's own alert wins, and can be handed back", () async {
      final calendars = subject();
      await calendars.connect();
      await calendars.setCalendarAlert(work, ring10);

      await calendars.setEventAlert('standup', notify5);
      expect(shown(calendars, 'standup').alert, notify5);
      expect(shown(calendars, 'standup').alertIsCustom, isTrue);

      await calendars.setEventAlert('standup', EventAlert.off);
      expect(calendars.alerts.alerts, isEmpty, reason: 'off for just this one');

      await calendars.setEventAlert('standup', null);
      expect(shown(calendars, 'standup').alert, ring10);
      expect(shown(calendars, 'standup').alertIsCustom, isFalse);
    });

    test('an end-only alert still alerts, and still wants the refresh',
        () async {
      final calendars = subject();
      await calendars.connect();

      await calendars.setCalendarAlert(
        work,
        const EventAlert(enabled: false, endEnabled: true),
      );

      final pending = calendars.alerts.alerts.single;
      expect(pending.eventId, 'standup');
      expect(pending.endFireAt, DateTime(2026, 12, 18, 9, 15));
      expect(calendars.alertsWanted, isTrue);
    });

    test('alerts are remembered', () async {
      final calendars = subject();
      await calendars.connect();
      await calendars.setCalendarAlert(work, ring10);
      await calendars.setEventAlert('dinner', notify5);

      final again = subject();
      await again.load();

      expect(again.calendarAlert(work), ring10);
      expect(shown(again, 'dinner').alert, notify5);
    });

    test('an override for a long-gone event is pruned on load', () async {
      stored[PhoneCalendarsProvider.eventAlertsPrefKey] =
          '{"old":{"alert":{"on":true,"lead":5,"style":"notify"},'
          '"day":"2026-11-01T00:00:00.000"},'
          '"dinner":{"alert":{"on":true,"lead":5,"style":"notify"},'
          '"day":"2026-12-18T00:00:00.000"}}';
      final calendars = subject();
      await calendars.load();
      await calendars.connect();
      await calendars.setEventAlert('standup', null);

      final saved = stored[PhoneCalendarsProvider.eventAlertsPrefKey]!;
      expect(saved, isNot(contains('"old"')));
      expect(saved, contains('"dinner"'));
    });

    test("a hidden calendar's events do not alert", () async {
      final calendars = subject();
      await calendars.connect();
      await calendars.setCalendarAlert(work, ring10);

      await calendars.setVisible(work, false);

      expect(calendars.alerts.alerts, isEmpty);
    });

    test('the alert stream speaks only when alerts change', () async {
      final calendars = subject();
      await calendars.connect();
      final heard = <CalendarAlerts>[];
      final sub = calendars.watchAlerts().listen(heard.add);
      addTearDown(sub.cancel);
      await pumpEventQueue();
      expect(heard, hasLength(1), reason: 'the current value on listen');

      await calendars.setVisible(holidays, false); // already hidden
      await calendars.setCalendarAlert(work, ring10);
      await pumpEventQueue();

      expect(heard, hasLength(2));
      expect(heard.last.alerts.single.eventId, 'standup');
    });

    test('stopping calendars clears the alerts', () async {
      final calendars = subject();
      await calendars.connect();
      await calendars.setCalendarAlert(work, ring10);

      await calendars.disconnect();

      expect(calendars.alerts.ready, isFalse);
    });
  });

  group('background refresh', () {
    const ring10 = EventAlert(enabled: true, style: ReminderStyle.ring);

    PhoneCalendarsProvider withBackground(_Background background) {
      final p = PhoneCalendarsProvider(
        device: phone,
        prefRepo: prefs,
        logger: const NoOpLogger(),
        clock: () => now,
        background: background,
      );
      addTearDown(p.dispose);
      return p;
    }

    test('runs only while some calendar reminder is set', () async {
      final background = _Background();
      final calendars = withBackground(background);
      await calendars.load();
      await calendars.connect();
      expect(background.calls, ['stop'], reason: 'nothing to remind of yet');

      await calendars.setCalendarAlert(work, ring10);
      expect(background.calls.last, 'start');

      await calendars.setCalendarAlert(work, EventAlert.off);
      expect(background.calls.last, 'stop');

      await calendars.setEventAlert('dinner', ring10);
      expect(background.calls.last, 'start');
      expect(background.calls, ['stop', 'start', 'stop', 'start']);
    });

    test('stops when calendars are turned off', () async {
      final background = _Background();
      final calendars = withBackground(background);
      await calendars.load();
      await calendars.connect();
      await calendars.setCalendarAlert(work, ring10);

      await calendars.disconnect();

      expect(background.calls.last, 'stop');
    });

    test('a saved reminder restarts it on launch', () async {
      stored[PhoneCalendarsProvider.enabledPrefKey] = 'true';
      stored[PhoneCalendarsProvider.calendarAlertsPrefKey] =
          '{"w":{"on":true,"lead":10,"style":"ring"}}';
      phone.current = CalendarAccess.granted;
      final background = _Background();

      await withBackground(background).load();

      expect(background.calls, ['start']);
    });
  });

  group('the week on screen', () {
    test('a week outside the usual window is read when shown', () async {
      phone.eventList = [
        event(
          'far',
          'w',
          DateTime(2027, 2, 3, 9),
          DateTime(2027, 2, 3, 10),
        ),
      ];
      final calendars = subject();
      await calendars.connect();
      expect(calendars.on(DateTime(2027, 2, 3)), isEmpty);

      calendars.showRange(DateTime(2027, 2, 1), DateTime(2027, 2, 8));
      await pumpEventQueue();

      expect(calendars.on(DateTime(2027, 2, 3)).single.id, 'far');
      expect(
        calendars.alerts.alerts,
        isEmpty,
        reason: 'alerts stay on the weeks around today',
      );
    });

    test('a week already read is not read again', () async {
      final calendars = subject();
      await calendars.connect();
      phone.lastQueried = null;

      calendars.showRange(DateTime(2026, 12, 18), DateTime(2026, 12, 25));
      await pumpEventQueue();

      expect(phone.lastQueried, isNull);
    });
  });

  group('groupEventsByDay', () {
    final from = DateTime(2026, 12, 11);
    final to = DateTime(2027, 1, 8);
    final calendars = {'p': personal};

    test('an all-day event ends the day before its end date', () {
      final byDay = groupEventsByDay(
        [
          event(
            'one',
            'p',
            DateTime(2026, 12, 18),
            DateTime(2026, 12, 19),
            allDay: true,
          ),
        ],
        calendars,
        from: from,
        to: to,
      );
      expect(byDay.keys, [DateTime(2026, 12, 18)]);
    });

    test('a timed event across midnight is on both days', () {
      final byDay = groupEventsByDay(
        [
          event(
            'late',
            'p',
            DateTime(2026, 12, 18, 23),
            DateTime(2026, 12, 19, 1),
          ),
        ],
        calendars,
        from: from,
        to: to,
      );
      expect(byDay.keys, [DateTime(2026, 12, 18), DateTime(2026, 12, 19)]);
    });

    test('an event ending at midnight is not on the next day', () {
      final byDay = groupEventsByDay(
        [
          event('eve', 'p', DateTime(2026, 12, 18, 22), DateTime(2026, 12, 19)),
        ],
        calendars,
        from: from,
        to: to,
      );
      expect(byDay.keys, [DateTime(2026, 12, 18)]);
    });

    test('an event on an unknown calendar is skipped', () {
      final byDay = groupEventsByDay(
        [
          event(
            'x',
            'gone',
            DateTime(2026, 12, 18, 9),
            DateTime(2026, 12, 18, 10),
          ),
        ],
        calendars,
        from: from,
        to: to,
      );
      expect(byDay, isEmpty);
    });
  });
}
