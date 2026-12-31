import 'package:chronosky/domain/clock_time.dart';
import 'package:chronosky/features/schedule/data/task_model.dart';

/// Lengths the task form offers as one tap, in minutes.
const List<int> taskDurationChoices = [15, 30, 45, 60, 90, 120];

/// "15 min", "1 h", "1 h 30".
String durationLabel(int minutes) {
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (h == 0) return '$m min';
  return m == 0 ? '$h h' : '$h h $m';
}

/// The block length to keep when the start moves: [current]'s length, or an
/// hour when [current] is not a usable block (a same-minute start and end
/// reads as a whole day, which nobody means to keep).
int keptMinutes(TimeRange? current) {
  final minutes = current?.duration.inMinutes;
  if (minutes == null || minutes <= 0 || minutes >= 24 * 60) return 60;
  return minutes;
}

/// The start nearest [preferred] where a block of [minutes] fits without
/// overlapping any of [busy].
///
/// [preferred] itself wins if it is free, wherever it is: it came from the
/// user's own history. Otherwise half-hour steps either side of it are
/// tried, later first on a tie, within [earliest] to [latestEnd] on the same
/// day. Null when nothing fits, so the caller can say so rather than
/// quietly suggesting a clash.
ClockTime? nearestFreeStart({
  required ClockTime preferred,
  required int minutes,
  required Iterable<TimeRange> busy,
  int earliest = 7 * 60,
  int latestEnd = 22 * 60,
  int step = 30,
}) {
  final taken = busy.toList();
  bool free(int start) {
    final block = TimeRange(
      start: ClockTime.fromMinutes(start),
      end: ClockTime.fromMinutes(start + minutes),
    );
    return !taken.any(block.overlaps);
  }

  final p = preferred.minutesSinceMidnight;
  if (free(p)) return preferred;
  bool inDay(int start) => start >= earliest && start + minutes <= latestEnd;
  for (var delta = step; delta <= 24 * 60; delta += step) {
    for (final start in [p + delta, p - delta]) {
      if (inDay(start) && free(start)) return ClockTime.fromMinutes(start);
    }
  }
  return null;
}

/// The ids of the unfinished [tasks] that overlap another unfinished task
/// on the same day, so a double-booking stays visible on the schedule after
/// the warning at save time has gone. Finished tasks are left out: a clash
/// that is over is history, not something to fix.
Set<String> overlappingTaskIds(List<Task> tasks) {
  final open = [
    for (final t in tasks)
      if (!t.completed)
        if (TimeRange.tryParse(t.startTime, t.endTime) case final r?) (t.id, r),
  ];
  final ids = <String>{};
  for (var i = 0; i < open.length; i++) {
    for (var j = i + 1; j < open.length; j++) {
      if (open[i].$2.overlaps(open[j].$2)) {
        ids
          ..add(open[i].$1)
          ..add(open[j].$1);
      }
    }
  }
  return ids;
}
