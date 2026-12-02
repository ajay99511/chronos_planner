import 'package:flutter/foundation.dart';

import 'package:chronosky/domain/clock_time.dart';

/// A calendar day with no time and no zone: "the 12th of December".
///
/// Return windows and warranties are counted in days on a receipt, not in
/// instants. Storing one as a `DateTime` invites two classic bugs: a UTC
/// instant that becomes the previous day east of Greenwich, and `Duration`
/// arithmetic that is an hour short across a DST change and so rounds down to
/// the wrong day. This type does neither — it is three integers, and every
/// operation is calendar arithmetic.
///
/// Persisted as zero-padded `YYYY-MM-DD` text, which sorts chronologically and
/// is checked in SQL by `date(x) IS x`.
@immutable
class CalendarDate implements Comparable<CalendarDate> {
  /// Builds a date, normalising overflow the way [DateTime] does
  /// (`CalendarDate(2026, 1, 32)` is February 1st).
  factory CalendarDate(int year, int month, int day) {
    // UTC so that normalisation can never be disturbed by a DST gap.
    final normal = DateTime.utc(year, month, day);
    return CalendarDate._(normal.year, normal.month, normal.day);
  }

  const CalendarDate._(this.year, this.month, this.day);

  /// The local calendar day that [moment] falls on.
  factory CalendarDate.fromDateTime(DateTime moment) =>
      CalendarDate._(moment.year, moment.month, moment.day);

  /// Today, on the device's local calendar.
  factory CalendarDate.today() => CalendarDate.fromDateTime(DateTime.now());

  final int year;
  final int month;
  final int day;

  static final RegExp _format = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

  /// Parses `YYYY-MM-DD`, or returns null for anything else — including a
  /// well-shaped but impossible date such as `2026-02-30`.
  ///
  /// Null rather than a fallback for the same reason as [ClockTime.tryParse]:
  /// a silently invented date turns a corrupt row into a deadline that looks
  /// real.
  static CalendarDate? tryParse(String raw) {
    final match = _format.firstMatch(raw);
    if (match == null) return null;
    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    final date = CalendarDate(year, month, day);
    // Normalisation would quietly turn Feb 30 into Mar 2; reject instead.
    if (date.year != year || date.month != month || date.day != day) {
      return null;
    }
    return date;
  }

  /// Zero-padded `YYYY-MM-DD`.
  String get iso {
    final y = year.toString().padLeft(4, '0');
    final m = month.toString().padLeft(2, '0');
    final d = day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// [days] calendar days later (or earlier, when negative).
  CalendarDate addDays(int days) => CalendarDate(year, month, day + days);

  /// [months] calendar months later, clamped to the end of a shorter month.
  ///
  /// January 31st plus one month is February 28th (29th in a leap year), not
  /// March 3rd: a one-month warranty bought on the 31st does not outlast
  /// February.
  CalendarDate addMonths(int months) {
    final totalMonths = year * 12 + (month - 1) + months;
    final targetYear = totalMonths ~/ 12;
    final targetMonth = totalMonths % 12 + 1;
    final lastDay = DateTime.utc(targetYear, targetMonth + 1, 0).day;
    return CalendarDate._(
      targetYear,
      targetMonth,
      day > lastDay ? lastDay : day,
    );
  }

  /// Whole calendar days from this date to [other]; negative if [other] is
  /// earlier.
  ///
  /// Computed in UTC, where every day is exactly 24 hours, so the division is
  /// exact on the day the clocks change.
  int daysUntil(CalendarDate other) => DateTime.utc(
        other.year,
        other.month,
        other.day,
      ).difference(DateTime.utc(year, month, day)).inDays;

  /// The local wall-clock moment [time] on this day.
  DateTime at(ClockTime time) =>
      DateTime(year, month, day, time.hour, time.minute);

  bool isBefore(CalendarDate other) => compareTo(other) < 0;
  bool isAfter(CalendarDate other) => compareTo(other) > 0;

  @override
  int compareTo(CalendarDate other) {
    if (year != other.year) return year.compareTo(other.year);
    if (month != other.month) return month.compareTo(other.month);
    return day.compareTo(other.day);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CalendarDate &&
          year == other.year &&
          month == other.month &&
          day == other.day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => iso;
}
