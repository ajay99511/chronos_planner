import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:chronosky/core/logger.dart';
import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/features/alarm_audio/services/alarm_output.dart';
import 'package:chronosky/features/alarm_audio/services/audio_store.dart';
import 'package:chronosky/features/alarm_audio/state/default_ring_sound.dart';
import 'package:chronosky/features/alarm_audio/ui/default_ring_sound_control.dart';

class _RecordingOutput implements AlarmOutput {
  final played = <String>[];
  int stops = 0;
  SoundFailure? failWith;

  @override
  Future<void> playLooping(String path) async {
    if (failWith != null) throw SoundException(failWith!);
    played.add(path);
  }

  @override
  Future<void> stop() async => stops++;

  @override
  Future<void> bringToFront() async {}

  @override
  Future<void> dispose() async {}
}

void main() {
  late DefaultRingSound sound;
  late _RecordingOutput output;

  setUp(() {
    sound = DefaultRingSound(logger: const NoOpLogger());
    output = _RecordingOutput();
  });

  tearDown(() => sound.dispose());

  Future<void> pump(WidgetTester tester) async {
    final dir = Directory.systemTemp.createTempSync('ring_sound_test');
    addTearDown(() => dir.deleteSync(recursive: true));
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AudioStore>.value(
            value: AudioStore(const NoOpLogger(), baseDirectory: dir),
          ),
          ChangeNotifierProvider<DefaultRingSound>.value(value: sound),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: DefaultRingSoundControl(outputFactory: () => output),
          ),
        ),
      ),
    );
  }

  testWidgets('with no song, offers to choose one and nothing else',
      (tester) async {
    await pump(tester);

    expect(find.text("Device's alarm sound"), findsOneWidget);
    expect(find.text('Choose song'), findsOneWidget);
    expect(find.byKey(const Key('default-ring-sound-preview')), findsNothing);
    expect(find.byKey(const Key('default-ring-sound-reset')), findsNothing);
  });

  testWidgets('with a song, names it and offers hear, change and reset',
      (tester) async {
    await sound.choose(stored: 'sounds/abc.mp3', name: 'Morning.mp3');
    await pump(tester);

    expect(find.text('Morning.mp3'), findsOneWidget);
    expect(find.text('Change'), findsOneWidget);
    expect(find.text('Hear it'), findsOneWidget);
    expect(find.byKey(const Key('default-ring-sound-reset')), findsOneWidget);
  });

  testWidgets('hear it plays the song, and stop stops it', (tester) async {
    await sound.choose(stored: 'sounds/abc.mp3', name: 'Morning.mp3');
    await pump(tester);

    await tester.tap(find.text('Hear it'));
    await tester.pumpAndSettle();
    expect(output.played.single, endsWith('abc.mp3'));
    expect(find.text('Stop'), findsOneWidget);

    await tester.tap(find.text('Stop'));
    await tester.pumpAndSettle();
    expect(output.stops, 1);
    expect(find.text('Hear it'), findsOneWidget);
  });

  testWidgets('a preview stops by itself', (tester) async {
    await sound.choose(stored: 'sounds/abc.mp3', name: 'Morning.mp3');
    await pump(tester);

    await tester.tap(find.text('Hear it'));
    await tester.pump();
    await tester.pump(DefaultRingSoundControl.previewLength);
    await tester.pump();

    expect(output.stops, 1);
    expect(find.text('Hear it'), findsOneWidget);
  });

  testWidgets('a missing song says so instead of playing silence',
      (tester) async {
    output.failWith = SoundFailure.fileMissing;
    await sound.choose(stored: 'sounds/gone.mp3', name: 'Gone.mp3');
    await pump(tester);

    await tester.tap(find.text('Hear it'));
    await tester.pumpAndSettle();

    expect(find.textContaining('no longer on this device'), findsOneWidget);
    expect(find.text('Hear it'), findsOneWidget);
  });

  testWidgets("reset goes back to the device's sound", (tester) async {
    await sound.choose(stored: 'sounds/abc.mp3', name: 'Morning.mp3');
    await pump(tester);

    await tester.tap(find.byKey(const Key('default-ring-sound-reset')));
    await tester.pumpAndSettle();

    expect(sound.isDeviceSound, isTrue);
    expect(find.text("Device's alarm sound"), findsOneWidget);
  });
}
