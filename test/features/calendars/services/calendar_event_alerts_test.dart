import 'package:flutter_test/flutter_test.dart';

import 'package:chronosky/domain/event_alert.dart';
import 'package:chronosky/domain/reminder_style.dart';
import 'package:chronosky/features/calendars/services/calendar_event_alerts.dart';
import 'package:chronosky/features/notifications/services/alarm_ringer.dart';
import 'package:chronosky/features/notifications/services/scheduled_notification.dart';

void main() {
  final now = DateTime(2026, 12, 18, 8);
  PendingEventAlert pending(
    String id,
    DateTime start, {
    EventAlert alert = const EventAlert(enabled: true, leadMinutes: 10),
  }) =>
      PendingEventAlert(
        eventId: id,
        title: id,
        start: start,
        calendarName: 'Work',
        alert: alert,
      );
  CalendarAlerts state(List<PendingEventAlert> alerts) => CalendarAlerts(
        ready: true,
        alerts: alerts,
        from: DateTime(2026, 12, 11),
        to: DateTime(2027, 1, 8),
      );

  group('calendarEventNotifications', () {
    test('one per event still ahead, lead time before it', () {
      final items = calendarEventNotifications(
        state([
          pending('standup', DateTime(2026, 12, 18, 9)),
          pending('earlier', DateTime(2026, 12, 18, 8, 5)),
        ]),
        now,
      );

      final item = items.single;
      expect(item.kind, ScheduledNotificationKind.calendarEvent);
      expect(item.ownerId, 'standup');
      expect(item.fireAt, DateTime(2026, 12, 18, 8, 50));
      expect(item.body, 'Starts in 10 minutes, at 09:00 · Work');
      expect(item.rings, isFalse);
    });

    test('a ring alert rings its song', () {
      final item = calendarEventNotifications(
        state([
          pending(
            'standup',
            DateTime(2026, 12, 18, 9),
            alert: const EventAlert(
              enabled: true,
              style: ReminderStyle.ring,
              sound: 'songs/a.mp3',
            ),
          ),
        ]),
        now,
      ).single;
      expect(item.rings, isTrue);
      expect(item.soundPath, 'songs/a.mp3');
    });

    test('an end alert fires its lead before the end, as its own kind', () {
      final items = calendarEventNotifications(
        state([
          PendingEventAlert(
            eventId: 'review',
            title: 'Review',
            start: DateTime(2026, 12, 18, 9),
            end: DateTime(2026, 12, 18, 10),
            calendarName: 'Work',
            alert: const EventAlert(
              enabled: true,
              leadMinutes: 10,
              endEnabled: true,
              endLeadMinutes: 5,
            ),
          ),
        ]),
        now,
      );

      expect(
        items.map((n) => (n.kind, n.fireAt)),
        [
          (
            ScheduledNotificationKind.calendarEvent,
            DateTime(2026, 12, 18, 8, 50)
          ),
          (
            ScheduledNotificationKind.calendarEventEnd,
            DateTime(2026, 12, 18, 9, 55),
          ),
        ],
      );
      expect(items.last.body, 'Ends in 5 minutes, at 10:00 · Work');
      expect(items.first.notificationId, isNot(items.last.notificationId));
    });

    test('nothing before calendars have been read', () {
      expect(calendarEventNotifications(CalendarAlerts.unknown, now), isEmpty);
    });
  });

  group('calendarEventStillExists', () {
    RingerPayload payload(String id, DateTime at) => RingerPayload(
          kind: ScheduledNotificationKind.calendarEvent,
          ownerId: id,
          originalFireAt: at,
        );

    test('true while the event still alerts', () {
      final s = state([pending('standup', DateTime(2026, 12, 18, 9))]);
      expect(
        calendarEventStillExists(s, payload('standup', now)),
        isTrue,
      );
    });

    test('false for one gone from the days that were read', () {
      expect(calendarEventStillExists(state([]), payload('gone', now)), false);
    });

    test('unknown outside the days read, or before any read', () {
      expect(
        calendarEventStillExists(
          state([]),
          payload('old', DateTime(2026, 11, 1)),
        ),
        isNull,
      );
      expect(
        calendarEventStillExists(CalendarAlerts.unknown, payload('x', now)),
        isNull,
      );
    });

    test('a ringing end alert checks the end switch', () {
      final s = state([
        PendingEventAlert(
          eventId: 'review',
          title: 'Review',
          start: DateTime(2026, 12, 18, 9),
          end: DateTime(2026, 12, 18, 10),
          calendarName: 'Work',
          alert: const EventAlert(enabled: true),
        ),
      ]);
      expect(
        calendarEventStillExists(
          s,
          RingerPayload(
            kind: ScheduledNotificationKind.calendarEventEnd,
            ownerId: 'review',
            originalFireAt: now,
          ),
        ),
        isFalse,
        reason: 'its end alert was switched off',
      );
    });

    test('speaks only for calendar events', () {
      expect(
        calendarEventStillExists(
          state([]),
          RingerPayload(
            kind: ScheduledNotificationKind.reminder,
            ownerId: 'task',
            originalFireAt: now,
          ),
        ),
        isNull,
      );
    });
  });
}
