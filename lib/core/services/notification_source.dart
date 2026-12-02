import 'dart:async';

import 'package:chronosky/core/services/scheduled_notification.dart';

/// One feature's contribution to the OS notification schedule.
///
/// [NotificationCoordinator] is the single owner of that schedule (ADR 0010),
/// and every feature that notifies has to reach it. Before this seam the
/// coordinator imported each feature's repository and projection, so every new
/// source made the notifications feature depend on one more feature — and the
/// feature map's dependency tangle grew with it.
///
/// Now a source is assembled where everything may be imported, the
/// composition root, and the coordinator sees only this: something to listen
/// to, and a pure projection of what it last heard.
abstract interface class NotificationSource {
  /// Short name for logs: `alarm`, `schedule`, `purchases`.
  String get name;

  /// Starts listening. [onChange] fires after each new value is stored;
  /// [onError] on a stream failure.
  ///
  /// Called again on every resubscribe — after an error, and on
  /// `NotificationCoordinator.refresh` — so an implementation must open a
  /// fresh stream each time rather than reuse one. That is what lets a
  /// date-bound query, such as the rolling week, move with the calendar.
  StreamSubscription<void> listen({
    required void Function() onChange,
    required void Function(Object error) onError,
  });

  /// What the OS should hold for this source as of [now], from the most
  /// recent value heard. Pure; empty before anything has been heard.
  List<ScheduledNotification> project(DateTime now);
}

/// A [NotificationSource] over a repository stream and a pure projection.
class StreamNotificationSource<T> implements NotificationSource {
  StreamNotificationSource({
    required this.name,
    required Stream<T> Function() watch,
    required List<ScheduledNotification> Function(T value, DateTime now)
        project,
    required T initial,
  })  : _watch = watch,
        _project = project,
        _latest = initial;

  @override
  final String name;

  final Stream<T> Function() _watch;
  final List<ScheduledNotification> Function(T value, DateTime now) _project;
  T _latest;

  @override
  StreamSubscription<void> listen({
    required void Function() onChange,
    required void Function(Object error) onError,
  }) =>
      _watch().listen(
        (value) {
          _latest = value;
          onChange();
        },
        onError: onError,
      );

  @override
  List<ScheduledNotification> project(DateTime now) => _project(_latest, now);
}
