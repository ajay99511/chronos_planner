import 'dart:async';

import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import 'package:chronosky/core/logger.dart';
import 'package:chronosky/features/calendars/services/calendar_background_refresh.dart';
import 'package:chronosky/features/calendars/services/device_calendars.dart';
import 'package:chronosky/features/calendars/state/phone_calendars_provider.dart';
import 'package:chronosky/features/schedule/ui/calendar_events.dart';
import 'package:chronosky/persistence/preference_repository.dart';

/// The providers that put the phone's calendars on the schedule (ADR 0020),
/// as the app shell registers them.
///
/// One function, so the app and its test wire them the same way: the first
/// version was wired by hand in `main.dart`, handed the ChangeNotifier
/// itself to a plain ProxyProvider, and crashed the schedule in debug while
/// every unit test passed.
List<SingleChildWidget> calendarProviders({
  required DeviceCalendars device,
  required Logger logger,
  PreferenceRepository? prefRepo,
  CalendarBackgroundRefresh background = const NoCalendarBackgroundRefresh(),
}) =>
    [
      // Off until the user turns it on in Profile; loading only reads the
      // saved choice and the current permission, never prompting.
      ChangeNotifierProvider<PhoneCalendarsProvider>(
        create: (_) {
          final calendars = PhoneCalendarsProvider(
            device: device,
            prefRepo: prefRepo,
            logger: logger,
            background: background,
          );
          unawaited(calendars.load());
          return calendars;
        },
      ),
      // The schedule sees only an immutable snapshot, rebuilt on every
      // change, so it never imports this feature.
      ProxyProvider<PhoneCalendarsProvider, ScheduleCalendarEvents>(
        update: (_, calendars, __) => calendars.schedule,
      ),
    ];
