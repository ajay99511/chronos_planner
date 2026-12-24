import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'package:chronosky/core/logger.dart';
import 'package:chronosky/design_system/app_notices.dart';
import 'package:chronosky/domain/event_alert.dart';
import 'package:chronosky/features/calendars/services/calendar_background_refresh.dart';
import 'package:chronosky/features/calendars/services/calendar_event_alerts.dart';
import 'package:chronosky/features/calendars/services/device_calendars.dart';
import 'package:chronosky/features/schedule/ui/calendar_events.dart';
import 'package:chronosky/persistence/preference_repository.dart';

/// The phone's calendars on the schedule: whether they are shown, which
/// ones, the events for the weeks around today and the week on screen, and
/// how each calendar and event alerts (ADR 0020).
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
    CalendarBackgroundRefresh background = const NoCalendarBackgroundRefresh(),
  })  : _device = device,
        _logger = logger,
        _prefRepo = prefRepo,
        _clock = clock ?? DateTime.now,
        _background = background;

  final CalendarBackgroundRefresh _background;

  /// Whether the background refresh was last asked to run; null before the
  /// first decision, so the first one is always passed on.
  bool? _backgroundOn;

  /// Whether the user turned calendars on. Off by default: reading someone's
  /// calendar is asked for, never assumed.
  static const String enabledPrefKey = 'phone_calendars_enabled';

  /// Calendars the user switched off, as a JSON list of ids. Stored as the
  /// hidden ones so a calendar added to the phone later shows by default.
  static const String hiddenPrefKey = 'phone_calendars_hidden';

  /// Calendars the user switched on although the phone hides them.
  static const String shownPrefKey = 'phone_calendars_shown';

  /// Each calendar's default alert, as a JSON map of id to [EventAlert].
  static const String calendarAlertsPrefKey = 'phone_calendars_alerts';

  /// Alerts set on single events, overriding their calendar's: a JSON map of
  /// occurrence id to `{alert, day}`. The day lets old ones be pruned.
  static const String eventAlertsPrefKey = 'phone_calendar_event_alerts';

  /// Days before and after today that are always loaded: the schedule's
  /// current week, and the days alerts are armed for. A browsed week
  /// outside them is loaded as well, while it is on screen.
  static const int daysBack = 7;
  static const int daysAhead = calendarAlertHorizonDays;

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

  /// Events as last read, and the days `[_readFrom, _readTo)` they cover.
  List<PhoneCalendarEvent> _events = const [];
  DateTime? _readFrom;
  DateTime? _readTo;

  /// The week the schedule shows, when it is not around today.
  DateTime? _shownFrom;
  DateTime? _shownTo;

  Map<String, EventAlert> _calendarAlerts = {};
  Map<String, _EventAlertOverride> _eventAlerts = {};
  CalendarAlerts _alerts = CalendarAlerts.unknown;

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
    _calendarAlerts = _readCalendarAlerts(await _read(calendarAlertsPrefKey));
    _eventAlerts = _readEventAlerts(await _read(eventAlertsPrefKey));
    _pruneEventAlerts();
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
    _updateBackground();
  }

  /// Whether anything could alert: calendars on, readable, and a reminder
  /// set on some calendar or event. Only then is a background refresh worth
  /// the battery.
  bool get alertsWanted =>
      _enabled &&
      _access == CalendarAccess.granted &&
      (_calendarAlerts.values.any((a) => a.anyOn) ||
          _eventAlerts.values.any((o) => o.alert.anyOn));

  /// Starts or stops the background refresh when [alertsWanted] changes.
  void _updateBackground() {
    if (!_loaded || _disposed) return;
    final wanted = alertsWanted;
    if (wanted == _backgroundOn) return;
    _backgroundOn = wanted;
    unawaited(
      (wanted ? _background.start() : _background.stop()).catchError(
        (Object e, StackTrace stackTrace) => _logger.error(
          'Could not ${wanted ? 'start' : 'stop'} the calendar refresh',
          e,
          stackTrace,
        ),
      ),
    );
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
    _clearEvents();
    _error = null;
    _updateBackground();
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
        _clearEvents();
        _updateBackground();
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

  /// The days always read: a week back to three ahead of today.
  (DateTime, DateTime) _baseWindow() {
    final now = _clock();
    return (
      DateTime(now.year, now.month, now.day - daysBack),
      DateTime(now.year, now.month, now.day + daysAhead),
    );
  }

  Future<void> _reloadEvents() async {
    if (!_enabled || _access != CalendarAccess.granted) return;
    var (from, to) = _baseWindow();
    final shownFrom = _shownFrom;
    final shownTo = _shownTo;
    if (shownFrom != null && shownTo != null) {
      if (shownFrom.isBefore(from)) from = shownFrom;
      if (shownTo.isAfter(to)) to = shownTo;
    }
    final visible = _visibleCalendars();
    try {
      final events = await _device.events(from, to, visible.keys.toList());
      if (_disposed) return;
      _events = events;
      _readFrom = from;
      _readTo = to;
      _rebuild();
      _error = null;
      // The schedule moved to a week outside this read while it ran.
      if (!_covers(_shownFrom, _shownTo)) unawaited(_reloadEvents());
    } catch (e, stackTrace) {
      _logger.error('Could not read calendar events', e, stackTrace);
      _error = 'Could not read your calendar events.';
      AppNotices.error(_error!);
    }
    if (!_disposed) notifyListeners();
  }

  Map<String, PhoneCalendar> _visibleCalendars() => {
        for (final c in _calendars)
          if (isVisible(c)) c.id: c,
      };

  void _clearEvents() {
    _events = const [];
    _readFrom = null;
    _readTo = null;
    _byDay = const {};
    _alerts = CalendarAlerts.unknown;
  }

  /// Re-derives the days and the alerts from the events last read, after a
  /// read or a change of alert; no new read.
  void _rebuild() {
    _updateBackground();
    final from = _readFrom;
    final to = _readTo;
    if (from == null || to == null) return;
    final visible = _visibleCalendars();
    _byDay = groupEventsByDay(
      _events,
      visible,
      from: from,
      to: to,
      alertOf: _alertOf,
    );
    final (alertFrom, alertTo) = _baseWindow();
    _alerts = CalendarAlerts(
      ready: true,
      from: alertFrom,
      to: alertTo,
      alerts: [
        for (final e in _events)
          if (!e.allDay &&
              visible.containsKey(e.calendarId) &&
              !e.start.isBefore(alertFrom) &&
              e.start.isBefore(alertTo))
            if (_alertOf(e).$1 case final alert when alert.anyOn)
              PendingEventAlert(
                eventId: e.id,
                title: e.title,
                start: e.start,
                end: e.end,
                calendarName: visible[e.calendarId]!.name,
                alert: alert,
              ),
      ]..sort((a, b) => a.fireAt.compareTo(b.fireAt)),
    );
  }

  /// The events on [date]'s calendar day.
  List<ScheduleCalendarEvent> on(DateTime date) =>
      _byDay[DateTime(date.year, date.month, date.day)] ?? const [];

  // ── Alerts ──────────────────────────────────────

  /// [event]'s alert in force, and whether it was set on the event itself.
  (EventAlert, bool) _alertOf(PhoneCalendarEvent event) {
    final own = _eventAlerts[event.id];
    if (own != null) return (own.alert, true);
    return (_calendarAlerts[event.calendarId] ?? EventAlert.off, false);
  }

  /// [calendar]'s default alert: off until the user sets one.
  EventAlert calendarAlert(PhoneCalendar calendar) =>
      _calendarAlerts[calendar.id] ?? EventAlert.off;

  /// Sets the alert every event on [calendar] has unless it has its own.
  Future<void> setCalendarAlert(
    PhoneCalendar calendar,
    EventAlert alert,
  ) async {
    _calendarAlerts[calendar.id] = alert;
    _rebuild();
    notifyListeners();
    await _write(
      calendarAlertsPrefKey,
      jsonEncode({
        for (final MapEntry(:key, :value) in _calendarAlerts.entries)
          key: value.toJson(),
      }),
    );
  }

  /// Sets the occurrence [eventId]'s own alert, or with null returns it to
  /// its calendar's default.
  Future<void> setEventAlert(String eventId, EventAlert? alert) async {
    if (alert == null) {
      _eventAlerts.remove(eventId);
    } else {
      final event = _events.where((e) => e.id == eventId).firstOrNull;
      final now = _clock();
      final start = event?.start ?? now;
      _eventAlerts[eventId] = _EventAlertOverride(
        alert,
        DateTime(start.year, start.month, start.day),
      );
    }
    _rebuild();
    notifyListeners();
    await _writeEventAlerts();
  }

  /// What the notification schedule reads; see [watchAlerts].
  CalendarAlerts get alerts => _alerts;

  /// [alerts] now and after every change to them, for the notification
  /// schedule. A fresh stream per call, as a `NotificationSource` must give.
  Stream<CalendarAlerts> watchAlerts() {
    late final StreamController<CalendarAlerts> controller;
    CalendarAlerts? last;
    void push() {
      // Everything else this provider notifies about (busy, errors) leaves
      // the alerts alone; re-syncing the OS schedule for it would be waste.
      if (_alerts == last || controller.isClosed) return;
      last = _alerts;
      controller.add(_alerts);
    }

    controller = StreamController<CalendarAlerts>(
      onListen: () {
        if (_disposed) return;
        addListener(push);
        push();
      },
      onCancel: () {
        if (!_disposed) removeListener(push);
        // One listener per stream: once it has gone, so has the stream.
        return controller.close();
      },
    );
    return controller.stream;
  }

  /// Drops overrides for events more than [daysBack] days gone, so the
  /// preference does not grow for ever.
  void _pruneEventAlerts() {
    final (from, _) = _baseWindow();
    _eventAlerts.removeWhere((_, o) => o.day.isBefore(from));
  }

  Future<void> _writeEventAlerts() => _write(
        eventAlertsPrefKey,
        jsonEncode({
          for (final MapEntry(:key, :value) in _eventAlerts.entries)
            key: {
              'alert': value.alert.toJson(),
              'day': value.day.toIso8601String(),
            },
        }),
      );

  /// Whether the last read covers `[from, to)`; true when there is
  /// nothing to cover.
  bool _covers(DateTime? from, DateTime? to) {
    if (from == null || to == null) return true;
    final readFrom = _readFrom;
    final readTo = _readTo;
    return readFrom != null &&
        readTo != null &&
        !from.isBefore(readFrom) &&
        !to.isAfter(readTo);
  }

  /// Asks that the days `[from, to)` be read, because the schedule is
  /// showing them. Nothing to do when they already are.
  void showRange(DateTime from, DateTime to) {
    final (baseFrom, baseTo) = _baseWindow();
    final aroundToday = !from.isBefore(baseFrom) && !to.isAfter(baseTo);
    _shownFrom = aroundToday ? null : from;
    _shownTo = aroundToday ? null : to;
    if (_readFrom == null || _covers(from, to)) return;
    // A refresh in flight re-checks the range when it lands.
    if (_busy) return;
    unawaited(_reloadEvents());
  }

  /// What the schedule reads: an immutable snapshot, a new one per change.
  ///
  /// Not `this`: this class is a [ChangeNotifier], and handing a Listenable
  /// to a plain Provider is an error (provider's debug check), and would not
  /// rebuild the schedule anyway. A fresh snapshot does both right.
  ScheduleCalendarEvents get schedule => CalendarEventsSnapshot(
        _byDay,
        opener: openEvent,
        alertSetter: setEventAlert,
        rangeShower: showRange,
      );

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

  static Map<String, EventAlert> _readCalendarAlerts(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    try {
      return {
        for (final MapEntry(:key, :value)
            in (jsonDecode(raw) as Map<String, dynamic>).entries)
          key: EventAlert.fromJson(value),
      };
    } catch (_) {
      return {};
    }
  }

  static Map<String, _EventAlertOverride> _readEventAlerts(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    try {
      final result = <String, _EventAlertOverride>{};
      for (final MapEntry(:key, :value)
          in (jsonDecode(raw) as Map<String, dynamic>).entries) {
        if (value is! Map) continue;
        final day = DateTime.tryParse(value['day'] as String? ?? '');
        if (day == null) continue;
        result[key] =
            _EventAlertOverride(EventAlert.fromJson(value['alert']), day);
      }
      return result;
    } catch (_) {
      return {};
    }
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
  (EventAlert, bool) Function(PhoneCalendarEvent event)? alertOf,
}) {
  final byDay = <DateTime, List<ScheduleCalendarEvent>>{};
  for (final e in events) {
    final calendar = calendars[e.calendarId];
    if (calendar == null) continue;
    final (alert, custom) = alertOf?.call(e) ?? (EventAlert.off, false);
    final shown = ScheduleCalendarEvent(
      id: e.id,
      title: e.title,
      start: e.start,
      end: e.end,
      allDay: e.allDay,
      calendarId: calendar.id,
      calendarName: calendar.name,
      accountName: calendar.accountName,
      color: calendar.color,
      alert: alert,
      alertIsCustom: custom,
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
    Future<void> Function(String id, EventAlert? alert)? alertSetter,
    void Function(DateTime from, DateTime to)? rangeShower,
  })  : _opener = opener,
        _alertSetter = alertSetter,
        _rangeShower = rangeShower;

  final Map<DateTime, List<ScheduleCalendarEvent>> _byDay;
  final Future<void> Function(String id)? _opener;
  final Future<void> Function(String id, EventAlert? alert)? _alertSetter;
  final void Function(DateTime from, DateTime to)? _rangeShower;

  @override
  Future<void> open(ScheduleCalendarEvent event) async =>
      _opener?.call(event.id);

  @override
  Future<void> setAlert(ScheduleCalendarEvent event, EventAlert? alert) async =>
      _alertSetter?.call(event.id, alert);

  @override
  void showRange(DateTime from, DateTime to) => _rangeShower?.call(from, to);

  @override
  List<ScheduleCalendarEvent> on(DateTime date) =>
      _byDay[DateTime(date.year, date.month, date.day)] ?? const [];
}

/// An alert set on one event, and the day of that event, for pruning.
@immutable
class _EventAlertOverride {
  const _EventAlertOverride(this.alert, this.day);

  final EventAlert alert;
  final DateTime day;
}
