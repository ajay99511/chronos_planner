# 0020 — Calendars come from the phone, not from a Google sign-in

**Status:** Accepted.

**Decision:** Chronos shows calendar events by reading the phone's own
calendar store (Android's Calendar Provider, iOS EventKit) through
`device_calendar_plus`, read-only. Every account added to the phone — any
number of Google accounts, Exchange, iCloud, local — shows with its own
calendars. Chronos does not sign in to Google and does not call the Google
Calendar API.

## Context

Users asked for Google Calendar, including more than one account. Two ways
to get there were compared (2026-12-17):

| | Phone calendars (chosen) | Google sign-in + Calendar API |
|---|---|---|
| Several accounts | Free: whatever is on the phone | Per-account sign-in and token handling, which `google_sign_in` 7 does not document for this |
| Google review | None | Calendar read is a *sensitive* scope: verification (privacy policy, domain, demo video) before release; capped at 100 test users until then |
| Background refresh | The phone syncs | Long-lived tokens need a server to exchange a one-time code; Chronos has none |
| Fit | On-device (ADR 0016), Android-first (ADR 0010) | Adds accounts, a backend and a privacy-policy burden |

## Rules

- **Off until asked.** Nothing is read until the user taps "Show my
  calendars" in Profile → Calendars, which is also the only place the
  permission prompt is shown. Loading at startup only reads the saved choice
  and the current permission, which never prompts.
- **Read-only.** Events are shown on the schedule day, under the deadline
  chips; they are not tasks, are not reminded, and are not stored. Android
  still declares `WRITE_CALENDAR`, because the plugin's "full" access
  requires both permissions; Chronos never writes.
- **Choice per calendar.** Calendars are grouped by account with a switch
  each. The user's off-switches are stored (`phone_calendars_hidden`), so a
  calendar added to the phone later shows by default; calendars the phone
  itself hides start hidden (`phone_calendars_shown` records the opt-ins).
- **A window, not everything.** A week back and three weeks ahead, re-read on
  app resume, because events change in other apps and access can be revoked
  in Settings. Revoked access shows nothing and keeps the choice.
- **A seam both ways.** The schedule sees only `ScheduleCalendarEvents`
  (as it sees only `ScheduleDeadlines`), and the plugin sits behind
  `DeviceCalendars`, so the pre-1.0 package can be replaced without touching
  the screens.

## Consequences

- An account the user has not added to the phone cannot show. The Profile
  section says where to add one.
- Nothing here works on desktop or web; the section says so instead of
  offering a button that cannot work.
- **Unverified here:** reading real calendars needs a device: two Google
  accounts, a permanent refusal and Settings, an all-day trip, an event
  across midnight, a time-zone change. The grouping and state are
  unit-tested; the platform calls are not.
- Revisit with the Google API only if users need accounts that are not on
  their phone, or Chronos gains a server for other reasons.

## Amendment (2026-12-19): tapping an event opens it in the calendar app

Tapping an event on the schedule opens it in the phone's own calendar screen
(`showEventModal`, the view screen rather than the editor, because Google
Calendar on Android opens a blank event for the editor). Any edit happens
there, by the calendar app; Chronos still writes nothing to calendars, so
the read-only decision stands. Chronos re-reads when that screen closes. It
needs full calendar access, which "Show my calendars" already asks for. A
failure (event deleted meanwhile, another modal open) is a toast.

## Amendment (2026-12-23): events sit among the tasks, and can ring

Users asked for calendar events to look like their tasks and to remind or
ring like them. This replaces two rules above: events are no longer a strip
under the deadline chips, and they are no longer "not reminded".

- **Shown as cards among the tasks.** A day's events are merged into its
  task list by start time (all-day events first), as cards shaped like task
  cards: calendar colour, a calendar badge, time / calendar / reminder
  pills, no done checkbox. Tapping one opens a detail sheet with its time,
  calendar and account, its reminder, and "Open in Calendar".
- **Reminders: per calendar, overridable per event.** Each calendar has a
  default (`phone_calendars_alerts`): off, or Notify / Ring a lead time
  before (the task reminder's choices). Every calendar starts **off**,
  because the calendar app already notifies and a double alert is noise.
  An event's own setting (`phone_calendar_event_alerts`, keyed by
  occurrence id, pruned a week after the event) wins over its calendar's.
  All-day events have no start time and are never reminded.
- **One schedule owner.** Alerts reach the OS through the calendars
  feature's `NotificationSource` (kind `calendarEvent`, the reminder
  channel when notifying), like every other source (ADR 0010); the
  coordinator's caps apply to them too, soonest first.
- **Armed from the last read.** Alerts cover the three weeks ahead that are
  always read, and are re-armed on every read (launch, resume, a change in
  Profile). Chronos has no background sync, so an event **added or moved in
  another app while Chronos is closed alerts at its old time, or not at
  all, until Chronos is next opened.** A snoozed ring for an event since
  deleted is silenced once the calendars have been re-read, and otherwise
  left to ring rather than silenced on a guess. Background refresh
  (WorkManager / BGTaskScheduler) is the follow-up if this proves too stale.
- **Still read-only.** Alert choices are Chronos's own preferences; nothing
  is written to the calendar.
- **Browsing weeks.** The schedule can now page to other weeks; the week on
  screen is read too when it lies outside the usual window, through
  `ScheduleCalendarEvents.showRange`. Alerts stay on the window around
  today, whatever week is on screen.

## Amendment "background refresh" (2026-12-23): re-read while closed

The amendment above armed alerts from the last read, so an event added or
moved in another app while Chronos was closed alerted late or not at all.
Now, on Android, a WorkManager job re-reads the calendars about every hour
(`workmanager`, `calendarRefreshEvery`) and re-arms.

- **Only when it can matter.** The job is scheduled while calendars are on,
  readable, and at least one calendar or event has a reminder on
  (`PhoneCalendarsProvider.alertsWanted`); otherwise it is cancelled.
  Decided in the calendars feature, run by the app shell, through
  `CalendarBackgroundRefresh`.
- **The whole schedule, all or nothing.** A sync replaces the entire OS
  schedule, so the job builds every source (alarms, timers, task
  reminders, purchase deadlines, calendar alerts) from the same list the
  app uses (`appNotificationSources`). Its coordinator does not sync on
  each source's first word (`autoSync: false`); it waits for all of them
  and syncs once (`syncWhenAllHeard`). If any stays silent for 30 seconds
  it changes nothing and asks WorkManager to retry: a partial schedule
  would cancel what the silent source had armed.
- **Its own database connection** (`AppDatabase.separateConnection`),
  closed when the job ends; migrations are left to the app.
- **The app may be open meanwhile.** The job then runs in another isolate
  of the same process. No lock is taken: both build the same full schedule,
  and whichever "cancel all, then arm all" finishes last leaves everything
  armed. The app re-reads calendars on resume anyway.
- **Not on iOS yet.** BGTaskScheduler needs an Info.plist identifier and
  AppDelegate registration, and runs only when the system chooses; it is
  left until iOS can be verified on a device. iOS keeps the behaviour of
  the amendment above.
- **Hourly is a ceiling, not a promise.** Android may run the job later
  under Doze or battery saver. An event added less than an hour before its
  reminder may still be missed while Chronos stays closed.
- **Unverified here:** that the job runs with the app swiped away, reads
  calendars from the background isolate, and arms rings through the alarm
  plugin from there. Unit tests cover the job end to end over an in-memory
  database with fake platform calls.

## Amendment "end alerts" (2026-12-23): before an event ends, too

An `EventAlert` now also has `endEnabled` / `endLeadMinutes`, independent of
the start alert and sharing its Notify / Ring and song, as task reminders do
(ADR 0012 amendment). A calendar's default and an event's own alert can each
set either or both. The end alert is its own kind, `calendarEventEnd`, so the
two never share an id and a ringing one is checked against the right switch.
Stored in the same JSON preferences under `end_on` / `end_lead`; an alert
saved before this reads as having no end alert. All-day events get neither.

