import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/features/alarm_audio/services/alarm_output.dart';
import 'package:chronosky/features/alarm_audio/services/audio_store.dart';
import 'package:chronosky/features/alarm_audio/state/default_ring_sound.dart';
import 'package:chronosky/features/alarm_audio/ui/song_picker.dart';

/// Picks the app's default ring sound: what alarms, timers and reminders set
/// to Ring play when they have no song of their own.
///
/// One place, three actions: choose (or change) a song, hear it, and go back
/// to the device's alarm sound. The settings section frames it.
class DefaultRingSoundControl extends StatefulWidget {
  const DefaultRingSoundControl({super.key, this.outputFactory});

  /// Builds the player for "Hear it". A seam for tests: the real one needs
  /// the audio plugin.
  final AlarmOutput Function()? outputFactory;

  /// How long a preview plays before stopping by itself. Long enough to
  /// recognise a song; short enough that forgetting to stop it is harmless.
  static const Duration previewLength = Duration(seconds: 12);

  @override
  State<DefaultRingSoundControl> createState() =>
      _DefaultRingSoundControlState();
}

class _DefaultRingSoundControlState extends State<DefaultRingSoundControl> {
  AlarmOutput? _output;
  Timer? _previewTimer;
  bool _playing = false;

  Future<void> _choose() async {
    final song = await pickSong(context);
    if (song == null || !mounted) return;
    await _stopPreview();
    if (!mounted) return;
    await context
        .read<DefaultRingSound>()
        .choose(stored: song.stored, name: song.name);
  }

  Future<void> _useDeviceSound() async {
    await _stopPreview();
    if (!mounted) return;
    await context.read<DefaultRingSound>().useDeviceSound();
  }

  Future<void> _togglePreview() async {
    if (_playing) {
      await _stopPreview();
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final stored = context.read<DefaultRingSound>().value;
    final store = context.read<AudioStore>();
    final output =
        _output ??= (widget.outputFactory ?? PlatformAlarmOutput.new)();
    try {
      await output.playLooping(await store.locate(stored));
    } on SoundException catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(_failureMessage(e.reason))),
      );
      return;
    }
    if (!mounted) {
      await output.stop();
      return;
    }
    setState(() => _playing = true);
    _previewTimer?.cancel();
    _previewTimer = Timer(DefaultRingSoundControl.previewLength, _stopPreview);
  }

  Future<void> _stopPreview() async {
    _previewTimer?.cancel();
    _previewTimer = null;
    if (!_playing) return;
    if (mounted) setState(() => _playing = false);
    await _output?.stop();
  }

  static String _failureMessage(SoundFailure reason) => switch (reason) {
        SoundFailure.fileMissing =>
          'That song is no longer on this device. Choose it again.',
        SoundFailure.unsupportedPlatform =>
          'Songs cannot be played on this device.',
        SoundFailure.playbackFailed => 'That song could not be played.',
      };

  @override
  void dispose() {
    _previewTimer?.cancel();
    final output = _output;
    if (output != null) {
      unawaited(output.stop().whenComplete(output.dispose));
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sound = context.watch<DefaultRingSound>();
    final canPreview = !sound.isDeviceSound &&
        (widget.outputFactory != null || audioSupportedOnThisPlatform);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              sound.isDeviceSound
                  ? Icons.phone_android_rounded
                  : Icons.music_note_rounded,
              size: 18,
              color: AppColors.textSecondary,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                sound.label,
                key: const Key('default-ring-sound-label'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.body.copyWith(fontSize: 14),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        // Wrap, so at a large text scale on a narrow phone the buttons flow
        // onto a second line instead of overflowing.
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            OutlinedButton.icon(
              key: const Key('default-ring-sound-choose'),
              onPressed: _choose,
              icon: const Icon(Icons.library_music_rounded, size: 18),
              label: Text(sound.isDeviceSound ? 'Choose song' : 'Change'),
              style: _buttonStyle,
            ),
            if (canPreview)
              OutlinedButton.icon(
                key: const Key('default-ring-sound-preview'),
                onPressed: _togglePreview,
                icon: Icon(
                  _playing ? Icons.stop_rounded : Icons.play_arrow_rounded,
                  size: 18,
                ),
                label: Text(_playing ? 'Stop' : 'Hear it'),
                style: _buttonStyle,
              ),
            if (!sound.isDeviceSound)
              TextButton(
                key: const Key('default-ring-sound-reset'),
                onPressed: _useDeviceSound,
                child: const Text("Use device's sound"),
              ),
          ],
        ),
      ],
    );
  }

  static final ButtonStyle _buttonStyle = OutlinedButton.styleFrom(
    foregroundColor: AppColors.accentText,
    side: BorderSide(color: AppColors.neonBlue.withValues(alpha: 0.4)),
  );
}
