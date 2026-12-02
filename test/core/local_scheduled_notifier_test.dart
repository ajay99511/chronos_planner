import 'package:chronosky/core/services/local_scheduled_notifier.dart';
import 'package:chronosky/core/services/scheduled_notification.dart';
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
      expect(channel(kind), 'chronos_deadlines_v1', reason: kind.name);
    }
  });

  test('the deadline channel is a nudge, not an alarm', () {
    const c = LocalScheduledNotifier.deadlineChannel;
    expect(c.audioAttributesUsage, AudioAttributesUsage.notification);
    expect(c.importance, isNot(Importance.max));
  });
}
