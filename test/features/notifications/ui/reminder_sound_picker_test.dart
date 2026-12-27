import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:chronosky/core/logger.dart';
import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/domain/reminder_sound.dart';
import 'package:chronosky/domain/reminder_tone.dart';
import 'package:chronosky/features/notifications/services/device_sounds.dart';
import 'package:chronosky/features/notifications/services/notification_coordinator.dart';
import 'package:chronosky/features/notifications/ui/reminder_sound_picker.dart';

class _Phone implements DeviceSounds {
  ReminderSound? picks;
  bool importable = true;
  DeviceSoundException? importFails;
  final List<String?> pickedFrom = [];
  final List<(String, String)> imported = [];

  @override
  bool get canPickPhoneSound => true;

  @override
  Future<bool> canImportFile() async => importable;

  @override
  Future<ReminderSound?> pickPhoneSound({String? current}) async {
    pickedFrom.add(current);
    return picks;
  }

  @override
  Future<ReminderSound> importFile(String path, String name) async {
    if (importFails case final e?) throw e;
    imported.add((path, name));
    return ReminderSound.custom(uri: 'content://media/external/9', name: name);
  }
}

void main() {
  late NotificationCoordinator coordinator;

  setUp(() {
    coordinator = NotificationCoordinator(
      sources: const [],
      logger: const NoOpLogger(),
    );
  });
  tearDown(() => coordinator.dispose());

  Future<void> pump(
    WidgetTester tester, {
    DeviceSounds? phone,
    Future<PickedAudioFile?> Function()? pickFile,
  }) async {
    final picker = pickFile == null
        ? const ReminderSoundPicker()
        : ReminderSoundPicker(pickFile: pickFile);
    Widget child = Scaffold(body: SingleChildScrollView(child: picker));
    if (phone != null) {
      child = Provider<DeviceSounds>.value(value: phone, child: child);
    }
    await tester.pumpWidget(
      ChangeNotifierProvider<NotificationCoordinator>.value(
        value: coordinator,
        child: MaterialApp(theme: AppTheme.dark, home: child),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('without phone sounds, only the bundled tones show',
      (tester) async {
    await pump(tester);

    for (final tone in ReminderTone.values) {
      expect(find.text(tone.label), findsOneWidget);
    }
    expect(find.byKey(const Key('reminder-sound-custom')), findsNothing);
    expect(find.byKey(const Key('reminder-sound-phone')), findsNothing);
  });

  testWidgets('picking a bundled tone sets it', (tester) async {
    await pump(tester);

    await tester.tap(find.text('Marimba'));
    await tester.pumpAndSettle();

    expect(coordinator.reminderTone, ReminderTone.marimba);
  });

  testWidgets("one of the phone's sounds becomes the reminder sound",
      (tester) async {
    const bell =
        ReminderSound.custom(uri: 'content://media/internal/1', name: 'Bell');
    final phone = _Phone()..picks = bell;
    await pump(tester, phone: phone);

    await tester.tap(find.byKey(const Key('reminder-sound-phone')));
    await tester.pumpAndSettle();

    expect(coordinator.reminderSound, bell);
    expect(find.text('Bell'), findsOneWidget);
  });

  testWidgets('backing out of the phone picker changes nothing',
      (tester) async {
    final phone = _Phone();
    await pump(tester, phone: phone);

    await tester.tap(find.byKey(const Key('reminder-sound-phone')));
    await tester.pumpAndSettle();

    expect(coordinator.reminderSound, ReminderSound.fallback);
  });

  testWidgets('a song from files is added and chosen', (tester) async {
    final phone = _Phone();
    final file = File(
      '${Directory.systemTemp.createTempSync('sound').path}/clip.mp3',
    )..writeAsBytesSync(List.filled(1024, 1));
    addTearDown(() => file.parent.deleteSync(recursive: true));
    await pump(
      tester,
      phone: phone,
      pickFile: () async => (path: file.path, name: 'clip.mp3'),
    );

    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('reminder-sound-file')));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();

    expect(phone.imported.single, (file.path, 'clip.mp3'));
    expect(coordinator.reminderSound.isCustom, isTrue);
    expect(coordinator.reminderSound.name, 'clip.mp3');
  });

  testWidgets('a failure says why and keeps the sound', (tester) async {
    final phone = _Phone()
      ..importFails = const DeviceSoundException('Needs Android 10.');
    final file = File(
      '${Directory.systemTemp.createTempSync('sound').path}/clip.mp3',
    )..writeAsBytesSync([1, 2, 3]);
    addTearDown(() => file.parent.deleteSync(recursive: true));
    await pump(
      tester,
      phone: phone,
      pickFile: () async => (path: file.path, name: 'clip.mp3'),
    );

    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('reminder-sound-file')));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();

    expect(find.text('Needs Android 10.'), findsOneWidget);
    expect(coordinator.reminderSound, ReminderSound.fallback);
  });

  testWidgets('"From files" is hidden where files cannot be added',
      (tester) async {
    await pump(tester, phone: _Phone()..importable = false);
    expect(find.byKey(const Key('reminder-sound-phone')), findsOneWidget);
    expect(find.byKey(const Key('reminder-sound-file')), findsNothing);
  });
}
