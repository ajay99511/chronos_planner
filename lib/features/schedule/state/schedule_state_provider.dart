import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import 'package:chronosky/core/result.dart';
import 'package:chronosky/core/logger.dart';
import 'package:chronosky/features/schedule/data/day_plan_model.dart';
import 'package:chronosky/features/work_plans/data/default_plan_templates.dart';
import 'package:chronosky/features/work_plans/data/plan_template_model.dart';
import 'package:chronosky/features/schedule/data/task_model.dart';
import 'package:chronosky/features/schedule/data/schedule_repository.dart';
import 'package:chronosky/features/work_plans/data/template_repository.dart';
import 'package:chronosky/persistence/preference_repository.dart';
import 'package:chronosky/domain/clock_time.dart';
import 'package:chronosky/features/settings/state/settings_provider.dart';

enum UndoType { deleteTask, clearDay }

enum SortOrder { asc, desc }

class UndoAction {
  final UndoType type;

  /// The day it happened on. A date, not a position in the window: the
  /// window moves when the user changes week, and an index would then
  /// restore the task onto whatever day now sits there.
  final DateTime date;
  final Task? task;
  final List<Task>? tasks;

  UndoAction({required this.type, required this.date, this.task, this.tasks});
}

class ScheduleStateProvider extends ChangeNotifier {
  final ScheduleRepository _scheduleRepo;
  final TemplateRepository _templateRepo;
  final PreferenceRepository _prefRepo;
  final Logger _logger;

  List<DayPlan> _weekPlan = [];
  List<PlanTemplate> _templates = [];
  int _selectedDayIndex = 0;
  bool _isLoading = false;

  /// Fatal load error only (set by [loadData]). While non-null the schedule
  /// screen shows a full error view with Retry, since there is no data to show.
  String? _errorMessage;

  /// One-shot error from a failed CRUD operation. The operation's optimistic
  /// change is already rolled back when this is set; the UI reads it via
  /// [takeTransientError] and shows a snackbar over the (intact) schedule
  /// instead of replacing the whole screen.
  String? _transientError;
  final List<UndoAction> _undoStack = [];
  SortOrder _sortOrder = SortOrder.asc;

  /// Persisted keys (`templateId|y-m-d`) marking recurring-template instances
  /// the user has deleted, so they are not auto-recreated on the next load.
  static const String _dismissalPrefKey = 'recurring_dismissals';
  Set<String> _dismissedRecurring = {};

  /// Marks that the starter WorkPlans have been written once.
  ///
  /// Seeding used to key off "the library is empty", which meant deleting
  /// every plan brought the samples back on the next launch — the user's
  /// deliberate deletion read as data that had not loaded yet.
  static const String _seededPrefKey = 'templates_seeded';

  /// The `today` the currently loaded rolling window was built for. Used to
  /// detect a date rollover (the app left open past midnight) so the window
  /// can auto-advance instead of showing stale days. Null until first load.
  DateTime? _windowAnchorDate;

  Completer<void>? _loadingCompleter;

  /// Days in one page of the schedule.
  static const int daysPerWeek = 7;

  /// Which week is on screen: 0 is today and the six days after it, 1 the
  /// seven after that, -1 the seven before today.
  int _weekOffset = 0;

  /// Bumped every time the window is replaced. A write that fails after the
  /// user has moved to another week must not roll the screen back to the
  /// week it started on; the new week was read after the failed write, so
  /// it is already right.
  int _windowSeq = 0;

  bool _changingWeek = false;

  /// The current week as last loaded, kept while another week is browsed,
  /// so screens about "now" (analytics, the alarms list) do not follow the
  /// schedule's browsing.
  List<DayPlan>? _thisWeek;

  /// The days on the schedule screen: [weekOffset]'s seven.
  List<DayPlan> get weekPlan => _weekPlan;

  /// Today and the six days after it, whichever week the schedule shows.
  List<DayPlan> get thisWeek =>
      _weekOffset == 0 ? _weekPlan : (_thisWeek ?? const []);

  int get weekOffset => _weekOffset;

  /// Whether another week is being read; the old one stays on screen.
  bool get isChangingWeek => _changingWeek;

  /// The first day of the week on screen.
  DateTime get weekStart {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day + _weekOffset * daysPerWeek);
  }

  List<PlanTemplate> get templates => _templates;
  int get selectedDayIndex => _selectedDayIndex;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  /// Returns and clears the pending operation error, if any. Read-and-clear
  /// so the same failure is only ever surfaced once.
  String? takeTransientError() {
    final error = _transientError;
    _transientError = null;
    return error;
  }

  bool get canUndo => _undoStack.isNotEmpty;
  SortOrder get sortOrder => _sortOrder;

  DayPlan get selectedDay => _weekPlan.isNotEmpty
      ? _weekPlan[_selectedDayIndex]
      : DayPlan(id: 'dummy', date: DateTime.now(), tasks: []);

  ScheduleStateProvider({
    required ScheduleRepository scheduleRepo,
    required TemplateRepository templateRepo,
    required PreferenceRepository prefRepo,
    required Logger logger,
  })  : _scheduleRepo = scheduleRepo,
        _templateRepo = templateRepo,
        _prefRepo = prefRepo,
        _logger = logger {
    loadData();
  }

  Future<void> loadData() async {
    if (_isLoading) return _loadingCompleter?.future;

    _isLoading = true;
    _errorMessage = null; // Clear previous error so retry can succeed
    _loadingCompleter = Completer<void>();
    notifyListeners();

    try {
      _logger.info('Loading schedule data...');

      final weekResult = await _fetchWeek(_weekOffset);

      weekResult.fold(
        onSuccess: (data) {
          _weekPlan = data;
          _windowSeq++;
        },
        onFailure: (f) {
          _errorMessage = '${f.message}\n${f.originalError ?? ""}';
          _logger.error(
            'Failed to load week plan: ${f.message}',
            f.originalError,
          );
        },
      );

      // If week data failed, bail out early — schedule is unusable
      if (_errorMessage != null) return;

      // Week loaded successfully; anchor the window to today so a later
      // rollover can be detected and auto-advanced.
      final now = DateTime.now();
      _windowAnchorDate = DateTime(now.year, now.month, now.day);

      final templateResult = await _templateRepo.getAllTemplates();
      final prefResult = await _prefRepo.get('sort_order');
      final dismissResult = await _prefRepo.get(_dismissalPrefKey);
      final seededResult = await _prefRepo.get(_seededPrefKey);

      // An unreadable flag is treated as "already seeded". Re-seeding a user
      // who has curated their own library is the worse of the two failures.
      final alreadySeeded = seededResult.fold(
        onSuccess: (val) => val != null,
        onFailure: (_) => true,
      );

      templateResult.fold(
        onSuccess: (data) {
          _templates = List<PlanTemplate>.from(data);
          if (_templates.isEmpty && !alreadySeeded) {
            unawaited(_seedDefaultTemplates());
          }
        },
        onFailure: (f) =>
            _logger.error('Failed to load templates: ${f.message}'),
      );

      prefResult.fold(
        onSuccess: (val) =>
            _sortOrder = val == 'desc' ? SortOrder.desc : SortOrder.asc,
        onFailure: (f) => _logger.warning('Failed to load sort order'),
      );

      await _loadDemoVisibility();

      dismissResult.fold(
        onSuccess: (val) => _dismissedRecurring = _decodeDismissals(val),
        onFailure: (f) =>
            _logger.warning('Failed to load recurring dismissals'),
      );
      _pruneDismissals();

      _selectedDayIndex = _initialSelection();

      // Apply recurring templates — non-fatal if it fails
      try {
        await _applyRecurringTemplates();
      } catch (e) {
        _logger.warning('Failed to apply recurring templates: $e');
      }

      _logger.info('Schedule data loaded successfully');
    } catch (e, stackTrace) {
      _logger.error('Unexpected error loading data: $e\n$stackTrace');
      _errorMessage = 'Unexpected error: ${e.runtimeType}';
    } finally {
      _isLoading = false;
      _loadingCompleter?.complete();
      _loadingCompleter = null;
      notifyListeners();
    }
  }

  /// The days of week [offset], read from the store (which creates any that
  /// are missing).
  Future<Result<List<DayPlan>>> _fetchWeek(int offset) {
    if (offset == 0) return _scheduleRepo.getUpcomingDays(daysPerWeek);
    final now = DateTime.now();
    return _scheduleRepo.getDaysFrom(
      DateTime(now.year, now.month, now.day + offset * daysPerWeek),
      daysPerWeek,
    );
  }

  /// The week's first day (today, on the current week), or its last.
  int _initialSelection({bool last = false}) =>
      last && _weekPlan.isNotEmpty ? _weekPlan.length - 1 : 0;

  /// Shows week [offset] (0 = this week). The week on screen stays until
  /// the new one has been read, so there is no blank flash between them.
  ///
  /// [selectLast] selects the week's last day instead of its first, for
  /// stepping back from the first day of a week.
  Future<void> showWeek(int offset, {bool selectLast = false}) async {
    if (_isLoading || offset == _weekOffset) return;
    final leaving = _weekOffset;
    final seq = ++_windowSeq;
    _changingWeek = true;
    notifyListeners();

    final result = await _fetchWeek(offset);
    // A later request has superseded this one.
    if (seq != _windowSeq) return;
    _changingWeek = false;
    result.fold(
      onSuccess: (data) {
        if (leaving == 0) _thisWeek = List<DayPlan>.unmodifiable(_weekPlan);
        _weekOffset = offset;
        _weekPlan = data;
        if (offset == 0) _thisWeek = null;
        _selectedDayIndex = _initialSelection(last: selectLast);
        _logger.info('Showing week $offset');
      },
      onFailure: (f) {
        _logger.error('Could not load week $offset: ${f.message}');
        _transientError = f.message;
      },
    );
    notifyListeners();
    if (result is Success) {
      try {
        await _applyRecurringTemplates();
      } catch (e) {
        _logger.warning('Failed to apply recurring templates: $e');
      }
    }
  }

  Future<void> nextWeek() => showWeek(_weekOffset + 1);

  Future<void> previousWeek() => showWeek(_weekOffset - 1);

  /// Back to today's week, with today selected.
  Future<void> showThisWeek() async {
    if (_weekOffset == 0) {
      selectDay(0);
      return;
    }
    await showWeek(0);
  }

  /// Moves the selection one day by [delta] (±1), crossing into the next or
  /// previous week at either end.
  Future<void> stepDay(int delta) async {
    final next = _selectedDayIndex + delta;
    if (next >= 0 && next < _weekPlan.length) {
      selectDay(next);
    } else if (next < 0) {
      await showWeek(_weekOffset - 1, selectLast: true);
    } else {
      await showWeek(_weekOffset + 1);
    }
  }

  /// Restores [original] after a failed write, unless the window has been
  /// replaced since the write began (see [_windowSeq]).
  void _rollback(List<DayPlan> original, int seq) {
    if (seq == _windowSeq) _weekPlan = original;
  }

  /// Reloads the schedule only if the calendar day has advanced since the
  /// window was last built (e.g. the desktop app was left open past midnight).
  ///
  /// Safe to call on every window focus / app resume: it no-ops when the date
  /// is unchanged, so it costs nothing in the common case but guarantees the
  /// rolling window advances and recurring templates repopulate the new day
  /// without waiting for a full relaunch.
  Future<void> refreshIfDateChanged() async {
    if (_isLoading) return;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (_windowAnchorDate == today) return;
    _logger.info('Date changed ($_windowAnchorDate → $today); refreshing week');
    // A new day starts on its own week, as the app does at launch.
    _weekOffset = 0;
    _thisWeek = null;
    await loadData();
  }

  /// Populates the WorkPlans library on a first run.
  ///
  /// The contents live in `default_plan_templates.dart`; what belongs here is
  /// only the decision of when to write them, which is once per install — see
  /// [_seededPrefKey].
  ///
  /// The flag is set even if some writes failed. A partial seed is still a
  /// seed; retrying it on the next launch would duplicate whatever did land.
  Future<void> _seedDefaultTemplates() async {
    for (final template in defaultPlanTemplates()) {
      await addTemplate(template);
    }
    final result = await _prefRepo.set(_seededPrefKey, 'true');
    result.fold(
      onSuccess: (_) => null,
      onFailure: (f) => _logger.error(
        'Failed to record that templates were seeded: ${f.message}',
      ),
    );
  }

  void selectDay(int index) {
    if (index >= 0 && index < _weekPlan.length) {
      _selectedDayIndex = index;
      notifyListeners();
    }
  }

  Future<void> toggleSortOrder() async {
    _sortOrder = _sortOrder == SortOrder.asc ? SortOrder.desc : SortOrder.asc;
    notifyListeners();
    await _prefRepo.set('sort_order', _sortOrder.name);
  }

  // ─── Recurring dismissal tracking ────────────

  String _dismissalKey(String templateId, DateTime date) =>
      '$templateId|${date.year}-${date.month}-${date.day}';

  Set<String> _decodeDismissals(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    try {
      return (jsonDecode(raw) as List).cast<String>().toSet();
    } catch (_) {
      return {};
    }
  }

  DateTime? _parseDismissalDate(String key) {
    final sep = key.lastIndexOf('|');
    if (sep == -1) return null;
    final parts = key.substring(sep + 1).split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }

  /// Drops dismissal markers for past dates so the preference never grows
  /// unbounded (the schedule only ever spans today..+6 days).
  void _pruneDismissals() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    _dismissedRecurring.removeWhere((key) {
      final date = _parseDismissalDate(key);
      return date == null || date.isBefore(today);
    });
  }

  Future<void> _persistDismissals() async {
    final result = await _prefRepo.set(
      _dismissalPrefKey,
      jsonEncode(_dismissedRecurring.toList()),
    );
    result.fold(
      onSuccess: (_) => null,
      onFailure: (f) => _logger.error(
        'Failed to persist recurring dismissals: ${f.message}',
      ),
    );
  }

  /// Returns existing tasks on [date] whose time range overlaps [task].
  ///
  /// Overnight ranges are handled by [TimeRange]. Tasks sharing [task]'s id
  /// (or [excludeId]) are ignored so editing a task does not flag it against
  /// itself. Used to warn the user about double-booking.
  ///
  /// A task whose stored times cannot be parsed is skipped rather than
  /// compared. Previously an unparseable time silently became 00:00, which
  /// normalised to a full-day span and reported an overlap against every
  /// other task on the day.
  List<Task> overlappingTasks(Task task, DateTime date, {String? excludeId}) {
    final idx = _weekPlan.indexWhere(
      (p) =>
          p.date.year == date.year &&
          p.date.month == date.month &&
          p.date.day == date.day,
    );
    if (idx == -1) return const [];

    final subject = TimeRange.tryParse(task.startTime, task.endTime);
    if (subject == null) return const [];
    final skipId = excludeId ?? task.id;

    return _weekPlan[idx].tasks.where((t) {
      if (t.id == skipId) return false;
      final other = TimeRange.tryParse(t.startTime, t.endTime);
      if (other == null) return false;
      return subject.overlaps(other);
    }).toList();
  }

  // Single-entry memo for the sorted view of a day.
  //
  // The schedule screen reads this from a Selector, so it ran on every notify
  // and every parent rebuild -- an O(n log n) copy and sort per frame, during
  // animations included. One entry is enough because only the selected day is
  // ever sorted.
  DayPlan? _sortedFor;
  SortOrder? _sortedUsingOrder;
  List<Task>? _sortedTasks;

  /// Tasks of [dayPlan] in the current [sortOrder].
  ///
  /// Returns the same list instance until either the sort order changes or the
  /// day is replaced. Keying on instance identity is sound because every
  /// mutation path rebuilds the day through `copyWith`, so identity changes
  /// exactly when the contents do.
  List<Task> getSortedTasks(DayPlan dayPlan) {
    final cached = _sortedTasks;
    if (cached != null &&
        identical(dayPlan, _sortedFor) &&
        _sortOrder == _sortedUsingOrder) {
      return cached;
    }

    final tasks = List<Task>.from(dayPlan.tasks);
    tasks.sort(
      (a, b) => _sortOrder == SortOrder.asc
          ? a.startTime.compareTo(b.startTime)
          : b.startTime.compareTo(a.startTime),
    );

    // Unmodifiable because the same instance is handed out repeatedly: an
    // in-place sort by one caller would otherwise corrupt every later reader.
    final sorted = List<Task>.unmodifiable(tasks);
    _sortedFor = dayPlan;
    _sortedUsingOrder = _sortOrder;
    _sortedTasks = sorted;
    return sorted;
  }

  // ─── CRUD Operations with Rollback ───────────

  Future<void> addTask(Task task, [DateTime? date]) async {
    final targetDate = date ?? selectedDay.date;
    final planIdx = _weekPlan.indexWhere(
      (p) =>
          p.date.year == targetDate.year &&
          p.date.month == targetDate.month &&
          p.date.day == targetDate.day,
    );

    final seq = _windowSeq;
    List<DayPlan>? originalPlan;
    if (planIdx != -1) {
      originalPlan = List<DayPlan>.from(_weekPlan);
      final newTasks = List<Task>.from(_weekPlan[planIdx].tasks)..add(task);
      _weekPlan[planIdx] = _weekPlan[planIdx].copyWith(tasks: newTasks);
      notifyListeners();
    }

    final result = await _scheduleRepo.addTaskToDate(targetDate, task);
    result.fold(
      onSuccess: (_) => _logger.debug('Task added: ${task.id}'),
      onFailure: (f) {
        if (originalPlan != null) _rollback(originalPlan, seq);
        _transientError = f.message;
        notifyListeners();
      },
    );
  }

  Future<void> updateTask(String taskId, Task updatedTask) async {
    int planIdx = -1;
    for (int i = 0; i < _weekPlan.length; i++) {
      if (_weekPlan[i].tasks.any((t) => t.id == taskId)) {
        planIdx = i;
        break;
      }
    }

    if (planIdx == -1) return;

    final seq = _windowSeq;
    final originalPlan = List<DayPlan>.from(_weekPlan);
    final taskIdx = _weekPlan[planIdx].tasks.indexWhere((t) => t.id == taskId);

    final newTasks = List<Task>.from(_weekPlan[planIdx].tasks)
      ..[taskIdx] = updatedTask;
    _weekPlan[planIdx] = _weekPlan[planIdx].copyWith(tasks: newTasks);
    notifyListeners();

    final result = await _scheduleRepo.updateTask(
      _weekPlan[planIdx].id,
      taskId,
      updatedTask,
    );
    result.fold(
      onSuccess: (_) => null,
      onFailure: (f) {
        _rollback(originalPlan, seq);
        _transientError = f.message;
        notifyListeners();
      },
    );
  }

  Future<void> deleteTask(String taskId) async {
    final planIdx = _selectedDayIndex;
    final seq = _windowSeq;
    final originalPlan = List<DayPlan>.from(_weekPlan);

    final taskIdx = _weekPlan[planIdx].tasks.indexWhere((t) => t.id == taskId);
    if (taskIdx == -1) return;

    final removedTask = _weekPlan[planIdx].tasks[taskIdx];
    final newTasks = List<Task>.from(_weekPlan[planIdx].tasks)
      ..removeAt(taskIdx);
    _weekPlan[planIdx] = _weekPlan[planIdx].copyWith(tasks: newTasks);

    // Remember that a template-sourced instance was removed so recurring
    // templates don't silently re-create it on the next load.
    if (removedTask.sourceTemplateId.isNotEmpty) {
      _dismissedRecurring.add(
        _dismissalKey(removedTask.sourceTemplateId, _weekPlan[planIdx].date),
      );
      // Awaited: losing this marker resurrects the deleted instance on the
      // next load, which reads as data corruption to the user.
      await _persistDismissals();
    }

    _addToUndoStack(
      UndoAction(
        type: UndoType.deleteTask,
        date: _weekPlan[planIdx].date,
        task: removedTask,
      ),
    );

    notifyListeners();

    final dayPlanId = _weekPlan[planIdx].id;
    final result = await _scheduleRepo.deleteTask(dayPlanId, taskId);
    result.fold(
      onSuccess: (_) => null,
      onFailure: (f) {
        _rollback(originalPlan, seq);
        _transientError = f.message;
        notifyListeners();
      },
    );
  }

  void _addToUndoStack(UndoAction action) {
    if (_undoStack.length >= 50) {
      _undoStack.removeAt(0); // FIFO eviction
    }
    _undoStack.add(action);
  }

  Future<void> undo() async {
    if (_undoStack.isEmpty) return;
    final action = _undoStack.removeLast();

    switch (action.type) {
      case UndoType.deleteTask:
        if (action.task != null) {
          // Restoring a template-sourced task clears its dismissal marker.
          if (action.task!.sourceTemplateId.isNotEmpty) {
            _dismissedRecurring.remove(
              _dismissalKey(action.task!.sourceTemplateId, action.date),
            );
            await _persistDismissals();
          }
          await addTask(action.task!, action.date);
        }
        break;
      case UndoType.clearDay:
        if (action.tasks != null) {
          for (final t in action.tasks!) {
            await addTask(t, action.date);
          }
        }
        break;
    }
  }

  // ─── Template Operations ──────────────────────

  Future<void> addTemplate(PlanTemplate template) async {
    _templates.add(template);
    notifyListeners();
    final result = await _templateRepo.addTemplate(template);
    if (result is Failure) {
      _templates.remove(template);
      _transientError = (result).failure.message;
      notifyListeners();
    }
  }

  Future<void> removeTemplate(String id) async {
    final original = List<PlanTemplate>.from(_templates);
    _templates.removeWhere((t) => t.id == id);
    notifyListeners();

    final result = await _templateRepo.deleteTemplate(id);
    result.fold(
      onSuccess: (_) => _logger.debug('Template removed: $id'),
      onFailure: (f) {
        _templates = original;
        _transientError = f.message;
        notifyListeners();
      },
    );
  }

  Future<void> updateTemplate(
    String templateId, {
    String? name,
    String? description,
  }) async {
    final idx = _templates.indexWhere((t) => t.id == templateId);
    if (idx == -1) return;

    final original = List<PlanTemplate>.from(_templates);
    _templates[idx] =
        _templates[idx].copyWith(name: name, description: description);
    notifyListeners();

    final result = await _templateRepo.updateTemplate(
      templateId,
      name: name,
      description: description,
    );
    result.fold(
      onSuccess: (_) => null,
      onFailure: (f) {
        _templates = original;
        _transientError = f.message;
        notifyListeners();
      },
    );
  }

  Future<void> addTaskToTemplate(String templateId, Task task) async {
    final idx = _templates.indexWhere((t) => t.id == templateId);
    if (idx == -1) return;

    final original = List<PlanTemplate>.from(_templates);
    final templateTask = TemplateTask(
      id: task.id,
      templateId: templateId,
      title: task.title,
      startTime: task.startTime,
      endTime: task.endTime,
      type: task.type,
      priority: task.priority,
      energyLevel: task.energyLevel,
      estimatedCost: task.estimatedCost,
      description: task.description,
      reminderEnabled: task.reminderEnabled,
      reminderLeadMinutes: task.reminderLeadMinutes,
      reminderStyle: task.reminderStyle,
      reminderSound: task.reminderSound,
      endReminderEnabled: task.endReminderEnabled,
      endReminderLeadMinutes: task.endReminderLeadMinutes,
    );

    final newTasks = List<TemplateTask>.from(_templates[idx].tasks)
      ..add(templateTask);
    _templates[idx] = _templates[idx].copyWith(tasks: newTasks);
    notifyListeners();

    final result =
        await _templateRepo.addTaskToTemplate(templateId, templateTask);
    result.fold(
      onSuccess: (_) => null,
      onFailure: (f) {
        _templates = original;
        _transientError = f.message;
        notifyListeners();
      },
    );
  }

  Future<void> removeTaskFromTemplate(String templateId, String taskId) async {
    final idx = _templates.indexWhere((t) => t.id == templateId);
    if (idx == -1) return;

    final original = List<PlanTemplate>.from(_templates);
    final newTasks = List<TemplateTask>.from(_templates[idx].tasks)
      ..removeWhere((t) => t.id == taskId);
    _templates[idx] = _templates[idx].copyWith(tasks: newTasks);
    notifyListeners();

    final result =
        await _templateRepo.removeTaskFromTemplate(templateId, taskId);
    result.fold(
      onSuccess: (_) => null,
      onFailure: (f) {
        _templates = original;
        _transientError = f.message;
        notifyListeners();
      },
    );
  }

  Future<void> updateTaskInTemplate(
    String templateId,
    String taskId,
    Task task,
  ) async {
    final idx = _templates.indexWhere((t) => t.id == templateId);
    if (idx == -1) return;

    final original = List<PlanTemplate>.from(_templates);
    final taskIdx = _templates[idx].tasks.indexWhere((t) => t.id == taskId);
    if (taskIdx == -1) return;

    final templateTask = TemplateTask(
      id: taskId,
      templateId: templateId,
      title: task.title,
      startTime: task.startTime,
      endTime: task.endTime,
      type: task.type,
      priority: task.priority,
      energyLevel: task.energyLevel,
      estimatedCost: task.estimatedCost,
      description: task.description,
      reminderEnabled: task.reminderEnabled,
      reminderLeadMinutes: task.reminderLeadMinutes,
      reminderStyle: task.reminderStyle,
      reminderSound: task.reminderSound,
      endReminderEnabled: task.endReminderEnabled,
      endReminderLeadMinutes: task.endReminderLeadMinutes,
    );

    final newTasks = List<TemplateTask>.from(_templates[idx].tasks)
      ..[taskIdx] = templateTask;
    _templates[idx] = _templates[idx].copyWith(tasks: newTasks);
    notifyListeners();

    final result = await _templateRepo.updateTaskInTemplate(
      templateId,
      taskId,
      templateTask,
    );
    result.fold(
      onSuccess: (_) => null,
      onFailure: (f) {
        _templates = original;
        _transientError = f.message;
        notifyListeners();
      },
    );
  }

  Future<void> setTemplateRecurring(String templateId, List<int> days) async {
    final idx = _templates.indexWhere((t) => t.id == templateId);
    if (idx == -1) return;

    final original = List<PlanTemplate>.from(_templates);
    _templates[idx] = _templates[idx].copyWith(activeDays: days);
    notifyListeners();

    // Explicitly (re)enabling recurrence overrides any prior per-day dismissals.
    _dismissedRecurring.removeWhere((key) => key.startsWith('$templateId|'));
    await _persistDismissals();

    final result =
        await _templateRepo.updateTemplateActiveDays(templateId, days);
    result.fold(
      onSuccess: (_) => unawaited(_applyRecurringTemplates()),
      onFailure: (f) {
        _templates = original;
        _transientError = f.message;
        notifyListeners();
      },
    );
  }

  Future<void> stopTemplateRecurring(String templateId) async {
    await setTemplateRecurring(templateId, []);
  }

  /// Applies [template] to every loaded day whose weekday is listed in
  /// [weekdayIndices] (0-indexed, 0 = Monday … 6 = Sunday — the encoding the
  /// plan dialog's day chips use).
  ///
  /// The rolling week in [_weekPlan] starts at *today*, not Monday, so the
  /// selected weekdays must be mapped to their actual positions; treating
  /// them as list indices only lines up when today happens to be Monday.
  Future<void> applyTemplateToDays(
    PlanTemplate template,
    List<int> weekdayIndices,
  ) async {
    final wanted = weekdayIndices.toSet();
    for (int i = 0; i < _weekPlan.length; i++) {
      final weekday = _weekPlan[i].date.weekday - 1; // 0-indexed Mon=0
      if (wanted.contains(weekday)) {
        await applyTemplate(template, i);
      }
    }
  }

  /// Applies [template] to the day at [index] (or the selected day).
  ///
  /// A write failure rolls back the optimistic tasks and reports a
  /// [takeTransientError] the schedule screen shows as a snackbar, because the
  /// user asked for this apply and is waiting to see whether it worked.
  Future<void> applyTemplate(PlanTemplate template, [int? index]) =>
      _applyTemplate(template, index, surfaceErrors: true);

  /// Applies [template] to the day at [index] as part of recurrence.
  ///
  /// A write failure is rolled back and logged but never surfaced: the user
  /// did not request this apply, so a snackbar about it would be noise
  /// attached to an action they did not take.
  Future<void> applyTemplateInBackground(PlanTemplate template, int index) =>
      _applyTemplate(template, index, surfaceErrors: false);

  Future<void> _applyTemplate(
    PlanTemplate template,
    int? index, {
    required bool surfaceErrors,
  }) async {
    final dayIdx = index ?? _selectedDayIndex;
    if (dayIdx < 0 || dayIdx >= _weekPlan.length) return;
    final dayPlan = _weekPlan[dayIdx];
    final seq = _windowSeq;

    final newTasks = template.tasks
        .map(
          (t) => Task(
            id: const Uuid().v4(),
            title: t.title,
            startTime: t.startTime,
            endTime: t.endTime,
            type: t.type,
            priority: t.priority,
            energyLevel: t.energyLevel,
            estimatedCost: t.estimatedCost,
            description: t.description,
            sourceTemplateId: template.id,
            reminderEnabled: t.reminderEnabled,
            reminderLeadMinutes: t.reminderLeadMinutes,
            reminderStyle: t.reminderStyle,
            reminderSound: t.reminderSound,
            endReminderEnabled: t.endReminderEnabled,
            endReminderLeadMinutes: t.endReminderLeadMinutes,
          ),
        )
        .toList();

    if (newTasks.isEmpty) return;

    // Single optimistic update + one batched write instead of N round-trips.
    final originalPlan = List<DayPlan>.from(_weekPlan);
    final mergedTasks = List<Task>.from(dayPlan.tasks)..addAll(newTasks);
    _weekPlan[dayIdx] = dayPlan.copyWith(tasks: mergedTasks);
    notifyListeners();

    final result = await _scheduleRepo.addTasksToDate(dayPlan.date, newTasks);
    result.fold(
      onSuccess: (_) => _logger.debug(
        'Applied template ${template.id} (${newTasks.length} tasks)',
      ),
      onFailure: (f) {
        _rollback(originalPlan, seq);
        if (surfaceErrors) {
          _transientError = f.message;
        } else {
          _logger.warning(
            'Background apply of template ${template.id} failed: ${f.message}',
          );
        }
        notifyListeners();
      },
    );
  }

  /// Whether sample content is currently shown.
  ///
  /// Read straight from preferences rather than taken from `SettingsProvider`,
  /// so this provider does not depend on another one; the key is shared as a
  /// constant so the two cannot drift apart.
  bool _demoVisible = true;

  Future<void> _loadDemoVisibility() async {
    final result = await _prefRepo.get(SettingsProvider.demoVisiblePrefKey);
    _demoVisible = result.fold(
      // Absent means a first run, where samples are shown.
      onSuccess: (value) => value == null || value == 'true',
      onFailure: (f) {
        _logger.warning('Could not read demo visibility: ${f.message}');
        return true;
      },
    );
  }

  Future<void> _applyRecurringTemplates() async {
    // A hidden sample must not keep writing tasks into the week. The plan is
    // gone from the library, so tasks appearing from it have no traceable
    // source — the user cannot find what is creating them, let alone stop it.
    //
    // Only future creation is suppressed: tasks already applied stay, because
    // they are in the user's schedule and deleting them would be the data loss
    // the demo switch exists to avoid.
    final recurring = _templates
        .where((t) => t.isRecurring && (_demoVisible || !t.isDemo))
        .toList();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final seq = _windowSeq;
    for (final tmpl in recurring) {
      for (int i = 0; i < _weekPlan.length; i++) {
        // The user moved to another week meanwhile: these indices are stale.
        if (seq != _windowSeq) return;
        // The past is a record, not a plan. Dismissals are pruned for past
        // days too, so filling one would resurrect what the user deleted.
        if (_weekPlan[i].date.isBefore(today)) continue;
        final weekday = _weekPlan[i].date.weekday - 1; // 0-indexed Mon=0
        if (tmpl.activeDays.contains(weekday)) {
          // Respect a user's deletion of this template's instance for the day.
          if (_dismissedRecurring
              .contains(_dismissalKey(tmpl.id, _weekPlan[i].date))) {
            continue;
          }
          final alreadyApplied =
              _weekPlan[i].tasks.any((t) => t.sourceTemplateId == tmpl.id);
          if (!alreadyApplied) {
            // Background auto-apply: never blank the schedule on a transient
            // failure — log and roll back instead.
            await applyTemplateInBackground(tmpl, i);
          }
        }
      }
    }
  }

  /// Best-effort final persistence before the window closes. All task/plan
  /// writes are already awaited at their call sites; the dismissal set is the
  /// only state that could still be in flight, so flush it here.
  Future<void> flushState() async {
    _logger.info('Flushing state on window close');
    await _persistDismissals();
  }
}
