import 'package:flutter/foundation.dart';
import 'package:chronosky/features/schedule/data/task_model.dart';
import 'package:chronosky/domain/clock_time.dart';

/// Analytics and recommendation engine for productivity insights.
class IntelligenceService {
  /// Calculates an efficiency score (0-100) based on completed tasks vs total tasks.
  double calculateEfficiency(List<Task> tasks) {
    if (tasks.isEmpty) return 0.0;
    final completed = tasks.where((t) => t.completed).length;
    return (completed / tasks.length) * 100;
  }

  /// Analyzes historical data to find the user's peak productivity hours.
  /// Returns a map of Hour (0-23) to intensity score.
  Future<Map<int, double>> getEnergyPeaks(List<Task> history) async {
    if (history.length > 500) {
      return compute(_calculatePeaks, history);
    } else {
      return _calculatePeaks(history);
    }
  }

  /// Internal calculation logic.
  static Map<int, double> _calculatePeaks(List<Task> history) {
    if (history.isEmpty) return {};

    final Map<int, double> hourlyIntensity = {
      for (int i = 0; i < 24; i++) i: 0.0,
    };

    // Only consider completed tasks for "actual" energy peaks
    final completedTasks = history.where((t) => t.completed);

    for (final task in completedTasks) {
      final range = TimeRange.tryParse(task.startTime, task.endTime);
      if (range == null) continue;

      // Intensity weight based on priority and energy level
      double weight = 1.0;
      if (task.priority == TaskPriority.high) weight += 0.5;
      if (task.energyLevel == TaskEnergyLevel.high) weight += 0.5;

      for (var hour = 0; hour < 24; hour++) {
        final minutes = range.minutesInHour(hour);
        if (minutes == 0) continue;
        hourlyIntensity[hour] =
            (hourlyIntensity[hour] ?? 0.0) + (minutes / 60.0) * weight;
      }
    }

    // Normalize: divide by total number of days in history to get "average daily intensity"
    // For now, we'll just return raw aggregated intensity as relative peaks.
    return hourlyIntensity;
  }

  /// The hour to suggest for a task of [energy], from completed-task
  /// [peaks] (hour to intensity), as "HH:00".
  ///
  /// High energy goes to the busiest hour, when the user usually does their
  /// hardest work. Medium and low go to the quietest hour *of the day*
  /// (8 AM to 7 PM): every night hour scores 0, so "the quietest hour"
  /// alone suggested midnight. A tie goes to the hour nearest 14:00 for
  /// medium and 16:00 for low, the afternoon dip. With no completed
  /// history, a fixed sensible hour per energy level.
  String recommendTime(TaskEnergyLevel energy, Map<int, double> peaks) {
    final anchor = switch (energy) {
      TaskEnergyLevel.high => 9,
      TaskEnergyLevel.medium => 14,
      TaskEnergyLevel.low => 16,
    };
    String hh(int hour) => '${hour.toString().padLeft(2, '0')}:00';
    if (!peaks.values.any((score) => score > 0)) return hh(anchor);

    if (energy == TaskEnergyLevel.high) {
      var best = anchor;
      var bestScore = -1.0;
      for (var hour = 0; hour < 24; hour++) {
        final score = peaks[hour] ?? 0;
        if (score > bestScore) {
          bestScore = score;
          best = hour;
        }
      }
      return hh(best);
    }

    var best = anchor;
    var bestScore = double.infinity;
    for (var hour = _dayStartHour; hour <= _dayEndHour; hour++) {
      final score = peaks[hour] ?? 0;
      final nearer = (hour - anchor).abs() < (best - anchor).abs();
      if (score < bestScore || (score == bestScore && nearer)) {
        bestScore = score;
        best = hour;
      }
    }
    return hh(best);
  }

  /// The daytime window medium and low energy tasks are suggested within.
  static const int _dayStartHour = 8;
  static const int _dayEndHour = 19;

  /// Calculates ROI: (Priority Weight / Cost)
  double calculateTaskROI(Task task) {
    if (task.estimatedCost <= 0) return 1.0;

    double priorityWeight = 1.0;
    if (task.priority == TaskPriority.high) priorityWeight = 3.0;
    if (task.priority == TaskPriority.medium) priorityWeight = 2.0;

    return priorityWeight / task.estimatedCost;
  }
}
