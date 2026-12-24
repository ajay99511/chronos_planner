import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'package:chronosky/domain/reminder_tone.dart';

/// The sound reminders and deadlines make when they notify (not when they
/// ring, which plays the ring sound or the item's own song).
///
/// Either one of the bundled [ReminderTone]s, or a sound the user chose: one
/// of the phone's own notification sounds, or a file they picked, which the
/// app copies into the phone's Notifications folder so the system can play
/// it. Both kinds of chosen sound are a `content://` address the system can
/// read (ADR 0013 amendment, 2026-12-23).
///
/// On Android the sound belongs to a notification channel, so each sound
/// still gets a channel of its own ([channelSuffix]); only one is kept at a
/// time.
@immutable
class ReminderSound {
  /// A bundled tone, or the phone's default for [ReminderTone.deviceDefault].
  const ReminderSound.tone(ReminderTone this.tone)
      : uri = '',
        name = '';

  /// A sound the user chose, by its `content://` [uri], named [name].
  const ReminderSound.custom({required this.uri, required this.name})
      : tone = null;

  /// What reminders make when nothing has been chosen.
  static const ReminderSound fallback =
      ReminderSound.tone(ReminderTone.fallback);

  /// The bundled tone, or null for a chosen sound.
  final ReminderTone? tone;

  /// The chosen sound's address; empty for a tone.
  final String uri;

  /// The chosen sound's name as the phone or the file gave it.
  final String name;

  bool get isCustom => tone == null;

  /// Shown in Settings and in the test notification.
  String get label => tone?.label ?? name;

  /// Appended to the channel ids. For a chosen sound, a hash of its address:
  /// a different sound must be a different channel, since a channel's sound
  /// cannot change.
  String get channelSuffix =>
      tone?.channelSuffix ?? 'custom_${_hash(uri).toRadixString(16)}';

  /// Whether this plays for the bundled ten seconds. A chosen sound plays
  /// the whole file once, or until the notification is swiped away.
  bool get ringsForTenSeconds => tone?.ringsForTenSeconds ?? false;

  /// As stored in preferences: a tone's name, as before chosen sounds
  /// existed, or `custom:` and JSON.
  String encode() =>
      tone?.name ?? 'custom:${jsonEncode({'uri': uri, 'name': name})}';

  /// Reads what [encode] wrote. A stored tone name reads as before; anything
  /// unreadable falls back, as [ReminderTone.fromName] does.
  static ReminderSound decode(String? stored) {
    if (stored != null && stored.startsWith('custom:')) {
      try {
        final json = jsonDecode(stored.substring('custom:'.length));
        if (json is Map) {
          final uri = json['uri'];
          final name = json['name'];
          if (uri is String && uri.isNotEmpty) {
            return ReminderSound.custom(
              uri: uri,
              name: name is String && name.isNotEmpty ? name : 'Your sound',
            );
          }
        }
      } catch (_) {
        // Falls through to the fallback below.
      }
      return fallback;
    }
    return ReminderSound.tone(ReminderTone.fromName(stored));
  }

  /// FNV-1a, 32 bits: stable across runs and Dart versions, unlike
  /// [String.hashCode], because it names a channel on the user's phone.
  static int _hash(String s) {
    var hash = 0x811c9dc5;
    for (final unit in s.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash;
  }

  @override
  bool operator ==(Object other) =>
      other is ReminderSound &&
      other.tone == tone &&
      other.uri == uri &&
      other.name == name;

  @override
  int get hashCode => Object.hash(tone, uri, name);

  @override
  String toString() => 'ReminderSound(${tone?.name ?? uri})';
}

/// The Android reminder channel id for [sound].
String reminderChannelIdFor(ReminderSound sound) =>
    'chronos_reminders_${sound.channelSuffix}_$reminderChannelVersion';

/// The Android deadline channel id for [sound].
String deadlineChannelIdFor(ReminderSound sound) =>
    'chronos_deadlines_${sound.channelSuffix}_$reminderChannelVersion';
