import 'package:chronosky/features/calendars/services/device_calendars.dart';

/// Phone calendars held in memory, with the permission answer a test sets.
class FakeDeviceCalendars implements DeviceCalendars {
  FakeDeviceCalendars({
    this.current = CalendarAccess.notAsked,
    this.onRequest = CalendarAccess.granted,
    List<PhoneCalendar> calendars = const [],
    List<PhoneCalendarEvent> events = const [],
  })  : _calendars = calendars,
        _events = events;

  CalendarAccess current;

  /// What the system prompt answers.
  CalendarAccess onRequest;
  List<PhoneCalendar> _calendars;
  List<PhoneCalendarEvent> _events;
  int requests = 0;
  int settingsOpened = 0;
  List<String>? lastQueried;

  set calendarList(List<PhoneCalendar> value) => _calendars = value;
  set eventList(List<PhoneCalendarEvent> value) => _events = value;

  @override
  Future<CalendarAccess> access() async => current;

  @override
  Future<CalendarAccess> requestAccess() async {
    requests++;
    current = onRequest;
    return current;
  }

  @override
  Future<void> openSettings() async {
    if (settingsFail) throw StateError('no settings activity');
    settingsOpened++;
  }

  /// Events shown with [openEvent], in order.
  final List<String> opened = [];

  /// Whether [openEvent] throws, as for an event deleted meanwhile.
  bool openFails = false;

  @override
  Future<void> openEvent(String id) async {
    if (openFails) throw StateError('event not found');
    opened.add(id);
  }

  /// Whether [openSettings] throws, as some phones' settings intents do.
  bool settingsFail = false;

  @override
  Future<List<PhoneCalendar>> calendars() async => _calendars;

  @override
  Future<List<PhoneCalendarEvent>> events(
    DateTime from,
    DateTime to,
    List<String> calendarIds,
  ) async {
    lastQueried = calendarIds;
    return [
      for (final e in _events)
        if (calendarIds.contains(e.calendarId) &&
            e.start.isBefore(to) &&
            e.end.isAfter(from))
          e,
    ];
  }
}
