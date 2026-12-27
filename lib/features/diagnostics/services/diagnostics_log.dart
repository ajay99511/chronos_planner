import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import 'package:chronosky/core/logger.dart';

/// The app's recent problems, kept on the phone so a user can send them
/// with a bug report (plan 0002, phase 3; ADR 0008 amendment).
///
/// Holds warnings and errors only — what went wrong, not what the user did
/// — capped at [maxEntries], in memory and in a file in the app's private
/// support directory. Nothing leaves the phone unless the user copies the
/// [report] and pastes it somewhere themselves.
///
/// Must never be the thing that fails: every file operation is caught, and
/// if the file cannot be written the log carries on in memory.
class DiagnosticsLog extends ChangeNotifier {
  DiagnosticsLog._(this._file, List<String> entries)
      : _entries = entries.length > maxEntries
            ? entries.sublist(entries.length - maxEntries)
            : entries;

  /// A log that lives in memory only: tests, and phones whose storage
  /// refused the file.
  DiagnosticsLog.inMemory() : this._(null, []);

  /// Opens the log in [directory], keeping what earlier sessions recorded.
  static Future<DiagnosticsLog> open(Directory directory) async {
    final file = File('${directory.path}${Platform.pathSeparator}$fileName');
    try {
      final existing =
          await file.exists() ? await file.readAsLines() : <String>[];
      return DiagnosticsLog._(file, existing);
    } catch (e) {
      debugPrint('DiagnosticsLog: could not read $fileName: $e');
      return DiagnosticsLog._(file, []);
    }
  }

  static const String fileName = 'diagnostics.log';

  /// How many records are kept. A few sessions' worth of problems; enough to
  /// see a pattern, small enough to paste into an email.
  static const int maxEntries = 300;

  /// A single record is cut at this many characters: an exception's text
  /// can embed a whole SQL statement or a large payload.
  static const int maxEntryLength = 600;

  /// How many stack frames a record keeps: enough to locate the failure.
  static const int maxStackFrames = 8;

  final File? _file;
  final List<String> _entries;

  /// Serialises file writes so appends land in order and never overlap a
  /// rewrite.
  Future<void> _pending = Future.value();

  /// The records, oldest first.
  List<String> get entries => List.unmodifiable(_entries);

  /// How many of the records are problems rather than session markers.
  int get problemCount =>
      _entries.where((e) => !e.contains(_sessionTag)).length;

  static const String _sessionTag = '-- session started';

  /// Marks the start of an app session, so a report shows which problems
  /// happened together.
  void startSession(DateTime now) =>
      _add('${now.toUtc().toIso8601String()} $_sessionTag', notify: false);

  /// Records a problem at [level].
  void record(
    String level,
    String message, {
    Object? error,
    StackTrace? stackTrace,
    DateTime? now,
  }) {
    final at = (now ?? DateTime.now()).toUtc().toIso8601String();
    final buffer = StringBuffer('$at $level $message');
    if (error != null) buffer.write(' | $error');
    if (stackTrace != null) {
      final frames = stackTrace
          .toString()
          .split('\n')
          .where((l) => l.trim().isNotEmpty)
          .take(maxStackFrames)
          .map((l) => l.trim());
      buffer.write(' | ${frames.join(' / ')}');
    }
    var line = buffer.toString().replaceAll('\n', ' ');
    if (line.length > maxEntryLength) {
      line = '${line.substring(0, maxEntryLength - 1)}…';
    }
    _add(line);
  }

  void _add(String line, {bool notify = true}) {
    _entries.add(line);
    final overflow = _entries.length > maxEntries;
    if (overflow) _entries.removeRange(0, _entries.length - maxEntries);
    _write(
      overflow
          ? (f) => f.writeAsString('${_entries.join('\n')}\n', flush: true)
          : (f) => f.writeAsString('$line\n', mode: FileMode.append),
    );
    if (notify) _notifySafely();
  }

  bool _notifyQueued = false;
  bool _disposed = false;

  /// Problems are often recorded mid-frame (a build that threw); notifying
  /// then would rebuild the Diagnostics row during a build and throw a
  /// second error about the first. So mid-frame, wait for the frame to end.
  void _notifySafely() {
    if (_disposed) return;
    final binding = SchedulerBinding.instance;
    final phase = binding.schedulerPhase;
    if (phase == SchedulerPhase.idle ||
        phase == SchedulerPhase.postFrameCallbacks) {
      notifyListeners();
      return;
    }
    if (_notifyQueued) return;
    _notifyQueued = true;
    binding.addPostFrameCallback((_) {
      _notifyQueued = false;
      if (!_disposed) notifyListeners();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// Forgets every record, here and on disk.
  Future<void> clear() async {
    _entries.clear();
    _notifySafely();
    _write((f) async {
      if (await f.exists()) await f.delete();
    });
    await _pending;
  }

  void _write(Future<void> Function(File file) op) {
    final file = _file;
    if (file == null) return;
    _pending = _pending.then((_) async {
      try {
        await op(file);
      } catch (e) {
        // Logging the logger's own failure through the logger would loop.
        debugPrint('DiagnosticsLog: could not write $fileName: $e');
      }
    });
  }

  /// Waits for pending file writes; for tests and orderly shutdown.
  @visibleForTesting
  Future<void> flush() => _pending;

  /// The text the user copies: what device, then the records.
  String report({required String platform, required DateTime now}) {
    final lines = [
      'Chronos diagnostics',
      'Created: ${now.toUtc().toIso8601String()}',
      'Device: $platform',
      'Records: ${_entries.length} (problems: $problemCount)',
      '',
      if (_entries.isEmpty) 'Nothing recorded.' else ..._entries,
    ];
    return lines.join('\n');
  }
}

/// Passes every record to [inner] and keeps warnings and errors in [log].
///
/// Info and debug stay out: they describe what the user did, which a
/// diagnostics report has no need to carry.
class RecordingLogger implements Logger {
  const RecordingLogger(this.inner, this.log);

  final Logger inner;
  final DiagnosticsLog log;

  @override
  void debug(String message, [dynamic error, StackTrace? stackTrace]) =>
      inner.debug(message, error, stackTrace);

  @override
  void info(String message, [dynamic error, StackTrace? stackTrace]) =>
      inner.info(message, error, stackTrace);

  @override
  void warning(String message, [dynamic error, StackTrace? stackTrace]) {
    inner.warning(message, error, stackTrace);
    log.record('WARNING', message, error: error, stackTrace: stackTrace);
  }

  @override
  void error(String message, [dynamic error, StackTrace? stackTrace]) {
    inner.error(message, error, stackTrace);
    log.record('ERROR', message, error: error, stackTrace: stackTrace);
  }
}
