# Plan 0002 — Fail locally, say what failed

**Status:** Phase 1 done (2026-12-18); phases 2–3 proposed.
**Decision record:** ADR 0008, amendment of 2026-12-18.

## The rule

One thing failing must never break anything else. The feature that failed
keeps the rest of the app usable and tells the user, in plain words, what did
not work — a toast for an action or a background job, an inline message for
a screen or section that cannot load. Everything is also logged (ADR 0008).

| Failure | What the user sees | Where it is handled |
|---|---|---|
| A widget throws while building | That widget's space shows "This part couldn't be shown. The rest of Chronos still works." Siblings, tabs and navigation keep working. | `ErrorWidget.builder = SectionErrorView.builder` (main) |
| A tap handler, platform call or other framework callback throws | A toast: "Something went wrong there. The rest of Chronos still works." | `FlutterError.onError` → `AppNotices.unexpected()` |
| An un-awaited future throws | The same toast | `PlatformDispatcher.onError` → `AppNotices.unexpected()` |
| A feature's background job fails (alarms not armed, calendars unreadable, a setting not saved) | A toast naming what failed and what to do | The feature calls `AppNotices.error(...)` |
| The database cannot open at startup | A screen saying nothing was deleted, with "Try again" | `StartupFailureApp` (main) |
| A screen's data stream fails | An inline "Could not load … Retrying…" with bounded backoff | Each provider (already true for schedule, tasks, receipts) |

Toasts are de-duplicated (the same message within 6 s shows once) and never
shown mid-frame, so a failing retry loop cannot flood the screen and an
error during a build cannot cause a second one.

## Phase 1 — foundation (done)

- `design_system/app_notices.dart`: context-free toasts via
  `MaterialApp.scaffoldMessengerKey`, de-duplicated, frame-safe.
- `design_system/section_error_view.dart`: the per-widget fallback.
- Global handlers toast what nothing caught, except build and layout errors
  (already visible in place).
- `app/startup_failure_app.dart`: no more blank window when the database
  will not open.
- First adopters: the notification coordinator (sync failure, or a source
  that gave up retrying: "Couldn't set your alarms and reminders"), phone
  calendars (read failures), the default ring sound (save failure).
- Fixed on the way: the calendars wiring that crashed the schedule in debug
  is now one tested function (`calendarProviders`).

## Phase 2 — audit each feature (proposed)

Go feature by feature (`features.yaml` order) and, for each, answer four
questions with a test, not a reading:

1. **Writes.** Every save, delete and status change returns a `Result`. Does
   every caller show the failure? (Receipts and the schedule do; check
   Workspace items, plans, settings toggles.)
2. **Streams.** Does the provider survive a stream error with bounded retry
   and an inline message? `AnalyticsProvider` and `SettingsProvider` have not
   been checked.
3. **Platform calls.** Camera, OCR, PDF, file picker, audio, alarms,
   calendars: each wrapped, each failure worded for the user, none able to
   throw into a build.
4. **Startup work.** Every `unawaited(...)` at startup (20 in `lib/`) either
   catches inside or is safe to reach the global handler.

**Fault-injection tests** prove it: for each feature, a fake repository or
platform seam that fails, and a widget test that the screen shows the
message while another tab still works. The fakes exist for most features
already (`FakePurchaseRepository`, `FakeDeviceCalendars`, mocks).

## Phase 3 — knowing it happened (needs a decision)

Logs only reach a developer with the device attached; ADR 0008 is still
open on remote reporting. Smallest step that keeps data on the device: a
rotating local log file and a "Copy diagnostics" button in Profile, so a
user can send it when they report a problem. Remote crash reporting
(Crashlytics/Sentry) sends data off the device and needs your call.

## Verify on a device

- Turn calendar access off in Settings while Chronos is open; come back:
  the schedule still works, Profile says access is off.
- Delete the default ring song's file: alarms ring with the device sound.
- Airplane mode and storage-full do not apply (no network; writes are
  small), but a full disk is worth one try on an emulator.
