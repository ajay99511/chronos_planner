# Google Play: what to have ready

Chronos is released on GitHub only (docs/RELEASING.md). This is the list
for the day it goes to Google Play, with this app's answers where the
repository decides them. Play's forms change; check each against the
Console when you fill it in.

## Decide before the first upload

**The signing key.** GitHub release APKs are signed with the upload key
(ADR 0021). By default Play App Signing makes a new app-signing key, and
an APK from GitHub and one from Play then cannot update each other: a user
moving between them uninstalls, which deletes their data unless the Android
backup restores it (ADR 0024). To keep them interchangeable, choose to
**upload your own app-signing key** when enrolling, and give it the key
the GitHub APKs are signed with. This cannot be changed later for existing
installs. Keep the offline copy of the keystore either way.

**The account rule.** A personal developer account created after
13 November 2023 needs a closed test with at least **12 testers opted in
for 14 days in a row** before it can apply for production. Recruit them
before you need them.

## One-time Console setup

| Item | Chronos's answer |
|---|---|
| App name, default language | Chronos, English (United States) |
| App or game, free or paid | App, free |
| Privacy policy URL | **Needed, and not written yet**: calendar access requires one. A `PRIVACY.md` in the repository, linked by its GitHub URL, is enough. It should say what `SECURITY.md` → Scope says: everything stays on the phone, no network calls, Android's own encrypted backup of the database (ADR 0024). |
| Ads | No ads |
| App access | All features available without an account |
| Content rating | Fill in the questionnaire as a productivity utility: no violence, no user-to-user content, no location sharing, no purchases |
| Target audience | 18+, or 13+ (not under 13: that brings in the Families policy) |
| News app, COVID-19, government app, financial features | No |
| Health | No |

## Data safety form

Chronos collects nothing and shares nothing: it has no server, makes no
network calls, and everything is processed on the phone. Data that never
leaves the device is not "collected" in Play's sense.

- Does the app collect or share user data? **No.**
- Calendar events are read (ADR 0020) and processed on the device only.
- Android Auto Backup (ADR 0024) is handled by Android under the user's
  Google account, end-to-end encrypted. **Check Play's current Data safety
  guidance on system backups** when filling the form; if it asks, declare
  the database as backed up, encrypted in transit, user-deletable.

## Permissions that need a declaration

The full list is `android/app/expected-permissions.txt`, and CI fails when
the release APK's permissions differ from it. Update this table with it.

| Permission | Why Chronos has it | Console |
|---|---|---|
| `USE_EXACT_ALARM` | Alarms, timers and ringing reminders must fire on the minute (ADR 0010, 0017) | Declaration: the app's core function is an alarm clock / calendar. If refused, fall back to `SCHEDULE_EXACT_ALARM` on all API levels and ask the user for it |
| `USE_FULL_SCREEN_INTENT` | A ringing alarm shows over the lock screen | Declaration (Android 14+): alarm-clock use |
| `FOREGROUND_SERVICE_MEDIA_PLAYBACK` | The alarm sound plays while ringing (package:alarm) | Foreground service declaration, with a short video of an alarm ringing |
| `FOREGROUND_SERVICE_SHORT_SERVICE` | Declared by a plugin for brief work | Foreground service declaration |
| `READ_CALENDAR`, `WRITE_CALENDAR` | Phone calendars on the schedule (ADR 0020); write is only because the plugin asks for full access | No form, but needs the privacy policy and the Data safety answer above |
| `POST_NOTIFICATIONS`, `RECEIVE_BOOT_COMPLETED`, `VIBRATE`, `WAKE_LOCK`, `ACCESS_NOTIFICATION_POLICY` | Reminders, re-arming after a reboot, ringing through Do Not Disturb | None |
| `INTERNET`, `ACCESS_NETWORK_STATE` | Declared by plugins (just_audio, per SECURITY.md); Chronos makes no calls | None; the Data safety answer stays "no data collected" |

No photo, video, storage, location, SMS or call-log permissions: receipts
come from the system photo picker and camera app, and songs are copied in
through the file picker.

## Store listing

- Icon 512 × 512 PNG; feature graphic 1024 × 500.
- At least 2 phone screenshots (Schedule, Alarms, Receipts); tablet ones if
  you want the tablet badge. `docs/screenshots/` has a starting point, but
  use the release build on a real phone and no real receipts or names.
- Short description (80 characters) and full description (4000).

## Each release

- **Build number.** Play rejects a versionCode it has seen. The release
  PR always raises the `+N` in `pubspec.yaml` (ADR 0011), so a version
  built through it is safe.
- **Target SDK.** Play requires a recent one each August. Chronos follows
  Flutter's (`flutter.targetSdkVersion`, 36 with Flutter 3.47.2); upgrading
  Flutter is how it moves.
- **16 KB pages.** Required for Android 15+ targets; CI checks every native
  library on every PR.
- **Upload the R8 mapping** with the AAB so Play's crash reports are
  readable.
- **Before promoting a build**, on a real phone from the testing track:
  an alarm rings with the app closed and after a reboot; a receipt photo and
  a PDF import; updating from the previous Play build keeps the data
  (`tool/device_data_check.dart` covers this on debug builds; on Play builds
  check by eye).
- **Roll out in stages** (for example 10 %, then 50 %, then 100 %) and halt
  if Android vitals passes Play's bad-behaviour thresholds (about 1.1 %
  user-perceived crash rate, 0.47 % ANR rate).
