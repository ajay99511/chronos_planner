import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:chronosky/features/alarm_audio/services/audio_store.dart';
import 'package:chronosky/features/diagnostics/services/diagnostics_log.dart';

/// What Android backs up to the user's Google account (ADR 0024).
///
/// The rules are XML that `flutter test` never loads, and a wrong path in
/// them fails silently: the backup just leaves the database out, and a user
/// finds out on their new phone. This pins the rules to the file names the
/// code really uses.
void main() {
  const res = 'android/app/src/main/res/xml';
  final manifest =
      File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
  final extraction = File('$res/data_extraction_rules.xml').readAsStringSync();
  final legacy = File('$res/backup_rules.xml').readAsStringSync();

  /// The paths a rule file includes, comments stripped.
  List<String> included(String xml) => RegExp(r'<include\b[^>]*?path="([^"]+)"')
      .allMatches(xml.replaceAll(RegExp(r'<!--.*?-->', dotAll: true), ''))
      .map((m) => m.group(1)!)
      .toList();

  test('the manifest uses both rule files, explicitly', () {
    expect(manifest, contains('android:allowBackup="true"'));
    expect(manifest, contains('android:fullBackupContent="@xml/backup_rules"'));
    expect(
      manifest,
      contains('android:dataExtractionRules="@xml/data_extraction_rules"'),
    );
  });

  test('only the database is backed up, by every rule', () {
    // The name connection_native.dart opens, in the documents directory
    // (app_flutter/ on Android), plus its write-ahead log.
    const database = [
      'app_flutter/chronos_planner.sqlite',
      'app_flutter/chronos_planner.sqlite-wal',
    ];
    expect(
      File('lib/persistence/local/connection/connection_native.dart')
          .readAsStringSync(),
      contains("'chronos_planner.sqlite'"),
    );
    // Cloud backup and device transfer each list it.
    expect(included(extraction), [...database, ...database]);
    expect(included(legacy), database);
  });

  test('songs and the diagnostics log are not backed up', () {
    for (final path in [...included(extraction), ...included(legacy)]) {
      expect(path, isNot(contains(AudioStore.soundsDirName)));
      expect(path, isNot(contains(DiagnosticsLog.fileName)));
      expect(path, isNot(contains('shared_prefs')));
    }
  });

  test('a backup is end-to-end encrypted or not made', () {
    expect(extraction, contains('disableIfNoEncryptionCapabilities="true"'));
    expect(
      RegExp('requireFlags="clientSideEncryption"').allMatches(legacy).length,
      included(legacy).length,
    );
  });
}
