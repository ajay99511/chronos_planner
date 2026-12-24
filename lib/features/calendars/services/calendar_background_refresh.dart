/// Re-reads the phone's calendars now and then while Chronos is closed, so
/// an event added or moved in another app still alerts on time (ADR 0020,
/// amendment "background refresh", 2026-12-23).
///
/// A seam: the calendars feature decides *when* it is wanted (calendars on,
/// some reminder set), and the app shell supplies the platform job, which
/// rebuilds the whole notification schedule and so must import every
/// feature.
abstract interface class CalendarBackgroundRefresh {
  /// Starts the periodic refresh, or keeps the one already scheduled.
  Future<void> start();

  /// Stops it.
  Future<void> stop();
}

/// Where nothing can run in the background (tests, desktop, iOS for now).
class NoCalendarBackgroundRefresh implements CalendarBackgroundRefresh {
  const NoCalendarBackgroundRefresh();

  @override
  Future<void> start() async {}

  @override
  Future<void> stop() async {}
}
