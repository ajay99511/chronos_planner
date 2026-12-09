# Plan: Insights → Profile, and a new "Returns & Warranties" tab (rev 2)

**Tier:** Consequential. It adds a new table (schema v13, which can't be undone on users' devices), a third notification source going through the single OS-schedule owner, and a change to primary navigation.
**Status:** Planning only. No code has been changed.

## Revision notes (rev 1 → rev 2)

I checked every claim in rev 1 against the code on `feature-map-fixes` @ `77b5bd6`. These are the corrections:

| # | Rev 1 said | Actual | Change |
|---|---|---|---|
| R1 | S0: resolve the conflict markers in `features.yaml` | Already resolved in `d48dda2` on `feature-map-fixes` (pushed, **not merged**). `master` still has 15 marker lines. | S0 is now *merge the existing branch*. Don't re-resolve. |
| R2 | `AnalyticsView` "own `Scaffold`", can be pushed unchanged | It has **no `Scaffold` or `AppBar`**. It relies on `HomeScreen`'s scaffold. Pushed bare, it would have no back button and no Material background. | S1 wraps it in an `InsightsScreen` route (Scaffold + AppBar + back). |
| R3 | Summary card shows "peak hour from `AnalyticsProvider`" | The peak-hour formatting lives in private `_AnalyticsViewState._getPeakHourStr`. | Move it to a shared pure function (tested) so the card and the view don't fork. |
| R4 | Channel mapping "to be confirmed" | Confirmed: `local_scheduled_notifier.dart:259` keys everything on `kind == alarm`, so new kinds land on the **task-reminder channel**. | Not a risk for the alarm channel. It does create a new problem, see D6. |
| R5 | ownerId `'<purchaseId>:lead'` / `':last'` | `ownerId` is documented as the entity id, and the payload is `'${kind.name}:${ownerId}'`. A suffix breaks the 2-part payload a future deep-link would parse. | One kind per nudge (`returnLead`, `returnLastDay`, `warrantyEnd`). `ownerId` stays the purchase id. |
| R6 | Test-label watch list: `widget_test.dart`, `accessibility_test.dart` | The literal tab labels are in `test/ui/responsive_layout_test.dart:55-57` (`'Analytics'`, `'Settings'`). | Watch list corrected. |
| R7 | D5: dependency is `notifications → purchases` only | The Returns screen will show `NotificationPermissionBanner`, and `purchase_reminders.dart` builds `ScheduledNotification`, so `purchases → notifications` holds as well. That makes a new 2-cycle, like the existing `task-reminders ↔ notifications`. | New S3a: a `NotificationSource` seam so the coordinator stops importing feature repos (D3). |
| R8 | `price` as `real` | Floating-point money, no currency, and the feature that uses it is deferred. | Drop `price` from v13 (it's an additive ALTER later, cheap). |
| R9 | Demo purchases "under the existing switch" | Seeding is gated by the one-shot pref `demo_items_seeded`. Existing users already have it set to `true`, so they would **never** get demo purchases. | Separate key `demo_purchases_seeded`. Visibility filter applies to the purchases list. |
| R10 | No delete in the CRUD | Missing. | Delete with undo added to S2. |
| R11 | Deadline semantics left implicit | "30-day window" is ambiguous by one day, which is the whole product. | Defined precisely in D2, with tests. |
| R12 | Late-entry / overlap edge cases not covered | Added late, lead ≥ window, window and lead both on the same day, added after 09:00 on the deadline day. | Defined in D3, with tests. |
| R13 | Persistence ownership not considered | `lib/data/local/**` is owned by the foundation feature `persistence`. A DAO importing `purchase_model.dart` would make a foundation depend on a feature. Existing DAOs don't import models. | Rule: the DAO returns drift rows, and the mapping lives in `local_purchase_repository.dart`. |
| R14 | AC5 platform-unqualified | ADR 0010: OS-level delivery is Android-first. iOS `hasPermission()` returns `true` without asking. Desktop has no OS schedule. | AC5 is scoped to Android. Other platforms behave as task reminders do today, with honest copy. |
| R15 | Release hygiene only in S4 | The schema bump ships in S2. | Version bump (ADR 0011) + CHANGELOG in each user-visible slice. Strict release gating is unchanged. |

---

## 0. Prerequisite: get `master` green

`master` (`08aa7d5`) contains raw conflict markers in `docs/features/features.yaml` (`git grep -c` shows 15 marker lines). `dart run tool/feature_map.dart check` runs in CI and can't parse it, so **CI is red on master**. The fix already exists: `feature-map-fixes` (`d48dda2`, `18654ae`, `77b5bd6`) resolves the markers, regenerates `FEATURE_MAP.md` and the HTML, and syncs the docs.

**Slice 0 = open and merge a PR for `feature-map-fixes`.** Every later slice branches from that updated `master`, because every later slice edits `features.yaml`.

---

## 1. Framing

**Outcome.** A person who buys something gets a nudge *before* the return window or warranty closes, so they don't lose money to a deadline they forgot. This app is the right home for it because it already delivers OS-level reminders that work with the app closed.

**Actors and journey.**
1. At the counter or on unboxing: **Returns → +**, enter item, date and window. Takes about 10 seconds.
2. N days before the deadline: "Last chance to return *Headphones* (Amazon) — Fri, Dec 12".
3. On deadline day: a final nudge.
4. Mark **Returned** or **Kept**, and its return reminders stop.
5. Months later: "Warranty for *Dishwasher* ends in 30 days."

**Invariants (must always be true)**
- Deadlines are **derived** (`returnBy`, `warrantyEndsOn`) from `start_date` + window. They are never stored.
- A purchase that is Returned or Kept has **no** pending return notifications. Its warranty reminder survives Kept and does not survive Returned.
- Demo purchases **never** notify, unconditionally (the same rule as `schedulableAlarms`).
- Each nudge has its own kind, and the notification id is `kind:purchaseId`. It can't collide with a task, an alarm or another nudge for the same purchase.
- Only `NotificationCoordinator` calls `ScheduledNotifier.sync`.
- Insights loses no capability. It moves; it is not removed.

**Acceptance criteria**
1. Bottom bar and sidebar show **Schedule · Plans · Returns · Tasks · Profile**. There is no Insights tab.
2. Profile shows a compact weekly-insights summary. Tapping it pushes the full Insights screen **with a back button**. All current settings sections are below it and behave the same as today.
3. A purchase can be added with only *item name + date + return window*. Store, warranty and notes are optional. It can be edited and **deleted (with undo)**.
4. The list puts open purchases with a live deadline first, sorted by soonest deadline. Each row shows "N days left", "Last day today" or "Expired", in text and not by colour alone. Closed purchases (returned, kept, expired with no live warranty) are in a separate filter.
5. **On Android**, with reminders on, the OS holds the lead nudge and the last-day nudge at the configured time of day, and they fire with the app killed and after a reboot (device checklist, as in TASK_REMINDERS_DESIGN §8). On other platforms the behaviour matches task reminders today, and the UI doesn't promise otherwise.
6. Marking Returned/Kept, deleting, or switching reminders off removes those notifications on the next sync. A coordinator test proves each case.
7. Existing users upgrade v12 → v13 with no data loss (migration-chain test from v1 and from v12, plus a fresh-install test).
8. `flutter analyze`, `flutter test` and `dart run tool/feature_map.dart check` all pass, and `render` output is committed unchanged.

**Non-goals.** Receipt photos/OCR/email import · retailer policy lookup or any network call · deadlines as real `Task` rows (D4) · notification actions (ADR 0012 §Not built #1) · redesigning Insights · price / "money at stake" (moved out, R8) · cloud sync.

---

## 2. Discovery (verified)

| Finding | Where | Implication |
|---|---|---|
| One tab registry drives the sidebar, the bottom bar and `IndexedStack`. `_currentIndex` is in-memory only. | `lib/ui/navigation/feature_tabs.dart`, `home_screen.dart:29` | Reordering tabs is safe: no persisted index to migrate. |
| `AnalyticsView` has **no Scaffold**. Peak-hour formatting is private to it. | `analytics_view.dart:13-55` | Needs a route wrapper and an extracted formatter (R2, R3). |
| `AnalyticsProvider` is app-level. | `main.dart:243-245` | It survives the move. |
| `SettingsView` is a `ListView` of private sections: reminder sound, default lead, sample content. | `settings_view.dart` | Extract to a public `SettingsSections` widget, then reuse it in Profile. |
| `NotificationCoordinator` is the single owner. It has 2 streams, a shared retry/backoff, `cancelAll()` + reschedule on every sync, and `refresh()` on resume. | `notification_coordinator.dart`, `local_scheduled_notifier.dart:214-252`, `home_screen.dart:59` | The third source joins here. Because the sync replaces everything, there is nothing stale to clean up when a kind is added. |
| Cap 48, soonest-first, applied over the combined list. | `scheduled_notification.dart:108-137` | Purchases need no horizon. Far-off nudges get scheduled on later syncs, which needs a later app open (D3, risk). |
| Every non-alarm kind uses the task-reminder channel (per tone) and the `reminder` category. | `local_scheduled_notifier.dart:259-276` | Safe from the alarm channel, but silencing task reminders would also silence deadlines (D6). |
| Exact scheduling (`exactAllowWhileIdle`) for every item. `USE_EXACT_ALARM` is justified in the manifest as "primary purpose is alarms or calendars". | `AndroidManifest.xml:1-21` | Deadline nudges don't need exactness. That's fine either way; no manifest change. |
| Schema v12. Additive ALTERs on rebuilt tables go at the top of `onUpgrade`. Header doc lists history and tables. | `app_database.dart:20-50, 98, 323+` | New table = `m.createTable(purchases)` under `from < 13`, plus a header doc update. |
| DAOs don't import domain models. `lib/data/local/**` belongs to foundation `persistence`. | `features.yaml` `persistence` | DAO returns drift rows, and the repository maps them (R13). |
| Every `lib/` file and every test must be claimed in `features.yaml`. `depends_on` must match imports exactly in both directions. | `features.yaml` header | Each slice updates the manifest for exactly the imports it adds. |
| Demo: visibility pref `demo_data_visible` (filter, not delete), and the one-shot seed pref `demo_items_seeded`. | `settings_provider.dart:31-151` | Needs a separate seed key (R9). |
| `intl` and `uuid` are already dependencies. | `pubspec.yaml` | Date formatting in bodies needs no new package. |
| Responsive/a11y matrix tests exist. | `test/helpers/responsive_matrix.dart`, `test/ui/*` | New screens join the matrix. |

**Retailer windows** (typical, 2025, change often): Amazon 30 days from delivery · Walmart 90 (electronics 30) · Target 90 (electronics 30) · Costco no limit (electronics 90) · Best Buy 15 (members 60). Presets are **editable starting values labelled "typical — check your receipt"**.

---

## 3. Decisions

### D1: Insights → summary card on **Profile**, which pushes a full Insights screen
- New `ui/screens/insights_screen.dart` = `Scaffold(appBar: AppBar(title: Insights), body: AnalyticsView())`. Use the existing theme. On the desktop layout the pushed route covers the sidebar. That's acceptable for a drill-down, and back returns to Profile.
- Move `_getPeakHourStr` to a pure `formatPeakHour(Map<int,double>)` (e.g. in `analytics_provider.dart` or `intelligence_service.dart`, both owned by `analytics`) with a unit test.
- Consequence: Insights is no longer kept alive by `IndexedStack`, so its entrance animation replays on each open. That's fine.
- Reversal: two-way door.

### D2: Data model → new `purchases` table
| Column | Type | Constraint (Dart **and** SQL CHECK, ADR 0004) |
|---|---|---|
| `id` | text PK | uuid v4 |
| `item_name` | text | trimmed length 1–200 |
| `store` | text | default `''`, ≤ 100 |
| `start_date` | text `YYYY-MM-DD` | GLOB `[0-9][0-9][0-9][0-9]-[0-1][0-9]-[0-3][0-9]`, plus a Dart parse round-trip check. Labelled "Purchase or delivery date". |
| `return_window_days` | int, nullable | **1–365**. Null = not tracking a return. (0 meant "final sale", which is just null.) |
| `warranty_months` | int, nullable | **1–240**. Null = no warranty tracking. |
| `notes` | text | default `''`, ≤ 1000 |
| `status` | text | `IN ('open','returned','kept')`, default `open` |
| `reminders_enabled` | bool | default per Q3 |
| `return_lead_days` | int | 1–30, default 3 |
| `created_at`, `updated_at` | datetime | same as `TodoItems` |
| `is_demo` | bool | default false |

Table-level CHECK: `return_window_days IS NOT NULL OR warranty_months IS NOT NULL`, because a purchase that tracks nothing has no reason to exist.

**Date semantics (precise):**
- `returnBy = start_date + return_window_days` calendar days, computed with `DateTime(y, m, d + n)`. It is the **last day you can return, inclusive**. Example: bought Dec 1 with a 30-day window, so the last day is Dec 31. Retail convention is that "within 30 days" ends on day 30 after purchase.
- `warrantyEndsOn = start_date + warranty_months` with day-of-month clamping (Jan 31 + 1 month = Feb 28/29). This is the last day of cover, inclusive.
- `daysLeft(today) = returnBy − today` in whole calendar days (date-only arithmetic, not `Duration`, so it's DST-immune). 0 means "Last day today"; less than 0 means "Expired".
- `start_date` in the future (pre-order) is allowed. The countdown still works.

Rejected alternatives (unchanged from rev 1): reusing `todo_items`, or a generic `reminders` table.
**One-way door:** table, column and enum-value names ship to devices. Review them before S2 merges. `price` was removed (R8) and can come back later as `price_minor INTEGER` + `currency TEXT` with an additive ALTER.

### D3: Notifications → three kinds, one seam
- **S3a (refactor, no behaviour change):** introduce
  ```dart
  abstract interface class NotificationSource {
    String get name;                                   // for logs/retry
    Stream<Object?> watch();                           // emits on change
    List<ScheduledNotification> project(DateTime now); // pure, over last emission
  }
  ```
  The coordinator takes `List<NotificationSource>`. Alarm and task-reminder sources are built in `main.dart` (the shell may import anything). Retry/backoff and `refresh()` resubscribe all sources the same way they do now. The existing coordinator tests must pass with **no assertion changes**. This removes `notifications → schedule/workspace/task-reminders` from the manifest instead of adding a `notifications → purchases` edge.
  *Stop-and-ask:* if the refactor needs to change coordinator test assertions, or grows past roughly 150 changed lines, fall back to rev 1's "third stream" and accept the 2-cycle in the manifest.
- **Kinds:** add `ScheduledNotificationKind.returnLead`, `.returnLastDay`, `.warrantyEnd`. `ownerId` = purchase id (R5). Kind names now appear in payloads, so treat them as stable identifiers.
- **Pure projection** `purchaseNotifications(List<Purchase>, DateTime now, {required ClockTime at})` in `lib/core/services/purchase_reminders.dart` (owned by `purchases`):
  - Skip when `isDemo`, `!remindersEnabled`, or status `returned`.
  - Return nudges only when `status == open` and `return_window_days != null`:
    - `lastDay` at `returnBy @ at`.
    - `lead` at `(returnBy − lead days) @ at`, **only if** `lead day > start_date` and `lead day < returnBy`. Otherwise it's skipped (no duplicate same-day nudges, and none before the purchase).
  - Warranty nudge when status is `open` or `kept` and `warranty_months != null`: at `(warrantyEndsOn − 30 days) @ at`. If that falls on or before `start_date` (warranty of 1 month or less), use `warrantyEndsOn @ at`.
  - Past moments are dropped by `schedulableNotifications`. **Late entry:** if a purchase is added after its lead moment, only the last-day nudge is scheduled. If it's added on the deadline day after `at`, no OS nudge is scheduled, and the row says "Last day today". That's acceptable, and there's no "fire now" behaviour.
  - Bodies come from `AppStrings` and are formatted with `intl` `DateFormat.MMMEd()`.
- **Cap:** unchanged global 48, soonest-first. Purchases are *not* given reserved slots. Rationale: soonest-first already makes the next deadline win against a later task. The failure case is 48+ task reminders before a deadline nudge *and* no app open in between. That's recorded as residual risk, and a coordinator test demonstrates the ordering.
- **Re-sync triggers:** the purchases stream (any add/edit/status/delete), the existing `refresh()` on resume, and tone changes.

### D4: Schedule integration → read-only deadline chips, deferred to S5
Same as rev 1. The chip data reaches `schedule` through a provider registered by the shell, so `schedule` never imports `purchases`.

### D5: Feature-map placement
- New feature `purchases` in area `remind`, `adrs: [15]`. It claims `purchase_model.dart`, `purchase_repository.dart`, `local_purchase_repository.dart`, `purchase_provider.dart`, `purchases_view.dart`, `purchase_sheet.dart`, `purchase_reminders.dart` and their tests. `depends_on` comes from real imports (expected: `notifications`, `demo-data` if seeds are imported from there).
- The table and DAO fall under `persistence`'s `lib/data/local/**` glob. Its `depends_on` must **not** gain `purchases` (R13).
- `analytics`: entry becomes "Profile → Insights card". It claims `insights_screen.dart` and `insights_summary_card.dart`.
- `settings`: rename the display name to **Profile** (keep the id `settings`, since ids appear in generated docs), claim `profile_view.dart`, and add `analytics` to `depends_on`.
- `app-shell`: unchanged files. Its summary mentions the source wiring.
- Run `render` and commit the regenerated `FEATURE_MAP.md`/HTML in the same commit.

### D6 (new): Notification channel for deadlines
Deadlines share the task-reminder channel today, so a user who mutes task reminders in Android settings would silently lose return deadlines. The fail-silent case is exactly the one that matters.
**Decision:** add a dedicated channel `deadlines_v1` ("Return & warranty deadlines", default importance, system default sound, `reminder` category). In `_detailsFor`, `switch` exhaustively on `kind` (no `isAlarm` boolean) so the compiler flags any future kind. The channel is created in `initialise()` alongside the alarm channel.
*Cost:* one more immutable channel id, so the name is a one-way door. Lock-screen visibility stays the default (public), the same exposure as task titles. Note this in ADR 0015.

---

## 4. Essentialism triage

| Must be right now | Should be at ship | Defer with a seam | Explicitly not doing |
|---|---|---|---|
| Single owner (S3a seam) | Store presets (editable, labelled) | Schedule chips (S5) | Receipt photos / OCR |
| Inclusive, DST-safe derived dates | Filters (open / closed) | "Plan a return trip" → task | Retailer lookup |
| Migration v13 + chain + fresh-install tests | Demo purchases with their own seed key | Price / money at stake | Notification actions |
| Status / delete / toggle end reminders | Swipe **and** menu actions, undo | Global default lead days and time of day in Profile | Cloud sync / sharing |
| Dedicated deadline channel | Profile summary card | Notification tap → open purchase (payload is already `kind:id`) | |
| Merge `feature-map-fixes` | Delete with undo | | |

---

## 5. Slices (each one is shippable, CI-green and revertible)

```mermaid
flowchart LR
  S0["S0 Merge feature-map-fixes"] --> S1["S1 Profile tab, Insights moved"]
  S0 --> S2["S2 Purchases data + UI, no alerts"]
  S2 --> S3a["S3a NotificationSource seam (refactor)"]
  S3a --> S3b["S3b Deadline notifications + channel"]
  S3b --> S4["S4 Presets, demo, polish, ADR"]
  S4 --> S5["S5 Schedule chips (optional)"]
```

### S0: Merge `feature-map-fixes`
- **Accept:** on `master`, `git grep -nE '^(<<<<<<<|=======|>>>>>>>)' -- docs` is empty, `feature_map.dart check` passes and CI is green.

### S1: Profile tab (navigation only)
- **Files:** `feature_tabs.dart` (remove the Analytics entry, Settings becomes `label: 'Profile'`, `Icons.person_outline`); new `ui/screens/profile_view.dart`, `ui/screens/insights_screen.dart`, `ui/widgets/insights_summary_card.dart`; extract `SettingsSections` from `settings_view.dart` (keep `SettingsView` as a thin wrapper only if something else uses it, otherwise delete it); `formatPeakHour` extraction; `strings.dart`; `features.yaml` + render.
- **Tests:** card renders efficiency/focus/peak from a seeded provider; tapping it pushes `InsightsScreen` and back pops it; `formatPeakHour` unit test (empty, all-zero, midnight, noon); `responsive_layout_test.dart:55-57` map updated (`Profile`, `Insights` via the screen wrapper); `feature_tabs_test` still enforces uniqueness; text-scale and a11y tests include Profile.
- **Accept:** AC1 (minus Returns), AC2.
- **Release:** CHANGELOG "Insights moved to Profile".

### S2: Purchases, data plus UI, no notifications
- **Files:** `tables.dart` (`Purchases` + CHECKs), `app_database.dart` (v13, `from < 13 → m.createTable(purchases)`, header history + table list), `daos/purchase_dao.dart` (drift rows only), regenerate `*.g.dart`, `data/models/purchase_model.dart` (`create()` validation returning `Result`, `returnBy`, `warrantyEndsOn`, `daysLeft(today)`, `isClosed(today)`), `repositories/purchase_repository.dart` (`watchAll()`, `watchActive()`, `upsert`, `setStatus`, `delete`, all `Result`/`db_guard`), `local/local_purchase_repository.dart` (row↔model mapping), `providers/purchase_provider.dart` (applies the demo visibility filter), `ui/screens/purchases_view.dart` (empty state that explains the feature), `ui/widgets/purchase_sheet.dart` (add/edit; date picker; window and warranty fields; inline validation), `feature_tabs.dart` (Returns, `Icons.assignment_return_outlined`), `main.dart` wiring, `features.yaml`.
- **Tests:**
  - Model: inclusive deadline, leap day, Jan 31 + 1 month, DST weekend in both hemispheres (use `DateTime` local math, assert calendar dates), future start date, validation bounds.
  - DB: every CHECK (including the table-level one) rejects bad rows; repository round-trip; watch emits on insert, update, status change and delete.
  - Migration: v12 fixture → v13 keeps all existing rows, and `purchases` exists and is empty; full chain from v1; fresh install creates `purchases`.
  - UI: add with minimum fields; edit; delete → undo restores; sort order; "Expired"/"Last day today" labels; responsive matrix and text scale.
- **Accept:** AC1, AC3, AC4, AC7.
- **Rollback:** code revert is safe. An older build that opens a v13 DB is a downgrade, which is unsupported (as today), so **don't release S2 to a track that might be rolled back without also shipping S3** if that's a concern for the release process.
- **Release:** version bump per ADR 0011 (minor), CHANGELOG.

### S3a: `NotificationSource` seam (pure refactor)
- **Files:** `notification_coordinator.dart`, new `core/services/notification_source.dart`, `main.dart`, coordinator tests (construction only), `features.yaml` (`notifications` loses its feature deps).
- **Accept:** all existing coordinator, alarm and reminder tests pass with unchanged assertions. `check` passes.

### S3b: Deadline notifications
- **Files:** `scheduled_notification.dart` (3 kinds), `purchase_reminders.dart`, a purchases `NotificationSource` registered in `main.dart`, `local_scheduled_notifier.dart` (deadline channel; exhaustive `switch` on kind), `strings.dart`, permission prompt on the first save with reminders on (`ensureNotificationPermission`), `NotificationPermissionBanner` on Returns.
- **Tests:**
  - Projection: every exclusion (demo, disabled, returned, kept → no return nudges but warranty kept, null window, null warranty), lead ≥ window, lead before start, short warranty, late entry, all past.
  - Ids: the three kinds for one purchase are distinct, and a regression test checks no collision across all kinds for the same uuid.
  - Coordinator: purchase change triggers a re-sync; status change, delete and toggle-off each remove that purchase's items; a soon alarm beats a far warranty under the cap.
  - Notifier: each kind maps to the expected channel (unit-test `_detailsFor` through a `@visibleForTesting` hook).
- **Device checklist (release blocker):** app killed, lead and last-day fire on the deadline channel; after a reboot; after an app update (`MY_PACKAGE_REPLACED`); timezone change; muting task reminders doesn't mute deadlines.
- **Accept:** AC5 (unit-level plus the device checklist), AC6.
- **Rollback:** unregister the source. Rows stay, and the channel stays (harmless).

### S4: Presets, demo, polish
- Swipe **and** overflow-menu actions for Returned/Kept/Delete (the menu is the accessible path), SnackBar undo, open/closed filter, editable store presets labelled "typical — check your receipt", demo purchases (seed key `demo_purchases_seeded`, dates relative to seed day, `isDemo`, never notify, hidden by the existing switch, covered by `demo_data_visibility_test`), ADR 0015, CHANGELOG, update `docs/FEATURES.md`/`ARCHITECTURE.md`.

### S5 (optional): Schedule deadline chips
As in D4. Accept: `check` reports no new cycle involving `schedule`.

**Done 2026-12-08.** `schedule` owns the `ScheduleDeadlines` seam and the
read-only `DeadlineChips` (`lib/ui/widgets/deadline_chips.dart`);
`purchases` implements it (`purchase_schedule_deadlines.dart`, so
`purchases` → `schedule`, never the reverse); `main.dart` bridges the two
with a `ProxyProvider2` over the purchases and the sample-content switch.
`check` reports no new cycle. Chips show the last return day while a
purchase is open and the warranty end unless it was returned — the Returns
tab's rules.

**Every slice:** `dart run build_runner build --delete-conflicting-outputs` (if the schema or DAOs changed), `flutter analyze`, `flutter test`, `dart run tool/feature_map.dart check`, plus `render` with the diff committed.

---

## 6. Cross-cutting
- **Security/privacy:** everything stays on the device, with no new permissions. Item names appear on the lock screen (the same as tasks), noted in ADR 0015. Free-text fields are length-capped in Dart and SQL.
- **Reliability:** the worst failure is silent (a nudge never arrives). Mitigations: single owner, pure tested projection, a dedicated channel, the permission banner, and the device checklist.
- **Data integrity:** CHECKs in both layers; UUID PKs; `updated_at` maintained by the repository; deterministic sort tiebreak (`deadline, item_name, id`).
- **Performance:** O(N) projection per sync, N in the hundreds. No index needed for v13.
- **Accessibility:** countdowns in text; swipe actions duplicated in a menu; semantics labels on rows ("Headphones, Amazon, 3 days left to return"); text-scale clamp tests.
- **i18n:** all copy goes through `AppStrings` (ADR 0007). Dates through `intl`.

## 7. Stop-and-ask triggers
- Any call to `ScheduledNotifier.sync` outside `NotificationCoordinator`.
- S3a needs changes to coordinator test assertions, or grows beyond the bound in D3.
- `check` reports a new cycle involving `schedule` or `persistence`.
- Any rename of a column, a status value, a notification kind or the channel id after its slice merges.
- A migration test needs a fixture change to pass.

## 8. Open questions (answer before the slice they block)

| # | Question | Blocks | Recommendation |
|---|---|---|---|
| Q1 | Tab name: Returns / Purchases / Receipts? | S2 | **Returns** |
| Q2 | "Profile" with no accounts? | S1 | **"You"** or keep **"Settings"** with the Insights card on top; use "Profile" only if accounts are on the roadmap |
| Q3 | Return reminders on by default? | S2 (column default) | **On.** Entering a window is the opt-in. It differs from tasks (ADR 0012), so record why in ADR 0015 |
| Q4 | Nudge time of day | S3b | **09:00 local**, a constant now, a Profile setting later (deferred) |
| Q5 | Ship retailer presets? | S4 | Yes, editable, labelled, US-only |
| Q6 | Warranty in v1? | S2 | Yes: column + nudge (cheap, same projection) |
| Q7 | Schedule chips at all? | S5 | Yes, after S3b proves out on devices |
| Q8 (new) | Dedicated deadline channel (D6)? | S3b | **Yes** |
| Q9 (new) | Drop `price` from v13 (R8)? | S2 | **Yes** |

## 9. Residual risk
- **Device delivery** is unverified until the S3b checklist passes on hardware (the same gap as ADR 0012).
- **Cap starvation:** 48+ task reminders scheduled before a deadline nudge, and no app open in between, delays the deadline nudge. That's unlikely, and ordering tests document it.
- **Non-Android platforms** get no guaranteed OS-level delivery (ADR 0010). The UI must not imply otherwise.
- **Policy accuracy:** users may trust a preset over their receipt. Labelling mitigates this but doesn't remove it.
- **Notification fatigue:** at most 3 nudges per purchase. There are per-purchase toggles, and a dedicated channel the user can tune.
