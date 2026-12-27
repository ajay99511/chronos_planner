import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:chronosky/features/notifications/services/alarm_ringer.dart';
import 'package:chronosky/core/logger.dart';
import 'package:chronosky/design_system/app_notices.dart';
import 'package:chronosky/features/notifications/services/notification_source.dart';
import 'package:chronosky/features/notifications/services/scheduled_notification.dart';
import 'package:chronosky/features/notifications/services/scheduled_notifier.dart';
import 'package:chronosky/persistence/preference_repository.dart';
import 'package:chronosky/domain/reminder_sound.dart';
import 'package:chronosky/domain/reminder_tone.dart';

/// The single owner of the operating system's notification schedule.
///
/// ## Why this exists at all
/// [ScheduledNotifier.sync] replaces the *whole* OS schedule, which is what
/// keeps it from drifting out of step with what the user sees (ADR 0010). That
/// guarantee only holds while one object calls it. Two services each syncing
/// their own slice would alternately erase each other, and the loser would
/// silently stop delivering — with nothing in the UI to show it.
///
/// So every source converges here — todo alarms, task reminders, purchase
/// deadlines — each as a [NotificationSource] assembled by the composition
/// root, and leaves as one list of [ScheduledNotification]. The coordinator
/// knows no feature by name; adding a source is a change to `main.dart`, not
/// to this class.
///
/// ## What it is not
/// It does not ring anything. `AlarmSchedulerService` still owns the in-app
/// experience — the wall-clock timer, the looping sound and the dismiss
/// overlay — because that is a different job with a different lifetime. The
/// two are deliberately not mutually exclusive; see ADR 0010.
class NotificationCoordinator extends ChangeNotifier {
  NotificationCoordinator({
    required List<NotificationSource> sources,
    required Logger logger,
    PreferenceRepository? prefRepo,
    ScheduledNotifier? notifier,
    AlarmRinger? ringer,
    ValueListenable<String>? defaultRingSound,
    Duration retryBaseDelay = const Duration(seconds: 1),
    bool autoSync = true,
  })  : _sources = List.unmodifiable(sources),
        _autoSync = autoSync,
        _logger = logger,
        _prefRepo = prefRepo,
        _notifier = notifier ?? const NoOpScheduledNotifier(),
        _ringer = ringer ?? const NoOpAlarmRinger(),
        _defaultRingSound = defaultRingSound,
        _retryBaseDelay = retryBaseDelay {
    _subscribe();
    defaultRingSound?.addListener(_onDefaultRingSoundChanged);
    _toneLoaded = _loadReminderTone();
  }

  /// Whether every change re-syncs at once, as the running app needs.
  ///
  /// Off for a one-shot run with no screen (the background refresh), which
  /// syncs once with [syncWhenAllHeard] instead: a sync after only the first
  /// source has delivered would hand the OS a schedule missing the rest, and
  /// a run that is cut short there would leave it that way.
  final bool _autoSync;

  late final Future<void> _toneLoaded;

  /// The sources that have delivered at least once since [_subscribe].
  final Set<NotificationSource> _heard = {};
  Completer<void>? _allHeard;

  /// Everything that contributes to the schedule, in no particular order:
  /// the projection is sorted by time before the cap is applied.
  final List<NotificationSource> _sources;
  final Logger _logger;

  /// Optional so a test can build a coordinator without a preference store;
  /// the sound then stays at [ReminderSound.fallback].
  final PreferenceRepository? _prefRepo;
  final ScheduledNotifier _notifier;

  /// Rings what [ScheduledNotification.rings]: alarms, timers, and task
  /// reminders set to ring. Where it is not supported, those go to
  /// [_notifier] as alarm-channel notifications instead.
  final AlarmRinger _ringer;

  /// The song an item that rings plays when it has none of its own; its
  /// value is empty for the device's alarm sound. Optional so a test, or a
  /// host without the setting, rings exactly what each item stores.
  final ValueListenable<String>? _defaultRingSound;

  /// Most alarms held with the ringer at once. Separate from
  /// [maxPendingNotifications] because the ringer is a separate platform
  /// queue; 64 matches the tighter of the two platforms' limits.
  static const int maxArmedAlarms = 64;

  final Duration _retryBaseDelay;

  /// Resubscribe attempts before giving up on a source stream.
  static const int maxSubscribeRetries = 5;

  final List<StreamSubscription<void>> _subs = [];
  Timer? _retryTimer;
  int _retryAttempt = 0;

  bool _notificationsBlocked = false;
  ReminderSound _reminderSound = ReminderSound.fallback;

  /// Whether the tone has been settled, by the initial load or by the user.
  ///
  /// The initial read is async and fired from the constructor, so a user who
  /// opens settings and picks a tone before it lands would otherwise have
  /// their choice overwritten by the stored value a moment later — and
  /// re-synced with the wrong sound. Whoever gets there first wins, and the
  /// user getting there first is the case that matters.
  bool _toneResolved = false;
  bool _disposed = false;

  /// What the user is told when the OS schedule could not be updated.
  static const String schedulingFailedMessage =
      "Couldn't set your alarms and reminders. Reopen Chronos to try again.";

  /// Preference key for the chosen reminder sound. Named for the tones it
  /// first held; a tone is still stored by its name, so older values read
  /// unchanged (see [ReminderSound.decode]).
  static const String reminderTonePrefKey = 'reminder_tone';

  /// The sound reminders currently make.
  ///
  /// Lives here rather than in a settings provider because it decides which
  /// Android channel reminders are scheduled on, so [_sync] needs it and the
  /// channel has to exist before the first notification goes out against it.
  ReminderSound get reminderSound => _reminderSound;

  /// The bundled tone reminders make, or null while a sound the user chose
  /// is in use.
  ReminderTone? get reminderTone => _reminderSound.tone;

  /// Whether the OS will refuse to deliver.
  ///
  /// True when notification permission has been declined, which makes every
  /// scheduled item silently useless — so the UI says so rather than letting
  /// the user believe a reminder is set.
  bool get notificationsBlocked => _notificationsBlocked;

  /// Resubscribe attempts made since a source last delivered.
  @visibleForTesting
  int get retryAttempts => _retryAttempt;

  /// The schedule as it currently stands, for assertions in tests: what the
  /// notifier holds, followed by what the ringer holds.
  @visibleForTesting
  List<ScheduledNotification> get pending {
    final (:notified, :rung) = _split(DateTime.now());
    return [...notified, ...rung];
  }

  Future<void> _loadReminderTone() async {
    final repo = _prefRepo;
    if (repo == null) {
      _toneResolved = true;
      return;
    }
    final result = await repo.get(reminderTonePrefKey);
    if (_disposed) return;
    // The user chose while this was in flight; their choice stands.
    if (_toneResolved) return;
    _toneResolved = true;
    final stored = result.fold(
      onSuccess: (value) => value,
      onFailure: (failure) {
        _logger.warning('Could not read the reminder tone: ${failure.message}');
        return null;
      },
    );
    final sound = ReminderSound.decode(stored);
    if (sound == _reminderSound) return;
    _reminderSound = sound;
    notifyListeners();
    if (_autoSync) await _sync();
  }

  /// Waits until every source has delivered once and the reminder tone is
  /// read, then hands the OS the whole schedule, once. Returns false, having
  /// changed nothing, if a source stays silent past [timeout]: an
  /// incomplete schedule would cancel what that source had armed.
  ///
  /// For a coordinator built with `autoSync: false`.
  Future<bool> syncWhenAllHeard({
    Duration timeout = const Duration(seconds: 30),
  }) async {
    if (_heard.length < _sources.length) {
      final waiting = _allHeard ??= Completer<void>();
      try {
        await waiting.future.timeout(timeout);
      } on TimeoutException {
        final silent = [
          for (final s in _sources)
            if (!_heard.contains(s)) s.name,
        ];
        _logger.warning('Not syncing: no word from ${silent.join(', ')}');
        return false;
      }
    }
    await _toneLoaded;
    if (_disposed) return false;
    await _sync();
    return true;
  }

  /// Changes the reminder sound, persists it, and re-syncs.
  ///
  /// The re-sync is not optional: the tone determines the channel, and
  /// notifications already scheduled against the old channel keep the old
  /// sound until they are replaced.
  Future<void> setReminderTone(ReminderTone tone) =>
      setReminderSound(ReminderSound.tone(tone));

  /// Changes the reminder sound to [sound] — a bundled tone or one the user
  /// chose — persists it, and re-syncs, as [setReminderTone] does.
  Future<void> setReminderSound(ReminderSound sound) async {
    // Set before the early return: choosing the sound that happens to
    // already be showing is still the user settling the question, and must
    // stop a pending load from replacing it.
    final wasResolved = _toneResolved;
    _toneResolved = true;
    if (sound == _reminderSound) {
      // Nothing to persist unless this is the first time it has been pinned.
      if (wasResolved) return;
    }
    _reminderSound = sound;
    notifyListeners();
    await _sync();
    final result = await _prefRepo?.set(reminderTonePrefKey, sound.encode());
    result?.fold(
      onSuccess: (_) => null,
      onFailure: (failure) => _logger.error(
        'Could not persist the reminder tone: ${failure.message}',
      ),
    );
  }

  /// Posts a reminder now, so the chosen tone can actually be heard.
  ///
  /// A channel's sound is played by the OS when a notification is posted; it
  /// is not app audio, and the tone files are Android raw resources that
  /// Flutter cannot read. So hearing a tone means posting a notification, and
  /// that is also the most honest test available — it exercises permission,
  /// the channel and the sound in one go.
  ///
  /// Returns false when the OS would drop it, so the caller can say why
  /// instead of leaving the user tapping a silent button.
  Future<bool> previewReminderTone() async {
    final granted = await ensureNotificationPermission();
    if (!granted) return false;
    try {
      await _notifier.previewReminderSound(reminderSound: _reminderSound);
      return true;
    } catch (e, stackTrace) {
      _logger.error('Could not preview the reminder tone', e, stackTrace);
      return false;
    }
  }

  void _subscribe() {
    _cancelSubscriptions();
    for (final source in _sources) {
      _subs.add(
        source.listen(
          onChange: () {
            if (_disposed) return;
            _retryAttempt = 0;
            _heard.add(source);
            if (_heard.length == _sources.length) {
              final waiting = _allHeard;
              if (waiting != null && !waiting.isCompleted) waiting.complete();
            }
            if (_autoSync) unawaited(_sync());
          },
          onError: (Object e) => _handleStreamError(source.name, e),
        ),
      );
    }
  }

  void _cancelSubscriptions() {
    for (final sub in _subs) {
      sub.cancel();
    }
    _subs.clear();
  }

  /// Recovers from a dropped source stream.
  ///
  /// Without this a single error ended notification scheduling for the rest of
  /// the session, with nothing in the UI to indicate it — the user only finds
  /// out when something fails to go off. Backoff doubles rather than hammering
  /// a failing stream, and the budget is bounded so a permanently broken
  /// source cannot retry forever in the background.
  void _handleStreamError(String source, Object error) {
    if (_disposed) return;
    _logger.error('Notification $source stream error', error);
    if (_retryAttempt >= maxSubscribeRetries) {
      _logger.error(
        'Giving up on the $source stream; notifications will not be scheduled',
      );
      AppNotices.error(schedulingFailedMessage);
      return;
    }
    final delay = _retryBaseDelay * (1 << _retryAttempt);
    _retryAttempt++;
    _retryTimer?.cancel();
    _retryTimer = Timer(delay, () {
      if (!_disposed) _subscribe();
    });
  }

  /// Everything the OS should be holding, as of [now], split between the
  /// notifier and the ringer.
  ///
  /// Every projection is pure and independently tested; each cap is applied
  /// over everything one platform queue holds rather than per source,
  /// because the platform limit is per app. Sorting inside [schedulableNotifications] is by time,
  /// so whatever is about to happen wins a slot over whatever is distant —
  /// a soon alarm always outranks a reminder next week.
  ({List<ScheduledNotification> notified, List<ScheduledNotification> rung})
      _split(DateTime now) {
    final fallback = _defaultRingSound?.value ?? '';
    final all = [
      for (final source in _sources)
        for (final item in source.project(now))
          // Resolved here, before arming, so the sound is part of what the
          // ringer compares: changing the default re-arms what follows it.
          if (item.rings && item.soundPath.isEmpty && fallback.isNotEmpty)
            item.withSound(fallback)
          else
            item,
    ];
    if (!_ringer.isSupported) {
      return (notified: schedulableNotifications(all, now), rung: const []);
    }
    return (
      notified: schedulableNotifications(
        [
          for (final item in all)
            if (!item.rings) item,
        ],
        now,
      ),
      rung: schedulableNotifications(
        [
          for (final item in all)
            if (item.rings) item,
        ],
        now,
        maxPending: maxArmedAlarms,
      ),
    );
  }

  /// Hands the whole schedule to the OS.
  ///
  /// Failures are logged, never rethrown: losing the OS schedule degrades the
  /// feature to in-session only, which is bad but not a reason to break the
  /// running app.
  Future<void> _sync() async {
    try {
      final (:notified, :rung) = _split(DateTime.now());
      await _notifier.sync(notified, reminderSound: _reminderSound);
      if (_disposed) return;
      if (_ringer.isSupported) {
        await _ringer.sync(rung, isOrphaned: _isOrphaned);
      }
      if (_disposed) return;
      final permitted = await _notifier.hasPermission();
      if (_disposed) return;
      if (_notificationsBlocked != !permitted) {
        _notificationsBlocked = !permitted;
        notifyListeners();
      }
    } catch (e, stackTrace) {
      _logger.error(
        'Could not sync the OS notification schedule',
        e,
        stackTrace,
      );
      // The one failure here the user must hear about: they believe their
      // alarms and reminders are set.
      AppNotices.error(schedulingFailedMessage);
    }
  }

  /// Whether a source that speaks for [payload]'s kind says its owner is
  /// gone. Any source answering true wins over one answering false, so two
  /// sources sharing a kind cannot silence each other's alarms.
  bool _isOrphaned(RingerPayload payload) {
    var gone = false;
    for (final source in _sources) {
      switch (source.stillExists(payload)) {
        case true:
          return false;
        case false:
          gone = true;
        case null:
          break;
      }
    }
    return gone;
  }

  void _onDefaultRingSoundChanged() {
    if (_disposed || !_autoSync) return;
    unawaited(_sync());
  }

  /// Recomputes the schedule against the current clock, and re-reads every
  /// source.
  ///
  /// Call on app resume and on window focus. Two things go stale while the app
  /// sits in the background: a reminder whose moment has passed is no longer
  /// schedulable, and the rolling window is anchored to the day it was
  /// subscribed on — so after midnight the horizon has to move. Re-subscribing
  /// is the only way to move it, because a drift watch binds its date
  /// parameter at subscription time.
  void refresh() {
    if (_disposed) return;
    _subscribe();
    unawaited(_sync());
  }

  /// Prompts for notification permission only if the OS would currently drop
  /// everything.
  ///
  /// Re-checks with the OS rather than trusting [notificationsBlocked], which
  /// is only as fresh as the last sync — and the case that matters most is a
  /// cold start where the user arms their first reminder before that sync has
  /// settled. A platform with no such permission is treated as permitted, so
  /// callers never nag a user who has nothing to grant.
  Future<bool> ensureNotificationPermission() async {
    try {
      if (await _notifier.hasPermission()) {
        if (_disposed) return true;
        if (_notificationsBlocked) {
          _notificationsBlocked = false;
          notifyListeners();
        }
        return true;
      }
    } catch (e, stackTrace) {
      _logger.error('Could not read notification permission', e, stackTrace);
      return true;
    }
    return requestNotificationPermission();
  }

  /// Asks the user for permission to deliver, then re-syncs.
  ///
  /// Returns whether permission is now held, so a caller that prompted in
  /// context can say what the refusal cost. On Android 13+ a second request
  /// after a denial returns false without showing anything, so a caller must
  /// not treat false as "the user has not decided yet" and ask again.
  Future<bool> requestNotificationPermission() async {
    final granted = await _notifier.requestPermission();
    if (_disposed) return granted;
    _notificationsBlocked = !granted;
    notifyListeners();
    if (granted) await _sync();
    return granted;
  }

  @override
  void dispose() {
    _disposed = true;
    _defaultRingSound?.removeListener(_onDefaultRingSoundChanged);
    _retryTimer?.cancel();
    _cancelSubscriptions();
    super.dispose();
  }
}
