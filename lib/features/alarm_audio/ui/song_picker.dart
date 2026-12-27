import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:chronosky/features/alarm_audio/services/audio_store.dart';
import 'package:chronosky/features/alarm_audio/state/default_ring_sound.dart';
import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/domain/reminder_style.dart';

/// A song the user picked, as stored and as named on their device.
typedef PickedSong = ({String stored, String name});

/// Lets the user pick a song from the device and copies it into app storage.
///
/// Returns null when the user cancels or the file cannot be used, having
/// already said why. Copied rather than remembered by path: `file_picker`
/// hands back a path into the app's cache, which Android empties when it
/// wants space, and the ringer resolves the stored relative path against the
/// documents directory — see `AudioStore`.
Future<PickedSong?> pickSong(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  final store = context.read<AudioStore>();

  final FilePickerResult? result;
  try {
    result = await FilePicker.platform.pickFiles(
      type: FileType.audio,
      allowMultiple: false,
    );
  } catch (e) {
    messenger.showSnackBar(
      const SnackBar(content: Text('Could not open the file picker.')),
    );
    return null;
  }
  if (result == null || result.files.isEmpty) return null;

  final file = result.files.single;
  final sourcePath = file.path;
  if (sourcePath == null) {
    messenger.showSnackBar(
      const SnackBar(content: Text('That file could not be read.')),
    );
    return null;
  }
  try {
    return (stored: await store.save(File(sourcePath)), name: file.name);
  } on AudioStoreException catch (e) {
    messenger.showSnackBar(
      SnackBar(content: Text(audioStoreFailureMessage(e.reason))),
    );
    return null;
  }
}

/// The song an alarm, timer or ringing reminder plays: the app's default
/// ring sound (Profile → Ring sound) unless one is picked for this item.
class SongField extends StatefulWidget {
  const SongField({
    super.key,
    required this.stored,
    required this.onChanged,
  });

  /// As `AudioStore` stored it; empty for the app's default ring sound.
  final String stored;
  final ValueChanged<String> onChanged;

  @override
  State<SongField> createState() => _SongFieldState();
}

class _SongFieldState extends State<SongField> {
  /// The name of a song picked in this session. A stored song is named by
  /// its content hash, so once saved it reads as "Your song".
  String? _pickedName;

  Future<void> _pick() async {
    final song = await pickSong(context);
    if (song == null || !mounted) return;
    setState(() => _pickedName = song.name);
    widget.onChanged(song.stored);
  }

  @override
  Widget build(BuildContext context) {
    final hasSong = widget.stored.isNotEmpty;
    // Nullable lookup: a host without the setting (a test, an old screen)
    // still names the sound it will actually get.
    final defaultLabel =
        context.watch<DefaultRingSound?>()?.label ?? "Device's alarm sound";
    final label =
        !hasSong ? 'Default · $defaultLabel' : (_pickedName ?? 'Your song');
    return Row(
      children: [
        const Icon(Icons.music_note_rounded, size: 18, color: Colors.white70),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          flex: 3,
          child: Text(
            label,
            key: const Key('song-field-label'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.bodySmall,
          ),
        ),
        if (hasSong)
          IconButton(
            key: const Key('song-field-clear'),
            tooltip: 'Use the default ring sound',
            icon: const Icon(Icons.close_rounded, size: 18),
            onPressed: () {
              setState(() => _pickedName = null);
              widget.onChanged('');
            },
          ),
        // Flexible, so at a large text scale on a narrow phone the button
        // shrinks and ellipsizes instead of pushing the row off screen.
        Flexible(
          flex: 2,
          child: TextButton(
            key: const Key('song-field-pick'),
            onPressed: _pick,
            child: Text(
              hasSong ? 'Change' : 'Choose song',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
    );
  }
}

/// Notify or Ring for a task's reminder, and the song when it rings.
class ReminderStylePicker extends StatelessWidget {
  const ReminderStylePicker({
    super.key,
    required this.style,
    required this.sound,
    required this.onChanged,
  });

  final ReminderStyle style;
  final String sound;
  final void Function(ReminderStyle style, String sound) onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SegmentedButton<ReminderStyle>(
          key: const Key('reminder-style'),
          showSelectedIcon: false,
          segments: [
            for (final s in ReminderStyle.values)
              ButtonSegment(
                value: s,
                icon: Icon(
                  s == ReminderStyle.ring
                      ? Icons.alarm_rounded
                      : Icons.notifications_rounded,
                  size: 16,
                ),
                label: Text(s.label),
              ),
          ],
          selected: {style},
          onSelectionChanged: (picked) => onChanged(picked.single, sound),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          style.description,
          style:
              AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
        ),
        if (style == ReminderStyle.ring)
          SongField(
            stored: sound,
            onChanged: (stored) => onChanged(style, stored),
          ),
      ],
    );
  }
}
