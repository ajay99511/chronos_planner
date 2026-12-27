import 'package:drift/drift.dart';
import 'package:meta/meta.dart';

import 'package:chronosky/persistence/local/connection/connection.dart';
import 'package:chronosky/persistence/local/tables.dart';
import 'package:chronosky/persistence/local/daos/task_dao.dart';
import 'package:chronosky/persistence/local/daos/day_plan_dao.dart';
import 'package:chronosky/persistence/local/daos/template_dao.dart';
import 'package:chronosky/persistence/local/daos/preference_dao.dart';
import 'package:chronosky/persistence/local/daos/todo_item_dao.dart';
import 'package:chronosky/persistence/local/daos/purchase_dao.dart';
import 'package:chronosky/persistence/local/daos/store_policy_dao.dart';
import 'package:chronosky/persistence/local/daos/receipt_finding_dao.dart';

part 'app_database.g.dart';

/// Main Drift database for Chronos Planner.
///
/// ## Responsibilities:
/// - Singleton database connection management
/// - Schema version control and migrations
/// - DAO factory (provides access to all data access objects)
///
/// ## Schema Version: 13
/// Migration history:
/// - **v1→v2**: Added `sourceTemplateId` to tasks, `activeDays` to templates
/// - **v2→v3**: Added `TodoItems` table
/// - **v3→v4**: Added energy/cost fields to tasks and template tasks
/// - **v4→v5**: Added itemType/durationMinutes/checklistJson/audioFilePath to TodoItems
/// - **v5→v6**: Cleanup of legacy columns from partial v5 migrations
/// - **v6→v7**: Added `updatedAt` to TodoItems (backfilled from createdAt)
/// - **v7→v8**: Merged duplicate DayPlans rows, made `day_plans.date` unique,
///   added `scheduledAt`/`enabled` to TodoItems for alarms
/// - **v8→v9**: Swept rows orphaned while `PRAGMA foreign_keys` was off (see
///   [_sweepOrphans]); enforcement is now enabled in `beforeOpen`
/// - **v9→v10**: Added SQL CHECK constraints to task title, clock times and
///   costs (see [_quarantineInvalidTaskRows]); rows that violate them are
///   moved aside rather than blocking the upgrade
/// - **v10→v11**: Added `reminderEnabled`/`reminderLeadMinutes` to tasks and
///   template tasks, with a CHECK on the lead time. The ALTERs run *first* in
///   [migration], ahead of every other step — `TableMigration` rebuilds from
///   the current Dart definition, so a column added after the v5 and v10
///   rebuilds has no source to copy from. Any future additive column goes in
///   the same place
/// - **v11→v12**: Added `isDemo` to todo items and plan templates, so sample
///   content can be hidden and shown without being destroyed
/// - **v12→v13**: Added the `Purchases` table for return and warranty
///   deadlines. A new table, so it is created rather than rebuilt and is not
///   exposed to the `TableMigration` ordering hazard described at v11
/// - **v13→v14**: Added `reminderStyle`/`reminderSound` to tasks and template
///   tasks, and `repeatDays`/`timerEndsAt`/`timerRemainingSeconds` to todo
///   items (ADR 0017). Additive and defaulted, added at the top of
///   [migration] with v11 and v12
/// - **v14→v15**: Added `receiptId`, `orderNumber`, `quantity` and
///   `priceCents` to purchases, so one receipt can hold several products
///   (ADR 0015 amendment). Additive; placed after the v13 step that creates
///   the table
/// - **v15→v16**: Added `endReminderEnabled`/`endReminderLeadMinutes` to
///   tasks and template tasks, for a reminder before a task ends. Additive,
///   defaulted off, column-level CHECKs; added at the top with v11 and v14
/// - **v16→v17**: Purchases store the warranty as `warrantyAmount` plus
///   `warrantyUnit` (day, month or year) instead of `warrantyMonths`, so "90
///   days" and "2 years" are exact, and gain `seller` (plan 0003). A rebuild:
///   the old column and the table CHECKs naming it must go, and SQLite cannot
///   drop a CHECK. Existing warranties become the same number of months, so
///   every deadline is unchanged
/// - **v17→v18**: Added the `StorePolicies` table, for return windows and
///   warranties the user confirmed per store or seller (plan 0003). A new
///   table, created rather than rebuilt
/// - **v18→v19**: Added `ReceiptFindings`, one anonymous record per
///   confirmed import (counts and policy numbers, no names or prices), and
///   `SuggestionDismissals` (plan 0003, ADR 0023). New tables
///
/// ## Tables:
/// | Table | Purpose |
/// |-------|---------|
/// | [Tasks] | Individual scheduled tasks |
/// | [DayPlans] | Day containers (7 per week) |
/// | [PlanTemplates] | Reusable plan templates |
/// | [TemplateTasks] | Tasks belonging to templates |
/// | [Preferences] | Key-value store |
/// | [TodoItems] | Standalone todo tasks |
/// | [Purchases] | Receipt items: return windows and warranties |
/// | [StorePolicies] | Return windows and warranties confirmed per store or seller |
/// | [ReceiptFindings] | Anonymous record of what each imported receipt had |
/// | [SuggestionDismissals] | Policy suggestions the user turned down |
///
/// ## Usage:
/// ```dart
/// // Get singleton instance
/// final db = AppDatabase.instance;
///
/// // Access DAOs
/// final tasks = await db.taskDao.getTasksForDay(dayPlanId);
/// await db.dayPlanDao.insertDayPlan(plan);
/// ```
///
/// ## Storage Location:
/// Platform-specific documents directory:
/// - Windows: `C:\Users\<user>\AppData\Roaming\...`
/// - macOS: `~/Library/Application Support/...`
/// - Linux: `~/.local/share/...`
/// Database file: `chronos_planner.sqlite`
@DriftDatabase(
  tables: [
    Tasks,
    DayPlans,
    PlanTemplates,
    TemplateActiveDays,
    TemplateTasks,
    Preferences,
    TodoItems,
    Purchases,
    StorePolicies,
    ReceiptFindings,
    SuggestionDismissals,
  ],
  daos: [
    TaskDao,
    DayPlanDao,
    TemplateDao,
    PreferenceDao,
    TodoItemDao,
    PurchaseDao,
    StorePolicyDao,
    ReceiptFindingDao,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase._() : super(openConnection());

  /// A connection of its own, for a background job's isolate, which cannot
  /// share the app's and closes this one when it is done. Not [instance],
  /// which would hand a later job in the same engine a closed database.
  AppDatabase.separateConnection() : super(openConnection());

  @visibleForTesting
  AppDatabase.forTesting(DatabaseConnection super.connection);

  static AppDatabase? _instance;

  /// Singleton accessor. Lazily initializes on first access.
  static AppDatabase get instance {
    _instance ??= AppDatabase._();
    return _instance!;
  }

  @override
  int get schemaVersion => 19;

  /// Tables whose child rows could be orphaned while foreign keys were off,
  /// paired with the parent they must reference.
  ///
  /// `(child table, child column, parent table, parent column)`.
  ///
  /// These identifiers are interpolated into SQL by [_sweepOrphans] because
  /// SQL cannot parameterize table or column names. That is safe only because
  /// this list is a private compile-time constant — never widen it to accept
  /// runtime input.
  static const List<(String, String, String, String)> _childToParent = [
    ('tasks', 'day_plan_id', 'day_plans', 'id'),
    ('template_tasks', 'template_id', 'plan_templates', 'id'),
    ('template_active_days', 'template_id', 'plan_templates', 'id'),
  ];

  /// Removes rows whose parent no longer exists.
  ///
  /// `ON DELETE CASCADE` was declared from schema v5 but never enforced,
  /// because SQLite defaults `PRAGMA foreign_keys` to OFF per connection and
  /// nothing turned it on. Any delete performed before v9 therefore left its
  /// children behind. Enabling enforcement does not clean those up — SQLite
  /// only validates rows it touches — so they are swept once here.
  ///
  /// Orphans are copied to `<table>_orphaned_v8` before deletion. They are
  /// unreachable by the app (every read joins through the missing parent), but
  /// they are still user-authored rows, so the removal stays reversible.
  Future<void> _sweepOrphans() async {
    Future<bool> tableExists(String name) async {
      final result = await customSelect(
        "SELECT COUNT(*) AS cnt FROM sqlite_master WHERE type='table' AND name=?",
        variables: [Variable.withString(name)],
      ).getSingle();
      return result.read<int>('cnt') > 0;
    }

    for (final (child, childCol, parent, parentCol) in _childToParent) {
      // A partially-built schema is normal here: onUpgrade steps are gated on
      // `from` alone, so this runs against databases that predate some of
      // these tables. Matches the existence checks in the v5 and v8 steps.
      if (!await tableExists(child) || !await tableExists(parent)) continue;

      final orphanFilter = '$childCol NOT IN (SELECT $parentCol FROM $parent)';

      final count = await customSelect(
        'SELECT COUNT(*) AS cnt FROM $child WHERE $orphanFilter',
      ).getSingle();
      if (count.read<int>('cnt') == 0) continue;

      await customStatement(
        'CREATE TABLE IF NOT EXISTS ${child}_orphaned_v8 '
        'AS SELECT * FROM $child WHERE $orphanFilter',
      );
      await customStatement('DELETE FROM $child WHERE $orphanFilter');
    }
  }

  /// Columns guarded by the v10 CHECK constraints, per table.
  ///
  /// The predicate matches rows that would *violate* the new constraints, so
  /// they can be moved aside before the table is rebuilt with them.
  static const List<(String, String)> _taskLikeTables = [
    ('tasks', 'actual_cost'),
    ('template_tasks', ''),
  ];

  /// Columns the v10 constraints reference.
  static const List<String> _constrainedColumns = [
    'title',
    'start_time',
    'end_time',
    'estimated_cost',
  ];

  /// Whether [table] exists and carries every column v10 constrains.
  ///
  /// onUpgrade branches are gated on `from` alone, so every v10 step also runs
  /// against schemas that predate some of these columns. Both the quarantine
  /// and the table rebuild have to tolerate that.
  Future<bool> _isConstrainable(String table) async {
    final cols = await customSelect('PRAGMA table_info($table)').get();
    final names = cols.map((c) => c.read<String>('name')).toSet();
    return names.containsAll(_constrainedColumns);
  }

  /// Moves rows that the v10 constraints would reject into
  /// `<table>_invalid_v9`, so the upgrade cannot fail on historical data.
  ///
  /// Adding a CHECK constraint in SQLite means rebuilding the table and copying
  /// every row; a single violating row would abort that copy and leave the app
  /// unable to open its own database. Since validation only reached the write
  /// path in a later version, rows written by earlier builds may well violate
  /// it — an empty title, or a time like "9:00" that the old asserts let
  /// through in release. Quarantining keeps the data recoverable instead of
  /// choosing between deleting it and refusing to start.
  Future<int> _quarantineInvalidTaskRows() async {
    var moved = 0;
    for (final (table, extraCostColumn) in _taskLikeTables) {
      if (!await _isConstrainable(table)) continue;

      final costChecks = [
        'estimated_cost < 0.0',
        if (extraCostColumn.isNotEmpty) '$extraCostColumn < 0.0',
      ].join(' OR ');

      final invalid = 'length(title) NOT BETWEEN 1 AND 200'
          " OR start_time NOT GLOB '[0-2][0-9]:[0-5][0-9]'"
          " OR start_time > '23:59'"
          " OR end_time NOT GLOB '[0-2][0-9]:[0-5][0-9]'"
          " OR end_time > '23:59'"
          ' OR $costChecks';

      final count = await customSelect(
        'SELECT COUNT(*) AS cnt FROM $table WHERE $invalid',
      ).getSingle();
      final found = count.read<int>('cnt');
      if (found == 0) continue;

      await customStatement(
        'CREATE TABLE IF NOT EXISTS ${table}_invalid_v9 '
        'AS SELECT * FROM $table WHERE $invalid',
      );
      await customStatement('DELETE FROM $table WHERE $invalid');
      moved += found;
    }
    return moved;
  }

  /// Columns the v11 reminder step adds, with the SQL to add each.
  static const Map<String, String> _reminderColumns = {
    'reminder_enabled': 'INTEGER NOT NULL DEFAULT 0',
    'reminder_lead_minutes': 'INTEGER NOT NULL DEFAULT 10',
  };

  /// Adds the v11 reminder columns to [table] if they are not already there.
  Future<void> _addReminderColumns(String table) async {
    for (final (name, definition) in _reminderColumns.entries.map(
      (e) => (e.key, e.value),
    )) {
      await _addColumnIfMissing(table, name, definition);
    }
  }

  /// Adds one column to [table] unless it is already present.
  ///
  /// Existence-checked rather than assumed, matching every step from v2
  /// onwards: a database interrupted mid-upgrade is a real shape, and a
  /// duplicate ADD COLUMN aborts the whole migration.
  ///
  /// [name] and [definition] are interpolated into SQL because SQL cannot
  /// parameterize identifiers. Safe only because every caller passes a
  /// compile-time literal — never widen this to accept runtime input.
  Future<void> _addColumnIfMissing(
    String table,
    String name,
    String definition,
  ) async {
    final cols = await customSelect('PRAGMA table_info($table)').get();
    // Empty means the table does not exist. An ALTER against a missing table
    // aborts the whole migration and leaves the app unable to open its own
    // database — too high a price for an assumption.
    if (cols.isEmpty) return;
    final names = cols.map((c) => c.read<String>('name')).toSet();
    if (names.contains(name)) return;
    await customStatement('ALTER TABLE $table ADD COLUMN $name $definition');
  }

  /// Whether [table] exists and has a column called [name].
  ///
  /// [table] is interpolated into SQL for the reason [_addColumnIfMissing]
  /// gives; callers pass literals only.
  Future<bool> _hasColumn(String table, String name) async {
    final cols = await customSelect('PRAGMA table_info($table)').get();
    return cols.any((c) => c.read<String>('name') == name);
  }

  /// Whether [table] carries both v11 reminder columns.
  Future<bool> _hasReminderColumns(String table) async {
    final cols = await customSelect('PRAGMA table_info($table)').get();
    final names = cols.map((c) => c.read<String>('name')).toSet();
    return names.containsAll(_reminderColumns.keys);
  }

  /// Counts tasks still attached to a `day_plans` row that the v8 duplicate
  /// merge is about to delete.
  ///
  /// The merge reparents tasks onto the surviving row per date and then drops
  /// the duplicates. This is the invariant that has to hold in between: once
  /// reparenting is done, nothing may still point at a doomed row. A non-zero
  /// result means the delete would strand user data.
  @visibleForTesting
  Future<int> tasksStrandedByMerge() async {
    final row = await customSelect(
      'SELECT COUNT(*) AS cnt FROM tasks WHERE day_plan_id IN ('
      '  SELECT id FROM day_plans WHERE rowid NOT IN ('
      '    SELECT MIN(rowid) FROM day_plans GROUP BY date'
      '  )'
      ')',
    ).getSingle();
    return row.read<int>('cnt');
  }

  /// Every song a task or plan task's ringing reminder points at, so the
  /// startup sound sweep does not delete one in use.
  Future<Set<String>> referencedReminderSounds() async {
    final rows = await customSelect(
      "SELECT reminder_sound AS s FROM tasks WHERE reminder_sound != '' "
      'UNION '
      "SELECT reminder_sound AS s FROM template_tasks WHERE reminder_sound != ''",
    ).get();
    return {for (final row in rows) row.read<String>('s')};
  }

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
        },
        // SQLite defaults `foreign_keys` to OFF on every connection, which
        // silently turns the ON DELETE CASCADE clauses in tables.dart into
        // no-ops. Set here rather than in onUpgrade because migrations run
        // inside a transaction (the pragma is a no-op there) and because
        // TableMigration's create-copy-drop-rename cycle would trip the
        // constraints it is in the middle of rebuilding.
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
        onUpgrade: (m, from, to) async {
          // ── v11 columns, added first, deliberately out of version order ──
          //
          // `TableMigration` rebuilds a table from the **current** Dart
          // definition, which now declares these two columns. The v5 and v10
          // steps both rebuild `tasks` and `template_tasks`, so adding the
          // columns after them left those rebuilds copying into a shape whose
          // reminder columns had no source — and the copy died on drift's
          // generated `CHECK (reminder_enabled IN (0, 1))`.
          //
          // Adding them before anything else makes every later rebuild a
          // straight column-for-column copy. The step is still gated on the
          // version that introduced it, and the ALTERs are existence-checked,
          // so a database that already has them is untouched.
          //
          // The same hazard applies to any future additive column: add it
          // here, not at the bottom.
          if (from < 11) {
            // Purely additive: two columns with defaults on both task tables,
            // so no existing row changes meaning and nothing needs
            // quarantining. `template_tasks` gets them too, or applying a
            // plan would silently drop the reminders set on it.
            await _addReminderColumns('tasks');
            await _addReminderColumns('template_tasks');
          }
          if (from < 14) {
            // Alarms and reminders (ADR 0017). Additive, defaulted, and
            // added up here with the v11 and v12 columns for the same reason:
            // the v5 and v10 rebuilds copy into the current Dart shape, and a
            // column without a source would fail them.
            for (final table in ['tasks', 'template_tasks']) {
              await _addColumnIfMissing(
                table,
                'reminder_style',
                "TEXT NOT NULL DEFAULT 'notify'",
              );
              await _addColumnIfMissing(
                table,
                'reminder_sound',
                "TEXT NOT NULL DEFAULT ''",
              );
            }
            await _addColumnIfMissing(
              'todo_items',
              'repeat_days',
              'INTEGER NOT NULL DEFAULT 0',
            );
            await _addColumnIfMissing('todo_items', 'timer_ends_at', 'INTEGER');
            await _addColumnIfMissing(
              'todo_items',
              'timer_remaining_seconds',
              'INTEGER',
            );
          }
          if (from < 16) {
            // End-of-task reminders. Additive and defaulted (off, "when it
            // ends"), and up here with the other reminder columns because the
            // v5 and v10 rebuilds copy into the current Dart shape. The
            // definitions repeat what drift generates for tables.dart, CHECKs
            // included, so an upgraded table matches a fresh one.
            for (final table in ['tasks', 'template_tasks']) {
              await _addColumnIfMissing(
                table,
                'end_reminder_enabled',
                'INTEGER NOT NULL DEFAULT 0 '
                    'CHECK ("end_reminder_enabled" IN (0, 1))',
              );
              await _addColumnIfMissing(
                table,
                'end_reminder_lead_minutes',
                'INTEGER NOT NULL DEFAULT 0 '
                    'CHECK (end_reminder_lead_minutes BETWEEN 0 AND 1440)',
              );
            }
          }
          if (from < 12) {
            // Demo-data flag. Also additive, and also added here rather than
            // at the bottom, for the reason above.
            //
            // Not on `tasks`: a task created by applying a demo plan is the
            // user's own schedule, and must not vanish when demo data is
            // switched off. The flag marks sample *content* — library plans
            // and workspace items — not what the user did with it.
            await _addColumnIfMissing(
              'todo_items',
              'is_demo',
              'INTEGER NOT NULL DEFAULT 0',
            );
            await _addColumnIfMissing(
              'plan_templates',
              'is_demo',
              'INTEGER NOT NULL DEFAULT 0',
            );
          }

          if (from < 2) {
            final taskCols =
                await customSelect('PRAGMA table_info(tasks)').get();
            final taskColNames =
                taskCols.map((c) => c.read<String>('name')).toSet();
            if (!taskColNames.contains('source_template_id')) {
              await customStatement(
                "ALTER TABLE tasks ADD COLUMN source_template_id TEXT NOT NULL DEFAULT ''",
              );
            }

            final tmplCols =
                await customSelect('PRAGMA table_info(plan_templates)').get();
            final tmplColNames =
                tmplCols.map((c) => c.read<String>('name')).toSet();
            if (!tmplColNames.contains('active_days')) {
              await customStatement(
                "ALTER TABLE plan_templates ADD COLUMN active_days TEXT NOT NULL DEFAULT ''",
              );
            }
          }
          if (from < 3) {
            // Use customStatement to check existence before creating
            final existing = await customSelect(
              "SELECT COUNT(*) as cnt FROM sqlite_master WHERE type='table' AND name='todo_items'",
            ).get();
            if ((existing.first.read<int>('cnt')) == 0) {
              await m.createTable(todoItems);
            }
          }
          if (from < 4) {
            // Check existing columns before adding to handle partially-migrated DBs
            final taskCols =
                await customSelect('PRAGMA table_info(tasks)').get();
            final taskColNames =
                taskCols.map((c) => c.read<String>('name')).toSet();

            if (!taskColNames.contains('energy_level')) {
              await customStatement(
                "ALTER TABLE tasks ADD COLUMN energy_level TEXT NOT NULL DEFAULT 'medium'",
              );
            }
            if (!taskColNames.contains('estimated_cost')) {
              await customStatement(
                'ALTER TABLE tasks ADD COLUMN estimated_cost REAL NOT NULL DEFAULT 0.0',
              );
            }
            if (!taskColNames.contains('actual_cost')) {
              await customStatement(
                'ALTER TABLE tasks ADD COLUMN actual_cost REAL NOT NULL DEFAULT 0.0',
              );
            }

            final tmplCols =
                await customSelect('PRAGMA table_info(template_tasks)').get();
            final tmplColNames =
                tmplCols.map((c) => c.read<String>('name')).toSet();

            if (!tmplColNames.contains('energy_level')) {
              await customStatement(
                "ALTER TABLE template_tasks ADD COLUMN energy_level TEXT NOT NULL DEFAULT 'medium'",
              );
            }
            if (!tmplColNames.contains('estimated_cost')) {
              await customStatement(
                'ALTER TABLE template_tasks ADD COLUMN estimated_cost REAL NOT NULL DEFAULT 0.0',
              );
            }
          }
          if (from < 5) {
            // Helper to check if a table exists
            Future<bool> tableExists(String name) async {
              final result = await customSelect(
                "SELECT COUNT(*) as cnt FROM sqlite_master WHERE type='table' AND name=?",
                variables: [Variable.withString(name)],
              ).get();
              return (result.first.read<int>('cnt')) > 0;
            }

            // Helper to check if a column exists in a table
            Future<Set<String>> getColumnNames(String tableName) async {
              final cols =
                  await customSelect('PRAGMA table_info($tableName)').get();
              return cols.map((c) => c.read<String>('name')).toSet();
            }

            // Helper to check if an index exists
            Future<bool> indexExists(String name) async {
              final result = await customSelect(
                "SELECT COUNT(*) as cnt FROM sqlite_master WHERE type='index' AND name=?",
                variables: [Variable.withString(name)],
              ).get();
              return (result.first.read<int>('cnt')) > 0;
            }

            // 1. Create junction table (if not already created by a previous failed attempt)
            if (!await tableExists('template_active_days')) {
              await m.createTable(templateActiveDays);
            }

            // 2. Migrate active_days data from plan_templates (if column still exists)
            final ptCols = await getColumnNames('plan_templates');
            if (ptCols.contains('active_days')) {
              final templates = await customSelect(
                'SELECT id, active_days FROM plan_templates',
              ).get();
              for (final row in templates) {
                final id = row.read<String>('id');
                final activeDaysStr = row.read<String>('active_days');
                if (activeDaysStr.isNotEmpty) {
                  final indices = activeDaysStr
                      .split(',')
                      .map((e) => int.tryParse(e.trim()))
                      .whereType<int>()
                      .where((d) => d >= 0 && d <= 6);
                  for (final dayIndex in indices) {
                    // Use INSERT OR IGNORE to handle duplicates from retries
                    await customStatement(
                      'INSERT OR IGNORE INTO template_active_days (template_id, day_index) VALUES (?, ?)',
                      [id, dayIndex],
                    );
                  }
                }
              }

              // 3. Drop active_days from PlanTemplates
              // ignore: experimental_member_use
              await m.alterTable(TableMigration(planTemplates));
            }

            // 4. Remove date_str and day_of_week from DayPlans (if they still exist)
            final dpCols = await getColumnNames('day_plans');
            if (dpCols.contains('date_str') || dpCols.contains('day_of_week')) {
              // ignore: experimental_member_use
              await m.alterTable(TableMigration(dayPlans));
            }

            // 5. Recreate tasks and template_tasks with ON DELETE CASCADE
            // (alterTable is safe to re-run — it creates new, copies, drops old, renames)
            // ignore: experimental_member_use
            await m.alterTable(TableMigration(tasks));
            // ignore: experimental_member_use
            await m.alterTable(TableMigration(templateTasks));

            // 6. Create indexes (only if they don't already exist)
            if (!await indexExists('idx_tasks_day_plan_id')) {
              await m.createIndex(idxTasksDayPlanId);
            }
            if (!await indexExists('idx_template_tasks_template_id')) {
              await m.createIndex(idxTemplateTasksTemplateId);
            }
            if (!await indexExists('idx_day_plans_week_key')) {
              await m.createIndex(idxDayPlansWeekKey);
            }
            if (!await indexExists('idx_day_plans_date')) {
              await m.createIndex(idxDayPlansDate);
            }

            // 7. Ensure TodoItems has all v5 columns
            final todoColNames = await getColumnNames('todo_items');

            if (!todoColNames.contains('item_type')) {
              await customStatement(
                "ALTER TABLE todo_items ADD COLUMN item_type TEXT NOT NULL DEFAULT 'note'",
              );
            }
            if (!todoColNames.contains('duration_minutes')) {
              await customStatement(
                'ALTER TABLE todo_items ADD COLUMN duration_minutes INTEGER NOT NULL DEFAULT 0',
              );
            }
            if (!todoColNames.contains('checklist_json')) {
              await customStatement(
                "ALTER TABLE todo_items ADD COLUMN checklist_json TEXT NOT NULL DEFAULT ''",
              );
            }
            if (!todoColNames.contains('audio_file_path')) {
              await customStatement(
                "ALTER TABLE todo_items ADD COLUMN audio_file_path TEXT NOT NULL DEFAULT ''",
              );
            }
          }
          if (from < 6) {
            // Forcefully clean up any legacy columns that survived v5 due to partial migrations or skipped version bumps
            Future<Set<String>> getColumnNames(String tableName) async {
              final cols =
                  await customSelect('PRAGMA table_info($tableName)').get();
              return cols.map((c) => c.read<String>('name')).toSet();
            }

            // Clean day_plans
            final dpCols = await getColumnNames('day_plans');
            if (dpCols.contains('date_str') || dpCols.contains('day_of_week')) {
              // ignore: experimental_member_use
              await m.alterTable(TableMigration(dayPlans));
            }

            // Clean plan_templates
            final ptCols = await getColumnNames('plan_templates');
            if (ptCols.contains('active_days')) {
              // ignore: experimental_member_use
              await m.alterTable(TableMigration(planTemplates));
            }
          }
          if (from < 7) {
            final todoCols =
                await customSelect('PRAGMA table_info(todo_items)').get();
            final todoColNames =
                todoCols.map((c) => c.read<String>('name')).toSet();
            if (!todoColNames.contains('updated_at')) {
              // SQLite forbids non-constant defaults in ADD COLUMN, so add
              // with 0 and backfill from created_at.
              await customStatement(
                'ALTER TABLE todo_items ADD COLUMN updated_at INTEGER NOT NULL DEFAULT 0',
              );
              await customStatement(
                'UPDATE todo_items SET updated_at = created_at',
              );
            }
          }
          if (from < 8) {
            Future<bool> tableExists(String name) async {
              final result = await customSelect(
                "SELECT COUNT(*) as cnt FROM sqlite_master WHERE type='table' AND name=?",
                variables: [Variable.withString(name)],
              ).get();
              return (result.first.read<int>('cnt')) > 0;
            }

            // Historically nothing stopped two day_plans rows from sharing a
            // date; when that happened only one was ever read back, so tasks
            // attached to the others silently disappeared. Merge duplicates
            // into the oldest row per date, then enforce uniqueness.
            if (await tableExists('day_plans') && await tableExists('tasks')) {
              // Snapshot both tables before a destructive, non-reversible
              // merge. Cheap — day_plans holds roughly seven rows per week —
              // and it is the only route back if the reparenting below turns
              // out to be wrong on a shape we have not seen.
              await customStatement(
                'CREATE TABLE IF NOT EXISTS day_plans_backup_v7 '
                'AS SELECT * FROM day_plans',
              );
              await customStatement(
                'CREATE TABLE IF NOT EXISTS tasks_backup_v7 '
                'AS SELECT * FROM tasks',
              );

              await customStatement(
                'UPDATE tasks SET day_plan_id = ('
                '  SELECT dp_keep.id FROM day_plans dp_keep'
                '  WHERE dp_keep.date = ('
                '    SELECT dp.date FROM day_plans dp WHERE dp.id = tasks.day_plan_id'
                '  )'
                '  ORDER BY dp_keep.rowid LIMIT 1'
                ') WHERE day_plan_id IN ('
                '  SELECT id FROM day_plans WHERE rowid NOT IN ('
                '    SELECT MIN(rowid) FROM day_plans GROUP BY date'
                '  )'
                ')',
              );

              // Fail closed: refuse to delete rows that still own tasks
              // rather than silently dropping the user's schedule. Should be
              // unreachable — the reparent above covers every duplicate — so
              // reaching it means the merge does not understand the data.
              final stranded = await tasksStrandedByMerge();
              if (stranded > 0) {
                throw StateError(
                  'v8 migration aborted: $stranded task(s) still reference a '
                  'duplicate day_plans row after reparenting. No rows were '
                  'deleted; the pre-migration state is preserved in '
                  'day_plans_backup_v7 and tasks_backup_v7.',
                );
              }

              await customStatement(
                'DELETE FROM day_plans WHERE rowid NOT IN ('
                '  SELECT MIN(rowid) FROM day_plans GROUP BY date'
                ')',
              );
              await customStatement('DROP INDEX IF EXISTS idx_day_plans_date');
              await m.createIndex(idxDayPlansDate);
            }

            if (await tableExists('todo_items')) {
              final todoCols =
                  await customSelect('PRAGMA table_info(todo_items)').get();
              final todoColNames =
                  todoCols.map((c) => c.read<String>('name')).toSet();
              if (!todoColNames.contains('scheduled_at')) {
                await customStatement(
                  'ALTER TABLE todo_items ADD COLUMN scheduled_at INTEGER',
                );
              }
              if (!todoColNames.contains('enabled')) {
                await customStatement(
                  'ALTER TABLE todo_items ADD COLUMN enabled INTEGER NOT NULL DEFAULT 1',
                );
              }
            }
          }
          if (from < 9) {
            // Clears the backlog left by v5–v8 deletes that ran without
            // foreign key enforcement. Safe to re-run: the sweep is a no-op
            // once no orphans remain.
            await _sweepOrphans();
          }
          if (from < 10) {
            // Rebuild both task tables so their CHECK constraints exist in
            // SQL. Violating rows are moved aside first, or the copy would
            // abort and leave the database unopenable.
            await _quarantineInvalidTaskRows();

            if (await _isConstrainable('tasks')) {
              // ignore: experimental_member_use
              await m.alterTable(TableMigration(tasks));
            }
            if (await _isConstrainable('template_tasks')) {
              // ignore: experimental_member_use
              await m.alterTable(TableMigration(templateTasks));
            }
          }
          if (from == 10) {
            // ADD COLUMN cannot attach a table-level CHECK, so
            // `CHECK (reminder_lead_minutes BETWEEN 0 AND 1440)` would exist
            // only for fresh installs. Rebuilding puts it in SQL for upgraded
            // databases too, which is ADR 0004's whole point.
            //
            // Exactly `== 10`, not `< 11`: anything older went through the
            // rebuild above, which already produced the current shape. Safe
            // without a quarantine pass either way — every row was just given
            // the default 10.
            if (await _hasReminderColumns('tasks')) {
              // ignore: experimental_member_use
              await m.alterTable(TableMigration(tasks));
            }
            if (await _hasReminderColumns('template_tasks')) {
              // ignore: experimental_member_use
              await m.alterTable(TableMigration(templateTasks));
            }
          }
          if (from < 13) {
            // A new table, so there is nothing to copy and no ordering hazard.
            // Existence-checked like the v3 step, so a re-run after a
            // half-applied upgrade is a no-op rather than an error.
            final existing = await customSelect(
              'SELECT COUNT(*) AS cnt FROM sqlite_master '
              "WHERE type='table' AND name='purchases'",
            ).getSingle();
            if (existing.read<int>('cnt') == 0) {
              await m.createTable(purchases);
            }
          }
          if (from < 15) {
            // Receipts with several products (ADR 0015 amendment). After the
            // v13 step, not with the columns at the top: nothing rebuilds
            // `purchases`, and a table the v13 step just created already has
            // these columns, which the existence check skips. Column-level
            // CHECKs, as an ALTER cannot add table ones; they state the same
            // rules as tables.dart.
            await _addColumnIfMissing('purchases', 'receipt_id', 'TEXT NULL');
            await _addColumnIfMissing(
              'purchases',
              'order_number',
              "TEXT NOT NULL DEFAULT '' CHECK (length(order_number) <= 64)",
            );
            await _addColumnIfMissing(
              'purchases',
              'quantity',
              'INTEGER NOT NULL DEFAULT 1 CHECK (quantity BETWEEN 1 AND 999)',
            );
            await _addColumnIfMissing(
              'purchases',
              'price_cents',
              'INTEGER NULL '
                  'CHECK (price_cents IS NULL '
                  'OR price_cents BETWEEN 0 AND 100000000)',
            );
          }
          if (from < 17) {
            // Warranty as a length and unit, and the seller (plan 0003). A
            // rebuild rather than ALTERs: `warranty_months` and the table
            // CHECKs that name it must go, and SQLite cannot drop a CHECK.
            // After the v15 step, so the rebuild copies a complete table.
            // Skipped when the old column is absent: a table the v13 step
            // just created already has the v17 shape.
            //
            // No quarantine: every row that met the old CHECKs (warranty 1 to
            // 240 months; a window or a warranty) meets the new ones as the
            // same number of months.
            if (await _hasColumn('purchases', 'warranty_months')) {
              await m.alterTable(
                // ignore: experimental_member_use
                TableMigration(
                  purchases,
                  columnTransformer: {
                    purchases.warrantyAmount:
                        const CustomExpression<int>('warranty_months'),
                    purchases.warrantyUnit: const CustomExpression<String>(
                      'CASE WHEN warranty_months IS NULL THEN NULL '
                      "ELSE 'month' END",
                    ),
                  },
                  newColumns: [purchases.seller],
                ),
              );
            }
          }
          if (from < 18) {
            // A new table: nothing to copy. Existence-checked like the v13
            // step, so a re-run after a half-applied upgrade is a no-op.
            final existing = await customSelect(
              'SELECT COUNT(*) AS cnt FROM sqlite_master '
              "WHERE type='table' AND name='store_policies'",
            ).getSingle();
            if (existing.read<int>('cnt') == 0) {
              await m.createTable(storePolicies);
            }
          }
          if (from < 19) {
            // New tables: nothing to copy. Existence-checked, as at v18.
            for (final (String name, TableInfo<Table, dynamic> table) in [
              ('receipt_findings', receiptFindings),
              ('suggestion_dismissals', suggestionDismissals),
            ]) {
              final existing = await customSelect(
                'SELECT COUNT(*) AS cnt FROM sqlite_master '
                "WHERE type='table' AND name=?",
                variables: [Variable.withString(name)],
              ).getSingle();
              if (existing.read<int>('cnt') == 0) await m.createTable(table);
            }
          }
        },
      );
}
