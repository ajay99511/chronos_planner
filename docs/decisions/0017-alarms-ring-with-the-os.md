# 0017 — Alarms, timers and ringing reminders ring with the OS

**Status:** Accepted. Extends [0010](0010-android-first-os-level-alarms.md),
[0012](0012-task-reminders.md) and [0013](0013-reminder-tones.md); takes up
0010's deferred option C (full-screen alarms).

**Decision:** Anything that should *ring* — an alarm, a running timer, and a
task reminder whose style is "Ring" — is armed with the operating system
through `package:alarm` (5.15, MIT): `AlarmManager.setAlarmClock` to fire on
time through Doze, and a foreground service that loops the chosen song at
alarm volume, over the lock screen, with Stop and Snooze, whether or not the
app is running and after a reboot. Everything else stays a notification.
`NotificationCoordinator` remains the single owner of the schedule and splits
it by `ScheduledNotification.rings`.

## Context

The product owner asked for task reminders that ring a selected song, for
those reminders to sit in the Alarms section beside regular alarms with a
toggle and sorting, and for alarms and timers to work with the app closed
"the way the system actually works". What existed:

- Alarms reached the OS only as a notification: the channel's short default
  sound, no looping, no lock-screen screen, no Snooze, no repeat days. The
  user's chosen song played only if the app was open.
- Timers ran on an in-process `Timer`, so closing the app lost them.
- Task reminders were ten-second nudges and never appeared in the Alarms tab.

Three decisions were the product owner's and were asked: a real alarm engine
over louder notifications; per-task Notify or Ring; repeat days now.

## Options

| Option | Value | Risk | Verdict |
|---|---|---|---|
| **A. `package:alarm`** | Plays any audio file (so the user's own song), loops, full-screen over the lock screen, Stop and Snooze, survives kill and reboot, Doze-exempt via `setAlarmClock`. | A dependency with a foreground service and five merged permissions. Android and iOS only; on iOS a killed app shows only a notification (an Apple limit). Play allows full-screen intents for apps whose core function includes alarms. | **Chosen** |
| B. Insistent notifications (`FLAG_INSISTENT`, alarm usage) | No new dependency. | Channel sound must be a bundled raw resource: no user songs. No full-screen screen, no Snooze without a background isolate. Not how a clock app behaves. | Rejected |
| C. `android_alarm_manager_plus` + own audio service | Full control. | A background isolate with its own DB connection and our own foreground service: most code, most native risk. | Rejected |

## Design

- **One owner, two queues.** Sources project to `ScheduledNotification`;
  `rings` items go to `AlarmRinger`, the rest to `ScheduledNotifier`. Where
  the ringer is unsupported (desktop, tests) ringing items fall back to the
  alarm notification channel, so nothing is lost.
- **Sync never silences.** `planRingerSync` (pure, tested) arms what is new
  or changed, leaves identical alarms alone, and stops what is no longer
  wanted — **except** an alarm that is ringing, or one that was snoozed
  (its platform time moved away from the original due time stored in its
  payload, and is still ahead). A one-shot alarm is switched off when it
  rings; that change must not stop the ring. A snooze *is* stopped once the
  source that owns its kind says its owner is gone (`NotificationSource.stillExists`,
  2026-12-05): the alarm deleted, a repeating alarm switched off, or a ringing
  reminder's task deleted, finished or its reminder turned off. A source that
  cannot tell — nothing heard yet, or a reminder from before the rolling
  window — answers null, and null never silences.
- **Repeat days without platform repeats.** Neither platform repeats here,
  so each occurrence in the next 14 days is armed separately, with the date
  in its identity, and topped up on every sync. A weekday alarm keeps ringing
  for two weeks even if the app is never opened.
- **Timers persist.** `timer_ends_at` / `timer_remaining_seconds` on the
  item: a running timer is a ringing item at its end time, so it rings with
  the app closed and shows the right time when reopened.
- **Songs** are copied into app storage by `AudioStore` and passed as the
  relative path, which the plugin resolves against the documents directory
  on both platforms. No storage permission; the plugin's
  `READ_EXTERNAL_STORAGE` is removed from the merged manifest. A missing
  file rings the device's alarm sound instead of nothing.
- **In-app.** Where the ringer rings, `AlarmSchedulerService` stops ringing
  in-process (no double sound), mirrors the ringer's ringing alarm for the
  alarm screen with Stop and Snooze, and switches off passed one-shot alarms
  without calling them missed — the OS rang them.
- **A native ring screen (amended 2026-12-08).** The full-screen intent
  opens `AlarmActivity`, a plain Android activity declared for the plugin's
  `RING` action, not the Flutter app. Before this it opened `MainActivity`,
  which is not allowed over the keyguard: on a locked phone the alarm rang
  but its Stop and Snooze were behind the lock screen, and the Flutter
  engine was booted for nothing. `AlarmActivity` shows over the lock screen
  without unlocking (it only stops or snoozes, so a PIN-locked phone stays
  locked), lives in its own task so Stop returns to whatever was
  interrupted, and sends the same broadcasts as the notification's buttons.
  It costs nothing until an alarm rings and draws only framework views;
  measured on an API 36 emulator with the app killed: the screen opened in
  its own process with no Flutter engine started. On an unlocked phone in
  use, Android shows a heads-up with Stop and Snooze instead, as it does
  for the system clock; that heads-up stayed up until acted on. Its small
  icon is `ic_stat_alarm`, kept from resource shrinking by `res/raw/keep.xml`.
- **Schema v14**, additive and defaulted: `reminder_style`
  (`notify`/`ring`) and `reminder_sound` on `tasks` and `template_tasks`;
  `repeat_days`, `timer_ends_at`, `timer_remaining_seconds` on `todo_items`.
  Existing reminders stay `notify`: an upgrade makes nothing louder.

## Consequences

- An alarm now behaves like the phone's clock app, and a task can too.
- The startup sound sweep also counts task and plan reminder songs, or it
  would delete them.
- **No auto-silence.** A ringing alarm rings until stopped, as the user's
  own song. `package:alarm` 5.15 has no ring limit, and with the app closed
  no Dart runs while it rings, so a cap done in the app would only work with
  it open. A real one needs native work in the plugin.
- **Unverified here:** all ringing behaviour needs a device — kill the app,
  reboot, Doze, full-screen permission refused, a song file deleted, iOS
  killed. The decisions are unit-tested; the platform calls are not.

## Amendment (2026-12-18): one default ring sound for the app

**Context.** Every alarm, timer and ringing reminder had its own song, and an
empty one meant the device's alarm sound. A user who wanted one song for
everything had to pick it again on every item.

**Decision.** An empty sound now means *the app's default ring sound*, set
once in Profile → Ring sound (`DefaultRingSound`, two preferences:
`default_ring_sound` and `default_ring_sound_name`). The default itself
starts empty, which is the device's alarm sound, so an upgrade changes
nothing until the user picks one.

- **Resolved at arm time,** in `NotificationCoordinator._split`, not stored
  into items. Changing the default re-syncs, and because the sound is part
  of the ringer's armed signature, everything that follows the default is
  re-armed with the new song. An item's own song always wins.
- **The same rule in-app:** `AlarmSchedulerService` (no OS ringer) and the
  timer screen fall back to the default too. Both see it only as a
  `ValueListenable<String>` or through the provider, so `notifications` and
  `alarms` do not depend on `alarm-audio`'s state.
- **The sweep keeps it.** The startup sweep adds the stored default to what
  it keeps, read from storage. If that read fails the sweep is skipped: a
  few stray files until the next launch cost less than deleting the user's
  default song.
- **A missing default file** falls back to the device's alarm sound, as a
  missing per-item song already did.

**Trade-off.** An item can no longer say "the device's sound" when the
default is a song; it follows the default. Nobody had asked for that, and
the per-item "use default" button keeps the editor to one rule.
