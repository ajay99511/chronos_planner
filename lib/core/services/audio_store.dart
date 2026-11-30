import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:chronosky/core/services/logger.dart';

/// Keeps a user-picked sound where the app can still find it later.
///
/// ## The bug this exists to fix
/// `file_picker` does not hand back a path to the file the user chose. On
/// Android it copies the chosen content into the app's **cache** directory and
/// returns *that* path. Android empties the cache whenever it wants storage —
/// which means a picked alarm sound works when you set it and is silently gone
/// days later. The alarm then rings with no sound and reports
/// `SoundFailure.fileMissing`, which looks like the user moved their own file.
///
/// Storing the path was therefore never enough. The bytes have to be copied
/// somewhere durable, which is what this does.
///
/// ## Content-addressed, and why
/// A file is stored as `sounds/<sha1>.<ext>`. The same song picked for ten
/// tasks is one file on disk, not ten copies of a 5 MB track. It also makes
/// saving idempotent: re-picking the same file is a no-op rather than another
/// copy.
///
/// The cost is that deletion cannot be "remove my file", because another task
/// may share it. Instead [sweepUnreferenced] removes what nothing points at —
/// the same pattern `AppDatabase._sweepOrphans` already uses for rows, run at
/// startup rather than tracking reference counts.
///
/// ## Paths are stored relative
/// What goes in the database is `sounds/<sha1>.<ext>` with POSIX separators,
/// never an absolute path and never a backslash.
/// An app's sandbox directory is not stable across a reinstall, an OS upgrade
/// or a device-to-device restore, so an absolute path recorded today can be
/// wrong tomorrow while the file itself is perfectly intact. [locate] turns a
/// stored value back into a real path at the moment of playback.
class AudioStore {
  AudioStore(this._logger, {Directory? baseDirectory})
      : _baseDirectoryOverride = baseDirectory;

  final Logger _logger;

  /// Injected by tests so nothing touches the real documents directory.
  final Directory? _baseDirectoryOverride;

  /// Subdirectory holding every saved sound.
  static const String soundsDirName = 'sounds';

  /// Largest file accepted, in bytes.
  ///
  /// A reminder or alarm sound is seconds long; anything approaching 20 MB is
  /// a whole album side the user picked by mistake, and copying it would cost
  /// them storage for a sound they will never hear the end of.
  static const int maxBytes = 20 * 1024 * 1024;

  Directory? _resolvedDir;

  /// The directory holding saved sounds, created if absent.
  Future<Directory> _soundsDir() async {
    final cached = _resolvedDir;
    if (cached != null) return cached;
    final base = _baseDirectoryOverride ??
        await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, soundsDirName));
    if (!await dir.exists()) await dir.create(recursive: true);
    _resolvedDir = dir;
    return dir;
  }

  /// Copies [source] into durable storage and returns the value to persist.
  ///
  /// Returns a path relative to the documents directory, suitable for
  /// `TodoItem.audioFilePath`. Throws [AudioStoreException] with a reason the
  /// caller can show, rather than a raw [FileSystemException] — picking a file
  /// that cannot be read is an expected outcome, not a crash.
  Future<String> save(File source) async {
    if (!await source.exists()) {
      throw const AudioStoreException(AudioStoreFailure.sourceMissing);
    }

    final length = await source.length();
    if (length == 0) {
      throw const AudioStoreException(AudioStoreFailure.empty);
    }
    if (length > maxBytes) {
      throw const AudioStoreException(AudioStoreFailure.tooLarge);
    }

    final List<int> bytes;
    try {
      bytes = await source.readAsBytes();
    } catch (e) {
      throw AudioStoreException(AudioStoreFailure.unreadable, e);
    }

    // Lower-cased so the same file picked as ".MP3" and ".mp3" lands on one
    // name; defaulted because some providers hand back a name with no
    // extension at all, and just_audio sniffs the content anyway.
    final extension = p.extension(source.path).toLowerCase();
    final name = '${sha1.convert(bytes)}'
        '${extension.isEmpty ? '.audio' : extension}';

    final dir = await _soundsDir();
    final target = File(p.join(dir.path, name));
    // Idempotent: the same bytes always produce the same name, so re-picking
    // the same song costs nothing and cannot corrupt a file another task is
    // already using.
    if (!await target.exists()) {
      try {
        await target.writeAsBytes(bytes, flush: true);
      } catch (e) {
        throw AudioStoreException(AudioStoreFailure.writeFailed, e);
      }
    }

    // POSIX separators, always, whatever host wrote the row. `p.join` would
    // use a backslash on Windows, and a database carried from a desktop build
    // to Android would then hold "sounds\abc.mp3" — where a backslash is not
    // a separator at all, so the file could never be found again.
    return p.posix.join(soundsDirName, name);
  }

  /// Turns a stored value into an absolute path, **without** checking that the
  /// file is there.
  ///
  /// Deliberately not existence-checked. `AlarmOutput.playLooping` already
  /// distinguishes a missing file from an unsupported platform and surfaces
  /// `SoundFailure.fileMissing`, which the UI turns into "your sound is gone,
  /// pick another". If this returned null for a missing file and the caller
  /// skipped playback, that whole diagnosis would be replaced by silence — the
  /// alarm would ring mute with nothing explaining why.
  ///
  /// Accepts a legacy absolute path as well as a relative one. Rows written
  /// before this class existed hold whatever `file_picker` returned; those
  /// keep working for as long as the file survives. There is no migration
  /// because there is nothing to migrate *to* — the bytes those paths pointed
  /// at may already have been swept from the cache.
  Future<String> locate(String stored) async {
    if (stored.isEmpty || p.isAbsolute(stored)) return stored;
    final base = _baseDirectoryOverride ??
        await getApplicationDocumentsDirectory();
    // Stored POSIX-style, so the segments are split on "/" and rejoined with
    // whatever this platform uses.
    return p.joinAll([base.path, ...p.posix.split(stored)]);
  }

  /// Whether the sound behind a stored value is still on disk.
  ///
  /// For the UI, which should show a picked sound as lost *before* the alarm
  /// fires rather than after.
  Future<bool> exists(String stored) async {
    if (kIsWeb || stored.isEmpty) return false;
    return File(await locate(stored)).exists();
  }

  /// Deletes saved sounds that nothing in [referenced] points at.
  ///
  /// [referenced] is every stored `audioFilePath` currently in the database.
  /// Run at startup: a sound is shared by content, so "delete the file for
  /// this task" would take the sound out from under every other task using it.
  /// Sweeping instead means a deleted task costs nothing immediately and the
  /// bytes are reclaimed on the next launch.
  ///
  /// Returns the number of files removed. Never throws: reclaiming disk space
  /// is housekeeping, and failing it must not stop the app from starting.
  Future<int> sweepUnreferenced(Iterable<String> referenced) async {
    if (kIsWeb) return 0;
    try {
      final dir = await _soundsDir();
      // Compared by basename so a relative path, an absolute one and a
      // different separator all match the same file.
      // Basenames, taken with both contexts: a row may hold a POSIX relative
      // path, a legacy Windows absolute one, or a POSIX absolute one, and all
      // three must protect their file from the sweep.
      final keep = <String>{
        for (final value in referenced)
          if (value.isNotEmpty) ...[
            p.basename(value),
            p.posix.basename(value),
            p.windows.basename(value),
          ],
      };

      var removed = 0;
      await for (final entity in dir.list()) {
        if (entity is! File) continue;
        if (keep.contains(p.basename(entity.path))) continue;
        try {
          await entity.delete();
          removed++;
        } catch (e) {
          _logger.warning('Could not delete unused sound ${entity.path}: $e');
        }
      }
      if (removed > 0) _logger.info('Reclaimed $removed unused sound file(s)');
      return removed;
    } catch (e, stackTrace) {
      _logger.error('Could not sweep unused sounds', e, stackTrace);
      return 0;
    }
  }
}

/// Why a picked sound could not be saved.
enum AudioStoreFailure {
  /// The picked file was gone before it could be copied.
  sourceMissing,

  /// Zero bytes — nothing to play.
  empty,

  /// Beyond [AudioStore.maxBytes].
  tooLarge,

  /// Readable in principle, but the read failed.
  unreadable,

  /// The copy into app storage failed, usually a full disk.
  writeFailed,
}

/// Thrown by [AudioStore.save]. Carries a reason the UI can phrase.
class AudioStoreException implements Exception {
  const AudioStoreException(this.reason, [this.cause]);

  final AudioStoreFailure reason;
  final Object? cause;

  @override
  String toString() =>
      'AudioStoreException(${reason.name})${cause == null ? '' : ': $cause'}';
}

/// What to tell the user when saving a picked sound failed.
///
/// Here rather than in `AppStrings` because the mapping is from an enum this
/// file owns, and a reason without a message is how a failure ends up shown
/// as "Exception: AudioStoreFailure.tooLarge". Each one says what to do next,
/// because "it failed" is not actionable.
String audioStoreFailureMessage(AudioStoreFailure reason) => switch (reason) {
      AudioStoreFailure.sourceMissing =>
        'That file is no longer there. Try picking it again.',
      AudioStoreFailure.empty =>
        'That file is empty, so there is nothing to play.',
      AudioStoreFailure.tooLarge =>
        'That file is too big. Pick a sound under '
            '${AudioStore.maxBytes ~/ (1024 * 1024)} MB.',
      AudioStoreFailure.unreadable =>
        'That file could not be read. Try a different one.',
      AudioStoreFailure.writeFailed =>
        'The sound could not be saved — your device may be out of space.',
    };
