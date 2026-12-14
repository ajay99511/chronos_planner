import 'package:chronosky/persistence/local/app_database.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Schema Migration', () {
    test('v4 to v5 migration', () async {
      final executor = NativeDatabase.memory();

      // Manually open to run initial setup without drift's MigrationStrategy
      await executor.ensureOpen(_FakeUser());

      // Setup v4 state manually
      await executor.runCustom('''
        CREATE TABLE day_plans (
          id TEXT NOT NULL PRIMARY KEY,
          date_str TEXT NOT NULL,
          day_of_week TEXT NOT NULL,
          date INTEGER NOT NULL,
          week_key TEXT NOT NULL
        );
      ''');

      await executor.runCustom('''
        CREATE TABLE plan_templates (
          id TEXT NOT NULL PRIMARY KEY,
          name TEXT NOT NULL,
          description TEXT NOT NULL DEFAULT '',
          active_days TEXT NOT NULL DEFAULT ''
        );
      ''');

      await executor.runCustom('''
        CREATE TABLE tasks (
          id TEXT NOT NULL PRIMARY KEY,
          title TEXT NOT NULL,
          description TEXT NOT NULL DEFAULT '',
          start_time TEXT NOT NULL,
          end_time TEXT NOT NULL,
          type TEXT NOT NULL,
          priority TEXT NOT NULL DEFAULT 'medium',
          energy_level TEXT NOT NULL DEFAULT 'medium',
          estimated_cost REAL NOT NULL DEFAULT 0.0,
          actual_cost REAL NOT NULL DEFAULT 0.0,
          completed INTEGER NOT NULL DEFAULT 0,
          day_plan_id TEXT NOT NULL REFERENCES day_plans (id),
          source_template_id TEXT NOT NULL DEFAULT ''
        );
      ''');

      await executor.runCustom('''
        CREATE TABLE template_tasks (
          id TEXT NOT NULL PRIMARY KEY,
          template_id TEXT NOT NULL REFERENCES plan_templates (id),
          title TEXT NOT NULL,
          description TEXT NOT NULL DEFAULT '',
          start_time TEXT NOT NULL,
          end_time TEXT NOT NULL,
          type TEXT NOT NULL,
          priority TEXT NOT NULL DEFAULT 'medium',
          energy_level TEXT NOT NULL DEFAULT 'medium',
          estimated_cost REAL NOT NULL DEFAULT 0.0
        );
      ''');

      await executor.runCustom('''
        CREATE TABLE todo_items (
          id TEXT NOT NULL PRIMARY KEY,
          title TEXT NOT NULL,
          description TEXT NOT NULL DEFAULT '',
          completed INTEGER NOT NULL DEFAULT 0,
          created_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now') * 1000)
        );
      ''');

      // Seed v4 data
      await executor.runCustom(
        'INSERT INTO plan_templates (id, name, active_days) VALUES (?, ?, ?)',
        ['t1', 'Template 1', '0, 2, 4'],
      );
      await executor.runCustom(
        'INSERT INTO day_plans (id, date_str, day_of_week, date, week_key) VALUES (?, ?, ?, ?, ?)',
        [
          'd1',
          'Feb 10',
          'Monday',
          DateTime(2026, 2, 10).millisecondsSinceEpoch,
          '2026-W07',
        ],
      );

      // Now use TestDatabase to run the migration
      final database = TestDatabase(executor);

      // Run migration
      final m = database.createMigrator();
      await database.migration.onUpgrade(m, 4, 5);

      // Verify TemplateActiveDays
      final activeDays = await database
          .customSelect('SELECT * FROM template_active_days')
          .get();
      expect(activeDays.length, 3);
      final days = activeDays.map((row) => row.read<int>('day_index')).toSet();
      expect(days, {0, 2, 4});

      // Check PlanTemplates columns
      final templateInfo = await database
          .customSelect('PRAGMA table_info(plan_templates)')
          .get();
      final templateCols =
          templateInfo.map((c) => c.read<String>('name')).toSet();
      expect(templateCols.contains('active_days'), isFalse);

      // Check DayPlans columns
      final dayPlanInfo =
          await database.customSelect('PRAGMA table_info(day_plans)').get();
      final dayPlanCols =
          dayPlanInfo.map((c) => c.read<String>('name')).toSet();
      expect(dayPlanCols.contains('date_str'), isFalse);
      expect(dayPlanCols.contains('day_of_week'), isFalse);

      // Check TodoItems columns
      final todoInfo =
          await database.customSelect('PRAGMA table_info(todo_items)').get();
      final todoCols = todoInfo.map((c) => c.read<String>('name')).toSet();
      expect(
          todoCols,
          containsAll([
            'item_type',
            'duration_minutes',
            'checklist_json',
            'audio_file_path',
          ]),);

      await database.close();
    });

    test('v6 to v7 adds updated_at to todo_items backfilled from created_at',
        () async {
      final executor = NativeDatabase.memory();
      await executor.ensureOpen(_FakeUser());

      await executor.runCustom('''
        CREATE TABLE todo_items (
          id TEXT NOT NULL PRIMARY KEY,
          title TEXT NOT NULL,
          description TEXT NOT NULL DEFAULT '',
          completed INTEGER NOT NULL DEFAULT 0,
          created_at INTEGER NOT NULL,
          item_type TEXT NOT NULL DEFAULT 'note',
          duration_minutes INTEGER NOT NULL DEFAULT 0,
          checklist_json TEXT NOT NULL DEFAULT '',
          audio_file_path TEXT NOT NULL DEFAULT ''
        );
      ''');

      final createdAt = DateTime(2026, 6, 1).millisecondsSinceEpoch ~/ 1000;
      await executor.runCustom(
        'INSERT INTO todo_items (id, title, created_at) VALUES (?, ?, ?)',
        ['n1', 'Note 1', createdAt],
      );

      final database = TestDatabase(executor);
      final m = database.createMigrator();
      await database.migration.onUpgrade(m, 6, 7);

      final todoInfo =
          await database.customSelect('PRAGMA table_info(todo_items)').get();
      final todoCols = todoInfo.map((c) => c.read<String>('name')).toSet();
      expect(todoCols.contains('updated_at'), isTrue);

      final rows = await database.customSelect(
        'SELECT updated_at FROM todo_items WHERE id = ?',
        variables: [Variable.withString('n1')],
      ).get();
      expect(rows.first.read<int>('updated_at'), createdAt);

      // Re-running the migration must be a no-op, not an error.
      await database.migration.onUpgrade(m, 6, 7);

      await database.close();
    });

    test(
        'v7 to v8 merges duplicate day_plans, enforces date uniqueness, '
        'and adds alarm columns to todo_items', () async {
      final executor = NativeDatabase.memory();
      await executor.ensureOpen(_FakeUser());

      await executor.runCustom('''
        CREATE TABLE day_plans (
          id TEXT NOT NULL PRIMARY KEY,
          date INTEGER NOT NULL,
          week_key TEXT NOT NULL
        );
      ''');
      await executor.runCustom('''
        CREATE TABLE tasks (
          id TEXT NOT NULL PRIMARY KEY,
          title TEXT NOT NULL,
          day_plan_id TEXT NOT NULL REFERENCES day_plans (id)
        );
      ''');
      await executor.runCustom('''
        CREATE TABLE todo_items (
          id TEXT NOT NULL PRIMARY KEY,
          title TEXT NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL DEFAULT 0
        );
      ''');

      // Two day plans for the same date — the historic duplication bug.
      final date = DateTime(2026, 7, 17).millisecondsSinceEpoch ~/ 1000;
      await executor.runCustom(
        'INSERT INTO day_plans (id, date, week_key) VALUES (?, ?, ?)',
        ['dp-old', date, '2026-W29'],
      );
      await executor.runCustom(
        'INSERT INTO day_plans (id, date, week_key) VALUES (?, ?, ?)',
        ['dp-dup', date, '2026-W29'],
      );
      await executor.runCustom(
        'INSERT INTO tasks (id, title, day_plan_id) VALUES (?, ?, ?)',
        ['t-orphan', 'Task on duplicate', 'dp-dup'],
      );

      final database = TestDatabase(executor);
      final m = database.createMigrator();
      await database.migration.onUpgrade(m, 7, 8);

      // Duplicate merged into the oldest row; task re-pointed, not lost.
      final plans =
          await database.customSelect('SELECT id FROM day_plans').get();
      expect(plans.map((r) => r.read<String>('id')).toList(), ['dp-old']);
      final task = await database
          .customSelect('SELECT day_plan_id FROM tasks WHERE id = ?',
              variables: [Variable.withString('t-orphan')],)
          .get();
      expect(task.first.read<String>('day_plan_id'), 'dp-old');

      // Date uniqueness is now enforced.
      expect(
        () => database.customStatement(
          'INSERT INTO day_plans (id, date, week_key) VALUES (?, ?, ?)',
          ['dp-new', date, '2026-W29'],
        ),
        throwsException,
      );

      // Alarm columns exist on todo_items.
      final todoInfo =
          await database.customSelect('PRAGMA table_info(todo_items)').get();
      final todoCols = todoInfo.map((c) => c.read<String>('name')).toSet();
      expect(todoCols, containsAll(['scheduled_at', 'enabled']));

      // Re-running the migration must be a no-op, not an error.
      await database.migration.onUpgrade(m, 7, 8);

      await database.close();
    });

    test('v7 to v8 preserves the pre-merge state before deleting rows',
        () async {
      final executor = NativeDatabase.memory();
      await executor.ensureOpen(_FakeUser());

      await executor.runCustom('''
        CREATE TABLE day_plans (
          id TEXT NOT NULL PRIMARY KEY,
          date INTEGER NOT NULL,
          week_key TEXT NOT NULL
        );
      ''');
      await executor.runCustom('''
        CREATE TABLE tasks (
          id TEXT NOT NULL PRIMARY KEY,
          title TEXT NOT NULL,
          day_plan_id TEXT NOT NULL REFERENCES day_plans (id)
        );
      ''');

      final date = DateTime(2026, 7, 17).millisecondsSinceEpoch ~/ 1000;
      await executor.runCustom(
        'INSERT INTO day_plans (id, date, week_key) VALUES (?, ?, ?)',
        ['dp-old', date, '2026-W29'],
      );
      await executor.runCustom(
        'INSERT INTO day_plans (id, date, week_key) VALUES (?, ?, ?)',
        ['dp-dup', date, '2026-W29'],
      );
      await executor.runCustom(
        'INSERT INTO tasks (id, title, day_plan_id) VALUES (?, ?, ?)',
        ['t-1', 'On the duplicate', 'dp-dup'],
      );

      final database = TestDatabase(executor);

      // Before the merge runs, the doomed row still owns a task — this is the
      // condition the migration must resolve rather than delete through.
      expect(await database.tasksStrandedByMerge(), 1);

      await database.migration.onUpgrade(database.createMigrator(), 7, 8);

      // Afterwards nothing points at a row that was removed.
      expect(await database.tasksStrandedByMerge(), 0);

      // Both tables were snapshotted before the destructive step, so the
      // merge is reversible.
      final backedUpPlans = await database
          .customSelect('SELECT id FROM day_plans_backup_v7 ORDER BY id')
          .get();
      expect(
        backedUpPlans.map((r) => r.read<String>('id')).toList(),
        ['dp-dup', 'dp-old'],
      );
      final backedUpTasks = await database
          .customSelect('SELECT day_plan_id FROM tasks_backup_v7')
          .get();
      expect(backedUpTasks.single.read<String>('day_plan_id'), 'dp-dup');

      await database.close();
    });

    test('v8 to v9 sweeps rows orphaned while foreign keys were off', () async {
      final executor = NativeDatabase.memory();
      await executor.ensureOpen(_FakeUser());

      await executor.runCustom('''
        CREATE TABLE day_plans (
          id TEXT NOT NULL PRIMARY KEY,
          date INTEGER NOT NULL,
          week_key TEXT NOT NULL
        );
      ''');
      await executor.runCustom('''
        CREATE TABLE tasks (
          id TEXT NOT NULL PRIMARY KEY,
          title TEXT NOT NULL,
          day_plan_id TEXT NOT NULL
        );
      ''');
      await executor.runCustom('''
        CREATE TABLE plan_templates (
          id TEXT NOT NULL PRIMARY KEY,
          name TEXT NOT NULL
        );
      ''');
      await executor.runCustom('''
        CREATE TABLE template_active_days (
          template_id TEXT NOT NULL,
          day_index INTEGER NOT NULL,
          PRIMARY KEY (template_id, day_index)
        );
      ''');

      final date = DateTime(2026, 8, 24).millisecondsSinceEpoch ~/ 1000;
      await executor.runCustom(
        'INSERT INTO day_plans (id, date, week_key) VALUES (?, ?, ?)',
        ['dp-live', date, '2026-W35'],
      );
      // One task on a real day plan, one left behind by a delete that ran
      // while cascades were inert.
      await executor.runCustom(
        'INSERT INTO tasks (id, title, day_plan_id) VALUES (?, ?, ?)',
        ['t-live', 'Still scheduled', 'dp-live'],
      );
      await executor.runCustom(
        'INSERT INTO tasks (id, title, day_plan_id) VALUES (?, ?, ?)',
        ['t-orphan', 'Day plan long gone', 'dp-deleted'],
      );
      await executor.runCustom(
        'INSERT INTO template_active_days (template_id, day_index) '
        'VALUES (?, ?)',
        ['tmpl-deleted', 3],
      );

      final database = TestDatabase(executor);
      final m = database.createMigrator();
      await database.migration.onUpgrade(m, 8, 9);

      // The orphan is gone; the reachable task is untouched.
      final remaining =
          await database.customSelect('SELECT id FROM tasks').get();
      expect(remaining.map((r) => r.read<String>('id')).toList(), ['t-live']);

      final days = await database
          .customSelect('SELECT template_id FROM template_active_days')
          .get();
      expect(days, isEmpty);

      // Removal is reversible: orphans are preserved before deletion.
      final backup = await database
          .customSelect('SELECT id FROM tasks_orphaned_v8')
          .get();
      expect(backup.map((r) => r.read<String>('id')).toList(), ['t-orphan']);

      // Re-running the migration must be a no-op, not an error.
      await database.migration.onUpgrade(m, 8, 9);

      await database.close();
    });

    test('v9 to v10 quarantines rows the new constraints would reject',
        () async {
      final executor = NativeDatabase.memory();
      await executor.ensureOpen(_FakeUser());

      // A v9-shaped tasks table: no CHECK constraints yet.
      await executor.runCustom('''
        CREATE TABLE day_plans (
          id TEXT NOT NULL PRIMARY KEY,
          date INTEGER NOT NULL,
          week_key TEXT NOT NULL
        );
      ''');
      await executor.runCustom('''
        CREATE TABLE tasks (
          id TEXT NOT NULL PRIMARY KEY,
          title TEXT NOT NULL,
          description TEXT NOT NULL DEFAULT '',
          start_time TEXT NOT NULL,
          end_time TEXT NOT NULL,
          type TEXT NOT NULL,
          priority TEXT NOT NULL DEFAULT 'medium',
          energy_level TEXT NOT NULL DEFAULT 'medium',
          estimated_cost REAL NOT NULL DEFAULT 0.0,
          actual_cost REAL NOT NULL DEFAULT 0.0,
          completed INTEGER NOT NULL DEFAULT 0,
          day_plan_id TEXT NOT NULL REFERENCES day_plans (id),
          source_template_id TEXT NOT NULL DEFAULT ''
        );
      ''');

      final date = DateTime(2026, 9, 22).millisecondsSinceEpoch ~/ 1000;
      await executor.runCustom(
        'INSERT INTO day_plans (id, date, week_key) VALUES (?, ?, ?)',
        ['dp-1', date, '2026-W39'],
      );

      Future<void> insertTask(
        String id,
        String title,
        String start,
        String end, [
        double cost = 0.0,
      ]) =>
          executor.runCustom(
            'INSERT INTO tasks (id, title, start_time, end_time, type, '
            'estimated_cost, day_plan_id) VALUES (?, ?, ?, ?, ?, ?, ?)',
            [id, title, start, end, 'work', cost, 'dp-1'],
          );

      await insertTask('ok', 'Valid task', '09:00', '10:00');
      // Each of these was reachable before validation covered the write path:
      // asserts were compiled out of release builds.
      await insertTask('bad-title', '', '09:00', '10:00');
      await insertTask('bad-start', 'Unpadded hour', '9:00', '10:00');
      await insertTask('bad-hour', 'Hour out of range', '25:00', '26:00');
      await insertTask('bad-cost', 'Negative cost', '09:00', '10:00', -5.0);

      final database = TestDatabase(executor);
      await database.migration.onUpgrade(database.createMigrator(), 9, 10);

      // The valid row survives; the rest are moved aside, not deleted.
      final remaining =
          await database.customSelect('SELECT id FROM tasks').get();
      expect(remaining.map((r) => r.read<String>('id')).toList(), ['ok']);

      final quarantined = await database
          .customSelect('SELECT id FROM tasks_invalid_v9 ORDER BY id')
          .get();
      expect(
        quarantined.map((r) => r.read<String>('id')).toList(),
        ['bad-cost', 'bad-hour', 'bad-start', 'bad-title'],
      );

      // Re-running the migration must be a no-op, not an error.
      await database.migration.onUpgrade(database.createMigrator(), 9, 10);

      await database.close();
    });

    test('v10 to v11 adds reminder columns and makes the CHECK live', () async {
      // The one upgrade path the v1 chain test cannot reach. A database that is
      // already at v10 skips the v10 rebuild, so if the `from == 10` branch did
      // not rebuild, these users would carry an unguarded column forever while
      // fresh installs were protected.
      final executor = NativeDatabase.memory();
      await executor.ensureOpen(_FakeUser());

      await executor.runCustom('''
        CREATE TABLE day_plans (
          id TEXT NOT NULL PRIMARY KEY,
          date INTEGER NOT NULL,
          week_key TEXT NOT NULL
        );
      ''');
      // A v10-shaped tasks table: CHECK constraints present, no reminders.
      await executor.runCustom('''
        CREATE TABLE tasks (
          id TEXT NOT NULL PRIMARY KEY,
          title TEXT NOT NULL,
          description TEXT NOT NULL DEFAULT '',
          start_time TEXT NOT NULL,
          end_time TEXT NOT NULL,
          type TEXT NOT NULL,
          priority TEXT NOT NULL DEFAULT 'medium',
          energy_level TEXT NOT NULL DEFAULT 'medium',
          estimated_cost REAL NOT NULL DEFAULT 0.0,
          actual_cost REAL NOT NULL DEFAULT 0.0,
          completed INTEGER NOT NULL DEFAULT 0,
          day_plan_id TEXT NOT NULL REFERENCES day_plans (id),
          source_template_id TEXT NOT NULL DEFAULT '',
          CHECK (length(title) BETWEEN 1 AND 200)
        );
      ''');
      await executor.runCustom('''
        CREATE TABLE plan_templates (
          id TEXT NOT NULL PRIMARY KEY,
          name TEXT NOT NULL,
          description TEXT NOT NULL DEFAULT ''
        );
      ''');
      await executor.runCustom('''
        CREATE TABLE template_tasks (
          id TEXT NOT NULL PRIMARY KEY,
          template_id TEXT NOT NULL REFERENCES plan_templates (id),
          title TEXT NOT NULL,
          description TEXT NOT NULL DEFAULT '',
          start_time TEXT NOT NULL,
          end_time TEXT NOT NULL,
          type TEXT NOT NULL,
          priority TEXT NOT NULL DEFAULT 'medium',
          energy_level TEXT NOT NULL DEFAULT 'medium',
          estimated_cost REAL NOT NULL DEFAULT 0.0
        );
      ''');

      final date = DateTime(2026, 10, 11).millisecondsSinceEpoch ~/ 1000;
      await executor.runCustom(
        'INSERT INTO day_plans (id, date, week_key) VALUES (?, ?, ?)',
        ['dp-1', date, '2026-W41'],
      );
      await executor.runCustom(
        'INSERT INTO tasks (id, title, start_time, end_time, type, '
        'day_plan_id) VALUES (?, ?, ?, ?, ?, ?)',
        ['t-1', 'Existing task', '09:00', '10:00', 'work', 'dp-1'],
      );

      final database = TestDatabase(executor);
      await database.migration.onUpgrade(database.createMigrator(), 10, 11);

      // Existing data survives, defaulted to no reminder.
      final row = await database.customSelect(
        'SELECT title, reminder_enabled, reminder_lead_minutes FROM tasks '
        "WHERE id = 't-1'",
      ).getSingle();
      expect(row.read<String>('title'), 'Existing task');
      expect(row.read<bool>('reminder_enabled'), isFalse);
      expect(row.read<int>('reminder_lead_minutes'), 10);

      // The lead-time CHECK reached SQL, on both task tables.
      await expectLater(
        database.customStatement(
          'INSERT INTO tasks (id, title, start_time, end_time, type, '
          'day_plan_id, reminder_lead_minutes) '
          "VALUES ('bad', 'Fine', '09:00', '10:00', 'work', 'dp-1', 2000)",
        ),
        throwsA(isA<Exception>()),
      );
      await expectLater(
        database.customStatement(
          'INSERT INTO template_tasks (id, template_id, title, start_time, '
          'end_time, type, reminder_lead_minutes) '
          "VALUES ('bad-tt', 'tm', 'Fine', '09:00', '10:00', 'work', -1)",
        ),
        throwsA(isA<Exception>()),
      );

      // Re-running must be a no-op, not a duplicate-column error.
      await database.migration.onUpgrade(database.createMigrator(), 10, 11);

      await database.close();
    });
  });
}

class _FakeUser extends QueryExecutorUser {
  @override
  int get schemaVersion => 1;
  @override
  Future<void> beforeOpen(
      QueryExecutor executor, OpeningDetails details,) async {}
}

class TestDatabase extends AppDatabase {
  TestDatabase(QueryExecutor executor)
      : super.forTesting(DatabaseConnection(executor));

  @override
  Migrator createMigrator() => Migrator(this);
}
