import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/design_system/strings.dart';
import 'package:chronosky/features/notifications/ui/notification_permission_banner.dart';
import 'package:chronosky/features/schedule/data/day_plan_model.dart';
import 'package:chronosky/features/schedule/data/task_model.dart';
import 'package:chronosky/features/schedule/state/schedule_state_provider.dart';
import 'package:chronosky/features/schedule/ui/add_task_sheet.dart';
import 'package:chronosky/features/schedule/ui/day_complete_celebration.dart';
import 'package:chronosky/features/schedule/ui/day_selector_strip.dart';
import 'package:chronosky/features/schedule/ui/calendar_event_sheet.dart';
import 'package:chronosky/features/schedule/ui/calendar_events.dart';
import 'package:chronosky/features/schedule/ui/deadline_chips.dart';
import 'package:chronosky/features/schedule/ui/schedule_backdrop.dart';
import 'package:chronosky/features/schedule/ui/schedule_header.dart';
import 'package:chronosky/features/schedule/ui/schedule_task_detail.dart';
import 'package:chronosky/features/schedule/ui/schedule_task_list.dart';
import 'package:chronosky/features/schedule/ui/task_card.dart';
import 'package:chronosky/features/schedule/ui/week_navigator.dart';
import 'package:chronosky/features/schedule/ui/week_search_dialog.dart';
import 'package:chronosky/features/work_plans/data/plan_template_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

class ScheduleView extends StatefulWidget {
  const ScheduleView({super.key});

  @override
  State<ScheduleView> createState() => _ScheduleViewState();
}

class _ScheduleViewState extends State<ScheduleView> {
  TaskCardViewMode _currentViewMode = TaskCardViewMode.card;
  Task? _selectedTask;

  /// The provider this screen is listening to, so the listener can be removed
  /// again. Error reporting is driven from here rather than from build():
  /// showing a snackbar is a side effect, and build may run for reasons that
  /// have nothing to do with a state change -- a theme switch, a media query
  /// change, a hot reload.
  ScheduleStateProvider? _observed;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final provider = context.read<ScheduleStateProvider>();
    if (provider != _observed) {
      _observed?.removeListener(_onProviderChanged);
      _observed = provider..addListener(_onProviderChanged);
    }
    _syncCalendarRange(provider);
  }

  /// The first day of the week whose events were last asked for.
  DateTime? _calendarRangeStart;

  /// Tells the calendars which week is on screen, so a browsed week shows
  /// its events too. Once per week change, not per rebuild.
  void _syncCalendarRange(ScheduleStateProvider provider) {
    if (provider.weekPlan.isEmpty) return;
    final start = provider.weekPlan.first.date;
    if (start == _calendarRangeStart) return;
    final events = maybeCalendarEvents(context, listen: false);
    if (events == null) return;
    _calendarRangeStart = start;
    final day = DateTime(start.year, start.month, start.day);
    events.showRange(
      day,
      DateTime(day.year, day.month, day.day + provider.weekPlan.length),
    );
  }

  @override
  void dispose() {
    _observed?.removeListener(_onProviderChanged);
    super.dispose();
  }

  void _onProviderChanged() {
    final provider = _observed;
    if (provider == null) return;
    _consumeTransientError(provider);
    if (mounted) _syncCalendarRange(provider);
  }

  void _toggleViewMode() {
    setState(() {
      _currentViewMode = _currentViewMode == TaskCardViewMode.card
          ? TaskCardViewMode.list
          : TaskCardViewMode.card;
    });
  }

  void _openTaskDetail(Task task) {
    if (MediaQuery.sizeOf(context).width < 800) {
      final provider = context.read<ScheduleStateProvider>();
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => Container(
          height: MediaQuery.sizeOf(context).height * 0.85,
          margin: const EdgeInsets.only(top: 24),
          clipBehavior: Clip.antiAlias,
          decoration: const BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: TaskDetailSheet(
            task: task,
            date: provider.selectedDay.date,
            onEdit: (current) {
              Navigator.pop(context);
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (_) => AddTaskSheet(
                  editingTask: current,
                  showDateControls: false,
                  // The task's own day, so a clash is checked where it is.
                  defaultDate: provider.selectedDay.date,
                  existingTasksOn: (d) => _tasksOn(provider, d),
                  onAdd: (_, __) {},
                  onUpdate: (updatedTask) => _updateTaskWithOverlapCheck(
                    provider,
                    current.id,
                    updatedTask,
                  ),
                ),
              );
            },
          ),
        ),
      ).then((_) {
        // Clear selection if they somehow interacted with both UI elements
        if (_selectedTask != null) _closeTaskDetail();
      });
    } else {
      setState(() {
        _selectedTask = task;
      });
    }
  }

  void _closeTaskDetail() {
    setState(() {
      _selectedTask = null;
    });
  }

  /// Adds a task and, if it collides with existing tasks on that day, surfaces
  /// a non-blocking warning so the user can spot accidental double-booking.
  void _addTaskWithOverlapCheck(
    ScheduleStateProvider provider,
    Task task,
    DateTime date,
  ) {
    final overlaps = provider.overlappingTasks(task, date);
    provider.addTask(task, date);
    if (overlaps.isNotEmpty && mounted) {
      final first = overlaps.first;
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.surfaceLight,
          content: Text(
            overlaps.length == 1
                ? AppStrings.overlapsWithTask(
                    first.title,
                    first.startTime,
                    first.endTime,
                  )
                : AppStrings.overlapsWithCount(overlaps.length),
          ),
        ),
      );
    }
  }

  /// Mirrors the add-path overlap warning for edits, excluding the task's own
  /// previous slot so it never flags against itself.
  void _updateTaskWithOverlapCheck(
    ScheduleStateProvider provider,
    String taskId,
    Task updatedTask,
  ) {
    final overlaps = provider.overlappingTasks(
      updatedTask,
      provider.selectedDay.date,
      excludeId: taskId,
    );
    provider.updateTask(taskId, updatedTask);
    if (overlaps.isNotEmpty && mounted) {
      final first = overlaps.first;
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.surfaceLight,
          content: Text(
            overlaps.length == 1
                ? AppStrings.overlapsWithTask(
                    first.title,
                    first.startTime,
                    first.endTime,
                  )
                : AppStrings.overlapsWithCount(overlaps.length),
          ),
        ),
      );
    }
  }

  void _addTaskToDatesWithOverlapCheck(
    ScheduleStateProvider provider,
    Task task,
    List<DateTime> dates,
  ) {
    if (dates.isEmpty) return;

    var overlapCount = 0;
    Task? firstOverlap;

    for (var i = 0; i < dates.length; i++) {
      final datedTask = i == 0 ? task : task.copyWith(id: const Uuid().v4());
      final overlaps = provider.overlappingTasks(datedTask, dates[i]);
      overlapCount += overlaps.length;
      firstOverlap ??= overlaps.isNotEmpty ? overlaps.first : null;
      provider.addTask(datedTask, dates[i]);
    }

    if (!mounted) return;

    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.surfaceLight,
        content: Text(
          AppStrings.addedToDays(
            title: task.title,
            dayCount: dates.length,
            overlapCount: overlapCount,
            firstOverlapTitle: firstOverlap?.title,
          ),
        ),
      ),
    );
  }

  /// Shows a one-shot snackbar for any operation-level failure (e.g. a failed
  /// task write) without replacing the whole screen. The provider rolls back
  /// the optimistic change itself; this only surfaces the error to the user.
  void _consumeTransientError(ScheduleStateProvider provider) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final error = provider.takeTransientError();
      if (error == null) return;
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.surfaceLight,
          content: Text("Couldn't save that change. Please try again."),
        ),
      );
    });
  }

  /// Opens the add-task sheet for [dayPlan].
  void _openAddTaskSheet(ScheduleStateProvider provider, DayPlan dayPlan) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AddTaskSheet(
        defaultDate: dayPlan.date,
        availableDates: provider.weekPlan.map((day) => day.date).toList(),
        existingTasksOn: (d) => _tasksOn(provider, d),
        onAdd: (t, d) => _addTaskWithOverlapCheck(provider, t, d),
        onAddToDates: (t, dates) =>
            _addTaskToDatesWithOverlapCheck(provider, t, dates),
      ),
    );
  }

  /// The tasks on [date] in the loaded week; none for a day outside it.
  static List<Task> _tasksOn(ScheduleStateProvider provider, DateTime date) => [
        for (final day in provider.weekPlan)
          if (day.date.year == date.year &&
              day.date.month == date.month &&
              day.date.day == date.day)
            ...day.tasks,
      ];

  void _openEditTaskSheet(ScheduleStateProvider provider, Task task) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AddTaskSheet(
        editingTask: task,
        showDateControls: false,
        defaultDate: provider.selectedDay.date,
        existingTasksOn: (d) => _tasksOn(provider, d),
        onAdd: (_, __) {},
        onUpdate: (updatedTask) =>
            _updateTaskWithOverlapCheck(provider, task.id, updatedTask),
      ),
    );
  }

  /// Deletes [task] and offers an undo, which is the only route back.
  void _deleteTaskWithUndo(ScheduleStateProvider provider, Task task) {
    provider.deleteTask(task.id);
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppStrings.deletedTask(task.title)),
        action: SnackBarAction(
          label: 'UNDO',
          textColor: AppColors.neonBlue,
          onPressed: () => provider.undo(),
        ),
      ),
    );
  }

  TaskActions _taskActions(ScheduleStateProvider provider) => TaskActions(
        onToggle: (task) => provider.updateTask(
          task.id,
          task.copyWith(completed: !task.completed),
        ),
        onDelete: (task) => _deleteTaskWithUndo(provider, task),
        onEdit: (task) => _openEditTaskSheet(provider, task),
        onDuplicate: (task) => provider.addTask(
          task.copyWith(id: const Uuid().v4(), completed: false),
        ),
        onTap: _openTaskDetail,
      );

  @override
  Widget build(BuildContext context) {
    // read, not watch: this method supplies callbacks and layout only. Each
    // section below subscribes to the slice of state it actually renders, so
    // a task toggle no longer rebuilds the whole screen.
    final provider = context.read<ScheduleStateProvider>();

    return Selector<ScheduleStateProvider, _ScheduleStatus>(
      selector: (_, p) => _ScheduleStatus(
        isLoading: p.isLoading,
        error: p.errorMessage,
      ),
      builder: (context, status, _) {
        if (status.isLoading) return const ScheduleLoading();
        if (status.error != null) {
          return ScheduleErrorView(
            message: status.error!,
            onRetry: provider.loadData,
          );
        }
        return _buildLoaded(context, provider);
      },
    );
  }

  Widget _buildLoaded(BuildContext context, ScheduleStateProvider provider) {
    return Stack(
      children: [
        // Static decoration: isolated so the expensive blur does not repaint
        // with the schedule above it.
        const RepaintBoundary(child: AmbientGlowBackdrop()),
        Column(
          children: [
            const SizedBox(height: 4),
            Selector<ScheduleStateProvider, (int, DateTime, bool)>(
              selector: (_, p) => (p.weekOffset, p.weekStart, p.isChangingWeek),
              builder: (context, week, _) => WeekNavigator(
                offset: week.$1,
                start: week.$2,
                busy: week.$3,
                onPrevious: provider.previousWeek,
                onNext: provider.nextWeek,
                onToday: provider.showThisWeek,
              ),
            ),
            Selector<ScheduleStateProvider, _DayStripData>(
              selector: (_, p) => _DayStripData(
                days: p.weekPlan,
                selectedIndex: p.selectedDayIndex,
              ),
              builder: (context, data, _) => DaySelectorStrip(
                weekPlan: data.days,
                selectedIndex: data.selectedIndex,
                onSelect: provider.selectDay,
              ),
            ),
            const SizedBox(height: 16),
            ScheduleHeader(
              provider: provider,
              currentViewMode: _currentViewMode,
              onToggleViewMode: _toggleViewMode,
              onSearch: () => _showWeekSearch(provider),
              // Resolved when tapped, not when built: the selected day can
              // change between the two.
              onAddTask: () =>
                  _openAddTaskSheet(provider, provider.selectedDay),
              onSaveTemplate: () => _showSaveTemplateDialog(context, provider),
            ),
            // Hides itself when delivery is permitted, so it costs nothing in
            // the common case. Here as well as on the Tasks tab because a
            // reminder is armed from this screen, and a toggle that looks set
            // while the OS drops everything is the dishonest state worth
            // spending a banner to avoid.
            const SizedBox(height: AppSpacing.sm),
            const NotificationPermissionBanner(
              message: 'Notifications are off — reminders will not arrive.',
            ),
            // Return and warranty deadlines on this day, read-only; nothing
            // when there are none.
            Selector<ScheduleStateProvider, DateTime>(
              selector: (_, p) => p.selectedDay.date,
              builder: (context, date, __) => DeadlineChips(
                date: date,
                centered: ScheduleHeader.isCompact(context),
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: Stack(
                children: [
                  Selector<ScheduleStateProvider, _TaskListData>(
                    // _currentViewMode is widget state, but it has to take
                    // part in the comparison: Selector returns its cached
                    // child when the selected value is unchanged, so a value
                    // only captured in the closure would stop propagating.
                    selector: (_, p) {
                      final day = p.selectedDay;
                      return _TaskListData(
                        tasks: p.getSortedTasks(day),
                        dayLabel: day.dayOfWeek,
                        viewMode: _currentViewMode,
                        date: day.date,
                        descending: p.sortOrder == SortOrder.desc,
                      );
                    },
                    // Events come from their own provider, which the
                    // Selector above cannot see; _DayAgenda listens to it.
                    builder: (context, data, _) => _DayAgenda(
                      data: data,
                      actions: _taskActions(provider),
                      // Past either end of the week, into the next one.
                      onSwipe: provider.stepDay,
                    ),
                  ),
                  if (_selectedTask != null)
                    TaskDetailOverlay(
                      task: _selectedTask!,
                      date: provider.selectedDay.date,
                      // Persisted immediately and the panel left open: the
                      // switch is the feedback, so closing the panel over it
                      // would hide the result of the tap. _selectedTask is
                      // this screen's own copy, so it has to be advanced too
                      // or the switch springs back to its old position while
                      // the write succeeds behind it.
                      onReminderChanged: (updated) {
                        provider.updateTask(updated.id, updated);
                        setState(() => _selectedTask = updated);
                      },
                      onDismiss: _closeTaskDetail,
                      onToggle: () {
                        provider.updateTask(
                          _selectedTask!.id,
                          _selectedTask!
                              .copyWith(completed: !_selectedTask!.completed),
                        );
                        _closeTaskDetail();
                      },
                      onEdit: () {
                        final editingTask = _selectedTask!;
                        _closeTaskDetail();
                        _openEditTaskSheet(provider, editingTask);
                      },
                      onDelete: () {
                        provider.deleteTask(_selectedTask!.id);
                        _closeTaskDetail();
                      },
                    ),
                ],
              ),
            ),
          ],
        ),
        // Last, so the confetti falls over everything; ignores pointers.
        const Positioned.fill(child: DayCompleteCelebration()),
      ],
    );
  }

  void _showWeekSearch(ScheduleStateProvider provider) {
    showDialog(
      context: context,
      builder: (ctx) => WeekSearchDialog(
        provider: provider,
        onSelect: (dayIndex, task) {
          Navigator.pop(ctx);
          provider.selectDay(dayIndex);
          _openTaskDetail(task);
        },
      ),
    );
  }

  void _showSaveTemplateDialog(
    BuildContext context,
    ScheduleStateProvider provider,
  ) {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Save Day as Template'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Template Name'),
              autofocus: true,
            ),
            TextField(
              controller: descCtrl,
              decoration: const InputDecoration(labelText: 'Description'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              final name = nameCtrl.text.trim();
              if (name.isEmpty) return;

              final currentTasks = provider.selectedDay.tasks;
              final templateId = const Uuid().v4();

              final template = PlanTemplate(
                id: templateId,
                name: name,
                description: descCtrl.text.trim(),
                tasks: currentTasks
                    .map(
                      (t) => TemplateTask(
                        id: const Uuid().v4(),
                        templateId: templateId,
                        title: t.title,
                        startTime: t.startTime,
                        endTime: t.endTime,
                        type: t.type,
                        priority: t.priority,
                        energyLevel: t.energyLevel,
                        estimatedCost: t.estimatedCost,
                        description: t.description,
                        // A plan keeps the reminders set on its tasks, as
                        // one applied from the WorkPlans tab does.
                        reminderEnabled: t.reminderEnabled,
                        reminderLeadMinutes: t.reminderLeadMinutes,
                        reminderStyle: t.reminderStyle,
                        reminderSound: t.reminderSound,
                        endReminderEnabled: t.endReminderEnabled,
                        endReminderLeadMinutes: t.endReminderLeadMinutes,
                      ),
                    )
                    .toList(),
              );

              provider.addTemplate(template);
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(AppStrings.templateSaved(name)),
                ),
              );
            },
            child: const Text('Save'),
          ),
        ],
      ),
      // These controllers outlive the builder closure, so they have to be
      // released when the route pops — otherwise every open of this dialog
      // leaks two ChangeNotifiers and their IME connections, which matters in
      // a desktop session designed to stay open for days.
    ).whenComplete(() {
      nameCtrl.dispose();
      descCtrl.dispose();
    });
  }
}

/// Loading/error slice of the schedule, so the status band rebuilds on its
/// own rather than dragging the whole screen with it.
@immutable
class _ScheduleStatus {
  const _ScheduleStatus({required this.isLoading, required this.error});

  final bool isLoading;
  final String? error;

  @override
  bool operator ==(Object other) =>
      other is _ScheduleStatus &&
      isLoading == other.isLoading &&
      error == other.error;

  @override
  int get hashCode => Object.hash(isLoading, error);
}

/// Day-strip inputs.
///
/// Equality is by content, not identity: ScheduleStateProvider assigns into
/// `_weekPlan` in place, so the list instance often stays the same across a
/// real change and an identity comparison would skip the rebuild.
@immutable
class _DayStripData {
  const _DayStripData({required this.days, required this.selectedIndex});

  final List<DayPlan> days;
  final int selectedIndex;

  @override
  bool operator ==(Object other) =>
      other is _DayStripData &&
      selectedIndex == other.selectedIndex &&
      listEquals(days, other.days);

  @override
  int get hashCode => Object.hash(selectedIndex, Object.hashAll(days));
}

/// Task-list inputs, including the widget-level view mode so a mode switch
/// invalidates the Selector's cached child.
@immutable
class _TaskListData {
  const _TaskListData({
    required this.tasks,
    required this.dayLabel,
    required this.viewMode,
    required this.date,
    required this.descending,
  });

  final List<Task> tasks;
  final String dayLabel;
  final TaskCardViewMode viewMode;
  final DateTime date;
  final bool descending;

  @override
  bool operator ==(Object other) =>
      other is _TaskListData &&
      dayLabel == other.dayLabel &&
      viewMode == other.viewMode &&
      date == other.date &&
      descending == other.descending &&
      listEquals(tasks, other.tasks);

  @override
  int get hashCode => Object.hash(
        dayLabel,
        viewMode,
        date,
        descending,
        Object.hashAll(tasks),
      );
}

/// The selected day's tasks with its phone-calendar events merged in.
///
/// Its own widget so it can listen to [ScheduleCalendarEvents]: the
/// Selector that builds it only rebuilds on schedule changes, and would
/// hand back a cached list when only the events had changed.
class _DayAgenda extends StatelessWidget {
  const _DayAgenda({
    required this.data,
    required this.actions,
    required this.onSwipe,
  });

  final _TaskListData data;
  final TaskActions actions;
  final void Function(int delta) onSwipe;

  @override
  Widget build(BuildContext context) {
    final source = maybeCalendarEvents(context);
    return TaskListArea(
      tasks: data.tasks,
      dayLabel: data.dayLabel,
      viewMode: data.viewMode,
      actions: actions,
      onSwipe: onSwipe,
      day: data.date,
      descending: data.descending,
      events: source?.on(data.date) ?? const [],
      onEventTap: source == null
          ? null
          : (event) => showCalendarEventSheet(
                context,
                event: event,
                day: data.date,
                events: source,
              ),
    );
  }
}
