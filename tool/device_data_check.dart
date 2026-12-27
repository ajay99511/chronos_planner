// Checks on a phone or emulator that installing a new build keeps the
// user's data (ADR 0024). Drives `adb`; needs a debug (debuggable) build on
// the device, because only those let `run-as` read the app's database.
//
//   dart run tool/device_data_check.dart snapshot [--out <file.json>]
//       Row counts per table, the schema version and the database checksum.
//   dart run tool/device_data_check.dart compare <before.json> <after.json>
//       Fails if any table has fewer rows after than before.
//   dart run tool/device_data_check.dart upgrade --apk <new.apk>
//       Snapshot, install over the top (`adb install -r`), open the app so
//       it migrates, snapshot, compare.
//   dart run tool/device_data_check.dart reinstall --apk <app.apk>
//       Snapshot, back up through Android, uninstall, install (Android
//       restores the backup), open the app, snapshot, compare. Deletes the
//       app's data on the device first, so it asks before it starts.
//
// Options: --serial <id> when more than one device is connected.
//
// The pure functions below hold the rules and are tested in
// test/tool/device_data_check_test.dart; main() only runs adb and sqlite.
import 'dart:convert';
import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

const String package = 'io.github.ajay99511.chronos_planner';

/// The database's path inside the app's data directory: the documents
/// directory (`app_flutter/` on Android) and the name in
/// lib/persistence/local/connection/connection_native.dart.
const String databasePath = 'app_flutter/chronos_planner.sqlite';

/// What one database held at one moment.
class Snapshot {
  const Snapshot({
    required this.schemaVersion,
    required this.counts,
    required this.sha256,
  });

  factory Snapshot.fromJson(Map<String, Object?> json) => Snapshot(
        schemaVersion: json['schemaVersion']! as int,
        counts: {
          for (final MapEntry(:key, :value)
              in (json['counts']! as Map<String, Object?>).entries)
            key: value! as int,
        },
        sha256: json['sha256'] as String? ?? '',
      );

  final int schemaVersion;

  /// Rows per user table, by table name.
  final Map<String, int> counts;
  final String sha256;

  Map<String, Object?> toJson() => {
        'schemaVersion': schemaVersion,
        'counts': counts,
        'sha256': sha256,
      };
}

/// What changed between two snapshots. Data is lost when a table that had
/// rows has fewer, or is gone; a new table, or more rows, is a migration or
/// the app's own start-up work and is fine.
class Comparison {
  const Comparison(this.lines, {required this.lost});

  final List<String> lines;
  final bool lost;
}

Comparison compareSnapshots(Snapshot before, Snapshot after) {
  final lines = <String>[
    'Schema version: ${before.schemaVersion} -> ${after.schemaVersion}',
  ];
  var lost = false;
  final tables = {...before.counts.keys, ...after.counts.keys}.toList()..sort();
  for (final table in tables) {
    final was = before.counts[table];
    final now = after.counts[table];
    if (was == null) {
      lines.add('  + $table: new table, $now rows');
    } else if (now == null) {
      final gone = was > 0;
      lost |= gone;
      lines.add('  ${gone ? '!' : ' '} $table: table removed (had $was rows)');
    } else if (now < was) {
      lost = true;
      lines.add('  ! $table: $was -> $now rows (${was - now} lost)');
    } else {
      lines.add('    $table: $was -> $now rows');
    }
  }
  if (before.schemaVersion > after.schemaVersion) {
    lost = true;
    lines.add('! The schema version went down: an older build opened newer '
        'data.');
  }
  lines.add(lost ? 'DATA LOST.' : 'No rows lost.');
  return Comparison(lines, lost: lost);
}

/// A plain explanation for the install failures that have a known cause,
/// or null to show adb's own output.
String? explainInstallFailure(String adbOutput) {
  if (adbOutput.contains('INSTALL_FAILED_UPDATE_INCOMPATIBLE')) {
    return 'The installed app is signed with a different key than this APK, '
        'so Android will not update it in place. Debug builds use the debug '
        'key, release builds the upload key, and a Play install is re-signed '
        'by Google. Test an upgrade with two builds of the same kind (two '
        'debug builds, or two from the same key); a Play install can only '
        'be upgraded through a Play testing track.';
  }
  if (adbOutput.contains('INSTALL_FAILED_VERSION_DOWNGRADE')) {
    return "This APK's build number (the +N in pubspec.yaml's version) is "
        "lower than the installed one's, and Android refuses to go back. "
        'Raise it, or uninstall first (which deletes the data).';
  }
  if (adbOutput.contains('INSTALL_FAILED_INSUFFICIENT_STORAGE')) {
    return 'The device is out of storage.';
  }
  return null;
}

/// A plain explanation when `run-as` cannot read the app's files.
String? explainRunAsFailure(String output) {
  if (output.contains('not debuggable')) {
    return 'The installed build is not debuggable, so its files cannot be '
        'read. Install a debug build (flutter build apk --debug) for this '
        'check.';
  }
  if (output.contains('unknown package')) {
    return 'Chronos is not installed on this device.';
  }
  if (output.contains('No such file')) {
    return 'Chronos has no database yet: open it once first.';
  }
  return null;
}

// ---------------------------------------------------------------------------
// Everything below talks to the device.

class _CheckFailed implements Exception {
  _CheckFailed(this.message);
  final String message;
}

late final List<String> _serialArgs;

Future<ProcessResult> _adb(List<String> args, {bool binary = false}) =>
    Process.run(
      'adb',
      [..._serialArgs, ...args],
      stdoutEncoding: binary ? null : systemEncoding,
    );

Future<String> _adbText(List<String> args) async {
  final r = await _adb(args);
  return '${r.stdout}${r.stderr}';
}

Future<Snapshot> _snapshot() async {
  final r = await _adb(
    ['exec-out', 'run-as', package, 'cat', databasePath],
    binary: true,
  );
  final bytes = r.stdout as List<int>;
  // run-as reports its errors on stdout, as text, with exit code 0 on some
  // Android versions; a database file starts with this header.
  const header = 'SQLite format 3';
  if (bytes.length < 100 ||
      utf8.decode(bytes.take(15).toList(), allowMalformed: true) != header) {
    final text = '${utf8.decode(bytes, allowMalformed: true)}${r.stderr}';
    throw _CheckFailed(
      explainRunAsFailure(text) ?? 'Could not read the database: $text',
    );
  }
  final dir = await Directory.systemTemp.createTemp('chronos-check-');
  try {
    final file = File('${dir.path}${Platform.pathSeparator}db.sqlite');
    await file.writeAsBytes(bytes);
    final db = sqlite3.open(file.path, mode: OpenMode.readOnly);
    try {
      final version = db.select('PRAGMA user_version').first.values.first;
      final tables = db
          .select("SELECT name FROM sqlite_master WHERE type = 'table' "
              "AND name NOT LIKE 'sqlite_%' AND name != 'android_metadata'")
          .map((row) => row['name'] as String);
      return Snapshot(
        schemaVersion: version! as int,
        counts: {
          for (final t in tables)
            t: db.select('SELECT COUNT(*) AS n FROM "$t"').first['n'] as int,
        },
        sha256: await _sha256(file),
      );
    } finally {
      db.dispose();
    }
  } finally {
    await dir.delete(recursive: true);
  }
}

Future<String> _sha256(File file) async {
  // dart:io has no hash; certutil and sha256sum are where they are.
  final r = Platform.isWindows
      ? await Process.run('certutil', ['-hashfile', file.path, 'SHA256'])
      : await Process.run('sha256sum', [file.path]);
  final match = RegExp(r'\b[0-9a-fA-F]{64}\b').firstMatch('${r.stdout}');
  return match?.group(0)?.toLowerCase() ?? '';
}

Future<void> _install(String apk, {required bool replace}) async {
  final out = await _adbText(['install', if (replace) '-r', apk]);
  if (!out.contains('Success')) {
    throw _CheckFailed(explainInstallFailure(out) ?? 'Install failed:\n$out');
  }
}

/// Opens Chronos, lets it start (and migrate), then sends it to the
/// background. Not force-stopped: Android does not back up a stopped app.
Future<void> _openAndLeave() async {
  await _adbText([
    'shell',
    'monkey',
    '-p',
    package,
    '-c',
    'android.intent.category.LAUNCHER',
    '1',
  ]);
  await Future<void>.delayed(const Duration(seconds: 12));
  await _adbText(['shell', 'input', 'keyevent', 'KEYCODE_HOME']);
  await Future<void>.delayed(const Duration(seconds: 2));
}

void _print(String label, Snapshot s) {
  stdout.writeln('$label: schema v${s.schemaVersion}, '
      '${s.counts.values.fold(0, (a, b) => a + b)} rows in '
      '${s.counts.length} tables');
}

Comparison _report(Snapshot before, Snapshot after) {
  final c = compareSnapshots(before, after);
  c.lines.forEach(stdout.writeln);
  return c;
}

String? _option(List<String> args, String name) {
  final i = args.indexOf(name);
  return i >= 0 && i + 1 < args.length ? args[i + 1] : null;
}

const _usage = '''
Usage: dart run tool/device_data_check.dart <command> [options]

  snapshot [--out <file.json>]          Row counts, schema version, checksum
  compare <before.json> <after.json>    Fail if any table lost rows
  upgrade --apk <new.apk>               Install over the top and compare
  reinstall --apk <app.apk>             Back up, uninstall, install, compare
                                        (deletes the app's data; asks first)

  --serial <id>   Which device, when more than one is connected.

Needs adb on PATH and a debug build of Chronos on the device.''';

Future<void> main(List<String> args) async {
  final serial = _option(args, '--serial');
  _serialArgs = serial == null ? const [] : ['-s', serial];
  final command = args.isEmpty ? '--help' : args.first;
  try {
    switch (command) {
      case 'snapshot':
        final s = await _snapshot();
        _print('Now', s);
        final out = _option(args, '--out');
        final json = const JsonEncoder.withIndent('  ').convert(s.toJson());
        if (out == null) {
          stdout.writeln(json);
        } else {
          await File(out).writeAsString('$json\n');
          stdout.writeln('Saved to $out');
        }
      case 'compare':
        if (args.length < 3) throw _CheckFailed(_usage);
        Snapshot read(String path) => Snapshot.fromJson(
              jsonDecode(File(path).readAsStringSync()) as Map<String, Object?>,
            );
        if (_report(read(args[1]), read(args[2])).lost) exitCode = 1;
      case 'upgrade':
        final apk = _option(args, '--apk') ?? (throw _CheckFailed(_usage));
        final before = await _snapshot();
        _print('Before', before);
        await _install(apk, replace: true);
        await _openAndLeave();
        final after = await _snapshot();
        _print('After', after);
        if (_report(before, after).lost) exitCode = 1;
      case 'reinstall':
        final apk = _option(args, '--apk') ?? (throw _CheckFailed(_usage));
        stdout.write('This uninstalls Chronos from the device, deleting its '
            'data, and relies on the Android backup to bring it back. '
            'Continue? [y/N] ');
        if ((stdin.readLineSync() ?? '').trim().toLowerCase() != 'y') {
          stdout.writeln('Stopped; nothing changed.');
          return;
        }
        await _openAndLeave();
        final before = await _snapshot();
        _print('Before', before);
        final backup = await _adbText(['shell', 'bmgr', 'backupnow', package]);
        if (!backup.contains('$package with result: Success')) {
          throw _CheckFailed('Android did not back Chronos up, so '
              'uninstalling would lose the data; stopped before it.\n'
              '$backup\n'
              'On an emulator: adb shell bmgr enable true; adb shell bmgr '
              'transport com.android.localtransport/.LocalTransport; and, '
              'because the backup rules require encryption, adb shell '
              'settings put secure backup_local_transport_parameters '
              'is_encrypted=true');
        }
        await _adbText(['uninstall', package]);
        await _install(apk, replace: false);
        await _openAndLeave();
        final after = await _snapshot();
        _print('After', after);
        if (_report(before, after).lost) exitCode = 1;
      default:
        stdout.writeln(_usage);
    }
  } on _CheckFailed catch (e) {
    stderr.writeln(e.message);
    exitCode = 1;
  } on ProcessException catch (e) {
    stderr.writeln('Could not run ${e.executable}: is adb on PATH?');
    exitCode = 1;
  }
}
