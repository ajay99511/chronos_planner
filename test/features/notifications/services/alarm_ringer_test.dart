import 'package:chronosky/features/notifications/services/alarm_ringer.dart';
import 'package:chronosky/features/notifications/services/scheduled_notification.dart';
import 'package:chronosky/features/workspace/data/todo_item_model.dart';
import 'package:flutter_test/flutter_test.dart';

/// What the ringer arms, keeps and stops. The platform calls are thin; these
/// decisions are where an alarm would silently go missing or ring twice.
void main() {
  final now = DateTime(2026, 12, 5, 6, 0);

  ScheduledNotification item(
    String owner, {
    DateTime? at,
    String title = 'Wake up',
    String sound = '',
    ScheduledNotificationKind kind = ScheduledNotificationKind.alarm,
  }) =>
      ScheduledNotification(
        kind: kind,
        ownerId: owner,
        title: title,
        body: 'Alarm',
        fireAt: at ?? now.add(const Duration(hours: 1)),
        soundPath: sound,
        rings: true,
      );

  ArmedAlarm armedAs(ScheduledNotification i, {DateTime? at}) => ArmedAlarm(
        id: i.notificationId,
        dateTime: at ?? i.fireAt,
        payload: RingerPayload(
          kind: i.kind,
          ownerId: i.ownerId,
          originalFireAt: i.fireAt,
          soundPath: i.soundPath,
        ),
        signature: ringerSignature(i),
      );

  group('planRingerSync', () {
    test('arms what is wanted and not yet armed', () {
      final wake = item('a');
      final plan = planRingerSync(
        armed: const [],
        wanted: [wake],
        ringingIds: const {},
        now: now,
      );
      expect(plan.arm, [wake]);
      expect(plan.stop, isEmpty);
    });

    test('leaves an identical alarm alone rather than restarting it', () {
      final wake = item('a');
      final plan = planRingerSync(
        armed: [armedAs(wake)],
        wanted: [wake],
        ringingIds: const {},
        now: now,
      );
      expect(plan.arm, isEmpty);
      expect(plan.stop, isEmpty);
    });

    test('re-arms an alarm whose time, title or sound changed', () {
      final before = item('a');
      for (final after in [
        item('a', at: now.add(const Duration(hours: 2))),
        item('a', title: 'Gym'),
        item('a', sound: 'sounds/abc.mp3'),
      ]) {
        final plan = planRingerSync(
          armed: [armedAs(before)],
          wanted: [after],
          ringingIds: const {},
          now: now,
        );
        expect(plan.arm, [after]);
        expect(plan.stop, isEmpty, reason: 'arming the same id replaces it');
      }
    });

    test('stops an alarm that is no longer wanted', () {
      final gone = item('a');
      final plan = planRingerSync(
        armed: [armedAs(gone)],
        wanted: const [],
        ringingIds: const {},
        now: now,
      );
      expect(plan.stop, [gone.notificationId]);
    });

    test('never stops an alarm that is ringing', () {
      // A one-shot alarm is switched off the moment it rings; that change
      // must not silence it mid-ring.
      final ringing = item('a', at: now.subtract(const Duration(seconds: 5)));
      final plan = planRingerSync(
        armed: [armedAs(ringing)],
        wanted: const [],
        ringingIds: {ringing.notificationId},
        now: now,
      );
      expect(plan.stop, isEmpty);
    });

    test('keeps a snoozed alarm until it rings again', () {
      final rang = item('a', at: now.subtract(const Duration(minutes: 3)));
      final plan = planRingerSync(
        armed: [armedAs(rang, at: now.add(const Duration(minutes: 7)))],
        wanted: const [],
        ringingIds: const {},
        now: now,
      );
      expect(plan.stop, isEmpty);
    });

    test('a snoozed alarm whose owner is gone is stopped', () {
      final rang = item('a', at: now.subtract(const Duration(minutes: 3)));
      final snoozed = armedAs(rang, at: now.add(const Duration(minutes: 7)));
      List<int> stopWhen(bool gone) => planRingerSync(
            armed: [snoozed],
            wanted: const [],
            ringingIds: const {},
            now: now,
            isOrphaned: (p) => p.ownerId == 'a' && gone,
          ).stop;
      expect(stopWhen(true), [rang.notificationId]);
      expect(stopWhen(false), isEmpty);
    });

    test('a ringing alarm is never stopped, even when its owner is gone', () {
      final ringing = item('a', at: now.subtract(const Duration(seconds: 5)));
      final plan = planRingerSync(
        armed: [armedAs(ringing)],
        wanted: const [],
        ringingIds: {ringing.notificationId},
        now: now,
        isOrphaned: (_) => true,
      );
      expect(plan.stop, isEmpty);
    });

    test('an alarm that has only just fallen due is left to ring', () {
      // The one-shot alarm is switched off, or the timer's moment passes, a
      // beat before the platform starts the sound. Stopping it then would
      // mean it never rings at all.
      final due = item('a', at: now.subtract(const Duration(seconds: 1)));
      final plan = planRingerSync(
        armed: [armedAs(due)],
        wanted: const [],
        ringingIds: const {},
        now: now,
      );
      expect(plan.stop, isEmpty);
    });

    test('a stale alarm in the past that was never snoozed is cleared', () {
      final old = item('a', at: now.subtract(const Duration(days: 1)));
      final plan = planRingerSync(
        armed: [armedAs(old)],
        wanted: const [],
        ringingIds: const {},
        now: now,
      );
      expect(plan.stop, [old.notificationId]);
    });
  });

  group('RingerPayload', () {
    test('round-trips, including the sound', () {
      final payload = RingerPayload(
        kind: ScheduledNotificationKind.timer,
        ownerId: 'timer-1',
        originalFireAt: DateTime(2026, 12, 5, 7, 30),
        soundPath: 'sounds/abc.mp3',
      );
      final back = RingerPayload.decode(payload.encode())!;
      expect(back.kind, payload.kind);
      expect(back.ownerId, payload.ownerId);
      expect(back.originalFireAt, payload.originalFireAt);
      expect(back.soundPath, payload.soundPath);
    });

    test('anything this app did not write reads as null', () {
      for (final raw in [
        null,
        '',
        'not json',
        '[]',
        '{"k":"nope","o":"x","at":1}',
        '{"k":"alarm","o":1,"at":1}',
      ]) {
        expect(RingerPayload.decode(raw), isNull, reason: '$raw');
      }
    });
  });

  test('a finished timer offers no snooze; an alarm and a reminder do', () {
    expect(item('t', kind: ScheduledNotificationKind.timer).snoozable, false);
    expect(item('a').snoozable, true);
    expect(item('r', kind: ScheduledNotificationKind.reminder).snoozable, true);
  });

  group('alarmStillExists', () {
    TodoItem alarm({int repeatDays = 0, bool enabled = false}) => TodoItem(
          id: 'a',
          title: 'Wake up',
          createdAt: DateTime(2026),
          itemType: TodoItemType.alarm,
          scheduledAt: now,
          repeatDays: repeatDays,
          enabled: enabled,
        );
    final snoozed = RingerPayload(
      kind: ScheduledNotificationKind.alarm,
      ownerId: 'a',
      originalFireAt: now,
    );

    test('a one-shot alarm, switched off by ringing, keeps its snooze', () {
      expect(alarmStillExists([alarm()], snoozed), isTrue);
    });

    test('a deleted alarm orphans its snooze', () {
      expect(alarmStillExists(const [], snoozed), isFalse);
    });

    test('switching a repeating alarm off orphans its snooze', () {
      expect(alarmStillExists([alarm(repeatDays: 0x1f)], snoozed), isFalse);
      expect(
        alarmStillExists([alarm(repeatDays: 0x1f, enabled: true)], snoozed),
        isTrue,
      );
    });

    test('other kinds are not this source\'s to answer', () {
      final timer = RingerPayload(
        kind: ScheduledNotificationKind.timer,
        ownerId: 'a',
        originalFireAt: now,
      );
      expect(alarmStillExists(const [], timer), isNull);
    });
  });
}
