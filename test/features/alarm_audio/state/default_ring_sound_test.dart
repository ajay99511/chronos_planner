import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:chronosky/core/logger.dart';
import 'package:chronosky/core/result.dart';
import 'package:chronosky/features/alarm_audio/state/default_ring_sound.dart';

import '../../../helpers/mocks.dart';

void main() {
  late MockPreferenceRepository prefs;
  late Map<String, String> stored;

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
  });

  DefaultRingSound subject() {
    final s = DefaultRingSound(prefRepo: prefs, logger: const NoOpLogger());
    addTearDown(s.dispose);
    return s;
  }

  test("starts as the device's alarm sound", () async {
    final sound = subject();
    await sound.load();

    expect(sound.value, '');
    expect(sound.isDeviceSound, isTrue);
    expect(sound.label, "Device's alarm sound");
  });

  test('restores a saved song with its name', () async {
    stored[DefaultRingSound.storedPrefKey] = 'sounds/abc.mp3';
    stored[DefaultRingSound.namePrefKey] = 'Morning.mp3';
    final sound = subject();
    await sound.load();

    expect(sound.value, 'sounds/abc.mp3');
    expect(sound.label, 'Morning.mp3');
  });

  test('choosing saves both the song and its name, and notifies', () async {
    final sound = subject();
    await sound.load();
    var notified = 0;
    sound.addListener(() => notified++);

    await sound.choose(stored: 'sounds/abc.mp3', name: 'Morning.mp3');

    expect(notified, 1);
    expect(stored[DefaultRingSound.storedPrefKey], 'sounds/abc.mp3');
    expect(stored[DefaultRingSound.namePrefKey], 'Morning.mp3');
  });

  test("going back to the device's sound clears the name too", () async {
    final sound = subject();
    await sound.choose(stored: 'sounds/abc.mp3', name: 'Morning.mp3');

    await sound.useDeviceSound();

    expect(sound.isDeviceSound, isTrue);
    expect(stored[DefaultRingSound.storedPrefKey], '');
    expect(stored[DefaultRingSound.namePrefKey], '');
  });

  test("an item's own song wins over the default", () async {
    final sound = subject();
    await sound.choose(stored: 'sounds/default.mp3', name: 'D');

    expect(sound.resolve('sounds/mine.mp3'), 'sounds/mine.mp3');
    expect(sound.resolve(''), 'sounds/default.mp3');
  });

  test('a choice made while loading is not overwritten by the load', () async {
    final gate = Completer<Result<String?>>();
    when(() => prefs.get(DefaultRingSound.storedPrefKey))
        .thenAnswer((_) => gate.future);
    final sound = subject();
    final loading = sound.load();

    await sound.choose(stored: 'sounds/new.mp3', name: 'New');
    gate.complete(const Success('sounds/old.mp3'));
    await loading;

    expect(sound.value, 'sounds/new.mp3');
  });

  test("an unreadable preference keeps the device's sound", () async {
    when(() => prefs.get(any()))
        .thenAnswer((_) async => const Failure(DatabaseFailure('locked')));
    final sound = subject();
    await sound.load();

    expect(sound.isDeviceSound, isTrue);
  });
}
