import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:chronosky/features/analytics/services/intelligence_service.dart';
import 'package:chronosky/features/schedule/data/task_model.dart';
import 'package:chronosky/features/schedule/data/schedule_repository.dart';
import 'package:chronosky/features/schedule/state/schedule_state_provider.dart';
import 'package:chronosky/domain/clock_time.dart';

/// Exposes derived productivity metrics for the Insights screen.
///
/// All week-scoped metrics are memoized and recomputed only when the
/// underlying schedule changes, rather than on every getter access.
/// Energy peaks are derived by [IntelligenceService] from historical task
/// data (loaded once via [ScheduleRepository]) combined with the live week.
class AnalyticsProvider extends ChangeNotifier {
  final ScheduleStateProvider _stateProvider;
  final ScheduleRepository? _scheduleRepo;
  final IntelligenceService _intel;

  /// How far back to pull completed-task history for energy-peak analysis.
  static const int _historyWindowDays = 90;

  // ── Memoized week metrics ──
  int _totalTasks = 0;
  int _completedTasks = 0;
  double _totalFocusHours = 0;
  Map<TaskType, double> _categoryDistribution = {
    for (final type in TaskType.values) type: 0.0,
  };

  // ── Energy peaks ──
  Map<int, double> _energyPeaks = {};
  List<Task> _history = const [];
  bool _peaksInFlight = false;
  bool _peaksDirty = false;

  AnalyticsProvider(
    this._stateProvider, [
    this._scheduleRepo,
    IntelligenceService? intelligenceService,
  ]) : _intel = intelligenceService ?? IntelligenceService() {
    _stateProvider.addListener(_onScheduleChanged);
    _recomputeWeekMetrics();
    _loadHistory();
  }

  @override
  void dispose() {
    _disposed = true;
    _stateProvider.removeListener(_onScheduleChanged);
    super.dispose();
  }

  bool _disposed = false;

  // ── Public getters (read memoized values) ──
  int get totalTasks => _totalTasks;
  int get completedTasks => _completedTasks;
  double get efficiency =>
      _totalTasks == 0 ? 0 : (_completedTasks / _totalTasks) * 100;
  double get totalFocusHours => _totalFocusHours;
  Map<TaskType, double> get categoryDistribution => _categoryDistribution;
  Map<int, double> get energyPeaks => _energyPeaks;

  /// The hour with the highest energy score, for display, e.g. `9 AM`.
  String get peakHourLabel => formatPeakHour(_energyPeaks);

  /// Formats the best-scoring hour in [peaks] as a 12-hour label.
  ///
  /// Returns `N/A` when there is nothing to go on: no data, or no hour scoring
  /// above zero. A peak at "12 AM" from an all-zero map would read as a
  /// finding when it is really the absence of one.
  ///
  /// Shared by the full Insights screen and the Profile summary card, so the
  /// two can never disagree about what the peak is.
  static String formatPeakHour(Map<int, double> peaks) {
    if (peaks.isEmpty) return 'N/A';
    var bestHour = -1;
    var maxScore = -1.0;
    peaks.forEach((hour, score) {
      if (score > maxScore) {
        maxScore = score;
        bestHour = hour;
      }
    });
    if (bestHour == -1 || maxScore <= 0) return 'N/A';
    final suffix = bestHour >= 12 ? 'PM' : 'AM';
    final displayHour =
        bestHour == 0 ? 12 : (bestHour > 12 ? bestHour - 12 : bestHour);
    return '$displayHour $suffix';
  }

  void _onScheduleChanged() {
    _recomputeWeekMetrics();
    notifyListeners();
    // Newly completed tasks in the live week affect energy peaks too.
    _recomputeEnergyPeaks();
  }

  /// Single pass over the week to compute all week-scoped metrics at once.
  void _recomputeWeekMetrics() {
    int total = 0;
    int completed = 0;
    double focusHours = 0;
    final dist = {for (final type in TaskType.values) type: 0.0};

    for (final day in _stateProvider.weekPlan) {
      for (final task in day.tasks) {
        total++;
        if (task.completed) completed++;
        final duration = _calculateDuration(task.startTime, task.endTime);
        focusHours += duration;
        dist[task.type] = (dist[task.type] ?? 0) + duration;
      }
    }

    _totalTasks = total;
    _completedTasks = completed;
    _totalFocusHours = focusHours;
    _categoryDistribution = dist;
  }

  Future<void> _loadHistory() async {
    final repo = _scheduleRepo;
    if (repo == null) return;
    final since =
        DateTime.now().subtract(const Duration(days: _historyWindowDays));
    final result = await repo.getTaskHistory(since);
    result.fold(
      onSuccess: (tasks) {
        _history = tasks;
        _recomputeEnergyPeaks();
      },
      onFailure: (_) {
        // Non-fatal: energy peaks simply fall back to live-week data.
        _recomputeEnergyPeaks();
      },
    );
  }

  /// Recomputes energy peaks from cached history merged with the live week,
  /// deduplicated by task id so in-session edits are reflected immediately.
  /// Coalesces concurrent requests to avoid hammering the isolate.
  Future<void> _recomputeEnergyPeaks() async {
    if (_peaksInFlight) {
      _peaksDirty = true;
      return;
    }
    _peaksInFlight = true;
    try {
      final merged = <String, Task>{};
      for (final t in _history) {
        merged[t.id] = t;
      }
      for (final day in _stateProvider.weekPlan) {
        for (final t in day.tasks) {
          merged[t.id] = t;
        }
      }

      final peaks = await _intel.getEnergyPeaks(merged.values.toList());
      if (_disposed) return;
      _energyPeaks = peaks;
      notifyListeners();
    } catch (e) {
      // The chart keeps the last peaks it had; the rest of Insights is
      // computed apart from this and stays correct. Not toasted: nothing the
      // user did failed, and nothing they could do would fix it.
      debugPrint('AnalyticsProvider: energy peaks failed: $e');
    } finally {
      _peaksInFlight = false;
      if (_peaksDirty && !_disposed) {
        _peaksDirty = false;
        unawaited(_recomputeEnergyPeaks());
      }
    }
  }

  /// Hours between [start] and [end], or 0 if either is unparseable.
  double _calculateDuration(String start, String end) {
    final range = TimeRange.tryParse(start, end);
    if (range == null) return 0;
    return range.duration.inMinutes / 60.0;
  }
}
