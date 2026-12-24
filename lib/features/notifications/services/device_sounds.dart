import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'package:chronosky/domain/reminder_sound.dart';

/// Why a sound could not be chosen, in words the user can act on.
class DeviceSoundException implements Exception {
  const DeviceSoundException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// The phone's own sounds, for the reminder sound (ADR 0013 amendment,
/// 2026-12-23).
///
/// A seam at the platform boundary: the native side is `MainActivity.kt`,
/// which `flutter test` cannot reach, so the settings screen is tested
/// against a fake.
abstract interface class DeviceSounds {
  /// Whether the phone's sounds can be chosen at all (Android).
  bool get canPickPhoneSound;

  /// Whether a file can be added as a sound (Android 10 and newer).
  Future<bool> canImportFile();

  /// Opens the phone's notification-sound picker, starting at [current].
  /// Null when the user backs out.
  Future<ReminderSound?> pickPhoneSound({String? current});

  /// Adds the audio file at [path] to the phone's sounds as [name], and
  /// returns it. Throws [DeviceSoundException] with a reason to show.
  Future<ReminderSound> importFile(String path, String name);
}

/// Where the phone's sounds cannot be chosen (desktop, iOS, tests).
class NoDeviceSounds implements DeviceSounds {
  const NoDeviceSounds();

  @override
  bool get canPickPhoneSound => false;

  @override
  Future<bool> canImportFile() async => false;

  @override
  Future<ReminderSound?> pickPhoneSound({String? current}) async => null;

  @override
  Future<ReminderSound> importFile(String path, String name) async =>
      throw const DeviceSoundException(
        'Choosing a sound from your files works on Android.',
      );
}

/// [DeviceSounds] over the `chronos/sounds` channel in `MainActivity.kt`.
class ChannelDeviceSounds implements DeviceSounds {
  ChannelDeviceSounds({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel('chronos/sounds');

  final MethodChannel _channel;

  /// The real one on Android, nothing elsewhere.
  static DeviceSounds forThisPlatform() => !kIsWeb && Platform.isAndroid
      ? ChannelDeviceSounds()
      : const NoDeviceSounds();

  /// Largest file accepted as a reminder sound. A notification plays its
  /// whole sound, so a long song is a long interruption; past this it is
  /// almost certainly a whole album track, not a sound.
  static const int maxImportBytes = 15 * 1024 * 1024;

  @override
  bool get canPickPhoneSound => true;

  @override
  Future<bool> canImportFile() async {
    try {
      return await _channel.invokeMethod<bool>('canImport') ?? false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<ReminderSound?> pickPhoneSound({String? current}) async {
    final Map<Object?, Object?>? picked;
    try {
      picked = await _channel.invokeMapMethod<Object?, Object?>(
        'pickSystemSound',
        {'current': current},
      );
    } on PlatformException catch (e) {
      throw DeviceSoundException(
        e.code == 'NO_PICKER'
            ? "This phone doesn't offer a sound picker."
            : "Couldn't open your phone's sounds.",
      );
    }
    return _soundFrom(picked);
  }

  @override
  Future<ReminderSound> importFile(String path, String name) async {
    final Map<Object?, Object?>? added;
    try {
      added = await _channel.invokeMapMethod<Object?, Object?>(
        'importSound',
        {'path': path, 'name': name},
      );
    } on PlatformException catch (e) {
      throw DeviceSoundException(
        e.code == 'UNSUPPORTED'
            ? 'Adding a sound from your files needs Android 10 or newer. '
                "Choose one of your phone's sounds instead."
            : "Couldn't add that file as a sound.",
      );
    }
    final sound = _soundFrom(added);
    if (sound == null) {
      throw const DeviceSoundException("Couldn't add that file as a sound.");
    }
    return sound;
  }

  static ReminderSound? _soundFrom(Map<Object?, Object?>? map) {
    final uri = map?['uri'];
    if (uri is! String || uri.isEmpty) return null;
    final title = map?['title'];
    return ReminderSound.custom(
      uri: uri,
      name: title is String && title.isNotEmpty ? title : 'Your sound',
    );
  }
}
