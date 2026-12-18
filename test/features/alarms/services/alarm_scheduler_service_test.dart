import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:chronosky/core/result.dart';
import 'package:chronosky/features/alarm_audio/services/alarm_output.dart';
import 'package:chronosky/features/notifications/services/alarm_ringer.dart';
import 'package:chronosky/features/notifications/services/scheduled_notification.dart';
import 'package:chronosky/features/alarm_audio/services/audio_store.dart';
import 'package:chronosky/features/alarms/services/alarm_scheduler_service.dart';
import 'package:chronosky/core/logger.dart';
import 'package:chronosky/features/workspace/data/todo_item_model.dart';
import 'package:path/path.dart' as p;
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';

/// Records what a firing alarm asked of the outside world.
///
/// The OS-level schedule and the notification permission moved to
/// `NotificationCoordinator` (and `notification_coordinator_test.dart`) when
/// task reminders arrived: replacing the whole OS schedule only stays correct
/// with one owner, so this class no longer touches it.
class _FakeAlarmOutput implements AlarmOutput {
  final List<String> played = [];
  int stopCount = 0;
  int bringToFrontCount = 0;
  bool disposed = false;

  /// When set, [playLooping] throws this reason.
  SoundFailure? playFailure;

  @override
  Future<void> playLooping(String path) async {
    final failure = playFailure;
    if (failure != null) throw SoundException(failure);
    played.add(path);
  }

  @override
  Future<void> stop() async => stopCount++;

  @override
  Future<void> bringToFront() async => bringToFrontCount++;

  @override
  Future<void> dispose() async => disposed = true;
}

/// A ringer that rings what the test says is ringing.
class _FakeRinger implements AlarmRinger {
  // Closed by the group's tearDown, which the lint cannot see.
  // ignore: close_sinks
  final ringingController = StreamController<List<RingingAlarm>>.broadcast();
  final List<int> stopped = [];
  final List<int> snoozed = [];

  @override
  bool get isSupported => true;

  @override
  Future<void> initialise() async {}

  @override
  Future<void> sync(
    List<ScheduledNotification> items, {
    OrphanCheck? isOrphaned,
  }) async {}

  @override
  Stream<List<RingingAlarm>> get ringing => ringingController.stream;

  @override
  Future<void> stop(int id) async => stopped.add(id);

  @override
  Future<void> snooze(RingingAlarm alarm, Duration delay) async =>
      snoozed.add(alarm.id);
}

void main() {
  late MockTodoRepository repo;
  late StreamController<List<TodoItem>> alarms;
  late _FakeAlarmOutput output;

  /// Stands in for the documents directory when a sound path is resolved.
  late Directory audioBase;

  setUpAll(registerCommonFallbacks);

  setUp(() {
    audioBase = Directory.systemTemp.createTempSync('chronos_alarm_audio');
    repo = MockTodoRepository();
    output = _FakeAlarmOutput();
    // Broadcast so a retry can resubscribe, matching Drift's watch().
    alarms = StreamController<List<TodoItem>>.broadcast();
    when(() => repo.watchByType(TodoItemType.alarm))
        .thenAnswer((_) => alarms.stream);
    when(() => repo.updateTodo(any()))
        .thenAnswer((_) async => const Success(null));
  });

  tearDown(() {
    alarms.close();
    if (audioBase.existsSync()) audioBase.deleteSync(recursive: true);
  });

  AlarmSchedulerService service({
    Duration retryBaseDelay = const Duration(milliseconds: 10),
    ValueListenable<String>? defaultRingSound,
  }) =>
      AlarmSchedulerService(
        repo,
        const NoOpLogger(),
        output: output,
        // An explicit base directory, so locating a sound never reaches
        // getApplicationDocumentsDirectory (no platform channel in a unit
        // test).
        audioStore: AudioStore(const NoOpLogger(), baseDirectory: audioBase),
        defaultRingSound: defaultRingSound,
        retryBaseDelay: retryBaseDelay,
      );

  // Absolute on whichever OS runs the test. A literal like "C:/sounds/x" is
  // absolute only on Windows; on the Linux CI runner AudioStore.locate rightly
  // treats it as relative and resolves it under the store directory.
  final wakeSound =
      p.absolute(p.join(Directory.systemTemp.path, 'sounds', 'wake.mp3'));

  TodoItem alarm({
    String id = 'alarm-1',
    required DateTime at,
    bool enabled = true,
    String? audioFilePath,
  }) =>
      TodoItem(
        id: id,
        title: 'Wake up',
        createdAt: DateTime(2026, 1, 1),
        itemType: TodoItemType.alarm,
        scheduledAt: at,
        enabled: enabled,
        audioFilePath: audioFilePath ?? wakeSound,
      );

  group('firing', () {
    test('an alarm already due rings and plays its sound', () async {
      final subject = service();
      addTearDown(subject.dispose);

      alarms.add([
        alarm(at: DateTime.now().subtract(const Duration(seconds: 1))),
      ]);
      await pumpEventQueue();

      expect(subject.ringing?.id, 'alarm-1');
      expect(output.played, [wakeSound]);
      expect(subject.soundFailure, isNull);
    });

    test('firing disarms the alarm so it is one-shot', () async {
      final subject = service();
      addTearDown(subject.dispose);

      alarms.add([alarm(at: DateTime.now())]);
      await pumpEventQueue();

      final written =
          verify(() => repo.updateTodo(captureAny())).captured.cast<TodoItem>();
      expect(written.any((t) => t.enabled == false), isTrue);
    });

    test('a missing sound file still rings, and says the sound failed',
        () async {
      output.playFailure = SoundFailure.fileMissing;
      final subject = service();
      addTearDown(subject.dispose);

      alarms.add([alarm(at: DateTime.now())]);
      await pumpEventQueue();

      expect(
        subject.ringing?.id,
        'alarm-1',
        reason: 'the alarm must still ring without its sound',
      );
      expect(
        subject.soundFailure,
        SoundFailure.fileMissing,
        reason: 'a silent alarm is otherwise indistinguishable from a mute, '
            'and the reason decides whether the user can act on it',
      );
    });

    test('an alarm with no sound configured is not reported as failed',
        () async {
      final subject = service();
      addTearDown(subject.dispose);

      alarms.add([alarm(at: DateTime.now(), audioFilePath: '')]);
      await pumpEventQueue();

      expect(subject.ringing, isNotNull);
      expect(output.played, isEmpty);
      expect(subject.soundFailure, isNull);
    });

    test('an alarm with no sound of its own plays the default', () async {
      final fallback = ValueNotifier(wakeSound);
      addTearDown(fallback.dispose);
      final subject = service(defaultRingSound: fallback);
      addTearDown(subject.dispose);

      alarms.add([alarm(at: DateTime.now(), audioFilePath: '')]);
      await pumpEventQueue();

      expect(output.played, [wakeSound]);
    });

    test('a disabled alarm never fires', () async {
      final subject = service();
      addTearDown(subject.dispose);

      alarms.add([alarm(at: DateTime.now(), enabled: false)]);
      await pumpEventQueue();

      expect(subject.ringing, isNull);
      expect(output.played, isEmpty);
    });

    test('a long-missed alarm is disarmed rather than rung', () async {
      final subject = service();
      addTearDown(subject.dispose);

      alarms.add([
        alarm(at: DateTime.now().subtract(const Duration(hours: 3))),
      ]);
      await pumpEventQueue();

      expect(
        subject.ringing,
        isNull,
        reason: 'an alarm missed while the app was closed must not ambush',
      );
      verify(() => repo.updateTodo(any())).called(1);
      expect(
        subject.missedAlarms.map((a) => a.id),
        ['alarm-1'],
        reason: 'a missed alarm must be reported, not silently disarmed',
      );
    });

    test('the soonest of several alarms is the one armed', () async {
      final subject = service();
      addTearDown(subject.dispose);
      final now = DateTime.now();

      alarms.add([
        alarm(id: 'later', at: now.add(const Duration(hours: 2))),
        alarm(id: 'soonest', at: now),
        alarm(id: 'middle', at: now.add(const Duration(hours: 1))),
      ]);
      await pumpEventQueue();

      expect(subject.ringing?.id, 'soonest');
    });
  });

  group('locating a picked sound', () {
    test('a relative stored path is made absolute before playback', () async {
      // Sounds are persisted relative to the documents directory, because an
      // app sandbox path is not stable across a reinstall or a restore. The
      // platform needs a real path, so it is rebuilt here.
      final soundsDir = Directory(p.join(audioBase.path, 'sounds'))
        ..createSync(recursive: true);
      final file = File(p.join(soundsDir.path, 'abc123.mp3'))
        ..writeAsBytesSync([1, 2, 3]);

      final subject = service();
      addTearDown(subject.dispose);

      alarms.add([
        alarm(at: DateTime.now(), audioFilePath: 'sounds/abc123.mp3'),
      ]);
      await pumpEventQueue();

      expect(output.played, [file.path]);
    });

    test('a legacy absolute path is played unchanged', () async {
      // Rows written before sounds were copied into app storage hold whatever
      // file_picker returned; they keep working while the file survives.
      final legacy = File(p.join(audioBase.path, 'legacy.mp3'))
        ..writeAsBytesSync([9]);

      final subject = service();
      addTearDown(subject.dispose);

      alarms.add([alarm(at: DateTime.now(), audioFilePath: legacy.path)]);
      await pumpEventQueue();

      expect(output.played, [legacy.path]);
    });
  });

  group('sample content', () {
    test('a demo alarm never rings, even when armed for the future', () async {
      // The OS path excludes demo rows unconditionally. If this path did not,
      // a sample alarm the user switched on would ring while the app was open
      // and go silent the moment it closed.
      final subject = service();
      addTearDown(subject.dispose);

      alarms.add([
        alarm(at: DateTime.now().add(const Duration(milliseconds: 20)))
            .copyWith(isDemo: true),
      ]);
      await pumpEventQueue();
      await Future<void>.delayed(const Duration(milliseconds: 60));

      expect(subject.ringing, isNull);
      expect(output.played, isEmpty);
    });

    test('a past demo alarm is not reported as missed', () async {
      // Telling someone they missed an alarm they never created is worse than
      // saying nothing.
      final subject = service();
      addTearDown(subject.dispose);

      alarms.add([
        alarm(at: DateTime.now().subtract(const Duration(hours: 2)))
            .copyWith(isDemo: true),
      ]);
      await pumpEventQueue();

      expect(subject.missedAlarms, isEmpty);
    });

    test('an identical non-demo alarm still rings', () async {
      // Proves the exclusions above are the demo flag doing the work.
      final subject = service();
      addTearDown(subject.dispose);

      alarms.add([alarm(at: DateTime.now())]);
      await pumpEventQueue();

      expect(subject.ringing, isNotNull);
    });
  });

  group('dismissal', () {
    test('dismiss stops the sound and clears the overlay', () async {
      final subject = service();
      addTearDown(subject.dispose);
      alarms.add([alarm(at: DateTime.now())]);
      await pumpEventQueue();

      await subject.dismiss();

      expect(subject.ringing, isNull);
      expect(subject.soundFailure, isNull);
      expect(output.stopCount, 1);
    });

    test('dismiss clears the overlay even when stopping audio throws',
        () async {
      final subject = service();
      addTearDown(subject.dispose);
      alarms.add([alarm(at: DateTime.now())]);
      await pumpEventQueue();

      // The user must never be trapped behind the overlay by the audio layer.
      final failing = _ThrowingStopOutput();
      final trapped = AlarmSchedulerService(
        repo,
        const NoOpLogger(),
        output: failing,
      );
      addTearDown(trapped.dispose);
      await trapped.dismiss();

      expect(trapped.ringing, isNull);
    });
  });

  group('missed alarms', () {
    test('an unsupported platform is reported as such, not as a missing file',
        () async {
      // just_audio declares android/ios/macos/web only, so on Windows and
      // Linux -- both targeted here -- playback cannot work. Telling the user
      // their file moved would send them after a problem that is not theirs.
      output.playFailure = SoundFailure.unsupportedPlatform;
      final subject = service();
      addTearDown(subject.dispose);

      alarms.add([alarm(at: DateTime.now())]);
      await pumpEventQueue();

      expect(subject.ringing, isNotNull);
      expect(subject.soundFailure, SoundFailure.unsupportedPlatform);
    });

    test('acknowledging clears the notice', () async {
      final subject = service();
      addTearDown(subject.dispose);

      alarms.add([
        alarm(at: DateTime.now().subtract(const Duration(hours: 2))),
      ]);
      await pumpEventQueue();
      expect(subject.missedAlarms, hasLength(1));

      subject.acknowledgeMissedAlarms();

      expect(subject.missedAlarms, isEmpty);
    });

    test('the same missed alarm is not reported twice', () async {
      final subject = service();
      addTearDown(subject.dispose);
      final missed =
          alarm(at: DateTime.now().subtract(const Duration(hours: 2)));

      alarms.add([missed]);
      await pumpEventQueue();
      // A second emission of the same list must not duplicate the notice.
      alarms.add([missed]);
      await pumpEventQueue();

      expect(subject.missedAlarms, hasLength(1));
    });

    test('refreshSchedule re-evaluates against the current clock', () async {
      final subject = service();
      addTearDown(subject.dispose);

      // Armed for the future, so nothing fires yet.
      alarms.add([alarm(at: DateTime.now().add(const Duration(hours: 1)))]);
      await pumpEventQueue();
      expect(subject.ringing, isNull);

      // A Dart Timer does not survive the machine sleeping through its
      // deadline; resume calls this so a stale timer is recomputed.
      subject.refreshSchedule();
      await pumpEventQueue();

      expect(subject.ringing, isNull);
      expect(subject.missedAlarms, isEmpty);
    });
  });

  group('lifecycle', () {
    test('dispose releases the output and stops listening', () async {
      final subject = service();

      subject.dispose();
      await pumpEventQueue();

      expect(output.disposed, isTrue);
      expect(alarms.hasListener, isFalse);
    });

    test('a stream error after dispose does not resubscribe', () async {
      final subject = service();
      alarms.addError(Exception('database went away'));
      await Future<void>.delayed(const Duration(milliseconds: 1));

      subject.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 60));

      expect(alarms.hasListener, isFalse);
    });

    test('a stream error while alive resubscribes, so alarms keep working',
        () async {
      final subject = service();
      addTearDown(subject.dispose);

      alarms.addError(Exception('transient failure'));
      await Future<void>.delayed(const Duration(milliseconds: 60));

      expect(
        alarms.hasListener,
        isTrue,
        reason: 'losing the stream silently stops every future alarm',
      );
    });

    test('resubscribe attempts are bounded', () async {
      final subject = service(retryBaseDelay: const Duration(milliseconds: 5));
      addTearDown(subject.dispose);

      for (var i = 0; i < AlarmSchedulerService.maxSubscribeRetries + 2; i++) {
        alarms.addError(Exception('still down'));
        await Future<void>.delayed(const Duration(milliseconds: 40));
      }

      expect(
        subject.retryAttempts,
        AlarmSchedulerService.maxSubscribeRetries,
      );
    });
  });

  group('where the OS ringer rings', () {
    late _FakeRinger ringer;

    AlarmSchedulerService ringerService() => AlarmSchedulerService(
          repo,
          const NoOpLogger(),
          output: output,
          audioStore: AudioStore(const NoOpLogger(), baseDirectory: audioBase),
          ringer: ringer,
          retryBaseDelay: const Duration(milliseconds: 10),
        );

    setUp(() => ringer = _FakeRinger());
    tearDown(() => ringer.ringingController.close());

    test('nothing rings in-process: the OS rings it, once', () async {
      final subject = ringerService();
      addTearDown(subject.dispose);
      alarms.add([
        alarm(
          at: DateTime.now().subtract(const Duration(seconds: 1)),
          audioFilePath: wakeSound,
        ),
      ]);
      await pumpEventQueue();

      expect(output.played, isEmpty);
      expect(subject.ringing, isNull);
    });

    test('a passed one-shot alarm is switched off without being "missed"',
        () async {
      final subject = ringerService();
      addTearDown(subject.dispose);
      alarms
          .add([alarm(at: DateTime.now().subtract(const Duration(hours: 2)))]);
      await pumpEventQueue();

      expect(subject.missedAlarms, isEmpty, reason: 'the OS rang it');
      final saved = verify(() => repo.updateTodo(captureAny())).captured;
      expect((saved.single as TodoItem).enabled, isFalse);
    });

    test('a repeating alarm is never switched off', () async {
      final subject = ringerService();
      addTearDown(subject.dispose);
      alarms.add([
        alarm(at: DateTime.now().subtract(const Duration(days: 3)))
            .copyWith(repeatDays: 0x7f),
      ]);
      await pumpEventQueue();

      verifyNever(() => repo.updateTodo(any()));
    });

    test('mirrors what is ringing, and Stop and Snooze go to the ringer',
        () async {
      final subject = ringerService();
      addTearDown(subject.dispose);
      const rung = RingingAlarm(
        id: 42,
        kind: ScheduledNotificationKind.alarm,
        ownerId: 'alarm-1',
        title: 'Wake up',
        body: 'Alarm',
      );
      ringer.ringingController.add([rung]);
      await pumpEventQueue();
      expect(subject.rung, rung);

      await subject.snoozeRung();
      expect(ringer.snoozed, [42]);
      expect(subject.rung, isNull);

      ringer.ringingController.add([rung]);
      await pumpEventQueue();
      await subject.stopRung();
      expect(ringer.stopped, [42]);
      expect(subject.rung, isNull);
    });

    test('a finished timer cannot be snoozed', () async {
      final subject = ringerService();
      addTearDown(subject.dispose);
      ringer.ringingController.add([
        const RingingAlarm(
          id: 7,
          kind: ScheduledNotificationKind.timer,
          ownerId: 'tea',
          title: 'Tea',
          body: "Time's up",
        ),
      ]);
      await pumpEventQueue();
      await subject.snoozeRung();
      expect(ringer.snoozed, isEmpty);
    });
  });
}

class _ThrowingStopOutput extends _FakeAlarmOutput {
  @override
  Future<void> stop() async => throw Exception('audio device gone');
}
