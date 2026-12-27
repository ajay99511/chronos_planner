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
reminder sound for deadlines as well, so the deadline channel is now one per
tone, `chronos_deadlines_<tone>_v1`, installed and torn down alongside the
reminder channel for the same tone. It is still **separate from the reminder
channel**, so muting task reminders in Android's settings still cannot mute a
return deadline. The never-released `chronos_deadlines_v1` is deleted on
start-up.

## Amendment (2026-12-18): Receipts, with several items each

**Context.** Real receipts hold several products, and importing one made
unrelated rows: the order number, quantity and price went into each item's
notes as text. Users also call the screen what it holds — receipts.

**Decision.**

- **The tab is named Receipts.** Only what users see changes. The table,
  columns, status values, notification kinds and channel id, the
  `purchases` feature folder and the `Purchase` type keep their names: they
  ship to devices or are code, and renaming them is cost without a user
  benefit.
- **A receipt is a group, not a table (schema v15).** Four additive,
  defaulted columns on `purchases`: `receipt_id` (null means the item is a
  receipt of its own; other items join it by pointing at its id),
  `order_number`, `quantity` (1-999) and `price_cents`. Rejected: a
  `receipts` parent table. Items from one order arrive on different days
  and carry different printed return dates, so store and date stay per item
  anyway; a parent row would need a foreign key that must not cascade, a
  data migration of every existing row, and a second repository, all for
  fields that are already per item. Grouping is derived (`groupByReceipt`).
- **Price is the line price** (all units), because that is what receipts
  print next to an item and what the parser reads. This reverses plan Q9's
  "no price column": a receipt total is now something the screen shows. It
  is still display-only; no reminder or deadline depends on it.
- **Existing rows are untouched:** each stays its own receipt, its notes
  unchanged. Old notes that hold "Order ... · Qty ..." are left as written;
  guessing them back into columns could be wrong.
- Status, reminders and deadlines stay **per item**, so one product can be
  returned while another is kept.

**Consequences.** The list shows a header only for a receipt of two or more
items. Deleting the item whose id others point at leaves them grouped (the
id is a key, not a reference). Editing the store or date of one item does
not change its siblings; that is deliberate for split deliveries, and a
"edit receipt" action can be added later if users want it.


## Amendment (2026-12-24): warranties in any unit, and the seller (schema v17)

**Decision.** A warranty is stored as a length and a unit,
`warranty_amount` plus `warranty_unit` (`day`, `month` or `year`),
replacing `warranty_months`. Its end date is still derived from the start
date (`PolicyLength.after`). A return window is still stored as days; the
forms accept days, weeks or months, and convert months on the calendar from
the start date (1 month from December 1st is 31 days). Purchases gain
`seller` for a marketplace seller ("Sold by: …"). Plan 0003 slice S1.

**Context.** Receipts and the owner state warranties as "90 days" or "2
years", and months could hold neither exactly. The owner first chose to
store an end date. That was changed, with their agreement, because an
end date would not move when a receipt's date changes, while every other
deadline does (`ReceiptSheet` promises they move together).

**Rules.**
- Limits are twenty years in each unit: 7305 days, 240 months or 20 years.
  The model (`PolicyLength.maxWarranty`) and the SQL CHECKs state them, and
  a test keeps the two in step.
- A month-based return window is converted when it is entered, so the
  stored days are exact for that start date. Moving the date afterwards
  keeps the number of days, not "one month". That is the same behaviour
  as before, when every window was entered in days.
- `weeks` are only for entering a return window; a warranty cannot be
  stored in weeks.

**Migration (v16 to v17).** The table is rebuilt with `TableMigration`,
because SQLite cannot drop the CHECKs that name `warranty_months`. Each
existing warranty becomes the same number of months, so every deadline is
unchanged. The rebuild is skipped when the old column is absent, so a
re-run or a freshly created table is left alone. `migration_chain_test`
covers both.
