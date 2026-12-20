import 'dart:io' show Platform;

import 'package:device_calendar_plus/device_calendar_plus.dart' as plugin;
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;

/// Whether Chronos may read the phone's calendars.
enum CalendarAccess {
  /// Reading is allowed.
  granted,

  /// Not asked yet, or declined once and still askable.
  notAsked,

  /// Declined for good, or blocked by device policy: only the system
  /// settings can change it.
  denied,

  /// This platform has no phone calendars to read (desktop, web).
  unavailable,
}

/// A calendar on the phone: one of an account's calendars.
@immutable
class PhoneCalendar {
  const PhoneCalendar({
    required this.id,
    required this.name,
    this.accountName = '',
    this.color,
    this.hiddenOnDevice = false,
  });

  final String id;
  final String name;

  /// The account it belongs to, usually an email address. Two Google
  /// accounts on one phone show up here as two account names.
  final String accountName;
  final Color? color;

  /// Hidden in the phone's own calendar app; Chronos hides it by default too.
  final bool hiddenOnDevice;
}

/// One occurrence of an event on a phone calendar.
@immutable
class PhoneCalendarEvent {
  const PhoneCalendarEvent({
    required this.id,
    required this.calendarId,
    required this.title,
    required this.start,
    required this.end,
    required this.allDay,
  });

  /// Stable per occurrence: a repeating event has one per day it happens.
  final String id;
  final String calendarId;
  final String title;

  /// Local wall-clock. For all-day events, midnight of the first day, and
  /// [end] is midnight after the last (half-open).
  final DateTime start;
  final DateTime end;
  final bool allDay;
}

/// The phone's calendars, read-only (ADR 0020).
///
/// A seam at the platform boundary, so the state and every screen above it
/// are testable without the plugin, and so the plugin — still pre-1.0 — can
/// be replaced without touching them.
abstract interface class DeviceCalendars {
  Future<CalendarAccess> access();

  /// Shows the system prompt when it still can; otherwise reports the state.
  Future<CalendarAccess> requestAccess();

  /// Opens the app's system settings, the only way back from [denied].
  Future<void> openSettings();

  /// Shows the occurrence [id] in the phone's own calendar screen, where it
  /// can be edited. Completes when that screen is closed.
  Future<void> openEvent(String id);

  Future<List<PhoneCalendar>> calendars();

  /// Occurrences overlapping `[from, to)` on [calendarIds].
  Future<List<PhoneCalendarEvent>> events(
    DateTime from,
    DateTime to,
    List<String> calendarIds,
  );
}

/// Where there are no phone calendars: every call answers "unavailable".
class UnavailableDeviceCalendars implements DeviceCalendars {
  const UnavailableDeviceCalendars();

  @override
  Future<CalendarAccess> access() async => CalendarAccess.unavailable;

  @override
  Future<CalendarAccess> requestAccess() async => CalendarAccess.unavailable;

  @override
  Future<void> openSettings() async {}

  @override
  Future<void> openEvent(String id) async {}

  @override
  Future<List<PhoneCalendar>> calendars() async => const [];

  @override
  Future<List<PhoneCalendarEvent>> events(
    DateTime from,
    DateTime to,
    List<String> calendarIds,
  ) async =>
      const [];
}

/// [DeviceCalendars] over `device_calendar_plus`: Android's Calendar
/// Provider and iOS EventKit.
class PluginDeviceCalendars implements DeviceCalendars {
  PluginDeviceCalendars({plugin.DeviceCalendar? calendar})
      : _calendar = calendar ?? plugin.DeviceCalendar.instance;

  final plugin.DeviceCalendar _calendar;

  /// The platforms the plugin supports.
  static bool get isSupported =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  /// The real adapter where it can work, the inert one elsewhere.
  static DeviceCalendars forThisPlatform() => isSupported
      ? PluginDeviceCalendars()
      : const UnavailableDeviceCalendars();

  static CalendarAccess _map(plugin.CalendarPermissionStatus status) =>
      switch (status) {
        plugin.CalendarPermissionStatus.granted => CalendarAccess.granted,
        plugin.CalendarPermissionStatus.notDetermined =>
          CalendarAccess.notAsked,
        // Write-only cannot read, which is all this feature does.
        plugin.CalendarPermissionStatus.writeOnly => CalendarAccess.notAsked,
        plugin.CalendarPermissionStatus.denied ||
        plugin.CalendarPermissionStatus.restricted =>
          CalendarAccess.denied,
      };

  @override
  Future<CalendarAccess> access() async =>
      _map(await _calendar.hasPermissions());

  @override
  Future<CalendarAccess> requestAccess() async =>
      _map(await _calendar.requestPermissions());

  @override
  Future<void> openSettings() => _calendar.openAppSettings();

  // The view screen, not the editor: Android's Google Calendar opens a
  // blank new event for `edit: true`, and the view screen offers Edit.
  @override
  Future<void> openEvent(String id) => _calendar.showEventModal(id);

  @override
  Future<List<PhoneCalendar>> calendars() async => [
        for (final c in await _calendar.listCalendars())
          PhoneCalendar(
            id: c.id,
            name: c.name,
            accountName: c.accountName ?? '',
            color: c.color,
            hiddenOnDevice: c.hidden,
          ),
      ];

  @override
  Future<List<PhoneCalendarEvent>> events(
    DateTime from,
    DateTime to,
    List<String> calendarIds,
  ) async {
    // An empty filter means "all" to the plugin; here it means none.
    if (calendarIds.isEmpty) return const [];
    final events = await _calendar.listEvents(
      from,
      to,
      calendarIds: calendarIds,
    );
    return [
      for (final e in events)
        if (e.status != plugin.EventStatus.canceled)
          PhoneCalendarEvent(
            id: e.instanceId,
            calendarId: e.calendarId,
            title: e.title,
            start: e.isAllDay ? _floating(e.startDate) : e.startDate.toLocal(),
            end: e.isAllDay ? _floating(e.endDate) : e.endDate.toLocal(),
            allDay: e.isAllDay,
          ),
    ];
  }

  /// An all-day date is floating: its calendar day, wherever the phone is.
  static DateTime _floating(DateTime d) => DateTime(d.year, d.month, d.day);
}
