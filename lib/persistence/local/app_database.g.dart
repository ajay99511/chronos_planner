// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $DayPlansTable extends DayPlans with TableInfo<$DayPlansTable, DayPlan> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DayPlansTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _dateMeta = const VerificationMeta('date');
  @override
  late final GeneratedColumn<DateTime> date = GeneratedColumn<DateTime>(
      'date', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _weekKeyMeta =
      const VerificationMeta('weekKey');
  @override
  late final GeneratedColumn<String> weekKey = GeneratedColumn<String>(
      'week_key', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [id, date, weekKey];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'day_plans';
  @override
  VerificationContext validateIntegrity(Insertable<DayPlan> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('date')) {
      context.handle(
          _dateMeta, date.isAcceptableOrUnknown(data['date']!, _dateMeta));
    } else if (isInserting) {
      context.missing(_dateMeta);
    }
    if (data.containsKey('week_key')) {
      context.handle(_weekKeyMeta,
          weekKey.isAcceptableOrUnknown(data['week_key']!, _weekKeyMeta));
    } else if (isInserting) {
      context.missing(_weekKeyMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DayPlan map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DayPlan(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      date: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}date'])!,
      weekKey: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}week_key'])!,
    );
  }

  @override
  $DayPlansTable createAlias(String alias) {
    return $DayPlansTable(attachedDatabase, alias);
  }
}

class DayPlan extends DataClass implements Insertable<DayPlan> {
  final String id;
  final DateTime date;
  final String weekKey;
  const DayPlan({required this.id, required this.date, required this.weekKey});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['date'] = Variable<DateTime>(date);
    map['week_key'] = Variable<String>(weekKey);
    return map;
  }

  DayPlansCompanion toCompanion(bool nullToAbsent) {
    return DayPlansCompanion(
      id: Value(id),
      date: Value(date),
      weekKey: Value(weekKey),
    );
  }

  factory DayPlan.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DayPlan(
      id: serializer.fromJson<String>(json['id']),
      date: serializer.fromJson<DateTime>(json['date']),
      weekKey: serializer.fromJson<String>(json['weekKey']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'date': serializer.toJson<DateTime>(date),
      'weekKey': serializer.toJson<String>(weekKey),
    };
  }

  DayPlan copyWith({String? id, DateTime? date, String? weekKey}) => DayPlan(
        id: id ?? this.id,
        date: date ?? this.date,
        weekKey: weekKey ?? this.weekKey,
      );
  DayPlan copyWithCompanion(DayPlansCompanion data) {
    return DayPlan(
      id: data.id.present ? data.id.value : this.id,
      date: data.date.present ? data.date.value : this.date,
      weekKey: data.weekKey.present ? data.weekKey.value : this.weekKey,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DayPlan(')
          ..write('id: $id, ')
          ..write('date: $date, ')
          ..write('weekKey: $weekKey')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, date, weekKey);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DayPlan &&
          other.id == this.id &&
          other.date == this.date &&
          other.weekKey == this.weekKey);
}

class DayPlansCompanion extends UpdateCompanion<DayPlan> {
  final Value<String> id;
  final Value<DateTime> date;
  final Value<String> weekKey;
  final Value<int> rowid;
  const DayPlansCompanion({
    this.id = const Value.absent(),
    this.date = const Value.absent(),
    this.weekKey = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DayPlansCompanion.insert({
    required String id,
    required DateTime date,
    required String weekKey,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        date = Value(date),
        weekKey = Value(weekKey);
  static Insertable<DayPlan> custom({
    Expression<String>? id,
    Expression<DateTime>? date,
    Expression<String>? weekKey,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (date != null) 'date': date,
      if (weekKey != null) 'week_key': weekKey,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DayPlansCompanion copyWith(
      {Value<String>? id,
      Value<DateTime>? date,
      Value<String>? weekKey,
      Value<int>? rowid}) {
    return DayPlansCompanion(
      id: id ?? this.id,
      date: date ?? this.date,
      weekKey: weekKey ?? this.weekKey,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (date.present) {
      map['date'] = Variable<DateTime>(date.value);
    }
    if (weekKey.present) {
      map['week_key'] = Variable<String>(weekKey.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DayPlansCompanion(')
          ..write('id: $id, ')
          ..write('date: $date, ')
          ..write('weekKey: $weekKey, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TasksTable extends Tasks with TableInfo<$TasksTable, Task> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TasksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
      'title', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 200),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _descriptionMeta =
      const VerificationMeta('description');
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
      'description', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _startTimeMeta =
      const VerificationMeta('startTime');
  @override
  late final GeneratedColumn<String> startTime = GeneratedColumn<String>(
      'start_time', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _endTimeMeta =
      const VerificationMeta('endTime');
  @override
  late final GeneratedColumn<String> endTime = GeneratedColumn<String>(
      'end_time', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
      'type', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _priorityMeta =
      const VerificationMeta('priority');
  @override
  late final GeneratedColumn<String> priority = GeneratedColumn<String>(
      'priority', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('medium'));
  static const VerificationMeta _energyLevelMeta =
      const VerificationMeta('energyLevel');
  @override
  late final GeneratedColumn<String> energyLevel = GeneratedColumn<String>(
      'energy_level', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('medium'));
  static const VerificationMeta _estimatedCostMeta =
      const VerificationMeta('estimatedCost');
  @override
  late final GeneratedColumn<double> estimatedCost = GeneratedColumn<double>(
      'estimated_cost', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0.0));
  static const VerificationMeta _actualCostMeta =
      const VerificationMeta('actualCost');
  @override
  late final GeneratedColumn<double> actualCost = GeneratedColumn<double>(
      'actual_cost', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0.0));
  static const VerificationMeta _completedMeta =
      const VerificationMeta('completed');
  @override
  late final GeneratedColumn<bool> completed = GeneratedColumn<bool>(
      'completed', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("completed" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _dayPlanIdMeta =
      const VerificationMeta('dayPlanId');
  @override
  late final GeneratedColumn<String> dayPlanId = GeneratedColumn<String>(
      'day_plan_id', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES day_plans (id) ON DELETE CASCADE'));
  static const VerificationMeta _sourceTemplateIdMeta =
      const VerificationMeta('sourceTemplateId');
  @override
  late final GeneratedColumn<String> sourceTemplateId = GeneratedColumn<String>(
      'source_template_id', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _reminderEnabledMeta =
      const VerificationMeta('reminderEnabled');
  @override
  late final GeneratedColumn<bool> reminderEnabled = GeneratedColumn<bool>(
      'reminder_enabled', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("reminder_enabled" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _reminderLeadMinutesMeta =
      const VerificationMeta('reminderLeadMinutes');
  @override
  late final GeneratedColumn<int> reminderLeadMinutes = GeneratedColumn<int>(
      'reminder_lead_minutes', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(10));
  static const VerificationMeta _reminderStyleMeta =
      const VerificationMeta('reminderStyle');
  @override
  late final GeneratedColumn<String> reminderStyle = GeneratedColumn<String>(
      'reminder_style', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('notify'));
  static const VerificationMeta _reminderSoundMeta =
      const VerificationMeta('reminderSound');
  @override
  late final GeneratedColumn<String> reminderSound = GeneratedColumn<String>(
      'reminder_sound', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _endReminderEnabledMeta =
      const VerificationMeta('endReminderEnabled');
  @override
  late final GeneratedColumn<bool> endReminderEnabled = GeneratedColumn<bool>(
      'end_reminder_enabled', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("end_reminder_enabled" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _endReminderLeadMinutesMeta =
      const VerificationMeta('endReminderLeadMinutes');
  @override
  late final GeneratedColumn<int> endReminderLeadMinutes = GeneratedColumn<int>(
      'end_reminder_lead_minutes', aliasedName, false,
      check: () =>
          ComparableExpr(endReminderLeadMinutes).isBetweenValues(0, 1440),
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  @override
  List<GeneratedColumn> get $columns => [
        id,
        title,
        description,
        startTime,
        endTime,
        type,
        priority,
        energyLevel,
        estimatedCost,
        actualCost,
        completed,
        dayPlanId,
        sourceTemplateId,
        reminderEnabled,
        reminderLeadMinutes,
        reminderStyle,
        reminderSound,
        endReminderEnabled,
        endReminderLeadMinutes
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'tasks';
  @override
  VerificationContext validateIntegrity(Insertable<Task> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
          _titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('description')) {
      context.handle(
          _descriptionMeta,
          description.isAcceptableOrUnknown(
              data['description']!, _descriptionMeta));
    }
    if (data.containsKey('start_time')) {
      context.handle(_startTimeMeta,
          startTime.isAcceptableOrUnknown(data['start_time']!, _startTimeMeta));
    } else if (isInserting) {
      context.missing(_startTimeMeta);
    }
    if (data.containsKey('end_time')) {
      context.handle(_endTimeMeta,
          endTime.isAcceptableOrUnknown(data['end_time']!, _endTimeMeta));
    } else if (isInserting) {
      context.missing(_endTimeMeta);
    }
    if (data.containsKey('type')) {
      context.handle(
          _typeMeta, type.isAcceptableOrUnknown(data['type']!, _typeMeta));
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('priority')) {
      context.handle(_priorityMeta,
          priority.isAcceptableOrUnknown(data['priority']!, _priorityMeta));
    }
    if (data.containsKey('energy_level')) {
      context.handle(
          _energyLevelMeta,
          energyLevel.isAcceptableOrUnknown(
              data['energy_level']!, _energyLevelMeta));
    }
    if (data.containsKey('estimated_cost')) {
      context.handle(
          _estimatedCostMeta,
          estimatedCost.isAcceptableOrUnknown(
              data['estimated_cost']!, _estimatedCostMeta));
    }
    if (data.containsKey('actual_cost')) {
      context.handle(
          _actualCostMeta,
          actualCost.isAcceptableOrUnknown(
              data['actual_cost']!, _actualCostMeta));
    }
    if (data.containsKey('completed')) {
      context.handle(_completedMeta,
          completed.isAcceptableOrUnknown(data['completed']!, _completedMeta));
    }
    if (data.containsKey('day_plan_id')) {
      context.handle(
          _dayPlanIdMeta,
          dayPlanId.isAcceptableOrUnknown(
              data['day_plan_id']!, _dayPlanIdMeta));
    } else if (isInserting) {
      context.missing(_dayPlanIdMeta);
    }
    if (data.containsKey('source_template_id')) {
      context.handle(
          _sourceTemplateIdMeta,
          sourceTemplateId.isAcceptableOrUnknown(
              data['source_template_id']!, _sourceTemplateIdMeta));
    }
    if (data.containsKey('reminder_enabled')) {
      context.handle(
          _reminderEnabledMeta,
          reminderEnabled.isAcceptableOrUnknown(
              data['reminder_enabled']!, _reminderEnabledMeta));
    }
    if (data.containsKey('reminder_lead_minutes')) {
      context.handle(
          _reminderLeadMinutesMeta,
          reminderLeadMinutes.isAcceptableOrUnknown(
              data['reminder_lead_minutes']!, _reminderLeadMinutesMeta));
    }
    if (data.containsKey('reminder_style')) {
      context.handle(
          _reminderStyleMeta,
          reminderStyle.isAcceptableOrUnknown(
              data['reminder_style']!, _reminderStyleMeta));
    }
    if (data.containsKey('reminder_sound')) {
      context.handle(
          _reminderSoundMeta,
          reminderSound.isAcceptableOrUnknown(
              data['reminder_sound']!, _reminderSoundMeta));
    }
    if (data.containsKey('end_reminder_enabled')) {
      context.handle(
          _endReminderEnabledMeta,
          endReminderEnabled.isAcceptableOrUnknown(
              data['end_reminder_enabled']!, _endReminderEnabledMeta));
    }
    if (data.containsKey('end_reminder_lead_minutes')) {
      context.handle(
          _endReminderLeadMinutesMeta,
          endReminderLeadMinutes.isAcceptableOrUnknown(
              data['end_reminder_lead_minutes']!, _endReminderLeadMinutesMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Task map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Task(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      title: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}title'])!,
      description: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}description'])!,
      startTime: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}start_time'])!,
      endTime: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}end_time'])!,
      type: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}type'])!,
      priority: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}priority'])!,
      energyLevel: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}energy_level'])!,
      estimatedCost: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}estimated_cost'])!,
      actualCost: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}actual_cost'])!,
      completed: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}completed'])!,
      dayPlanId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}day_plan_id'])!,
      sourceTemplateId: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}source_template_id'])!,
      reminderEnabled: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}reminder_enabled'])!,
      reminderLeadMinutes: attachedDatabase.typeMapping.read(
          DriftSqlType.int, data['${effectivePrefix}reminder_lead_minutes'])!,
      reminderStyle: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}reminder_style'])!,
      reminderSound: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}reminder_sound'])!,
      endReminderEnabled: attachedDatabase.typeMapping.read(
          DriftSqlType.bool, data['${effectivePrefix}end_reminder_enabled'])!,
      endReminderLeadMinutes: attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}end_reminder_lead_minutes'])!,
    );
  }

  @override
  $TasksTable createAlias(String alias) {
    return $TasksTable(attachedDatabase, alias);
  }
}

class Task extends DataClass implements Insertable<Task> {
  final String id;
  final String title;
  final String description;
  final String startTime;
  final String endTime;
  final String type;
  final String priority;
  final String energyLevel;
  final double estimatedCost;
  final double actualCost;
  final bool completed;
  final String dayPlanId;
  final String sourceTemplateId;

  /// v11: whether to notify before this task starts.
  ///
  /// Default off. A planner that begins notifying about everything the moment
  /// it updates is a planner people uninstall.
  final bool reminderEnabled;

  /// v11: minutes before [startTime] to notify. 0 means "when it starts".
  final int reminderLeadMinutes;

  /// v14: how the reminder alerts — `notify` (a notification) or `ring`
  /// (an alarm that loops [reminderSound] until stopped). See
  /// `ReminderStyle`; an unknown value reads as `notify`.
  final String reminderStyle;

  /// v14: the song a ringing reminder plays, as stored by `AudioStore`
  /// (relative to the documents directory). Empty is the device's alarm
  /// sound.
  final String reminderSound;

  /// v16: whether to also notify before this task ends. Independent of
  /// [reminderEnabled], which is about the start; [reminderStyle] and
  /// [reminderSound] serve both.
  final bool endReminderEnabled;

  /// v16: minutes before [endTime] to notify. 0 means "when it ends".
  ///
  /// A column-level CHECK, unlike [reminderLeadMinutes]'s table-level one,
  /// so a database upgraded by ALTER TABLE gets exactly the constraint a
  /// fresh one does.
  final int endReminderLeadMinutes;
  const Task(
      {required this.id,
      required this.title,
      required this.description,
      required this.startTime,
      required this.endTime,
      required this.type,
      required this.priority,
      required this.energyLevel,
      required this.estimatedCost,
      required this.actualCost,
      required this.completed,
      required this.dayPlanId,
      required this.sourceTemplateId,
      required this.reminderEnabled,
      required this.reminderLeadMinutes,
      required this.reminderStyle,
      required this.reminderSound,
      required this.endReminderEnabled,
      required this.endReminderLeadMinutes});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['title'] = Variable<String>(title);
    map['description'] = Variable<String>(description);
    map['start_time'] = Variable<String>(startTime);
    map['end_time'] = Variable<String>(endTime);
    map['type'] = Variable<String>(type);
    map['priority'] = Variable<String>(priority);
    map['energy_level'] = Variable<String>(energyLevel);
    map['estimated_cost'] = Variable<double>(estimatedCost);
    map['actual_cost'] = Variable<double>(actualCost);
    map['completed'] = Variable<bool>(completed);
    map['day_plan_id'] = Variable<String>(dayPlanId);
    map['source_template_id'] = Variable<String>(sourceTemplateId);
    map['reminder_enabled'] = Variable<bool>(reminderEnabled);
    map['reminder_lead_minutes'] = Variable<int>(reminderLeadMinutes);
    map['reminder_style'] = Variable<String>(reminderStyle);
    map['reminder_sound'] = Variable<String>(reminderSound);
    map['end_reminder_enabled'] = Variable<bool>(endReminderEnabled);
    map['end_reminder_lead_minutes'] = Variable<int>(endReminderLeadMinutes);
    return map;
  }

  TasksCompanion toCompanion(bool nullToAbsent) {
    return TasksCompanion(
      id: Value(id),
      title: Value(title),
      description: Value(description),
      startTime: Value(startTime),
      endTime: Value(endTime),
      type: Value(type),
      priority: Value(priority),
      energyLevel: Value(energyLevel),
      estimatedCost: Value(estimatedCost),
      actualCost: Value(actualCost),
      completed: Value(completed),
      dayPlanId: Value(dayPlanId),
      sourceTemplateId: Value(sourceTemplateId),
      reminderEnabled: Value(reminderEnabled),
      reminderLeadMinutes: Value(reminderLeadMinutes),
      reminderStyle: Value(reminderStyle),
      reminderSound: Value(reminderSound),
      endReminderEnabled: Value(endReminderEnabled),
      endReminderLeadMinutes: Value(endReminderLeadMinutes),
    );
  }

  factory Task.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Task(
      id: serializer.fromJson<String>(json['id']),
      title: serializer.fromJson<String>(json['title']),
      description: serializer.fromJson<String>(json['description']),
      startTime: serializer.fromJson<String>(json['startTime']),
      endTime: serializer.fromJson<String>(json['endTime']),
      type: serializer.fromJson<String>(json['type']),
      priority: serializer.fromJson<String>(json['priority']),
      energyLevel: serializer.fromJson<String>(json['energyLevel']),
      estimatedCost: serializer.fromJson<double>(json['estimatedCost']),
      actualCost: serializer.fromJson<double>(json['actualCost']),
      completed: serializer.fromJson<bool>(json['completed']),
      dayPlanId: serializer.fromJson<String>(json['dayPlanId']),
      sourceTemplateId: serializer.fromJson<String>(json['sourceTemplateId']),
      reminderEnabled: serializer.fromJson<bool>(json['reminderEnabled']),
      reminderLeadMinutes:
          serializer.fromJson<int>(json['reminderLeadMinutes']),
      reminderStyle: serializer.fromJson<String>(json['reminderStyle']),
      reminderSound: serializer.fromJson<String>(json['reminderSound']),
      endReminderEnabled: serializer.fromJson<bool>(json['endReminderEnabled']),
      endReminderLeadMinutes:
          serializer.fromJson<int>(json['endReminderLeadMinutes']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'title': serializer.toJson<String>(title),
      'description': serializer.toJson<String>(description),
      'startTime': serializer.toJson<String>(startTime),
      'endTime': serializer.toJson<String>(endTime),
      'type': serializer.toJson<String>(type),
      'priority': serializer.toJson<String>(priority),
      'energyLevel': serializer.toJson<String>(energyLevel),
      'estimatedCost': serializer.toJson<double>(estimatedCost),
      'actualCost': serializer.toJson<double>(actualCost),
      'completed': serializer.toJson<bool>(completed),
      'dayPlanId': serializer.toJson<String>(dayPlanId),
      'sourceTemplateId': serializer.toJson<String>(sourceTemplateId),
      'reminderEnabled': serializer.toJson<bool>(reminderEnabled),
      'reminderLeadMinutes': serializer.toJson<int>(reminderLeadMinutes),
      'reminderStyle': serializer.toJson<String>(reminderStyle),
      'reminderSound': serializer.toJson<String>(reminderSound),
      'endReminderEnabled': serializer.toJson<bool>(endReminderEnabled),
      'endReminderLeadMinutes': serializer.toJson<int>(endReminderLeadMinutes),
    };
  }

  Task copyWith(
          {String? id,
          String? title,
          String? description,
          String? startTime,
          String? endTime,
          String? type,
          String? priority,
          String? energyLevel,
          double? estimatedCost,
          double? actualCost,
          bool? completed,
          String? dayPlanId,
          String? sourceTemplateId,
          bool? reminderEnabled,
          int? reminderLeadMinutes,
          String? reminderStyle,
          String? reminderSound,
          bool? endReminderEnabled,
          int? endReminderLeadMinutes}) =>
      Task(
        id: id ?? this.id,
        title: title ?? this.title,
        description: description ?? this.description,
        startTime: startTime ?? this.startTime,
        endTime: endTime ?? this.endTime,
        type: type ?? this.type,
        priority: priority ?? this.priority,
        energyLevel: energyLevel ?? this.energyLevel,
        estimatedCost: estimatedCost ?? this.estimatedCost,
        actualCost: actualCost ?? this.actualCost,
        completed: completed ?? this.completed,
        dayPlanId: dayPlanId ?? this.dayPlanId,
        sourceTemplateId: sourceTemplateId ?? this.sourceTemplateId,
        reminderEnabled: reminderEnabled ?? this.reminderEnabled,
        reminderLeadMinutes: reminderLeadMinutes ?? this.reminderLeadMinutes,
        reminderStyle: reminderStyle ?? this.reminderStyle,
        reminderSound: reminderSound ?? this.reminderSound,
        endReminderEnabled: endReminderEnabled ?? this.endReminderEnabled,
        endReminderLeadMinutes:
            endReminderLeadMinutes ?? this.endReminderLeadMinutes,
      );
  Task copyWithCompanion(TasksCompanion data) {
    return Task(
      id: data.id.present ? data.id.value : this.id,
      title: data.title.present ? data.title.value : this.title,
      description:
          data.description.present ? data.description.value : this.description,
      startTime: data.startTime.present ? data.startTime.value : this.startTime,
      endTime: data.endTime.present ? data.endTime.value : this.endTime,
      type: data.type.present ? data.type.value : this.type,
      priority: data.priority.present ? data.priority.value : this.priority,
      energyLevel:
          data.energyLevel.present ? data.energyLevel.value : this.energyLevel,
      estimatedCost: data.estimatedCost.present
          ? data.estimatedCost.value
          : this.estimatedCost,
      actualCost:
          data.actualCost.present ? data.actualCost.value : this.actualCost,
      completed: data.completed.present ? data.completed.value : this.completed,
      dayPlanId: data.dayPlanId.present ? data.dayPlanId.value : this.dayPlanId,
      sourceTemplateId: data.sourceTemplateId.present
          ? data.sourceTemplateId.value
          : this.sourceTemplateId,
      reminderEnabled: data.reminderEnabled.present
          ? data.reminderEnabled.value
          : this.reminderEnabled,
      reminderLeadMinutes: data.reminderLeadMinutes.present
          ? data.reminderLeadMinutes.value
          : this.reminderLeadMinutes,
      reminderStyle: data.reminderStyle.present
          ? data.reminderStyle.value
          : this.reminderStyle,
      reminderSound: data.reminderSound.present
          ? data.reminderSound.value
          : this.reminderSound,
      endReminderEnabled: data.endReminderEnabled.present
          ? data.endReminderEnabled.value
          : this.endReminderEnabled,
      endReminderLeadMinutes: data.endReminderLeadMinutes.present
          ? data.endReminderLeadMinutes.value
          : this.endReminderLeadMinutes,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Task(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('description: $description, ')
          ..write('startTime: $startTime, ')
          ..write('endTime: $endTime, ')
          ..write('type: $type, ')
          ..write('priority: $priority, ')
          ..write('energyLevel: $energyLevel, ')
          ..write('estimatedCost: $estimatedCost, ')
          ..write('actualCost: $actualCost, ')
          ..write('completed: $completed, ')
          ..write('dayPlanId: $dayPlanId, ')
          ..write('sourceTemplateId: $sourceTemplateId, ')
          ..write('reminderEnabled: $reminderEnabled, ')
          ..write('reminderLeadMinutes: $reminderLeadMinutes, ')
          ..write('reminderStyle: $reminderStyle, ')
          ..write('reminderSound: $reminderSound, ')
          ..write('endReminderEnabled: $endReminderEnabled, ')
          ..write('endReminderLeadMinutes: $endReminderLeadMinutes')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      title,
      description,
      startTime,
      endTime,
      type,
      priority,
      energyLevel,
      estimatedCost,
      actualCost,
      completed,
      dayPlanId,
      sourceTemplateId,
      reminderEnabled,
      reminderLeadMinutes,
      reminderStyle,
      reminderSound,
      endReminderEnabled,
      endReminderLeadMinutes);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Task &&
          other.id == this.id &&
          other.title == this.title &&
          other.description == this.description &&
          other.startTime == this.startTime &&
          other.endTime == this.endTime &&
          other.type == this.type &&
          other.priority == this.priority &&
          other.energyLevel == this.energyLevel &&
          other.estimatedCost == this.estimatedCost &&
          other.actualCost == this.actualCost &&
          other.completed == this.completed &&
          other.dayPlanId == this.dayPlanId &&
          other.sourceTemplateId == this.sourceTemplateId &&
          other.reminderEnabled == this.reminderEnabled &&
          other.reminderLeadMinutes == this.reminderLeadMinutes &&
          other.reminderStyle == this.reminderStyle &&
          other.reminderSound == this.reminderSound &&
          other.endReminderEnabled == this.endReminderEnabled &&
          other.endReminderLeadMinutes == this.endReminderLeadMinutes);
}

class TasksCompanion extends UpdateCompanion<Task> {
  final Value<String> id;
  final Value<String> title;
  final Value<String> description;
  final Value<String> startTime;
  final Value<String> endTime;
  final Value<String> type;
  final Value<String> priority;
  final Value<String> energyLevel;
  final Value<double> estimatedCost;
  final Value<double> actualCost;
  final Value<bool> completed;
  final Value<String> dayPlanId;
  final Value<String> sourceTemplateId;
  final Value<bool> reminderEnabled;
  final Value<int> reminderLeadMinutes;
  final Value<String> reminderStyle;
  final Value<String> reminderSound;
  final Value<bool> endReminderEnabled;
  final Value<int> endReminderLeadMinutes;
  final Value<int> rowid;
  const TasksCompanion({
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.description = const Value.absent(),
    this.startTime = const Value.absent(),
    this.endTime = const Value.absent(),
    this.type = const Value.absent(),
    this.priority = const Value.absent(),
    this.energyLevel = const Value.absent(),
    this.estimatedCost = const Value.absent(),
    this.actualCost = const Value.absent(),
    this.completed = const Value.absent(),
    this.dayPlanId = const Value.absent(),
    this.sourceTemplateId = const Value.absent(),
    this.reminderEnabled = const Value.absent(),
    this.reminderLeadMinutes = const Value.absent(),
    this.reminderStyle = const Value.absent(),
    this.reminderSound = const Value.absent(),
    this.endReminderEnabled = const Value.absent(),
    this.endReminderLeadMinutes = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TasksCompanion.insert({
    required String id,
    required String title,
    this.description = const Value.absent(),
    required String startTime,
    required String endTime,
    required String type,
    this.priority = const Value.absent(),
    this.energyLevel = const Value.absent(),
    this.estimatedCost = const Value.absent(),
    this.actualCost = const Value.absent(),
    this.completed = const Value.absent(),
    required String dayPlanId,
    this.sourceTemplateId = const Value.absent(),
    this.reminderEnabled = const Value.absent(),
    this.reminderLeadMinutes = const Value.absent(),
    this.reminderStyle = const Value.absent(),
    this.reminderSound = const Value.absent(),
    this.endReminderEnabled = const Value.absent(),
    this.endReminderLeadMinutes = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        title = Value(title),
        startTime = Value(startTime),
        endTime = Value(endTime),
        type = Value(type),
        dayPlanId = Value(dayPlanId);
  static Insertable<Task> custom({
    Expression<String>? id,
    Expression<String>? title,
    Expression<String>? description,
    Expression<String>? startTime,
    Expression<String>? endTime,
    Expression<String>? type,
    Expression<String>? priority,
    Expression<String>? energyLevel,
    Expression<double>? estimatedCost,
    Expression<double>? actualCost,
    Expression<bool>? completed,
    Expression<String>? dayPlanId,
    Expression<String>? sourceTemplateId,
    Expression<bool>? reminderEnabled,
    Expression<int>? reminderLeadMinutes,
    Expression<String>? reminderStyle,
    Expression<String>? reminderSound,
    Expression<bool>? endReminderEnabled,
    Expression<int>? endReminderLeadMinutes,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (description != null) 'description': description,
      if (startTime != null) 'start_time': startTime,
      if (endTime != null) 'end_time': endTime,
      if (type != null) 'type': type,
      if (priority != null) 'priority': priority,
      if (energyLevel != null) 'energy_level': energyLevel,
      if (estimatedCost != null) 'estimated_cost': estimatedCost,
      if (actualCost != null) 'actual_cost': actualCost,
      if (completed != null) 'completed': completed,
      if (dayPlanId != null) 'day_plan_id': dayPlanId,
      if (sourceTemplateId != null) 'source_template_id': sourceTemplateId,
      if (reminderEnabled != null) 'reminder_enabled': reminderEnabled,
      if (reminderLeadMinutes != null)
        'reminder_lead_minutes': reminderLeadMinutes,
      if (reminderStyle != null) 'reminder_style': reminderStyle,
      if (reminderSound != null) 'reminder_sound': reminderSound,
      if (endReminderEnabled != null)
        'end_reminder_enabled': endReminderEnabled,
      if (endReminderLeadMinutes != null)
        'end_reminder_lead_minutes': endReminderLeadMinutes,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TasksCompanion copyWith(
      {Value<String>? id,
      Value<String>? title,
      Value<String>? description,
      Value<String>? startTime,
      Value<String>? endTime,
      Value<String>? type,
      Value<String>? priority,
      Value<String>? energyLevel,
      Value<double>? estimatedCost,
      Value<double>? actualCost,
      Value<bool>? completed,
      Value<String>? dayPlanId,
      Value<String>? sourceTemplateId,
      Value<bool>? reminderEnabled,
      Value<int>? reminderLeadMinutes,
      Value<String>? reminderStyle,
      Value<String>? reminderSound,
      Value<bool>? endReminderEnabled,
      Value<int>? endReminderLeadMinutes,
      Value<int>? rowid}) {
    return TasksCompanion(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      type: type ?? this.type,
      priority: priority ?? this.priority,
      energyLevel: energyLevel ?? this.energyLevel,
      estimatedCost: estimatedCost ?? this.estimatedCost,
      actualCost: actualCost ?? this.actualCost,
      completed: completed ?? this.completed,
      dayPlanId: dayPlanId ?? this.dayPlanId,
      sourceTemplateId: sourceTemplateId ?? this.sourceTemplateId,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      reminderLeadMinutes: reminderLeadMinutes ?? this.reminderLeadMinutes,
      reminderStyle: reminderStyle ?? this.reminderStyle,
      reminderSound: reminderSound ?? this.reminderSound,
      endReminderEnabled: endReminderEnabled ?? this.endReminderEnabled,
      endReminderLeadMinutes:
          endReminderLeadMinutes ?? this.endReminderLeadMinutes,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (startTime.present) {
      map['start_time'] = Variable<String>(startTime.value);
    }
    if (endTime.present) {
      map['end_time'] = Variable<String>(endTime.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (priority.present) {
      map['priority'] = Variable<String>(priority.value);
    }
    if (energyLevel.present) {
      map['energy_level'] = Variable<String>(energyLevel.value);
    }
    if (estimatedCost.present) {
      map['estimated_cost'] = Variable<double>(estimatedCost.value);
    }
    if (actualCost.present) {
      map['actual_cost'] = Variable<double>(actualCost.value);
    }
    if (completed.present) {
      map['completed'] = Variable<bool>(completed.value);
    }
    if (dayPlanId.present) {
      map['day_plan_id'] = Variable<String>(dayPlanId.value);
    }
    if (sourceTemplateId.present) {
      map['source_template_id'] = Variable<String>(sourceTemplateId.value);
    }
    if (reminderEnabled.present) {
      map['reminder_enabled'] = Variable<bool>(reminderEnabled.value);
    }
    if (reminderLeadMinutes.present) {
      map['reminder_lead_minutes'] = Variable<int>(reminderLeadMinutes.value);
    }
    if (reminderStyle.present) {
      map['reminder_style'] = Variable<String>(reminderStyle.value);
    }
    if (reminderSound.present) {
      map['reminder_sound'] = Variable<String>(reminderSound.value);
    }
    if (endReminderEnabled.present) {
      map['end_reminder_enabled'] = Variable<bool>(endReminderEnabled.value);
    }
    if (endReminderLeadMinutes.present) {
      map['end_reminder_lead_minutes'] =
          Variable<int>(endReminderLeadMinutes.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TasksCompanion(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('description: $description, ')
          ..write('startTime: $startTime, ')
          ..write('endTime: $endTime, ')
          ..write('type: $type, ')
          ..write('priority: $priority, ')
          ..write('energyLevel: $energyLevel, ')
          ..write('estimatedCost: $estimatedCost, ')
          ..write('actualCost: $actualCost, ')
          ..write('completed: $completed, ')
          ..write('dayPlanId: $dayPlanId, ')
          ..write('sourceTemplateId: $sourceTemplateId, ')
          ..write('reminderEnabled: $reminderEnabled, ')
          ..write('reminderLeadMinutes: $reminderLeadMinutes, ')
          ..write('reminderStyle: $reminderStyle, ')
          ..write('reminderSound: $reminderSound, ')
          ..write('endReminderEnabled: $endReminderEnabled, ')
          ..write('endReminderLeadMinutes: $endReminderLeadMinutes, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PlanTemplatesTable extends PlanTemplates
    with TableInfo<$PlanTemplatesTable, PlanTemplate> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PlanTemplatesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _descriptionMeta =
      const VerificationMeta('description');
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
      'description', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _isDemoMeta = const VerificationMeta('isDemo');
  @override
  late final GeneratedColumn<bool> isDemo = GeneratedColumn<bool>(
      'is_demo', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("is_demo" IN (0, 1))'),
      defaultValue: const Constant(false));
  @override
  List<GeneratedColumn> get $columns => [id, name, description, isDemo];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'plan_templates';
  @override
  VerificationContext validateIntegrity(Insertable<PlanTemplate> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('description')) {
      context.handle(
          _descriptionMeta,
          description.isAcceptableOrUnknown(
              data['description']!, _descriptionMeta));
    }
    if (data.containsKey('is_demo')) {
      context.handle(_isDemoMeta,
          isDemo.isAcceptableOrUnknown(data['is_demo']!, _isDemoMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PlanTemplate map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PlanTemplate(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      description: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}description'])!,
      isDemo: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}is_demo'])!,
    );
  }

  @override
  $PlanTemplatesTable createAlias(String alias) {
    return $PlanTemplatesTable(attachedDatabase, alias);
  }
}

class PlanTemplate extends DataClass implements Insertable<PlanTemplate> {
  final String id;
  final String name;
  final String description;

  /// v12: sample content, hidden when the demo-data switch is off.
  ///
  /// A flag rather than a naming convention because the switch has to keep
  /// working after the user renames or edits a sample, and because "hide" has
  /// to be reversible — see [TodoItems.isDemo].
  final bool isDemo;
  const PlanTemplate(
      {required this.id,
      required this.name,
      required this.description,
      required this.isDemo});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['description'] = Variable<String>(description);
    map['is_demo'] = Variable<bool>(isDemo);
    return map;
  }

  PlanTemplatesCompanion toCompanion(bool nullToAbsent) {
    return PlanTemplatesCompanion(
      id: Value(id),
      name: Value(name),
      description: Value(description),
      isDemo: Value(isDemo),
    );
  }

  factory PlanTemplate.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PlanTemplate(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      description: serializer.fromJson<String>(json['description']),
      isDemo: serializer.fromJson<bool>(json['isDemo']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'description': serializer.toJson<String>(description),
      'isDemo': serializer.toJson<bool>(isDemo),
    };
  }

  PlanTemplate copyWith(
          {String? id, String? name, String? description, bool? isDemo}) =>
      PlanTemplate(
        id: id ?? this.id,
        name: name ?? this.name,
        description: description ?? this.description,
        isDemo: isDemo ?? this.isDemo,
      );
  PlanTemplate copyWithCompanion(PlanTemplatesCompanion data) {
    return PlanTemplate(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      description:
          data.description.present ? data.description.value : this.description,
      isDemo: data.isDemo.present ? data.isDemo.value : this.isDemo,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PlanTemplate(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('description: $description, ')
          ..write('isDemo: $isDemo')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, description, isDemo);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PlanTemplate &&
          other.id == this.id &&
          other.name == this.name &&
          other.description == this.description &&
          other.isDemo == this.isDemo);
}

class PlanTemplatesCompanion extends UpdateCompanion<PlanTemplate> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> description;
  final Value<bool> isDemo;
  final Value<int> rowid;
  const PlanTemplatesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.description = const Value.absent(),
    this.isDemo = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PlanTemplatesCompanion.insert({
    required String id,
    required String name,
    this.description = const Value.absent(),
    this.isDemo = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        name = Value(name);
  static Insertable<PlanTemplate> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? description,
    Expression<bool>? isDemo,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (description != null) 'description': description,
      if (isDemo != null) 'is_demo': isDemo,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PlanTemplatesCompanion copyWith(
      {Value<String>? id,
      Value<String>? name,
      Value<String>? description,
      Value<bool>? isDemo,
      Value<int>? rowid}) {
    return PlanTemplatesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      isDemo: isDemo ?? this.isDemo,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (isDemo.present) {
      map['is_demo'] = Variable<bool>(isDemo.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PlanTemplatesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('description: $description, ')
          ..write('isDemo: $isDemo, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TemplateActiveDaysTable extends TemplateActiveDays
    with TableInfo<$TemplateActiveDaysTable, TemplateActiveDay> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TemplateActiveDaysTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _templateIdMeta =
      const VerificationMeta('templateId');
  @override
  late final GeneratedColumn<String> templateId = GeneratedColumn<String>(
      'template_id', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES plan_templates (id) ON DELETE CASCADE'));
  static const VerificationMeta _dayIndexMeta =
      const VerificationMeta('dayIndex');
  @override
  late final GeneratedColumn<int> dayIndex = GeneratedColumn<int>(
      'day_index', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [templateId, dayIndex];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'template_active_days';
  @override
  VerificationContext validateIntegrity(Insertable<TemplateActiveDay> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('template_id')) {
      context.handle(
          _templateIdMeta,
          templateId.isAcceptableOrUnknown(
              data['template_id']!, _templateIdMeta));
    } else if (isInserting) {
      context.missing(_templateIdMeta);
    }
    if (data.containsKey('day_index')) {
      context.handle(_dayIndexMeta,
          dayIndex.isAcceptableOrUnknown(data['day_index']!, _dayIndexMeta));
    } else if (isInserting) {
      context.missing(_dayIndexMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {templateId, dayIndex};
  @override
  TemplateActiveDay map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TemplateActiveDay(
      templateId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}template_id'])!,
      dayIndex: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}day_index'])!,
    );
  }

  @override
  $TemplateActiveDaysTable createAlias(String alias) {
    return $TemplateActiveDaysTable(attachedDatabase, alias);
  }
}

class TemplateActiveDay extends DataClass
    implements Insertable<TemplateActiveDay> {
  final String templateId;
  final int dayIndex;
  const TemplateActiveDay({required this.templateId, required this.dayIndex});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['template_id'] = Variable<String>(templateId);
    map['day_index'] = Variable<int>(dayIndex);
    return map;
  }

  TemplateActiveDaysCompanion toCompanion(bool nullToAbsent) {
    return TemplateActiveDaysCompanion(
      templateId: Value(templateId),
      dayIndex: Value(dayIndex),
    );
  }

  factory TemplateActiveDay.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TemplateActiveDay(
      templateId: serializer.fromJson<String>(json['templateId']),
      dayIndex: serializer.fromJson<int>(json['dayIndex']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'templateId': serializer.toJson<String>(templateId),
      'dayIndex': serializer.toJson<int>(dayIndex),
    };
  }

  TemplateActiveDay copyWith({String? templateId, int? dayIndex}) =>
      TemplateActiveDay(
        templateId: templateId ?? this.templateId,
        dayIndex: dayIndex ?? this.dayIndex,
      );
  TemplateActiveDay copyWithCompanion(TemplateActiveDaysCompanion data) {
    return TemplateActiveDay(
      templateId:
          data.templateId.present ? data.templateId.value : this.templateId,
      dayIndex: data.dayIndex.present ? data.dayIndex.value : this.dayIndex,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TemplateActiveDay(')
          ..write('templateId: $templateId, ')
          ..write('dayIndex: $dayIndex')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(templateId, dayIndex);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TemplateActiveDay &&
          other.templateId == this.templateId &&
          other.dayIndex == this.dayIndex);
}

class TemplateActiveDaysCompanion extends UpdateCompanion<TemplateActiveDay> {
  final Value<String> templateId;
  final Value<int> dayIndex;
  final Value<int> rowid;
  const TemplateActiveDaysCompanion({
    this.templateId = const Value.absent(),
    this.dayIndex = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TemplateActiveDaysCompanion.insert({
    required String templateId,
    required int dayIndex,
    this.rowid = const Value.absent(),
  })  : templateId = Value(templateId),
        dayIndex = Value(dayIndex);
  static Insertable<TemplateActiveDay> custom({
    Expression<String>? templateId,
    Expression<int>? dayIndex,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (templateId != null) 'template_id': templateId,
      if (dayIndex != null) 'day_index': dayIndex,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TemplateActiveDaysCompanion copyWith(
      {Value<String>? templateId, Value<int>? dayIndex, Value<int>? rowid}) {
    return TemplateActiveDaysCompanion(
      templateId: templateId ?? this.templateId,
      dayIndex: dayIndex ?? this.dayIndex,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (templateId.present) {
      map['template_id'] = Variable<String>(templateId.value);
    }
    if (dayIndex.present) {
      map['day_index'] = Variable<int>(dayIndex.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TemplateActiveDaysCompanion(')
          ..write('templateId: $templateId, ')
          ..write('dayIndex: $dayIndex, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TemplateTasksTable extends TemplateTasks
    with TableInfo<$TemplateTasksTable, TemplateTask> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TemplateTasksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _templateIdMeta =
      const VerificationMeta('templateId');
  @override
  late final GeneratedColumn<String> templateId = GeneratedColumn<String>(
      'template_id', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES plan_templates (id) ON DELETE CASCADE'));
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
      'title', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 200),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _descriptionMeta =
      const VerificationMeta('description');
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
      'description', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _startTimeMeta =
      const VerificationMeta('startTime');
  @override
  late final GeneratedColumn<String> startTime = GeneratedColumn<String>(
      'start_time', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _endTimeMeta =
      const VerificationMeta('endTime');
  @override
  late final GeneratedColumn<String> endTime = GeneratedColumn<String>(
      'end_time', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
      'type', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _priorityMeta =
      const VerificationMeta('priority');
  @override
  late final GeneratedColumn<String> priority = GeneratedColumn<String>(
      'priority', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('medium'));
  static const VerificationMeta _energyLevelMeta =
      const VerificationMeta('energyLevel');
  @override
  late final GeneratedColumn<String> energyLevel = GeneratedColumn<String>(
      'energy_level', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('medium'));
  static const VerificationMeta _estimatedCostMeta =
      const VerificationMeta('estimatedCost');
  @override
  late final GeneratedColumn<double> estimatedCost = GeneratedColumn<double>(
      'estimated_cost', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0.0));
  static const VerificationMeta _reminderEnabledMeta =
      const VerificationMeta('reminderEnabled');
  @override
  late final GeneratedColumn<bool> reminderEnabled = GeneratedColumn<bool>(
      'reminder_enabled', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("reminder_enabled" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _reminderLeadMinutesMeta =
      const VerificationMeta('reminderLeadMinutes');
  @override
  late final GeneratedColumn<int> reminderLeadMinutes = GeneratedColumn<int>(
      'reminder_lead_minutes', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(10));
  static const VerificationMeta _reminderStyleMeta =
      const VerificationMeta('reminderStyle');
  @override
  late final GeneratedColumn<String> reminderStyle = GeneratedColumn<String>(
      'reminder_style', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('notify'));
  static const VerificationMeta _reminderSoundMeta =
      const VerificationMeta('reminderSound');
  @override
  late final GeneratedColumn<String> reminderSound = GeneratedColumn<String>(
      'reminder_sound', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _endReminderEnabledMeta =
      const VerificationMeta('endReminderEnabled');
  @override
  late final GeneratedColumn<bool> endReminderEnabled = GeneratedColumn<bool>(
      'end_reminder_enabled', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("end_reminder_enabled" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _endReminderLeadMinutesMeta =
      const VerificationMeta('endReminderLeadMinutes');
  @override
  late final GeneratedColumn<int> endReminderLeadMinutes = GeneratedColumn<int>(
      'end_reminder_lead_minutes', aliasedName, false,
      check: () =>
          ComparableExpr(endReminderLeadMinutes).isBetweenValues(0, 1440),
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  @override
  List<GeneratedColumn> get $columns => [
        id,
        templateId,
        title,
        description,
        startTime,
        endTime,
        type,
        priority,
        energyLevel,
        estimatedCost,
        reminderEnabled,
        reminderLeadMinutes,
        reminderStyle,
        reminderSound,
        endReminderEnabled,
        endReminderLeadMinutes
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'template_tasks';
  @override
  VerificationContext validateIntegrity(Insertable<TemplateTask> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('template_id')) {
      context.handle(
          _templateIdMeta,
          templateId.isAcceptableOrUnknown(
              data['template_id']!, _templateIdMeta));
    } else if (isInserting) {
      context.missing(_templateIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
          _titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('description')) {
      context.handle(
          _descriptionMeta,
          description.isAcceptableOrUnknown(
              data['description']!, _descriptionMeta));
    }
    if (data.containsKey('start_time')) {
      context.handle(_startTimeMeta,
          startTime.isAcceptableOrUnknown(data['start_time']!, _startTimeMeta));
    } else if (isInserting) {
      context.missing(_startTimeMeta);
    }
    if (data.containsKey('end_time')) {
      context.handle(_endTimeMeta,
          endTime.isAcceptableOrUnknown(data['end_time']!, _endTimeMeta));
    } else if (isInserting) {
      context.missing(_endTimeMeta);
    }
    if (data.containsKey('type')) {
      context.handle(
          _typeMeta, type.isAcceptableOrUnknown(data['type']!, _typeMeta));
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('priority')) {
      context.handle(_priorityMeta,
          priority.isAcceptableOrUnknown(data['priority']!, _priorityMeta));
    }
    if (data.containsKey('energy_level')) {
      context.handle(
          _energyLevelMeta,
          energyLevel.isAcceptableOrUnknown(
              data['energy_level']!, _energyLevelMeta));
    }
    if (data.containsKey('estimated_cost')) {
      context.handle(
          _estimatedCostMeta,
          estimatedCost.isAcceptableOrUnknown(
              data['estimated_cost']!, _estimatedCostMeta));
    }
    if (data.containsKey('reminder_enabled')) {
      context.handle(
          _reminderEnabledMeta,
          reminderEnabled.isAcceptableOrUnknown(
              data['reminder_enabled']!, _reminderEnabledMeta));
    }
    if (data.containsKey('reminder_lead_minutes')) {
      context.handle(
          _reminderLeadMinutesMeta,
          reminderLeadMinutes.isAcceptableOrUnknown(
              data['reminder_lead_minutes']!, _reminderLeadMinutesMeta));
    }
    if (data.containsKey('reminder_style')) {
      context.handle(
          _reminderStyleMeta,
          reminderStyle.isAcceptableOrUnknown(
              data['reminder_style']!, _reminderStyleMeta));
    }
    if (data.containsKey('reminder_sound')) {
      context.handle(
          _reminderSoundMeta,
          reminderSound.isAcceptableOrUnknown(
              data['reminder_sound']!, _reminderSoundMeta));
    }
    if (data.containsKey('end_reminder_enabled')) {
      context.handle(
          _endReminderEnabledMeta,
          endReminderEnabled.isAcceptableOrUnknown(
              data['end_reminder_enabled']!, _endReminderEnabledMeta));
    }
    if (data.containsKey('end_reminder_lead_minutes')) {
      context.handle(
          _endReminderLeadMinutesMeta,
          endReminderLeadMinutes.isAcceptableOrUnknown(
              data['end_reminder_lead_minutes']!, _endReminderLeadMinutesMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TemplateTask map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TemplateTask(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      templateId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}template_id'])!,
      title: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}title'])!,
      description: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}description'])!,
      startTime: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}start_time'])!,
      endTime: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}end_time'])!,
      type: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}type'])!,
      priority: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}priority'])!,
      energyLevel: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}energy_level'])!,
      estimatedCost: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}estimated_cost'])!,
      reminderEnabled: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}reminder_enabled'])!,
      reminderLeadMinutes: attachedDatabase.typeMapping.read(
          DriftSqlType.int, data['${effectivePrefix}reminder_lead_minutes'])!,
      reminderStyle: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}reminder_style'])!,
      reminderSound: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}reminder_sound'])!,
      endReminderEnabled: attachedDatabase.typeMapping.read(
          DriftSqlType.bool, data['${effectivePrefix}end_reminder_enabled'])!,
      endReminderLeadMinutes: attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}end_reminder_lead_minutes'])!,
    );
  }

  @override
  $TemplateTasksTable createAlias(String alias) {
    return $TemplateTasksTable(attachedDatabase, alias);
  }
}

class TemplateTask extends DataClass implements Insertable<TemplateTask> {
  final String id;
  final String templateId;
  final String title;
  final String description;
  final String startTime;
  final String endTime;
  final String type;
  final String priority;
  final String energyLevel;
  final double estimatedCost;

  /// v11: carried so applying a plan does not lose its reminders.
  ///
  /// Reminder state on the template is what makes "apply Weekday Essentials
  /// and be nudged through it" work. Without it, every apply would silently
  /// drop the reminders the user set up once.
  final bool reminderEnabled;
  final int reminderLeadMinutes;

  /// v14: carried for the same reason as the two above. See
  /// [Tasks.reminderStyle] and [Tasks.reminderSound].
  final String reminderStyle;
  final String reminderSound;

  /// v16: see [Tasks.endReminderEnabled] and [Tasks.endReminderLeadMinutes].
  final bool endReminderEnabled;
  final int endReminderLeadMinutes;
  const TemplateTask(
      {required this.id,
      required this.templateId,
      required this.title,
      required this.description,
      required this.startTime,
      required this.endTime,
      required this.type,
      required this.priority,
      required this.energyLevel,
      required this.estimatedCost,
      required this.reminderEnabled,
      required this.reminderLeadMinutes,
      required this.reminderStyle,
      required this.reminderSound,
      required this.endReminderEnabled,
      required this.endReminderLeadMinutes});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['template_id'] = Variable<String>(templateId);
    map['title'] = Variable<String>(title);
    map['description'] = Variable<String>(description);
    map['start_time'] = Variable<String>(startTime);
    map['end_time'] = Variable<String>(endTime);
    map['type'] = Variable<String>(type);
    map['priority'] = Variable<String>(priority);
    map['energy_level'] = Variable<String>(energyLevel);
    map['estimated_cost'] = Variable<double>(estimatedCost);
    map['reminder_enabled'] = Variable<bool>(reminderEnabled);
    map['reminder_lead_minutes'] = Variable<int>(reminderLeadMinutes);
    map['reminder_style'] = Variable<String>(reminderStyle);
    map['reminder_sound'] = Variable<String>(reminderSound);
    map['end_reminder_enabled'] = Variable<bool>(endReminderEnabled);
    map['end_reminder_lead_minutes'] = Variable<int>(endReminderLeadMinutes);
    return map;
  }

  TemplateTasksCompanion toCompanion(bool nullToAbsent) {
    return TemplateTasksCompanion(
      id: Value(id),
      templateId: Value(templateId),
      title: Value(title),
      description: Value(description),
      startTime: Value(startTime),
      endTime: Value(endTime),
      type: Value(type),
      priority: Value(priority),
      energyLevel: Value(energyLevel),
      estimatedCost: Value(estimatedCost),
      reminderEnabled: Value(reminderEnabled),
      reminderLeadMinutes: Value(reminderLeadMinutes),
      reminderStyle: Value(reminderStyle),
      reminderSound: Value(reminderSound),
      endReminderEnabled: Value(endReminderEnabled),
      endReminderLeadMinutes: Value(endReminderLeadMinutes),
    );
  }

  factory TemplateTask.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TemplateTask(
      id: serializer.fromJson<String>(json['id']),
      templateId: serializer.fromJson<String>(json['templateId']),
      title: serializer.fromJson<String>(json['title']),
      description: serializer.fromJson<String>(json['description']),
      startTime: serializer.fromJson<String>(json['startTime']),
      endTime: serializer.fromJson<String>(json['endTime']),
      type: serializer.fromJson<String>(json['type']),
      priority: serializer.fromJson<String>(json['priority']),
      energyLevel: serializer.fromJson<String>(json['energyLevel']),
      estimatedCost: serializer.fromJson<double>(json['estimatedCost']),
      reminderEnabled: serializer.fromJson<bool>(json['reminderEnabled']),
      reminderLeadMinutes:
          serializer.fromJson<int>(json['reminderLeadMinutes']),
      reminderStyle: serializer.fromJson<String>(json['reminderStyle']),
      reminderSound: serializer.fromJson<String>(json['reminderSound']),
      endReminderEnabled: serializer.fromJson<bool>(json['endReminderEnabled']),
      endReminderLeadMinutes:
          serializer.fromJson<int>(json['endReminderLeadMinutes']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'templateId': serializer.toJson<String>(templateId),
      'title': serializer.toJson<String>(title),
      'description': serializer.toJson<String>(description),
      'startTime': serializer.toJson<String>(startTime),
      'endTime': serializer.toJson<String>(endTime),
      'type': serializer.toJson<String>(type),
      'priority': serializer.toJson<String>(priority),
      'energyLevel': serializer.toJson<String>(energyLevel),
      'estimatedCost': serializer.toJson<double>(estimatedCost),
      'reminderEnabled': serializer.toJson<bool>(reminderEnabled),
      'reminderLeadMinutes': serializer.toJson<int>(reminderLeadMinutes),
      'reminderStyle': serializer.toJson<String>(reminderStyle),
      'reminderSound': serializer.toJson<String>(reminderSound),
      'endReminderEnabled': serializer.toJson<bool>(endReminderEnabled),
      'endReminderLeadMinutes': serializer.toJson<int>(endReminderLeadMinutes),
    };
  }

  TemplateTask copyWith(
          {String? id,
          String? templateId,
          String? title,
          String? description,
          String? startTime,
          String? endTime,
          String? type,
          String? priority,
          String? energyLevel,
          double? estimatedCost,
          bool? reminderEnabled,
          int? reminderLeadMinutes,
          String? reminderStyle,
          String? reminderSound,
          bool? endReminderEnabled,
          int? endReminderLeadMinutes}) =>
      TemplateTask(
        id: id ?? this.id,
        templateId: templateId ?? this.templateId,
        title: title ?? this.title,
        description: description ?? this.description,
        startTime: startTime ?? this.startTime,
        endTime: endTime ?? this.endTime,
        type: type ?? this.type,
        priority: priority ?? this.priority,
        energyLevel: energyLevel ?? this.energyLevel,
        estimatedCost: estimatedCost ?? this.estimatedCost,
        reminderEnabled: reminderEnabled ?? this.reminderEnabled,
        reminderLeadMinutes: reminderLeadMinutes ?? this.reminderLeadMinutes,
        reminderStyle: reminderStyle ?? this.reminderStyle,
        reminderSound: reminderSound ?? this.reminderSound,
        endReminderEnabled: endReminderEnabled ?? this.endReminderEnabled,
        endReminderLeadMinutes:
            endReminderLeadMinutes ?? this.endReminderLeadMinutes,
      );
  TemplateTask copyWithCompanion(TemplateTasksCompanion data) {
    return TemplateTask(
      id: data.id.present ? data.id.value : this.id,
      templateId:
          data.templateId.present ? data.templateId.value : this.templateId,
      title: data.title.present ? data.title.value : this.title,
      description:
          data.description.present ? data.description.value : this.description,
      startTime: data.startTime.present ? data.startTime.value : this.startTime,
      endTime: data.endTime.present ? data.endTime.value : this.endTime,
      type: data.type.present ? data.type.value : this.type,
      priority: data.priority.present ? data.priority.value : this.priority,
      energyLevel:
          data.energyLevel.present ? data.energyLevel.value : this.energyLevel,
      estimatedCost: data.estimatedCost.present
          ? data.estimatedCost.value
          : this.estimatedCost,
      reminderEnabled: data.reminderEnabled.present
          ? data.reminderEnabled.value
          : this.reminderEnabled,
      reminderLeadMinutes: data.reminderLeadMinutes.present
          ? data.reminderLeadMinutes.value
          : this.reminderLeadMinutes,
      reminderStyle: data.reminderStyle.present
          ? data.reminderStyle.value
          : this.reminderStyle,
      reminderSound: data.reminderSound.present
          ? data.reminderSound.value
          : this.reminderSound,
      endReminderEnabled: data.endReminderEnabled.present
          ? data.endReminderEnabled.value
          : this.endReminderEnabled,
      endReminderLeadMinutes: data.endReminderLeadMinutes.present
          ? data.endReminderLeadMinutes.value
          : this.endReminderLeadMinutes,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TemplateTask(')
          ..write('id: $id, ')
          ..write('templateId: $templateId, ')
          ..write('title: $title, ')
          ..write('description: $description, ')
          ..write('startTime: $startTime, ')
          ..write('endTime: $endTime, ')
          ..write('type: $type, ')
          ..write('priority: $priority, ')
          ..write('energyLevel: $energyLevel, ')
          ..write('estimatedCost: $estimatedCost, ')
          ..write('reminderEnabled: $reminderEnabled, ')
          ..write('reminderLeadMinutes: $reminderLeadMinutes, ')
          ..write('reminderStyle: $reminderStyle, ')
          ..write('reminderSound: $reminderSound, ')
          ..write('endReminderEnabled: $endReminderEnabled, ')
          ..write('endReminderLeadMinutes: $endReminderLeadMinutes')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      templateId,
      title,
      description,
      startTime,
      endTime,
      type,
      priority,
      energyLevel,
      estimatedCost,
      reminderEnabled,
      reminderLeadMinutes,
      reminderStyle,
      reminderSound,
      endReminderEnabled,
      endReminderLeadMinutes);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TemplateTask &&
          other.id == this.id &&
          other.templateId == this.templateId &&
          other.title == this.title &&
          other.description == this.description &&
          other.startTime == this.startTime &&
          other.endTime == this.endTime &&
          other.type == this.type &&
          other.priority == this.priority &&
          other.energyLevel == this.energyLevel &&
          other.estimatedCost == this.estimatedCost &&
          other.reminderEnabled == this.reminderEnabled &&
          other.reminderLeadMinutes == this.reminderLeadMinutes &&
          other.reminderStyle == this.reminderStyle &&
          other.reminderSound == this.reminderSound &&
          other.endReminderEnabled == this.endReminderEnabled &&
          other.endReminderLeadMinutes == this.endReminderLeadMinutes);
}

class TemplateTasksCompanion extends UpdateCompanion<TemplateTask> {
  final Value<String> id;
  final Value<String> templateId;
  final Value<String> title;
  final Value<String> description;
  final Value<String> startTime;
  final Value<String> endTime;
  final Value<String> type;
  final Value<String> priority;
  final Value<String> energyLevel;
  final Value<double> estimatedCost;
  final Value<bool> reminderEnabled;
  final Value<int> reminderLeadMinutes;
  final Value<String> reminderStyle;
  final Value<String> reminderSound;
  final Value<bool> endReminderEnabled;
  final Value<int> endReminderLeadMinutes;
  final Value<int> rowid;
  const TemplateTasksCompanion({
    this.id = const Value.absent(),
    this.templateId = const Value.absent(),
    this.title = const Value.absent(),
    this.description = const Value.absent(),
    this.startTime = const Value.absent(),
    this.endTime = const Value.absent(),
    this.type = const Value.absent(),
    this.priority = const Value.absent(),
    this.energyLevel = const Value.absent(),
    this.estimatedCost = const Value.absent(),
    this.reminderEnabled = const Value.absent(),
    this.reminderLeadMinutes = const Value.absent(),
    this.reminderStyle = const Value.absent(),
    this.reminderSound = const Value.absent(),
    this.endReminderEnabled = const Value.absent(),
    this.endReminderLeadMinutes = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TemplateTasksCompanion.insert({
    required String id,
    required String templateId,
    required String title,
    this.description = const Value.absent(),
    required String startTime,
    required String endTime,
    required String type,
    this.priority = const Value.absent(),
    this.energyLevel = const Value.absent(),
    this.estimatedCost = const Value.absent(),
    this.reminderEnabled = const Value.absent(),
    this.reminderLeadMinutes = const Value.absent(),
    this.reminderStyle = const Value.absent(),
    this.reminderSound = const Value.absent(),
    this.endReminderEnabled = const Value.absent(),
    this.endReminderLeadMinutes = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        templateId = Value(templateId),
        title = Value(title),
        startTime = Value(startTime),
        endTime = Value(endTime),
        type = Value(type);
  static Insertable<TemplateTask> custom({
    Expression<String>? id,
    Expression<String>? templateId,
    Expression<String>? title,
    Expression<String>? description,
    Expression<String>? startTime,
    Expression<String>? endTime,
    Expression<String>? type,
    Expression<String>? priority,
    Expression<String>? energyLevel,
    Expression<double>? estimatedCost,
    Expression<bool>? reminderEnabled,
    Expression<int>? reminderLeadMinutes,
    Expression<String>? reminderStyle,
    Expression<String>? reminderSound,
    Expression<bool>? endReminderEnabled,
    Expression<int>? endReminderLeadMinutes,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (templateId != null) 'template_id': templateId,
      if (title != null) 'title': title,
      if (description != null) 'description': description,
      if (startTime != null) 'start_time': startTime,
      if (endTime != null) 'end_time': endTime,
      if (type != null) 'type': type,
      if (priority != null) 'priority': priority,
      if (energyLevel != null) 'energy_level': energyLevel,
      if (estimatedCost != null) 'estimated_cost': estimatedCost,
      if (reminderEnabled != null) 'reminder_enabled': reminderEnabled,
      if (reminderLeadMinutes != null)
        'reminder_lead_minutes': reminderLeadMinutes,
      if (reminderStyle != null) 'reminder_style': reminderStyle,
      if (reminderSound != null) 'reminder_sound': reminderSound,
      if (endReminderEnabled != null)
        'end_reminder_enabled': endReminderEnabled,
      if (endReminderLeadMinutes != null)
        'end_reminder_lead_minutes': endReminderLeadMinutes,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TemplateTasksCompanion copyWith(
      {Value<String>? id,
      Value<String>? templateId,
      Value<String>? title,
      Value<String>? description,
      Value<String>? startTime,
      Value<String>? endTime,
      Value<String>? type,
      Value<String>? priority,
      Value<String>? energyLevel,
      Value<double>? estimatedCost,
      Value<bool>? reminderEnabled,
      Value<int>? reminderLeadMinutes,
      Value<String>? reminderStyle,
      Value<String>? reminderSound,
      Value<bool>? endReminderEnabled,
      Value<int>? endReminderLeadMinutes,
      Value<int>? rowid}) {
    return TemplateTasksCompanion(
      id: id ?? this.id,
      templateId: templateId ?? this.templateId,
      title: title ?? this.title,
      description: description ?? this.description,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      type: type ?? this.type,
      priority: priority ?? this.priority,
      energyLevel: energyLevel ?? this.energyLevel,
      estimatedCost: estimatedCost ?? this.estimatedCost,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      reminderLeadMinutes: reminderLeadMinutes ?? this.reminderLeadMinutes,
      reminderStyle: reminderStyle ?? this.reminderStyle,
      reminderSound: reminderSound ?? this.reminderSound,
      endReminderEnabled: endReminderEnabled ?? this.endReminderEnabled,
      endReminderLeadMinutes:
          endReminderLeadMinutes ?? this.endReminderLeadMinutes,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (templateId.present) {
      map['template_id'] = Variable<String>(templateId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (startTime.present) {
      map['start_time'] = Variable<String>(startTime.value);
    }
    if (endTime.present) {
      map['end_time'] = Variable<String>(endTime.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (priority.present) {
      map['priority'] = Variable<String>(priority.value);
    }
    if (energyLevel.present) {
      map['energy_level'] = Variable<String>(energyLevel.value);
    }
    if (estimatedCost.present) {
      map['estimated_cost'] = Variable<double>(estimatedCost.value);
    }
    if (reminderEnabled.present) {
      map['reminder_enabled'] = Variable<bool>(reminderEnabled.value);
    }
    if (reminderLeadMinutes.present) {
      map['reminder_lead_minutes'] = Variable<int>(reminderLeadMinutes.value);
    }
    if (reminderStyle.present) {
      map['reminder_style'] = Variable<String>(reminderStyle.value);
    }
    if (reminderSound.present) {
      map['reminder_sound'] = Variable<String>(reminderSound.value);
    }
    if (endReminderEnabled.present) {
      map['end_reminder_enabled'] = Variable<bool>(endReminderEnabled.value);
    }
    if (endReminderLeadMinutes.present) {
      map['end_reminder_lead_minutes'] =
          Variable<int>(endReminderLeadMinutes.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TemplateTasksCompanion(')
          ..write('id: $id, ')
          ..write('templateId: $templateId, ')
          ..write('title: $title, ')
          ..write('description: $description, ')
          ..write('startTime: $startTime, ')
          ..write('endTime: $endTime, ')
          ..write('type: $type, ')
          ..write('priority: $priority, ')
          ..write('energyLevel: $energyLevel, ')
          ..write('estimatedCost: $estimatedCost, ')
          ..write('reminderEnabled: $reminderEnabled, ')
          ..write('reminderLeadMinutes: $reminderLeadMinutes, ')
          ..write('reminderStyle: $reminderStyle, ')
          ..write('reminderSound: $reminderSound, ')
          ..write('endReminderEnabled: $endReminderEnabled, ')
          ..write('endReminderLeadMinutes: $endReminderLeadMinutes, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PreferencesTable extends Preferences
    with TableInfo<$PreferencesTable, Preference> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PreferencesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
      'key', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
      'value', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'preferences';
  @override
  VerificationContext validateIntegrity(Insertable<Preference> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
          _keyMeta, key.isAcceptableOrUnknown(data['key']!, _keyMeta));
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
          _valueMeta, value.isAcceptableOrUnknown(data['value']!, _valueMeta));
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  Preference map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Preference(
      key: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}key'])!,
      value: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}value'])!,
    );
  }

  @override
  $PreferencesTable createAlias(String alias) {
    return $PreferencesTable(attachedDatabase, alias);
  }
}

class Preference extends DataClass implements Insertable<Preference> {
  final String key;
  final String value;
  const Preference({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  PreferencesCompanion toCompanion(bool nullToAbsent) {
    return PreferencesCompanion(
      key: Value(key),
      value: Value(value),
    );
  }

  factory Preference.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Preference(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  Preference copyWith({String? key, String? value}) => Preference(
        key: key ?? this.key,
        value: value ?? this.value,
      );
  Preference copyWithCompanion(PreferencesCompanion data) {
    return Preference(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Preference(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Preference &&
          other.key == this.key &&
          other.value == this.value);
}

class PreferencesCompanion extends UpdateCompanion<Preference> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const PreferencesCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PreferencesCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  })  : key = Value(key),
        value = Value(value);
  static Insertable<Preference> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PreferencesCompanion copyWith(
      {Value<String>? key, Value<String>? value, Value<int>? rowid}) {
    return PreferencesCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PreferencesCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TodoItemsTable extends TodoItems
    with TableInfo<$TodoItemsTable, TodoItem> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TodoItemsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
      'title', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 200),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _descriptionMeta =
      const VerificationMeta('description');
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
      'description', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _completedMeta =
      const VerificationMeta('completed');
  @override
  late final GeneratedColumn<bool> completed = GeneratedColumn<bool>(
      'completed', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("completed" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  static const VerificationMeta _itemTypeMeta =
      const VerificationMeta('itemType');
  @override
  late final GeneratedColumn<String> itemType = GeneratedColumn<String>(
      'item_type', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('note'));
  static const VerificationMeta _durationMinutesMeta =
      const VerificationMeta('durationMinutes');
  @override
  late final GeneratedColumn<int> durationMinutes = GeneratedColumn<int>(
      'duration_minutes', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _checklistJsonMeta =
      const VerificationMeta('checklistJson');
  @override
  late final GeneratedColumn<String> checklistJson = GeneratedColumn<String>(
      'checklist_json', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _audioFilePathMeta =
      const VerificationMeta('audioFilePath');
  @override
  late final GeneratedColumn<String> audioFilePath = GeneratedColumn<String>(
      'audio_file_path', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _scheduledAtMeta =
      const VerificationMeta('scheduledAt');
  @override
  late final GeneratedColumn<DateTime> scheduledAt = GeneratedColumn<DateTime>(
      'scheduled_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _enabledMeta =
      const VerificationMeta('enabled');
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
      'enabled', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("enabled" IN (0, 1))'),
      defaultValue: const Constant(true));
  static const VerificationMeta _isDemoMeta = const VerificationMeta('isDemo');
  @override
  late final GeneratedColumn<bool> isDemo = GeneratedColumn<bool>(
      'is_demo', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("is_demo" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _repeatDaysMeta =
      const VerificationMeta('repeatDays');
  @override
  late final GeneratedColumn<int> repeatDays = GeneratedColumn<int>(
      'repeat_days', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _timerEndsAtMeta =
      const VerificationMeta('timerEndsAt');
  @override
  late final GeneratedColumn<DateTime> timerEndsAt = GeneratedColumn<DateTime>(
      'timer_ends_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _timerRemainingSecondsMeta =
      const VerificationMeta('timerRemainingSeconds');
  @override
  late final GeneratedColumn<int> timerRemainingSeconds = GeneratedColumn<int>(
      'timer_remaining_seconds', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        title,
        description,
        completed,
        createdAt,
        updatedAt,
        itemType,
        durationMinutes,
        checklistJson,
        audioFilePath,
        scheduledAt,
        enabled,
        isDemo,
        repeatDays,
        timerEndsAt,
        timerRemainingSeconds
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'todo_items';
  @override
  VerificationContext validateIntegrity(Insertable<TodoItem> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
          _titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('description')) {
      context.handle(
          _descriptionMeta,
          description.isAcceptableOrUnknown(
              data['description']!, _descriptionMeta));
    }
    if (data.containsKey('completed')) {
      context.handle(_completedMeta,
          completed.isAcceptableOrUnknown(data['completed']!, _completedMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    }
    if (data.containsKey('item_type')) {
      context.handle(_itemTypeMeta,
          itemType.isAcceptableOrUnknown(data['item_type']!, _itemTypeMeta));
    }
    if (data.containsKey('duration_minutes')) {
      context.handle(
          _durationMinutesMeta,
          durationMinutes.isAcceptableOrUnknown(
              data['duration_minutes']!, _durationMinutesMeta));
    }
    if (data.containsKey('checklist_json')) {
      context.handle(
          _checklistJsonMeta,
          checklistJson.isAcceptableOrUnknown(
              data['checklist_json']!, _checklistJsonMeta));
    }
    if (data.containsKey('audio_file_path')) {
      context.handle(
          _audioFilePathMeta,
          audioFilePath.isAcceptableOrUnknown(
              data['audio_file_path']!, _audioFilePathMeta));
    }
    if (data.containsKey('scheduled_at')) {
      context.handle(
          _scheduledAtMeta,
          scheduledAt.isAcceptableOrUnknown(
              data['scheduled_at']!, _scheduledAtMeta));
    }
    if (data.containsKey('enabled')) {
      context.handle(_enabledMeta,
          enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta));
    }
    if (data.containsKey('is_demo')) {
      context.handle(_isDemoMeta,
          isDemo.isAcceptableOrUnknown(data['is_demo']!, _isDemoMeta));
    }
    if (data.containsKey('repeat_days')) {
      context.handle(
          _repeatDaysMeta,
          repeatDays.isAcceptableOrUnknown(
              data['repeat_days']!, _repeatDaysMeta));
    }
    if (data.containsKey('timer_ends_at')) {
      context.handle(
          _timerEndsAtMeta,
          timerEndsAt.isAcceptableOrUnknown(
              data['timer_ends_at']!, _timerEndsAtMeta));
    }
    if (data.containsKey('timer_remaining_seconds')) {
      context.handle(
          _timerRemainingSecondsMeta,
          timerRemainingSeconds.isAcceptableOrUnknown(
              data['timer_remaining_seconds']!, _timerRemainingSecondsMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TodoItem map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TodoItem(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      title: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}title'])!,
      description: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}description'])!,
      completed: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}completed'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
      itemType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}item_type'])!,
      durationMinutes: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}duration_minutes'])!,
      checklistJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}checklist_json'])!,
      audioFilePath: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}audio_file_path'])!,
      scheduledAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}scheduled_at']),
      enabled: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}enabled'])!,
      isDemo: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}is_demo'])!,
      repeatDays: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}repeat_days'])!,
      timerEndsAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}timer_ends_at']),
      timerRemainingSeconds: attachedDatabase.typeMapping.read(
          DriftSqlType.int, data['${effectivePrefix}timer_remaining_seconds']),
    );
  }

  @override
  $TodoItemsTable createAlias(String alias) {
    return $TodoItemsTable(attachedDatabase, alias);
  }
}

class TodoItem extends DataClass implements Insertable<TodoItem> {
  final String id;
  final String title;
  final String description;
  final bool completed;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String itemType;
  final int durationMinutes;
  final String checklistJson;
  final String audioFilePath;
  final DateTime? scheduledAt;
  final bool enabled;

  /// v12: sample content, hidden when the demo-data switch is off.
  ///
  /// The rows are kept and filtered rather than deleted, so turning the switch
  /// back on restores exactly what was there — including any edits the user
  /// made to a sample. A toggle that destroys data is not a toggle.
  ///
  /// Demo rows are also excluded from the OS notification schedule, or a
  /// sample alarm would genuinely go off on the user's phone.
  final bool isDemo;

  /// v14: weekdays a repeating alarm rings on, as `RepeatDays.mask`; 0 is a
  /// one-shot alarm.
  final int repeatDays;

  /// v14: when a running timer reaches zero; null when it is not running.
  final DateTime? timerEndsAt;

  /// v14: seconds left on a paused timer; null when it is not paused.
  final int? timerRemainingSeconds;
  const TodoItem(
      {required this.id,
      required this.title,
      required this.description,
      required this.completed,
      required this.createdAt,
      required this.updatedAt,
      required this.itemType,
      required this.durationMinutes,
      required this.checklistJson,
      required this.audioFilePath,
      this.scheduledAt,
      required this.enabled,
      required this.isDemo,
      required this.repeatDays,
      this.timerEndsAt,
      this.timerRemainingSeconds});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['title'] = Variable<String>(title);
    map['description'] = Variable<String>(description);
    map['completed'] = Variable<bool>(completed);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['item_type'] = Variable<String>(itemType);
    map['duration_minutes'] = Variable<int>(durationMinutes);
    map['checklist_json'] = Variable<String>(checklistJson);
    map['audio_file_path'] = Variable<String>(audioFilePath);
    if (!nullToAbsent || scheduledAt != null) {
      map['scheduled_at'] = Variable<DateTime>(scheduledAt);
    }
    map['enabled'] = Variable<bool>(enabled);
    map['is_demo'] = Variable<bool>(isDemo);
    map['repeat_days'] = Variable<int>(repeatDays);
    if (!nullToAbsent || timerEndsAt != null) {
      map['timer_ends_at'] = Variable<DateTime>(timerEndsAt);
    }
    if (!nullToAbsent || timerRemainingSeconds != null) {
      map['timer_remaining_seconds'] = Variable<int>(timerRemainingSeconds);
    }
    return map;
  }

  TodoItemsCompanion toCompanion(bool nullToAbsent) {
    return TodoItemsCompanion(
      id: Value(id),
      title: Value(title),
      description: Value(description),
      completed: Value(completed),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      itemType: Value(itemType),
      durationMinutes: Value(durationMinutes),
      checklistJson: Value(checklistJson),
      audioFilePath: Value(audioFilePath),
      scheduledAt: scheduledAt == null && nullToAbsent
          ? const Value.absent()
          : Value(scheduledAt),
      enabled: Value(enabled),
      isDemo: Value(isDemo),
      repeatDays: Value(repeatDays),
      timerEndsAt: timerEndsAt == null && nullToAbsent
          ? const Value.absent()
          : Value(timerEndsAt),
      timerRemainingSeconds: timerRemainingSeconds == null && nullToAbsent
          ? const Value.absent()
          : Value(timerRemainingSeconds),
    );
  }

  factory TodoItem.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TodoItem(
      id: serializer.fromJson<String>(json['id']),
      title: serializer.fromJson<String>(json['title']),
      description: serializer.fromJson<String>(json['description']),
      completed: serializer.fromJson<bool>(json['completed']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      itemType: serializer.fromJson<String>(json['itemType']),
      durationMinutes: serializer.fromJson<int>(json['durationMinutes']),
      checklistJson: serializer.fromJson<String>(json['checklistJson']),
      audioFilePath: serializer.fromJson<String>(json['audioFilePath']),
      scheduledAt: serializer.fromJson<DateTime?>(json['scheduledAt']),
      enabled: serializer.fromJson<bool>(json['enabled']),
      isDemo: serializer.fromJson<bool>(json['isDemo']),
      repeatDays: serializer.fromJson<int>(json['repeatDays']),
      timerEndsAt: serializer.fromJson<DateTime?>(json['timerEndsAt']),
      timerRemainingSeconds:
          serializer.fromJson<int?>(json['timerRemainingSeconds']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'title': serializer.toJson<String>(title),
      'description': serializer.toJson<String>(description),
      'completed': serializer.toJson<bool>(completed),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'itemType': serializer.toJson<String>(itemType),
      'durationMinutes': serializer.toJson<int>(durationMinutes),
      'checklistJson': serializer.toJson<String>(checklistJson),
      'audioFilePath': serializer.toJson<String>(audioFilePath),
      'scheduledAt': serializer.toJson<DateTime?>(scheduledAt),
      'enabled': serializer.toJson<bool>(enabled),
      'isDemo': serializer.toJson<bool>(isDemo),
      'repeatDays': serializer.toJson<int>(repeatDays),
      'timerEndsAt': serializer.toJson<DateTime?>(timerEndsAt),
      'timerRemainingSeconds': serializer.toJson<int?>(timerRemainingSeconds),
    };
  }

  TodoItem copyWith(
          {String? id,
          String? title,
          String? description,
          bool? completed,
          DateTime? createdAt,
          DateTime? updatedAt,
          String? itemType,
          int? durationMinutes,
          String? checklistJson,
          String? audioFilePath,
          Value<DateTime?> scheduledAt = const Value.absent(),
          bool? enabled,
          bool? isDemo,
          int? repeatDays,
          Value<DateTime?> timerEndsAt = const Value.absent(),
          Value<int?> timerRemainingSeconds = const Value.absent()}) =>
      TodoItem(
        id: id ?? this.id,
        title: title ?? this.title,
        description: description ?? this.description,
        completed: completed ?? this.completed,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        itemType: itemType ?? this.itemType,
        durationMinutes: durationMinutes ?? this.durationMinutes,
        checklistJson: checklistJson ?? this.checklistJson,
        audioFilePath: audioFilePath ?? this.audioFilePath,
        scheduledAt: scheduledAt.present ? scheduledAt.value : this.scheduledAt,
        enabled: enabled ?? this.enabled,
        isDemo: isDemo ?? this.isDemo,
        repeatDays: repeatDays ?? this.repeatDays,
        timerEndsAt: timerEndsAt.present ? timerEndsAt.value : this.timerEndsAt,
        timerRemainingSeconds: timerRemainingSeconds.present
            ? timerRemainingSeconds.value
            : this.timerRemainingSeconds,
      );
  TodoItem copyWithCompanion(TodoItemsCompanion data) {
    return TodoItem(
      id: data.id.present ? data.id.value : this.id,
      title: data.title.present ? data.title.value : this.title,
      description:
          data.description.present ? data.description.value : this.description,
      completed: data.completed.present ? data.completed.value : this.completed,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      itemType: data.itemType.present ? data.itemType.value : this.itemType,
      durationMinutes: data.durationMinutes.present
          ? data.durationMinutes.value
          : this.durationMinutes,
      checklistJson: data.checklistJson.present
          ? data.checklistJson.value
          : this.checklistJson,
      audioFilePath: data.audioFilePath.present
          ? data.audioFilePath.value
          : this.audioFilePath,
      scheduledAt:
          data.scheduledAt.present ? data.scheduledAt.value : this.scheduledAt,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
      isDemo: data.isDemo.present ? data.isDemo.value : this.isDemo,
      repeatDays:
          data.repeatDays.present ? data.repeatDays.value : this.repeatDays,
      timerEndsAt:
          data.timerEndsAt.present ? data.timerEndsAt.value : this.timerEndsAt,
      timerRemainingSeconds: data.timerRemainingSeconds.present
          ? data.timerRemainingSeconds.value
          : this.timerRemainingSeconds,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TodoItem(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('description: $description, ')
          ..write('completed: $completed, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('itemType: $itemType, ')
          ..write('durationMinutes: $durationMinutes, ')
          ..write('checklistJson: $checklistJson, ')
          ..write('audioFilePath: $audioFilePath, ')
          ..write('scheduledAt: $scheduledAt, ')
          ..write('enabled: $enabled, ')
          ..write('isDemo: $isDemo, ')
          ..write('repeatDays: $repeatDays, ')
          ..write('timerEndsAt: $timerEndsAt, ')
          ..write('timerRemainingSeconds: $timerRemainingSeconds')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      title,
      description,
      completed,
      createdAt,
      updatedAt,
      itemType,
      durationMinutes,
      checklistJson,
      audioFilePath,
      scheduledAt,
      enabled,
      isDemo,
      repeatDays,
      timerEndsAt,
      timerRemainingSeconds);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TodoItem &&
          other.id == this.id &&
          other.title == this.title &&
          other.description == this.description &&
          other.completed == this.completed &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.itemType == this.itemType &&
          other.durationMinutes == this.durationMinutes &&
          other.checklistJson == this.checklistJson &&
          other.audioFilePath == this.audioFilePath &&
          other.scheduledAt == this.scheduledAt &&
          other.enabled == this.enabled &&
          other.isDemo == this.isDemo &&
          other.repeatDays == this.repeatDays &&
          other.timerEndsAt == this.timerEndsAt &&
          other.timerRemainingSeconds == this.timerRemainingSeconds);
}

class TodoItemsCompanion extends UpdateCompanion<TodoItem> {
  final Value<String> id;
  final Value<String> title;
  final Value<String> description;
  final Value<bool> completed;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<String> itemType;
  final Value<int> durationMinutes;
  final Value<String> checklistJson;
  final Value<String> audioFilePath;
  final Value<DateTime?> scheduledAt;
  final Value<bool> enabled;
  final Value<bool> isDemo;
  final Value<int> repeatDays;
  final Value<DateTime?> timerEndsAt;
  final Value<int?> timerRemainingSeconds;
  final Value<int> rowid;
  const TodoItemsCompanion({
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.description = const Value.absent(),
    this.completed = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.itemType = const Value.absent(),
    this.durationMinutes = const Value.absent(),
    this.checklistJson = const Value.absent(),
    this.audioFilePath = const Value.absent(),
    this.scheduledAt = const Value.absent(),
    this.enabled = const Value.absent(),
    this.isDemo = const Value.absent(),
    this.repeatDays = const Value.absent(),
    this.timerEndsAt = const Value.absent(),
    this.timerRemainingSeconds = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TodoItemsCompanion.insert({
    required String id,
    required String title,
    this.description = const Value.absent(),
    this.completed = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.itemType = const Value.absent(),
    this.durationMinutes = const Value.absent(),
    this.checklistJson = const Value.absent(),
    this.audioFilePath = const Value.absent(),
    this.scheduledAt = const Value.absent(),
    this.enabled = const Value.absent(),
    this.isDemo = const Value.absent(),
    this.repeatDays = const Value.absent(),
    this.timerEndsAt = const Value.absent(),
    this.timerRemainingSeconds = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        title = Value(title);
  static Insertable<TodoItem> custom({
    Expression<String>? id,
    Expression<String>? title,
    Expression<String>? description,
    Expression<bool>? completed,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<String>? itemType,
    Expression<int>? durationMinutes,
    Expression<String>? checklistJson,
    Expression<String>? audioFilePath,
    Expression<DateTime>? scheduledAt,
    Expression<bool>? enabled,
    Expression<bool>? isDemo,
    Expression<int>? repeatDays,
    Expression<DateTime>? timerEndsAt,
    Expression<int>? timerRemainingSeconds,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (description != null) 'description': description,
      if (completed != null) 'completed': completed,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (itemType != null) 'item_type': itemType,
      if (durationMinutes != null) 'duration_minutes': durationMinutes,
      if (checklistJson != null) 'checklist_json': checklistJson,
      if (audioFilePath != null) 'audio_file_path': audioFilePath,
      if (scheduledAt != null) 'scheduled_at': scheduledAt,
      if (enabled != null) 'enabled': enabled,
      if (isDemo != null) 'is_demo': isDemo,
      if (repeatDays != null) 'repeat_days': repeatDays,
      if (timerEndsAt != null) 'timer_ends_at': timerEndsAt,
      if (timerRemainingSeconds != null)
        'timer_remaining_seconds': timerRemainingSeconds,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TodoItemsCompanion copyWith(
      {Value<String>? id,
      Value<String>? title,
      Value<String>? description,
      Value<bool>? completed,
      Value<DateTime>? createdAt,
      Value<DateTime>? updatedAt,
      Value<String>? itemType,
      Value<int>? durationMinutes,
      Value<String>? checklistJson,
      Value<String>? audioFilePath,
      Value<DateTime?>? scheduledAt,
      Value<bool>? enabled,
      Value<bool>? isDemo,
      Value<int>? repeatDays,
      Value<DateTime?>? timerEndsAt,
      Value<int?>? timerRemainingSeconds,
      Value<int>? rowid}) {
    return TodoItemsCompanion(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      completed: completed ?? this.completed,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      itemType: itemType ?? this.itemType,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      checklistJson: checklistJson ?? this.checklistJson,
      audioFilePath: audioFilePath ?? this.audioFilePath,
      scheduledAt: scheduledAt ?? this.scheduledAt,
      enabled: enabled ?? this.enabled,
      isDemo: isDemo ?? this.isDemo,
      repeatDays: repeatDays ?? this.repeatDays,
      timerEndsAt: timerEndsAt ?? this.timerEndsAt,
      timerRemainingSeconds:
          timerRemainingSeconds ?? this.timerRemainingSeconds,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (completed.present) {
      map['completed'] = Variable<bool>(completed.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (itemType.present) {
      map['item_type'] = Variable<String>(itemType.value);
    }
    if (durationMinutes.present) {
      map['duration_minutes'] = Variable<int>(durationMinutes.value);
    }
    if (checklistJson.present) {
      map['checklist_json'] = Variable<String>(checklistJson.value);
    }
    if (audioFilePath.present) {
      map['audio_file_path'] = Variable<String>(audioFilePath.value);
    }
    if (scheduledAt.present) {
      map['scheduled_at'] = Variable<DateTime>(scheduledAt.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (isDemo.present) {
      map['is_demo'] = Variable<bool>(isDemo.value);
    }
    if (repeatDays.present) {
      map['repeat_days'] = Variable<int>(repeatDays.value);
    }
    if (timerEndsAt.present) {
      map['timer_ends_at'] = Variable<DateTime>(timerEndsAt.value);
    }
    if (timerRemainingSeconds.present) {
      map['timer_remaining_seconds'] =
          Variable<int>(timerRemainingSeconds.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TodoItemsCompanion(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('description: $description, ')
          ..write('completed: $completed, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('itemType: $itemType, ')
          ..write('durationMinutes: $durationMinutes, ')
          ..write('checklistJson: $checklistJson, ')
          ..write('audioFilePath: $audioFilePath, ')
          ..write('scheduledAt: $scheduledAt, ')
          ..write('enabled: $enabled, ')
          ..write('isDemo: $isDemo, ')
          ..write('repeatDays: $repeatDays, ')
          ..write('timerEndsAt: $timerEndsAt, ')
          ..write('timerRemainingSeconds: $timerRemainingSeconds, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PurchasesTable extends Purchases
    with TableInfo<$PurchasesTable, PurchaseRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PurchasesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _itemNameMeta =
      const VerificationMeta('itemName');
  @override
  late final GeneratedColumn<String> itemName = GeneratedColumn<String>(
      'item_name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _storeMeta = const VerificationMeta('store');
  @override
  late final GeneratedColumn<String> store = GeneratedColumn<String>(
      'store', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _startDateMeta =
      const VerificationMeta('startDate');
  @override
  late final GeneratedColumn<String> startDate = GeneratedColumn<String>(
      'start_date', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _returnWindowDaysMeta =
      const VerificationMeta('returnWindowDays');
  @override
  late final GeneratedColumn<int> returnWindowDays = GeneratedColumn<int>(
      'return_window_days', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _warrantyAmountMeta =
      const VerificationMeta('warrantyAmount');
  @override
  late final GeneratedColumn<int> warrantyAmount = GeneratedColumn<int>(
      'warranty_amount', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _warrantyUnitMeta =
      const VerificationMeta('warrantyUnit');
  @override
  late final GeneratedColumn<String> warrantyUnit = GeneratedColumn<String>(
      'warranty_unit', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
      'notes', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
      'status', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('open'));
  static const VerificationMeta _remindersEnabledMeta =
      const VerificationMeta('remindersEnabled');
  @override
  late final GeneratedColumn<bool> remindersEnabled = GeneratedColumn<bool>(
      'reminders_enabled', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("reminders_enabled" IN (0, 1))'),
      defaultValue: const Constant(true));
  static const VerificationMeta _returnLeadDaysMeta =
      const VerificationMeta('returnLeadDays');
  @override
  late final GeneratedColumn<int> returnLeadDays = GeneratedColumn<int>(
      'return_lead_days', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(3));
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  static const VerificationMeta _isDemoMeta = const VerificationMeta('isDemo');
  @override
  late final GeneratedColumn<bool> isDemo = GeneratedColumn<bool>(
      'is_demo', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("is_demo" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _receiptIdMeta =
      const VerificationMeta('receiptId');
  @override
  late final GeneratedColumn<String> receiptId = GeneratedColumn<String>(
      'receipt_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _sellerMeta = const VerificationMeta('seller');
  @override
  late final GeneratedColumn<String> seller = GeneratedColumn<String>(
      'seller', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _orderNumberMeta =
      const VerificationMeta('orderNumber');
  @override
  late final GeneratedColumn<String> orderNumber = GeneratedColumn<String>(
      'order_number', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _quantityMeta =
      const VerificationMeta('quantity');
  @override
  late final GeneratedColumn<int> quantity = GeneratedColumn<int>(
      'quantity', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(1));
  static const VerificationMeta _priceCentsMeta =
      const VerificationMeta('priceCents');
  @override
  late final GeneratedColumn<int> priceCents = GeneratedColumn<int>(
      'price_cents', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        itemName,
        store,
        startDate,
        returnWindowDays,
        warrantyAmount,
        warrantyUnit,
        notes,
        status,
        remindersEnabled,
        returnLeadDays,
        createdAt,
        updatedAt,
        isDemo,
        receiptId,
        seller,
        orderNumber,
        quantity,
        priceCents
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'purchases';
  @override
  VerificationContext validateIntegrity(Insertable<PurchaseRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('item_name')) {
      context.handle(_itemNameMeta,
          itemName.isAcceptableOrUnknown(data['item_name']!, _itemNameMeta));
    } else if (isInserting) {
      context.missing(_itemNameMeta);
    }
    if (data.containsKey('store')) {
      context.handle(
          _storeMeta, store.isAcceptableOrUnknown(data['store']!, _storeMeta));
    }
    if (data.containsKey('start_date')) {
      context.handle(_startDateMeta,
          startDate.isAcceptableOrUnknown(data['start_date']!, _startDateMeta));
    } else if (isInserting) {
      context.missing(_startDateMeta);
    }
    if (data.containsKey('return_window_days')) {
      context.handle(
          _returnWindowDaysMeta,
          returnWindowDays.isAcceptableOrUnknown(
              data['return_window_days']!, _returnWindowDaysMeta));
    }
    if (data.containsKey('warranty_amount')) {
      context.handle(
          _warrantyAmountMeta,
          warrantyAmount.isAcceptableOrUnknown(
              data['warranty_amount']!, _warrantyAmountMeta));
    }
    if (data.containsKey('warranty_unit')) {
      context.handle(
          _warrantyUnitMeta,
          warrantyUnit.isAcceptableOrUnknown(
              data['warranty_unit']!, _warrantyUnitMeta));
    }
    if (data.containsKey('notes')) {
      context.handle(
          _notesMeta, notes.isAcceptableOrUnknown(data['notes']!, _notesMeta));
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta,
          status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    }
    if (data.containsKey('reminders_enabled')) {
      context.handle(
          _remindersEnabledMeta,
          remindersEnabled.isAcceptableOrUnknown(
              data['reminders_enabled']!, _remindersEnabledMeta));
    }
    if (data.containsKey('return_lead_days')) {
      context.handle(
          _returnLeadDaysMeta,
          returnLeadDays.isAcceptableOrUnknown(
              data['return_lead_days']!, _returnLeadDaysMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    }
    if (data.containsKey('is_demo')) {
      context.handle(_isDemoMeta,
          isDemo.isAcceptableOrUnknown(data['is_demo']!, _isDemoMeta));
    }
    if (data.containsKey('receipt_id')) {
      context.handle(_receiptIdMeta,
          receiptId.isAcceptableOrUnknown(data['receipt_id']!, _receiptIdMeta));
    }
    if (data.containsKey('seller')) {
      context.handle(_sellerMeta,
          seller.isAcceptableOrUnknown(data['seller']!, _sellerMeta));
    }
    if (data.containsKey('order_number')) {
      context.handle(
          _orderNumberMeta,
          orderNumber.isAcceptableOrUnknown(
              data['order_number']!, _orderNumberMeta));
    }
    if (data.containsKey('quantity')) {
      context.handle(_quantityMeta,
          quantity.isAcceptableOrUnknown(data['quantity']!, _quantityMeta));
    }
    if (data.containsKey('price_cents')) {
      context.handle(
          _priceCentsMeta,
          priceCents.isAcceptableOrUnknown(
              data['price_cents']!, _priceCentsMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PurchaseRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PurchaseRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      itemName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}item_name'])!,
      store: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}store'])!,
      startDate: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}start_date'])!,
      returnWindowDays: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}return_window_days']),
      warrantyAmount: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}warranty_amount']),
      warrantyUnit: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}warranty_unit']),
      notes: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}notes'])!,
      status: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      remindersEnabled: attachedDatabase.typeMapping.read(
          DriftSqlType.bool, data['${effectivePrefix}reminders_enabled'])!,
      returnLeadDays: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}return_lead_days'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
      isDemo: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}is_demo'])!,
      receiptId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}receipt_id']),
      seller: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}seller'])!,
      orderNumber: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}order_number'])!,
      quantity: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}quantity'])!,
      priceCents: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}price_cents']),
    );
  }

  @override
  $PurchasesTable createAlias(String alias) {
    return $PurchasesTable(attachedDatabase, alias);
  }
}

class PurchaseRow extends DataClass implements Insertable<PurchaseRow> {
  final String id;
  final String itemName;
  final String store;

  /// Purchase or delivery date, `YYYY-MM-DD`. Text, not a `DateTimeColumn`:
  /// a date stored as a UTC instant moves to the previous day in any zone
  /// west of Greenwich.
  final String startDate;

  /// Days allowed for a return; null when no return is tracked.
  final int? returnWindowDays;

  /// v17: warranty length, in [warrantyUnit]s; null when none is tracked.
  /// Replaced `warranty_months`, so "90 days" and "2 years" are exact.
  final int? warrantyAmount;

  /// v17: `day`, `month` or `year` (`DurationUnit.warrantyUnits`); null
  /// exactly when [warrantyAmount] is.
  final String? warrantyUnit;
  final String notes;

  /// `open`, `returned` or `kept` — see `PurchaseStatus`.
  final String status;

  /// On by default, unlike task reminders: entering a return window is the
  /// opt-in, and a deadline tracker that does not remind is a list.
  final bool remindersEnabled;
  final int returnLeadDays;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isDemo;

  /// v15: the receipt this item shares with others; null for an item that
  /// is its own receipt. Not a foreign key: a receipt is the group, not a
  /// row, so deleting the first item must not take the others with it.
  final String? receiptId;

  /// v17: who sold the item when not the store itself ("Sold by: …").
  final String seller;

  /// v15: the retailer's order or receipt number.
  final String orderNumber;

  /// v15: units bought of this product.
  final int quantity;

  /// v15: what was paid for the line (all units) in cents; null when not
  /// recorded.
  final int? priceCents;
  const PurchaseRow(
      {required this.id,
      required this.itemName,
      required this.store,
      required this.startDate,
      this.returnWindowDays,
      this.warrantyAmount,
      this.warrantyUnit,
      required this.notes,
      required this.status,
      required this.remindersEnabled,
      required this.returnLeadDays,
      required this.createdAt,
      required this.updatedAt,
      required this.isDemo,
      this.receiptId,
      required this.seller,
      required this.orderNumber,
      required this.quantity,
      this.priceCents});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['item_name'] = Variable<String>(itemName);
    map['store'] = Variable<String>(store);
    map['start_date'] = Variable<String>(startDate);
    if (!nullToAbsent || returnWindowDays != null) {
      map['return_window_days'] = Variable<int>(returnWindowDays);
    }
    if (!nullToAbsent || warrantyAmount != null) {
      map['warranty_amount'] = Variable<int>(warrantyAmount);
    }
    if (!nullToAbsent || warrantyUnit != null) {
      map['warranty_unit'] = Variable<String>(warrantyUnit);
    }
    map['notes'] = Variable<String>(notes);
    map['status'] = Variable<String>(status);
    map['reminders_enabled'] = Variable<bool>(remindersEnabled);
    map['return_lead_days'] = Variable<int>(returnLeadDays);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['is_demo'] = Variable<bool>(isDemo);
    if (!nullToAbsent || receiptId != null) {
      map['receipt_id'] = Variable<String>(receiptId);
    }
    map['seller'] = Variable<String>(seller);
    map['order_number'] = Variable<String>(orderNumber);
    map['quantity'] = Variable<int>(quantity);
    if (!nullToAbsent || priceCents != null) {
      map['price_cents'] = Variable<int>(priceCents);
    }
    return map;
  }

  PurchasesCompanion toCompanion(bool nullToAbsent) {
    return PurchasesCompanion(
      id: Value(id),
      itemName: Value(itemName),
      store: Value(store),
      startDate: Value(startDate),
      returnWindowDays: returnWindowDays == null && nullToAbsent
          ? const Value.absent()
          : Value(returnWindowDays),
      warrantyAmount: warrantyAmount == null && nullToAbsent
          ? const Value.absent()
          : Value(warrantyAmount),
      warrantyUnit: warrantyUnit == null && nullToAbsent
          ? const Value.absent()
          : Value(warrantyUnit),
      notes: Value(notes),
      status: Value(status),
      remindersEnabled: Value(remindersEnabled),
      returnLeadDays: Value(returnLeadDays),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      isDemo: Value(isDemo),
      receiptId: receiptId == null && nullToAbsent
          ? const Value.absent()
          : Value(receiptId),
      seller: Value(seller),
      orderNumber: Value(orderNumber),
      quantity: Value(quantity),
      priceCents: priceCents == null && nullToAbsent
          ? const Value.absent()
          : Value(priceCents),
    );
  }

  factory PurchaseRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PurchaseRow(
      id: serializer.fromJson<String>(json['id']),
      itemName: serializer.fromJson<String>(json['itemName']),
      store: serializer.fromJson<String>(json['store']),
      startDate: serializer.fromJson<String>(json['startDate']),
      returnWindowDays: serializer.fromJson<int?>(json['returnWindowDays']),
      warrantyAmount: serializer.fromJson<int?>(json['warrantyAmount']),
      warrantyUnit: serializer.fromJson<String?>(json['warrantyUnit']),
      notes: serializer.fromJson<String>(json['notes']),
      status: serializer.fromJson<String>(json['status']),
      remindersEnabled: serializer.fromJson<bool>(json['remindersEnabled']),
      returnLeadDays: serializer.fromJson<int>(json['returnLeadDays']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      isDemo: serializer.fromJson<bool>(json['isDemo']),
      receiptId: serializer.fromJson<String?>(json['receiptId']),
      seller: serializer.fromJson<String>(json['seller']),
      orderNumber: serializer.fromJson<String>(json['orderNumber']),
      quantity: serializer.fromJson<int>(json['quantity']),
      priceCents: serializer.fromJson<int?>(json['priceCents']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'itemName': serializer.toJson<String>(itemName),
      'store': serializer.toJson<String>(store),
      'startDate': serializer.toJson<String>(startDate),
      'returnWindowDays': serializer.toJson<int?>(returnWindowDays),
      'warrantyAmount': serializer.toJson<int?>(warrantyAmount),
      'warrantyUnit': serializer.toJson<String?>(warrantyUnit),
      'notes': serializer.toJson<String>(notes),
      'status': serializer.toJson<String>(status),
      'remindersEnabled': serializer.toJson<bool>(remindersEnabled),
      'returnLeadDays': serializer.toJson<int>(returnLeadDays),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'isDemo': serializer.toJson<bool>(isDemo),
      'receiptId': serializer.toJson<String?>(receiptId),
      'seller': serializer.toJson<String>(seller),
      'orderNumber': serializer.toJson<String>(orderNumber),
      'quantity': serializer.toJson<int>(quantity),
      'priceCents': serializer.toJson<int?>(priceCents),
    };
  }

  PurchaseRow copyWith(
          {String? id,
          String? itemName,
          String? store,
          String? startDate,
          Value<int?> returnWindowDays = const Value.absent(),
          Value<int?> warrantyAmount = const Value.absent(),
          Value<String?> warrantyUnit = const Value.absent(),
          String? notes,
          String? status,
          bool? remindersEnabled,
          int? returnLeadDays,
          DateTime? createdAt,
          DateTime? updatedAt,
          bool? isDemo,
          Value<String?> receiptId = const Value.absent(),
          String? seller,
          String? orderNumber,
          int? quantity,
          Value<int?> priceCents = const Value.absent()}) =>
      PurchaseRow(
        id: id ?? this.id,
        itemName: itemName ?? this.itemName,
        store: store ?? this.store,
        startDate: startDate ?? this.startDate,
        returnWindowDays: returnWindowDays.present
            ? returnWindowDays.value
            : this.returnWindowDays,
        warrantyAmount:
            warrantyAmount.present ? warrantyAmount.value : this.warrantyAmount,
        warrantyUnit:
            warrantyUnit.present ? warrantyUnit.value : this.warrantyUnit,
        notes: notes ?? this.notes,
        status: status ?? this.status,
        remindersEnabled: remindersEnabled ?? this.remindersEnabled,
        returnLeadDays: returnLeadDays ?? this.returnLeadDays,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        isDemo: isDemo ?? this.isDemo,
        receiptId: receiptId.present ? receiptId.value : this.receiptId,
        seller: seller ?? this.seller,
        orderNumber: orderNumber ?? this.orderNumber,
        quantity: quantity ?? this.quantity,
        priceCents: priceCents.present ? priceCents.value : this.priceCents,
      );
  PurchaseRow copyWithCompanion(PurchasesCompanion data) {
    return PurchaseRow(
      id: data.id.present ? data.id.value : this.id,
      itemName: data.itemName.present ? data.itemName.value : this.itemName,
      store: data.store.present ? data.store.value : this.store,
      startDate: data.startDate.present ? data.startDate.value : this.startDate,
      returnWindowDays: data.returnWindowDays.present
          ? data.returnWindowDays.value
          : this.returnWindowDays,
      warrantyAmount: data.warrantyAmount.present
          ? data.warrantyAmount.value
          : this.warrantyAmount,
      warrantyUnit: data.warrantyUnit.present
          ? data.warrantyUnit.value
          : this.warrantyUnit,
      notes: data.notes.present ? data.notes.value : this.notes,
      status: data.status.present ? data.status.value : this.status,
      remindersEnabled: data.remindersEnabled.present
          ? data.remindersEnabled.value
          : this.remindersEnabled,
      returnLeadDays: data.returnLeadDays.present
          ? data.returnLeadDays.value
          : this.returnLeadDays,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      isDemo: data.isDemo.present ? data.isDemo.value : this.isDemo,
      receiptId: data.receiptId.present ? data.receiptId.value : this.receiptId,
      seller: data.seller.present ? data.seller.value : this.seller,
      orderNumber:
          data.orderNumber.present ? data.orderNumber.value : this.orderNumber,
      quantity: data.quantity.present ? data.quantity.value : this.quantity,
      priceCents:
          data.priceCents.present ? data.priceCents.value : this.priceCents,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PurchaseRow(')
          ..write('id: $id, ')
          ..write('itemName: $itemName, ')
          ..write('store: $store, ')
          ..write('startDate: $startDate, ')
          ..write('returnWindowDays: $returnWindowDays, ')
          ..write('warrantyAmount: $warrantyAmount, ')
          ..write('warrantyUnit: $warrantyUnit, ')
          ..write('notes: $notes, ')
          ..write('status: $status, ')
          ..write('remindersEnabled: $remindersEnabled, ')
          ..write('returnLeadDays: $returnLeadDays, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDemo: $isDemo, ')
          ..write('receiptId: $receiptId, ')
          ..write('seller: $seller, ')
          ..write('orderNumber: $orderNumber, ')
          ..write('quantity: $quantity, ')
          ..write('priceCents: $priceCents')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      itemName,
      store,
      startDate,
      returnWindowDays,
      warrantyAmount,
      warrantyUnit,
      notes,
      status,
      remindersEnabled,
      returnLeadDays,
      createdAt,
      updatedAt,
      isDemo,
      receiptId,
      seller,
      orderNumber,
      quantity,
      priceCents);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PurchaseRow &&
          other.id == this.id &&
          other.itemName == this.itemName &&
          other.store == this.store &&
          other.startDate == this.startDate &&
          other.returnWindowDays == this.returnWindowDays &&
          other.warrantyAmount == this.warrantyAmount &&
          other.warrantyUnit == this.warrantyUnit &&
          other.notes == this.notes &&
          other.status == this.status &&
          other.remindersEnabled == this.remindersEnabled &&
          other.returnLeadDays == this.returnLeadDays &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.isDemo == this.isDemo &&
          other.receiptId == this.receiptId &&
          other.seller == this.seller &&
          other.orderNumber == this.orderNumber &&
          other.quantity == this.quantity &&
          other.priceCents == this.priceCents);
}

class PurchasesCompanion extends UpdateCompanion<PurchaseRow> {
  final Value<String> id;
  final Value<String> itemName;
  final Value<String> store;
  final Value<String> startDate;
  final Value<int?> returnWindowDays;
  final Value<int?> warrantyAmount;
  final Value<String?> warrantyUnit;
  final Value<String> notes;
  final Value<String> status;
  final Value<bool> remindersEnabled;
  final Value<int> returnLeadDays;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<bool> isDemo;
  final Value<String?> receiptId;
  final Value<String> seller;
  final Value<String> orderNumber;
  final Value<int> quantity;
  final Value<int?> priceCents;
  final Value<int> rowid;
  const PurchasesCompanion({
    this.id = const Value.absent(),
    this.itemName = const Value.absent(),
    this.store = const Value.absent(),
    this.startDate = const Value.absent(),
    this.returnWindowDays = const Value.absent(),
    this.warrantyAmount = const Value.absent(),
    this.warrantyUnit = const Value.absent(),
    this.notes = const Value.absent(),
    this.status = const Value.absent(),
    this.remindersEnabled = const Value.absent(),
    this.returnLeadDays = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.isDemo = const Value.absent(),
    this.receiptId = const Value.absent(),
    this.seller = const Value.absent(),
    this.orderNumber = const Value.absent(),
    this.quantity = const Value.absent(),
    this.priceCents = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PurchasesCompanion.insert({
    required String id,
    required String itemName,
    this.store = const Value.absent(),
    required String startDate,
    this.returnWindowDays = const Value.absent(),
    this.warrantyAmount = const Value.absent(),
    this.warrantyUnit = const Value.absent(),
    this.notes = const Value.absent(),
    this.status = const Value.absent(),
    this.remindersEnabled = const Value.absent(),
    this.returnLeadDays = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.isDemo = const Value.absent(),
    this.receiptId = const Value.absent(),
    this.seller = const Value.absent(),
    this.orderNumber = const Value.absent(),
    this.quantity = const Value.absent(),
    this.priceCents = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        itemName = Value(itemName),
        startDate = Value(startDate);
  static Insertable<PurchaseRow> custom({
    Expression<String>? id,
    Expression<String>? itemName,
    Expression<String>? store,
    Expression<String>? startDate,
    Expression<int>? returnWindowDays,
    Expression<int>? warrantyAmount,
    Expression<String>? warrantyUnit,
    Expression<String>? notes,
    Expression<String>? status,
    Expression<bool>? remindersEnabled,
    Expression<int>? returnLeadDays,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<bool>? isDemo,
    Expression<String>? receiptId,
    Expression<String>? seller,
    Expression<String>? orderNumber,
    Expression<int>? quantity,
    Expression<int>? priceCents,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (itemName != null) 'item_name': itemName,
      if (store != null) 'store': store,
      if (startDate != null) 'start_date': startDate,
      if (returnWindowDays != null) 'return_window_days': returnWindowDays,
      if (warrantyAmount != null) 'warranty_amount': warrantyAmount,
      if (warrantyUnit != null) 'warranty_unit': warrantyUnit,
      if (notes != null) 'notes': notes,
      if (status != null) 'status': status,
      if (remindersEnabled != null) 'reminders_enabled': remindersEnabled,
      if (returnLeadDays != null) 'return_lead_days': returnLeadDays,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (isDemo != null) 'is_demo': isDemo,
      if (receiptId != null) 'receipt_id': receiptId,
      if (seller != null) 'seller': seller,
      if (orderNumber != null) 'order_number': orderNumber,
      if (quantity != null) 'quantity': quantity,
      if (priceCents != null) 'price_cents': priceCents,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PurchasesCompanion copyWith(
      {Value<String>? id,
      Value<String>? itemName,
      Value<String>? store,
      Value<String>? startDate,
      Value<int?>? returnWindowDays,
      Value<int?>? warrantyAmount,
      Value<String?>? warrantyUnit,
      Value<String>? notes,
      Value<String>? status,
      Value<bool>? remindersEnabled,
      Value<int>? returnLeadDays,
      Value<DateTime>? createdAt,
      Value<DateTime>? updatedAt,
      Value<bool>? isDemo,
      Value<String?>? receiptId,
      Value<String>? seller,
      Value<String>? orderNumber,
      Value<int>? quantity,
      Value<int?>? priceCents,
      Value<int>? rowid}) {
    return PurchasesCompanion(
      id: id ?? this.id,
      itemName: itemName ?? this.itemName,
      store: store ?? this.store,
      startDate: startDate ?? this.startDate,
      returnWindowDays: returnWindowDays ?? this.returnWindowDays,
      warrantyAmount: warrantyAmount ?? this.warrantyAmount,
      warrantyUnit: warrantyUnit ?? this.warrantyUnit,
      notes: notes ?? this.notes,
      status: status ?? this.status,
      remindersEnabled: remindersEnabled ?? this.remindersEnabled,
      returnLeadDays: returnLeadDays ?? this.returnLeadDays,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isDemo: isDemo ?? this.isDemo,
      receiptId: receiptId ?? this.receiptId,
      seller: seller ?? this.seller,
      orderNumber: orderNumber ?? this.orderNumber,
      quantity: quantity ?? this.quantity,
      priceCents: priceCents ?? this.priceCents,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (itemName.present) {
      map['item_name'] = Variable<String>(itemName.value);
    }
    if (store.present) {
      map['store'] = Variable<String>(store.value);
    }
    if (startDate.present) {
      map['start_date'] = Variable<String>(startDate.value);
    }
    if (returnWindowDays.present) {
      map['return_window_days'] = Variable<int>(returnWindowDays.value);
    }
    if (warrantyAmount.present) {
      map['warranty_amount'] = Variable<int>(warrantyAmount.value);
    }
    if (warrantyUnit.present) {
      map['warranty_unit'] = Variable<String>(warrantyUnit.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (remindersEnabled.present) {
      map['reminders_enabled'] = Variable<bool>(remindersEnabled.value);
    }
    if (returnLeadDays.present) {
      map['return_lead_days'] = Variable<int>(returnLeadDays.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (isDemo.present) {
      map['is_demo'] = Variable<bool>(isDemo.value);
    }
    if (receiptId.present) {
      map['receipt_id'] = Variable<String>(receiptId.value);
    }
    if (seller.present) {
      map['seller'] = Variable<String>(seller.value);
    }
    if (orderNumber.present) {
      map['order_number'] = Variable<String>(orderNumber.value);
    }
    if (quantity.present) {
      map['quantity'] = Variable<int>(quantity.value);
    }
    if (priceCents.present) {
      map['price_cents'] = Variable<int>(priceCents.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PurchasesCompanion(')
          ..write('id: $id, ')
          ..write('itemName: $itemName, ')
          ..write('store: $store, ')
          ..write('startDate: $startDate, ')
          ..write('returnWindowDays: $returnWindowDays, ')
          ..write('warrantyAmount: $warrantyAmount, ')
          ..write('warrantyUnit: $warrantyUnit, ')
          ..write('notes: $notes, ')
          ..write('status: $status, ')
          ..write('remindersEnabled: $remindersEnabled, ')
          ..write('returnLeadDays: $returnLeadDays, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDemo: $isDemo, ')
          ..write('receiptId: $receiptId, ')
          ..write('seller: $seller, ')
          ..write('orderNumber: $orderNumber, ')
          ..write('quantity: $quantity, ')
          ..write('priceCents: $priceCents, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StorePoliciesTable extends StorePolicies
    with TableInfo<$StorePoliciesTable, StorePolicyRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StorePoliciesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _storeKeyMeta =
      const VerificationMeta('storeKey');
  @override
  late final GeneratedColumn<String> storeKey = GeneratedColumn<String>(
      'store_key', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _sellerKeyMeta =
      const VerificationMeta('sellerKey');
  @override
  late final GeneratedColumn<String> sellerKey = GeneratedColumn<String>(
      'seller_key', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _storeMeta = const VerificationMeta('store');
  @override
  late final GeneratedColumn<String> store = GeneratedColumn<String>(
      'store', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _sellerMeta = const VerificationMeta('seller');
  @override
  late final GeneratedColumn<String> seller = GeneratedColumn<String>(
      'seller', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _returnWindowDaysMeta =
      const VerificationMeta('returnWindowDays');
  @override
  late final GeneratedColumn<int> returnWindowDays = GeneratedColumn<int>(
      'return_window_days', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _warrantyAmountMeta =
      const VerificationMeta('warrantyAmount');
  @override
  late final GeneratedColumn<int> warrantyAmount = GeneratedColumn<int>(
      'warranty_amount', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _warrantyUnitMeta =
      const VerificationMeta('warrantyUnit');
  @override
  late final GeneratedColumn<String> warrantyUnit = GeneratedColumn<String>(
      'warranty_unit', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  @override
  List<GeneratedColumn> get $columns => [
        storeKey,
        sellerKey,
        store,
        seller,
        returnWindowDays,
        warrantyAmount,
        warrantyUnit,
        updatedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'store_policies';
  @override
  VerificationContext validateIntegrity(Insertable<StorePolicyRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('store_key')) {
      context.handle(_storeKeyMeta,
          storeKey.isAcceptableOrUnknown(data['store_key']!, _storeKeyMeta));
    } else if (isInserting) {
      context.missing(_storeKeyMeta);
    }
    if (data.containsKey('seller_key')) {
      context.handle(_sellerKeyMeta,
          sellerKey.isAcceptableOrUnknown(data['seller_key']!, _sellerKeyMeta));
    }
    if (data.containsKey('store')) {
      context.handle(
          _storeMeta, store.isAcceptableOrUnknown(data['store']!, _storeMeta));
    } else if (isInserting) {
      context.missing(_storeMeta);
    }
    if (data.containsKey('seller')) {
      context.handle(_sellerMeta,
          seller.isAcceptableOrUnknown(data['seller']!, _sellerMeta));
    }
    if (data.containsKey('return_window_days')) {
      context.handle(
          _returnWindowDaysMeta,
          returnWindowDays.isAcceptableOrUnknown(
              data['return_window_days']!, _returnWindowDaysMeta));
    }
    if (data.containsKey('warranty_amount')) {
      context.handle(
          _warrantyAmountMeta,
          warrantyAmount.isAcceptableOrUnknown(
              data['warranty_amount']!, _warrantyAmountMeta));
    }
    if (data.containsKey('warranty_unit')) {
      context.handle(
          _warrantyUnitMeta,
          warrantyUnit.isAcceptableOrUnknown(
              data['warranty_unit']!, _warrantyUnitMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {storeKey, sellerKey};
  @override
  StorePolicyRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StorePolicyRow(
      storeKey: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}store_key'])!,
      sellerKey: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}seller_key'])!,
      store: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}store'])!,
      seller: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}seller'])!,
      returnWindowDays: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}return_window_days']),
      warrantyAmount: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}warranty_amount']),
      warrantyUnit: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}warranty_unit']),
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $StorePoliciesTable createAlias(String alias) {
    return $StorePoliciesTable(attachedDatabase, alias);
  }
}

class StorePolicyRow extends DataClass implements Insertable<StorePolicyRow> {
  final String storeKey;

  /// Empty for the store as a whole.
  final String sellerKey;
  final String store;
  final String seller;
  final int? returnWindowDays;
  final int? warrantyAmount;
  final String? warrantyUnit;
  final DateTime updatedAt;
  const StorePolicyRow(
      {required this.storeKey,
      required this.sellerKey,
      required this.store,
      required this.seller,
      this.returnWindowDays,
      this.warrantyAmount,
      this.warrantyUnit,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['store_key'] = Variable<String>(storeKey);
    map['seller_key'] = Variable<String>(sellerKey);
    map['store'] = Variable<String>(store);
    map['seller'] = Variable<String>(seller);
    if (!nullToAbsent || returnWindowDays != null) {
      map['return_window_days'] = Variable<int>(returnWindowDays);
    }
    if (!nullToAbsent || warrantyAmount != null) {
      map['warranty_amount'] = Variable<int>(warrantyAmount);
    }
    if (!nullToAbsent || warrantyUnit != null) {
      map['warranty_unit'] = Variable<String>(warrantyUnit);
    }
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  StorePoliciesCompanion toCompanion(bool nullToAbsent) {
    return StorePoliciesCompanion(
      storeKey: Value(storeKey),
      sellerKey: Value(sellerKey),
      store: Value(store),
      seller: Value(seller),
      returnWindowDays: returnWindowDays == null && nullToAbsent
          ? const Value.absent()
          : Value(returnWindowDays),
      warrantyAmount: warrantyAmount == null && nullToAbsent
          ? const Value.absent()
          : Value(warrantyAmount),
      warrantyUnit: warrantyUnit == null && nullToAbsent
          ? const Value.absent()
          : Value(warrantyUnit),
      updatedAt: Value(updatedAt),
    );
  }

  factory StorePolicyRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StorePolicyRow(
      storeKey: serializer.fromJson<String>(json['storeKey']),
      sellerKey: serializer.fromJson<String>(json['sellerKey']),
      store: serializer.fromJson<String>(json['store']),
      seller: serializer.fromJson<String>(json['seller']),
      returnWindowDays: serializer.fromJson<int?>(json['returnWindowDays']),
      warrantyAmount: serializer.fromJson<int?>(json['warrantyAmount']),
      warrantyUnit: serializer.fromJson<String?>(json['warrantyUnit']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'storeKey': serializer.toJson<String>(storeKey),
      'sellerKey': serializer.toJson<String>(sellerKey),
      'store': serializer.toJson<String>(store),
      'seller': serializer.toJson<String>(seller),
      'returnWindowDays': serializer.toJson<int?>(returnWindowDays),
      'warrantyAmount': serializer.toJson<int?>(warrantyAmount),
      'warrantyUnit': serializer.toJson<String?>(warrantyUnit),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  StorePolicyRow copyWith(
          {String? storeKey,
          String? sellerKey,
          String? store,
          String? seller,
          Value<int?> returnWindowDays = const Value.absent(),
          Value<int?> warrantyAmount = const Value.absent(),
          Value<String?> warrantyUnit = const Value.absent(),
          DateTime? updatedAt}) =>
      StorePolicyRow(
        storeKey: storeKey ?? this.storeKey,
        sellerKey: sellerKey ?? this.sellerKey,
        store: store ?? this.store,
        seller: seller ?? this.seller,
        returnWindowDays: returnWindowDays.present
            ? returnWindowDays.value
            : this.returnWindowDays,
        warrantyAmount:
            warrantyAmount.present ? warrantyAmount.value : this.warrantyAmount,
        warrantyUnit:
            warrantyUnit.present ? warrantyUnit.value : this.warrantyUnit,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  StorePolicyRow copyWithCompanion(StorePoliciesCompanion data) {
    return StorePolicyRow(
      storeKey: data.storeKey.present ? data.storeKey.value : this.storeKey,
      sellerKey: data.sellerKey.present ? data.sellerKey.value : this.sellerKey,
      store: data.store.present ? data.store.value : this.store,
      seller: data.seller.present ? data.seller.value : this.seller,
      returnWindowDays: data.returnWindowDays.present
          ? data.returnWindowDays.value
          : this.returnWindowDays,
      warrantyAmount: data.warrantyAmount.present
          ? data.warrantyAmount.value
          : this.warrantyAmount,
      warrantyUnit: data.warrantyUnit.present
          ? data.warrantyUnit.value
          : this.warrantyUnit,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StorePolicyRow(')
          ..write('storeKey: $storeKey, ')
          ..write('sellerKey: $sellerKey, ')
          ..write('store: $store, ')
          ..write('seller: $seller, ')
          ..write('returnWindowDays: $returnWindowDays, ')
          ..write('warrantyAmount: $warrantyAmount, ')
          ..write('warrantyUnit: $warrantyUnit, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(storeKey, sellerKey, store, seller,
      returnWindowDays, warrantyAmount, warrantyUnit, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StorePolicyRow &&
          other.storeKey == this.storeKey &&
          other.sellerKey == this.sellerKey &&
          other.store == this.store &&
          other.seller == this.seller &&
          other.returnWindowDays == this.returnWindowDays &&
          other.warrantyAmount == this.warrantyAmount &&
          other.warrantyUnit == this.warrantyUnit &&
          other.updatedAt == this.updatedAt);
}

class StorePoliciesCompanion extends UpdateCompanion<StorePolicyRow> {
  final Value<String> storeKey;
  final Value<String> sellerKey;
  final Value<String> store;
  final Value<String> seller;
  final Value<int?> returnWindowDays;
  final Value<int?> warrantyAmount;
  final Value<String?> warrantyUnit;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const StorePoliciesCompanion({
    this.storeKey = const Value.absent(),
    this.sellerKey = const Value.absent(),
    this.store = const Value.absent(),
    this.seller = const Value.absent(),
    this.returnWindowDays = const Value.absent(),
    this.warrantyAmount = const Value.absent(),
    this.warrantyUnit = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StorePoliciesCompanion.insert({
    required String storeKey,
    this.sellerKey = const Value.absent(),
    required String store,
    this.seller = const Value.absent(),
    this.returnWindowDays = const Value.absent(),
    this.warrantyAmount = const Value.absent(),
    this.warrantyUnit = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : storeKey = Value(storeKey),
        store = Value(store);
  static Insertable<StorePolicyRow> custom({
    Expression<String>? storeKey,
    Expression<String>? sellerKey,
    Expression<String>? store,
    Expression<String>? seller,
    Expression<int>? returnWindowDays,
    Expression<int>? warrantyAmount,
    Expression<String>? warrantyUnit,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (storeKey != null) 'store_key': storeKey,
      if (sellerKey != null) 'seller_key': sellerKey,
      if (store != null) 'store': store,
      if (seller != null) 'seller': seller,
      if (returnWindowDays != null) 'return_window_days': returnWindowDays,
      if (warrantyAmount != null) 'warranty_amount': warrantyAmount,
      if (warrantyUnit != null) 'warranty_unit': warrantyUnit,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StorePoliciesCompanion copyWith(
      {Value<String>? storeKey,
      Value<String>? sellerKey,
      Value<String>? store,
      Value<String>? seller,
      Value<int?>? returnWindowDays,
      Value<int?>? warrantyAmount,
      Value<String?>? warrantyUnit,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return StorePoliciesCompanion(
      storeKey: storeKey ?? this.storeKey,
      sellerKey: sellerKey ?? this.sellerKey,
      store: store ?? this.store,
      seller: seller ?? this.seller,
      returnWindowDays: returnWindowDays ?? this.returnWindowDays,
      warrantyAmount: warrantyAmount ?? this.warrantyAmount,
      warrantyUnit: warrantyUnit ?? this.warrantyUnit,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (storeKey.present) {
      map['store_key'] = Variable<String>(storeKey.value);
    }
    if (sellerKey.present) {
      map['seller_key'] = Variable<String>(sellerKey.value);
    }
    if (store.present) {
      map['store'] = Variable<String>(store.value);
    }
    if (seller.present) {
      map['seller'] = Variable<String>(seller.value);
    }
    if (returnWindowDays.present) {
      map['return_window_days'] = Variable<int>(returnWindowDays.value);
    }
    if (warrantyAmount.present) {
      map['warranty_amount'] = Variable<int>(warrantyAmount.value);
    }
    if (warrantyUnit.present) {
      map['warranty_unit'] = Variable<String>(warrantyUnit.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StorePoliciesCompanion(')
          ..write('storeKey: $storeKey, ')
          ..write('sellerKey: $sellerKey, ')
          ..write('store: $store, ')
          ..write('seller: $seller, ')
          ..write('returnWindowDays: $returnWindowDays, ')
          ..write('warrantyAmount: $warrantyAmount, ')
          ..write('warrantyUnit: $warrantyUnit, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ReceiptFindingsTable extends ReceiptFindings
    with TableInfo<$ReceiptFindingsTable, ReceiptFindingRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReceiptFindingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _observedAtMeta =
      const VerificationMeta('observedAt');
  @override
  late final GeneratedColumn<DateTime> observedAt = GeneratedColumn<DateTime>(
      'observed_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _storeMeta = const VerificationMeta('store');
  @override
  late final GeneratedColumn<String> store = GeneratedColumn<String>(
      'store', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _parserVersionMeta =
      const VerificationMeta('parserVersion');
  @override
  late final GeneratedColumn<int> parserVersion = GeneratedColumn<int>(
      'parser_version', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _itemCountMeta =
      const VerificationMeta('itemCount');
  @override
  late final GeneratedColumn<int> itemCount = GeneratedColumn<int>(
      'item_count', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _itemsWithPriceMeta =
      const VerificationMeta('itemsWithPrice');
  @override
  late final GeneratedColumn<int> itemsWithPrice = GeneratedColumn<int>(
      'items_with_price', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _itemsWithReturnByMeta =
      const VerificationMeta('itemsWithReturnBy');
  @override
  late final GeneratedColumn<int> itemsWithReturnBy = GeneratedColumn<int>(
      'items_with_return_by', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _itemsWithWarrantyMeta =
      const VerificationMeta('itemsWithWarranty');
  @override
  late final GeneratedColumn<int> itemsWithWarranty = GeneratedColumn<int>(
      'items_with_warranty', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _sellerCountMeta =
      const VerificationMeta('sellerCount');
  @override
  late final GeneratedColumn<int> sellerCount = GeneratedColumn<int>(
      'seller_count', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _hasDateMeta =
      const VerificationMeta('hasDate');
  @override
  late final GeneratedColumn<bool> hasDate = GeneratedColumn<bool>(
      'has_date', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("has_date" IN (0, 1))'));
  static const VerificationMeta _hasOrderNumberMeta =
      const VerificationMeta('hasOrderNumber');
  @override
  late final GeneratedColumn<bool> hasOrderNumber = GeneratedColumn<bool>(
      'has_order_number', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("has_order_number" IN (0, 1))'));
  static const VerificationMeta _holidayMeta =
      const VerificationMeta('holiday');
  @override
  late final GeneratedColumn<bool> holiday = GeneratedColumn<bool>(
      'holiday', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("holiday" IN (0, 1))'));
  static const VerificationMeta _printedWindowDaysMeta =
      const VerificationMeta('printedWindowDays');
  @override
  late final GeneratedColumn<int> printedWindowDays = GeneratedColumn<int>(
      'printed_window_days', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _printedWarrantyAmountMeta =
      const VerificationMeta('printedWarrantyAmount');
  @override
  late final GeneratedColumn<int> printedWarrantyAmount = GeneratedColumn<int>(
      'printed_warranty_amount', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _printedWarrantyUnitMeta =
      const VerificationMeta('printedWarrantyUnit');
  @override
  late final GeneratedColumn<String> printedWarrantyUnit =
      GeneratedColumn<String>('printed_warranty_unit', aliasedName, true,
          type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _suggestedWindowDaysMeta =
      const VerificationMeta('suggestedWindowDays');
  @override
  late final GeneratedColumn<int> suggestedWindowDays = GeneratedColumn<int>(
      'suggested_window_days', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _suggestedWindowSourceMeta =
      const VerificationMeta('suggestedWindowSource');
  @override
  late final GeneratedColumn<String> suggestedWindowSource =
      GeneratedColumn<String>('suggested_window_source', aliasedName, false,
          type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _savedWindowDaysMeta =
      const VerificationMeta('savedWindowDays');
  @override
  late final GeneratedColumn<int> savedWindowDays = GeneratedColumn<int>(
      'saved_window_days', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _savedWarrantyAmountMeta =
      const VerificationMeta('savedWarrantyAmount');
  @override
  late final GeneratedColumn<int> savedWarrantyAmount = GeneratedColumn<int>(
      'saved_warranty_amount', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _savedWarrantyUnitMeta =
      const VerificationMeta('savedWarrantyUnit');
  @override
  late final GeneratedColumn<String> savedWarrantyUnit =
      GeneratedColumn<String>('saved_warranty_unit', aliasedName, true,
          type: DriftSqlType.string, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        observedAt,
        store,
        parserVersion,
        itemCount,
        itemsWithPrice,
        itemsWithReturnBy,
        itemsWithWarranty,
        sellerCount,
        hasDate,
        hasOrderNumber,
        holiday,
        printedWindowDays,
        printedWarrantyAmount,
        printedWarrantyUnit,
        suggestedWindowDays,
        suggestedWindowSource,
        savedWindowDays,
        savedWarrantyAmount,
        savedWarrantyUnit
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'receipt_findings';
  @override
  VerificationContext validateIntegrity(Insertable<ReceiptFindingRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('observed_at')) {
      context.handle(
          _observedAtMeta,
          observedAt.isAcceptableOrUnknown(
              data['observed_at']!, _observedAtMeta));
    } else if (isInserting) {
      context.missing(_observedAtMeta);
    }
    if (data.containsKey('store')) {
      context.handle(
          _storeMeta, store.isAcceptableOrUnknown(data['store']!, _storeMeta));
    }
    if (data.containsKey('parser_version')) {
      context.handle(
          _parserVersionMeta,
          parserVersion.isAcceptableOrUnknown(
              data['parser_version']!, _parserVersionMeta));
    } else if (isInserting) {
      context.missing(_parserVersionMeta);
    }
    if (data.containsKey('item_count')) {
      context.handle(_itemCountMeta,
          itemCount.isAcceptableOrUnknown(data['item_count']!, _itemCountMeta));
    } else if (isInserting) {
      context.missing(_itemCountMeta);
    }
    if (data.containsKey('items_with_price')) {
      context.handle(
          _itemsWithPriceMeta,
          itemsWithPrice.isAcceptableOrUnknown(
              data['items_with_price']!, _itemsWithPriceMeta));
    } else if (isInserting) {
      context.missing(_itemsWithPriceMeta);
    }
    if (data.containsKey('items_with_return_by')) {
      context.handle(
          _itemsWithReturnByMeta,
          itemsWithReturnBy.isAcceptableOrUnknown(
              data['items_with_return_by']!, _itemsWithReturnByMeta));
    } else if (isInserting) {
      context.missing(_itemsWithReturnByMeta);
    }
    if (data.containsKey('items_with_warranty')) {
      context.handle(
          _itemsWithWarrantyMeta,
          itemsWithWarranty.isAcceptableOrUnknown(
              data['items_with_warranty']!, _itemsWithWarrantyMeta));
    } else if (isInserting) {
      context.missing(_itemsWithWarrantyMeta);
    }
    if (data.containsKey('seller_count')) {
      context.handle(
          _sellerCountMeta,
          sellerCount.isAcceptableOrUnknown(
              data['seller_count']!, _sellerCountMeta));
    } else if (isInserting) {
      context.missing(_sellerCountMeta);
    }
    if (data.containsKey('has_date')) {
      context.handle(_hasDateMeta,
          hasDate.isAcceptableOrUnknown(data['has_date']!, _hasDateMeta));
    } else if (isInserting) {
      context.missing(_hasDateMeta);
    }
    if (data.containsKey('has_order_number')) {
      context.handle(
          _hasOrderNumberMeta,
          hasOrderNumber.isAcceptableOrUnknown(
              data['has_order_number']!, _hasOrderNumberMeta));
    } else if (isInserting) {
      context.missing(_hasOrderNumberMeta);
    }
    if (data.containsKey('holiday')) {
      context.handle(_holidayMeta,
          holiday.isAcceptableOrUnknown(data['holiday']!, _holidayMeta));
    } else if (isInserting) {
      context.missing(_holidayMeta);
    }
    if (data.containsKey('printed_window_days')) {
      context.handle(
          _printedWindowDaysMeta,
          printedWindowDays.isAcceptableOrUnknown(
              data['printed_window_days']!, _printedWindowDaysMeta));
    }
    if (data.containsKey('printed_warranty_amount')) {
      context.handle(
          _printedWarrantyAmountMeta,
          printedWarrantyAmount.isAcceptableOrUnknown(
              data['printed_warranty_amount']!, _printedWarrantyAmountMeta));
    }
    if (data.containsKey('printed_warranty_unit')) {
      context.handle(
          _printedWarrantyUnitMeta,
          printedWarrantyUnit.isAcceptableOrUnknown(
              data['printed_warranty_unit']!, _printedWarrantyUnitMeta));
    }
    if (data.containsKey('suggested_window_days')) {
      context.handle(
          _suggestedWindowDaysMeta,
          suggestedWindowDays.isAcceptableOrUnknown(
              data['suggested_window_days']!, _suggestedWindowDaysMeta));
    }
    if (data.containsKey('suggested_window_source')) {
      context.handle(
          _suggestedWindowSourceMeta,
          suggestedWindowSource.isAcceptableOrUnknown(
              data['suggested_window_source']!, _suggestedWindowSourceMeta));
    } else if (isInserting) {
      context.missing(_suggestedWindowSourceMeta);
    }
    if (data.containsKey('saved_window_days')) {
      context.handle(
          _savedWindowDaysMeta,
          savedWindowDays.isAcceptableOrUnknown(
              data['saved_window_days']!, _savedWindowDaysMeta));
    }
    if (data.containsKey('saved_warranty_amount')) {
      context.handle(
          _savedWarrantyAmountMeta,
          savedWarrantyAmount.isAcceptableOrUnknown(
              data['saved_warranty_amount']!, _savedWarrantyAmountMeta));
    }
    if (data.containsKey('saved_warranty_unit')) {
      context.handle(
          _savedWarrantyUnitMeta,
          savedWarrantyUnit.isAcceptableOrUnknown(
              data['saved_warranty_unit']!, _savedWarrantyUnitMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ReceiptFindingRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ReceiptFindingRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      observedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}observed_at'])!,
      store: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}store'])!,
      parserVersion: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}parser_version'])!,
      itemCount: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}item_count'])!,
      itemsWithPrice: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}items_with_price'])!,
      itemsWithReturnBy: attachedDatabase.typeMapping.read(
          DriftSqlType.int, data['${effectivePrefix}items_with_return_by'])!,
      itemsWithWarranty: attachedDatabase.typeMapping.read(
          DriftSqlType.int, data['${effectivePrefix}items_with_warranty'])!,
      sellerCount: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}seller_count'])!,
      hasDate: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}has_date'])!,
      hasOrderNumber: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}has_order_number'])!,
      holiday: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}holiday'])!,
      printedWindowDays: attachedDatabase.typeMapping.read(
          DriftSqlType.int, data['${effectivePrefix}printed_window_days']),
      printedWarrantyAmount: attachedDatabase.typeMapping.read(
          DriftSqlType.int, data['${effectivePrefix}printed_warranty_amount']),
      printedWarrantyUnit: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}printed_warranty_unit']),
      suggestedWindowDays: attachedDatabase.typeMapping.read(
          DriftSqlType.int, data['${effectivePrefix}suggested_window_days']),
      suggestedWindowSource: attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}suggested_window_source'])!,
      savedWindowDays: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}saved_window_days']),
      savedWarrantyAmount: attachedDatabase.typeMapping.read(
          DriftSqlType.int, data['${effectivePrefix}saved_warranty_amount']),
      savedWarrantyUnit: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}saved_warranty_unit']),
    );
  }

  @override
  $ReceiptFindingsTable createAlias(String alias) {
    return $ReceiptFindingsTable(attachedDatabase, alias);
  }
}

class ReceiptFindingRow extends DataClass
    implements Insertable<ReceiptFindingRow> {
  final int id;
  final DateTime observedAt;

  /// The store as saved, or empty when none was given.
  final String store;
  final int parserVersion;
  final int itemCount;
  final int itemsWithPrice;
  final int itemsWithReturnBy;
  final int itemsWithWarranty;
  final int sellerCount;
  final bool hasDate;
  final bool hasOrderNumber;

  /// Whether any item's printed return date was a holiday extension.
  final bool holiday;

  /// A window or warranty printed for the whole receipt.
  final int? printedWindowDays;
  final int? printedWarrantyAmount;
  final String? printedWarrantyUnit;

  /// What the app suggested for the receipt's window, and from where
  /// (`ValueSource.name`).
  final int? suggestedWindowDays;
  final String suggestedWindowSource;

  /// What the user kept for items with no printed date of their own.
  final int? savedWindowDays;
  final int? savedWarrantyAmount;
  final String? savedWarrantyUnit;
  const ReceiptFindingRow(
      {required this.id,
      required this.observedAt,
      required this.store,
      required this.parserVersion,
      required this.itemCount,
      required this.itemsWithPrice,
      required this.itemsWithReturnBy,
      required this.itemsWithWarranty,
      required this.sellerCount,
      required this.hasDate,
      required this.hasOrderNumber,
      required this.holiday,
      this.printedWindowDays,
      this.printedWarrantyAmount,
      this.printedWarrantyUnit,
      this.suggestedWindowDays,
      required this.suggestedWindowSource,
      this.savedWindowDays,
      this.savedWarrantyAmount,
      this.savedWarrantyUnit});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['observed_at'] = Variable<DateTime>(observedAt);
    map['store'] = Variable<String>(store);
    map['parser_version'] = Variable<int>(parserVersion);
    map['item_count'] = Variable<int>(itemCount);
    map['items_with_price'] = Variable<int>(itemsWithPrice);
    map['items_with_return_by'] = Variable<int>(itemsWithReturnBy);
    map['items_with_warranty'] = Variable<int>(itemsWithWarranty);
    map['seller_count'] = Variable<int>(sellerCount);
    map['has_date'] = Variable<bool>(hasDate);
    map['has_order_number'] = Variable<bool>(hasOrderNumber);
    map['holiday'] = Variable<bool>(holiday);
    if (!nullToAbsent || printedWindowDays != null) {
      map['printed_window_days'] = Variable<int>(printedWindowDays);
    }
    if (!nullToAbsent || printedWarrantyAmount != null) {
      map['printed_warranty_amount'] = Variable<int>(printedWarrantyAmount);
    }
    if (!nullToAbsent || printedWarrantyUnit != null) {
      map['printed_warranty_unit'] = Variable<String>(printedWarrantyUnit);
    }
    if (!nullToAbsent || suggestedWindowDays != null) {
      map['suggested_window_days'] = Variable<int>(suggestedWindowDays);
    }
    map['suggested_window_source'] = Variable<String>(suggestedWindowSource);
    if (!nullToAbsent || savedWindowDays != null) {
      map['saved_window_days'] = Variable<int>(savedWindowDays);
    }
    if (!nullToAbsent || savedWarrantyAmount != null) {
      map['saved_warranty_amount'] = Variable<int>(savedWarrantyAmount);
    }
    if (!nullToAbsent || savedWarrantyUnit != null) {
      map['saved_warranty_unit'] = Variable<String>(savedWarrantyUnit);
    }
    return map;
  }

  ReceiptFindingsCompanion toCompanion(bool nullToAbsent) {
    return ReceiptFindingsCompanion(
      id: Value(id),
      observedAt: Value(observedAt),
      store: Value(store),
      parserVersion: Value(parserVersion),
      itemCount: Value(itemCount),
      itemsWithPrice: Value(itemsWithPrice),
      itemsWithReturnBy: Value(itemsWithReturnBy),
      itemsWithWarranty: Value(itemsWithWarranty),
      sellerCount: Value(sellerCount),
      hasDate: Value(hasDate),
      hasOrderNumber: Value(hasOrderNumber),
      holiday: Value(holiday),
      printedWindowDays: printedWindowDays == null && nullToAbsent
          ? const Value.absent()
          : Value(printedWindowDays),
      printedWarrantyAmount: printedWarrantyAmount == null && nullToAbsent
          ? const Value.absent()
          : Value(printedWarrantyAmount),
      printedWarrantyUnit: printedWarrantyUnit == null && nullToAbsent
          ? const Value.absent()
          : Value(printedWarrantyUnit),
      suggestedWindowDays: suggestedWindowDays == null && nullToAbsent
          ? const Value.absent()
          : Value(suggestedWindowDays),
      suggestedWindowSource: Value(suggestedWindowSource),
      savedWindowDays: savedWindowDays == null && nullToAbsent
          ? const Value.absent()
          : Value(savedWindowDays),
      savedWarrantyAmount: savedWarrantyAmount == null && nullToAbsent
          ? const Value.absent()
          : Value(savedWarrantyAmount),
      savedWarrantyUnit: savedWarrantyUnit == null && nullToAbsent
          ? const Value.absent()
          : Value(savedWarrantyUnit),
    );
  }

  factory ReceiptFindingRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ReceiptFindingRow(
      id: serializer.fromJson<int>(json['id']),
      observedAt: serializer.fromJson<DateTime>(json['observedAt']),
      store: serializer.fromJson<String>(json['store']),
      parserVersion: serializer.fromJson<int>(json['parserVersion']),
      itemCount: serializer.fromJson<int>(json['itemCount']),
      itemsWithPrice: serializer.fromJson<int>(json['itemsWithPrice']),
      itemsWithReturnBy: serializer.fromJson<int>(json['itemsWithReturnBy']),
      itemsWithWarranty: serializer.fromJson<int>(json['itemsWithWarranty']),
      sellerCount: serializer.fromJson<int>(json['sellerCount']),
      hasDate: serializer.fromJson<bool>(json['hasDate']),
      hasOrderNumber: serializer.fromJson<bool>(json['hasOrderNumber']),
      holiday: serializer.fromJson<bool>(json['holiday']),
      printedWindowDays: serializer.fromJson<int?>(json['printedWindowDays']),
      printedWarrantyAmount:
          serializer.fromJson<int?>(json['printedWarrantyAmount']),
      printedWarrantyUnit:
          serializer.fromJson<String?>(json['printedWarrantyUnit']),
      suggestedWindowDays:
          serializer.fromJson<int?>(json['suggestedWindowDays']),
      suggestedWindowSource:
          serializer.fromJson<String>(json['suggestedWindowSource']),
      savedWindowDays: serializer.fromJson<int?>(json['savedWindowDays']),
      savedWarrantyAmount:
          serializer.fromJson<int?>(json['savedWarrantyAmount']),
      savedWarrantyUnit:
          serializer.fromJson<String?>(json['savedWarrantyUnit']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'observedAt': serializer.toJson<DateTime>(observedAt),
      'store': serializer.toJson<String>(store),
      'parserVersion': serializer.toJson<int>(parserVersion),
      'itemCount': serializer.toJson<int>(itemCount),
      'itemsWithPrice': serializer.toJson<int>(itemsWithPrice),
      'itemsWithReturnBy': serializer.toJson<int>(itemsWithReturnBy),
      'itemsWithWarranty': serializer.toJson<int>(itemsWithWarranty),
      'sellerCount': serializer.toJson<int>(sellerCount),
      'hasDate': serializer.toJson<bool>(hasDate),
      'hasOrderNumber': serializer.toJson<bool>(hasOrderNumber),
      'holiday': serializer.toJson<bool>(holiday),
      'printedWindowDays': serializer.toJson<int?>(printedWindowDays),
      'printedWarrantyAmount': serializer.toJson<int?>(printedWarrantyAmount),
      'printedWarrantyUnit': serializer.toJson<String?>(printedWarrantyUnit),
      'suggestedWindowDays': serializer.toJson<int?>(suggestedWindowDays),
      'suggestedWindowSource': serializer.toJson<String>(suggestedWindowSource),
      'savedWindowDays': serializer.toJson<int?>(savedWindowDays),
      'savedWarrantyAmount': serializer.toJson<int?>(savedWarrantyAmount),
      'savedWarrantyUnit': serializer.toJson<String?>(savedWarrantyUnit),
    };
  }

  ReceiptFindingRow copyWith(
          {int? id,
          DateTime? observedAt,
          String? store,
          int? parserVersion,
          int? itemCount,
          int? itemsWithPrice,
          int? itemsWithReturnBy,
          int? itemsWithWarranty,
          int? sellerCount,
          bool? hasDate,
          bool? hasOrderNumber,
          bool? holiday,
          Value<int?> printedWindowDays = const Value.absent(),
          Value<int?> printedWarrantyAmount = const Value.absent(),
          Value<String?> printedWarrantyUnit = const Value.absent(),
          Value<int?> suggestedWindowDays = const Value.absent(),
          String? suggestedWindowSource,
          Value<int?> savedWindowDays = const Value.absent(),
          Value<int?> savedWarrantyAmount = const Value.absent(),
          Value<String?> savedWarrantyUnit = const Value.absent()}) =>
      ReceiptFindingRow(
        id: id ?? this.id,
        observedAt: observedAt ?? this.observedAt,
        store: store ?? this.store,
        parserVersion: parserVersion ?? this.parserVersion,
        itemCount: itemCount ?? this.itemCount,
        itemsWithPrice: itemsWithPrice ?? this.itemsWithPrice,
        itemsWithReturnBy: itemsWithReturnBy ?? this.itemsWithReturnBy,
        itemsWithWarranty: itemsWithWarranty ?? this.itemsWithWarranty,
        sellerCount: sellerCount ?? this.sellerCount,
        hasDate: hasDate ?? this.hasDate,
        hasOrderNumber: hasOrderNumber ?? this.hasOrderNumber,
        holiday: holiday ?? this.holiday,
        printedWindowDays: printedWindowDays.present
            ? printedWindowDays.value
            : this.printedWindowDays,
        printedWarrantyAmount: printedWarrantyAmount.present
            ? printedWarrantyAmount.value
            : this.printedWarrantyAmount,
        printedWarrantyUnit: printedWarrantyUnit.present
            ? printedWarrantyUnit.value
            : this.printedWarrantyUnit,
        suggestedWindowDays: suggestedWindowDays.present
            ? suggestedWindowDays.value
            : this.suggestedWindowDays,
        suggestedWindowSource:
            suggestedWindowSource ?? this.suggestedWindowSource,
        savedWindowDays: savedWindowDays.present
            ? savedWindowDays.value
            : this.savedWindowDays,
        savedWarrantyAmount: savedWarrantyAmount.present
            ? savedWarrantyAmount.value
            : this.savedWarrantyAmount,
        savedWarrantyUnit: savedWarrantyUnit.present
            ? savedWarrantyUnit.value
            : this.savedWarrantyUnit,
      );
  ReceiptFindingRow copyWithCompanion(ReceiptFindingsCompanion data) {
    return ReceiptFindingRow(
      id: data.id.present ? data.id.value : this.id,
      observedAt:
          data.observedAt.present ? data.observedAt.value : this.observedAt,
      store: data.store.present ? data.store.value : this.store,
      parserVersion: data.parserVersion.present
          ? data.parserVersion.value
          : this.parserVersion,
      itemCount: data.itemCount.present ? data.itemCount.value : this.itemCount,
      itemsWithPrice: data.itemsWithPrice.present
          ? data.itemsWithPrice.value
          : this.itemsWithPrice,
      itemsWithReturnBy: data.itemsWithReturnBy.present
          ? data.itemsWithReturnBy.value
          : this.itemsWithReturnBy,
      itemsWithWarranty: data.itemsWithWarranty.present
          ? data.itemsWithWarranty.value
          : this.itemsWithWarranty,
      sellerCount:
          data.sellerCount.present ? data.sellerCount.value : this.sellerCount,
      hasDate: data.hasDate.present ? data.hasDate.value : this.hasDate,
      hasOrderNumber: data.hasOrderNumber.present
          ? data.hasOrderNumber.value
          : this.hasOrderNumber,
      holiday: data.holiday.present ? data.holiday.value : this.holiday,
      printedWindowDays: data.printedWindowDays.present
          ? data.printedWindowDays.value
          : this.printedWindowDays,
      printedWarrantyAmount: data.printedWarrantyAmount.present
          ? data.printedWarrantyAmount.value
          : this.printedWarrantyAmount,
      printedWarrantyUnit: data.printedWarrantyUnit.present
          ? data.printedWarrantyUnit.value
          : this.printedWarrantyUnit,
      suggestedWindowDays: data.suggestedWindowDays.present
          ? data.suggestedWindowDays.value
          : this.suggestedWindowDays,
      suggestedWindowSource: data.suggestedWindowSource.present
          ? data.suggestedWindowSource.value
          : this.suggestedWindowSource,
      savedWindowDays: data.savedWindowDays.present
          ? data.savedWindowDays.value
          : this.savedWindowDays,
      savedWarrantyAmount: data.savedWarrantyAmount.present
          ? data.savedWarrantyAmount.value
          : this.savedWarrantyAmount,
      savedWarrantyUnit: data.savedWarrantyUnit.present
          ? data.savedWarrantyUnit.value
          : this.savedWarrantyUnit,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ReceiptFindingRow(')
          ..write('id: $id, ')
          ..write('observedAt: $observedAt, ')
          ..write('store: $store, ')
          ..write('parserVersion: $parserVersion, ')
          ..write('itemCount: $itemCount, ')
          ..write('itemsWithPrice: $itemsWithPrice, ')
          ..write('itemsWithReturnBy: $itemsWithReturnBy, ')
          ..write('itemsWithWarranty: $itemsWithWarranty, ')
          ..write('sellerCount: $sellerCount, ')
          ..write('hasDate: $hasDate, ')
          ..write('hasOrderNumber: $hasOrderNumber, ')
          ..write('holiday: $holiday, ')
          ..write('printedWindowDays: $printedWindowDays, ')
          ..write('printedWarrantyAmount: $printedWarrantyAmount, ')
          ..write('printedWarrantyUnit: $printedWarrantyUnit, ')
          ..write('suggestedWindowDays: $suggestedWindowDays, ')
          ..write('suggestedWindowSource: $suggestedWindowSource, ')
          ..write('savedWindowDays: $savedWindowDays, ')
          ..write('savedWarrantyAmount: $savedWarrantyAmount, ')
          ..write('savedWarrantyUnit: $savedWarrantyUnit')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      observedAt,
      store,
      parserVersion,
      itemCount,
      itemsWithPrice,
      itemsWithReturnBy,
      itemsWithWarranty,
      sellerCount,
      hasDate,
      hasOrderNumber,
      holiday,
      printedWindowDays,
      printedWarrantyAmount,
      printedWarrantyUnit,
      suggestedWindowDays,
      suggestedWindowSource,
      savedWindowDays,
      savedWarrantyAmount,
      savedWarrantyUnit);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ReceiptFindingRow &&
          other.id == this.id &&
          other.observedAt == this.observedAt &&
          other.store == this.store &&
          other.parserVersion == this.parserVersion &&
          other.itemCount == this.itemCount &&
          other.itemsWithPrice == this.itemsWithPrice &&
          other.itemsWithReturnBy == this.itemsWithReturnBy &&
          other.itemsWithWarranty == this.itemsWithWarranty &&
          other.sellerCount == this.sellerCount &&
          other.hasDate == this.hasDate &&
          other.hasOrderNumber == this.hasOrderNumber &&
          other.holiday == this.holiday &&
          other.printedWindowDays == this.printedWindowDays &&
          other.printedWarrantyAmount == this.printedWarrantyAmount &&
          other.printedWarrantyUnit == this.printedWarrantyUnit &&
          other.suggestedWindowDays == this.suggestedWindowDays &&
          other.suggestedWindowSource == this.suggestedWindowSource &&
          other.savedWindowDays == this.savedWindowDays &&
          other.savedWarrantyAmount == this.savedWarrantyAmount &&
          other.savedWarrantyUnit == this.savedWarrantyUnit);
}

class ReceiptFindingsCompanion extends UpdateCompanion<ReceiptFindingRow> {
  final Value<int> id;
  final Value<DateTime> observedAt;
  final Value<String> store;
  final Value<int> parserVersion;
  final Value<int> itemCount;
  final Value<int> itemsWithPrice;
  final Value<int> itemsWithReturnBy;
  final Value<int> itemsWithWarranty;
  final Value<int> sellerCount;
  final Value<bool> hasDate;
  final Value<bool> hasOrderNumber;
  final Value<bool> holiday;
  final Value<int?> printedWindowDays;
  final Value<int?> printedWarrantyAmount;
  final Value<String?> printedWarrantyUnit;
  final Value<int?> suggestedWindowDays;
  final Value<String> suggestedWindowSource;
  final Value<int?> savedWindowDays;
  final Value<int?> savedWarrantyAmount;
  final Value<String?> savedWarrantyUnit;
  const ReceiptFindingsCompanion({
    this.id = const Value.absent(),
    this.observedAt = const Value.absent(),
    this.store = const Value.absent(),
    this.parserVersion = const Value.absent(),
    this.itemCount = const Value.absent(),
    this.itemsWithPrice = const Value.absent(),
    this.itemsWithReturnBy = const Value.absent(),
    this.itemsWithWarranty = const Value.absent(),
    this.sellerCount = const Value.absent(),
    this.hasDate = const Value.absent(),
    this.hasOrderNumber = const Value.absent(),
    this.holiday = const Value.absent(),
    this.printedWindowDays = const Value.absent(),
    this.printedWarrantyAmount = const Value.absent(),
    this.printedWarrantyUnit = const Value.absent(),
    this.suggestedWindowDays = const Value.absent(),
    this.suggestedWindowSource = const Value.absent(),
    this.savedWindowDays = const Value.absent(),
    this.savedWarrantyAmount = const Value.absent(),
    this.savedWarrantyUnit = const Value.absent(),
  });
  ReceiptFindingsCompanion.insert({
    this.id = const Value.absent(),
    required DateTime observedAt,
    this.store = const Value.absent(),
    required int parserVersion,
    required int itemCount,
    required int itemsWithPrice,
    required int itemsWithReturnBy,
    required int itemsWithWarranty,
    required int sellerCount,
    required bool hasDate,
    required bool hasOrderNumber,
    required bool holiday,
    this.printedWindowDays = const Value.absent(),
    this.printedWarrantyAmount = const Value.absent(),
    this.printedWarrantyUnit = const Value.absent(),
    this.suggestedWindowDays = const Value.absent(),
    required String suggestedWindowSource,
    this.savedWindowDays = const Value.absent(),
    this.savedWarrantyAmount = const Value.absent(),
    this.savedWarrantyUnit = const Value.absent(),
  })  : observedAt = Value(observedAt),
        parserVersion = Value(parserVersion),
        itemCount = Value(itemCount),
        itemsWithPrice = Value(itemsWithPrice),
        itemsWithReturnBy = Value(itemsWithReturnBy),
        itemsWithWarranty = Value(itemsWithWarranty),
        sellerCount = Value(sellerCount),
        hasDate = Value(hasDate),
        hasOrderNumber = Value(hasOrderNumber),
        holiday = Value(holiday),
        suggestedWindowSource = Value(suggestedWindowSource);
  static Insertable<ReceiptFindingRow> custom({
    Expression<int>? id,
    Expression<DateTime>? observedAt,
    Expression<String>? store,
    Expression<int>? parserVersion,
    Expression<int>? itemCount,
    Expression<int>? itemsWithPrice,
    Expression<int>? itemsWithReturnBy,
    Expression<int>? itemsWithWarranty,
    Expression<int>? sellerCount,
    Expression<bool>? hasDate,
    Expression<bool>? hasOrderNumber,
    Expression<bool>? holiday,
    Expression<int>? printedWindowDays,
    Expression<int>? printedWarrantyAmount,
    Expression<String>? printedWarrantyUnit,
    Expression<int>? suggestedWindowDays,
    Expression<String>? suggestedWindowSource,
    Expression<int>? savedWindowDays,
    Expression<int>? savedWarrantyAmount,
    Expression<String>? savedWarrantyUnit,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (observedAt != null) 'observed_at': observedAt,
      if (store != null) 'store': store,
      if (parserVersion != null) 'parser_version': parserVersion,
      if (itemCount != null) 'item_count': itemCount,
      if (itemsWithPrice != null) 'items_with_price': itemsWithPrice,
      if (itemsWithReturnBy != null) 'items_with_return_by': itemsWithReturnBy,
      if (itemsWithWarranty != null) 'items_with_warranty': itemsWithWarranty,
      if (sellerCount != null) 'seller_count': sellerCount,
      if (hasDate != null) 'has_date': hasDate,
      if (hasOrderNumber != null) 'has_order_number': hasOrderNumber,
      if (holiday != null) 'holiday': holiday,
      if (printedWindowDays != null) 'printed_window_days': printedWindowDays,
      if (printedWarrantyAmount != null)
        'printed_warranty_amount': printedWarrantyAmount,
      if (printedWarrantyUnit != null)
        'printed_warranty_unit': printedWarrantyUnit,
      if (suggestedWindowDays != null)
        'suggested_window_days': suggestedWindowDays,
      if (suggestedWindowSource != null)
        'suggested_window_source': suggestedWindowSource,
      if (savedWindowDays != null) 'saved_window_days': savedWindowDays,
      if (savedWarrantyAmount != null)
        'saved_warranty_amount': savedWarrantyAmount,
      if (savedWarrantyUnit != null) 'saved_warranty_unit': savedWarrantyUnit,
    });
  }

  ReceiptFindingsCompanion copyWith(
      {Value<int>? id,
      Value<DateTime>? observedAt,
      Value<String>? store,
      Value<int>? parserVersion,
      Value<int>? itemCount,
      Value<int>? itemsWithPrice,
      Value<int>? itemsWithReturnBy,
      Value<int>? itemsWithWarranty,
      Value<int>? sellerCount,
      Value<bool>? hasDate,
      Value<bool>? hasOrderNumber,
      Value<bool>? holiday,
      Value<int?>? printedWindowDays,
      Value<int?>? printedWarrantyAmount,
      Value<String?>? printedWarrantyUnit,
      Value<int?>? suggestedWindowDays,
      Value<String>? suggestedWindowSource,
      Value<int?>? savedWindowDays,
      Value<int?>? savedWarrantyAmount,
      Value<String?>? savedWarrantyUnit}) {
    return ReceiptFindingsCompanion(
      id: id ?? this.id,
      observedAt: observedAt ?? this.observedAt,
      store: store ?? this.store,
      parserVersion: parserVersion ?? this.parserVersion,
      itemCount: itemCount ?? this.itemCount,
      itemsWithPrice: itemsWithPrice ?? this.itemsWithPrice,
      itemsWithReturnBy: itemsWithReturnBy ?? this.itemsWithReturnBy,
      itemsWithWarranty: itemsWithWarranty ?? this.itemsWithWarranty,
      sellerCount: sellerCount ?? this.sellerCount,
      hasDate: hasDate ?? this.hasDate,
      hasOrderNumber: hasOrderNumber ?? this.hasOrderNumber,
      holiday: holiday ?? this.holiday,
      printedWindowDays: printedWindowDays ?? this.printedWindowDays,
      printedWarrantyAmount:
          printedWarrantyAmount ?? this.printedWarrantyAmount,
      printedWarrantyUnit: printedWarrantyUnit ?? this.printedWarrantyUnit,
      suggestedWindowDays: suggestedWindowDays ?? this.suggestedWindowDays,
      suggestedWindowSource:
          suggestedWindowSource ?? this.suggestedWindowSource,
      savedWindowDays: savedWindowDays ?? this.savedWindowDays,
      savedWarrantyAmount: savedWarrantyAmount ?? this.savedWarrantyAmount,
      savedWarrantyUnit: savedWarrantyUnit ?? this.savedWarrantyUnit,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (observedAt.present) {
      map['observed_at'] = Variable<DateTime>(observedAt.value);
    }
    if (store.present) {
      map['store'] = Variable<String>(store.value);
    }
    if (parserVersion.present) {
      map['parser_version'] = Variable<int>(parserVersion.value);
    }
    if (itemCount.present) {
      map['item_count'] = Variable<int>(itemCount.value);
    }
    if (itemsWithPrice.present) {
      map['items_with_price'] = Variable<int>(itemsWithPrice.value);
    }
    if (itemsWithReturnBy.present) {
      map['items_with_return_by'] = Variable<int>(itemsWithReturnBy.value);
    }
    if (itemsWithWarranty.present) {
      map['items_with_warranty'] = Variable<int>(itemsWithWarranty.value);
    }
    if (sellerCount.present) {
      map['seller_count'] = Variable<int>(sellerCount.value);
    }
    if (hasDate.present) {
      map['has_date'] = Variable<bool>(hasDate.value);
    }
    if (hasOrderNumber.present) {
      map['has_order_number'] = Variable<bool>(hasOrderNumber.value);
    }
    if (holiday.present) {
      map['holiday'] = Variable<bool>(holiday.value);
    }
    if (printedWindowDays.present) {
      map['printed_window_days'] = Variable<int>(printedWindowDays.value);
    }
    if (printedWarrantyAmount.present) {
      map['printed_warranty_amount'] =
          Variable<int>(printedWarrantyAmount.value);
    }
    if (printedWarrantyUnit.present) {
      map['printed_warranty_unit'] =
          Variable<String>(printedWarrantyUnit.value);
    }
    if (suggestedWindowDays.present) {
      map['suggested_window_days'] = Variable<int>(suggestedWindowDays.value);
    }
    if (suggestedWindowSource.present) {
      map['suggested_window_source'] =
          Variable<String>(suggestedWindowSource.value);
    }
    if (savedWindowDays.present) {
      map['saved_window_days'] = Variable<int>(savedWindowDays.value);
    }
    if (savedWarrantyAmount.present) {
      map['saved_warranty_amount'] = Variable<int>(savedWarrantyAmount.value);
    }
    if (savedWarrantyUnit.present) {
      map['saved_warranty_unit'] = Variable<String>(savedWarrantyUnit.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReceiptFindingsCompanion(')
          ..write('id: $id, ')
          ..write('observedAt: $observedAt, ')
          ..write('store: $store, ')
          ..write('parserVersion: $parserVersion, ')
          ..write('itemCount: $itemCount, ')
          ..write('itemsWithPrice: $itemsWithPrice, ')
          ..write('itemsWithReturnBy: $itemsWithReturnBy, ')
          ..write('itemsWithWarranty: $itemsWithWarranty, ')
          ..write('sellerCount: $sellerCount, ')
          ..write('hasDate: $hasDate, ')
          ..write('hasOrderNumber: $hasOrderNumber, ')
          ..write('holiday: $holiday, ')
          ..write('printedWindowDays: $printedWindowDays, ')
          ..write('printedWarrantyAmount: $printedWarrantyAmount, ')
          ..write('printedWarrantyUnit: $printedWarrantyUnit, ')
          ..write('suggestedWindowDays: $suggestedWindowDays, ')
          ..write('suggestedWindowSource: $suggestedWindowSource, ')
          ..write('savedWindowDays: $savedWindowDays, ')
          ..write('savedWarrantyAmount: $savedWarrantyAmount, ')
          ..write('savedWarrantyUnit: $savedWarrantyUnit')
          ..write(')'))
        .toString();
  }
}

class $SuggestionDismissalsTable extends SuggestionDismissals
    with TableInfo<$SuggestionDismissalsTable, SuggestionDismissalRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SuggestionDismissalsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _storeKeyMeta =
      const VerificationMeta('storeKey');
  @override
  late final GeneratedColumn<String> storeKey = GeneratedColumn<String>(
      'store_key', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _fieldMeta = const VerificationMeta('field');
  @override
  late final GeneratedColumn<String> field = GeneratedColumn<String>(
      'field', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
      'value', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [storeKey, field, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'suggestion_dismissals';
  @override
  VerificationContext validateIntegrity(
      Insertable<SuggestionDismissalRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('store_key')) {
      context.handle(_storeKeyMeta,
          storeKey.isAcceptableOrUnknown(data['store_key']!, _storeKeyMeta));
    } else if (isInserting) {
      context.missing(_storeKeyMeta);
    }
    if (data.containsKey('field')) {
      context.handle(
          _fieldMeta, field.isAcceptableOrUnknown(data['field']!, _fieldMeta));
    } else if (isInserting) {
      context.missing(_fieldMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
          _valueMeta, value.isAcceptableOrUnknown(data['value']!, _valueMeta));
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {storeKey, field, value};
  @override
  SuggestionDismissalRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SuggestionDismissalRow(
      storeKey: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}store_key'])!,
      field: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}field'])!,
      value: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}value'])!,
    );
  }

  @override
  $SuggestionDismissalsTable createAlias(String alias) {
    return $SuggestionDismissalsTable(attachedDatabase, alias);
  }
}

class SuggestionDismissalRow extends DataClass
    implements Insertable<SuggestionDismissalRow> {
  final String storeKey;

  /// `window` or `warranty`.
  final String field;

  /// The suggested value as stored: days ("30"), or amount and unit
  /// ("1 year").
  final String value;
  const SuggestionDismissalRow(
      {required this.storeKey, required this.field, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['store_key'] = Variable<String>(storeKey);
    map['field'] = Variable<String>(field);
    map['value'] = Variable<String>(value);
    return map;
  }

  SuggestionDismissalsCompanion toCompanion(bool nullToAbsent) {
    return SuggestionDismissalsCompanion(
      storeKey: Value(storeKey),
      field: Value(field),
      value: Value(value),
    );
  }

  factory SuggestionDismissalRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SuggestionDismissalRow(
      storeKey: serializer.fromJson<String>(json['storeKey']),
      field: serializer.fromJson<String>(json['field']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'storeKey': serializer.toJson<String>(storeKey),
      'field': serializer.toJson<String>(field),
      'value': serializer.toJson<String>(value),
    };
  }

  SuggestionDismissalRow copyWith(
          {String? storeKey, String? field, String? value}) =>
      SuggestionDismissalRow(
        storeKey: storeKey ?? this.storeKey,
        field: field ?? this.field,
        value: value ?? this.value,
      );
  SuggestionDismissalRow copyWithCompanion(SuggestionDismissalsCompanion data) {
    return SuggestionDismissalRow(
      storeKey: data.storeKey.present ? data.storeKey.value : this.storeKey,
      field: data.field.present ? data.field.value : this.field,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SuggestionDismissalRow(')
          ..write('storeKey: $storeKey, ')
          ..write('field: $field, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(storeKey, field, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SuggestionDismissalRow &&
          other.storeKey == this.storeKey &&
          other.field == this.field &&
          other.value == this.value);
}

class SuggestionDismissalsCompanion
    extends UpdateCompanion<SuggestionDismissalRow> {
  final Value<String> storeKey;
  final Value<String> field;
  final Value<String> value;
  final Value<int> rowid;
  const SuggestionDismissalsCompanion({
    this.storeKey = const Value.absent(),
    this.field = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SuggestionDismissalsCompanion.insert({
    required String storeKey,
    required String field,
    required String value,
    this.rowid = const Value.absent(),
  })  : storeKey = Value(storeKey),
        field = Value(field),
        value = Value(value);
  static Insertable<SuggestionDismissalRow> custom({
    Expression<String>? storeKey,
    Expression<String>? field,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (storeKey != null) 'store_key': storeKey,
      if (field != null) 'field': field,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SuggestionDismissalsCompanion copyWith(
      {Value<String>? storeKey,
      Value<String>? field,
      Value<String>? value,
      Value<int>? rowid}) {
    return SuggestionDismissalsCompanion(
      storeKey: storeKey ?? this.storeKey,
      field: field ?? this.field,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (storeKey.present) {
      map['store_key'] = Variable<String>(storeKey.value);
    }
    if (field.present) {
      map['field'] = Variable<String>(field.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SuggestionDismissalsCompanion(')
          ..write('storeKey: $storeKey, ')
          ..write('field: $field, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $DayPlansTable dayPlans = $DayPlansTable(this);
  late final $TasksTable tasks = $TasksTable(this);
  late final $PlanTemplatesTable planTemplates = $PlanTemplatesTable(this);
  late final $TemplateActiveDaysTable templateActiveDays =
      $TemplateActiveDaysTable(this);
  late final $TemplateTasksTable templateTasks = $TemplateTasksTable(this);
  late final $PreferencesTable preferences = $PreferencesTable(this);
  late final $TodoItemsTable todoItems = $TodoItemsTable(this);
  late final $PurchasesTable purchases = $PurchasesTable(this);
  late final $StorePoliciesTable storePolicies = $StorePoliciesTable(this);
  late final $ReceiptFindingsTable receiptFindings =
      $ReceiptFindingsTable(this);
  late final $SuggestionDismissalsTable suggestionDismissals =
      $SuggestionDismissalsTable(this);
  late final Index idxTasksDayPlanId = Index('idx_tasks_day_plan_id',
      'CREATE INDEX idx_tasks_day_plan_id ON tasks (day_plan_id)');
  late final Index idxDayPlansWeekKey = Index('idx_day_plans_week_key',
      'CREATE INDEX idx_day_plans_week_key ON day_plans (week_key)');
  late final Index idxDayPlansDate = Index('idx_day_plans_date',
      'CREATE UNIQUE INDEX idx_day_plans_date ON day_plans (date)');
  late final Index idxTemplateTasksTemplateId = Index(
      'idx_template_tasks_template_id',
      'CREATE INDEX idx_template_tasks_template_id ON template_tasks (template_id)');
  late final TaskDao taskDao = TaskDao(this as AppDatabase);
  late final DayPlanDao dayPlanDao = DayPlanDao(this as AppDatabase);
  late final TemplateDao templateDao = TemplateDao(this as AppDatabase);
  late final PreferenceDao preferenceDao = PreferenceDao(this as AppDatabase);
  late final TodoItemDao todoItemDao = TodoItemDao(this as AppDatabase);
  late final PurchaseDao purchaseDao = PurchaseDao(this as AppDatabase);
  late final StorePolicyDao storePolicyDao =
      StorePolicyDao(this as AppDatabase);
  late final ReceiptFindingDao receiptFindingDao =
      ReceiptFindingDao(this as AppDatabase);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
        dayPlans,
        tasks,
        planTemplates,
        templateActiveDays,
        templateTasks,
        preferences,
        todoItems,
        purchases,
        storePolicies,
        receiptFindings,
        suggestionDismissals,
        idxTasksDayPlanId,
        idxDayPlansWeekKey,
        idxDayPlansDate,
        idxTemplateTasksTemplateId
      ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules(
        [
          WritePropagation(
            on: TableUpdateQuery.onTableName('day_plans',
                limitUpdateKind: UpdateKind.delete),
            result: [
              TableUpdate('tasks', kind: UpdateKind.delete),
            ],
          ),
          WritePropagation(
            on: TableUpdateQuery.onTableName('plan_templates',
                limitUpdateKind: UpdateKind.delete),
            result: [
              TableUpdate('template_active_days', kind: UpdateKind.delete),
            ],
          ),
          WritePropagation(
            on: TableUpdateQuery.onTableName('plan_templates',
                limitUpdateKind: UpdateKind.delete),
            result: [
              TableUpdate('template_tasks', kind: UpdateKind.delete),
            ],
          ),
        ],
      );
}

typedef $$DayPlansTableCreateCompanionBuilder = DayPlansCompanion Function({
  required String id,
  required DateTime date,
  required String weekKey,
  Value<int> rowid,
});
typedef $$DayPlansTableUpdateCompanionBuilder = DayPlansCompanion Function({
  Value<String> id,
  Value<DateTime> date,
  Value<String> weekKey,
  Value<int> rowid,
});

final class $$DayPlansTableReferences
    extends BaseReferences<_$AppDatabase, $DayPlansTable, DayPlan> {
  $$DayPlansTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$TasksTable, List<Task>> _tasksRefsTable(
          _$AppDatabase db) =>
      MultiTypedResultKey.fromTable(db.tasks,
          aliasName: $_aliasNameGenerator(db.dayPlans.id, db.tasks.dayPlanId));

  $$TasksTableProcessedTableManager get tasksRefs {
    final manager = $$TasksTableTableManager($_db, $_db.tasks)
        .filter((f) => f.dayPlanId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_tasksRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$DayPlansTableFilterComposer
    extends Composer<_$AppDatabase, $DayPlansTable> {
  $$DayPlansTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get date => $composableBuilder(
      column: $table.date, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get weekKey => $composableBuilder(
      column: $table.weekKey, builder: (column) => ColumnFilters(column));

  Expression<bool> tasksRefs(
      Expression<bool> Function($$TasksTableFilterComposer f) f) {
    final $$TasksTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.tasks,
        getReferencedColumn: (t) => t.dayPlanId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TasksTableFilterComposer(
              $db: $db,
              $table: $db.tasks,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$DayPlansTableOrderingComposer
    extends Composer<_$AppDatabase, $DayPlansTable> {
  $$DayPlansTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get date => $composableBuilder(
      column: $table.date, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get weekKey => $composableBuilder(
      column: $table.weekKey, builder: (column) => ColumnOrderings(column));
}

class $$DayPlansTableAnnotationComposer
    extends Composer<_$AppDatabase, $DayPlansTable> {
  $$DayPlansTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<String> get weekKey =>
      $composableBuilder(column: $table.weekKey, builder: (column) => column);

  Expression<T> tasksRefs<T extends Object>(
      Expression<T> Function($$TasksTableAnnotationComposer a) f) {
    final $$TasksTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.tasks,
        getReferencedColumn: (t) => t.dayPlanId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TasksTableAnnotationComposer(
              $db: $db,
              $table: $db.tasks,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$DayPlansTableTableManager extends RootTableManager<
    _$AppDatabase,
    $DayPlansTable,
    DayPlan,
    $$DayPlansTableFilterComposer,
    $$DayPlansTableOrderingComposer,
    $$DayPlansTableAnnotationComposer,
    $$DayPlansTableCreateCompanionBuilder,
    $$DayPlansTableUpdateCompanionBuilder,
    (DayPlan, $$DayPlansTableReferences),
    DayPlan,
    PrefetchHooks Function({bool tasksRefs})> {
  $$DayPlansTableTableManager(_$AppDatabase db, $DayPlansTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DayPlansTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DayPlansTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DayPlansTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<DateTime> date = const Value.absent(),
            Value<String> weekKey = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              DayPlansCompanion(
            id: id,
            date: date,
            weekKey: weekKey,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required DateTime date,
            required String weekKey,
            Value<int> rowid = const Value.absent(),
          }) =>
              DayPlansCompanion.insert(
            id: id,
            date: date,
            weekKey: weekKey,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) =>
                  (e.readTable(table), $$DayPlansTableReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: ({tasksRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (tasksRefs) db.tasks],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (tasksRefs)
                    await $_getPrefetchedData<DayPlan, $DayPlansTable, Task>(
                        currentTable: table,
                        referencedTable:
                            $$DayPlansTableReferences._tasksRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$DayPlansTableReferences(db, table, p0).tasksRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.dayPlanId == item.id),
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$DayPlansTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $DayPlansTable,
    DayPlan,
    $$DayPlansTableFilterComposer,
    $$DayPlansTableOrderingComposer,
    $$DayPlansTableAnnotationComposer,
    $$DayPlansTableCreateCompanionBuilder,
    $$DayPlansTableUpdateCompanionBuilder,
    (DayPlan, $$DayPlansTableReferences),
    DayPlan,
    PrefetchHooks Function({bool tasksRefs})>;
typedef $$TasksTableCreateCompanionBuilder = TasksCompanion Function({
  required String id,
  required String title,
  Value<String> description,
  required String startTime,
  required String endTime,
  required String type,
  Value<String> priority,
  Value<String> energyLevel,
  Value<double> estimatedCost,
  Value<double> actualCost,
  Value<bool> completed,
  required String dayPlanId,
  Value<String> sourceTemplateId,
  Value<bool> reminderEnabled,
  Value<int> reminderLeadMinutes,
  Value<String> reminderStyle,
  Value<String> reminderSound,
  Value<bool> endReminderEnabled,
  Value<int> endReminderLeadMinutes,
  Value<int> rowid,
});
typedef $$TasksTableUpdateCompanionBuilder = TasksCompanion Function({
  Value<String> id,
  Value<String> title,
  Value<String> description,
  Value<String> startTime,
  Value<String> endTime,
  Value<String> type,
  Value<String> priority,
  Value<String> energyLevel,
  Value<double> estimatedCost,
  Value<double> actualCost,
  Value<bool> completed,
  Value<String> dayPlanId,
  Value<String> sourceTemplateId,
  Value<bool> reminderEnabled,
  Value<int> reminderLeadMinutes,
  Value<String> reminderStyle,
  Value<String> reminderSound,
  Value<bool> endReminderEnabled,
  Value<int> endReminderLeadMinutes,
  Value<int> rowid,
});

final class $$TasksTableReferences
    extends BaseReferences<_$AppDatabase, $TasksTable, Task> {
  $$TasksTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $DayPlansTable _dayPlanIdTable(_$AppDatabase db) => db.dayPlans
      .createAlias($_aliasNameGenerator(db.tasks.dayPlanId, db.dayPlans.id));

  $$DayPlansTableProcessedTableManager get dayPlanId {
    final $_column = $_itemColumn<String>('day_plan_id')!;

    final manager = $$DayPlansTableTableManager($_db, $_db.dayPlans)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_dayPlanIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$TasksTableFilterComposer extends Composer<_$AppDatabase, $TasksTable> {
  $$TasksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get description => $composableBuilder(
      column: $table.description, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get startTime => $composableBuilder(
      column: $table.startTime, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get endTime => $composableBuilder(
      column: $table.endTime, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get type => $composableBuilder(
      column: $table.type, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get priority => $composableBuilder(
      column: $table.priority, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get energyLevel => $composableBuilder(
      column: $table.energyLevel, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get estimatedCost => $composableBuilder(
      column: $table.estimatedCost, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get actualCost => $composableBuilder(
      column: $table.actualCost, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get completed => $composableBuilder(
      column: $table.completed, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get sourceTemplateId => $composableBuilder(
      column: $table.sourceTemplateId,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get reminderEnabled => $composableBuilder(
      column: $table.reminderEnabled,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get reminderLeadMinutes => $composableBuilder(
      column: $table.reminderLeadMinutes,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get reminderStyle => $composableBuilder(
      column: $table.reminderStyle, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get reminderSound => $composableBuilder(
      column: $table.reminderSound, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get endReminderEnabled => $composableBuilder(
      column: $table.endReminderEnabled,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get endReminderLeadMinutes => $composableBuilder(
      column: $table.endReminderLeadMinutes,
      builder: (column) => ColumnFilters(column));

  $$DayPlansTableFilterComposer get dayPlanId {
    final $$DayPlansTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.dayPlanId,
        referencedTable: $db.dayPlans,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$DayPlansTableFilterComposer(
              $db: $db,
              $table: $db.dayPlans,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$TasksTableOrderingComposer
    extends Composer<_$AppDatabase, $TasksTable> {
  $$TasksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get description => $composableBuilder(
      column: $table.description, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get startTime => $composableBuilder(
      column: $table.startTime, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get endTime => $composableBuilder(
      column: $table.endTime, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get type => $composableBuilder(
      column: $table.type, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get priority => $composableBuilder(
      column: $table.priority, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get energyLevel => $composableBuilder(
      column: $table.energyLevel, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get estimatedCost => $composableBuilder(
      column: $table.estimatedCost,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get actualCost => $composableBuilder(
      column: $table.actualCost, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get completed => $composableBuilder(
      column: $table.completed, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get sourceTemplateId => $composableBuilder(
      column: $table.sourceTemplateId,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get reminderEnabled => $composableBuilder(
      column: $table.reminderEnabled,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get reminderLeadMinutes => $composableBuilder(
      column: $table.reminderLeadMinutes,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get reminderStyle => $composableBuilder(
      column: $table.reminderStyle,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get reminderSound => $composableBuilder(
      column: $table.reminderSound,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get endReminderEnabled => $composableBuilder(
      column: $table.endReminderEnabled,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get endReminderLeadMinutes => $composableBuilder(
      column: $table.endReminderLeadMinutes,
      builder: (column) => ColumnOrderings(column));

  $$DayPlansTableOrderingComposer get dayPlanId {
    final $$DayPlansTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.dayPlanId,
        referencedTable: $db.dayPlans,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$DayPlansTableOrderingComposer(
              $db: $db,
              $table: $db.dayPlans,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$TasksTableAnnotationComposer
    extends Composer<_$AppDatabase, $TasksTable> {
  $$TasksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
      column: $table.description, builder: (column) => column);

  GeneratedColumn<String> get startTime =>
      $composableBuilder(column: $table.startTime, builder: (column) => column);

  GeneratedColumn<String> get endTime =>
      $composableBuilder(column: $table.endTime, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get priority =>
      $composableBuilder(column: $table.priority, builder: (column) => column);

  GeneratedColumn<String> get energyLevel => $composableBuilder(
      column: $table.energyLevel, builder: (column) => column);

  GeneratedColumn<double> get estimatedCost => $composableBuilder(
      column: $table.estimatedCost, builder: (column) => column);

  GeneratedColumn<double> get actualCost => $composableBuilder(
      column: $table.actualCost, builder: (column) => column);

  GeneratedColumn<bool> get completed =>
      $composableBuilder(column: $table.completed, builder: (column) => column);

  GeneratedColumn<String> get sourceTemplateId => $composableBuilder(
      column: $table.sourceTemplateId, builder: (column) => column);

  GeneratedColumn<bool> get reminderEnabled => $composableBuilder(
      column: $table.reminderEnabled, builder: (column) => column);

  GeneratedColumn<int> get reminderLeadMinutes => $composableBuilder(
      column: $table.reminderLeadMinutes, builder: (column) => column);

  GeneratedColumn<String> get reminderStyle => $composableBuilder(
      column: $table.reminderStyle, builder: (column) => column);

  GeneratedColumn<String> get reminderSound => $composableBuilder(
      column: $table.reminderSound, builder: (column) => column);

  GeneratedColumn<bool> get endReminderEnabled => $composableBuilder(
      column: $table.endReminderEnabled, builder: (column) => column);

  GeneratedColumn<int> get endReminderLeadMinutes => $composableBuilder(
      column: $table.endReminderLeadMinutes, builder: (column) => column);

  $$DayPlansTableAnnotationComposer get dayPlanId {
    final $$DayPlansTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.dayPlanId,
        referencedTable: $db.dayPlans,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$DayPlansTableAnnotationComposer(
              $db: $db,
              $table: $db.dayPlans,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$TasksTableTableManager extends RootTableManager<
    _$AppDatabase,
    $TasksTable,
    Task,
    $$TasksTableFilterComposer,
    $$TasksTableOrderingComposer,
    $$TasksTableAnnotationComposer,
    $$TasksTableCreateCompanionBuilder,
    $$TasksTableUpdateCompanionBuilder,
    (Task, $$TasksTableReferences),
    Task,
    PrefetchHooks Function({bool dayPlanId})> {
  $$TasksTableTableManager(_$AppDatabase db, $TasksTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TasksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TasksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TasksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> title = const Value.absent(),
            Value<String> description = const Value.absent(),
            Value<String> startTime = const Value.absent(),
            Value<String> endTime = const Value.absent(),
            Value<String> type = const Value.absent(),
            Value<String> priority = const Value.absent(),
            Value<String> energyLevel = const Value.absent(),
            Value<double> estimatedCost = const Value.absent(),
            Value<double> actualCost = const Value.absent(),
            Value<bool> completed = const Value.absent(),
            Value<String> dayPlanId = const Value.absent(),
            Value<String> sourceTemplateId = const Value.absent(),
            Value<bool> reminderEnabled = const Value.absent(),
            Value<int> reminderLeadMinutes = const Value.absent(),
            Value<String> reminderStyle = const Value.absent(),
            Value<String> reminderSound = const Value.absent(),
            Value<bool> endReminderEnabled = const Value.absent(),
            Value<int> endReminderLeadMinutes = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              TasksCompanion(
            id: id,
            title: title,
            description: description,
            startTime: startTime,
            endTime: endTime,
            type: type,
            priority: priority,
            energyLevel: energyLevel,
            estimatedCost: estimatedCost,
            actualCost: actualCost,
            completed: completed,
            dayPlanId: dayPlanId,
            sourceTemplateId: sourceTemplateId,
            reminderEnabled: reminderEnabled,
            reminderLeadMinutes: reminderLeadMinutes,
            reminderStyle: reminderStyle,
            reminderSound: reminderSound,
            endReminderEnabled: endReminderEnabled,
            endReminderLeadMinutes: endReminderLeadMinutes,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String title,
            Value<String> description = const Value.absent(),
            required String startTime,
            required String endTime,
            required String type,
            Value<String> priority = const Value.absent(),
            Value<String> energyLevel = const Value.absent(),
            Value<double> estimatedCost = const Value.absent(),
            Value<double> actualCost = const Value.absent(),
            Value<bool> completed = const Value.absent(),
            required String dayPlanId,
            Value<String> sourceTemplateId = const Value.absent(),
            Value<bool> reminderEnabled = const Value.absent(),
            Value<int> reminderLeadMinutes = const Value.absent(),
            Value<String> reminderStyle = const Value.absent(),
            Value<String> reminderSound = const Value.absent(),
            Value<bool> endReminderEnabled = const Value.absent(),
            Value<int> endReminderLeadMinutes = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              TasksCompanion.insert(
            id: id,
            title: title,
            description: description,
            startTime: startTime,
            endTime: endTime,
            type: type,
            priority: priority,
            energyLevel: energyLevel,
            estimatedCost: estimatedCost,
            actualCost: actualCost,
            completed: completed,
            dayPlanId: dayPlanId,
            sourceTemplateId: sourceTemplateId,
            reminderEnabled: reminderEnabled,
            reminderLeadMinutes: reminderLeadMinutes,
            reminderStyle: reminderStyle,
            reminderSound: reminderSound,
            endReminderEnabled: endReminderEnabled,
            endReminderLeadMinutes: endReminderLeadMinutes,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) =>
                  (e.readTable(table), $$TasksTableReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: ({dayPlanId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (dayPlanId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.dayPlanId,
                    referencedTable: $$TasksTableReferences._dayPlanIdTable(db),
                    referencedColumn:
                        $$TasksTableReferences._dayPlanIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$TasksTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $TasksTable,
    Task,
    $$TasksTableFilterComposer,
    $$TasksTableOrderingComposer,
    $$TasksTableAnnotationComposer,
    $$TasksTableCreateCompanionBuilder,
    $$TasksTableUpdateCompanionBuilder,
    (Task, $$TasksTableReferences),
    Task,
    PrefetchHooks Function({bool dayPlanId})>;
typedef $$PlanTemplatesTableCreateCompanionBuilder = PlanTemplatesCompanion
    Function({
  required String id,
  required String name,
  Value<String> description,
  Value<bool> isDemo,
  Value<int> rowid,
});
typedef $$PlanTemplatesTableUpdateCompanionBuilder = PlanTemplatesCompanion
    Function({
  Value<String> id,
  Value<String> name,
  Value<String> description,
  Value<bool> isDemo,
  Value<int> rowid,
});

final class $$PlanTemplatesTableReferences
    extends BaseReferences<_$AppDatabase, $PlanTemplatesTable, PlanTemplate> {
  $$PlanTemplatesTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$TemplateActiveDaysTable, List<TemplateActiveDay>>
      _templateActiveDaysRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.templateActiveDays,
              aliasName: $_aliasNameGenerator(
                  db.planTemplates.id, db.templateActiveDays.templateId));

  $$TemplateActiveDaysTableProcessedTableManager get templateActiveDaysRefs {
    final manager = $$TemplateActiveDaysTableTableManager(
            $_db, $_db.templateActiveDays)
        .filter((f) => f.templateId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache =
        $_typedResult.readTableOrNull(_templateActiveDaysRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$TemplateTasksTable, List<TemplateTask>>
      _templateTasksRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.templateTasks,
              aliasName: $_aliasNameGenerator(
                  db.planTemplates.id, db.templateTasks.templateId));

  $$TemplateTasksTableProcessedTableManager get templateTasksRefs {
    final manager = $$TemplateTasksTableTableManager($_db, $_db.templateTasks)
        .filter((f) => f.templateId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_templateTasksRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$PlanTemplatesTableFilterComposer
    extends Composer<_$AppDatabase, $PlanTemplatesTable> {
  $$PlanTemplatesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get description => $composableBuilder(
      column: $table.description, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isDemo => $composableBuilder(
      column: $table.isDemo, builder: (column) => ColumnFilters(column));

  Expression<bool> templateActiveDaysRefs(
      Expression<bool> Function($$TemplateActiveDaysTableFilterComposer f) f) {
    final $$TemplateActiveDaysTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.templateActiveDays,
        getReferencedColumn: (t) => t.templateId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TemplateActiveDaysTableFilterComposer(
              $db: $db,
              $table: $db.templateActiveDays,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> templateTasksRefs(
      Expression<bool> Function($$TemplateTasksTableFilterComposer f) f) {
    final $$TemplateTasksTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.templateTasks,
        getReferencedColumn: (t) => t.templateId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TemplateTasksTableFilterComposer(
              $db: $db,
              $table: $db.templateTasks,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$PlanTemplatesTableOrderingComposer
    extends Composer<_$AppDatabase, $PlanTemplatesTable> {
  $$PlanTemplatesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get description => $composableBuilder(
      column: $table.description, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isDemo => $composableBuilder(
      column: $table.isDemo, builder: (column) => ColumnOrderings(column));
}

class $$PlanTemplatesTableAnnotationComposer
    extends Composer<_$AppDatabase, $PlanTemplatesTable> {
  $$PlanTemplatesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
      column: $table.description, builder: (column) => column);

  GeneratedColumn<bool> get isDemo =>
      $composableBuilder(column: $table.isDemo, builder: (column) => column);

  Expression<T> templateActiveDaysRefs<T extends Object>(
      Expression<T> Function($$TemplateActiveDaysTableAnnotationComposer a) f) {
    final $$TemplateActiveDaysTableAnnotationComposer composer =
        $composerBuilder(
            composer: this,
            getCurrentColumn: (t) => t.id,
            referencedTable: $db.templateActiveDays,
            getReferencedColumn: (t) => t.templateId,
            builder: (joinBuilder,
                    {$addJoinBuilderToRootComposer,
                    $removeJoinBuilderFromRootComposer}) =>
                $$TemplateActiveDaysTableAnnotationComposer(
                  $db: $db,
                  $table: $db.templateActiveDays,
                  $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                  joinBuilder: joinBuilder,
                  $removeJoinBuilderFromRootComposer:
                      $removeJoinBuilderFromRootComposer,
                ));
    return f(composer);
  }

  Expression<T> templateTasksRefs<T extends Object>(
      Expression<T> Function($$TemplateTasksTableAnnotationComposer a) f) {
    final $$TemplateTasksTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.templateTasks,
        getReferencedColumn: (t) => t.templateId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TemplateTasksTableAnnotationComposer(
              $db: $db,
              $table: $db.templateTasks,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$PlanTemplatesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $PlanTemplatesTable,
    PlanTemplate,
    $$PlanTemplatesTableFilterComposer,
    $$PlanTemplatesTableOrderingComposer,
    $$PlanTemplatesTableAnnotationComposer,
    $$PlanTemplatesTableCreateCompanionBuilder,
    $$PlanTemplatesTableUpdateCompanionBuilder,
    (PlanTemplate, $$PlanTemplatesTableReferences),
    PlanTemplate,
    PrefetchHooks Function(
        {bool templateActiveDaysRefs, bool templateTasksRefs})> {
  $$PlanTemplatesTableTableManager(_$AppDatabase db, $PlanTemplatesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PlanTemplatesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PlanTemplatesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PlanTemplatesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<String> description = const Value.absent(),
            Value<bool> isDemo = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              PlanTemplatesCompanion(
            id: id,
            name: name,
            description: description,
            isDemo: isDemo,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String name,
            Value<String> description = const Value.absent(),
            Value<bool> isDemo = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              PlanTemplatesCompanion.insert(
            id: id,
            name: name,
            description: description,
            isDemo: isDemo,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$PlanTemplatesTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: (
              {templateActiveDaysRefs = false, templateTasksRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (templateActiveDaysRefs) db.templateActiveDays,
                if (templateTasksRefs) db.templateTasks
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (templateActiveDaysRefs)
                    await $_getPrefetchedData<PlanTemplate, $PlanTemplatesTable,
                            TemplateActiveDay>(
                        currentTable: table,
                        referencedTable: $$PlanTemplatesTableReferences
                            ._templateActiveDaysRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$PlanTemplatesTableReferences(db, table, p0)
                                .templateActiveDaysRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.templateId == item.id),
                        typedResults: items),
                  if (templateTasksRefs)
                    await $_getPrefetchedData<PlanTemplate, $PlanTemplatesTable,
                            TemplateTask>(
                        currentTable: table,
                        referencedTable: $$PlanTemplatesTableReferences
                            ._templateTasksRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$PlanTemplatesTableReferences(db, table, p0)
                                .templateTasksRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.templateId == item.id),
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$PlanTemplatesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $PlanTemplatesTable,
    PlanTemplate,
    $$PlanTemplatesTableFilterComposer,
    $$PlanTemplatesTableOrderingComposer,
    $$PlanTemplatesTableAnnotationComposer,
    $$PlanTemplatesTableCreateCompanionBuilder,
    $$PlanTemplatesTableUpdateCompanionBuilder,
    (PlanTemplate, $$PlanTemplatesTableReferences),
    PlanTemplate,
    PrefetchHooks Function(
        {bool templateActiveDaysRefs, bool templateTasksRefs})>;
typedef $$TemplateActiveDaysTableCreateCompanionBuilder
    = TemplateActiveDaysCompanion Function({
  required String templateId,
  required int dayIndex,
  Value<int> rowid,
});
typedef $$TemplateActiveDaysTableUpdateCompanionBuilder
    = TemplateActiveDaysCompanion Function({
  Value<String> templateId,
  Value<int> dayIndex,
  Value<int> rowid,
});

final class $$TemplateActiveDaysTableReferences extends BaseReferences<
    _$AppDatabase, $TemplateActiveDaysTable, TemplateActiveDay> {
  $$TemplateActiveDaysTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $PlanTemplatesTable _templateIdTable(_$AppDatabase db) =>
      db.planTemplates.createAlias($_aliasNameGenerator(
          db.templateActiveDays.templateId, db.planTemplates.id));

  $$PlanTemplatesTableProcessedTableManager get templateId {
    final $_column = $_itemColumn<String>('template_id')!;

    final manager = $$PlanTemplatesTableTableManager($_db, $_db.planTemplates)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_templateIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$TemplateActiveDaysTableFilterComposer
    extends Composer<_$AppDatabase, $TemplateActiveDaysTable> {
  $$TemplateActiveDaysTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get dayIndex => $composableBuilder(
      column: $table.dayIndex, builder: (column) => ColumnFilters(column));

  $$PlanTemplatesTableFilterComposer get templateId {
    final $$PlanTemplatesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.templateId,
        referencedTable: $db.planTemplates,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PlanTemplatesTableFilterComposer(
              $db: $db,
              $table: $db.planTemplates,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$TemplateActiveDaysTableOrderingComposer
    extends Composer<_$AppDatabase, $TemplateActiveDaysTable> {
  $$TemplateActiveDaysTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get dayIndex => $composableBuilder(
      column: $table.dayIndex, builder: (column) => ColumnOrderings(column));

  $$PlanTemplatesTableOrderingComposer get templateId {
    final $$PlanTemplatesTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.templateId,
        referencedTable: $db.planTemplates,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PlanTemplatesTableOrderingComposer(
              $db: $db,
              $table: $db.planTemplates,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$TemplateActiveDaysTableAnnotationComposer
    extends Composer<_$AppDatabase, $TemplateActiveDaysTable> {
  $$TemplateActiveDaysTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get dayIndex =>
      $composableBuilder(column: $table.dayIndex, builder: (column) => column);

  $$PlanTemplatesTableAnnotationComposer get templateId {
    final $$PlanTemplatesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.templateId,
        referencedTable: $db.planTemplates,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PlanTemplatesTableAnnotationComposer(
              $db: $db,
              $table: $db.planTemplates,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$TemplateActiveDaysTableTableManager extends RootTableManager<
    _$AppDatabase,
    $TemplateActiveDaysTable,
    TemplateActiveDay,
    $$TemplateActiveDaysTableFilterComposer,
    $$TemplateActiveDaysTableOrderingComposer,
    $$TemplateActiveDaysTableAnnotationComposer,
    $$TemplateActiveDaysTableCreateCompanionBuilder,
    $$TemplateActiveDaysTableUpdateCompanionBuilder,
    (TemplateActiveDay, $$TemplateActiveDaysTableReferences),
    TemplateActiveDay,
    PrefetchHooks Function({bool templateId})> {
  $$TemplateActiveDaysTableTableManager(
      _$AppDatabase db, $TemplateActiveDaysTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TemplateActiveDaysTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TemplateActiveDaysTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TemplateActiveDaysTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> templateId = const Value.absent(),
            Value<int> dayIndex = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              TemplateActiveDaysCompanion(
            templateId: templateId,
            dayIndex: dayIndex,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String templateId,
            required int dayIndex,
            Value<int> rowid = const Value.absent(),
          }) =>
              TemplateActiveDaysCompanion.insert(
            templateId: templateId,
            dayIndex: dayIndex,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$TemplateActiveDaysTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({templateId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (templateId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.templateId,
                    referencedTable: $$TemplateActiveDaysTableReferences
                        ._templateIdTable(db),
                    referencedColumn: $$TemplateActiveDaysTableReferences
                        ._templateIdTable(db)
                        .id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$TemplateActiveDaysTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $TemplateActiveDaysTable,
    TemplateActiveDay,
    $$TemplateActiveDaysTableFilterComposer,
    $$TemplateActiveDaysTableOrderingComposer,
    $$TemplateActiveDaysTableAnnotationComposer,
    $$TemplateActiveDaysTableCreateCompanionBuilder,
    $$TemplateActiveDaysTableUpdateCompanionBuilder,
    (TemplateActiveDay, $$TemplateActiveDaysTableReferences),
    TemplateActiveDay,
    PrefetchHooks Function({bool templateId})>;
typedef $$TemplateTasksTableCreateCompanionBuilder = TemplateTasksCompanion
    Function({
  required String id,
  required String templateId,
  required String title,
  Value<String> description,
  required String startTime,
  required String endTime,
  required String type,
  Value<String> priority,
  Value<String> energyLevel,
  Value<double> estimatedCost,
  Value<bool> reminderEnabled,
  Value<int> reminderLeadMinutes,
  Value<String> reminderStyle,
  Value<String> reminderSound,
  Value<bool> endReminderEnabled,
  Value<int> endReminderLeadMinutes,
  Value<int> rowid,
});
typedef $$TemplateTasksTableUpdateCompanionBuilder = TemplateTasksCompanion
    Function({
  Value<String> id,
  Value<String> templateId,
  Value<String> title,
  Value<String> description,
  Value<String> startTime,
  Value<String> endTime,
  Value<String> type,
  Value<String> priority,
  Value<String> energyLevel,
  Value<double> estimatedCost,
  Value<bool> reminderEnabled,
  Value<int> reminderLeadMinutes,
  Value<String> reminderStyle,
  Value<String> reminderSound,
  Value<bool> endReminderEnabled,
  Value<int> endReminderLeadMinutes,
  Value<int> rowid,
});

final class $$TemplateTasksTableReferences
    extends BaseReferences<_$AppDatabase, $TemplateTasksTable, TemplateTask> {
  $$TemplateTasksTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $PlanTemplatesTable _templateIdTable(_$AppDatabase db) =>
      db.planTemplates.createAlias($_aliasNameGenerator(
          db.templateTasks.templateId, db.planTemplates.id));

  $$PlanTemplatesTableProcessedTableManager get templateId {
    final $_column = $_itemColumn<String>('template_id')!;

    final manager = $$PlanTemplatesTableTableManager($_db, $_db.planTemplates)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_templateIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$TemplateTasksTableFilterComposer
    extends Composer<_$AppDatabase, $TemplateTasksTable> {
  $$TemplateTasksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get description => $composableBuilder(
      column: $table.description, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get startTime => $composableBuilder(
      column: $table.startTime, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get endTime => $composableBuilder(
      column: $table.endTime, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get type => $composableBuilder(
      column: $table.type, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get priority => $composableBuilder(
      column: $table.priority, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get energyLevel => $composableBuilder(
      column: $table.energyLevel, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get estimatedCost => $composableBuilder(
      column: $table.estimatedCost, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get reminderEnabled => $composableBuilder(
      column: $table.reminderEnabled,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get reminderLeadMinutes => $composableBuilder(
      column: $table.reminderLeadMinutes,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get reminderStyle => $composableBuilder(
      column: $table.reminderStyle, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get reminderSound => $composableBuilder(
      column: $table.reminderSound, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get endReminderEnabled => $composableBuilder(
      column: $table.endReminderEnabled,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get endReminderLeadMinutes => $composableBuilder(
      column: $table.endReminderLeadMinutes,
      builder: (column) => ColumnFilters(column));

  $$PlanTemplatesTableFilterComposer get templateId {
    final $$PlanTemplatesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.templateId,
        referencedTable: $db.planTemplates,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PlanTemplatesTableFilterComposer(
              $db: $db,
              $table: $db.planTemplates,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$TemplateTasksTableOrderingComposer
    extends Composer<_$AppDatabase, $TemplateTasksTable> {
  $$TemplateTasksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get description => $composableBuilder(
      column: $table.description, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get startTime => $composableBuilder(
      column: $table.startTime, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get endTime => $composableBuilder(
      column: $table.endTime, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get type => $composableBuilder(
      column: $table.type, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get priority => $composableBuilder(
      column: $table.priority, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get energyLevel => $composableBuilder(
      column: $table.energyLevel, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get estimatedCost => $composableBuilder(
      column: $table.estimatedCost,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get reminderEnabled => $composableBuilder(
      column: $table.reminderEnabled,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get reminderLeadMinutes => $composableBuilder(
      column: $table.reminderLeadMinutes,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get reminderStyle => $composableBuilder(
      column: $table.reminderStyle,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get reminderSound => $composableBuilder(
      column: $table.reminderSound,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get endReminderEnabled => $composableBuilder(
      column: $table.endReminderEnabled,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get endReminderLeadMinutes => $composableBuilder(
      column: $table.endReminderLeadMinutes,
      builder: (column) => ColumnOrderings(column));

  $$PlanTemplatesTableOrderingComposer get templateId {
    final $$PlanTemplatesTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.templateId,
        referencedTable: $db.planTemplates,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PlanTemplatesTableOrderingComposer(
              $db: $db,
              $table: $db.planTemplates,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$TemplateTasksTableAnnotationComposer
    extends Composer<_$AppDatabase, $TemplateTasksTable> {
  $$TemplateTasksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
      column: $table.description, builder: (column) => column);

  GeneratedColumn<String> get startTime =>
      $composableBuilder(column: $table.startTime, builder: (column) => column);

  GeneratedColumn<String> get endTime =>
      $composableBuilder(column: $table.endTime, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get priority =>
      $composableBuilder(column: $table.priority, builder: (column) => column);

  GeneratedColumn<String> get energyLevel => $composableBuilder(
      column: $table.energyLevel, builder: (column) => column);

  GeneratedColumn<double> get estimatedCost => $composableBuilder(
      column: $table.estimatedCost, builder: (column) => column);

  GeneratedColumn<bool> get reminderEnabled => $composableBuilder(
      column: $table.reminderEnabled, builder: (column) => column);

  GeneratedColumn<int> get reminderLeadMinutes => $composableBuilder(
      column: $table.reminderLeadMinutes, builder: (column) => column);

  GeneratedColumn<String> get reminderStyle => $composableBuilder(
      column: $table.reminderStyle, builder: (column) => column);

  GeneratedColumn<String> get reminderSound => $composableBuilder(
      column: $table.reminderSound, builder: (column) => column);

  GeneratedColumn<bool> get endReminderEnabled => $composableBuilder(
      column: $table.endReminderEnabled, builder: (column) => column);

  GeneratedColumn<int> get endReminderLeadMinutes => $composableBuilder(
      column: $table.endReminderLeadMinutes, builder: (column) => column);

  $$PlanTemplatesTableAnnotationComposer get templateId {
    final $$PlanTemplatesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.templateId,
        referencedTable: $db.planTemplates,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PlanTemplatesTableAnnotationComposer(
              $db: $db,
              $table: $db.planTemplates,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$TemplateTasksTableTableManager extends RootTableManager<
    _$AppDatabase,
    $TemplateTasksTable,
    TemplateTask,
    $$TemplateTasksTableFilterComposer,
    $$TemplateTasksTableOrderingComposer,
    $$TemplateTasksTableAnnotationComposer,
    $$TemplateTasksTableCreateCompanionBuilder,
    $$TemplateTasksTableUpdateCompanionBuilder,
    (TemplateTask, $$TemplateTasksTableReferences),
    TemplateTask,
    PrefetchHooks Function({bool templateId})> {
  $$TemplateTasksTableTableManager(_$AppDatabase db, $TemplateTasksTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TemplateTasksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TemplateTasksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TemplateTasksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> templateId = const Value.absent(),
            Value<String> title = const Value.absent(),
            Value<String> description = const Value.absent(),
            Value<String> startTime = const Value.absent(),
            Value<String> endTime = const Value.absent(),
            Value<String> type = const Value.absent(),
            Value<String> priority = const Value.absent(),
            Value<String> energyLevel = const Value.absent(),
            Value<double> estimatedCost = const Value.absent(),
            Value<bool> reminderEnabled = const Value.absent(),
            Value<int> reminderLeadMinutes = const Value.absent(),
            Value<String> reminderStyle = const Value.absent(),
            Value<String> reminderSound = const Value.absent(),
            Value<bool> endReminderEnabled = const Value.absent(),
            Value<int> endReminderLeadMinutes = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              TemplateTasksCompanion(
            id: id,
            templateId: templateId,
            title: title,
            description: description,
            startTime: startTime,
            endTime: endTime,
            type: type,
            priority: priority,
            energyLevel: energyLevel,
            estimatedCost: estimatedCost,
            reminderEnabled: reminderEnabled,
            reminderLeadMinutes: reminderLeadMinutes,
            reminderStyle: reminderStyle,
            reminderSound: reminderSound,
            endReminderEnabled: endReminderEnabled,
            endReminderLeadMinutes: endReminderLeadMinutes,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String templateId,
            required String title,
            Value<String> description = const Value.absent(),
            required String startTime,
            required String endTime,
            required String type,
            Value<String> priority = const Value.absent(),
            Value<String> energyLevel = const Value.absent(),
            Value<double> estimatedCost = const Value.absent(),
            Value<bool> reminderEnabled = const Value.absent(),
            Value<int> reminderLeadMinutes = const Value.absent(),
            Value<String> reminderStyle = const Value.absent(),
            Value<String> reminderSound = const Value.absent(),
            Value<bool> endReminderEnabled = const Value.absent(),
            Value<int> endReminderLeadMinutes = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              TemplateTasksCompanion.insert(
            id: id,
            templateId: templateId,
            title: title,
            description: description,
            startTime: startTime,
            endTime: endTime,
            type: type,
            priority: priority,
            energyLevel: energyLevel,
            estimatedCost: estimatedCost,
            reminderEnabled: reminderEnabled,
            reminderLeadMinutes: reminderLeadMinutes,
            reminderStyle: reminderStyle,
            reminderSound: reminderSound,
            endReminderEnabled: endReminderEnabled,
            endReminderLeadMinutes: endReminderLeadMinutes,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$TemplateTasksTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({templateId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (templateId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.templateId,
                    referencedTable:
                        $$TemplateTasksTableReferences._templateIdTable(db),
                    referencedColumn:
                        $$TemplateTasksTableReferences._templateIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$TemplateTasksTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $TemplateTasksTable,
    TemplateTask,
    $$TemplateTasksTableFilterComposer,
    $$TemplateTasksTableOrderingComposer,
    $$TemplateTasksTableAnnotationComposer,
    $$TemplateTasksTableCreateCompanionBuilder,
    $$TemplateTasksTableUpdateCompanionBuilder,
    (TemplateTask, $$TemplateTasksTableReferences),
    TemplateTask,
    PrefetchHooks Function({bool templateId})>;
typedef $$PreferencesTableCreateCompanionBuilder = PreferencesCompanion
    Function({
  required String key,
  required String value,
  Value<int> rowid,
});
typedef $$PreferencesTableUpdateCompanionBuilder = PreferencesCompanion
    Function({
  Value<String> key,
  Value<String> value,
  Value<int> rowid,
});

class $$PreferencesTableFilterComposer
    extends Composer<_$AppDatabase, $PreferencesTable> {
  $$PreferencesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
      column: $table.key, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get value => $composableBuilder(
      column: $table.value, builder: (column) => ColumnFilters(column));
}

class $$PreferencesTableOrderingComposer
    extends Composer<_$AppDatabase, $PreferencesTable> {
  $$PreferencesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
      column: $table.key, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get value => $composableBuilder(
      column: $table.value, builder: (column) => ColumnOrderings(column));
}

class $$PreferencesTableAnnotationComposer
    extends Composer<_$AppDatabase, $PreferencesTable> {
  $$PreferencesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$PreferencesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $PreferencesTable,
    Preference,
    $$PreferencesTableFilterComposer,
    $$PreferencesTableOrderingComposer,
    $$PreferencesTableAnnotationComposer,
    $$PreferencesTableCreateCompanionBuilder,
    $$PreferencesTableUpdateCompanionBuilder,
    (Preference, BaseReferences<_$AppDatabase, $PreferencesTable, Preference>),
    Preference,
    PrefetchHooks Function()> {
  $$PreferencesTableTableManager(_$AppDatabase db, $PreferencesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PreferencesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PreferencesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PreferencesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> key = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              PreferencesCompanion(
            key: key,
            value: value,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String key,
            required String value,
            Value<int> rowid = const Value.absent(),
          }) =>
              PreferencesCompanion.insert(
            key: key,
            value: value,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$PreferencesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $PreferencesTable,
    Preference,
    $$PreferencesTableFilterComposer,
    $$PreferencesTableOrderingComposer,
    $$PreferencesTableAnnotationComposer,
    $$PreferencesTableCreateCompanionBuilder,
    $$PreferencesTableUpdateCompanionBuilder,
    (Preference, BaseReferences<_$AppDatabase, $PreferencesTable, Preference>),
    Preference,
    PrefetchHooks Function()>;
typedef $$TodoItemsTableCreateCompanionBuilder = TodoItemsCompanion Function({
  required String id,
  required String title,
  Value<String> description,
  Value<bool> completed,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<String> itemType,
  Value<int> durationMinutes,
  Value<String> checklistJson,
  Value<String> audioFilePath,
  Value<DateTime?> scheduledAt,
  Value<bool> enabled,
  Value<bool> isDemo,
  Value<int> repeatDays,
  Value<DateTime?> timerEndsAt,
  Value<int?> timerRemainingSeconds,
  Value<int> rowid,
});
typedef $$TodoItemsTableUpdateCompanionBuilder = TodoItemsCompanion Function({
  Value<String> id,
  Value<String> title,
  Value<String> description,
  Value<bool> completed,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<String> itemType,
  Value<int> durationMinutes,
  Value<String> checklistJson,
  Value<String> audioFilePath,
  Value<DateTime?> scheduledAt,
  Value<bool> enabled,
  Value<bool> isDemo,
  Value<int> repeatDays,
  Value<DateTime?> timerEndsAt,
  Value<int?> timerRemainingSeconds,
  Value<int> rowid,
});

class $$TodoItemsTableFilterComposer
    extends Composer<_$AppDatabase, $TodoItemsTable> {
  $$TodoItemsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get description => $composableBuilder(
      column: $table.description, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get completed => $composableBuilder(
      column: $table.completed, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get itemType => $composableBuilder(
      column: $table.itemType, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get durationMinutes => $composableBuilder(
      column: $table.durationMinutes,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get checklistJson => $composableBuilder(
      column: $table.checklistJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get audioFilePath => $composableBuilder(
      column: $table.audioFilePath, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get scheduledAt => $composableBuilder(
      column: $table.scheduledAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get enabled => $composableBuilder(
      column: $table.enabled, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isDemo => $composableBuilder(
      column: $table.isDemo, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get repeatDays => $composableBuilder(
      column: $table.repeatDays, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get timerEndsAt => $composableBuilder(
      column: $table.timerEndsAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get timerRemainingSeconds => $composableBuilder(
      column: $table.timerRemainingSeconds,
      builder: (column) => ColumnFilters(column));
}

class $$TodoItemsTableOrderingComposer
    extends Composer<_$AppDatabase, $TodoItemsTable> {
  $$TodoItemsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get description => $composableBuilder(
      column: $table.description, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get completed => $composableBuilder(
      column: $table.completed, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get itemType => $composableBuilder(
      column: $table.itemType, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get durationMinutes => $composableBuilder(
      column: $table.durationMinutes,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get checklistJson => $composableBuilder(
      column: $table.checklistJson,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get audioFilePath => $composableBuilder(
      column: $table.audioFilePath,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get scheduledAt => $composableBuilder(
      column: $table.scheduledAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get enabled => $composableBuilder(
      column: $table.enabled, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isDemo => $composableBuilder(
      column: $table.isDemo, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get repeatDays => $composableBuilder(
      column: $table.repeatDays, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get timerEndsAt => $composableBuilder(
      column: $table.timerEndsAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get timerRemainingSeconds => $composableBuilder(
      column: $table.timerRemainingSeconds,
      builder: (column) => ColumnOrderings(column));
}

class $$TodoItemsTableAnnotationComposer
    extends Composer<_$AppDatabase, $TodoItemsTable> {
  $$TodoItemsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
      column: $table.description, builder: (column) => column);

  GeneratedColumn<bool> get completed =>
      $composableBuilder(column: $table.completed, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get itemType =>
      $composableBuilder(column: $table.itemType, builder: (column) => column);

  GeneratedColumn<int> get durationMinutes => $composableBuilder(
      column: $table.durationMinutes, builder: (column) => column);

  GeneratedColumn<String> get checklistJson => $composableBuilder(
      column: $table.checklistJson, builder: (column) => column);

  GeneratedColumn<String> get audioFilePath => $composableBuilder(
      column: $table.audioFilePath, builder: (column) => column);

  GeneratedColumn<DateTime> get scheduledAt => $composableBuilder(
      column: $table.scheduledAt, builder: (column) => column);

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumn<bool> get isDemo =>
      $composableBuilder(column: $table.isDemo, builder: (column) => column);

  GeneratedColumn<int> get repeatDays => $composableBuilder(
      column: $table.repeatDays, builder: (column) => column);

  GeneratedColumn<DateTime> get timerEndsAt => $composableBuilder(
      column: $table.timerEndsAt, builder: (column) => column);

  GeneratedColumn<int> get timerRemainingSeconds => $composableBuilder(
      column: $table.timerRemainingSeconds, builder: (column) => column);
}

class $$TodoItemsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $TodoItemsTable,
    TodoItem,
    $$TodoItemsTableFilterComposer,
    $$TodoItemsTableOrderingComposer,
    $$TodoItemsTableAnnotationComposer,
    $$TodoItemsTableCreateCompanionBuilder,
    $$TodoItemsTableUpdateCompanionBuilder,
    (TodoItem, BaseReferences<_$AppDatabase, $TodoItemsTable, TodoItem>),
    TodoItem,
    PrefetchHooks Function()> {
  $$TodoItemsTableTableManager(_$AppDatabase db, $TodoItemsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TodoItemsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TodoItemsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TodoItemsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> title = const Value.absent(),
            Value<String> description = const Value.absent(),
            Value<bool> completed = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<String> itemType = const Value.absent(),
            Value<int> durationMinutes = const Value.absent(),
            Value<String> checklistJson = const Value.absent(),
            Value<String> audioFilePath = const Value.absent(),
            Value<DateTime?> scheduledAt = const Value.absent(),
            Value<bool> enabled = const Value.absent(),
            Value<bool> isDemo = const Value.absent(),
            Value<int> repeatDays = const Value.absent(),
            Value<DateTime?> timerEndsAt = const Value.absent(),
            Value<int?> timerRemainingSeconds = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              TodoItemsCompanion(
            id: id,
            title: title,
            description: description,
            completed: completed,
            createdAt: createdAt,
            updatedAt: updatedAt,
            itemType: itemType,
            durationMinutes: durationMinutes,
            checklistJson: checklistJson,
            audioFilePath: audioFilePath,
            scheduledAt: scheduledAt,
            enabled: enabled,
            isDemo: isDemo,
            repeatDays: repeatDays,
            timerEndsAt: timerEndsAt,
            timerRemainingSeconds: timerRemainingSeconds,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String title,
            Value<String> description = const Value.absent(),
            Value<bool> completed = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<String> itemType = const Value.absent(),
            Value<int> durationMinutes = const Value.absent(),
            Value<String> checklistJson = const Value.absent(),
            Value<String> audioFilePath = const Value.absent(),
            Value<DateTime?> scheduledAt = const Value.absent(),
            Value<bool> enabled = const Value.absent(),
            Value<bool> isDemo = const Value.absent(),
            Value<int> repeatDays = const Value.absent(),
            Value<DateTime?> timerEndsAt = const Value.absent(),
            Value<int?> timerRemainingSeconds = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              TodoItemsCompanion.insert(
            id: id,
            title: title,
            description: description,
            completed: completed,
            createdAt: createdAt,
            updatedAt: updatedAt,
            itemType: itemType,
            durationMinutes: durationMinutes,
            checklistJson: checklistJson,
            audioFilePath: audioFilePath,
            scheduledAt: scheduledAt,
            enabled: enabled,
            isDemo: isDemo,
            repeatDays: repeatDays,
            timerEndsAt: timerEndsAt,
            timerRemainingSeconds: timerRemainingSeconds,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$TodoItemsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $TodoItemsTable,
    TodoItem,
    $$TodoItemsTableFilterComposer,
    $$TodoItemsTableOrderingComposer,
    $$TodoItemsTableAnnotationComposer,
    $$TodoItemsTableCreateCompanionBuilder,
    $$TodoItemsTableUpdateCompanionBuilder,
    (TodoItem, BaseReferences<_$AppDatabase, $TodoItemsTable, TodoItem>),
    TodoItem,
    PrefetchHooks Function()>;
typedef $$PurchasesTableCreateCompanionBuilder = PurchasesCompanion Function({
  required String id,
  required String itemName,
  Value<String> store,
  required String startDate,
  Value<int?> returnWindowDays,
  Value<int?> warrantyAmount,
  Value<String?> warrantyUnit,
  Value<String> notes,
  Value<String> status,
  Value<bool> remindersEnabled,
  Value<int> returnLeadDays,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<bool> isDemo,
  Value<String?> receiptId,
  Value<String> seller,
  Value<String> orderNumber,
  Value<int> quantity,
  Value<int?> priceCents,
  Value<int> rowid,
});
typedef $$PurchasesTableUpdateCompanionBuilder = PurchasesCompanion Function({
  Value<String> id,
  Value<String> itemName,
  Value<String> store,
  Value<String> startDate,
  Value<int?> returnWindowDays,
  Value<int?> warrantyAmount,
  Value<String?> warrantyUnit,
  Value<String> notes,
  Value<String> status,
  Value<bool> remindersEnabled,
  Value<int> returnLeadDays,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<bool> isDemo,
  Value<String?> receiptId,
  Value<String> seller,
  Value<String> orderNumber,
  Value<int> quantity,
  Value<int?> priceCents,
  Value<int> rowid,
});

class $$PurchasesTableFilterComposer
    extends Composer<_$AppDatabase, $PurchasesTable> {
  $$PurchasesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get itemName => $composableBuilder(
      column: $table.itemName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get store => $composableBuilder(
      column: $table.store, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get startDate => $composableBuilder(
      column: $table.startDate, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get returnWindowDays => $composableBuilder(
      column: $table.returnWindowDays,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get warrantyAmount => $composableBuilder(
      column: $table.warrantyAmount,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get warrantyUnit => $composableBuilder(
      column: $table.warrantyUnit, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get remindersEnabled => $composableBuilder(
      column: $table.remindersEnabled,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get returnLeadDays => $composableBuilder(
      column: $table.returnLeadDays,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isDemo => $composableBuilder(
      column: $table.isDemo, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get receiptId => $composableBuilder(
      column: $table.receiptId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get seller => $composableBuilder(
      column: $table.seller, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get orderNumber => $composableBuilder(
      column: $table.orderNumber, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get quantity => $composableBuilder(
      column: $table.quantity, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get priceCents => $composableBuilder(
      column: $table.priceCents, builder: (column) => ColumnFilters(column));
}

class $$PurchasesTableOrderingComposer
    extends Composer<_$AppDatabase, $PurchasesTable> {
  $$PurchasesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get itemName => $composableBuilder(
      column: $table.itemName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get store => $composableBuilder(
      column: $table.store, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get startDate => $composableBuilder(
      column: $table.startDate, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get returnWindowDays => $composableBuilder(
      column: $table.returnWindowDays,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get warrantyAmount => $composableBuilder(
      column: $table.warrantyAmount,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get warrantyUnit => $composableBuilder(
      column: $table.warrantyUnit,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get remindersEnabled => $composableBuilder(
      column: $table.remindersEnabled,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get returnLeadDays => $composableBuilder(
      column: $table.returnLeadDays,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isDemo => $composableBuilder(
      column: $table.isDemo, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get receiptId => $composableBuilder(
      column: $table.receiptId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get seller => $composableBuilder(
      column: $table.seller, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get orderNumber => $composableBuilder(
      column: $table.orderNumber, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get quantity => $composableBuilder(
      column: $table.quantity, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get priceCents => $composableBuilder(
      column: $table.priceCents, builder: (column) => ColumnOrderings(column));
}

class $$PurchasesTableAnnotationComposer
    extends Composer<_$AppDatabase, $PurchasesTable> {
  $$PurchasesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get itemName =>
      $composableBuilder(column: $table.itemName, builder: (column) => column);

  GeneratedColumn<String> get store =>
      $composableBuilder(column: $table.store, builder: (column) => column);

  GeneratedColumn<String> get startDate =>
      $composableBuilder(column: $table.startDate, builder: (column) => column);

  GeneratedColumn<int> get returnWindowDays => $composableBuilder(
      column: $table.returnWindowDays, builder: (column) => column);

  GeneratedColumn<int> get warrantyAmount => $composableBuilder(
      column: $table.warrantyAmount, builder: (column) => column);

  GeneratedColumn<String> get warrantyUnit => $composableBuilder(
      column: $table.warrantyUnit, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<bool> get remindersEnabled => $composableBuilder(
      column: $table.remindersEnabled, builder: (column) => column);

  GeneratedColumn<int> get returnLeadDays => $composableBuilder(
      column: $table.returnLeadDays, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get isDemo =>
      $composableBuilder(column: $table.isDemo, builder: (column) => column);

  GeneratedColumn<String> get receiptId =>
      $composableBuilder(column: $table.receiptId, builder: (column) => column);

  GeneratedColumn<String> get seller =>
      $composableBuilder(column: $table.seller, builder: (column) => column);

  GeneratedColumn<String> get orderNumber => $composableBuilder(
      column: $table.orderNumber, builder: (column) => column);

  GeneratedColumn<int> get quantity =>
      $composableBuilder(column: $table.quantity, builder: (column) => column);

  GeneratedColumn<int> get priceCents => $composableBuilder(
      column: $table.priceCents, builder: (column) => column);
}

class $$PurchasesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $PurchasesTable,
    PurchaseRow,
    $$PurchasesTableFilterComposer,
    $$PurchasesTableOrderingComposer,
    $$PurchasesTableAnnotationComposer,
    $$PurchasesTableCreateCompanionBuilder,
    $$PurchasesTableUpdateCompanionBuilder,
    (PurchaseRow, BaseReferences<_$AppDatabase, $PurchasesTable, PurchaseRow>),
    PurchaseRow,
    PrefetchHooks Function()> {
  $$PurchasesTableTableManager(_$AppDatabase db, $PurchasesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PurchasesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PurchasesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PurchasesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> itemName = const Value.absent(),
            Value<String> store = const Value.absent(),
            Value<String> startDate = const Value.absent(),
            Value<int?> returnWindowDays = const Value.absent(),
            Value<int?> warrantyAmount = const Value.absent(),
            Value<String?> warrantyUnit = const Value.absent(),
            Value<String> notes = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<bool> remindersEnabled = const Value.absent(),
            Value<int> returnLeadDays = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<bool> isDemo = const Value.absent(),
            Value<String?> receiptId = const Value.absent(),
            Value<String> seller = const Value.absent(),
            Value<String> orderNumber = const Value.absent(),
            Value<int> quantity = const Value.absent(),
            Value<int?> priceCents = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              PurchasesCompanion(
            id: id,
            itemName: itemName,
            store: store,
            startDate: startDate,
            returnWindowDays: returnWindowDays,
            warrantyAmount: warrantyAmount,
            warrantyUnit: warrantyUnit,
            notes: notes,
            status: status,
            remindersEnabled: remindersEnabled,
            returnLeadDays: returnLeadDays,
            createdAt: createdAt,
            updatedAt: updatedAt,
            isDemo: isDemo,
            receiptId: receiptId,
            seller: seller,
            orderNumber: orderNumber,
            quantity: quantity,
            priceCents: priceCents,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String itemName,
            Value<String> store = const Value.absent(),
            required String startDate,
            Value<int?> returnWindowDays = const Value.absent(),
            Value<int?> warrantyAmount = const Value.absent(),
            Value<String?> warrantyUnit = const Value.absent(),
            Value<String> notes = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<bool> remindersEnabled = const Value.absent(),
            Value<int> returnLeadDays = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<bool> isDemo = const Value.absent(),
            Value<String?> receiptId = const Value.absent(),
            Value<String> seller = const Value.absent(),
            Value<String> orderNumber = const Value.absent(),
            Value<int> quantity = const Value.absent(),
            Value<int?> priceCents = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              PurchasesCompanion.insert(
            id: id,
            itemName: itemName,
            store: store,
            startDate: startDate,
            returnWindowDays: returnWindowDays,
            warrantyAmount: warrantyAmount,
            warrantyUnit: warrantyUnit,
            notes: notes,
            status: status,
            remindersEnabled: remindersEnabled,
            returnLeadDays: returnLeadDays,
            createdAt: createdAt,
            updatedAt: updatedAt,
            isDemo: isDemo,
            receiptId: receiptId,
            seller: seller,
            orderNumber: orderNumber,
            quantity: quantity,
            priceCents: priceCents,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$PurchasesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $PurchasesTable,
    PurchaseRow,
    $$PurchasesTableFilterComposer,
    $$PurchasesTableOrderingComposer,
    $$PurchasesTableAnnotationComposer,
    $$PurchasesTableCreateCompanionBuilder,
    $$PurchasesTableUpdateCompanionBuilder,
    (PurchaseRow, BaseReferences<_$AppDatabase, $PurchasesTable, PurchaseRow>),
    PurchaseRow,
    PrefetchHooks Function()>;
typedef $$StorePoliciesTableCreateCompanionBuilder = StorePoliciesCompanion
    Function({
  required String storeKey,
  Value<String> sellerKey,
  required String store,
  Value<String> seller,
  Value<int?> returnWindowDays,
  Value<int?> warrantyAmount,
  Value<String?> warrantyUnit,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});
typedef $$StorePoliciesTableUpdateCompanionBuilder = StorePoliciesCompanion
    Function({
  Value<String> storeKey,
  Value<String> sellerKey,
  Value<String> store,
  Value<String> seller,
  Value<int?> returnWindowDays,
  Value<int?> warrantyAmount,
  Value<String?> warrantyUnit,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$StorePoliciesTableFilterComposer
    extends Composer<_$AppDatabase, $StorePoliciesTable> {
  $$StorePoliciesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get storeKey => $composableBuilder(
      column: $table.storeKey, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get sellerKey => $composableBuilder(
      column: $table.sellerKey, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get store => $composableBuilder(
      column: $table.store, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get seller => $composableBuilder(
      column: $table.seller, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get returnWindowDays => $composableBuilder(
      column: $table.returnWindowDays,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get warrantyAmount => $composableBuilder(
      column: $table.warrantyAmount,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get warrantyUnit => $composableBuilder(
      column: $table.warrantyUnit, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));
}

class $$StorePoliciesTableOrderingComposer
    extends Composer<_$AppDatabase, $StorePoliciesTable> {
  $$StorePoliciesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get storeKey => $composableBuilder(
      column: $table.storeKey, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get sellerKey => $composableBuilder(
      column: $table.sellerKey, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get store => $composableBuilder(
      column: $table.store, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get seller => $composableBuilder(
      column: $table.seller, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get returnWindowDays => $composableBuilder(
      column: $table.returnWindowDays,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get warrantyAmount => $composableBuilder(
      column: $table.warrantyAmount,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get warrantyUnit => $composableBuilder(
      column: $table.warrantyUnit,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$StorePoliciesTableAnnotationComposer
    extends Composer<_$AppDatabase, $StorePoliciesTable> {
  $$StorePoliciesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get storeKey =>
      $composableBuilder(column: $table.storeKey, builder: (column) => column);

  GeneratedColumn<String> get sellerKey =>
      $composableBuilder(column: $table.sellerKey, builder: (column) => column);

  GeneratedColumn<String> get store =>
      $composableBuilder(column: $table.store, builder: (column) => column);

  GeneratedColumn<String> get seller =>
      $composableBuilder(column: $table.seller, builder: (column) => column);

  GeneratedColumn<int> get returnWindowDays => $composableBuilder(
      column: $table.returnWindowDays, builder: (column) => column);

  GeneratedColumn<int> get warrantyAmount => $composableBuilder(
      column: $table.warrantyAmount, builder: (column) => column);

  GeneratedColumn<String> get warrantyUnit => $composableBuilder(
      column: $table.warrantyUnit, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$StorePoliciesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $StorePoliciesTable,
    StorePolicyRow,
    $$StorePoliciesTableFilterComposer,
    $$StorePoliciesTableOrderingComposer,
    $$StorePoliciesTableAnnotationComposer,
    $$StorePoliciesTableCreateCompanionBuilder,
    $$StorePoliciesTableUpdateCompanionBuilder,
    (
      StorePolicyRow,
      BaseReferences<_$AppDatabase, $StorePoliciesTable, StorePolicyRow>
    ),
    StorePolicyRow,
    PrefetchHooks Function()> {
  $$StorePoliciesTableTableManager(_$AppDatabase db, $StorePoliciesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StorePoliciesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$StorePoliciesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$StorePoliciesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> storeKey = const Value.absent(),
            Value<String> sellerKey = const Value.absent(),
            Value<String> store = const Value.absent(),
            Value<String> seller = const Value.absent(),
            Value<int?> returnWindowDays = const Value.absent(),
            Value<int?> warrantyAmount = const Value.absent(),
            Value<String?> warrantyUnit = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              StorePoliciesCompanion(
            storeKey: storeKey,
            sellerKey: sellerKey,
            store: store,
            seller: seller,
            returnWindowDays: returnWindowDays,
            warrantyAmount: warrantyAmount,
            warrantyUnit: warrantyUnit,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String storeKey,
            Value<String> sellerKey = const Value.absent(),
            required String store,
            Value<String> seller = const Value.absent(),
            Value<int?> returnWindowDays = const Value.absent(),
            Value<int?> warrantyAmount = const Value.absent(),
            Value<String?> warrantyUnit = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              StorePoliciesCompanion.insert(
            storeKey: storeKey,
            sellerKey: sellerKey,
            store: store,
            seller: seller,
            returnWindowDays: returnWindowDays,
            warrantyAmount: warrantyAmount,
            warrantyUnit: warrantyUnit,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$StorePoliciesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $StorePoliciesTable,
    StorePolicyRow,
    $$StorePoliciesTableFilterComposer,
    $$StorePoliciesTableOrderingComposer,
    $$StorePoliciesTableAnnotationComposer,
    $$StorePoliciesTableCreateCompanionBuilder,
    $$StorePoliciesTableUpdateCompanionBuilder,
    (
      StorePolicyRow,
      BaseReferences<_$AppDatabase, $StorePoliciesTable, StorePolicyRow>
    ),
    StorePolicyRow,
    PrefetchHooks Function()>;
typedef $$ReceiptFindingsTableCreateCompanionBuilder = ReceiptFindingsCompanion
    Function({
  Value<int> id,
  required DateTime observedAt,
  Value<String> store,
  required int parserVersion,
  required int itemCount,
  required int itemsWithPrice,
  required int itemsWithReturnBy,
  required int itemsWithWarranty,
  required int sellerCount,
  required bool hasDate,
  required bool hasOrderNumber,
  required bool holiday,
  Value<int?> printedWindowDays,
  Value<int?> printedWarrantyAmount,
  Value<String?> printedWarrantyUnit,
  Value<int?> suggestedWindowDays,
  required String suggestedWindowSource,
  Value<int?> savedWindowDays,
  Value<int?> savedWarrantyAmount,
  Value<String?> savedWarrantyUnit,
});
typedef $$ReceiptFindingsTableUpdateCompanionBuilder = ReceiptFindingsCompanion
    Function({
  Value<int> id,
  Value<DateTime> observedAt,
  Value<String> store,
  Value<int> parserVersion,
  Value<int> itemCount,
  Value<int> itemsWithPrice,
  Value<int> itemsWithReturnBy,
  Value<int> itemsWithWarranty,
  Value<int> sellerCount,
  Value<bool> hasDate,
  Value<bool> hasOrderNumber,
  Value<bool> holiday,
  Value<int?> printedWindowDays,
  Value<int?> printedWarrantyAmount,
  Value<String?> printedWarrantyUnit,
  Value<int?> suggestedWindowDays,
  Value<String> suggestedWindowSource,
  Value<int?> savedWindowDays,
  Value<int?> savedWarrantyAmount,
  Value<String?> savedWarrantyUnit,
});

class $$ReceiptFindingsTableFilterComposer
    extends Composer<_$AppDatabase, $ReceiptFindingsTable> {
  $$ReceiptFindingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get observedAt => $composableBuilder(
      column: $table.observedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get store => $composableBuilder(
      column: $table.store, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get parserVersion => $composableBuilder(
      column: $table.parserVersion, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get itemCount => $composableBuilder(
      column: $table.itemCount, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get itemsWithPrice => $composableBuilder(
      column: $table.itemsWithPrice,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get itemsWithReturnBy => $composableBuilder(
      column: $table.itemsWithReturnBy,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get itemsWithWarranty => $composableBuilder(
      column: $table.itemsWithWarranty,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sellerCount => $composableBuilder(
      column: $table.sellerCount, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get hasDate => $composableBuilder(
      column: $table.hasDate, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get hasOrderNumber => $composableBuilder(
      column: $table.hasOrderNumber,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get holiday => $composableBuilder(
      column: $table.holiday, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get printedWindowDays => $composableBuilder(
      column: $table.printedWindowDays,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get printedWarrantyAmount => $composableBuilder(
      column: $table.printedWarrantyAmount,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get printedWarrantyUnit => $composableBuilder(
      column: $table.printedWarrantyUnit,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get suggestedWindowDays => $composableBuilder(
      column: $table.suggestedWindowDays,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get suggestedWindowSource => $composableBuilder(
      column: $table.suggestedWindowSource,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get savedWindowDays => $composableBuilder(
      column: $table.savedWindowDays,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get savedWarrantyAmount => $composableBuilder(
      column: $table.savedWarrantyAmount,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get savedWarrantyUnit => $composableBuilder(
      column: $table.savedWarrantyUnit,
      builder: (column) => ColumnFilters(column));
}

class $$ReceiptFindingsTableOrderingComposer
    extends Composer<_$AppDatabase, $ReceiptFindingsTable> {
  $$ReceiptFindingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get observedAt => $composableBuilder(
      column: $table.observedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get store => $composableBuilder(
      column: $table.store, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get parserVersion => $composableBuilder(
      column: $table.parserVersion,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get itemCount => $composableBuilder(
      column: $table.itemCount, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get itemsWithPrice => $composableBuilder(
      column: $table.itemsWithPrice,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get itemsWithReturnBy => $composableBuilder(
      column: $table.itemsWithReturnBy,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get itemsWithWarranty => $composableBuilder(
      column: $table.itemsWithWarranty,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sellerCount => $composableBuilder(
      column: $table.sellerCount, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get hasDate => $composableBuilder(
      column: $table.hasDate, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get hasOrderNumber => $composableBuilder(
      column: $table.hasOrderNumber,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get holiday => $composableBuilder(
      column: $table.holiday, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get printedWindowDays => $composableBuilder(
      column: $table.printedWindowDays,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get printedWarrantyAmount => $composableBuilder(
      column: $table.printedWarrantyAmount,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get printedWarrantyUnit => $composableBuilder(
      column: $table.printedWarrantyUnit,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get suggestedWindowDays => $composableBuilder(
      column: $table.suggestedWindowDays,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get suggestedWindowSource => $composableBuilder(
      column: $table.suggestedWindowSource,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get savedWindowDays => $composableBuilder(
      column: $table.savedWindowDays,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get savedWarrantyAmount => $composableBuilder(
      column: $table.savedWarrantyAmount,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get savedWarrantyUnit => $composableBuilder(
      column: $table.savedWarrantyUnit,
      builder: (column) => ColumnOrderings(column));
}

class $$ReceiptFindingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ReceiptFindingsTable> {
  $$ReceiptFindingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get observedAt => $composableBuilder(
      column: $table.observedAt, builder: (column) => column);

  GeneratedColumn<String> get store =>
      $composableBuilder(column: $table.store, builder: (column) => column);

  GeneratedColumn<int> get parserVersion => $composableBuilder(
      column: $table.parserVersion, builder: (column) => column);

  GeneratedColumn<int> get itemCount =>
      $composableBuilder(column: $table.itemCount, builder: (column) => column);

  GeneratedColumn<int> get itemsWithPrice => $composableBuilder(
      column: $table.itemsWithPrice, builder: (column) => column);

  GeneratedColumn<int> get itemsWithReturnBy => $composableBuilder(
      column: $table.itemsWithReturnBy, builder: (column) => column);

  GeneratedColumn<int> get itemsWithWarranty => $composableBuilder(
      column: $table.itemsWithWarranty, builder: (column) => column);

  GeneratedColumn<int> get sellerCount => $composableBuilder(
      column: $table.sellerCount, builder: (column) => column);

  GeneratedColumn<bool> get hasDate =>
      $composableBuilder(column: $table.hasDate, builder: (column) => column);

  GeneratedColumn<bool> get hasOrderNumber => $composableBuilder(
      column: $table.hasOrderNumber, builder: (column) => column);

  GeneratedColumn<bool> get holiday =>
      $composableBuilder(column: $table.holiday, builder: (column) => column);

  GeneratedColumn<int> get printedWindowDays => $composableBuilder(
      column: $table.printedWindowDays, builder: (column) => column);

  GeneratedColumn<int> get printedWarrantyAmount => $composableBuilder(
      column: $table.printedWarrantyAmount, builder: (column) => column);

  GeneratedColumn<String> get printedWarrantyUnit => $composableBuilder(
      column: $table.printedWarrantyUnit, builder: (column) => column);

  GeneratedColumn<int> get suggestedWindowDays => $composableBuilder(
      column: $table.suggestedWindowDays, builder: (column) => column);

  GeneratedColumn<String> get suggestedWindowSource => $composableBuilder(
      column: $table.suggestedWindowSource, builder: (column) => column);

  GeneratedColumn<int> get savedWindowDays => $composableBuilder(
      column: $table.savedWindowDays, builder: (column) => column);

  GeneratedColumn<int> get savedWarrantyAmount => $composableBuilder(
      column: $table.savedWarrantyAmount, builder: (column) => column);

  GeneratedColumn<String> get savedWarrantyUnit => $composableBuilder(
      column: $table.savedWarrantyUnit, builder: (column) => column);
}

class $$ReceiptFindingsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $ReceiptFindingsTable,
    ReceiptFindingRow,
    $$ReceiptFindingsTableFilterComposer,
    $$ReceiptFindingsTableOrderingComposer,
    $$ReceiptFindingsTableAnnotationComposer,
    $$ReceiptFindingsTableCreateCompanionBuilder,
    $$ReceiptFindingsTableUpdateCompanionBuilder,
    (
      ReceiptFindingRow,
      BaseReferences<_$AppDatabase, $ReceiptFindingsTable, ReceiptFindingRow>
    ),
    ReceiptFindingRow,
    PrefetchHooks Function()> {
  $$ReceiptFindingsTableTableManager(
      _$AppDatabase db, $ReceiptFindingsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReceiptFindingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ReceiptFindingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ReceiptFindingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<DateTime> observedAt = const Value.absent(),
            Value<String> store = const Value.absent(),
            Value<int> parserVersion = const Value.absent(),
            Value<int> itemCount = const Value.absent(),
            Value<int> itemsWithPrice = const Value.absent(),
            Value<int> itemsWithReturnBy = const Value.absent(),
            Value<int> itemsWithWarranty = const Value.absent(),
            Value<int> sellerCount = const Value.absent(),
            Value<bool> hasDate = const Value.absent(),
            Value<bool> hasOrderNumber = const Value.absent(),
            Value<bool> holiday = const Value.absent(),
            Value<int?> printedWindowDays = const Value.absent(),
            Value<int?> printedWarrantyAmount = const Value.absent(),
            Value<String?> printedWarrantyUnit = const Value.absent(),
            Value<int?> suggestedWindowDays = const Value.absent(),
            Value<String> suggestedWindowSource = const Value.absent(),
            Value<int?> savedWindowDays = const Value.absent(),
            Value<int?> savedWarrantyAmount = const Value.absent(),
            Value<String?> savedWarrantyUnit = const Value.absent(),
          }) =>
              ReceiptFindingsCompanion(
            id: id,
            observedAt: observedAt,
            store: store,
            parserVersion: parserVersion,
            itemCount: itemCount,
            itemsWithPrice: itemsWithPrice,
            itemsWithReturnBy: itemsWithReturnBy,
            itemsWithWarranty: itemsWithWarranty,
            sellerCount: sellerCount,
            hasDate: hasDate,
            hasOrderNumber: hasOrderNumber,
            holiday: holiday,
            printedWindowDays: printedWindowDays,
            printedWarrantyAmount: printedWarrantyAmount,
            printedWarrantyUnit: printedWarrantyUnit,
            suggestedWindowDays: suggestedWindowDays,
            suggestedWindowSource: suggestedWindowSource,
            savedWindowDays: savedWindowDays,
            savedWarrantyAmount: savedWarrantyAmount,
            savedWarrantyUnit: savedWarrantyUnit,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required DateTime observedAt,
            Value<String> store = const Value.absent(),
            required int parserVersion,
            required int itemCount,
            required int itemsWithPrice,
            required int itemsWithReturnBy,
            required int itemsWithWarranty,
            required int sellerCount,
            required bool hasDate,
            required bool hasOrderNumber,
            required bool holiday,
            Value<int?> printedWindowDays = const Value.absent(),
            Value<int?> printedWarrantyAmount = const Value.absent(),
            Value<String?> printedWarrantyUnit = const Value.absent(),
            Value<int?> suggestedWindowDays = const Value.absent(),
            required String suggestedWindowSource,
            Value<int?> savedWindowDays = const Value.absent(),
            Value<int?> savedWarrantyAmount = const Value.absent(),
            Value<String?> savedWarrantyUnit = const Value.absent(),
          }) =>
              ReceiptFindingsCompanion.insert(
            id: id,
            observedAt: observedAt,
            store: store,
            parserVersion: parserVersion,
            itemCount: itemCount,
            itemsWithPrice: itemsWithPrice,
            itemsWithReturnBy: itemsWithReturnBy,
            itemsWithWarranty: itemsWithWarranty,
            sellerCount: sellerCount,
            hasDate: hasDate,
            hasOrderNumber: hasOrderNumber,
            holiday: holiday,
            printedWindowDays: printedWindowDays,
            printedWarrantyAmount: printedWarrantyAmount,
            printedWarrantyUnit: printedWarrantyUnit,
            suggestedWindowDays: suggestedWindowDays,
            suggestedWindowSource: suggestedWindowSource,
            savedWindowDays: savedWindowDays,
            savedWarrantyAmount: savedWarrantyAmount,
            savedWarrantyUnit: savedWarrantyUnit,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$ReceiptFindingsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $ReceiptFindingsTable,
    ReceiptFindingRow,
    $$ReceiptFindingsTableFilterComposer,
    $$ReceiptFindingsTableOrderingComposer,
    $$ReceiptFindingsTableAnnotationComposer,
    $$ReceiptFindingsTableCreateCompanionBuilder,
    $$ReceiptFindingsTableUpdateCompanionBuilder,
    (
      ReceiptFindingRow,
      BaseReferences<_$AppDatabase, $ReceiptFindingsTable, ReceiptFindingRow>
    ),
    ReceiptFindingRow,
    PrefetchHooks Function()>;
typedef $$SuggestionDismissalsTableCreateCompanionBuilder
    = SuggestionDismissalsCompanion Function({
  required String storeKey,
  required String field,
  required String value,
  Value<int> rowid,
});
typedef $$SuggestionDismissalsTableUpdateCompanionBuilder
    = SuggestionDismissalsCompanion Function({
  Value<String> storeKey,
  Value<String> field,
  Value<String> value,
  Value<int> rowid,
});

class $$SuggestionDismissalsTableFilterComposer
    extends Composer<_$AppDatabase, $SuggestionDismissalsTable> {
  $$SuggestionDismissalsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get storeKey => $composableBuilder(
      column: $table.storeKey, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get field => $composableBuilder(
      column: $table.field, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get value => $composableBuilder(
      column: $table.value, builder: (column) => ColumnFilters(column));
}

class $$SuggestionDismissalsTableOrderingComposer
    extends Composer<_$AppDatabase, $SuggestionDismissalsTable> {
  $$SuggestionDismissalsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get storeKey => $composableBuilder(
      column: $table.storeKey, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get field => $composableBuilder(
      column: $table.field, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get value => $composableBuilder(
      column: $table.value, builder: (column) => ColumnOrderings(column));
}

class $$SuggestionDismissalsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SuggestionDismissalsTable> {
  $$SuggestionDismissalsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get storeKey =>
      $composableBuilder(column: $table.storeKey, builder: (column) => column);

  GeneratedColumn<String> get field =>
      $composableBuilder(column: $table.field, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$SuggestionDismissalsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $SuggestionDismissalsTable,
    SuggestionDismissalRow,
    $$SuggestionDismissalsTableFilterComposer,
    $$SuggestionDismissalsTableOrderingComposer,
    $$SuggestionDismissalsTableAnnotationComposer,
    $$SuggestionDismissalsTableCreateCompanionBuilder,
    $$SuggestionDismissalsTableUpdateCompanionBuilder,
    (
      SuggestionDismissalRow,
      BaseReferences<_$AppDatabase, $SuggestionDismissalsTable,
          SuggestionDismissalRow>
    ),
    SuggestionDismissalRow,
    PrefetchHooks Function()> {
  $$SuggestionDismissalsTableTableManager(
      _$AppDatabase db, $SuggestionDismissalsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SuggestionDismissalsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SuggestionDismissalsTableOrderingComposer(
                  $db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SuggestionDismissalsTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> storeKey = const Value.absent(),
            Value<String> field = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              SuggestionDismissalsCompanion(
            storeKey: storeKey,
            field: field,
            value: value,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String storeKey,
            required String field,
            required String value,
            Value<int> rowid = const Value.absent(),
          }) =>
              SuggestionDismissalsCompanion.insert(
            storeKey: storeKey,
            field: field,
            value: value,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$SuggestionDismissalsTableProcessedTableManager
    = ProcessedTableManager<
        _$AppDatabase,
        $SuggestionDismissalsTable,
        SuggestionDismissalRow,
        $$SuggestionDismissalsTableFilterComposer,
        $$SuggestionDismissalsTableOrderingComposer,
        $$SuggestionDismissalsTableAnnotationComposer,
        $$SuggestionDismissalsTableCreateCompanionBuilder,
        $$SuggestionDismissalsTableUpdateCompanionBuilder,
        (
          SuggestionDismissalRow,
          BaseReferences<_$AppDatabase, $SuggestionDismissalsTable,
              SuggestionDismissalRow>
        ),
        SuggestionDismissalRow,
        PrefetchHooks Function()>;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$DayPlansTableTableManager get dayPlans =>
      $$DayPlansTableTableManager(_db, _db.dayPlans);
  $$TasksTableTableManager get tasks =>
      $$TasksTableTableManager(_db, _db.tasks);
  $$PlanTemplatesTableTableManager get planTemplates =>
      $$PlanTemplatesTableTableManager(_db, _db.planTemplates);
  $$TemplateActiveDaysTableTableManager get templateActiveDays =>
      $$TemplateActiveDaysTableTableManager(_db, _db.templateActiveDays);
  $$TemplateTasksTableTableManager get templateTasks =>
      $$TemplateTasksTableTableManager(_db, _db.templateTasks);
  $$PreferencesTableTableManager get preferences =>
      $$PreferencesTableTableManager(_db, _db.preferences);
  $$TodoItemsTableTableManager get todoItems =>
      $$TodoItemsTableTableManager(_db, _db.todoItems);
  $$PurchasesTableTableManager get purchases =>
      $$PurchasesTableTableManager(_db, _db.purchases);
  $$StorePoliciesTableTableManager get storePolicies =>
      $$StorePoliciesTableTableManager(_db, _db.storePolicies);
  $$ReceiptFindingsTableTableManager get receiptFindings =>
      $$ReceiptFindingsTableTableManager(_db, _db.receiptFindings);
  $$SuggestionDismissalsTableTableManager get suggestionDismissals =>
      $$SuggestionDismissalsTableTableManager(_db, _db.suggestionDismissals);
}
