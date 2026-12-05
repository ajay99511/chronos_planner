import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';

import 'dart:io';

import 'package:chronosky/domain/repeat_days.dart';
import 'package:chronosky/core/services/alarm_output.dart';
import 'package:chronosky/core/services/audio_store.dart';
import 'package:chronosky/core/services/notification_coordinator.dart';
import 'package:chronosky/core/theme/app_theme.dart';
import 'package:chronosky/providers/todo_provider.dart';
import 'package:chronosky/data/models/todo_item_model.dart' as domain;
import 'package:chronosky/ui/widgets/repeat_days_picker.dart';

/// Bottom sheet dialog for creating Notes, Timers, Alarms, or Lists.
///
/// Displays a segmented tab bar (Note | Timer | Alarm | List) and shows
/// the appropriate form inputs for each item type.
class NewItemSheet extends StatefulWidget {
  /// Which tab to open initially: 0 = Note, 1 = Timer, 2 = Alarm, 3 = List
  final int initialTab;

  const NewItemSheet({super.key, this.initialTab = 0});

  static Future<void> show(BuildContext context, {int initialTab = 0}) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => NewItemSheet(initialTab: initialTab),
    );
  }

  @override
  State<NewItemSheet> createState() => _NewItemSheetState();
}

class _NewItemSheetState extends State<NewItemSheet> {
  late int _selectedTab;

  // Shared
  final _titleController = TextEditingController();
  final _descController = TextEditingController();

  // Timer
  final _durationController = TextEditingController(text: '25');
  String? _audioFilePath;
  String? _audioFileName;

  // Alarm
  DateTime? _alarmDate;
  TimeOfDay? _alarmTime;
  RepeatDays _alarmRepeat = RepeatDays.never;

  // List
  final List<String> _checklistItems = [];
  final _checklistController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.initialTab;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _durationController.dispose();
    _checklistController.dispose();
    super.dispose();
  }

  Future<void> _pickAudioFile() async {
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
      return;
    }
    if (result == null || result.files.isEmpty) return;

    final sourcePath = result.files.single.path;
    if (sourcePath == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('That file could not be read.')),
      );
      return;
    }

    // Copied into app storage rather than remembered by path. `file_picker`
    // hands back a path into the app's *cache*, which Android empties
    // whenever it wants space — so storing the path alone gives a sound that
    // works today and is silently gone next week.
    try {
      final stored = await store.save(File(sourcePath));
      if (!mounted) return;
      setState(() {
        _audioFilePath = stored;
        _audioFileName = result!.files.single.name;
      });
    } on AudioStoreException catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(audioStoreFailureMessage(e.reason))),
      );
    }
  }

  void _addChecklistItem() {
    final text = _checklistController.text.trim();
    if (text.isNotEmpty) {
      setState(() {
        _checklistItems.add(text);
        _checklistController.clear();
      });
    }
  }

  void _removeChecklistItem(int index) {
    setState(() {
      _checklistItems.removeAt(index);
    });
  }

  Future<void> _save() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Title cannot be empty')),
      );
      return;
    }

    final provider = context.read<TodoProvider>();
    final desc = _descController.text.trim();

    // Awaited, not fire-and-forget: a rejected write sets `errorMessage` on
    // the provider, and the sheet used to close over the top of it -- so a
    // save that failed looked exactly like one that worked.
    var createdAlarm = false;
    switch (_selectedTab) {
      case 0: // Note
        await provider.addNote(title, description: desc);
        break;
      case 1: // Timer
        final duration = int.tryParse(_durationController.text.trim()) ?? 25;
        await provider.addTimer(
          title,
          description: desc,
          durationMinutes: duration,
          audioFilePath: _audioFilePath ?? '',
        );
        break;
      case 2: // Alarm
        final repeats = _alarmRepeat.isNotEmpty;
        // A repeating alarm needs only a time: it starts from today.
        final date = _alarmDate ?? (repeats ? DateTime.now() : null);
        final time = _alarmTime;
        if (date == null || time == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                repeats
                    ? 'Pick a time for the alarm'
                    : 'Pick a date and time for the alarm',
              ),
            ),
          );
          return;
        }
        final scheduledAt = DateTime(
          date.year, date.month, date.day, time.hour, time.minute,
        );
        if (!repeats && !scheduledAt.isAfter(DateTime.now())) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Alarm time must be in the future')),
          );
          return;
        }
        await provider.addAlarm(
          title,
          description: desc,
          scheduledAt: scheduledAt,
          audioFilePath: _audioFilePath ?? '',
          repeatDays: _alarmRepeat.mask,
        );
        createdAlarm = true;
        break;
      case 3: // List
        final checklist = _checklistItems
            .map((text) => domain.ChecklistItem(text: text))
            .toList();
        await provider.addList(title, description: desc, checklist: checklist);
        break;
    }
    if (!mounted) return;

    final error = provider.errorMessage;
    if (error != null) {
      // Left open on purpose, so the user does not lose what they typed to a
      // failure they had no part in.
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error)),
      );
      return;
    }

    if (createdAlarm) {
      // Permission is asked for here, not at launch: this is the first moment
      // the request has a visible reason behind it, and on Android a denial is
      // effectively permanent -- a prompt the user cannot explain is the one
      // they dismiss. The alarm is already saved, so a refusal costs delivery,
      // not their work.
      await _requestDeliveryPermission();
      return;
    }
    Navigator.pop(context);
  }

  /// Closes the sheet, then prompts for notification permission if the OS
  /// would currently drop the alarm.
  ///
  /// Closes first so the saved alarm is visible behind the system dialog:
  /// the prompt is about an alarm that now exists, which is the whole point
  /// of asking here. [ScaffoldMessenger] is captured before the pop because
  /// this widget's own context is defunct afterwards.
  Future<void> _requestDeliveryPermission() async {
    final messenger = ScaffoldMessenger.of(context);
    final coordinator = context.read<NotificationCoordinator>();
    Navigator.pop(context);

    final granted = await coordinator.ensureNotificationPermission();
    if (granted) return;
    messenger.showSnackBar(
      const SnackBar(
        content: Text(
          'Alarm saved, but notifications are off so it will not go off. '
          'Enable them in system settings.',
        ),
        duration: Duration(seconds: 6),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        decoration: const BoxDecoration(
          color: AppColors.background,
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
          border: Border(
            top: BorderSide(color: Colors.white10),
            left: BorderSide(color: Colors.white10),
            right: BorderSide(color: Colors.white10),
          ),
        ),
        child: SingleChildScrollView(
          child: Padding(
            padding: AppResponsive.screenPadding(context),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('New Item', style: AppTextStyles.heading3),
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: const Icon(
                        Icons.close,
                        color: Colors.white54,
                        size: 24,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                // Tab selector
                _buildTabSelector(),
                const SizedBox(height: AppSpacing.lg),

                // Title
                TextField(
                  controller: _titleController,
                  style: AppTextStyles.heading3
                      .copyWith(color: AppColors.textSecondary),
                  decoration: InputDecoration(
                    hintText: _tabHintTitle,
                    hintStyle:
                        AppTextStyles.heading3.copyWith(color: Colors.white24),
                    border: InputBorder.none,
                  ),
                  autofocus: true,
                ),

                // Description (for Timer & List)
                if (_selectedTab == 0)
                  TextField(
                    controller: _descController,
                    style: AppTextStyles.body.copyWith(height: 1.5),
                    decoration: InputDecoration(
                      hintText: 'Write your note here...',
                      hintStyle:
                          AppTextStyles.body.copyWith(color: Colors.white24),
                      border: InputBorder.none,
                    ),
                    maxLines: 5,
                    minLines: 3,
                  )
                else
                  TextField(
                    controller: _descController,
                    style: AppTextStyles.body.copyWith(height: 1.5),
                    decoration: InputDecoration(
                      hintText: 'Add description or context...',
                      hintStyle:
                          AppTextStyles.body.copyWith(color: Colors.white24),
                      border: InputBorder.none,
                    ),
                    maxLines: 3,
                    minLines: 1,
                  ),

                // Type-specific fields
                if (_selectedTab == 1) ..._buildTimerFields(),
                if (_selectedTab == 2) ..._buildAlarmFields(),
                if (_selectedTab == 3) ..._buildListFields(),

                const SizedBox(height: AppSpacing.lg),

                // Save button
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _save,
                    child: Text(
                      _saveLabel,
                      style: AppTextStyles.button
                          .copyWith(fontWeight: FontWeight.w900),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String get _tabHintTitle {
    switch (_selectedTab) {
      case 0:
        return 'Note Title';
      case 1:
        return 'Focus Session Title';
      case 2:
        return 'Alarm Title';
      case 3:
        return 'List Title';
      default:
        return 'Title';
    }
  }

  String get _saveLabel {
    switch (_selectedTab) {
      case 0:
        return 'Save Note';
      case 1:
        return 'Save Timer';
      case 2:
        return 'Save Alarm';
      case 3:
        return 'Save List';
      default:
        return 'Save';
    }
  }

  Widget _buildTabSelector() {
    const tabs = [
      (icon: Icons.description_outlined, label: 'Note'),
      (icon: Icons.timer_outlined, label: 'Timer'),
      (icon: Icons.alarm_outlined, label: 'Alarm'),
      (icon: Icons.checklist_outlined, label: 'List'),
    ];

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: Colors.white10),
      ),
      padding: const EdgeInsets.all(4),
      child: Row(
        mainAxisSize: MainAxisSize.max,
        children: List.generate(tabs.length, (i) {
          final isSelected = _selectedTab == i;
          return Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _selectedTab = i),
              child: AnimatedContainer(
                duration: AppAnimDurations.fast,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color:
                      isSelected ? AppColors.surfaceLight : Colors.transparent,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      tabs[i].icon,
                      size: 16,
                      color:
                          isSelected ? Colors.white : AppColors.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      tabs[i].label,
                      style: AppTextStyles.body.copyWith(
                        color:
                            isSelected ? Colors.white : AppColors.textSecondary,
                        fontWeight:
                            isSelected ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  List<Widget> _buildTimerFields() {
    return [
      const Divider(color: Colors.white10, height: 32),
      Text(
        'Duration (minutes)',
        style: AppTextStyles.subtitle,
      ),
      const SizedBox(height: AppSpacing.sm),
      Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: Colors.white10),
        ),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        child: TextField(
          controller: _durationController,
          keyboardType: TextInputType.number,
          style: AppTextStyles.body,
          decoration: const InputDecoration(border: InputBorder.none),
        ),
      ),
      const SizedBox(height: AppSpacing.lg),
      Text(
        'Background Audio (Optional)',
        style: AppTextStyles.subtitle,
      ),
      const SizedBox(height: AppSpacing.sm),
      _buildAudioPicker(),
    ];
  }

  List<Widget> _buildAlarmFields() {
    final date = _alarmDate;
    final time = _alarmTime;
    return [
      const Divider(color: Colors.white10, height: 32),
      Text(
        _alarmRepeat.isEmpty ? 'Alarm Date & Time' : 'Alarm Time',
        style: AppTextStyles.subtitle,
      ),
      const SizedBox(height: AppSpacing.sm),
      Row(
        children: [
          Expanded(
            child: _AlarmPickerButton(
              icon: Icons.calendar_today_rounded,
              label: date != null
                  ? DateFormat('EEE, MMM d, yyyy').format(date)
                  : 'Pick date',
              onTap: _pickAlarmDate,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: _AlarmPickerButton(
              icon: Icons.access_time_rounded,
              label: time != null ? time.format(context) : 'Pick time',
              onTap: _pickAlarmTime,
            ),
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.lg),
      Text('Repeat', style: AppTextStyles.subtitle),
      const SizedBox(height: AppSpacing.sm),
      RepeatDaysPicker(
        value: _alarmRepeat,
        onChanged: (days) => setState(() => _alarmRepeat = days),
      ),
      const SizedBox(height: AppSpacing.lg),
      Text(
        'Alarm Sound (Optional)',
        style: AppTextStyles.subtitle,
      ),
      const SizedBox(height: AppSpacing.sm),
      _buildAudioPicker(),
    ];
  }

  Future<void> _pickAlarmDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _alarmDate ?? now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => _alarmDate = picked);
  }

  Future<void> _pickAlarmTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _alarmTime ?? TimeOfDay.now(),
    );
    if (picked != null) setState(() => _alarmTime = picked);
  }

  Widget _buildAudioPicker() {
    // just_audio declares no Windows or Linux implementation (see
    // docs/decisions/0009), so a picker there advertises something the app
    // cannot deliver. Say so rather than collect a path that will never play.
    if (!audioSupportedOnThisPlatform) {
      return Row(
        children: [
          const Icon(
            Icons.volume_off_rounded,
            size: 18,
            color: AppColors.textSecondary,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'A custom sound is not supported on this platform. '
              'Alarms still arrive as a notification.',
              style: AppTextStyles.bodySmall,
            ),
          ),
        ],
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final button = GestureDetector(
          onTap: _pickAudioFile,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: Colors.white10),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.music_note,
                  size: 18,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 8),
                Text(
                  'Select Local Audio',
                  style: AppTextStyles.body
                      .copyWith(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        );
        final fileLabel = Text(
          _audioFileName ?? 'No file selected',
          style: AppTextStyles.bodySmall,
          overflow: TextOverflow.ellipsis,
        );
        if (constraints.maxWidth < 380) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              button,
              const SizedBox(height: AppSpacing.sm),
              fileLabel,
            ],
          );
        }
        return Row(
          children: [
            button,
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: fileLabel),
          ],
        );
      },
    );
  }

  List<Widget> _buildListFields() {
    return [
      const Divider(color: Colors.white10, height: 32),
      Text('Checklist Items', style: AppTextStyles.subtitle),
      const SizedBox(height: AppSpacing.sm),
      ..._checklistItems.asMap().entries.map((entry) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            children: [
              const Icon(
                Icons.check_box_outline_blank,
                size: 18,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(entry.value, style: AppTextStyles.body),
              ),
              GestureDetector(
                onTap: () => _removeChecklistItem(entry.key),
                child: const Icon(
                  Icons.close,
                  size: 16,
                  color: Colors.white38,
                ),
              ),
            ],
          ),
        );
      }),
      Row(
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: Colors.white10),
              ),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: TextField(
                controller: _checklistController,
                style: AppTextStyles.body,
                decoration: InputDecoration(
                  hintText: 'Add new item...',
                  hintStyle: AppTextStyles.body.copyWith(color: Colors.white24),
                  border: InputBorder.none,
                ),
                onSubmitted: (_) => _addChecklistItem(),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          GestureDetector(
            onTap: _addChecklistItem,
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: Colors.white10),
              ),
              child: const Icon(Icons.add, color: Colors.white54, size: 20),
            ),
          ),
        ],
      ),
    ];
  }
}

class _AlarmPickerButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _AlarmPickerButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: Colors.white10),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: AppColors.textSecondary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
