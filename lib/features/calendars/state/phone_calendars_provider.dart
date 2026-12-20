import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'package:chronosky/core/logger.dart';
import 'package:chronosky/design_system/app_notices.dart';
import 'package:chronosky/features/calendars/services/device_calendars.dart';
import 'package:chronosky/features/schedule/ui/calendar_events_strip.dart';
import 'package:chronosky/persistence/preference_repository.dart';

/// The phone's calendars on the schedule: whether they are shown, which
/// ones, and the events for the weeks around today (ADR 0020).
///
/// Read-only. Every Google (or other) account added to the phone appears
/// with its own calendars, which is how several accounts are supported
/// without Chronos signing in to any of them.
class PhoneCalendarsProvider extends ChangeNotifier {
  PhoneCalendarsProvider({
    required DeviceCalendars device,
    required Logger logger,
    PreferenceRepository? prefRepo,
    DateTime Function()? clock,
  })  : _device = device,
        _logger = logger,
        _prefRepo = prefRepo,
        _clock = clock ?? DateTime.now;

  /// Whether the user turned calendars on. Off by default: reading someone's
  /// calendar is asked for, never assumed.
  static const String enabledPrefKey = 'phone_calendars_enabled';

  /// Calendars the user switched off, as a JSON list of ids. Stored as the
  /// hidden ones so a calendar added to the phone later shows by default.
  static const String hiddenPrefKey = 'phone_calendars_hidden';

  /// Calendars the user switched on although the phone hides them.
  static const String shownPrefKey = 'phone_calendars_shown';

  /// Days before and after today that are loaded. The schedule shows a
  /// rolling week; a little either side covers browsing to a nearby day.
  static const int daysBack = 7;
  static const int daysAhead = 21;

  final DeviceCalendars _device;
  final Logger _logger;
  final PreferenceRepository? _prefRepo;
  final DateTime Function() _clock;

  bool _enabled = false;
  bool _loaded = false;
  bool _busy = false;
  bool _disposed = false;
  CalendarAccess _access = CalendarAccess.notAsked;
  List<PhoneCalendar> _calendars = const [];
  Set<String> _hidden = {};
  Set<String> _shown = {};
  Map<DateTime, List<ScheduleCalendarEvent>> _byDay = const {};
  String? _error;

  /// Whether the user has turned calendars on.
  bool get enabled => _enabled;

  /// Whether the saved settings have been read.
  bool get loaded => _loaded;

  /// Whether a connect or refresh is in flight.
  bool get busy => _busy;

  CalendarAccess get access => _access;

  /// What went wrong on the last read, while it is wrong.
  String? get error => _error;

  /// Every calendar on the phone, grouped later by account.
  List<PhoneCalendar> get calendars => _calendars;

  /// The phone's calendars by account, accounts in name order.
  Map<String, List<PhoneCalendar>> get calendarsByAccount {
    final byAccount = <String, List<PhoneCalendar>>{};
    for (final c in _calendars) {
      byAccount.putIfAbsent(c.accountName, () => []).add(c);
    }
    final keys = byAccount.keys.toList()..sort();
    return {for (final k in keys) k: byAccount[k]!};
  }

  /// Whether [calendar]'s events are shown.
  bool isVisible(PhoneCalendar calendar) {
    if (_hidden.contains(calendar.id)) return false;
    if (calendar.hiddenOnDevice) return _shown.contains(calendar.id);
    return true;
  }

  /// Reads the saved settings and, if calendars are on and still allowed,
  /// the events. Safe to call again.
  Future<void> load() async {
    _enabled = await _read(enabledPrefKey) == 'true';
    _hidden = _readSet(await _read(hiddenPrefKey));
    _shown = _readSet(await _read(shownPrefKey));
    try {
      // Never prompts: only says whether there is anything to ask for.
      _access = await _device.access();
    } catch (e) {
      _logger.warning('Could not read calendar access: $e');
    }
    if (_disposed) return;
    _loaded = true;
    notifyListeners();
    if (_enabled) await refresh();
  }

  /// Asks for access if it can, then turns calendars on. Returns the access
  /// the phone gave, so the caller can explain a refusal.
  Future<CalendarAccess> connect() async {
    _setBusy(true);
    try {
      var access = await _device.access();
      if (access == CalendarAccess.notAsked) {
        access = await _device.requestAccess();
      }
      if (_disposed) return access;
      _access = access;
      if (access == CalendarAccess.granted) {
        _enabled = true;
        await _write(enabledPrefKey, 'true');
        await _reload();
      }
      return access;
    } catch (e, stackTrace) {
      _logger.error('Could not connect phone calendars', e, stackTrace);
      _error = 'Could not read your calendars.';
      return _access;
    } finally {
      _setBusy(false);
    }
  }

  /// Stops showing calendars. Access stays granted at the system level; the
  /// phone's settings are where it is revoked.
  Future<void> disconnect() async {
    _enabled = false;
    _calendars = const [];
    _byDay = const {};
    _error = null;
    notifyListeners();
    await _write(enabledPrefKey, 'false');
  }

  /// Shows or hides one calendar's events.
  Future<void> setVisible(PhoneCalendar calendar, bool visible) async {
    if (visible) {
      _hidden.remove(calendar.id);
      if (calendar.hiddenOnDevice) _shown.add(calendar.id);
    } else {
      _hidden.add(calendar.id);
      _shown.remove(calendar.id);
    }
    notifyListeners();
    await _write(hiddenPrefKey, jsonEncode(_hidden.toList()..sort()));
    await _write(shownPrefKey, jsonEncode(_shown.toList()..sort()));
    await _reloadEvents();
  }

  /// Opens the phone's settings for this app, after a permanent refusal.
  /// Some phones refuse to open them; then the user is told where to go.
  Future<void> openSettings() async {
    try {
      await _device.openSettings();
    } catch (e, stackTrace) {
      _logger.warning('Could not open app settings: $e', e, stackTrace);
      AppNotices.error(settingsUnavailableMessage);
    }
  }

  /// Said when the phone will not open this app's settings page.
  static const String settingsUnavailableMessage =
      "Couldn't open Settings. Open your phone's Settings, find Chronos, "
      'and allow access to Calendar.';

  /// Re-reads access, calendars and events. Call on app resume: events
  /// change in other apps, and access can be revoked in settings.
  Future<void> refresh() async {
    if (!_enabled || _busy) return;
    _setBusy(true);
    try {
      _access = await _device.access();
      if (_disposed) return;
      if (_access != CalendarAccess.granted) {
        // Revoked in settings: show nothing, keep the user's choice so it
        // comes back if access does.
        _calendars = const [];
        _byDay = const {};
        notifyListeners();
        return;
      }
      await _reload();
    } catch (e, stackTrace) {
      _logger.error('Could not refresh phone calendars', e, stackTrace);
      _error = 'Could not read your calendars.';
      AppNotices.error(_error!);
    } finally {
      _setBusy(false);
    }
  }

  Future<void> _reload() async {
    _calendars = await _device.calendars();
    if (_disposed) return;
    await _reloadEvents();
  }

  Future<void> _reloadEvents() async {
    if (!_enabled || _access != CalendarAccess.granted) return;
    final now = _clock();
    final today = DateTime(now.year, now.month, now.day);
    final from = today.subtract(const Duration(days: daysBack));
    final to = today.add(const Duration(days: daysAhead));
    final visible = {
      for (final c in _calendars)
        if (isVisible(c)) c.id: c,
    };
    try {
      final events = await _device.events(from, to, visible.keys.toList());
      if (_disposed) return;
      _byDay = groupEventsByDay(events, visible, from: from, to: to);
      _error = null;
    } catch (e, stackTrace) {
      _logger.error('Could not read calendar events', e, stackTrace);
      _error = 'Could not read your calendar events.';
      AppNotices.error(_error!);
    }
    if (!_disposed) notifyListeners();
  }

  /// The events on [date]'s calendar day.
  List<ScheduleCalendarEvent> on(DateTime date) =>
      _byDay[DateTime(date.year, date.month, date.day)] ?? const [];

  /// What the schedule reads: an immutable snapshot, a new one per change.
  ///
  /// Not `this`: this class is a [ChangeNotifier], and handing a Listenable
  /// to a plain Provider is an error (provider's debug check), and would not
  /// rebuild the schedule anyway. A fresh snapshot does both right.
  ScheduleCalendarEvents get schedule =>
      CalendarEventsSnapshot(_byDay, opener: openEvent);

  /// Opens the occurrence [id] in the phone's calendar app, then re-reads:
  /// it may have been edited or deleted there.
  Future<void> openEvent(String id) async {
    try {
      await _device.openEvent(id);
    } catch (e, stackTrace) {
      _logger.warning('Could not open calendar event: $e', e, stackTrace);
      AppNotices.error(openEventFailedMessage);
      return;
    }
    await refresh();
  }

  /// Said when the phone's calendar app will not show the event.
  static const String openEventFailedMessage =
      "Couldn't open that event. It may have been deleted, or your calendar "
      'app is busy.';

  void _setBusy(bool value) {
    if (_disposed) return;
    _busy = value;
    notifyListeners();
  }

  Future<String?> _read(String key) async {
    final repo = _prefRepo;
    if (repo == null) return null;
    final result = await repo.get(key);
    return result.fold(
      onSuccess: (v) => v,
      onFailure: (f) {
        _logger.warning('Could not read $key: ${f.message}');
        return null;
      },
    );
  }

  Future<void> _write(String key, String value) async {
    final result = await _prefRepo?.set(key, value);
    result?.fold(
      onSuccess: (_) => null,
      onFailure: (f) => _logger.error('Could not save $key: ${f.message}'),
    );
  }

  static Set<String> _readSet(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    try {
      return {for (final v in jsonDecode(raw) as List) v as String};
    } catch (_) {
      return {};
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Puts each event on every day in `[from, to)` it touches, all-day events
/// first, then by start time.
///
/// A timed event that crosses midnight shows on both days. An all-day
/// event's end is exclusive, so a one-day event is on one day.
@visibleForTesting
Map<DateTime, List<ScheduleCalendarEvent>> groupEventsByDay(
  List<PhoneCalendarEvent> events,
  Map<String, PhoneCalendar> calendars, {
  required DateTime from,
  required DateTime to,
}) {
  final byDay = <DateTime, List<ScheduleCalendarEvent>>{};
  for (final e in events) {
    final calendar = calendars[e.calendarId];
    if (calendar == null) continue;
    final shown = ScheduleCalendarEvent(
      id: e.id,
      title: e.title,
      start: e.start,
      end: e.end,
      allDay: e.allDay,
      calendarName: calendar.name,
      accountName: calendar.accountName,
      color: calendar.color,
    );
    var day = DateTime(e.start.year, e.start.month, e.start.day);
    if (day.isBefore(from)) day = from;
    // A zero-length event still belongs to the day it is on.
    final last = e.end.isAfter(e.start)
        ? e.end
        : e.start.add(
            const Duration(microseconds: 1),
          );
    while (day.isBefore(last) && day.isBefore(to)) {
      byDay.putIfAbsent(day, () => []).add(shown);
      day = DateTime(day.year, day.month, day.day + 1);
    }
  }
  for (final list in byDay.values) {
    list.sort((a, b) {
      if (a.allDay != b.allDay) return a.allDay ? -1 : 1;
      final byStart = a.start.compareTo(b.start);
      return byStart != 0 ? byStart : a.title.compareTo(b.title);
    });
  }
  return byDay;
}

/// A read-only view of the events by day, for the schedule.
@immutable
class CalendarEventsSnapshot implements ScheduleCalendarEvents {
  const CalendarEventsSnapshot(
    this._byDay, {
    Future<void> Function(String)? opener,
  }) : _opener = opener;

  final Map<DateTime, List<ScheduleCalendarEvent>> _byDay;
  final Future<void> Function(String id)? _opener;

  @override
  Future<void> open(ScheduleCalendarEvent event) async =>
      _opener?.call(event.id);

  @override
  List<ScheduleCalendarEvent> on(DateTime date) =>
      _byDay[DateTime(date.year, date.month, date.day)] ?? const [];
}
