import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:chronosky/core/result.dart';
import 'package:chronosky/features/notifications/services/alarm_ringer.dart';
import 'package:chronosky/core/logger.dart';
import 'package:chronosky/design_system/app_notices.dart';
import 'package:chronosky/features/notifications/services/notification_coordinator.dart';
import 'package:chronosky/features/notifications/services/notification_source.dart';
import 'package:chronosky/features/task_reminders/services/task_reminders.dart';
import 'package:chronosky/features/notifications/services/scheduled_notification.dart';
import 'package:chronosky/features/notifications/services/scheduled_notifier.dart';
import 'package:chronosky/domain/reminder_sound.dart';
import 'package:chronosky/domain/reminder_tone.dart';
import 'package:chronosky/features/schedule/data/day_plan_model.dart';
import 'package:chronosky/features/workspace/data/todo_item_model.dart';
import 'package:chronosky/domain/reminder_style.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';

/// Records what was handed to the OS scheduler.
class _FakeNotifier implements ScheduledNotifier {
  int syncCount = 0;
  OrphanCheck? lastOrphanCheck;
  int cancelAllCount = 0;
  int requestCount = 0;
  List<ScheduledNotification> lastSynced = const [];
  bool permitted = true;

  /// Whether the simulated user accepts the prompt.
  bool grantOnRequest = true;

  @override
  Future<void> initialise() async {}

  @override
  Future<bool> hasPermission() async => permitted;

  @override
  Future<bool> requestPermission() async {
    requestCount++;
    permitted = grantOnRequest;
    return grantOnRequest;
  }

  ReminderTone? lastTone;
  ReminderSound? lastSound;

  @override
  Future<void> sync(
    List<ScheduledNotification> items, {
    ReminderSound reminderSound = ReminderSound.fallback,
  }) async {
    syncCount++;
    lastSynced = items;
    lastTone = reminderSound.tone;
    lastSound = reminderSound;
  }

  List<ReminderTone> previewed = [];

  @override
  Future<void> previewReminderSound({
    required ReminderSound reminderSound,
  }) async =>
      previewed.add(reminderSound.tone!);

  @override
  Future<void> cancelAll() async => cancelAllCount++;
}

/// Records what was handed to the alarm ringer.
class _FakeRinger implements AlarmRinger {
  _FakeRinger({this.isSupported = true});

  @override
  final bool isSupported;
  List<ScheduledNotification> lastSynced = const [];
  int syncCount = 0;
  OrphanCheck? lastOrphanCheck;

  @override
  Future<void> initialise() async {}

  @override
  Future<void> sync(
    List<ScheduledNotification> items, {
    OrphanCheck? isOrphaned,
  }) async {
    syncCount++;
    lastSynced = items;
    lastOrphanCheck = isOrphaned;
  }

  @override
  Stream<List<RingingAlarm>> get ringing => const Stream.empty();

  @override
  Future<void> stop(int id) async {}

  @override
  Future<void> snooze(RingingAlarm alarm, Duration delay) async {}
}

/// An OS scheduler that is unavailable, as on a platform without support.
class _FailingNotifier implements ScheduledNotifier {
  @override
  Future<void> initialise() async => throw Exception('no platform');

  @override
  Future<bool> hasPermission() async => throw Exception('no platform');

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<void> sync(
    List<ScheduledNotification> items, {
    ReminderSound reminderSound = ReminderSound.fallback,
  }) async =>
      throw Exception('no platform');

  @override
  Future<void> previewReminderSound({
    required ReminderSound reminderSound,
  }) async {}

  @override
  Future<void> cancelAll() async {}
}

void main() {
  late MockTodoRepository todoRepo;
  late MockScheduleRepository scheduleRepo;
  late StreamController<List<TodoItem>> alarmStream;
  late StreamController<List<DayPlan>> scheduleStream;
  late _FakeNotifier notifier;

  setUpAll(registerCommonFallbacks);

  setUp(() {
    todoRepo = MockTodoRepository();
    scheduleRepo = MockScheduleRepository();
    notifier = _FakeNotifier();
    // Broadcast so a retry can resubscribe, matching drift's watch().
    alarmStream = StreamController<List<TodoItem>>.broadcast();
    scheduleStream = StreamController<List<DayPlan>>.broadcast();
    when(() => todoRepo.watchByType(TodoItemType.alarm))
        .thenAnswer((_) => alarmStream.stream);
    when(() => scheduleRepo.watchUpcomingDays(any()))
        .thenAnswer((_) => scheduleStream.stream);
  });

  tearDown(() {
    alarmStream.close();
    scheduleStream.close();
  });

  NotificationCoordinator coordinator({
    ScheduledNotifier? withNotifier,
    AlarmRinger? withRinger,
    MockPreferenceRepository? withPrefs,
    ValueListenable<String>? withDefaultSound,
    Duration retryBaseDelay = const Duration(milliseconds: 10),
  }) =>
      NotificationCoordinator(
        sources: [
          alarmNotificationSource(todoRepo),
          taskReminderSource(scheduleRepo),
        ],
        prefRepo: withPrefs,
        logger: const NoOpLogger(),
        notifier: withNotifier ?? notifier,
        ringer: withRinger,
        defaultRingSound: withDefaultSound,
        retryBaseDelay: retryBaseDelay,
      );

  /// A preference store that answers with [stored] for the tone key.
  MockPreferenceRepository prefsWithTone(String? stored) {
    final prefs = MockPreferenceRepository();
    when(() => prefs.get(any())).thenAnswer((_) async => Success(stored));
    when(() => prefs.set(any(), any()))
        .thenAnswer((_) async => const Success(null));
    return prefs;
  }

  TodoItem alarm({String id = 'alarm-1', required DateTime at}) => TodoItem(
        id: id,
        title: 'Wake up',
        createdAt: DateTime(2026, 1, 1),
        itemType: TodoItemType.alarm,
        scheduledAt: at,
      );

  /// Tomorrow, so a fixed clock time on it is always still in the future.
  ///
  /// The first version of this helper used `now + 2 hours` and formatted the
  /// result as "HH:mm" on *today's* date. Run after 22:00 that wraps past
  /// midnight and lands in the past, so the reminder was correctly dropped and
  /// the test failed — a flake that only appears late in the evening, which is
  /// the worst kind. Nothing here depends on the wall clock now.
  DateTime tomorrow() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
  }

  /// A day holding one task with a reminder armed [leadMinutes] ahead.
  DayPlan dayWithReminder({
    String taskId = 'task-1',
    String startTime = '12:00',
    int leadMinutes = 10,
    bool completed = false,
    DateTime? date,
  }) =>
      dayPlanFixture(
        date: date ?? tomorrow(),
        tasks: [
          taskFixture(
            id: taskId,
            startTime: startTime,
            endTime: '23:59',
            completed: completed,
            reminderEnabled: true,
            reminderLeadMinutes: leadMinutes,
          ),
        ],
      );

  group('one owner of the OS schedule', () {
    test('alarms and reminders are synced together, in one list', () async {
      // The regression this class exists to prevent. Two services each
      // replacing the whole schedule with their own slice would alternately
      // erase each other, and the loser would silently stop delivering.
      final subject = coordinator();
      addTearDown(subject.dispose);

      alarmStream
          .add([alarm(at: DateTime.now().add(const Duration(hours: 1)))]);
      await pumpEventQueue();
      scheduleStream.add([dayWithReminder()]);
      await pumpEventQueue();

      expect(
        notifier.lastSynced.map((n) => n.kind),
        containsAll(<ScheduledNotificationKind>[
          ScheduledNotificationKind.alarm,
          ScheduledNotificationKind.reminder,
        ]),
      );
    });

    test('a reminder arriving does not drop the alarms', () async {
      final subject = coordinator();
      addTearDown(subject.dispose);

      alarmStream
          .add([alarm(at: DateTime.now().add(const Duration(hours: 1)))]);
      await pumpEventQueue();
      expect(notifier.lastSynced, hasLength(1));

      scheduleStream.add([dayWithReminder()]);
      await pumpEventQueue();

      expect(notifier.lastSynced, hasLength(2));
      expect(
        notifier.lastSynced.map((n) => n.ownerId),
        containsAll(<String>['alarm-1', 'task-1']),
      );
    });

    test('an alarm arriving does not drop the reminders', () async {
      final subject = coordinator();
      addTearDown(subject.dispose);

      scheduleStream.add([dayWithReminder()]);
      await pumpEventQueue();
      expect(notifier.lastSynced, hasLength(1));

      alarmStream
          .add([alarm(at: DateTime.now().add(const Duration(hours: 1)))]);
      await pumpEventQueue();

      expect(notifier.lastSynced, hasLength(2));
    });

    test('ids do not collide when both kinds share an owner id', () async {
      final subject = coordinator();
      addTearDown(subject.dispose);

      alarmStream.add([
        alarm(id: 'same', at: DateTime.now().add(const Duration(hours: 1))),
      ]);
      await pumpEventQueue();
      scheduleStream.add(
        [dayWithReminder(taskId: 'same')],
      );
      await pumpEventQueue();

      final ids = notifier.lastSynced.map((n) => n.notificationId).toSet();
      expect(notifier.lastSynced, hasLength(2));
      // Two entries, two distinct ids. Hashing the bare id gave one.
      expect(ids, hasLength(2));
    });
  });

  group('syncing', () {
    test('re-syncs on every change, replacing the whole schedule', () async {
      final subject = coordinator();
      addTearDown(subject.dispose);

      scheduleStream.add([dayWithReminder()]);
      await pumpEventQueue();
      scheduleStream.add(const []);
      await pumpEventQueue();

      expect(notifier.syncCount, 2);
      expect(notifier.lastSynced, isEmpty);
    });

    test('a completed task is dropped from the schedule', () async {
      final subject = coordinator();
      addTearDown(subject.dispose);

      scheduleStream.add([dayWithReminder(completed: true)]);
      await pumpEventQueue();

      expect(notifier.lastSynced, isEmpty);
    });

    test('refresh re-reads and re-syncs', () async {
      // Called on resume: moments have passed, and the window may still be
      // anchored to yesterday.
      final subject = coordinator();
      addTearDown(subject.dispose);
      scheduleStream.add([dayWithReminder()]);
      await pumpEventQueue();
      final before = notifier.syncCount;

      subject.refresh();
      await pumpEventQueue();

      expect(notifier.syncCount, greaterThan(before));
      // Re-subscribed, which is the only way a drift window moves.
      verify(() => scheduleRepo.watchUpcomingDays(any())).called(2);
    });
  });

  group('permission', () {
    test('reports blocked notifications so the UI can say so', () async {
      notifier.permitted = false;
      final subject = coordinator();
      addTearDown(subject.dispose);

      scheduleStream.add([dayWithReminder()]);
      await pumpEventQueue();

      // Without permission everything scheduled is silently useless, so the
      // user must not be left believing a reminder is set.
      expect(subject.notificationsBlocked, isTrue);
    });

    test('clears the blocked flag once permission is granted', () async {
      notifier.permitted = false;
      final subject = coordinator();
      addTearDown(subject.dispose);
      scheduleStream.add([dayWithReminder()]);
      await pumpEventQueue();
      expect(subject.notificationsBlocked, isTrue);

      await subject.requestNotificationPermission();

      expect(notifier.requestCount, 1);
      expect(subject.notificationsBlocked, isFalse);
    });

    test('reports a declined prompt to the caller that asked', () async {
      notifier.permitted = false;
      notifier.grantOnRequest = false;
      final subject = coordinator();
      addTearDown(subject.dispose);

      // A caller prompting in context has to know, so it can say what the
      // refusal cost rather than implying the reminder is armed.
      expect(await subject.requestNotificationPermission(), isFalse);
      expect(subject.notificationsBlocked, isTrue);
    });

    test('ensure does not prompt a user who has already granted', () async {
      final subject = coordinator();
      addTearDown(subject.dispose);

      expect(await subject.ensureNotificationPermission(), isTrue);
      expect(notifier.requestCount, 0);
    });

    test('ensure prompts when the OS would drop everything', () async {
      notifier.permitted = false;
      final subject = coordinator();
      addTearDown(subject.dispose);

      expect(await subject.ensureNotificationPermission(), isTrue);
      expect(notifier.requestCount, 1);
      expect(subject.notificationsBlocked, isFalse);
    });

    test('ensure re-checks rather than trusting the cached flag', () async {
      // The flag is only as fresh as the last sync. Granting in system
      // settings leaves it stale-true; prompting again on the strength of it
      // would ask for something the user has already given.
      notifier.permitted = false;
      final subject = coordinator();
      addTearDown(subject.dispose);
      scheduleStream.add([dayWithReminder()]);
      await pumpEventQueue();
      expect(subject.notificationsBlocked, isTrue);

      notifier.permitted = true;

      expect(await subject.ensureNotificationPermission(), isTrue);
      expect(notifier.requestCount, 0);
      expect(subject.notificationsBlocked, isFalse);
    });

    test('ensure treats a platform that cannot answer as permitted', () async {
      // Reading the permission throws where there is no such concept. Nagging
      // for a grant the user has no way to give is worse than assuming yes.
      final subject = coordinator(withNotifier: _FailingNotifier());
      addTearDown(subject.dispose);

      expect(await subject.ensureNotificationPermission(), isTrue);
      expect(subject.notificationsBlocked, isFalse);
    });
  });

  group('resilience', () {
    test('an unavailable OS scheduler does not break the app', () async {
      // Losing the OS schedule degrades the feature to in-session only. That
      // is worse than nothing, but not a reason to take the app down.
      final subject = coordinator(withNotifier: _FailingNotifier());
      addTearDown(subject.dispose);

      scheduleStream.add([dayWithReminder()]);

      await expectLater(pumpEventQueue(), completes);
    });

    testWidgets('a failed sync tells the user their alarms may not go off',
        (tester) async {
      addTearDown(AppNotices.reset);
      await tester.pumpWidget(
        MaterialApp(
          scaffoldMessengerKey: AppNotices.messengerKey,
          home: const Scaffold(body: SizedBox()),
        ),
      );
      final subject = coordinator(withNotifier: _FailingNotifier());
      addTearDown(subject.dispose);

      await tester.runAsync(() async {
        scheduleStream.add([dayWithReminder()]);
        await pumpEventQueue();
      });
      await tester.pump();

      expect(
        find.text(NotificationCoordinator.schedulingFailedMessage),
        findsOneWidget,
      );
    });

    test('a stream error resubscribes, so scheduling keeps working', () async {
      final subject = coordinator();
      addTearDown(subject.dispose);

      scheduleStream.addError(Exception('db gone'));
      await pumpEventQueue();
      // One subscribe at construction, one on recovery.
      await Future<void>.delayed(const Duration(milliseconds: 40));

      expect(subject.retryAttempts, greaterThan(0));
      verify(() => scheduleRepo.watchUpcomingDays(any()))
          .called(greaterThan(1));
    });

    test('resubscribe attempts are bounded', () async {
      final subject = coordinator();
      addTearDown(subject.dispose);

      for (var i = 0;
          i < NotificationCoordinator.maxSubscribeRetries + 2;
          i++) {
        scheduleStream.addError(Exception('still gone'));
        await Future<void>.delayed(const Duration(milliseconds: 40));
      }

      // A permanently failing source must not retry forever in the
      // background.
      expect(
        subject.retryAttempts,
        NotificationCoordinator.maxSubscribeRetries,
      );
    });

    test('dispose stops listening and syncing', () async {
      final subject = coordinator();

      subject.dispose();
      final before = notifier.syncCount;
      scheduleStream.add([dayWithReminder()]);
      await pumpEventQueue();

      expect(notifier.syncCount, before);
    });
  });

  group('hearing the tone', () {
    test('posts the currently chosen tone', () async {
      final subject = coordinator(withPrefs: prefsWithTone(null));
      addTearDown(subject.dispose);
      await pumpEventQueue();
      await subject.setReminderTone(ReminderTone.marimba);

      final delivered = await subject.previewReminderTone();

      expect(delivered, isTrue);
      expect(notifier.previewed, [ReminderTone.marimba]);
    });

    test('asks for permission first, and reports a refusal', () async {
      // Otherwise the user taps a button, hears nothing, and has no idea the
      // OS dropped it.
      notifier.permitted = false;
      notifier.grantOnRequest = false;
      final subject = coordinator(withPrefs: prefsWithTone(null));
      addTearDown(subject.dispose);

      final delivered = await subject.previewReminderTone();

      expect(delivered, isFalse);
      expect(notifier.previewed, isEmpty);
    });

    test('a platform that cannot deliver does not throw', () async {
      final subject = coordinator(withNotifier: _FailingNotifier());
      addTearDown(subject.dispose);

      await expectLater(subject.previewReminderTone(), completes);
    });
  });

  group('reminder tone', () {
    test('defaults to the fallback tone when nothing is stored', () async {
      final subject = coordinator(withPrefs: prefsWithTone(null));
      addTearDown(subject.dispose);
      await pumpEventQueue();

      expect(subject.reminderTone, ReminderTone.fallback);
      expect(ReminderTone.fallback.ringsForTenSeconds, isTrue);
    });

    test('restores a stored tone on construction', () async {
      final subject =
          coordinator(withPrefs: prefsWithTone(ReminderTone.marimba.name));
      addTearDown(subject.dispose);
      await pumpEventQueue();

      expect(subject.reminderTone, ReminderTone.marimba);
    });

    test('a stored tone this build does not know falls back', () async {
      // A downgrade, or a retired tone. Falling back silently beats a crash
      // or a user whose reminders stop making any sound.
      final subject = coordinator(withPrefs: prefsWithTone('didgeridoo'));
      addTearDown(subject.dispose);
      await pumpEventQueue();

      expect(subject.reminderTone, ReminderTone.fallback);
    });

    test('the chosen tone is handed to every sync', () async {
      final prefs = prefsWithTone(null);
      final subject = coordinator(withPrefs: prefs);
      addTearDown(subject.dispose);

      await subject.setReminderTone(ReminderTone.pulse);
      scheduleStream.add([dayWithReminder()]);
      await pumpEventQueue();

      expect(notifier.lastTone, ReminderTone.pulse);
    });

    test('changing the tone persists it and re-syncs', () async {
      // The re-sync is the point: already-scheduled notifications keep the old
      // channel, and therefore the old sound, until they are replaced.
      final prefs = prefsWithTone(null);
      final subject = coordinator(withPrefs: prefs);
      addTearDown(subject.dispose);
      await pumpEventQueue();
      final before = notifier.syncCount;

      await subject.setReminderTone(ReminderTone.marimba);

      expect(subject.reminderTone, ReminderTone.marimba);
      expect(notifier.syncCount, greaterThan(before));
      verify(() => prefs.set('reminder_tone', 'marimba')).called(1);
    });

    test('a sound the user chose is synced, stored and restored', () async {
      const chosen = ReminderSound.custom(
        uri: 'content://media/internal/audio/media/42',
        name: 'Bell',
      );
      final prefs = prefsWithTone(null);
      final subject = coordinator(withPrefs: prefs);
      addTearDown(subject.dispose);
      await pumpEventQueue();

      await subject.setReminderSound(chosen);

      expect(subject.reminderSound, chosen);
      expect(subject.reminderTone, isNull);
      expect(notifier.lastSound, chosen);
      verify(() => prefs.set('reminder_tone', chosen.encode())).called(1);

      final again = coordinator(withPrefs: prefsWithTone(chosen.encode()));
      addTearDown(again.dispose);
      await pumpEventQueue();
      expect(again.reminderSound, chosen);
    });

    test('re-selecting the current tone does nothing', () async {
      final prefs = prefsWithTone(null);
      final subject = coordinator(withPrefs: prefs);
      addTearDown(subject.dispose);
      await pumpEventQueue();
      final before = notifier.syncCount;

      await subject.setReminderTone(ReminderTone.fallback);

      expect(notifier.syncCount, before);
      verifyNever(() => prefs.set(any(), any()));
    });

    test('a choice made before the stored tone loads is not overwritten',
        () async {
      // The initial read is async and fired from the constructor. Without a
      // guard, a user who opens settings and picks a tone before it lands has
      // their choice silently replaced by the stored value a moment later —
      // and the schedule re-synced with the wrong sound.
      final prefs = MockPreferenceRepository();
      final loadGate = Completer<Result<String?>>();
      when(() => prefs.get(any())).thenAnswer((_) => loadGate.future);
      when(() => prefs.set(any(), any()))
          .thenAnswer((_) async => const Success(null));

      final subject = coordinator(withPrefs: prefs);
      addTearDown(subject.dispose);

      // User picks while the read is still in flight.
      await subject.setReminderTone(ReminderTone.marimba);
      expect(subject.reminderTone, ReminderTone.marimba);

      // The stored value now arrives, and says something else.
      loadGate.complete(Success(ReminderTone.pulse.name));
      await pumpEventQueue();

      expect(subject.reminderTone, ReminderTone.marimba);
      expect(notifier.lastTone, ReminderTone.marimba);
    });

    test('an unreadable preference leaves the fallback in place', () async {
      final prefs = MockPreferenceRepository();
      when(() => prefs.get(any())).thenAnswer(
        (_) async => const Failure(DatabaseFailure('pref read failed')),
      );
      when(() => prefs.set(any(), any()))
          .thenAnswer((_) async => const Success(null));

      final subject = coordinator(withPrefs: prefs);
      addTearDown(subject.dispose);
      await pumpEventQueue();

      expect(subject.reminderTone, ReminderTone.fallback);
    });
  });

  group('ringing items go to the ringer', () {
    test('alarms and ringing reminders ring; notify reminders notify',
        () async {
      final ringer = _FakeRinger();
      final subject = coordinator(withRinger: ringer);
      addTearDown(subject.dispose);
      final day = tomorrow();
      alarmStream.add([alarm(at: day.add(const Duration(hours: 7)))]);
      scheduleStream.add([
        dayPlanFixture(
          date: day,
          tasks: [
            taskFixture(
              id: 'nudge',
              startTime: '09:00',
              endTime: '10:00',
              reminderEnabled: true,
            ),
            taskFixture(
              id: 'loud',
              startTime: '11:00',
              endTime: '12:00',
              reminderEnabled: true,
            ).copyWith(
              reminderStyle: ReminderStyle.ring,
              reminderSound: 'sounds/song.mp3',
            ),
          ],
        ),
      ]);
      await pumpEventQueue();

      expect(
        ringer.lastSynced.map((n) => n.ownerId),
        ['alarm-1', 'loud'],
      );
      expect(ringer.lastSynced.last.soundPath, 'sounds/song.mp3');
      expect(notifier.lastSynced.map((n) => n.ownerId), ['nudge']);
    });

    test('a snooze is orphaned only once its owner is known to be gone',
        () async {
      final ringer = _FakeRinger();
      final subject = coordinator(withRinger: ringer);
      addTearDown(subject.dispose);
      final day = tomorrow();
      RingerPayload snoozed(ScheduledNotificationKind kind, String owner) =>
          RingerPayload(kind: kind, ownerId: owner, originalFireAt: day);

      alarmStream.add([alarm(at: day.add(const Duration(hours: 7)))]);
      await pumpEventQueue();
      final check = ringer.lastOrphanCheck!;
      expect(check(snoozed(ScheduledNotificationKind.alarm, 'alarm-1')), false);
      expect(check(snoozed(ScheduledNotificationKind.alarm, 'deleted')), true);
      expect(
        check(snoozed(ScheduledNotificationKind.reminder, 'task-1')),
        false,
        reason: 'the schedule has not been heard yet, so nothing is known',
      );

      scheduleStream.add([dayPlanFixture(date: day, tasks: const [])]);
      await pumpEventQueue();
      expect(
        ringer.lastOrphanCheck!(
          snoozed(ScheduledNotificationKind.reminder, 'task-1'),
        ),
        true,
      );
    });

    test('where nothing can ring, everything is a notification', () async {
      final ringer = _FakeRinger(isSupported: false);
      final subject = coordinator(withRinger: ringer);
      addTearDown(subject.dispose);
      alarmStream.add([alarm(at: tomorrow().add(const Duration(hours: 7)))]);
      await pumpEventQueue();

      expect(ringer.syncCount, 0);
      expect(notifier.lastSynced.single.ownerId, 'alarm-1');
      expect(notifier.lastSynced.single.rings, isTrue);
    });
  });
  group('the default ring sound', () {
    test('fills in for an item that rings with no song of its own', () async {
      final ringer = _FakeRinger();
      final sound = ValueNotifier('sounds/default.mp3');
      addTearDown(sound.dispose);
      final subject = coordinator(withRinger: ringer, withDefaultSound: sound);
      addTearDown(subject.dispose);

      alarmStream.add([alarm(at: tomorrow().add(const Duration(hours: 7)))]);
      await pumpEventQueue();

      expect(ringer.lastSynced.single.soundPath, 'sounds/default.mp3');
    });

    test("never replaces an item's own song", () async {
      final ringer = _FakeRinger();
      final sound = ValueNotifier('sounds/default.mp3');
      addTearDown(sound.dispose);
      final subject = coordinator(withRinger: ringer, withDefaultSound: sound);
      addTearDown(subject.dispose);

      alarmStream.add([
        alarm(at: tomorrow().add(const Duration(hours: 7)))
            .copyWith(audioFilePath: 'sounds/mine.mp3'),
      ]);
      await pumpEventQueue();

      expect(ringer.lastSynced.single.soundPath, 'sounds/mine.mp3');
    });

    test('changing it re-arms what follows it', () async {
      final ringer = _FakeRinger();
      final sound = ValueNotifier('');
      addTearDown(sound.dispose);
      final subject = coordinator(withRinger: ringer, withDefaultSound: sound);
      addTearDown(subject.dispose);
      alarmStream.add([alarm(at: tomorrow().add(const Duration(hours: 7)))]);
      await pumpEventQueue();
      expect(
        ringer.lastSynced.single.soundPath,
        '',
        reason: "empty default: the device's alarm sound",
      );

      sound.value = 'sounds/new.mp3';
      await pumpEventQueue();

      expect(ringer.lastSynced.single.soundPath, 'sounds/new.mp3');
    });

    test('plain notifications are left alone', () async {
      final sound = ValueNotifier('sounds/default.mp3');
      addTearDown(sound.dispose);
      final subject =
          coordinator(withRinger: _FakeRinger(), withDefaultSound: sound);
      addTearDown(subject.dispose);

      scheduleStream.add([dayWithReminder()]);
      await pumpEventQueue();

      expect(notifier.lastSynced.single.soundPath, '');
    });

    test('dispose stops following it', () async {
      final sound = ValueNotifier('');
      addTearDown(sound.dispose);
      final ringer = _FakeRinger();
      final subject = coordinator(withRinger: ringer, withDefaultSound: sound);
      await pumpEventQueue();
      subject.dispose();
      final before = ringer.syncCount;

      sound.value = 'sounds/new.mp3';
      await pumpEventQueue();

      expect(ringer.syncCount, before);
    });
  });

  group('one-shot sync (autoSync: false)', () {
    ScheduledNotification item(String id) => ScheduledNotification(
          kind: ScheduledNotificationKind.calendarEvent,
          ownerId: id,
          title: id,
          body: '',
          fireAt: DateTime.now().add(const Duration(hours: 2)),
        );

    NotificationSource source(String name, StreamController<String> c) =>
        StreamNotificationSource<String>(
          name: name,
          watch: () => c.stream,
          project: (value, _) => value.isEmpty ? const [] : [item(value)],
          initial: '',
        );

    test('syncs once, only after every source has delivered', () async {
      final a = StreamController<String>.broadcast();
      final b = StreamController<String>.broadcast();
      addTearDown(a.close);
      addTearDown(b.close);
      final notifier = _FakeNotifier();
      final coordinator = NotificationCoordinator(
        sources: [source('a', a), source('b', b)],
        logger: const NoOpLogger(),
        notifier: notifier,
        autoSync: false,
      );
      addTearDown(coordinator.dispose);

      final done = coordinator.syncWhenAllHeard();
      a.add('first');
      await pumpEventQueue();
      expect(notifier.syncCount, 0, reason: 'b has not spoken yet');

      b.add('second');
      expect(await done, isTrue);
      expect(notifier.syncCount, 1);
      expect(
        notifier.lastSynced.map((n) => n.ownerId),
        unorderedEquals(['first', 'second']),
      );
    });

    test('a silent source means no sync at all', () async {
      final a = StreamController<String>.broadcast();
      final b = StreamController<String>.broadcast();
      addTearDown(a.close);
      addTearDown(b.close);
      final notifier = _FakeNotifier();
      final coordinator = NotificationCoordinator(
        sources: [source('a', a), source('b', b)],
        logger: const NoOpLogger(),
        notifier: notifier,
        autoSync: false,
      );
      addTearDown(coordinator.dispose);

      final done = coordinator.syncWhenAllHeard(
        timeout: const Duration(milliseconds: 20),
      );
      a.add('first');

      expect(await done, isFalse);
      expect(notifier.syncCount, 0);
    });
  });
}
