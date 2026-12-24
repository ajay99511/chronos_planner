import 'package:chronosky/features/notifications/services/local_scheduled_notifier.dart';
import 'package:chronosky/features/notifications/services/scheduled_notification.dart';
import 'package:chronosky/domain/reminder_sound.dart';
import 'package:chronosky/domain/reminder_tone.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

/// Which Android channel each kind lands on. Channels are the user's own
/// volume and mute controls, so a kind on the wrong one is muted (or made
/// loud) by a setting the user made for something else.
void main() {
  String channel(ScheduledNotificationKind kind) =>
      LocalScheduledNotifier.channelFor(kind, ReminderSound.fallback).id;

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
        ReminderSound.tone(tone),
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
    final c = LocalScheduledNotifier.deadlineChannel(ReminderSound.fallback);
    expect(c.audioAttributesUsage, AudioAttributesUsage.notification);
    expect(c.importance, isNot(Importance.max));
  });

  test('a bundled tone keeps the channel ids it always had', () {
    // Renaming one would make Android treat it as a new channel and drop the
    // user's own settings for it.
    for (final tone in ReminderTone.values) {
      final sound = ReminderSound.tone(tone);
      expect(reminderChannelIdFor(sound), reminderChannelId(tone));
      expect(deadlineChannelIdFor(sound), deadlineChannelId(tone));
    }
  });

  test('a chosen sound plays from its address, on a channel of its own', () {
    const chosen = ReminderSound.custom(
      uri: 'content://media/internal/audio/media/42',
      name: 'Bell',
    );
    final c = LocalScheduledNotifier.channelFor(
      ScheduledNotificationKind.reminder,
      chosen,
    );
    expect(c.id, startsWith('chronos_reminders_custom_'));
    expect(c.id, isNot(reminderChannelIdFor(ReminderSound.fallback)));
    expect(
      (c.sound! as UriAndroidNotificationSound).sound,
      chosen.uri,
    );
    const other = ReminderSound.custom(
      uri: 'content://media/external/audio/media/7',
      name: 'Song',
    );
    expect(reminderChannelIdFor(other), isNot(c.id));
  });

  test('only sound-following channels are replaced, never alarms', () {
    expect(
      LocalScheduledNotifier.isReplaceableSoundChannel(
        reminderChannelIdFor(ReminderSound.fallback),
      ),
      isTrue,
    );
    expect(
      LocalScheduledNotifier.isReplaceableSoundChannel('chronos_deadlines_x'),
      isTrue,
    );
    expect(
      LocalScheduledNotifier.isReplaceableSoundChannel('chronos_alarms'),
      isFalse,
    );
  });
}
