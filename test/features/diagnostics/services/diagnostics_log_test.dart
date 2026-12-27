import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:chronosky/core/logger.dart';
import 'package:chronosky/features/diagnostics/services/diagnostics_log.dart';

class _CountingLogger implements Logger {
  final List<String> seen = [];

  @override
  void debug(String message, [dynamic error, StackTrace? stackTrace]) =>
      seen.add('debug');
  @override
  void info(String message, [dynamic error, StackTrace? stackTrace]) =>
      seen.add('info');
  @override
  void warning(String message, [dynamic error, StackTrace? stackTrace]) =>
      seen.add('warning');
  @override
  void error(String message, [dynamic error, StackTrace? stackTrace]) =>
      seen.add('error');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('diagnostics_test'));
  tearDown(() => dir.deleteSync(recursive: true));

  final at = DateTime.utc(2026, 12, 19, 9);

  test('keeps warnings and errors, not info or debug', () {
    final log = DiagnosticsLog.inMemory();
    final inner = _CountingLogger();
    final logger = RecordingLogger(inner, log);

    logger.debug('tapped');
    logger.info('opened Receipts');
    logger.warning('could not read a preference');
    logger.error('could not save', StateError('disk full'));

    expect(inner.seen, ['debug', 'info', 'warning', 'error']);
    expect(log.problemCount, 2);
    expect(log.entries.last, contains('ERROR could not save'));
    expect(log.entries.last, contains('disk full'));
  });

  test('a record is one line, cut to a readable length', () {
    final log = DiagnosticsLog.inMemory();

    log.record('ERROR', 'boom\nsecond line', error: 'x' * 2000, now: at);

    final line = log.entries.single;
    expect(line, isNot(contains('\n')));
    expect(line.length, DiagnosticsLog.maxEntryLength);
    expect(line, startsWith('2026-12-19T09:00:00.000Z ERROR boom'));
  });

  test('keeps only the newest records', () {
    final log = DiagnosticsLog.inMemory();

    for (var i = 0; i < DiagnosticsLog.maxEntries + 5; i++) {
      log.record('WARNING', 'n$i', now: at);
    }

    expect(log.entries, hasLength(DiagnosticsLog.maxEntries));
    expect(log.entries.first, endsWith('WARNING n5'));
  });

  test('survives a restart, and session markers are not problems', () async {
    final first = await DiagnosticsLog.open(dir);
    first.startSession(at);
    first.record('ERROR', 'calendar read failed', now: at);
    await first.flush();

    final second = await DiagnosticsLog.open(dir);

    expect(second.entries, hasLength(2));
    expect(second.problemCount, 1);
    expect(second.entries.last, contains('calendar read failed'));
  });

  test('the file is trimmed with the memory', () async {
    final log = await DiagnosticsLog.open(dir);
    for (var i = 0; i < DiagnosticsLog.maxEntries + 3; i++) {
      log.record('WARNING', 'n$i', now: at);
    }
    await log.flush();

    final reopened = await DiagnosticsLog.open(dir);
    expect(reopened.entries, hasLength(DiagnosticsLog.maxEntries));
    expect(reopened.entries.first, endsWith('WARNING n3'));
  });

  test('clear empties memory and disk', () async {
    final log = await DiagnosticsLog.open(dir);
    log.record('ERROR', 'x', now: at);
    await log.clear();

    expect(log.entries, isEmpty);
    expect((await DiagnosticsLog.open(dir)).entries, isEmpty);
  });

  test('a file that cannot be written does not stop the log', () async {
    // A directory where the file should be: every write fails.
    Directory('${dir.path}/${DiagnosticsLog.fileName}').createSync();
    final log = await DiagnosticsLog.open(dir);

    log.record('ERROR', 'still kept', now: at);
    await log.flush();

    expect(log.entries.single, contains('still kept'));
  });

  test('the report names the device and lists the records', () {
    final log = DiagnosticsLog.inMemory()
      ..record('ERROR', 'could not save', now: at);

    final report = log.report(platform: 'android 15', now: at);

    expect(report, contains('Device: android 15'));
    expect(report, contains('Records: 1 (problems: 1)'));
    expect(report, contains('ERROR could not save'));
    expect(
      DiagnosticsLog.inMemory().report(platform: 'ios', now: at),
      contains('Nothing recorded.'),
    );
  });
}
