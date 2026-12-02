import 'dart:async';

import 'package:chronosky/core/services/notification_source.dart';
import 'package:chronosky/core/services/scheduled_notification.dart';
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
}
