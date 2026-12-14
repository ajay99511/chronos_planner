import 'dart:async';

import 'package:chronosky/features/notifications/services/alarm_ringer.dart';
import 'package:chronosky/features/notifications/services/notification_source.dart';
import 'package:chronosky/features/notifications/services/scheduled_notification.dart';
import 'package:flutter_test/flutter_test.dart';

/// The contract the coordinator relies on when it resubscribes.
void main() {
  ScheduledNotification at(DateTime t) => ScheduledNotification(
        kind: ScheduledNotificationKind.reminder,
        ownerId: 'x',
        title: 't',
        body: 'b',
        fireAt: t,
      );

  test('projects nothing before anything is heard', () {
    final source = StreamNotificationSource<List<DateTime>>(
      name: 'test',
      watch: () => const Stream.empty(),
      project: (times, _) => [for (final t in times) at(t)],
      initial: const [],
    );
    expect(source.project(DateTime(2026)), isEmpty);
  });

  test('projects the latest value and reports each change', () async {
    final controller = StreamController<List<DateTime>>();
    addTearDown(controller.close);
    final source = StreamNotificationSource<List<DateTime>>(
      name: 'test',
      watch: () => controller.stream,
      project: (times, _) => [for (final t in times) at(t)],
      initial: const [],
    );
    var changes = 0;
    final sub = source.listen(onChange: () => changes++, onError: (_) {});
    addTearDown(sub.cancel);

    controller.add([DateTime(2027)]);
    controller.add([DateTime(2027), DateTime(2028)]);
    await pumpEventQueue();

    expect(changes, 2);
    expect(source.project(DateTime(2026)), hasLength(2));
  });

  test('every listen opens a fresh stream', () async {
    // A date-bound query only moves with the calendar if resubscribing
    // actually re-runs it.
    var opened = 0;
    final source = StreamNotificationSource<int>(
      name: 'test',
      watch: () {
        opened++;
        return Stream.value(opened);
      },
      project: (_, __) => const [],
      initial: 0,
    );
    await source.listen(onChange: () {}, onError: (_) {}).cancel();
    await source.listen(onChange: () {}, onError: (_) {}).cancel();
    expect(opened, 2);
  });

  test('stream errors reach onError', () async {
    final source = StreamNotificationSource<int>(
      name: 'test',
      watch: () => Stream.error(StateError('boom')),
      project: (_, __) => const [],
      initial: 0,
    );
    final errors = <Object>[];
    final sub = source.listen(onChange: () {}, onError: errors.add);
    addTearDown(sub.cancel);
    await pumpEventQueue();
    expect(errors.single, isA<StateError>());
  });

  test('knows nothing about owners until the stream has delivered', () async {
    final controller = StreamController<List<String>>();
    addTearDown(controller.close);
    final source = StreamNotificationSource<List<String>>(
      name: 'test',
      watch: () => controller.stream,
      project: (_, __) => const [],
      initial: const [],
      exists: (ids, payload) => ids.contains(payload.ownerId),
    );
    final payload = RingerPayload(
      kind: ScheduledNotificationKind.alarm,
      ownerId: 'a',
      originalFireAt: DateTime(2027),
    );
    expect(
      source.stillExists(payload),
      isNull,
      reason: 'an empty initial value is "not loaded", not "deleted"',
    );

    final sub = source.listen(onChange: () {}, onError: (_) {});
    addTearDown(sub.cancel);
    controller.add(const []);
    await pumpEventQueue();
    expect(source.stillExists(payload), isFalse);
    controller.add(const ['a']);
    await pumpEventQueue();
    expect(source.stillExists(payload), isTrue);
  });

  test('a source without an existence check never answers', () {
    final source = StreamNotificationSource<int>(
      name: 'test',
      watch: () => Stream.value(1),
      project: (_, __) => const [],
      initial: 0,
    );
    expect(
      source.stillExists(
        RingerPayload(
          kind: ScheduledNotificationKind.alarm,
          ownerId: 'a',
          originalFireAt: DateTime(2027),
        ),
      ),
      isNull,
    );
  });
}
