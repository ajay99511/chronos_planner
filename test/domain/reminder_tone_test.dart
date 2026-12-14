import 'dart:io';
import 'dart:typed_data';

import 'package:chronosky/domain/reminder_tone.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// The bundled reminder tones, checked as files on disk.
///
/// ## Why this is a test and not a one-off check
/// A reminder is supposed to ring for about ten seconds and then stop, and on
/// Android the **only** thing that controls that duration is the length of the
/// audio file (ADR 0013). So "ten seconds" is not a setting anyone can read
/// back at runtime — it is a property of three files, and the first sign that
/// one was replaced with a two-second clip would be a user saying reminders
/// feel wrong.
///
/// The second assertion matters even more: `ReminderTone.resource` names an
/// Android raw resource, and a name that does not match a real file compiles
/// perfectly, builds perfectly, and makes the channel **silent** on a device.
/// Nothing else in this repo would catch that.
void main() {
  /// Where Android raw resources live, relative to the repo root that tests
  /// run from.
  final rawDir =
      Directory(p.join('android', 'app', 'src', 'main', 'res', 'raw'));

  /// Duration of a PCM WAV, read from its own header.
  ///
  /// Hand-parsed rather than decoded: the point is to read what the file
  /// claims about itself, which is what the platform will also do, and a
  /// decoder would hide a malformed header behind its own error recovery.
  ({int channels, int sampleRate, int bitsPerSample, double seconds})
      describeWav(File file) {
    final bytes = ByteData.sublistView(file.readAsBytesSync());

    expect(
      String.fromCharCodes(file.readAsBytesSync().sublist(0, 4)),
      'RIFF',
      reason: '${file.path} is not a RIFF container',
    );
    expect(
      String.fromCharCodes(file.readAsBytesSync().sublist(8, 12)),
      'WAVE',
      reason: '${file.path} is not WAVE audio',
    );

    // Walk the chunk list rather than assuming a canonical 44-byte header:
    // encoders insert LIST/fact chunks, and a fixed offset would read noise.
    var offset = 12;
    int? channels;
    int? sampleRate;
    int? bitsPerSample;
    int? dataBytes;

    while (offset + 8 <= bytes.lengthInBytes) {
      final id = String.fromCharCodes(
        file.readAsBytesSync().sublist(offset, offset + 4),
      );
      final size = bytes.getUint32(offset + 4, Endian.little);
      if (id == 'fmt ') {
        channels = bytes.getUint16(offset + 10, Endian.little);
        sampleRate = bytes.getUint32(offset + 12, Endian.little);
        bitsPerSample = bytes.getUint16(offset + 22, Endian.little);
      } else if (id == 'data') {
        dataBytes = size;
      }
      // Chunks are word-aligned, so an odd size is followed by a pad byte.
      offset += 8 + size + (size.isOdd ? 1 : 0);
    }

    expect(channels, isNotNull, reason: 'no fmt chunk in ${file.path}');
    expect(dataBytes, isNotNull, reason: 'no data chunk in ${file.path}');

    final bytesPerFrame = channels! * (bitsPerSample! ~/ 8);
    return (
      channels: channels,
      sampleRate: sampleRate!,
      bitsPerSample: bitsPerSample,
      seconds: dataBytes! / bytesPerFrame / sampleRate,
    );
  }

  group('every tone that claims ten seconds has them', () {
    for (final tone in ReminderTone.values.where((t) => t.ringsForTenSeconds)) {
      test(tone.name, () {
        final file = File(p.join(rawDir.path, '${tone.resource}.wav'));

        expect(
          file.existsSync(),
          isTrue,
          reason: 'ReminderTone.${tone.name} names "${tone.resource}", but '
              '${file.path} does not exist. The channel would be silent on a '
              'device and nothing else would notice.',
        );

        final wav = describeWav(file);

        // A notification sound is played once, to its end. Within a tenth of
        // a second of ten is "ten seconds" for this purpose.
        expect(
          wav.seconds,
          closeTo(10.0, 0.1),
          reason: '${tone.name} is ${wav.seconds}s, so the reminder would not '
              'ring for ten seconds.',
        );
        expect(wav.channels, 1, reason: 'mono keeps the APK small');
        expect(wav.bitsPerSample, 16);
        expect(wav.sampleRate, greaterThanOrEqualTo(8000));
      });
    }
  });

  group('the tone set holds together', () {
    test('the default rings for ten seconds', () {
      // If the default were the device sound, the headline behaviour would be
      // off until the user went looking for it in Settings.
      expect(ReminderTone.fallback.ringsForTenSeconds, isTrue);
      expect(ReminderTone.fallback, ReminderTone.chime);
    });

    test('no bundled audio is on the unlicensed list', () {
      // build.gradle.kts refuses to build a release while any file in this
      // list is still bundled. Failing here catches it in CI, long before a
      // release build is attempted.
      final listed = File(p.join('android', 'app', 'unlicensed-audio.txt'))
          .readAsLinesSync()
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty && !l.startsWith('#'));
      final raw = p.join('android', 'app', 'src', 'main', 'res', 'raw');

      expect(
        listed.where((name) => File(p.join(raw, name)).existsSync()),
        isEmpty,
      );
    });

    test('a retired tone falls back and keeps no channel id in use', () {
      for (final suffix in retiredToneChannelSuffixes) {
        expect(
          ReminderTone.values.map((t) => t.channelSuffix),
          isNot(contains(suffix)),
        );
      }
      expect(ReminderTone.fromName('naruto'), ReminderTone.fallback);
    });

    test('exactly one tone defers to the device', () {
      final system =
          ReminderTone.values.where((t) => t.resource == null).toList();

      expect(system, hasLength(1));
      expect(system.single, ReminderTone.deviceDefault);
      expect(system.single.ringsForTenSeconds, isFalse);
    });

    test('channel ids are distinct, versioned, and stable per tone', () {
      // A channel's sound is immutable once created, so each tone needs its
      // own id; a collision would leave one tone silently playing another's
      // sound.
      final ids = ReminderTone.values.map(reminderChannelId).toList();

      expect(ids.toSet().length, ids.length);
      for (final id in ids) {
        expect(id, startsWith('chronos_reminders_'));
        expect(id, endsWith('_$reminderChannelVersion'));
      }

      final deadlineIds = ReminderTone.values.map(deadlineChannelId).toList();
      expect(deadlineIds.toSet().length, deadlineIds.length);
      expect(deadlineIds.toSet().intersection(ids.toSet()), isEmpty);
    });

    test('a retired or unknown stored tone falls back rather than throwing',
        () {
      expect(ReminderTone.fromName(null), ReminderTone.fallback);
      expect(ReminderTone.fromName('didgeridoo'), ReminderTone.fallback);
      expect(ReminderTone.fromName(''), ReminderTone.fallback);
      for (final tone in ReminderTone.values) {
        expect(ReminderTone.fromName(tone.name), tone);
      }
    });

    test('no raw sound file is orphaned', () {
      // A file nobody references is dead weight in every APK. Reversed from
      // the check above: that one proves each tone has a file, this proves
      // each file has a tone.
      final named = ReminderTone.values
          .map((t) => t.resource)
          .whereType<String>()
          .map((r) => '$r.wav')
          .toSet();
      final present = rawDir
          .listSync()
          .whereType<File>()
          .map((f) => p.basename(f.path))
          // keep.xml lists resources to spare from shrinking; not a sound.
          .where((name) => p.extension(name) != '.xml')
          .toSet();

      expect(present.difference(named), isEmpty);
    });
  });
}
