import 'package:flutter/foundation.dart';

/// The days of the week an alarm repeats on, as a bitmask: Monday is bit 0,
/// Sunday bit 6, matching [DateTime.monday]..[DateTime.sunday] minus one.
///
/// Stored as that integer (`todo_items.repeat_days`), so the value is part of
/// the schema: never reorder the bits. Zero means a one-shot alarm.
@immutable
class RepeatDays {
  const RepeatDays(this.mask) : assert(mask >= 0 && mask <= everyDayMask);

  /// The days in [weekdays] (each [DateTime.monday]..[DateTime.sunday]).
  factory RepeatDays.of(Iterable<int> weekdays) {
    var mask = 0;
    for (final day in weekdays) {
      assert(day >= DateTime.monday && day <= DateTime.sunday);
      mask |= 1 << (day - 1);
    }
    return RepeatDays(mask);
  }

  /// Reads a stored value, treating anything out of range as one-shot rather
  /// than throwing: a corrupt row must not stop the alarm list loading.
  factory RepeatDays.fromStored(int stored) =>
      stored >= 0 && stored <= everyDayMask
          ? RepeatDays(stored)
          : const RepeatDays(0);

  static const int everyDayMask = 0x7f;
  static const int weekdaysMask = 0x1f;
  static const int weekendMask = 0x60;

  static const RepeatDays never = RepeatDays(0);
  static const RepeatDays everyDay = RepeatDays(everyDayMask);
  static const RepeatDays weekdays = RepeatDays(weekdaysMask);
  static const RepeatDays weekend = RepeatDays(weekendMask);

  final int mask;

  bool get isEmpty => mask == 0;
  bool get isNotEmpty => mask != 0;

  /// Whether [weekday] ([DateTime.monday]..[DateTime.sunday]) is included.
  bool includes(int weekday) => mask & (1 << (weekday - 1)) != 0;

  /// This set with [weekday] switched on or off.
  RepeatDays toggled(int weekday) => RepeatDays(mask ^ (1 << (weekday - 1)));

  /// The included weekdays, Monday first.
  List<int> get days => [
        for (var d = DateTime.monday; d <= DateTime.sunday; d++)
          if (includes(d)) d,
      ];

  /// How the set reads in a list: "Every day", "Weekdays", "Weekends", or
  /// the short day names, Monday first.
  String get label {
    if (mask == everyDayMask) return 'Every day';
    if (mask == weekdaysMask) return 'Weekdays';
    if (mask == weekendMask) return 'Weekends';
    if (isEmpty) return 'Once';
    return days.map((d) => shortNames[d - 1]).join(', ');
  }

  static const List<String> shortNames = [
    'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun', //
  ];

  /// One-letter names for a compact day picker, Monday first.
  static const List<String> initials = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  /// Every moment, from [from] (exclusive) up to [until] (inclusive), on an
  /// included day at [hour]:[minute] local time — the occurrences to arm.
  ///
  /// Built from the calendar date rather than by adding 24-hour durations,
  /// so a daylight-saving change cannot shift the alarm by an hour.
  List<DateTime> occurrences({
    required int hour,
    required int minute,
    required DateTime from,
    required DateTime until,
  }) {
    if (isEmpty) return const [];
    final result = <DateTime>[];
    var day = DateTime(from.year, from.month, from.day);
    while (!day.isAfter(until)) {
      if (includes(day.weekday)) {
        final at = DateTime(day.year, day.month, day.day, hour, minute);
        if (at.isAfter(from) && !at.isAfter(until)) result.add(at);
      }
      day = DateTime(day.year, day.month, day.day + 1);
    }
    return result;
  }

  @override
  bool operator ==(Object other) => other is RepeatDays && other.mask == mask;

  @override
  int get hashCode => mask.hashCode;

  @override
  String toString() => 'RepeatDays($label)';
}
