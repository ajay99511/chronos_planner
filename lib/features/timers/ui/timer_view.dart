import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:provider/provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'package:chronosky/features/alarm_audio/services/alarm_output.dart';
import 'package:chronosky/features/alarms/services/alarm_scheduler_service.dart';
import 'package:chronosky/features/alarm_audio/services/audio_store.dart';
import 'package:chronosky/features/alarm_audio/state/default_ring_sound.dart';
import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/features/workspace/state/todo_provider.dart';
import 'package:chronosky/design_system/strings.dart';
import 'package:chronosky/features/workspace/data/todo_item_model.dart'
    as domain;

/// A countdown that keeps counting when the app is closed.
///
/// The run state is persisted on the item (`timerEndsAt` while running,
/// `timerRemainingSeconds` while paused), so the end time is armed with the
/// OS as a ringing alarm — it rings with the app closed — and reopening the
/// timer shows the right time, or that it has finished (ADR 0017). Where the
/// OS rings it (Android, iOS) this screen plays nothing itself; elsewhere it
/// plays the timer's sound when the countdown reaches zero.
class TimerView extends StatefulWidget {
  final domain.TodoItem timer;

  const TimerView({super.key, required this.timer});

  @override
  State<TimerView> createState() => _TimerViewState();
}

class _TimerViewState extends State<TimerView> {
  late int _totalSeconds;
  late int _remainingSeconds;
  late domain.TodoItem _timer;
  Timer? _ticker;
  bool _isRunning = false;
  bool _isCompleted = false;
  SoundFailure? _soundFailure;
  final AudioPlayer _audioPlayer = AudioPlayer();

  /// Wall-clock deadline for the running countdown. Deriving the remaining
  /// time from this (instead of decrementing per tick) keeps the timer
  /// accurate even if ticks are delayed or the app is suspended.
  DateTime? _deadline;

  @override
  void initState() {
    super.initState();
    _timer = widget.timer;
    _totalSeconds = _timer.durationMinutes * 60;
    _remainingSeconds = _totalSeconds;

    // Pick up where the timer was left, which may have been with the app
    // closed: still running, finished while away, or paused.
    final endsAt = _timer.timerEndsAt;
    final paused = _timer.timerRemainingSeconds;
    if (endsAt != null) {
      final left = endsAt.difference(DateTime.now()).inSeconds;
      if (left > 0) {
        _remainingSeconds = left.clamp(0, _totalSeconds);
        _deadline = endsAt;
        _isRunning = true;
        WidgetsBinding.instance.addPostFrameCallback((_) => _tick());
      } else {
        _remainingSeconds = 0;
        _isCompleted = true;
      }
    } else if (paused != null) {
      _remainingSeconds = paused.clamp(0, _totalSeconds);
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _audioPlayer.dispose();
    WakelockPlus.disable();
    super.dispose();
  }

  /// Whether the OS rings this timer when it ends, so this screen must not.
  bool get _osRings {
    try {
      return context.read<AlarmSchedulerService>().ringsWithOs;
    } on ProviderNotFoundException {
      return false;
    }
  }

  /// Saves the run state, so the OS arms (or disarms) the end time.
  void _persist(domain.TodoItem updated) {
    _timer = updated;
    try {
      unawaited(context.read<TodoProvider>().updateTodo(updated));
    } on ProviderNotFoundException {
      // Hosted without the app's providers (a test): nothing to save to.
    }
  }

  void _startTimer() {
    _deadline = DateTime.now().add(Duration(seconds: _remainingSeconds));
    _persist(
      _timer.copyWith(timerEndsAt: _deadline, updatedAt: DateTime.now()),
    );
    setState(() => _isRunning = true);
    _tick();
  }

  void _tick() {
    if (!mounted) return;
    // Keep the screen awake only while the countdown is running.
    WakelockPlus.enable();
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 500), (_) {
      final remaining = _deadline!.difference(DateTime.now()).inSeconds;
      if (remaining <= 0) {
        _ticker?.cancel();
        WakelockPlus.disable();
        setState(() {
          _remainingSeconds = 0;
          _isRunning = false;
          _isCompleted = true;
        });
        _onTimerComplete();
      } else if (remaining != _remainingSeconds) {
        setState(() => _remainingSeconds = remaining);
      }
    });
  }

  void _pauseTimer() {
    _ticker?.cancel();
    WakelockPlus.disable();
    final deadline = _deadline;
    setState(() {
      if (deadline != null) {
        _remainingSeconds = deadline
            .difference(DateTime.now())
            .inSeconds
            .clamp(0, _totalSeconds);
      }
      _isRunning = false;
    });
    _persist(
      _timer.copyWith(
        timerRemainingSeconds: _remainingSeconds,
        updatedAt: DateTime.now(),
      ),
    );
  }

  void _resetTimer() {
    _ticker?.cancel();
    _audioPlayer.stop();
    WakelockPlus.disable();
    setState(() {
      _remainingSeconds = _totalSeconds;
      _isRunning = false;
      _isCompleted = false;
      _soundFailure = null;
    });
    _persist(_timer.copyWith(clearTimer: true, updatedAt: DateTime.now()));
  }

  /// Silences the finished timer, wherever its sound is playing.
  void _stopSound() {
    _audioPlayer.stop();
    try {
      final alarms = context.read<AlarmSchedulerService>();
      if (alarms.rung?.ownerId == _timer.id) unawaited(alarms.stopRung());
    } on ProviderNotFoundException {
      // No OS ringer in this host.
    }
  }

  Future<void> _onTimerComplete() async {
    // The OS is ringing it, with the alarm screen; a second copy here would
    // play over the first.
    if (_osRings) return;
    var stored = _timer.audioFilePath;
    if (stored.isEmpty) {
      // No song of its own: the app's default ring sound, if one is set.
      try {
        stored = context.read<DefaultRingSound>().value;
      } on ProviderNotFoundException {
        // No default in this host.
      }
    }
    if (stored.isEmpty) return;
    // Stored relative to the documents directory (see AudioStore); opening
    // it as-is always failed as "file missing".
    String audioPath;
    try {
      audioPath = await context.read<AudioStore>().locate(stored);
    } on ProviderNotFoundException {
      audioPath = stored;
    }

    // just_audio declares android/ios/macos/web only, so on Windows and Linux
    // -- both targeted here -- this cannot work. Checked up front so the notice
    // is accurate rather than a generic failure.
    if (!audioSupportedOnThisPlatform) {
      if (mounted) {
        setState(() => _soundFailure = SoundFailure.unsupportedPlatform);
      }
      return;
    }
    if (!await File(audioPath).exists()) {
      if (mounted) setState(() => _soundFailure = SoundFailure.fileMissing);
      return;
    }
    try {
      await _audioPlayer.setFilePath(audioPath);
      await _audioPlayer.play();
    } catch (e) {
      // Previously a debugPrint: the timer finished in silence and the user had
      // no way to know the sound had failed rather than simply being quiet.
      if (mounted) setState(() => _soundFailure = SoundFailure.playbackFailed);
    }
  }

  String get _soundMessage => switch (_soundFailure) {
        SoundFailure.fileMissing =>
          "Sound couldn't be played — the file may have moved.",
        SoundFailure.unsupportedPlatform =>
          'Timer sound is not supported on this platform.',
        SoundFailure.playbackFailed => "Sound couldn't be played.",
        null => '',
      };

  String _formatTime(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final progress =
        _totalSeconds > 0 ? 1.0 - (_remainingSeconds / _totalSeconds) : 0.0;
    final size = MediaQuery.sizeOf(context);
    final circleSize =
        (size.shortestSide - (AppResponsive.pagePadding(context) * 2))
            .clamp(220.0, 280.0);
    final timeFontSize = (circleSize * 0.23).clamp(48.0, 64.0);
    final primaryButtonSize = (circleSize * 0.28).clamp(68.0, 80.0);
    final controlGap =
        AppResponsive.isCompact(context) ? AppSpacing.lg : AppSpacing.xl;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          tooltip: 'Close timer',
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white70),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          _timer.title.toUpperCase(),
          style: const TextStyle(
            letterSpacing: 2,
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
        centerTitle: true,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: AppResponsive.screenPadding(context),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: circleSize,
                    height: circleSize,
                    child: CircularProgressIndicator(
                      value: progress,
                      strokeWidth: 10,
                      strokeCap: StrokeCap.round,
                      color:
                          _isCompleted ? AppColors.health : AppColors.neonBlue,
                      backgroundColor: Colors.white.withValues(alpha: 0.05),
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // A screen reader should hear the remaining time, not
                      // a digit-by-digit reading of "12:34".
                      Semantics(
                        liveRegion: _isRunning,
                        label: AppStrings.timeRemaining(_remainingSeconds),
                        excludeSemantics: true,
                        child: Text(
                          _formatTime(_remainingSeconds),
                          style: AppTextStyles.heading1.copyWith(
                            fontSize: timeFontSize,
                            fontWeight: FontWeight.w200,
                          ),
                        ),
                      ),
                      if (_isCompleted)
                        const Text(
                          'COMPLETE',
                          style: TextStyle(
                            color: AppColors.health,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 2,
                          ),
                        ),
                      if (_soundFailure != null)
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.sm),
                          child: Text(
                            _soundMessage,
                            textAlign: TextAlign.center,
                            style: AppTextStyles.bodySmall
                                .copyWith(color: Colors.orangeAccent),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              SizedBox(
                height: AppResponsive.isCompact(context) ? AppSpacing.xl : 64,
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _ControlButton(
                    icon: Icons.refresh_rounded,
                    onTap: _resetTimer,
                  ),
                  SizedBox(width: controlGap),
                  GestureDetector(
                    onTap: _isCompleted
                        ? _resetTimer
                        : (_isRunning ? _pauseTimer : _startTimer),
                    child: Container(
                      width: primaryButtonSize,
                      height: primaryButtonSize,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [AppColors.neonBlue, AppColors.neonPurple],
                        ),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.neonBlue.withValues(alpha: 0.3),
                            blurRadius: 20,
                          ),
                        ],
                      ),
                      child: Icon(
                        _isRunning
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        size: 40,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  SizedBox(width: controlGap),
                  _ControlButton(
                    icon: Icons.stop_rounded,
                    onTap: _stopSound,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ControlButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _ControlButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(30),
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white10),
          color: Colors.white.withValues(alpha: 0.05),
        ),
        child: Icon(icon, color: Colors.white70),
      ),
    );
  }
}
