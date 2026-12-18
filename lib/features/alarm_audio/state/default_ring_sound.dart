import 'package:flutter/foundation.dart';

import 'package:chronosky/core/logger.dart';
import 'package:chronosky/design_system/app_notices.dart';
import 'package:chronosky/persistence/preference_repository.dart';

/// The song everything that rings plays when it has no song of its own.
///
/// Alarms, timers and task reminders set to Ring each store a sound; empty
/// used to mean "the device's alarm sound". It now means "the app default",
/// and this holds that default, which is itself empty until the user picks
/// one. So on upgrade nothing changes: every empty item still rings with the
/// device's sound until a default is chosen, and then they all follow it.
///
/// A [ValueListenable] of the stored path, so the notification coordinator
/// and the in-app alarm service can follow it without importing this
/// feature: they see only a `ValueListenable<String>`.
class DefaultRingSound extends ChangeNotifier
    implements ValueListenable<String> {
  DefaultRingSound({PreferenceRepository? prefRepo, required Logger logger})
      : _prefRepo = prefRepo,
        _logger = logger;

  /// The stored sound, as `AudioStore` saved it. Read at startup by the
  /// sound sweep too, so the default's file is never reclaimed.
  static const String storedPrefKey = 'default_ring_sound';

  /// The file's name on the device when it was picked. A stored sound is
  /// named by its content hash, which means nothing to a person.
  static const String namePrefKey = 'default_ring_sound_name';

  final PreferenceRepository? _prefRepo;
  final Logger _logger;

  String _stored = '';
  String _name = '';

  /// Whether the user has settled the value, by the load or by choosing.
  /// A choice made while the load is in flight must not be overwritten by
  /// the stored value a moment later — the same rule as the reminder tone.
  bool _resolved = false;
  bool _disposed = false;

  /// The stored path of the default; empty for the device's alarm sound.
  @override
  String get value => _stored;

  /// What to call the default in the UI.
  String get label {
    if (_stored.isEmpty) return "Device's alarm sound";
    return _name.isEmpty ? 'Your song' : _name;
  }

  /// Whether the default is the device's own alarm sound.
  bool get isDeviceSound => _stored.isEmpty;

  /// The sound an item with [own] should ring with: its own if it has one,
  /// else the default.
  String resolve(String own) => own.isNotEmpty ? own : _stored;

  /// Reads the saved default. Failures leave the device sound in place,
  /// which is what the app did before there was a default.
  Future<void> load() async {
    final repo = _prefRepo;
    if (repo == null) {
      _resolved = true;
      return;
    }
    final stored = await _read(repo, storedPrefKey);
    final name = await _read(repo, namePrefKey);
    if (_disposed || _resolved) return;
    _resolved = true;
    if ((stored ?? '') == _stored && (name ?? '') == _name) return;
    _stored = stored ?? '';
    _name = name ?? '';
    notifyListeners();
  }

  /// Makes [stored] (named [name]) the default and saves it.
  Future<void> choose({required String stored, required String name}) async {
    _resolved = true;
    if (stored == _stored && name == _name) return;
    _stored = stored;
    _name = stored.isEmpty ? '' : name;
    notifyListeners();
    final repo = _prefRepo;
    if (repo == null) return;
    for (final (key, v) in [(storedPrefKey, _stored), (namePrefKey, _name)]) {
      final result = await repo.set(key, v);
      result.fold(
        onSuccess: (_) => null,
        onFailure: (failure) {
          _logger.error(
            'Could not save the default ring sound: ${failure.message}',
          );
          // It still applies until the app closes; say it will not last.
          AppNotices.error(
            "Couldn't save the ring sound. It will reset when Chronos "
            'restarts.',
          );
        },
      );
    }
  }

  /// Goes back to the device's alarm sound.
  Future<void> useDeviceSound() => choose(stored: '', name: '');

  Future<String?> _read(PreferenceRepository repo, String key) async {
    final result = await repo.get(key);
    return result.fold(
      onSuccess: (value) => value,
      onFailure: (failure) {
        _logger.warning(
          'Could not read the default ring sound: ${failure.message}',
        );
        return null;
      },
    );
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
