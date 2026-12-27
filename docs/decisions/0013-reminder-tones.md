# 0013 — A reminder rings for ten seconds, via the file

**Status:** Accepted. Extends [0012](0012-task-reminders.md).

**Decision:** A task reminder plays a bundled ~10-second tone and stops. The
duration lives in the audio file, each tone owns its own Android notification
channel, and the default is `ReminderTone.chime`. **Alarms are untouched.**

## Context

The ask was for a reminder that "works like a ringtone — ten seconds and then
stop", with the sound changeable by the user and a default chosen for them.

Three platform facts shaped everything:

1. **Nothing in Dart can stop a notification's sound.** The OS plays the
   channel's sound once, to the end of the file. There is no duration
   parameter, no stop call, no callback. So the duration *is* the file length —
   ten seconds of sound means a ten-second file.
2. **A notification channel is immutable once created.** The user owns its
   settings; `createNotificationChannel` on an existing id updates only the
   name and description. A channel's **sound cannot be changed**, which means
   "let the user pick a different sound" cannot be done by editing one channel.
3. The alternatives that *could* control duration in code — a looping
   `FLAG_INSISTENT` notification cancelled by a timer, or a foreground service
   playing audio — all require app code to be running at the moment the
   reminder fires. On Android that is exactly what cannot be relied on, which
   is the whole reason [0010](0010-android-first-os-level-alarms.md) exists.

## Value and risk, per option

| Option | Value | Risk | Verdict |
|---|---|---|---|
| **A. A 10-second file as the channel sound** | Works with the app killed, which is the only case that matters. No new permissions, no service, no background isolate. | ~313 KB per tone in the APK. Duration is fixed at build time. | **Chosen** |
| B. Looping notification + a timer that cancels it | Duration controllable at runtime. | Needs the process alive when the reminder fires — the assumption 0010 was written to escape. Fails silently when Android has killed the app, i.e. normally. | Rejected |
| C. Foreground service playing audio | Full control, including fade and stop. | `FOREGROUND_SERVICE` plus a typed permission, a service declaration, a persistent notification of its own, and Play policy scrutiny — for a ten-second chime. | Rejected |
| D. In-app audio layered on the notification | Exact timing while the app is open. | The app is usually *not* open when a reminder fires, so it solves the easy case; and when it is open the user would hear the sound twice. | Rejected |

### Letting the user change it, given fact 2

| Option | Verdict |
|---|---|
| **One channel per tone, created on selection, others deleted** | **Chosen.** The only approach that actually changes the sound. Bounded because the tone set is a closed enum. |
| One channel, swap the sound | Impossible — see fact 2. |
| Send the user to Android's channel settings to pick any system sound | Rejected for now: it needs an intent the plugin does not expose, and it cannot offer a ten-second sound, which is the point of the feature. Still the honest escape hatch if an arbitrary file is ever wanted. |

## A per-task picked song, and the line it cannot cross

The request extended to "I pick a song and it is saved for that task". Half of
that is now true and half of it is not possible, so the line is worth stating
precisely.

**A notification's sound belongs to its channel, and on API 26+ an individual
notification cannot override it.** `AndroidNotificationDetails.sound` is only
honoured below API 26. So a sound that differs *per task* can only be delivered
by a channel per task — unbounded channels, each appearing separately in the
user's system settings, created and destroyed as tasks come and go. That is not
a trade-off worth making; it is a mess.

| | App in the foreground | App backgrounded or killed |
|---|---|---|
| Per-task picked song | **Yes** — `just_audio` plays the stored file | **No** — the channel owns the sound |
| One global picked song | Yes | **Possible**, via one extra channel with a `UriAndroidNotificationSound` |
| Bundled 10s tone | Yes | **Yes** — this is what ships |

What is therefore built:

- **Picked sounds are stored durably and play in the foreground**, which is
  where the existing alarm overlay already lives. This is the half that works
  per task, and it is the half that was broken — see below.
- **The app-closed case uses the chosen bundled tone**, globally. A user who
  wants their own song when the app is closed needs it as a *global* choice;
  that is a one-channel extension of `ReminderTone`, not a per-task one, and is
  not built yet.

### The bug this uncovered

`file_picker` does not return a path to the file the user chose. On Android it
copies the content into the app's **cache** directory and returns that path,
and Android empties the cache whenever it wants storage. Both pick sites stored
that path directly, so a picked sound worked when it was set and was silently
gone days later — surfacing as `SoundFailure.fileMissing`, which reads as if
the *user* moved their own file.

`AudioStore` fixes it: the bytes are copied into the documents directory,
content-addressed as `sounds/<sha1>.<ext>` so the same song on ten tasks is one
file, with POSIX separators so a row written on desktop still resolves on
Android, and swept at startup for anything no row references. Paths are stored
**relative**, because an app's sandbox directory is not stable across a
reinstall or a device-to-device restore.

## Consequences

- Three bundled tones at 10.0 s, 16 kHz mono, ~313 KB each (~940 KB of APK).
  16 kHz because nothing in a chime exceeds 2 kHz, and 44.1 kHz stereo would
  have cost nearly three times as much for no audible gain.
- **The tones are placeholders**, generated by
  `tool/generate_reminder_tones.py` (no third-party dependencies). They are
  committed so the feature is complete and testable end to end. Replacing one
  is a file swap plus a bump of `reminderChannelVersion` — *not* a code change.
- `reminderChannelVersion` exists because of fact 2: replacing a tone's audio
  without changing the channel id would leave every existing install playing
  the old sound forever. Bumping it resets the user's own per-channel tweaks,
  so it is bumped only when audio actually changes.
- Switching tone deletes the channels for the others. Without that, every tone
  the user ever tried would stay listed under "Task reminders" in Android
  settings with its own volume and vibration switches.
- **`AudioAttributesUsage.notification`, not `alarm`.** Alarm usage plays
  through the alarm stream and pierces silent mode and Do Not Disturb. That is
  right for an alarm clock and wrong for a nudge about a calendar block — a
  reminder that overrides DND in a meeting is what gets an app muted
  permanently. One line to flip if reminders should be unmissable.
- "Device default" is offered and is **honestly labelled as brief**, because it
  is the user's own notification sound and gives no ten-second behaviour. It is
  also the fallback that keeps working if a bundled file is ever removed.
- iOS keeps the system sound: a custom iOS notification sound must be bundled
  in the Xcode project, which this change does not touch. Android is the
  primary platform (0010).
- The tone is a parameter to `ScheduledNotifier.sync` rather than notifier
  state, because the channel must exist before the first notification is
  scheduled against it.
- The initial preference read is async and fired from the constructor, so a
  user who picks a tone before it lands would have had their choice
  overwritten. Whoever settles the question first wins, and there is a test for
  it.
- **Alarms are unchanged** — same channel, same sound, same ring-until-dismissed
  behaviour. This was an explicit requirement.
- **Unverified:** whether a ten-second notification sound plays to completion on
  a real device, and whether any OEM truncates it. Needs the device pass.

## Amendment (2026-12-01): music tones, a new default, and a licence gate

The product owner asked for three music clips as selectable tones with one of
them as the default. They are bundled as `reminder_naruto`, `reminder_itachi`
and `reminder_pain_electro`: the first ten seconds of each clip, mono 22.05 kHz
16-bit WAV, loudness-normalised with a 1.5-second fade-out, so the
ten-second rule above still holds. **`ReminderTone.naruto` is now the default**;
chime, pulse, marimba and the device sound remain.

The clips are from a commercial anime soundtrack, and a "no copyright music"
label on a remix does not license the underlying composition. So they are
marked `licenceCleared: false`, listed in `android/app/unlicensed-audio.txt`,
and the Android release guard refuses to build a bundle or release APK while
any listed file is present. Before a store release, either license them,
replace them with licensed audio, or delete them (the default then needs to
move to a cleared tone). `reminder_tone_test.dart` keeps the list and the enum
in step.

Return and warranty deadlines now follow the chosen tone too, on a separate
per-tone channel (`chronos_deadlines_<tone>_v1`) — see the amendment to
[0015](0015-purchase-return-and-warranty-reminders.md).

## Amendment (2026-12-04): the music clips are removed

The three clips were removed rather than licensed. Bundled audio the app has
no right to distribute is useless in a release, and offering music properly
(licensed, or downloaded from a public catalogue) is a separate feature, not
a tone. **Chime is the default again.** A stored preference naming a removed
tone falls back to Chime through `ReminderTone.fromName`, and the removed
tones' reminder and deadline channels are deleted at start-up
(`retiredToneChannelSuffixes`). The licence gate stays: the list is empty,
and both the release guard and `reminder_tone_test.dart` fail if a listed file
is ever bundled again. Deadlines still follow the chosen tone.

## Amendment (2026-12-23): any sound the user chooses

The reminder sound can now also be **one of the phone's own notification
sounds** or **a song from the user's files**, alongside the bundled tones.
It stays one global choice (the per-task limit above still holds: a channel
owns the sound), now a `ReminderSound`: a `ReminderTone`, or a chosen sound's
`content://` address and name.

- **Why a `content://` address.** The system, not the app, plays a channel's
  sound, so it must be able to read the file. A file in the app's private
  storage (where `AudioStore` keeps alarm songs) cannot be read by it.
  - *Phone's sounds* opens Android's own sound picker
    (`RingtoneManager.ACTION_RINGTONE_PICKER`, notification sounds), which
    returns such an address.
  - *From files* copies the picked file into the phone's
    `Notifications/Chronos` folder through MediaStore, which makes it a phone
    sound with such an address (Android 10+; no storage permission needed for
    the app's own files). Below Android 10 the button is not offered. Files
    over 15 MB are refused: a notification plays its whole sound.
  - Both live in `MainActivity.kt` behind the `chronos/sounds` channel and the
    `DeviceSounds` seam.
- **One channel per sound, still.** A chosen sound's channel id carries a
  hash of its address (`chronos_reminders_custom_<hash>_v1`). Choosing
  another sound creates its channels and deletes every other reminder or
  deadline channel the app has, found by listing the installed channels,
  since an old address is not remembered. Bundled tones keep exactly the
  channel ids they had, so nobody's existing channel settings are reset.
- **Stored compatibly.** The `reminder_tone` preference still holds a tone's
  name; a chosen sound is `custom:` plus JSON. A build without this reads a
  chosen sound as the default tone.
- **Duration.** A chosen sound plays once, to its end, or until the
  notification is swiped away; only the bundled tones are ten seconds.
- **Ringing is unchanged.** Reminders set to Ring play the ring sound or the
  item's own song, as alarms do.
- **Unverified here:** the picker and the MediaStore copy on a device, and
  that the system plays a chosen external sound for a channel on Android
  13+, which may fall back to the default sound if it judges the app cannot
  read it.

