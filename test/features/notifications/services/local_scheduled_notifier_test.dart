import 'package:chronosky/features/notifications/services/local_scheduled_notifier.dart';
import 'package:chronosky/features/notifications/services/scheduled_notification.dart';
import 'package:chronosky/domain/reminder_tone.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

/// Which Android channel each kind lands on. Channels are the user's own
/// volume and mute controls, so a kind on the wrong one is muted (or made
/// loud) by a setting the user made for something else.
void main() {
  String channel(ScheduledNotificationKind kind) =>
      LocalScheduledNotifier.channelFor(kind, ReminderTone.fallback).id;

  test('alarms keep their own channel', () {
    expect(channel(ScheduledNotificationKind.alarm), 'chronos_alarms');
  });

  test('task reminders use the tone-specific reminder channel', () {
    expect(
      channel(ScheduledNotificationKind.reminder),
      reminderChannelId(ReminderTone.fallback),
    );
  });

  test('every deadline kind is on the deadline channel, not reminders', () {
    for (final kind in [
      ScheduledNotificationKind.returnLead,
      ScheduledNotificationKind.returnLastDay,
      ScheduledNotificationKind.warrantyEnd,
    ]) {
      expect(
        channel(kind),
        deadlineChannelId(ReminderTone.fallback),
        reason: kind.name,
      );
      expect(channel(kind), isNot(reminderChannelId(ReminderTone.fallback)));
    }
  });

  test('deadlines play the chosen tone', () {
    for (final tone in ReminderTone.values) {
      final c = LocalScheduledNotifier.channelFor(
        ScheduledNotificationKind.returnLastDay,
        tone,
      );
      expect(c.id, deadlineChannelId(tone));
      if (tone.resource == null) {
        expect(c.sound, isNull, reason: tone.name);
      } else {
        expect(
          (c.sound! as RawResourceAndroidNotificationSound).sound,
          tone.resource,
          reason: tone.name,
        );
      }
    }
  });

  test('the deadline channel is a nudge, not an alarm', () {
    final c = LocalScheduledNotifier.deadlineChannel(ReminderTone.fallback);
    expect(c.audioAttributesUsage, AudioAttributesUsage.notification);
    expect(c.importance, isNot(Importance.max));
  });
}
