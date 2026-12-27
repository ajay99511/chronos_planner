import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chronosky/app/background_refresh.dart';
import 'package:chronosky/core/logger.dart';
import 'package:chronosky/domain/reminder_sound.dart';
import 'package:chronosky/features/calendars/services/device_calendars.dart';
import 'package:chronosky/features/calendars/state/phone_calendars_provider.dart';
import 'package:chronosky/features/notifications/services/alarm_ringer.dart';
import 'package:chronosky/features/notifications/services/scheduled_notification.dart';
import 'package:chronosky/features/notifications/services/scheduled_notifier.dart';
import 'package:chronosky/features/schedule/data/local_schedule_repository.dart';
import 'package:chronosky/persistence/local/app_database.dart';
import 'package:chronosky/persistence/local_preference_repository.dart';

import '../helpers/fake_device_calendars.dart';
import '../helpers/mocks.dart';

class _Notifier implements ScheduledNotifier {
  List<ScheduledNotification>? synced;

  @override
  Future<void> initialise() async {}
  @override
  Future<bool> hasPermission() async => true;
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<void> previewReminderSound({
    required ReminderSound reminderSound,
  }) async {}
  @override
  Future<void> cancelAll() async {}

  @override
  Future<void> sync(
    List<ScheduledNotification> items, {
    ReminderSound reminderSound = ReminderSound.fallback,
  }) async =>
      synced = items;
}

/// The job WorkManager runs while Chronos is closed, end to end over a real
/// database: it must re-arm the calendar alerts *and* everything else,
/// because its sync replaces the whole OS schedule.
void main() {
  late AppDatabase db;
  late _Notifier notifier;
  final now = DateTime.now();
  final tomorrow = DateTime(now.year, now.month, now.day + 1);

  setUp(() {
    db = AppDatabase.forTesting(DatabaseConnection(NativeDatabase.memory()));
    notifier = _Notifier();
  });
  tearDown(() => db.close());

  FakeDeviceCalendars phone() => FakeDeviceCalendars(
        current: CalendarAccess.granted,
        calendars: const [PhoneCalendar(id: 'w', name: 'Work')],
        events: [
          PhoneCalendarEvent(
            id: 'standup',
            calendarId: 'w',
            title: 'Standup',
            start: tomorrow.add(const Duration(hours: 9)),
            end: tomorrow.add(const Duration(hours: 10)),
            allDay: false,
          ),
        ],
      );

  Future<void> prefs(Map<String, String> values) async {
    final repo = LocalPreferenceRepository(db.preferenceDao);
    for (final MapEntry(:key, :value) in values.entries) {
      await repo.set(key, value);
    }
  }

  Future<bool> run() => runBackgroundRefresh(
        database: db,
        device: phone(),
        notifier: notifier,
        ringer: const NoOpAlarmRinger(),
        logger: const NoOpLogger(),
        timeout: const Duration(seconds: 5),
      );

  test('re-arms calendar alerts together with the rest of the schedule',
      () async {
    await prefs({
      PhoneCalendarsProvider.enabledPrefKey: 'true',
      PhoneCalendarsProvider.calendarAlertsPrefKey:
          '{"w":{"on":true,"lead":10,"style":"notify"}}',
    });
    await LocalScheduleRepository(db.dayPlanDao, db.taskDao).addTaskToDate(
      tomorrow,
      taskFixture(
        id: 'deep',
        startTime: '14:00',
        endTime: '15:00',
        reminderEnabled: true,
      ),
    );

    expect(await run(), isTrue);

    final synced = notifier.synced!;
    expect(
      synced.map((n) => (n.kind, n.ownerId)),
      unorderedEquals([
        (ScheduledNotificationKind.calendarEvent, 'standup'),
        (ScheduledNotificationKind.reminder, 'deep'),
      ]),
    );
    final standup = synced
        .firstWhere((n) => n.kind == ScheduledNotificationKind.calendarEvent);
    expect(standup.fireAt, tomorrow.add(const Duration(hours: 8, minutes: 50)));
  });

  test('does nothing when no calendar reminder is set', () async {
    await prefs({PhoneCalendarsProvider.enabledPrefKey: 'true'});

    expect(await run(), isTrue);
    expect(notifier.synced, isNull, reason: 'the schedule is left alone');
  });

  test('does nothing when calendars are off', () async {
    expect(await run(), isTrue);
    expect(notifier.synced, isNull);
  });
}
