import 'dart:async';

import 'package:chronosky/core/logger.dart';
import 'package:chronosky/features/notifications/services/notification_coordinator.dart';
import 'package:chronosky/features/notifications/services/alarm_ringer.dart';
import 'package:chronosky/features/notifications/services/notification_source.dart';
import 'package:chronosky/features/purchases/services/purchase_reminders.dart';
import 'package:chronosky/features/notifications/services/scheduled_notification.dart';
import 'package:chronosky/features/notifications/services/scheduled_notifier.dart';
import 'package:chronosky/features/purchases/data/purchase_model.dart';
import 'package:chronosky/features/workspace/data/todo_item_model.dart';
import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/domain/clock_time.dart';
import 'package:chronosky/domain/reminder_sound.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_purchase_repository.dart';

/// Which deadline nudges the OS should hold. A reminder that never arrives
/// is the failure that matters here, and it is silent — so every rule is
/// pinned without a device.
void main() {
  final dec1 = CalendarDate(2026, 12, 1);
  // Bought Dec 1, 30-day window: last day Dec 31, lead nudge Dec 28.
  final beforeAnything = DateTime(2026, 12, 1, 12);

  List<ScheduledNotification> project(
    List<Purchase> purchases, {
    DateTime? now,
  }) =>
      purchaseNotifications(purchases, now ?? beforeAnything);

  Iterable<ScheduledNotificationKind> kinds(List<ScheduledNotification> n) =>
      n.map((x) => x.kind);

  group('return nudges', () {
    test('a lead nudge and a last-day nudge, both at 9 AM', () {
      final n = project([purchaseFixture(startDate: dec1)]);
      expect(kinds(n), [
        ScheduledNotificationKind.returnLead,
        ScheduledNotificationKind.returnLastDay,
      ]);
      expect(n[0].fireAt, DateTime(2026, 12, 28, 9));
      expect(n[1].fireAt, DateTime(2026, 12, 31, 9));
      expect(n.every((x) => x.ownerId == 'p-1'), isTrue);
    });

    test('the lead honours the purchase\'s own lead days', () {
      final n = project([purchaseFixture(startDate: dec1, returnLeadDays: 7)]);
      expect(n.first.fireAt, DateTime(2026, 12, 24, 9));
    });

    test('says which store and which day, in words', () {
      final n = project([purchaseFixture(startDate: dec1)]);
      expect(n[0].title, 'Return window closing: Headphones');
      expect(n[0].body, 'Last day to return it to Amazon is Thu, Dec 31.');
      expect(n[1].title, 'Last day to return Headphones');
      expect(n[1].body, 'Today is the last day to return it to Amazon.');
    });

    test('omits the store when there is none', () {
      final n = project([purchaseFixture(startDate: dec1, store: '')]);
      expect(n[1].body, 'Today is the last day to return it.');
    });

    test('a lead that would land on or before the purchase is skipped', () {
      // 3-day window, 3-day lead: the lead day is the purchase day itself.
      final n = project([
        purchaseFixture(startDate: dec1, returnWindowDays: 3, returnLeadDays: 3),
      ]);
      expect(kinds(n), [ScheduledNotificationKind.returnLastDay]);
    });

    test('entered late, only the nudges still ahead are kept', () {
      final n = project(
        [purchaseFixture(startDate: dec1)],
        now: DateTime(2026, 12, 29, 8),
      );
      expect(kinds(n), [ScheduledNotificationKind.returnLastDay]);
    });

    test('after 9 AM on the last day nothing is left to schedule', () {
      final n = project(
        [purchaseFixture(startDate: dec1)],
        now: DateTime(2026, 12, 31, 9, 1),
      );
      expect(n, isEmpty);
    });
  });

  group('warranty nudge', () {
    test('arrives 30 days before the warranty ends', () {
      final n = project([
        purchaseFixture(startDate: dec1, returnWindowDays: null, warrantyMonths: 12),
      ]);
      expect(kinds(n), [ScheduledNotificationKind.warrantyEnd]);
      expect(n.single.fireAt, DateTime(2027, 11, 1, 9));
      expect(n.single.body, 'Cover ends Wed, Dec 1. Check it still works before then.');
    });

    test('a warranty shorter than the lead nudges on its last day', () {
      // Feb 1 + 1 month = Mar 1; 30 days earlier is Jan 30, before purchase.
      final n = project(
        [
          purchaseFixture(
            startDate: CalendarDate(2027, 2, 1),
            returnWindowDays: null,
            warrantyMonths: 1,
          ),
        ],
        now: DateTime(2027, 2, 1, 12),
      );
      expect(n.single.fireAt, DateTime(2027, 3, 1, 9));
      expect(n.single.body, 'Cover ends today. Check it still works.');
    });
  });

  group('exclusions', () {
    test('kept: no return nudges, but the warranty stays', () {
      final n = project([
        purchaseFixture(
          startDate: dec1,
          warrantyMonths: 12,
          status: PurchaseStatus.kept,
        ),
      ]);
      expect(kinds(n), [ScheduledNotificationKind.warrantyEnd]);
    });

    test('returned: nothing at all, warranty included', () {
      expect(
        project([
          purchaseFixture(
            startDate: dec1,
            warrantyMonths: 12,
            status: PurchaseStatus.returned,
          ),
        ]),
        isEmpty,
      );
    });

    test('reminders switched off: nothing', () {
      expect(
        project([
          purchaseFixture(startDate: dec1, warrantyMonths: 12, remindersEnabled: false),
        ]),
        isEmpty,
      );
    });

    test('sample purchases never notify', () {
      expect(
        project([purchaseFixture(startDate: dec1, warrantyMonths: 12, isDemo: true)]),
        isEmpty,
      );
    });

    test('no return window means no return nudges', () {
      expect(
        kinds(project([
          purchaseFixture(startDate: dec1, returnWindowDays: null, warrantyMonths: 6),
        ]),),
        isNot(contains(ScheduledNotificationKind.returnLastDay)),
      );
    });
  });

  test('the three nudges of one purchase never share an id', () {
    final n = project([
      purchaseFixture(startDate: dec1, warrantyMonths: 1),
    ]);
    expect(n, hasLength(3));
    expect(n.map((x) => x.notificationId).toSet(), hasLength(3));
  });

  test('no id collides with an alarm or reminder for the same uuid', () {
    const id = '3f2b8a3c-1d1e-4c4f-9d55-2f6b1a7e9c10';
    final ids = {
      for (final kind in ScheduledNotificationKind.values)
        ScheduledNotification(
          kind: kind,
          ownerId: id,
          title: '',
          body: '',
          fireAt: DateTime(2027),
        ).notificationId,
    };
    expect(ids, hasLength(ScheduledNotificationKind.values.length));
  });

  test('time of day can be overridden', () {
    final n = purchaseNotifications(
      [purchaseFixture(startDate: dec1)],
      beforeAnything,
      at: ClockTime.tryParse('18:30'),
    );
    expect(n.last.fireAt, DateTime(2026, 12, 31, 18, 30));
  });

  group('through the coordinator', () {
    late FakePurchaseRepository repo;
    late _RecordingNotifier notifier;
    late NotificationCoordinator coordinator;

    // Fixed to the future so nothing projected is ever in the past, whatever
    // day the suite runs on.
    final start = CalendarDate.today().addDays(1);

    Set<String> synced() =>
        {for (final n in notifier.last) '${n.kind.name}:${n.ownerId}'};

    setUp(() async {
      repo = FakePurchaseRepository();
      notifier = _RecordingNotifier();
      coordinator = NotificationCoordinator(
        sources: [purchaseNotificationSource(repo)],
        logger: const NoOpLogger(),
        notifier: notifier,
      );
      await pumpEventQueue();
    });

    tearDown(() => coordinator.dispose());

    test('adding a purchase schedules its nudges', () async {
      await repo.add(purchaseFixture(startDate: start, warrantyMonths: 12));
      await pumpEventQueue();
      expect(synced(), {
        'returnLead:p-1',
        'returnLastDay:p-1',
        'warrantyEnd:p-1',
      });
    });

    test('marking returned removes all of them on the next sync', () async {
      final p = purchaseFixture(startDate: start, warrantyMonths: 12);
      await repo.add(p);
      await pumpEventQueue();
      await repo.update(p.copyWith(status: PurchaseStatus.returned));
      await pumpEventQueue();
      expect(synced(), isEmpty);
    });

    test('keeping it removes the return nudges only', () async {
      final p = purchaseFixture(startDate: start, warrantyMonths: 12);
      await repo.add(p);
      await pumpEventQueue();
      await repo.update(p.copyWith(status: PurchaseStatus.kept));
      await pumpEventQueue();
      expect(synced(), {'warrantyEnd:p-1'});
    });

    test('deleting removes them', () async {
      final p = purchaseFixture(startDate: start);
      await repo.add(p);
      await pumpEventQueue();
      await repo.delete(p.id);
      await pumpEventQueue();
      expect(synced(), isEmpty);
    });

    test('switching reminders off removes them', () async {
      final p = purchaseFixture(startDate: start);
      await repo.add(p);
      await pumpEventQueue();
      await repo.update(p.copyWith(remindersEnabled: false));
      await pumpEventQueue();
      expect(synced(), isEmpty);
    });

    test('under the cap, a soon alarm beats a distant warranty', () async {
      // Fill the cap with alarms next week, plus one alarm tomorrow, against
      // a warranty a year out. The distant one is what gets trimmed.
      final alarms = _AlarmSource([
        for (var i = 0; i < maxPendingNotifications; i++)
          DateTime.now().add(Duration(days: 2, minutes: i)),
      ]);
      await repo.add(purchaseFixture(
        startDate: start,
        returnWindowDays: null,
        warrantyMonths: 13,
      ),);
      final shared = NotificationCoordinator(
        sources: [purchaseNotificationSource(repo), alarms],
        logger: const NoOpLogger(),
        notifier: notifier,
      );
      addTearDown(shared.dispose);
      await pumpEventQueue();

      expect(notifier.last, hasLength(maxPendingNotifications));
      expect(
        notifier.last.map((n) => n.kind),
        isNot(contains(ScheduledNotificationKind.warrantyEnd)),
      );
    });
  });
}

class _RecordingNotifier implements ScheduledNotifier {
  List<ScheduledNotification> last = const [];

  @override
  Future<void> initialise() async {}

  @override
  Future<bool> hasPermission() async => true;

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<void> sync(
    List<ScheduledNotification> items, {
    ReminderSound reminderSound = ReminderSound.fallback,
  }) async =>
      last = items;

  @override
  Future<void> previewReminderSound({required ReminderSound reminderSound}) async {}

  @override
  Future<void> cancelAll() async {}
}

/// A fixed set of alarms, as a source.
class _AlarmSource implements NotificationSource {
  _AlarmSource(this.times);

  final List<DateTime> times;

  @override
  String get name => 'alarm';

  @override
  bool? stillExists(RingerPayload payload) => null;

  @override
  StreamSubscription<void> listen({
    required void Function() onChange,
    required void Function(Object error) onError,
  }) =>
      Stream<void>.value(null).listen((_) => onChange());

  @override
  List<ScheduledNotification> project(DateTime now) => alarmNotifications([
        for (final (i, t) in times.indexed)
          TodoItem(
            id: 'a$i',
            title: 'Alarm $i',
            createdAt: DateTime(2026),
            itemType: TodoItemType.alarm,
            scheduledAt: t,
          ),
      ], now,);
}
