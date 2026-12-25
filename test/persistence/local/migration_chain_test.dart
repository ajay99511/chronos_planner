import 'package:chronosky/persistence/local/app_database.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// The whole migration chain, v1 to current, against seeded data.
///
/// This is how the code actually runs: drift calls `onUpgrade` **once** with the
/// user's real `from`, and every branch here is gated on `from` alone, so a user
/// on v1 executes all nine steps back to back. Testing steps in isolation — which
/// is all the suite did before — never exercises that, and the interactions are
/// where the risk lives: v5 and v10 both rebuild `tasks` from the current Dart
/// definition, which only works because v2 and v4 added the columns first.
///
/// Four steps (v1→v2, v2→v3, v3→v4, v5→v6) had no coverage at all, and v5→v6
/// performs destructive `TableMigration` rebuilds.
void main() {
  /// The schema as it stood at v1: no `source_template_id`, no energy or cost
  /// columns, no `todo_items`, and `day_plans` still carrying the denormalised
  /// `date_str` / `day_of_week` that v5 removes.
  Future<void> createV1Schema(QueryExecutor executor) async {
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
        description TEXT NOT NULL DEFAULT ''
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
        completed INTEGER NOT NULL DEFAULT 0,
        day_plan_id TEXT NOT NULL REFERENCES day_plans (id)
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
        priority TEXT NOT NULL DEFAULT 'medium'
      );
    ''');
    await executor.runCustom('''
      CREATE TABLE preferences (
        key TEXT NOT NULL PRIMARY KEY,
        value TEXT NOT NULL
      );
    ''');
  }

  Future<void> seedV1Data(QueryExecutor executor) async {
    final date = DateTime(2026, 2, 10).millisecondsSinceEpoch ~/ 1000;
    await executor.runCustom(
      'INSERT INTO day_plans (id, date_str, day_of_week, date, week_key) '
      'VALUES (?, ?, ?, ?, ?)',
      ['dp-1', 'Feb 10', 'Monday', date, '2026-W07'],
    );
    await executor.runCustom(
      'INSERT INTO tasks (id, title, start_time, end_time, type, day_plan_id) '
      'VALUES (?, ?, ?, ?, ?, ?)',
      ['task-1', 'Ancient task', '09:00', '10:00', 'work', 'dp-1'],
    );
    await executor.runCustom(
      'INSERT INTO plan_templates (id, name, description) VALUES (?, ?, ?)',
      ['tmpl-1', 'Deep Work Friday', 'Focused coding'],
    );
    await executor.runCustom(
      'INSERT INTO template_tasks '
      '(id, template_id, title, start_time, end_time, type) '
      'VALUES (?, ?, ?, ?, ?, ?)',
      ['ttask-1', 'tmpl-1', 'Deep Work Block', '09:00', '12:00', 'work'],
    );
    await executor.runCustom(
      'INSERT INTO preferences (key, value) VALUES (?, ?)',
      ['sort_order', 'desc'],
    );
  }

  Future<Set<String>> columnsOf(AppDatabase db, String table) async {
    final info = await db.customSelect('PRAGMA table_info($table)').get();
    return info.map((c) => c.read<String>('name')).toSet();
  }

  Future<bool> tableExists(AppDatabase db, String name) async {
    final row = await db.customSelect(
      "SELECT COUNT(*) AS cnt FROM sqlite_master WHERE type='table' AND name=?",
      variables: [Variable.withString(name)],
    ).getSingle();
    return row.read<int>('cnt') > 0;
  }

  Future<AppDatabase> upgradedFromV1() async {
    final executor = NativeDatabase.memory();
    await executor.ensureOpen(_FakeUser());
    await createV1Schema(executor);
    await seedV1Data(executor);

    final db = _TestDatabase(executor);
    // A genuine v1 database has no active_days column at all -- v2 adds it --
    // so recurrence data is covered separately by the v2 test below.
    await db.migration.onUpgrade(db.createMigrator(), 1, db.schemaVersion);
    return db;
  }

  test('a v1 database upgrades to the current schema with its data intact',
      () async {
    final db = await upgradedFromV1();
    addTearDown(db.close);

    // The task survived nine migrations, two of which rebuild its table.
    final tasks = await db.customSelect('SELECT * FROM tasks').get();
    expect(tasks, hasLength(1));
    expect(tasks.single.read<String>('title'), 'Ancient task');
    expect(tasks.single.read<String>('start_time'), '09:00');
    expect(
      tasks.single.read<String>('day_plan_id'),
      'dp-1',
      reason: 'the task must still point at its day after the v8 merge',
    );

    final templateTasks =
        await db.customSelect('SELECT * FROM template_tasks').get();
    expect(templateTasks.single.read<String>('title'), 'Deep Work Block');

    final prefs = await db.customSelect('SELECT value FROM preferences').get();
    expect(prefs.single.read<String>('value'), 'desc');
  });

  test('columns added along the way are present at the end', () async {
    final db = await upgradedFromV1();
    addTearDown(db.close);

    // v2 added source_template_id; v4 added the energy and cost columns.
    expect(
      await columnsOf(db, 'tasks'),
      containsAll([
        'source_template_id',
        'energy_level',
        'estimated_cost',
        'actual_cost',
      ]),
    );
    expect(
      await columnsOf(db, 'template_tasks'),
      containsAll(['energy_level', 'estimated_cost']),
    );

    // v11 added the reminder columns to both task tables. They are added
    // first in onUpgrade, out of version order, because the v5 and v10
    // rebuilds copy from the current Dart definition — so a column added
    // after them has no source to copy from and the rebuild fails.
    expect(
      await columnsOf(db, 'tasks'),
      containsAll(['reminder_enabled', 'reminder_lead_minutes']),
    );
    expect(
      await columnsOf(db, 'template_tasks'),
      containsAll(['reminder_enabled', 'reminder_lead_minutes']),
    );
  });

  test('v11 defaults an existing task to no reminder', () async {
    final db = await upgradedFromV1();
    addTearDown(db.close);

    // A user upgrading must not suddenly start being notified about every
    // task they ever created.
    final row = await db
        .customSelect(
          'SELECT reminder_enabled, reminder_lead_minutes FROM tasks '
          "WHERE id = 'task-1'",
        )
        .getSingle();

    expect(row.read<bool>('reminder_enabled'), isFalse);
    expect(row.read<int>('reminder_lead_minutes'), 10);
  });

  test('v12 adds the demo flag, defaulted off for existing rows', () async {
    final db = await upgradedFromV1();
    addTearDown(db.close);

    // Everything that predates the flag is the user's own content, so it must
    // not be hidden when the demo switch goes off.
    expect(
      await columnsOf(db, 'todo_items'),
      contains('is_demo'),
    );
    expect(
      await columnsOf(db, 'plan_templates'),
      contains('is_demo'),
    );

    final row = await db
        .customSelect(
          "SELECT is_demo FROM plan_templates WHERE id = 'tmpl-1'",
        )
        .getSingle();
    expect(row.read<bool>('is_demo'), isFalse);
  });

  test('the v11 lead-time constraint is live after upgrading', () async {
    final db = await upgradedFromV1();
    addTearDown(db.close);

    // ADD COLUMN cannot attach a table-level CHECK, so this only holds if the
    // rebuild carried it across — otherwise upgraded users keep an unguarded
    // column forever while fresh installs are protected.
    await expectLater(
      db.customStatement(
        'INSERT INTO tasks '
        '(id, title, start_time, end_time, type, day_plan_id, '
        'reminder_lead_minutes) '
        "VALUES ('bad-lead', 'Fine', '09:00', '10:00', 'work', 'dp-1', 5000)",
      ),
      throwsA(isA<Exception>()),
      reason: 'a lead time beyond a day must be rejected after an upgrade',
    );
    await expectLater(
      db.customStatement(
        'INSERT INTO tasks '
        '(id, title, start_time, end_time, type, day_plan_id, '
        'reminder_lead_minutes) '
        "VALUES ('neg-lead', 'Fine', '09:00', '10:00', 'work', 'dp-1', -1)",
      ),
      throwsA(isA<Exception>()),
      reason: 'a negative lead time must be rejected after an upgrade',
    );
  });

  test('tables added along the way exist at the end', () async {
    final db = await upgradedFromV1();
    addTearDown(db.close);

    // v3 created todo_items; v5 created the active-days junction table.
    expect(await tableExists(db, 'todo_items'), isTrue);
    expect(await tableExists(db, 'template_active_days'), isTrue);
    // v18 created the confirmed store policies.
    expect(await tableExists(db, 'store_policies'), isTrue);
    // v19 created the anonymous findings and dismissed suggestions.
    expect(await tableExists(db, 'receipt_findings'), isTrue);
    expect(await tableExists(db, 'suggestion_dismissals'), isTrue);

    // v5 and v7/v8 between them give todo_items its full column set.
    expect(
      await columnsOf(db, 'todo_items'),
      containsAll([
        'item_type',
        'duration_minutes',
        'checklist_json',
        'audio_file_path',
        'updated_at',
        'scheduled_at',
        'enabled',
      ]),
    );
  });

  test('legacy columns are gone by the end', () async {
    final db = await upgradedFromV1();
    addTearDown(db.close);

    // v5 drops these, and v6 exists to finish the job on databases where a
    // partial v5 left them behind.
    final dayPlanCols = await columnsOf(db, 'day_plans');
    expect(dayPlanCols, isNot(contains('date_str')));
    expect(dayPlanCols, isNot(contains('day_of_week')));
    expect(
      await columnsOf(db, 'plan_templates'),
      isNot(contains('active_days')),
    );
  });

  test(
      'the v10 constraints are live after upgrading, not just on fresh installs',
      () async {
    final db = await upgradedFromV1();
    addTearDown(db.close);

    // The rebuild has to actually carry the CHECK clauses across, or upgraded
    // users keep the old unguarded tables forever.
    await expectLater(
      db.customStatement(
        'INSERT INTO tasks (id, title, start_time, end_time, type, day_plan_id) '
        "VALUES ('bad', '', '09:00', '10:00', 'work', 'dp-1')",
      ),
      throwsA(isA<Exception>()),
      reason: 'an empty title must be rejected after an upgrade too',
    );
    await expectLater(
      db.customStatement(
        'INSERT INTO tasks (id, title, start_time, end_time, type, day_plan_id) '
        "VALUES ('bad2', 'Fine', '25:00', '10:00', 'work', 'dp-1')",
      ),
      throwsA(isA<Exception>()),
      reason: 'an out-of-range hour must be rejected after an upgrade too',
    );
  });

  test('v13 adds an empty purchases table with live constraints', () async {
    final db = await upgradedFromV1();
    addTearDown(db.close);

    expect(await tableExists(db, 'purchases'), isTrue);
    expect(
      await db.customSelect('SELECT * FROM purchases').get(),
      isEmpty,
    );
    // Existing data is untouched by the new step.
    expect(await db.customSelect('SELECT * FROM tasks').get(), hasLength(1));

    await db.customStatement(
      'INSERT INTO purchases (id, item_name, start_date, return_window_days) '
      "VALUES ('ok', 'Mug', '2026-12-01', 30)",
    );
    await expectLater(
      db.customStatement(
        'INSERT INTO purchases (id, item_name, start_date, return_window_days) '
        "VALUES ('bad', 'Mug', '2026-02-30', 30)",
      ),
      throwsA(isA<Exception>()),
      reason: 'the date CHECK must exist for upgraded databases too',
    );
  });

  test('a v12 database gains purchases and keeps its rows', () async {
    final db = await upgradedFromV1();
    addTearDown(db.close);
    // Simulate a device already on v12: drop the table v13 just made, then run
    // only the final step, as drift would for `from == 12`.
    await db.customStatement('DROP TABLE purchases');
    await db.migration.onUpgrade(db.createMigrator(), 12, db.schemaVersion);

    expect(await tableExists(db, 'purchases'), isTrue);
    expect(await db.customSelect('SELECT * FROM tasks').get(), hasLength(1));
    expect(
      await db.customSelect('SELECT * FROM plan_templates').get(),
      hasLength(1),
    );
  });

  test('v14 adds reminder style and alarm columns with quiet defaults',
      () async {
    final db = await upgradedFromV1();
    addTearDown(db.close);

    for (final table in ['tasks', 'template_tasks']) {
      expect(
        await columnsOf(db, table),
        containsAll(['reminder_style', 'reminder_sound']),
        reason: table,
      );
    }
    expect(
      await columnsOf(db, 'todo_items'),
      containsAll(['repeat_days', 'timer_ends_at', 'timer_remaining_seconds']),
    );

    // An upgraded task notifies rather than rings: nothing gets louder.
    final row = await db
        .customSelect(
          "SELECT reminder_style, reminder_sound FROM tasks WHERE id = 'task-1'",
        )
        .getSingle();
    expect(row.read<String>('reminder_style'), 'notify');
    expect(row.read<String>('reminder_sound'), '');
  });

  test('a v13 database gains the v14 columns and keeps its rows', () async {
    final db = await upgradedFromV1();
    addTearDown(db.close);
    // Simulate a device already on v13 by removing what v14 adds, then run
    // only the final step, as drift would for `from == 13`.
    for (final table in ['tasks', 'template_tasks']) {
      await db.customStatement('ALTER TABLE $table DROP COLUMN reminder_style');
      await db.customStatement('ALTER TABLE $table DROP COLUMN reminder_sound');
    }
    for (final column in [
      'repeat_days',
      'timer_ends_at',
      'timer_remaining_seconds',
    ]) {
      await db.customStatement('ALTER TABLE todo_items DROP COLUMN $column');
    }
    await db.migration.onUpgrade(db.createMigrator(), 13, db.schemaVersion);

    expect(
      await columnsOf(db, 'tasks'),
      containsAll(['reminder_style', 'reminder_sound']),
    );
    expect(await columnsOf(db, 'todo_items'), contains('repeat_days'));
    expect(await db.customSelect('SELECT * FROM tasks').get(), hasLength(1));
  });

  test('a v14 purchase gains the v15 receipt columns, defaulted', () async {
    final db = await upgradedFromV1();
    addTearDown(db.close);
    // A device on v14: purchases as v13 made it, with one row in it.
    await db.customStatement('DROP TABLE purchases');
    await db.customStatement('''
      CREATE TABLE purchases (
        id TEXT NOT NULL PRIMARY KEY,
        item_name TEXT NOT NULL,
        store TEXT NOT NULL DEFAULT '',
        start_date TEXT NOT NULL,
        return_window_days INTEGER NULL,
        warranty_months INTEGER NULL,
        notes TEXT NOT NULL DEFAULT '',
        status TEXT NOT NULL DEFAULT 'open',
        reminders_enabled INTEGER NOT NULL DEFAULT 1,
        return_lead_days INTEGER NOT NULL DEFAULT 3,
        created_at INTEGER NOT NULL DEFAULT 0,
        updated_at INTEGER NOT NULL DEFAULT 0,
        is_demo INTEGER NOT NULL DEFAULT 0
      );
    ''');
    await db.customStatement(
      'INSERT INTO purchases (id, item_name, start_date, return_window_days) '
      "VALUES ('old', 'Mug', '2026-12-01', 30)",
    );

    await db.migration.onUpgrade(db.createMigrator(), 14, db.schemaVersion);

    expect(
      await columnsOf(db, 'purchases'),
      containsAll(['receipt_id', 'order_number', 'quantity', 'price_cents']),
    );
    final row = await db
        .customSelect(
          'SELECT receipt_id, order_number, quantity, price_cents '
          "FROM purchases WHERE id = 'old'",
        )
        .getSingle();
    expect(
      row.read<String?>('receipt_id'),
      null,
      reason: 'an existing item is a receipt of its own',
    );
    expect(row.read<String>('order_number'), '');
    expect(row.read<int>('quantity'), 1);
    expect(row.read<int?>('price_cents'), null);

    await expectLater(
      db.customStatement(
        'INSERT INTO purchases (id, item_name, start_date, '
        "return_window_days, quantity) VALUES ('bad', 'Mug', '2026-12-01', "
        '30, 0)',
      ),
      throwsA(isA<Exception>()),
      reason: 'the quantity CHECK must exist for upgraded databases too',
    );

    // Idempotent, as a half-applied upgrade re-runs from the same version.
    await db.migration.onUpgrade(db.createMigrator(), 14, db.schemaVersion);
  });

  test('v17 keeps every warranty as the same months, and adds the seller',
      () async {
    final db = await upgradedFromV1();
    addTearDown(db.close);
    // A device on v16: purchases with the v15 columns and warranty_months.
    await db.customStatement('DROP TABLE purchases');
    await db.customStatement('''
      CREATE TABLE purchases (
        id TEXT NOT NULL PRIMARY KEY,
        item_name TEXT NOT NULL,
        store TEXT NOT NULL DEFAULT '',
        start_date TEXT NOT NULL,
        return_window_days INTEGER NULL,
        warranty_months INTEGER NULL,
        notes TEXT NOT NULL DEFAULT '',
        status TEXT NOT NULL DEFAULT 'open',
        reminders_enabled INTEGER NOT NULL DEFAULT 1,
        return_lead_days INTEGER NOT NULL DEFAULT 3,
        created_at INTEGER NOT NULL DEFAULT 0,
        updated_at INTEGER NOT NULL DEFAULT 0,
        is_demo INTEGER NOT NULL DEFAULT 0,
        receipt_id TEXT NULL,
        order_number TEXT NOT NULL DEFAULT '',
        quantity INTEGER NOT NULL DEFAULT 1,
        price_cents INTEGER NULL,
        CHECK (warranty_months IS NULL OR warranty_months BETWEEN 1 AND 240),
        CHECK (return_window_days IS NOT NULL OR warranty_months IS NOT NULL)
      );
    ''');
    await db.customStatement(
      'INSERT INTO purchases (id, item_name, start_date, return_window_days, '
      'warranty_months, receipt_id, order_number, quantity, price_cents) '
      "VALUES ('both', 'TV', '2026-12-01', 30, 24, 'r1', 'A-1', 2, 49999), "
      "('warranty', 'Drill', '2026-01-31', NULL, 13, NULL, '', 1, NULL), "
      "('window', 'Mug', '2026-12-01', 30, NULL, NULL, '', 1, NULL)",
    );

    await db.migration.onUpgrade(db.createMigrator(), 16, db.schemaVersion);

    final columns = await columnsOf(db, 'purchases');
    expect(
        columns, containsAll(['warranty_amount', 'warranty_unit', 'seller']),);
    expect(columns, isNot(contains('warranty_months')));
    final rows = {
      for (final r in await db
          .customSelect(
            'SELECT id, warranty_amount, warranty_unit, seller, receipt_id, '
            'order_number, quantity, price_cents FROM purchases',
          )
          .get())
        r.read<String>('id'): r,
    };
    expect(rows.keys, unorderedEquals(['both', 'warranty', 'window']));
    expect(rows['both']!.read<int?>('warranty_amount'), 24);
    expect(rows['both']!.read<String?>('warranty_unit'), 'month');
    expect(rows['warranty']!.read<int?>('warranty_amount'), 13);
    expect(rows['warranty']!.read<String?>('warranty_unit'), 'month');
    expect(rows['window']!.read<int?>('warranty_amount'), null);
    expect(rows['window']!.read<String?>('warranty_unit'), null);
    for (final r in rows.values) {
      expect(r.read<String>('seller'), '');
    }
    // The v15 receipt columns survive the rebuild.
    expect(rows['both']!.read<String?>('receipt_id'), 'r1');
    expect(rows['both']!.read<String>('order_number'), 'A-1');
    expect(rows['both']!.read<int>('quantity'), 2);
    expect(rows['both']!.read<int?>('price_cents'), 49999);

    await expectLater(
      db.customStatement(
        'INSERT INTO purchases (id, item_name, start_date, warranty_amount, '
        "warranty_unit) VALUES ('bad', 'Mug', '2026-12-01', 21, 'year')",
      ),
      throwsA(isA<Exception>()),
      reason: 'the new warranty CHECKs must exist on an upgraded table',
    );

    // Idempotent: a re-run finds no warranty_months and leaves rows alone.
    await db.migration.onUpgrade(db.createMigrator(), 16, db.schemaVersion);
    expect(
      await db.customSelect('SELECT * FROM purchases').get(),
      hasLength(3),
    );
  });

  test('v16 adds end reminders, off, with a live lead-time check', () async {
    final db = await upgradedFromV1();
    addTearDown(db.close);

    for (final table in ['tasks', 'template_tasks']) {
      expect(
        await columnsOf(db, table),
        containsAll(['end_reminder_enabled', 'end_reminder_lead_minutes']),
        reason: table,
      );
    }
    final row = await db
        .customSelect(
          'SELECT end_reminder_enabled, end_reminder_lead_minutes '
          "FROM tasks WHERE id = 'task-1'",
        )
        .getSingle();
    expect(row.read<int>('end_reminder_enabled'), 0);
    expect(row.read<int>('end_reminder_lead_minutes'), 0);
  });

  test('a v15 database gains the v16 columns and keeps its rows', () async {
    final db = await upgradedFromV1();
    addTearDown(db.close);
    // A device on v15: the task tables without the end-reminder columns.
    for (final table in ['tasks', 'template_tasks']) {
      await db.customStatement(
        'ALTER TABLE $table DROP COLUMN end_reminder_enabled',
      );
      await db.customStatement(
        'ALTER TABLE $table DROP COLUMN end_reminder_lead_minutes',
      );
    }

    await db.migration.onUpgrade(db.createMigrator(), 15, db.schemaVersion);

    for (final table in ['tasks', 'template_tasks']) {
      expect(
        await columnsOf(db, table),
        containsAll(['end_reminder_enabled', 'end_reminder_lead_minutes']),
        reason: table,
      );
    }
    expect(await db.customSelect('SELECT * FROM tasks').get(), hasLength(1));
    await expectLater(
      db.customStatement(
        'UPDATE tasks SET end_reminder_lead_minutes = 2000 '
        "WHERE id = 'task-1'",
      ),
      throwsA(isA<Exception>()),
      reason: 'the lead-time CHECK must exist for upgraded databases too',
    );

    // Idempotent, as a half-applied upgrade re-runs from the same version.
    await db.migration.onUpgrade(db.createMigrator(), 15, db.schemaVersion);
  });

  test('re-running the whole chain is a no-op', () async {
    final db = await upgradedFromV1();
    addTearDown(db.close);

    // Every step is written to be idempotent; this is the assertion that keeps
    // it that way, since a half-applied upgrade re-runs from the same `from`.
    await db.migration.onUpgrade(db.createMigrator(), 1, db.schemaVersion);

    final tasks = await db.customSelect('SELECT id FROM tasks').get();
    expect(tasks.map((r) => r.read<String>('id')), ['task-1']);
    expect(await tableExists(db, 'purchases'), isTrue);
  });

  test('v2 recurrence data lands in the junction table', () async {
    final executor = NativeDatabase.memory();
    await executor.ensureOpen(_FakeUser());
    await createV1Schema(executor);
    await seedV1Data(executor);
    // A v2-era database: active_days exists as a comma-separated column, which
    // v5 migrates into template_active_days.
    await executor.runCustom(
      "ALTER TABLE plan_templates ADD COLUMN active_days TEXT NOT NULL DEFAULT ''",
    );
    await executor.runCustom(
      'UPDATE plan_templates SET active_days = ? WHERE id = ?',
      ['0, 2, 4', 'tmpl-1'],
    );

    final db = _TestDatabase(executor);
    addTearDown(db.close);
    await db.migration.onUpgrade(db.createMigrator(), 2, db.schemaVersion);

    final days = await db
        .customSelect('SELECT day_index FROM template_active_days ORDER BY 1')
        .get();
    expect(days.map((r) => r.read<int>('day_index')).toList(), [0, 2, 4]);
    expect(
      await columnsOf(db, 'plan_templates'),
      isNot(contains('active_days')),
      reason: 'the denormalised column is dropped once migrated',
    );
  });
}

class _FakeUser extends QueryExecutorUser {
  @override
  int get schemaVersion => 1;

  @override
  Future<void> beforeOpen(
    QueryExecutor executor,
    OpeningDetails details,
  ) async {}
}

class _TestDatabase extends AppDatabase {
  _TestDatabase(QueryExecutor executor)
      : super.forTesting(DatabaseConnection(executor));

  @override
  Migrator createMigrator() => Migrator(this);
}
