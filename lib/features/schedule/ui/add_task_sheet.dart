import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import 'package:chronosky/features/schedule/ui/task_form_fields.dart';
import 'package:chronosky/core/result.dart';
import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/design_system/strings.dart';
import 'package:chronosky/features/alarm_audio/ui/song_picker.dart';
import 'package:chronosky/features/schedule/data/task_model.dart';
import 'package:chronosky/domain/clock_time.dart';
import 'package:chronosky/domain/reminder_lead.dart';
import 'package:chronosky/domain/reminder_style.dart';
import 'package:chronosky/features/analytics/services/intelligence_service.dart';
import 'package:chronosky/features/analytics/state/analytics_provider.dart';
import 'package:chronosky/features/settings/state/settings_provider.dart';

enum _TaskDateMode { exactDate, weekdays }

class AddTaskSheet extends StatefulWidget {
  final Function(Task, DateTime) onAdd;
  final Function(Task, List<DateTime>)? onAddToDates;
  final Function(Task)? onUpdate;
  final Task? editingTask;
  final DateTime? defaultDate;
  final List<DateTime> availableDates;
  final bool showDateControls;
  final String? submitLabel;

  const AddTaskSheet({
    super.key,
    required this.onAdd,
    this.onAddToDates,
    this.onUpdate,
    this.editingTask,
    this.defaultDate,
    this.availableDates = const [],
    this.showDateControls = true,
    this.submitLabel,
  });

  @override
  State<AddTaskSheet> createState() => _AddTaskSheetState();
}

class _AddTaskSheetState extends State<AddTaskSheet> {
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _costCtrl = TextEditingController(text: '0.0');
  late DateTime _selectedDate;
  late _TaskDateMode _dateMode;
  late Set<int> _selectedWeekdays;
  String _startTime = '09:00';
  String _endTime = '10:00';
  TaskType _selectedType = TaskType.work;
  TaskPriority _selectedPriority = TaskPriority.medium;
  TaskEnergyLevel _selectedEnergy = TaskEnergyLevel.medium;
  bool _reminderEnabled = false;
  int _reminderLead = defaultReminderLeadMinutes;
  ReminderStyle _reminderStyle = ReminderStyle.notify;
  String _reminderSound = '';
  bool _endReminderEnabled = false;
  int _endReminderLead = 0;
  String? _formError;

  final _intelService = IntelligenceService();

  bool get _isEditing => widget.editingTask != null;

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.defaultDate ?? DateTime.now();
    _dateMode = _TaskDateMode.exactDate;
    _selectedWeekdays = {_weekdayIndex(_selectedDate)};

    if (_isEditing) {
      final t = widget.editingTask!;
      _titleCtrl.text = t.title;
      _descCtrl.text = t.description;
      _costCtrl.text = t.estimatedCost.toString();
      _startTime = t.startTime;
      _endTime = t.endTime;
      _selectedType = t.type;
      _selectedPriority = t.priority;
      _selectedEnergy = t.energyLevel;
      _reminderEnabled = t.reminderEnabled;
      _reminderLead = t.reminderLeadMinutes;
      _reminderStyle = t.reminderStyle;
      _reminderSound = t.reminderSound;
      _endReminderEnabled = t.endReminderEnabled;
      _endReminderLead = t.endReminderLeadMinutes;
    } else {
      // A new task starts from the global default. Read without listening:
      // changing the default mid-edit must not move the chips under the
      // user's finger, and an existing task keeps its own stored value.
      _reminderLead = Provider.of<SettingsProvider>(context, listen: false)
          .defaultLeadMinutes;
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _costCtrl.dispose();
    super.dispose();
  }

  void _suggestOptimalTime() {
    final analytics = Provider.of<AnalyticsProvider>(context, listen: false);
    final peaks = analytics.energyPeaks;
    final suggestion = _intelService.recommendTime(_selectedEnergy, peaks);

    setState(() {
      _startTime = suggestion;
      final hour = ClockTime.tryParse(suggestion)?.hour ?? 9;
      _endTime = '${((hour + 1) % 24).toString().padLeft(2, '0')}:00';
    });
  }

  static DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  static int _weekdayIndex(DateTime date) => date.weekday - 1;

  List<DateTime> get _availableDates {
    final dates = widget.availableDates.isNotEmpty
        ? widget.availableDates
        : List.generate(7, (i) => _selectedDate.add(Duration(days: i)));

    final unique = <String, DateTime>{};
    for (final date in dates) {
      final normalized = _dateOnly(date);
      unique['${normalized.year}-${normalized.month}-${normalized.day}'] =
          normalized;
    }

    final sorted = unique.values.toList()..sort((a, b) => a.compareTo(b));
    return sorted;
  }

  List<DateTime> get _selectedRepeatDates => _availableDates
      .where((date) => _selectedWeekdays.contains(_weekdayIndex(date)))
      .toList();

  @override
  Widget build(BuildContext context) {
    final pagePadding = AppResponsive.pagePadding(context);
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
        ),
        padding: EdgeInsets.fromLTRB(
          pagePadding,
          AppSpacing.lg,
          pagePadding,
          AppSpacing.lg,
        ),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeader(),
              const SizedBox(height: 20),
              _buildTextFields(),
              const SizedBox(height: 16),
              if (widget.showDateControls && !_isEditing) ...[
                _buildDateOptions(),
                const SizedBox(height: 16),
              ],
              _buildTimePickers(),
              const SizedBox(height: 16),
              _buildCostField(),
              const SizedBox(height: 16),
              CategoryPicker(
                selected: _selectedType,
                onSelected: (t) => setState(() => _selectedType = t),
              ),
              const SizedBox(height: 16),
              PriorityPicker(
                selected: _selectedPriority,
                onSelected: (p) => setState(() => _selectedPriority = p),
              ),
              const SizedBox(height: 16),
              EnergyPicker(
                selected: _selectedEnergy,
                onSelected: (e) => setState(() => _selectedEnergy = e),
                onSuggestTime: _suggestOptimalTime,
              ),
              const SizedBox(height: 16),
              _buildReminderSelector(),
              if (_formError != null) ...[
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      color: Colors.redAccent,
                      size: 16,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _formError!,
                        style: const TextStyle(
                          color: Colors.redAccent,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 24),
              _buildSubmitButton(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // Expanded + ellipsis: the close button must never be pushed off the
        // edge by the title, which is what happened at 320px once the text
        // scale reached 1.3.
        Expanded(
          child: Text(
            _isEditing ? 'Edit Task' : 'New Task',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        IconButton(
          onPressed: () => Navigator.pop(context),
          tooltip: 'Close',
          icon: const Icon(Icons.close, color: AppColors.textSecondary),
        ),
      ],
    );
  }

  Widget _buildTextFields() {
    return Column(
      children: [
        TextField(
          controller: _titleCtrl,
          autofocus: !_isEditing,
          style: const TextStyle(color: Colors.white, fontSize: 18),
          decoration: const InputDecoration(
            hintText: 'What needs to be done?',
            hintStyle: TextStyle(color: AppColors.textTertiary),
            border: InputBorder.none,
          ),
        ),
        const Divider(color: Colors.white10),
        TextField(
          controller: _descCtrl,
          style: const TextStyle(color: Colors.white70, fontSize: 14),
          maxLines: 2,
          decoration: const InputDecoration(
            hintText: 'Add a description (optional)',
            hintStyle: TextStyle(color: Colors.white12),
            border: InputBorder.none,
          ),
        ),
        const Divider(color: Colors.white10),
      ],
    );
  }

  Widget _buildDateOptions() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'SCHEDULE',
          style: TextStyle(
            fontSize: AppTextStyles.minFontSize,
            color: Colors.grey,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            final stack = constraints.maxWidth < 360;
            final exact = DateModeButton(
              label: 'Exact date',
              icon: Icons.event_rounded,
              selected: _dateMode == _TaskDateMode.exactDate,
              onTap: () => setState(() => _dateMode = _TaskDateMode.exactDate),
            );
            final weekdays = DateModeButton(
              label: 'Weekdays',
              icon: Icons.date_range_rounded,
              selected: _dateMode == _TaskDateMode.weekdays,
              onTap: () => setState(() => _dateMode = _TaskDateMode.weekdays),
            );

            if (stack) {
              return Column(
                children: [
                  exact,
                  const SizedBox(height: AppSpacing.sm),
                  weekdays,
                ],
              );
            }

            return Row(
              children: [
                Expanded(child: exact),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: weekdays),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        if (_dateMode == _TaskDateMode.exactDate) _buildDatePicker(),
        if (_dateMode == _TaskDateMode.weekdays) _buildWeekdayPicker(),
      ],
    );
  }

  Widget _buildDatePicker() {
    return InkWell(
      onTap: () async {
        final d = await showDatePicker(
          context: context,
          initialDate: _selectedDate,
          firstDate: DateTime.now().subtract(const Duration(days: 365)),
          lastDate: DateTime.now().add(const Duration(days: 365)),
        );
        if (d != null) {
          setState(() {
            _selectedDate = d;
            _selectedWeekdays = {_weekdayIndex(d)};
          });
        }
      },
      child: PickerRow(
        icon: Icons.calendar_today_rounded,
        label: 'DATE',
        value: DateFormat('EEE, MMM d').format(_selectedDate),
      ),
    );
  }

  Widget _buildWeekdayPicker() {
    const labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final selectedDates = _selectedRepeatDates;
    final summary = selectedDates.isEmpty
        ? 'Choose at least one day'
        : selectedDates
            .map((date) => DateFormat('EEE, MMM d').format(date))
            .join(', ');

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              QuickDayButton(
                label: 'Weekdays',
                onTap: () => setState(
                  () => _selectedWeekdays = {0, 1, 2, 3, 4},
                ),
              ),
              QuickDayButton(
                label: 'Every day',
                onTap: () => setState(
                  () => _selectedWeekdays = {0, 1, 2, 3, 4, 5, 6},
                ),
              ),
              QuickDayButton(
                label: 'Clear',
                onTap: () => setState(_selectedWeekdays.clear),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: List.generate(7, (i) {
              final isSelected = _selectedWeekdays.contains(i);
              return Expanded(
                child: GestureDetector(
                  onTap: () => setState(
                    () => isSelected
                        ? _selectedWeekdays.remove(i)
                        : _selectedWeekdays.add(i),
                  ),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.neonBlue
                          : Colors.white.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isSelected
                            ? Colors.white.withValues(alpha: 0.18)
                            : Colors.white.withValues(alpha: 0.04),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      labels[i],
                      style: TextStyle(
                        fontSize: AppTextStyles.minFontSize,
                        fontWeight: FontWeight.bold,
                        color: isSelected ? Colors.white : Colors.grey,
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 10),
          Text(
            summary,
            style: TextStyle(
              color: selectedDates.isEmpty
                  ? Colors.redAccent
                  : AppColors.textSecondary,
              fontSize: 12,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildTimePickers() {
    return Column(
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final stack = constraints.maxWidth < 340;
            final start = InkWell(
              onTap: () => _pickTime(true),
              child: PickerRow(
                icon: Icons.access_time_rounded,
                label: 'START',
                value: _startTime,
              ),
            );
            final end = InkWell(
              onTap: () => _pickTime(false),
              child: PickerRow(
                icon: Icons.access_time_filled_rounded,
                label: 'END',
                value: _endTime,
              ),
            );
            if (stack) {
              return Column(
                children: [
                  start,
                  const SizedBox(height: AppSpacing.sm),
                  end,
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: start),
                const SizedBox(width: 12),
                Expanded(child: end),
              ],
            );
          },
        ),
      ],
    );
  }

  Future<void> _pickTime(bool isStart) async {
    // Seeded from the value being edited, not from a fixed 09:00. Opening the
    // dial on a time the task does not have makes every edit look like the
    // time was lost, and quietly invites the user to confirm 09:00 over a
    // start time they never changed.
    final current = ClockTime.tryParse(isStart ? _startTime : _endTime);
    final t = await showTimePicker(
      context: context,
      initialTime: current == null
          ? const TimeOfDay(hour: 9, minute: 0)
          : TimeOfDay(hour: current.hour, minute: current.minute),
    );
    if (t != null) {
      setState(() {
        _formError = null;
        final f =
            '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
        if (isStart) {
          _startTime = f;
        } else {
          _endTime = f;
        }
      });
    }
  }

  Widget _buildCostField() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.attach_money_rounded,
            color: AppColors.health,
            size: 18,
          ),
          const SizedBox(width: 12),
          const Text(
            'EST. COST',
            style: TextStyle(
              fontSize: AppTextStyles.minFontSize,
              color: Colors.grey,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: _costCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
              decoration: const InputDecoration(
                hintText: '0.00',
                hintStyle: TextStyle(color: AppColors.textTertiary),
                border: InputBorder.none,
                isDense: true,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Arms a reminder at creation time, rather than making the user save the
  /// task and then reopen it.
  ///
  /// Permission is deliberately *not* requested here: the task does not exist
  /// yet, so a system prompt would be about something the user cannot see.
  /// `ReminderControl` on the saved task asks at the moment the request has a
  /// visible reason. Until then this is a stated intention, and the Schedule
  /// tab's banner reports it if the OS would drop it.
  Widget _buildReminderSelector() {
    final title =
        _titleCtrl.text.trim().isEmpty ? 'this task' : _titleCtrl.text.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _reminderRow(
          heading: 'REMIND ME BEFORE IT STARTS',
          switchKey: const Key('sheet-reminder-start'),
          semantics: AppStrings.reminderToggleLabel(
            taskTitle: title,
            enabled: _reminderEnabled,
            leadMinutes: _reminderLead,
          ),
          on: _reminderEnabled,
          onToggle: (v) => setState(() => _reminderEnabled = v),
          lead: _reminderLead,
          leadLabel: AppStrings.reminderLeadLabel,
          onLead: (m) => setState(() => _reminderLead = m),
        ),
        const SizedBox(height: 8),
        _reminderRow(
          heading: 'REMIND ME BEFORE IT ENDS',
          switchKey: const Key('sheet-reminder-end'),
          semantics: _endReminderEnabled
              ? 'End reminder on, '
                  '${AppStrings.endReminderLeadLabel(_endReminderLead).toLowerCase()}, '
                  'for $title'
              : 'End reminder off for $title',
          on: _endReminderEnabled,
          onToggle: (v) => setState(() => _endReminderEnabled = v),
          lead: _endReminderLead,
          leadLabel: AppStrings.endReminderLeadLabel,
          onLead: (m) => setState(() => _endReminderLead = m),
        ),
        if (_reminderEnabled || _endReminderEnabled) ...[
          const SizedBox(height: 12),
          ReminderStylePicker(
            style: _reminderStyle,
            sound: _reminderSound,
            onChanged: (style, sound) => setState(() {
              _reminderStyle = style;
              _reminderSound = sound;
            }),
          ),
        ],
      ],
    );
  }

  /// One of the two reminders: a heading with its switch, and its lead
  /// times while it is on.
  Widget _reminderRow({
    required String heading,
    required Key switchKey,
    required String semantics,
    required bool on,
    required ValueChanged<bool> onToggle,
    required int lead,
    required String Function(int) leadLabel,
    required ValueChanged<int> onLead,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                heading,
                style: const TextStyle(
                  fontSize: AppTextStyles.minFontSize,
                  color: Colors.grey,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            Semantics(
              label: semantics,
              child: Switch(key: switchKey, value: on, onChanged: onToggle),
            ),
          ],
        ),
        if (on)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final minutes in reminderLeadChoices)
                ChoiceChip(
                  label: Text(
                    leadLabel(minutes),
                    style: const TextStyle(fontSize: AppTextStyles.minFontSize),
                  ),
                  selected: lead == minutes,
                  onSelected: (selected) {
                    if (selected) onLead(minutes);
                  },
                ),
            ],
          ),
      ],
    );
  }

  Widget _buildSubmitButton() {
    return ElevatedButton(
      onPressed: () {
        if (_titleCtrl.text.trim().isEmpty) {
          setState(() => _formError = 'Please enter a title.');
          return;
        }
        if (_startTime == _endTime) {
          setState(
            () =>
                _formError = 'End time must be different from the start time.',
          );
          return;
        }
        if (!_isEditing &&
            widget.showDateControls &&
            _dateMode == _TaskDateMode.weekdays &&
            _selectedRepeatDates.isEmpty) {
          setState(() => _formError = 'Please select at least one day.');
          return;
        }
        final estimatedCost = double.tryParse(_costCtrl.text.trim())
                ?.clamp(0.0, double.maxFinite) ??
            0.0;

        // The model validates rather than the form: the invariants live with
        // the type, and unlike the constructor's asserts these survive into
        // release builds. Anything rejected here is shown in the existing
        // form error line instead of being persisted.
        final built = Task.create(
          id: _isEditing ? widget.editingTask!.id : const Uuid().v4(),
          title: _titleCtrl.text.trim(),
          startTime: _startTime,
          endTime: _endTime,
          type: _selectedType,
          priority: _selectedPriority,
          energyLevel: _selectedEnergy,
          estimatedCost: estimatedCost,
          actualCost: _isEditing ? widget.editingTask!.actualCost : 0.0,
          description: _descCtrl.text.trim(),
          completed: _isEditing ? widget.editingTask!.completed : false,
          reminderEnabled: _reminderEnabled,
          reminderLeadMinutes: _reminderLead,
          reminderStyle: _reminderStyle,
          reminderSound: _reminderSound,
          endReminderEnabled: _endReminderEnabled,
          endReminderLeadMinutes: _endReminderLead,
        );
        if (built is Failure<Task>) {
          setState(() => _formError = built.failure.message);
          return;
        }
        final t = (built as Success<Task>).value;

        if (_isEditing) {
          widget.onUpdate?.call(t);
        } else if (widget.showDateControls &&
            _dateMode == _TaskDateMode.weekdays) {
          final dates = _selectedRepeatDates;
          if (widget.onAddToDates != null) {
            widget.onAddToDates!(t, dates);
          } else {
            for (var i = 0; i < dates.length; i++) {
              final task = i == 0 ? t : t.copyWith(id: const Uuid().v4());
              widget.onAdd(task, dates[i]);
            }
          }
        } else {
          widget.onAdd(t, _selectedDate);
        }
        Navigator.pop(context);
      },
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.action,
        foregroundColor: AppColors.onAction,
        padding: const EdgeInsets.symmetric(vertical: 16),
      ),
      child: Text(
        widget.submitLabel ?? (_isEditing ? 'SAVE CHANGES' : 'CREATE TASK'),
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
    );
  }
}
