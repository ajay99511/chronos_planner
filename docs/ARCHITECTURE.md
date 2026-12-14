# Chronos Planner — Architecture

This page describes the **shape** of the system: its layers, how it starts up,
and where data and time-critical work live. It deliberately leaves out file
lists and feature dependencies, because hand-maintained lists go stale:

- **Which feature lives where, and what depends on what** →
  [Feature map](features/FEATURE_MAP.md). It is generated from the code and
  verified by CI, and also comes as an [interactive view](features/feature_map.html).
- **Why things are the way they are** → [decision records](decisions/README.md).

## Platforms

| Platform | Status | Notes |
|---|---|---|
| **Android** | **Primary** | Alarms and reminders are scheduled with the OS so they fire with the app closed and survive a reboot ([ADR 0010](decisions/0010-android-first-os-level-alarms.md)). |
| Windows, macOS, Linux | Secondary | Custom window (`window_manager`) and focus mode. Alarm and timer sound does not work on Windows or Linux ([ADR 0009](decisions/0009-audio-unsupported-on-windows-and-linux.md)). |
| Web, iOS | Not verified targets | A web database connection exists (`connection_web.dart`), but neither platform is built or tested in CI. |

## Where things live

Code is grouped by **business feature**, not by layer: everything for the
Returns tab is under `lib/features/purchases/`, whatever layer it belongs to.
To change a feature, open its folder. Each folder matches one entry in the
[feature map](features/FEATURE_MAP.md), which claims it with a single glob, so
a new file inside a feature folder needs no manifest edit.

```
lib/
  main.dart            composition root: builds services, providers, the app
  app/                 shell: home screen, navigation, the tab registry
  features/<feature>/  one folder per feature, same inner layout every time:
    ui/                  screens and widgets
    state/               ChangeNotifier providers
    services/            OS-facing work: notifications, alarms, audio, OCR
    data/                models, repository interface + Local* implementation, seeds
  design_system/       theme, motion, strings, glass and neo components
  persistence/         Drift database, DAOs, migrations, db_guard, preferences
  domain/              value types shared by every feature (dates, times, repeats)
  core/                Result and the logger
```

Features: `schedule`, `work_plans`, `workspace`, `timers`, `alarms`,
`alarm_audio`, `focus_mode`, `task_reminders`, `purchases` (Returns),
`notifications`, `analytics` (Insights), `settings` (Profile), `demo_data`.

## Layers

Within a feature the layers are the same as before the folder move; only
where the files sit changed.

```
 UI            screens + widgets                 features/*/ui/
   │ reads/calls (Provider)
 State         ChangeNotifier providers           features/*/state/
   │                    ┌──────────────────────┐
   │                    │ Services             │ features/*/services/
   │                    │ notifications,       │ (OS schedule, in-app alarms,
   │                    │ alarms, audio        │  sound, insights, OCR)
   │                    └──────────┬───────────┘
   ▼                               ▼
 Repositories  abstract interfaces, Result-returning   features/*/data/
   │
 Local impl    Local*Repository (db_guard in persistence/)  features/*/data/
   │
 Persistence   Drift DAOs → SQLite                     lib/persistence/local/

 Shared by every feature: lib/domain/, lib/core/, lib/design_system/.
```

- **UI depends on abstractions.** Screens talk to providers and services, never
  to Drift. Providers and services depend on repository *interfaces*, and
  each one has a `Local*` implementation.
- **Fallible operations return `Result`** (`lib/core/result.dart`) instead of
  throwing. `db_guard.dart` converts database exceptions into failures at the
  repository boundary, so a storage error becomes a message, not a crash.
- **State management** is `provider` + `ChangeNotifier`
  ([ADR 0001](decisions/0001-state-management-provider.md)). The schedule
  provider updates the UI optimistically and then persists, and keeps an undo
  stack for task deletes. The stack also handles a `clearDay` action, but
  nothing creates one, because there is no clear-day feature.

## Startup and composition

`lib/main.dart` is the only composition root:

1. Installs error handlers (Flutter and async errors go to the logger).
2. On desktop, configures the window and intercepts close so pending state is
   flushed before exit.
3. `composeDependencies()` opens the database, runs the one-time legacy
   SharedPreferences import, and builds repositories and services. Tests
   inject their own dependencies through this seam
   ([ADR 0003](decisions/0003-database-singleton-and-composition-seam.md)).
4. A `MultiProvider` exposes the providers, the alarm scheduler, the
   notification coordinator and the audio store to the widget tree.

## Persistence

- **Drift over SQLite** ([ADR 0002](decisions/0002-local-persistence-drift-sqlite.md)),
  schema version **14** at the time of writing. Tables: `Tasks`, `DayPlans`,
  `PlanTemplates`, `TemplateActiveDays`, `TemplateTasks`, `Preferences`,
  `TodoItems`, `Purchases`. The authoritative version and the per-version
  migration log are in the doc header of `lib/persistence/local/app_database.dart`.
  Check there rather than trusting this number.
- **Invariants are enforced twice**: in the models and as SQL `CHECK`
  constraints ([ADR 0004](decisions/0004-invariants-in-both-app-and-schema.md)).
- **Migrations never delete rows they cannot convert.** They quarantine them
  instead ([ADR 0005](decisions/0005-quarantine-not-delete-in-migrations.md)).
  Every schema change bumps `schemaVersion` and is tested across the whole
  migration chain.
- The native connection is opened lazily and runs SQLite on a **background
  isolate** (`NativeDatabase.createInBackground`), so queries never block the
  UI thread. Repositories expose Drift streams, so screens update reactively.

```
DayPlan (1) ──< Task (N)              one row per calendar day; rolling 7-day window
PlanTemplate (1) ──< TemplateTask (N)  reusable plans
PlanTemplate (1) ──< TemplateActiveDay  weekdays a plan recurs on
TodoItem                              notes, checklists, timers, alarms (one table, typed)
Purchase                              return windows and warranties; deadlines derived, not stored
Preference                            key–value settings
```

## Time-critical delivery

This is the part that fails silently, so it has the strictest rules:

- **One owner for the OS schedule.** `NotificationCoordinator` computes every
  notification the OS should hold (task reminders *and* alarms) and replaces
  the schedule wholesale, so it cannot drift
  ([ADR 0012](decisions/0012-task-reminders.md)).
- **Alarms have two delivery paths on purpose.** The OS schedule fires with the
  app closed. `AlarmSchedulerService` rings in-app with a dismiss overlay while
  the app is open. Neither path suppresses the other
  ([ADR 0010](decisions/0010-android-first-os-level-alarms.md)).
- **Sample content never fires.** Both paths exclude demo rows
  ([ADR 0014](decisions/0014-demo-data.md)).
- On resume, the schedule is re-checked against the wall clock, and missed
  alarms are reported by name.

## Errors and logging

Errors go to the platform log through `lib/core/logger.dart`, as
structured JSON lines. There is no remote error reporting yet, and that is
still an open product decision
([ADR 0008](decisions/0008-error-reporting-sink.md)).

## Known architectural debt

The feature map's [Findings](features/FEATURE_MAP.md#findings) lists it, and
keeps the list current:
- a dependency tangle centred on the schedule
- persistence depending on feature models through the legacy migration helper
- features with no tests

Fix those there, not by editing this page.
