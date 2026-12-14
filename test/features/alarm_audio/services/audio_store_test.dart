import 'dart:io';

import 'package:chronosky/features/alarm_audio/services/audio_store.dart';
import 'package:chronosky/core/logger.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// The store that makes a picked sound survive.
///
/// Everything here runs against a real temporary directory rather than a mock
/// filesystem: the whole point of this class is what happens to bytes on disk,
/// and a mock would only confirm that the code calls the methods it calls.
void main() {
  late Directory base;
  late AudioStore store;

  setUp(() async {
    base = await Directory.systemTemp.createTemp('chronos_audio_test');
    store = AudioStore(const NoOpLogger(), baseDirectory: base);
  });

  tearDown(() async {
    if (await base.exists()) await base.delete(recursive: true);
  });

  /// A file outside the store, standing in for what `file_picker` hands back.
  Future<File> picked(String name, List<int> bytes) async {
    final file = File(p.join(base.path, name));
    await file.writeAsBytes(bytes);
    return file;
  }

  File inStore(String relative) => File(p.join(base.path, relative));

  group('save', () {
    test('copies the bytes somewhere durable and returns a relative path',
        () async {
      // Relative, not absolute: an app sandbox path is not stable across a
      // reinstall or a device restore, so storing one would break a sound that
      // is actually still there.
      final source = await picked('song.mp3', [1, 2, 3, 4]);

      final stored = await store.save(source);

      expect(p.isAbsolute(stored), isFalse);
      expect(p.split(stored).first, AudioStore.soundsDirName);
      expect(await inStore(stored).readAsBytes(), [1, 2, 3, 4]);
    });

    test('survives the original being deleted', () async {
      // This is the actual bug: file_picker returns a path into the app's
      // cache, and Android empties that cache whenever it wants storage.
      final source = await picked('song.mp3', [9, 9, 9]);
      final stored = await store.save(source);

      await source.delete();

      expect(await store.exists(stored), isTrue);
      expect(await inStore(stored).readAsBytes(), [9, 9, 9]);
    });

    test('the same bytes are stored once, however often they are picked',
        () async {
      final a = await picked('from-downloads.mp3', [7, 7, 7]);
      final b = await picked('from-music.mp3', [7, 7, 7]);

      final first = await store.save(a);
      final second = await store.save(b);

      expect(second, first, reason: 'content-addressed, so one name');
      final files = Directory(p.join(base.path, AudioStore.soundsDirName))
          .listSync()
          .whereType<File>();
      expect(files, hasLength(1), reason: 'one file, not two copies');
    });

    test('different bytes get different names', () async {
      final a = await picked('a.mp3', [1]);
      final b = await picked('b.mp3', [2]);

      expect(await store.save(a), isNot(await store.save(b)));
    });

    test('the stored path always uses forward slashes', () async {
      // A row written on a desktop build must still resolve on Android, where
      // a backslash is an ordinary filename character rather than a separator.
      final stored = await store.save(await picked('song.mp3', [1, 2]));

      expect(stored, startsWith('sounds/'));
      // 0x5C is a backslash; checked by code unit to keep the escaping
      // unambiguous.
      expect(stored.codeUnits.contains(0x5C), isFalse);
    });

    test('the extension is normalised to lower case', () async {
      final source = await picked('SONG.MP3', [1, 2]);

      expect(p.extension(await store.save(source)), '.mp3');
    });

    test('a file with no extension still gets a usable name', () async {
      // Some content providers hand back a name with no extension; just_audio
      // sniffs the content anyway, so this only has to be a valid filename.
      final source = await picked('ringtone', [1, 2]);

      expect(p.extension(await store.save(source)), '.audio');
    });

    test('re-saving the same file twice is a no-op, not a second copy',
        () async {
      final source = await picked('song.mp3', [4, 5, 6]);

      final first = await store.save(source);
      final second = await store.save(source);

      expect(second, first);
      expect(await inStore(first).readAsBytes(), [4, 5, 6]);
    });
  });

  group('save rejects what it cannot use', () {
    test('a missing source', () async {
      final ghost = File(p.join(base.path, 'gone.mp3'));

      await expectLater(
        store.save(ghost),
        throwsA(
          isA<AudioStoreException>().having(
            (e) => e.reason,
            'reason',
            AudioStoreFailure.sourceMissing,
          ),
        ),
      );
    });

    test('an empty file', () async {
      final empty = await picked('empty.mp3', const []);

      await expectLater(
        store.save(empty),
        throwsA(
          isA<AudioStoreException>().having(
            (e) => e.reason,
            'reason',
            AudioStoreFailure.empty,
          ),
        ),
      );
    });

    test('a file beyond the size cap', () async {
      // A sound is seconds long. Anything this big is a mistaken pick, and
      // copying it would cost storage for audio nobody hears the end of.
      final huge = await picked(
        'album.flac',
        List<int>.filled(AudioStore.maxBytes + 1, 0),
      );

      await expectLater(
        store.save(huge),
        throwsA(
          isA<AudioStoreException>().having(
            (e) => e.reason,
            'reason',
            AudioStoreFailure.tooLarge,
          ),
        ),
      );
    });

    test('a file exactly at the cap is accepted', () async {
      final atLimit = await picked(
        'long.mp3',
        List<int>.filled(AudioStore.maxBytes, 1),
      );

      await expectLater(store.save(atLimit), completes);
    });
  });

  group('locate', () {
    test('resolves a relative path against the base directory', () async {
      final stored = await store.save(await picked('song.mp3', [1]));

      final located = await store.locate(stored);

      expect(p.isAbsolute(located), isTrue);
      expect(await File(located).exists(), isTrue);
    });

    test('passes a legacy absolute path straight through', () async {
      // Rows written before this class existed hold whatever file_picker
      // returned. They keep working while the file survives. Built per-OS:
      // a "C:\..." literal is absolute only on Windows, and Android, the
      // primary platform, stores POSIX paths.
      final legacy =
          p.absolute(p.join(Directory.systemTemp.path, 'Music', 'old.mp3'));

      expect(await store.locate(legacy), legacy);
    });

    test('does not check existence, so playback can report why', () async {
      // If this returned null for a missing file and the caller skipped
      // playback, AlarmOutput's fileMissing diagnosis would be replaced by
      // silence — an alarm ringing mute with nothing explaining it.
      final located = await store.locate('sounds/not-there.mp3');

      expect(located, isNotEmpty);
      expect(await File(located).exists(), isFalse);
    });

    test('an empty value stays empty', () async {
      expect(await store.locate(''), isEmpty);
      expect(await store.exists(''), isFalse);
    });
  });

  group('sweepUnreferenced', () {
    test('keeps what is referenced and removes what is not', () async {
      final keep = await store.save(await picked('keep.mp3', [1]));
      final drop = await store.save(await picked('drop.mp3', [2]));

      final removed = await store.sweepUnreferenced([keep]);

      expect(removed, 1);
      expect(await store.exists(keep), isTrue);
      expect(await store.exists(drop), isFalse);
    });

    test('matches a reference given as an absolute path', () async {
      // The sweep compares basenames, so a legacy absolute row still protects
      // its file instead of having it deleted out from under it.
      final kept = await store.save(await picked('keep.mp3', [1]));
      final absolute = await store.locate(kept);

      final removed = await store.sweepUnreferenced([absolute]);

      expect(removed, 0);
      expect(await store.exists(kept), isTrue);
    });

    test('ignores empty references', () async {
      final kept = await store.save(await picked('keep.mp3', [1]));

      await store.sweepUnreferenced(['', kept, '']);

      expect(await store.exists(kept), isTrue);
    });

    test('removes everything when nothing is referenced', () async {
      await store.save(await picked('a.mp3', [1]));
      await store.save(await picked('b.mp3', [2]));

      expect(await store.sweepUnreferenced(const []), 2);
    });

    test('is a no-op on an empty store', () async {
      expect(await store.sweepUnreferenced(const []), 0);
    });
  });
}
