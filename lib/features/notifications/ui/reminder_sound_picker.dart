import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/domain/reminder_sound.dart';
import 'package:chronosky/domain/reminder_tone.dart';
import 'package:chronosky/features/notifications/services/device_sounds.dart';
import 'package:chronosky/features/notifications/services/notification_coordinator.dart';

/// An audio file the user picked: its path on the phone and its name.
typedef PickedAudioFile = ({String path, String name});

/// Opens the system file picker for one audio file; null if cancelled.
Future<PickedAudioFile?> pickAudioFile() async {
  final result = await FilePicker.platform.pickFiles(
    type: FileType.audio,
    allowMultiple: false,
  );
  final file = result?.files.singleOrNull;
  final path = file?.path;
  if (file == null || path == null) return null;
  return (path: path, name: file.name);
}

/// Chooses the sound reminders and deadlines notify with: a bundled tone,
/// one of the phone's own notification sounds, or a song from the user's
/// files (ADR 0013 amendment, 2026-12-23).
///
/// Ringing reminders are not affected: they play the ring sound or the
/// item's own song, chosen as an alarm's is.
class ReminderSoundPicker extends StatefulWidget {
  const ReminderSoundPicker({super.key, this.pickFile = pickAudioFile});

  /// Picks the audio file for "From files"; replaced in tests.
  final Future<PickedAudioFile?> Function() pickFile;

  @override
  State<ReminderSoundPicker> createState() => _ReminderSoundPickerState();
}

class _ReminderSoundPickerState extends State<ReminderSoundPicker> {
  static const String _custom = 'custom';

  /// Whether a sound is being chosen or copied, so the buttons wait.
  bool _busy = false;
  bool _canImport = false;

  @override
  void initState() {
    super.initState();
    final sounds = _sounds;
    if (sounds != null) {
      sounds.canImportFile().then((can) {
        if (mounted) setState(() => _canImport = can);
      });
    }
  }

  /// Null where no phone sounds are wired in (tests, hosts without them).
  DeviceSounds? get _sounds {
    try {
      final sounds = context.read<DeviceSounds>();
      return sounds.canPickPhoneSound ? sounds : null;
    } on ProviderNotFoundException {
      return null;
    }
  }

  Future<void> _choose(Future<ReminderSound?> Function() pick) async {
    final messenger = ScaffoldMessenger.of(context);
    final coordinator = context.read<NotificationCoordinator>();
    setState(() => _busy = true);
    try {
      final sound = await pick();
      if (sound != null) await coordinator.setReminderSound(sound);
    } on DeviceSoundException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickPhoneSound() {
    final current = context.read<NotificationCoordinator>().reminderSound;
    return _choose(
      () => _sounds!.pickPhoneSound(
        current: current.isCustom ? current.uri : null,
      ),
    );
  }

  Future<void> _pickFromFiles() => _choose(() async {
        final file = await widget.pickFile();
        if (file == null) return null;
        final int size;
        try {
          size = await File(file.path).length();
        } on FileSystemException {
          throw const DeviceSoundException('That file could not be read.');
        }
        if (size > ChannelDeviceSounds.maxImportBytes) {
          throw const DeviceSoundException(
            'That file is too long for a reminder. Pick a shorter clip '
            '(under 15 MB).',
          );
        }
        return _sounds!.importFile(file.path, file.name);
      });

  @override
  Widget build(BuildContext context) {
    final coordinator = context.watch<NotificationCoordinator>();
    final selected = coordinator.reminderSound;
    final phone = _sounds != null;
    final secondary = AppTextStyles.bodySmall
        .copyWith(color: AppColors.textSecondary, fontSize: 12);

    return RadioGroup<String>(
      groupValue: selected.tone?.name ?? _custom,
      onChanged: (value) {
        if (value == null || _busy) return;
        if (value == _custom) {
          // Nothing chosen yet to go back to: choose one now.
          if (!selected.isCustom) _pickPhoneSound();
          return;
        }
        coordinator.setReminderTone(ReminderTone.fromName(value));
      },
      // Transparent Material: a ListTile paints its ripple on the nearest
      // Material, and the section card is a DecoratedBox.
      child: Material(
        color: Colors.transparent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final tone in ReminderTone.values)
              RadioListTile<String>(
                key: Key('reminder-sound-${tone.name}'),
                value: tone.name,
                dense: true,
                contentPadding: EdgeInsets.zero,
                activeColor: AppColors.neonBlue,
                title: Text(
                  tone.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.body.copyWith(fontSize: 14),
                ),
                subtitle: Text(tone.description, style: secondary),
              ),
            if (phone) ...[
              RadioListTile<String>(
                key: const Key('reminder-sound-custom'),
                value: _custom,
                dense: true,
                contentPadding: EdgeInsets.zero,
                activeColor: AppColors.neonBlue,
                title: Text(
                  selected.isCustom ? selected.name : 'A sound you choose',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.body.copyWith(fontSize: 14),
                ),
                subtitle: Text(
                  'One of your phone\'s sounds, or a song from your files. '
                  'It plays once; swipe the notification away to stop a '
                  'long one.',
                  style: secondary,
                ),
              ),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  OutlinedButton.icon(
                    key: const Key('reminder-sound-phone'),
                    onPressed: _busy ? null : _pickPhoneSound,
                    icon: const Icon(Icons.library_music_rounded, size: 18),
                    label: const Text("Phone's sounds"),
                    style: _buttonStyle,
                  ),
                  if (_canImport)
                    OutlinedButton.icon(
                      key: const Key('reminder-sound-file'),
                      onPressed: _busy ? null : _pickFromFiles,
                      icon: const Icon(Icons.folder_open_rounded, size: 18),
                      label: const Text('From files'),
                      style: _buttonStyle,
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  static final ButtonStyle _buttonStyle = OutlinedButton.styleFrom(
    foregroundColor: AppColors.accentText,
    side: BorderSide(color: AppColors.neonBlue.withValues(alpha: 0.4)),
  );
}
