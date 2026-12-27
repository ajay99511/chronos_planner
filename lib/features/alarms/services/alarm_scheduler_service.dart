import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:chronosky/features/alarm_audio/services/alarm_output.dart';
import 'package:chronosky/features/notifications/services/alarm_ringer.dart';
import 'package:chronosky/features/alarm_audio/services/audio_store.dart';
import 'package:chronosky/core/logger.dart';
import 'package:chronosky/features/workspace/data/todo_item_model.dart'
    as domain;
import 'package:chronosky/features/workspace/data/todo_repository.dart';

/// Schedules and fires user alarms while the app is running.
///
/// Watches alarm-type [domain.TodoItem]s from the repository, arms a single
/// wall-clock [Timer] for the next enabled alarm, and on fire:
/// - marks the alarm disabled (one-shot) so it never fires twice,
/// - loops its sound until dismissed,
/// - exposes the ringing alarm so the UI can show a dismiss overlay.
///
/// Alarms whose time passed more than [_missedGrace] ago (e.g. while the app
/// was closed) are silently disarmed instead of ringing unexpectedly.
///
/// ## Two delivery paths
/// The in-process timer above only runs while the app does, so every enabled
/// alarm is *also* registered with the operating system — but by
/// `NotificationCoordinator`, not here. That split is deliberate: the OS
/// schedule must have exactly one owner (replacing it wholesale is what keeps
/// it from drifting, and two owners would erase each other), while the
/// in-app ringing experience is this class's own business.
///
/// The two paths are deliberately not mutually exclusive: the in-app overlay
/// is the richer experience while the app is open, and suppressing one from
/// the other would need process-state knowledge that is not reliable on
/// Android. See docs/decisions/0010.
///
/// ## Where an [AlarmRinger] rings (Android, iOS)
/// The OS rings every alarm itself, open app or not (ADR 0017), so this
/// class must not ring a second copy. It then only mirrors what the ringer is
/// ringing as [rung], for the in-app alarm screen with Stop and Snooze, and
/// keeps one-shot alarms tidy: one whose time has passed was rung by the OS,
/// so it is switched off without being reported as missed.
class AlarmSchedulerService extends ChangeNotifier {
  AlarmSchedulerService(
    this._repository,
    this._logger, {
    AlarmOutput? output,
    AudioStore? audioStore,
    AlarmRinger? ringer,
    ValueListenable<String>? defaultRingSound,
    Duration retryBaseDelay = const Duration(seconds: 1),
  })  : _output = output ?? PlatformAlarmOutput(),
        _defaultRingSound = defaultRingSound,
        _audioStore = audioStore ?? AudioStore(_logger),
        _ringer = ringer ?? const NoOpAlarmRinger(),
        _retryBaseDelay = retryBaseDelay {
    _subscribe();
    if (_ringer.isSupported) {
      _ringerSub = _ringer.ringing.listen(
        (alarms) {
          if (_disposed) return;
          _rung = alarms.firstOrNull;
          notifyListeners();
        },
        onError: (Object e) => _logger.error('Ringing stream error', e),
      );
    }
  }

  final AlarmRinger _ringer;

  /// The app's default ring sound, played by an alarm with none of its own.
  final ValueListenable<String>? _defaultRingSound;
  StreamSubscription<List<RingingAlarm>>? _ringerSub;
  RingingAlarm? _rung;

  /// Whether the OS rings alarms and timers here, so nothing in the app
  /// should play a second copy.
  bool get ringsWithOs => _ringer.isSupported;

  /// What the OS ringer is ringing right now, or null. Only ever set where
  /// the ringer is supported; [ringing] is the in-process equivalent.
  RingingAlarm? get rung => _rung;

  /// Stops what the OS ringer is ringing.
  Future<void> stopRung() async {
    final alarm = _rung;
    if (alarm == null) return;
    await _ringer.stop(alarm.id);
    if (_disposed) return;
    if (_rung?.id == alarm.id) {
      _rung = null;
      notifyListeners();
    }
  }

  /// Stops what the OS ringer is ringing and rings it again after [delay].
  Future<void> snoozeRung({Duration delay = snoozeDuration}) async {
    final alarm = _rung;
    if (alarm == null || !alarm.snoozable) return;
    await _ringer.snooze(alarm, delay);
    if (_disposed) return;
    if (_rung?.id == alarm.id) {
      _rung = null;
      notifyListeners();
    }
  }

  final TodoRepository _repository;
  final Logger _logger;
  final AlarmOutput _output;

  /// Turns a stored sound path into one the platform can open.
  ///
  /// A picked sound is persisted as a path *relative* to the documents
  /// directory, because an app's sandbox path is not stable across a reinstall
  /// or a device restore. It has to be made absolute again here, at the moment
  /// of playback.
  final AudioStore _audioStore;
  final Duration _retryBaseDelay;

  static const Duration _missedGrace = Duration(minutes: 1);

  /// Resubscribe attempts before giving up on the alarm stream.
  static const int maxSubscribeRetries = 5;

  StreamSubscription<List<domain.TodoItem>>? _sub;
  Timer? _armed;
  Timer? _retryTimer;
  int _retryAttempt = 0;
  List<domain.TodoItem> _alarms = const [];
  domain.TodoItem? _ringing;
  SoundFailure? _soundFailure;
  final List<domain.TodoItem> _missed = [];
  bool _disposed = false;

  /// The alarm currently ringing, or null. UI shows a dismiss overlay when set.
  domain.TodoItem? get ringing => _ringing;

  /// Why the ringing alarm made no sound, or null if it played.
  ///
  /// A silent alarm is otherwise indistinguishable from a muted device. The
  /// reason matters because the remedies differ: a missing file the user can
  /// re-pick, an unsupported platform they cannot.
  SoundFailure? get soundFailure => _soundFailure;

  /// Alarms whose time passed while the app was not running.
  ///
  /// Scheduling is in-process (see docs/decisions/0006), so a closed app misses
  /// its alarms. They used to be disarmed silently, which made a missed alarm
  /// indistinguishable from one that never existed. Reported instead, so the
  /// user learns rather than quietly losing trust.
  List<domain.TodoItem> get missedAlarms => List.unmodifiable(_missed);

  /// Clears the missed-alarm notice after the user has seen it.
  void acknowledgeMissedAlarms() {
    if (_missed.isEmpty) return;
    _missed.clear();
    if (!_disposed) notifyListeners();
  }

  /// Resubscribe attempts made since the stream last delivered.
  @visibleForTesting
  int get retryAttempts => _retryAttempt;

  void _subscribe() {
    _sub?.cancel();
    _sub = _repository.watchByType(domain.TodoItemType.alarm).listen(
      (items) {
        if (_disposed) return;
        _retryAttempt = 0;
        _alarms = items;
        _rearm();
      },
      onError: _handleStreamError,
    );
  }

  /// Recovers from a dropped alarm stream.
  ///
  /// Without this the subscription died on the first error and alarm
  /// scheduling stopped for the rest of the session, with nothing in the UI to
  /// indicate it — the same defect fixed in TodoProvider, and worse here,
  /// because the user only finds out when an alarm fails to ring.
  void _handleStreamError(Object error) {
    if (_disposed) return;
    _logger.error('Alarm stream error', error);
    if (_retryAttempt >= maxSubscribeRetries) {
      _logger.error('Giving up on the alarm stream; alarms will not fire');
      return;
    }
    final delay = _retryBaseDelay * (1 << _retryAttempt);
    _retryAttempt++;
    _retryTimer?.cancel();
    _retryTimer = Timer(delay, () {
      if (!_disposed) _subscribe();
    });
  }

  /// Recomputes the armed timer against the current wall clock.
  ///
  /// Call on app resume and on window focus: a Dart [Timer] does not survive a
  /// machine sleeping through its deadline, so a resumed app would otherwise
  /// sit holding a timer that has already expired.
  void refreshSchedule() => _rearm();

  /// (Re)arms the timer for the soonest enabled future alarm. Runs after
  /// every repository change, so edits/deletes/toggles take effect at once.
  ///
  /// Sample content is skipped, matching `schedulableAlarms` on the OS side.
  /// The two paths have to agree: if only the OS path excluded demo rows, a
  /// sample alarm the user switched on would ring while the app was open and
  /// stay silent once it closed — the worst of both behaviours — and a
  /// past-dated one would be reported as a *missed* alarm for something they
  /// never created. See docs/decisions/0014-demo-data.md.
  void _rearm() {
    _armed?.cancel();
    _armed = null;

    final now = DateTime.now();
    if (_ringer.isSupported) {
      _tidyRungAlarms(now);
      return;
    }
    var notifiedMissed = false;
    domain.TodoItem? next;
    for (final alarm in _alarms) {
      final at = alarm.scheduledAt;
      if (alarm.isDemo || !alarm.enabled || at == null) continue;
      if (at.isBefore(now.subtract(_missedGrace))) {
        // Missed while the app was closed or asleep. Disarm so it cannot
        // ambush the user later, but record it so they are told.
        if (!_missed.any((m) => m.id == alarm.id)) {
          _missed.add(alarm);
          notifiedMissed = true;
        }
        unawaited(_disarm(alarm));
        continue;
      }
      if (next == null || at.isBefore(next.scheduledAt!)) {
        next = alarm;
      }
    }
    if (notifiedMissed && !_disposed) notifyListeners();
    if (next == null) return;

    final delay = next.scheduledAt!.difference(now);
    if (delay <= Duration.zero) {
      unawaited(_fire(next));
    } else {
      final target = next;
      _armed = Timer(delay, () => unawaited(_fire(target)));
    }
  }

  /// Switches off one-shot alarms whose time has passed: the OS rang them.
  void _tidyRungAlarms(DateTime now) {
    for (final alarm in _alarms) {
      final at = alarm.scheduledAt;
      if (alarm.isDemo || !alarm.enabled || at == null) continue;
      if (alarm.repeats) continue;
      if (!at.isAfter(now)) unawaited(_disarm(alarm));
    }
  }

  Future<void> _disarm(domain.TodoItem alarm) async {
    final result = await _repository.updateTodo(
      alarm.copyWith(enabled: false, updatedAt: DateTime.now()),
    );
    result.fold(
      onSuccess: (_) => null,
      onFailure: (f) => _logger.error('Failed to disarm alarm: ${f.message}'),
    );
  }

  Future<void> _fire(domain.TodoItem alarm) async {
    if (_disposed) return;
    _logger.info('Alarm firing: ${alarm.title}');
    _ringing = alarm;
    _soundFailure = null;
    notifyListeners();

    // One-shot: disable before anything else so a crash mid-ring cannot
    // cause a re-fire on the next launch.
    await _disarm(alarm);
    // Disposal can happen across any await below, and notifying a disposed
    // ChangeNotifier throws.
    if (_disposed) return;

    final sound = alarm.audioFilePath.isNotEmpty
        ? alarm.audioFilePath
        : (_defaultRingSound?.value ?? '');
    if (sound.isNotEmpty) {
      try {
        // Located, not existence-checked: AlarmOutput distinguishes a missing
        // file from an unsupported platform, and that diagnosis is what tells
        // the user whether to re-pick their sound.
        await _output.playLooping(
          await _audioStore.locate(sound),
        );
      } on SoundException catch (e) {
        _logger.warning('Alarm sound failed (${e.reason.name}): ${e.cause}');
        if (_disposed) return;
        _soundFailure = e.reason;
        notifyListeners();
      } catch (e) {
        _logger.warning('Alarm sound failed: $e');
        if (_disposed) return;
        _soundFailure = SoundFailure.playbackFailed;
        notifyListeners();
      }
    }
    if (_disposed) return;

    try {
      await _output.bringToFront();
    } catch (e) {
      _logger.warning('Failed to focus window for alarm: $e');
    }
  }

  /// Stops the ringing sound and clears the overlay.
  Future<void> dismiss() async {
    try {
      await _output.stop();
    } catch (e) {
      // Never block dismissal on the audio layer: the overlay must always
      // clear, or the user is stuck behind it. Recorded rather than swallowed.
      _logger.warning('Failed to stop alarm audio: $e');
    }
    if (_disposed) return;
    _ringing = null;
    _soundFailure = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _retryTimer?.cancel();
    _sub?.cancel();
    _ringerSub?.cancel();
    _armed?.cancel();
    unawaited(_output.dispose());
    super.dispose();
  }
}
