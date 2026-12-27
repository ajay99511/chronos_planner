import 'package:drift/drift.dart';

/// Stores individual tasks belonging to a [DayPlans] entry.
@TableIndex(name: 'idx_tasks_day_plan_id', columns: {#dayPlanId})
class Tasks extends Table {
  TextColumn get id => text()();
  TextColumn get title => text().withLength(min: 1, max: 200)();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get startTime => text()(); // "HH:mm"
  TextColumn get endTime => text()(); // "HH:mm"
  TextColumn get type => text()(); // TaskType enum name
  TextColumn get priority => text().withDefault(const Constant('medium'))();
  TextColumn get energyLevel => text().withDefault(const Constant('medium'))();
  RealColumn get estimatedCost => real().withDefault(const Constant(0.0))();
  RealColumn get actualCost => real().withDefault(const Constant(0.0))();
  BoolColumn get completed => boolean().withDefault(const Constant(false))();

  // v5: Added ON DELETE CASCADE
  TextColumn get dayPlanId =>
      text().references(DayPlans, #id, onDelete: KeyAction.cascade)();
  TextColumn get sourceTemplateId => text().withDefault(const Constant(''))();

  /// v11: whether to notify before this task starts.
  ///
  /// Default off. A planner that begins notifying about everything the moment
  /// it updates is a planner people uninstall.
  BoolColumn get reminderEnabled =>
      boolean().withDefault(const Constant(false))();

  /// v11: minutes before [startTime] to notify. 0 means "when it starts".
  IntColumn get reminderLeadMinutes =>
      integer().withDefault(const Constant(10))();

  /// v14: how the reminder alerts — `notify` (a notification) or `ring`
  /// (an alarm that loops [reminderSound] until stopped). See
  /// `ReminderStyle`; an unknown value reads as `notify`.
  TextColumn get reminderStyle =>
      text().withDefault(const Constant('notify'))();

  /// v14: the song a ringing reminder plays, as stored by `AudioStore`
  /// (relative to the documents directory). Empty is the device's alarm
  /// sound.
  TextColumn get reminderSound => text().withDefault(const Constant(''))();

  /// v16: whether to also notify before this task ends. Independent of
  /// [reminderEnabled], which is about the start; [reminderStyle] and
  /// [reminderSound] serve both.
  BoolColumn get endReminderEnabled =>
      boolean().withDefault(const Constant(false))();

  /// v16: minutes before [endTime] to notify. 0 means "when it ends".
  ///
  /// A column-level CHECK, unlike [reminderLeadMinutes]'s table-level one,
  /// so a database upgraded by ALTER TABLE gets exactly the constraint a
  /// fresh one does.
  // Drift's way to write a column CHECK: the getter names its own column.
  IntColumn get endReminderLeadMinutes => integer()
      // ignore: recursive_getters
      .check(endReminderLeadMinutes.isBetweenValues(0, 1440))
      .withDefault(const Constant(0))();

  /// SQL-level guards on task data (schema v10).
  ///
  /// `Task.create` is the primary validation, but it only covers data this
  /// version of the app writes. These catch everything else: a code path that
  /// forgets the factory, a raw SQL insert, a row from an older build. "Let the
  /// database enforce what the database can enforce" (stack-appendices.md §2).
  ///
  /// Written as inline literals rather than shared constants because drift's
  /// generator reads the source AST: a reference to a `const` string is
  /// silently emitted as no constraint at all. [TemplateTasks] repeats these
  /// deliberately — the duplication is visible and checked by a test, which is
  /// better than an abstraction the code generator ignores.
  ///
  /// The clock check fixes the shape with GLOB and caps minutes at 59; the
  /// upper-bound comparison rejects hours 24-29, which the character class
  /// alone would admit. Lexical comparison is exact because values are
  /// zero-padded.
  @override
  List<String> get customConstraints => [
        'CHECK (length(title) BETWEEN 1 AND 200)',
        "CHECK (start_time GLOB '[0-2][0-9]:[0-5][0-9]' "
            "AND start_time <= '23:59')",
        "CHECK (end_time GLOB '[0-2][0-9]:[0-5][0-9]' "
            "AND end_time <= '23:59')",
        'CHECK (estimated_cost >= 0.0)',
        'CHECK (actual_cost >= 0.0)',
        'CHECK (reminder_lead_minutes BETWEEN 0 AND 1440)',
      ];

  @override
  Set<Column> get primaryKey => {id};
}

/// Represents one day in the weekly schedule.
///
/// v8: `date` is unique — exactly one plan may exist per calendar day.
/// Duplicate rows (a historic source of "lost" tasks) are merged on upgrade.
@TableIndex(name: 'idx_day_plans_week_key', columns: {#weekKey})
@TableIndex(name: 'idx_day_plans_date', columns: {#date}, unique: true)
class DayPlans extends Table {
  TextColumn get id => text()();
  // v5: Removed dateStr and dayOfWeek (now computed)
  DateTimeColumn get date => dateTime()();
  TextColumn get weekKey => text()(); // "2026-W07"

  @override
  Set<Column> get primaryKey => {id};
}

/// Metadata for a reusable plan template.
class PlanTemplates extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().withLength(min: 1, max: 100)();
  TextColumn get description => text().withDefault(const Constant(''))();
  // v5: Removed activeDays (moved to TemplateActiveDays table)

  /// v12: sample content, hidden when the demo-data switch is off.
  ///
  /// A flag rather than a naming convention because the switch has to keep
  /// working after the user renames or edits a sample, and because "hide" has
  /// to be reversible — see [TodoItems.isDemo].
  BoolColumn get isDemo => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Junction table for template active days.
/// v5: Added
class TemplateActiveDays extends Table {
  TextColumn get templateId =>
      text().references(PlanTemplates, #id, onDelete: KeyAction.cascade)();
  IntColumn get dayIndex => integer()(); // 0-6

  @override
  Set<Column> get primaryKey => {templateId, dayIndex};
}

/// Tasks belonging to a [PlanTemplates] entry.
@TableIndex(name: 'idx_template_tasks_template_id', columns: {#templateId})
class TemplateTasks extends Table {
  TextColumn get id => text()();

  // v5: Added ON DELETE CASCADE
  TextColumn get templateId =>
      text().references(PlanTemplates, #id, onDelete: KeyAction.cascade)();
  TextColumn get title => text().withLength(min: 1, max: 200)();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get startTime => text()();
  TextColumn get endTime => text()();
  TextColumn get type => text()();
  TextColumn get priority => text().withDefault(const Constant('medium'))();
  TextColumn get energyLevel => text().withDefault(const Constant('medium'))();
  RealColumn get estimatedCost => real().withDefault(const Constant(0.0))();

  /// v11: carried so applying a plan does not lose its reminders.
  ///
  /// Reminder state on the template is what makes "apply Weekday Essentials
  /// and be nudged through it" work. Without it, every apply would silently
  /// drop the reminders the user set up once.
  BoolColumn get reminderEnabled =>
      boolean().withDefault(const Constant(false))();
  IntColumn get reminderLeadMinutes =>
      integer().withDefault(const Constant(10))();

  /// v14: carried for the same reason as the two above. See
  /// [Tasks.reminderStyle] and [Tasks.reminderSound].
  TextColumn get reminderStyle =>
      text().withDefault(const Constant('notify'))();
  TextColumn get reminderSound => text().withDefault(const Constant(''))();

  /// v16: see [Tasks.endReminderEnabled] and [Tasks.endReminderLeadMinutes].
  BoolColumn get endReminderEnabled =>
      boolean().withDefault(const Constant(false))();
  // Drift's way to write a column CHECK: the getter names its own column.
  IntColumn get endReminderLeadMinutes => integer()
      // ignore: recursive_getters
      .check(endReminderLeadMinutes.isBetweenValues(0, 1440))
      .withDefault(const Constant(0))();

  /// Mirrors [Tasks.customConstraints], minus `actual_cost`, which this table
  /// does not have. A template materialises into tasks, so a template row the
  /// tasks table would reject is a deferred failure.
  @override
  List<String> get customConstraints => [
        'CHECK (length(title) BETWEEN 1 AND 200)',
        "CHECK (start_time GLOB '[0-2][0-9]:[0-5][0-9]' "
            "AND start_time <= '23:59')",
        "CHECK (end_time GLOB '[0-2][0-9]:[0-5][0-9]' "
            "AND end_time <= '23:59')",
        'CHECK (estimated_cost >= 0.0)',
        'CHECK (reminder_lead_minutes BETWEEN 0 AND 1440)',
      ];

  @override
  Set<Column> get primaryKey => {id};
}

/// Simple key-value store for user preferences.
class Preferences extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

/// Standalone tasks not connected to calendar.
class TodoItems extends Table {
  TextColumn get id => text()();
  TextColumn get title => text().withLength(min: 1, max: 200)();
  TextColumn get description => text().withDefault(const Constant(''))();
  BoolColumn get completed => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  // v7: Added — tracks last modification for display/sorting
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  TextColumn get itemType => text().withDefault(const Constant('note'))();
  IntColumn get durationMinutes => integer().withDefault(const Constant(0))();
  TextColumn get checklistJson => text().withDefault(const Constant(''))();
  TextColumn get audioFilePath => text().withDefault(const Constant(''))();
  // v8: Added — wall-clock trigger moment for alarm items (null otherwise)
  DateTimeColumn get scheduledAt => dateTime().nullable()();
  // v8: Added — whether an alarm is armed; one-shot alarms flip to false on fire
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();

  /// v12: sample content, hidden when the demo-data switch is off.
  ///
  /// The rows are kept and filtered rather than deleted, so turning the switch
  /// back on restores exactly what was there — including any edits the user
  /// made to a sample. A toggle that destroys data is not a toggle.
  ///
  /// Demo rows are also excluded from the OS notification schedule, or a
  /// sample alarm would genuinely go off on the user's phone.
  BoolColumn get isDemo => boolean().withDefault(const Constant(false))();

  /// v14: weekdays a repeating alarm rings on, as `RepeatDays.mask`; 0 is a
  /// one-shot alarm.
  IntColumn get repeatDays => integer().withDefault(const Constant(0))();

  /// v14: when a running timer reaches zero; null when it is not running.
  DateTimeColumn get timerEndsAt => dateTime().nullable()();

  /// v14: seconds left on a paused timer; null when it is not paused.
  IntColumn get timerRemainingSeconds => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// v13: things bought that may need returning, or are under warranty.
///
/// Deliberately its own table rather than a `TodoItems` type: none of the
/// fields overlap, and the todo table is watched by the in-app alarm service,
/// which has no business seeing purchases.
///
/// Deadlines are not stored. They are derived from [startDate] plus the
/// window, so there is one source of truth and editing a window cannot leave a
/// stale deadline behind.
///
/// Table, column and status names ship to devices; renaming any of them is a
/// migration.
@DataClassName('PurchaseRow')
class Purchases extends Table {
  TextColumn get id => text()();
  TextColumn get itemName => text()();
  TextColumn get store => text().withDefault(const Constant(''))();

  /// Purchase or delivery date, `YYYY-MM-DD`. Text, not a `DateTimeColumn`:
  /// a date stored as a UTC instant moves to the previous day in any zone
  /// west of Greenwich.
  TextColumn get startDate => text()();

  /// Days allowed for a return; null when no return is tracked.
  IntColumn get returnWindowDays => integer().nullable()();

  /// v17: warranty length, in [warrantyUnit]s; null when none is tracked.
  /// Replaced `warranty_months`, so "90 days" and "2 years" are exact.
  IntColumn get warrantyAmount => integer().nullable()();

  /// v17: `day`, `month` or `year` (`DurationUnit.warrantyUnits`); null
  /// exactly when [warrantyAmount] is.
  TextColumn get warrantyUnit => text().nullable()();
  TextColumn get notes => text().withDefault(const Constant(''))();

  /// `open`, `returned` or `kept` — see `PurchaseStatus`.
  TextColumn get status => text().withDefault(const Constant('open'))();

  /// On by default, unlike task reminders: entering a return window is the
  /// opt-in, and a deadline tracker that does not remind is a list.
  BoolColumn get remindersEnabled =>
      boolean().withDefault(const Constant(true))();
  IntColumn get returnLeadDays => integer().withDefault(const Constant(3))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  BoolColumn get isDemo => boolean().withDefault(const Constant(false))();

  /// v15: the receipt this item shares with others; null for an item that
  /// is its own receipt. Not a foreign key: a receipt is the group, not a
  /// row, so deleting the first item must not take the others with it.
  TextColumn get receiptId => text().nullable()();

  /// v17: who sold the item when not the store itself ("Sold by: …").
  TextColumn get seller => text().withDefault(const Constant(''))();

  /// v15: the retailer's order or receipt number.
  TextColumn get orderNumber => text().withDefault(const Constant(''))();

  /// v15: units bought of this product.
  IntColumn get quantity => integer().withDefault(const Constant(1))();

  /// v15: what was paid for the line (all units) in cents; null when not
  /// recorded.
  IntColumn get priceCents => integer().nullable()();

  /// Mirrors `validatePurchaseFields` (ADR 0004). Inline literals for the
  /// reason given on [Tasks.customConstraints]: drift's generator emits a
  /// `const` reference as no constraint at all.
  ///
  /// `date(start_date) IS start_date` rejects both a malformed value and a
  /// well-formed impossible one: SQLite normalises `2026-02-30` to
  /// `2026-03-02`, which then fails the comparison.
  @override
  List<String> get customConstraints => [
        'CHECK (length(trim(item_name)) BETWEEN 1 AND 200)',
        'CHECK (length(store) <= 100)',
        'CHECK (length(notes) <= 1000)',
        "CHECK (start_date GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]' "
            'AND date(start_date) IS start_date)',
        'CHECK (return_window_days IS NULL '
            'OR return_window_days BETWEEN 1 AND 365)',
        "CHECK (warranty_unit IS NULL OR warranty_unit IN ('day', 'month', 'year'))",
        'CHECK ((warranty_amount IS NULL) = (warranty_unit IS NULL))',
        'CHECK (warranty_amount IS NULL '
            "OR (warranty_unit = 'day' AND warranty_amount BETWEEN 1 AND 7305) "
            "OR (warranty_unit = 'month' AND warranty_amount BETWEEN 1 AND 240) "
            "OR (warranty_unit = 'year' AND warranty_amount BETWEEN 1 AND 20))",
        'CHECK (return_window_days IS NOT NULL OR warranty_amount IS NOT NULL)',
        'CHECK (length(seller) <= 100)',
        "CHECK (status IN ('open', 'returned', 'kept'))",
        'CHECK (return_lead_days BETWEEN 1 AND 30)',
        'CHECK (length(order_number) <= 64)',
        'CHECK (quantity BETWEEN 1 AND 999)',
        'CHECK (price_cents IS NULL OR price_cents BETWEEN 0 AND 100000000)',
      ];

  @override
  Set<Column> get primaryKey => {id};
}

/// v18: a return window or warranty the user confirmed for a store, or for
/// one seller at a store (plan 0003, ADR 0023). Suggestions on the receipt
/// review use these before a store's typical policy.
///
/// Keyed by the normalised names (`StorePolicy.key`), so "amazon" and
/// "Amazon " are one store; the names as the user wrote them are kept for
/// display.
@DataClassName('StorePolicyRow')
class StorePolicies extends Table {
  TextColumn get storeKey => text()();

  /// Empty for the store as a whole.
  TextColumn get sellerKey => text().withDefault(const Constant(''))();
  TextColumn get store => text()();
  TextColumn get seller => text().withDefault(const Constant(''))();
  IntColumn get returnWindowDays => integer().nullable()();
  IntColumn get warrantyAmount => integer().nullable()();
  TextColumn get warrantyUnit => text().nullable()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {storeKey, sellerKey};

  /// The same rules as `validateStorePolicy`, and the warranty rules of
  /// [Purchases].
  @override
  List<String> get customConstraints => [
        'CHECK (length(trim(store)) BETWEEN 1 AND 100)',
        'CHECK (length(seller) <= 100)',
        'CHECK (return_window_days IS NULL '
            'OR return_window_days BETWEEN 1 AND 365)',
        "CHECK (warranty_unit IS NULL OR warranty_unit IN ('day', 'month', 'year'))",
        'CHECK ((warranty_amount IS NULL) = (warranty_unit IS NULL))',
        'CHECK (warranty_amount IS NULL '
            "OR (warranty_unit = 'day' AND warranty_amount BETWEEN 1 AND 7305) "
            "OR (warranty_unit = 'month' AND warranty_amount BETWEEN 1 AND 240) "
            "OR (warranty_unit = 'year' AND warranty_amount BETWEEN 1 AND 20))",
        'CHECK (return_window_days IS NOT NULL OR warranty_amount IS NOT NULL)',
      ];
}

/// v19: one anonymous record per confirmed receipt import: what the receipt
/// had, what the app suggested, and what the user kept (plan 0003, ADR 0023).
///
/// **No item names, prices, order numbers, addresses, card digits or free
/// text.** Only counts, flags, policy numbers and the store, which is a
/// policy key. Nothing reads these off the device. `receipt_findings_test`
/// pins the column list, so a new column fails until ADR 0023 says why it
/// is needed.
@DataClassName('ReceiptFindingRow')
class ReceiptFindings extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get observedAt => dateTime()();

  /// The store as saved, or empty when none was given.
  TextColumn get store => text().withDefault(const Constant(''))();
  IntColumn get parserVersion => integer()();
  IntColumn get itemCount => integer()();
  IntColumn get itemsWithPrice => integer()();
  IntColumn get itemsWithReturnBy => integer()();
  IntColumn get itemsWithWarranty => integer()();
  IntColumn get sellerCount => integer()();
  BoolColumn get hasDate => boolean()();
  BoolColumn get hasOrderNumber => boolean()();

  /// Whether any item's printed return date was a holiday extension.
  BoolColumn get holiday => boolean()();

  /// A window or warranty printed for the whole receipt.
  IntColumn get printedWindowDays => integer().nullable()();
  IntColumn get printedWarrantyAmount => integer().nullable()();
  TextColumn get printedWarrantyUnit => text().nullable()();

  /// What the app suggested for the receipt's window, and from where
  /// (`ValueSource.name`).
  IntColumn get suggestedWindowDays => integer().nullable()();
  TextColumn get suggestedWindowSource => text()();

  /// What the user kept for items with no printed date of their own.
  IntColumn get savedWindowDays => integer().nullable()();
  IntColumn get savedWarrantyAmount => integer().nullable()();
  TextColumn get savedWarrantyUnit => text().nullable()();

  @override
  List<String> get customConstraints => [
        'CHECK (length(store) <= 100)',
        'CHECK (item_count >= 0 AND items_with_price BETWEEN 0 AND item_count '
            'AND items_with_return_by BETWEEN 0 AND item_count '
            'AND items_with_warranty BETWEEN 0 AND item_count '
            'AND seller_count >= 0)',
      ];
}

/// v19: a policy suggestion the user dismissed on the Stores view, so it is
/// not offered again (plan 0003).
@DataClassName('SuggestionDismissalRow')
class SuggestionDismissals extends Table {
  TextColumn get storeKey => text()();

  /// `window` or `warranty`.
  TextColumn get field => text()();

  /// The suggested value as stored: days ("30"), or amount and unit
  /// ("1 year").
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {storeKey, field, value};

  @override
  List<String> get customConstraints => [
        "CHECK (field IN ('window', 'warranty'))",
      ];
}
