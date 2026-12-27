# 0024 — Android backs up the database only, end-to-end encrypted

**Status:** Accepted (2026-12-26).

**Decision:** Android Auto Backup stays on, with explicit rules
(`android/app/src/main/res/xml/`) that include one file: the Drift database
`app_flutter/chronos_planner.sqlite` (and its write-ahead log, if there is
one). Cloud backup runs only when Android can encrypt it end to end with the
phone's screen lock (`disableIfNoEncryptionCapabilities`,
`requireFlags="clientSideEncryption"`); a phone-to-phone transfer while
setting up a new phone carries the same file.

## Context

The manifest never set `allowBackup`, so Android's default applied: the
whole app directory, including the diagnostics log, every picked ring song
and the alarm plugins' private state, went to the user's Google account.
Nobody had chosen that, and `SECURITY.md` said everything stays on the
phone. There is no export yet (plan 0004), so turning backup off would mean
a lost or replaced phone loses every plan, note and receipt. The owner
chose on 2026-12-26 to keep backup and make it explicit.

## Rules

- **Only the database.** The schedule, plans, notes, receipts, store
  policies and settings all live in it.
- **Not the ring songs** (`sounds/`, up to 20 MB each). Auto Backup stops
  altogether for an app over 25 MB, and a missing song already falls back
  to the device's alarm sound.
- **Not the diagnostics log.** It can name a task or a file path, and it
  describes the old phone.
- **Not `shared_prefs/`.** The alarm and notification plugins keep what is
  armed there, keyed to that phone. Chronos re-arms everything from the
  database when it first opens, so until then a restored phone rings
  nothing. Nothing in Chronos's own data lives in shared preferences any
  more (the legacy import's flag is safe to lose: an empty import is a
  no-op).
- **Encrypted or not made.** Without a screen lock, Android does not back
  Chronos up.
- **A new file is left out until added.** With an include list, anything
  not named is excluded, so a future file that matters has to be added to
  both rule files. `test/tool/android_backup_rules_test.dart` pins the rules
  to the names the code uses.

## Verified

On an Android 16 emulator, 2026-12-26, with the local backup transport:

- With no screen-lock encryption, Android refused the backup.
- With encryption, the backup was 123 KB (the database; a test song placed
  in `sounds/` was left out). After uninstalling and reinstalling, the
  database came back byte-identical (same SHA-256), with nothing else, and
  the app opened on it without an error.
- `tool/device_data_check.dart reinstall` then reported all 47 rows in 11
  tables restored.

Android does not back up an app that was force-stopped, so a check has to
leave the app in the background, not stop it.

## Trade-offs

- The user's data now reaches their Google account, encrypted with their
  screen lock, which Google cannot read. This is the user's own backup,
  under their device settings (Settings → Google → Backup); Chronos sends
  nothing itself and still makes no network calls.
- Alarms are silent between a restore and the first launch.
- Picked ring songs do not survive a phone change; alarms fall back to the
  default sound and the user picks the song again.
- A backup is restored only into the same or a newer version of the app
  (Android's default), and the database migrations bring it up to date.
