# 0015 — Return and warranty deadlines, as a third notification source

**Status:** Accepted. Extends [0012](0012-task-reminders.md) and
[0014](0014-demo-data.md). Plan: [../plans/0001-profile-and-returns.md](../plans/0001-profile-and-returns.md).

**Decision:** A purchase is its own record (schema v13, `purchases`), not a todo
item. Its return deadline and warranty end are **derived** from a date-only
start date and stored windows, never stored themselves. Deadline nudges join the
single OS schedule as a third `NotificationSource`, plugged in from the
composition root, on a dedicated Android channel.

## Context

People lose money to return windows and warranties they forget. The app already
delivers OS-level notifications with the app closed (0010, 0012), which is the
hard part of a deadline tracker, so it is the natural home. Insights moved from
a primary tab into Profile to make room for a Returns tab.

## Options and verdicts

### Where a purchase lives

| Option | Verdict |
|---|---|
| **A. A `purchases` table** | **Chosen.** No field overlaps a todo item; status, windows and warranty are first-class and CHECK-guarded. |
| B. A new `TodoItemType` | Rejected. Overloads generic columns, and the in-app alarm service watches todo items and has no business seeing purchases. |
| C. Deadlines as real `Task` rows | Rejected. Tasks need start and end times and live in a rolling week; a deadline is all-day and can be months away. Two sources of truth: edit the window and the task goes stale. A read-only chip on the schedule is the planned alternative. |

### How dates are held

A return window is counted in calendar days on a receipt. Stored as a UTC
instant, a date moves to the previous day west of Greenwich; computed with
`Duration`, it is an hour short across a DST change. Dates are a `CalendarDate`
value type persisted as `YYYY-MM-DD` text, with
`CHECK (date(start_date) IS start_date)` so SQLite rejects even well-formed
impossible dates (`2026-02-30`). The last day to return is **start + window,
inclusive**: 30 days from December 1st ends December 31st.

### How nudges reach the OS

| Option | Verdict |
|---|---|
| **A. A third source on the one coordinator** | **Chosen.** 0012's single-owner rule holds. |
| B. A separate purchase reminder service | Rejected outright. `sync()` replaces the whole OS schedule, so two callers erase each other and the loser silently stops delivering. |

Wiring a third source the old way would have made the notifications feature
import yet another feature. Instead the coordinator now takes a list of
`NotificationSource` (a stream factory plus a pure projection) assembled in
`main.dart`. The notifications feature no longer depends on `schedule` or
`task-reminders`; mutual dependencies in the feature map went from 8 to 6.

### Which nudges

Per open purchase with reminders on: one at 09:00 a chosen 1–14 days before the
last day (skipped if that would land on or before the purchase), and one at
09:00 on the last day. Per warranty: one at 09:00 thirty days before it ends, or
on the last day if the warranty is shorter than that. Returned stops
everything; kept stops only the return nudges. One `ScheduledNotificationKind`
per nudge (`returnLead`, `returnLastDay`, `warrantyEnd`), so the owner id stays
the purchase id and the payload stays `kind:id`.

**No horizon.** Unlike task reminders, all open purchases are projected; the
shared cap of 48 keeps the soonest, and later ones are scheduled as nearer ones
pass.

**On by default**, unlike task reminders (0012). Entering a return window is the
opt-in; a deadline tracker that does not remind is a list.

### Which channel

| Option | Verdict |
|---|---|
| **A. A dedicated `chronos_deadlines_v1` channel** | **Chosen.** Default sound, high importance, notification (not alarm) audio usage. |
| B. Share the task-reminder channel | Rejected. Muting task reminders in Android's settings would silently mute return deadlines — the fail-silent case that matters most. |

Channel selection is an exhaustive `switch` on the kind, so a future kind cannot
fall onto a channel by default.

## Consequences

- **One-way doors:** the table, column and status names (v13), the notification
  kind names (part of every id and payload), and the channel id (immutable once
  created on a device).
- **Sample purchases** follow 0014: flagged, filtered by the one switch, never
  notified, and also created with reminders off as a second guard. They are
  seeded once under their **own** preference key — every existing install
  already has the Workspace key set, so sharing it would mean upgraders never
  see them. Seeding runs from the composition root so settings does not depend
  on purchases. Dates are relative to the seed day and age naturally into
  Closed.
- **Store presets** are editable starting values labelled "typical — check your
  receipt", US-only, with each store's main exception as a tooltip. Policies
  differ by category and membership and change; a preset is never
  authoritative.
- **Privacy:** item names appear on the lock screen, the same exposure as task
  titles. Nothing leaves the device.
- **Platforms:** OS-level delivery is verified on Android only (0010). Other
  platforms behave as task reminders do.

## Not built

1. Price and "money at stake" — dropped from v13; an additive column later.
2. Receipt photos and OCR — need storage, an orphan sweep and a privacy story.
3. Notification actions ("Mark returned" from the notification) — the same
   architectural change 0012 declines.
4. A configurable time of day — 09:00 is a constant, `deadlineNudgeTime`.
5. Deadline chips on the schedule — planned (S5), through a provider the shell
   injects, so `schedule` never imports `purchases`.

## Verification still owed

Unit and widget tests cover the projection, the coordinator, the channel
mapping and the UI. **Delivery itself needs a device**: app killed, after a
reboot, after an app update, after a timezone change, and with task reminders
muted.

## Amendment (2026-12-01): deadlines play the chosen reminder tone

Option A's "default sound" is superseded. The product owner wants the chosen
reminder music for deadlines as well, so the deadline channel is now one per
tone, `chronos_deadlines_<tone>_v1`, installed and torn down alongside the
reminder channel for the same tone. It is still **separate from the reminder
channel**, so muting task reminders in Android's settings still cannot mute a
return deadline. The never-released `chronos_deadlines_v1` is deleted on
start-up.
