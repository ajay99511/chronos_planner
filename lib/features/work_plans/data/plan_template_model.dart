import 'package:flutter/foundation.dart';
import 'package:chronosky/core/result.dart';
import 'package:chronosky/features/schedule/data/task_model.dart';
import 'package:chronosky/domain/reminder_lead.dart';
import 'package:chronosky/domain/reminder_style.dart';

/// Core domain model representing a task within a template.
@immutable
class TemplateTask {
  final String id;
  final String templateId;
  final String title;
  final String startTime;
  final String endTime;
  final TaskType type;
  final TaskPriority priority;
  final TaskEnergyLevel energyLevel;
  final double estimatedCost;
  final String description;

  /// Carried onto every task this template materialises, so applying a plan
  /// keeps the reminders the user set on it once.
  final bool reminderEnabled;
  final int reminderLeadMinutes;

  /// How the reminder alerts: a notification, or an alarm that rings
  /// [reminderSound] until stopped.
  final ReminderStyle reminderStyle;

  /// The song a ringing reminder plays, as stored by `AudioStore`. Empty is
  /// the app's default ring sound. Kept while [reminderStyle] is notify, so
  /// switching back to ring restores it.
  final String reminderSound;

  /// A reminder before the task ends; see `Task.endReminderEnabled`.
  final bool endReminderEnabled;
  final int endReminderLeadMinutes;

  TemplateTask({
    required this.id,
    required this.templateId,
    required this.title,
    required this.startTime,
    required this.endTime,
    required this.type,
    this.priority = TaskPriority.medium,
    this.energyLevel = TaskEnergyLevel.medium,
    this.estimatedCost = 0.0,
    this.description = '',
    this.reminderEnabled = false,
    this.reminderLeadMinutes = defaultReminderLeadMinutes,
    this.reminderStyle = ReminderStyle.notify,
    this.reminderSound = '',
    this.endReminderEnabled = false,
    this.endReminderLeadMinutes = 0,
  }) {
    assert(
      title.isNotEmpty && title.length <= 200,
      'Title must be 1-200 characters',
    );
    final timeRegex = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');
    assert(
      timeRegex.hasMatch(startTime),
      'Invalid startTime format: $startTime',
    );
    assert(timeRegex.hasMatch(endTime), 'Invalid endTime format: $endTime');
    assert(
      estimatedCost >= 0.0 && estimatedCost.isFinite,
      'estimatedCost must be >= 0.0 and finite',
    );
    assert(
      isValidReminderLead(reminderLeadMinutes),
      'reminderLeadMinutes must be 0..$maxReminderLeadMinutes',
    );
    assert(
      isValidReminderLead(endReminderLeadMinutes),
      'endReminderLeadMinutes must be 0..$maxReminderLeadMinutes',
    );
  }

  /// Validates the same invariants as [Task.create], returning either the
  /// template task or the reason it was rejected.
  ///
  /// See [Task.create] for why this returns a [Result] rather than throwing,
  /// and why the constructor's asserts are not sufficient on their own.
  static Result<TemplateTask> create({
    required String id,
    required String templateId,
    required String title,
    required String startTime,
    required String endTime,
    required TaskType type,
    TaskPriority priority = TaskPriority.medium,
    TaskEnergyLevel energyLevel = TaskEnergyLevel.medium,
    double estimatedCost = 0.0,
    String description = '',
    bool reminderEnabled = false,
    int reminderLeadMinutes = defaultReminderLeadMinutes,
    ReminderStyle reminderStyle = ReminderStyle.notify,
    String reminderSound = '',
    bool endReminderEnabled = false,
    int endReminderLeadMinutes = 0,
  }) {
    final failure = validateTaskFields(
      title: title,
      startTime: startTime,
      endTime: endTime,
      estimatedCost: estimatedCost,
      reminderLeadMinutes: reminderLeadMinutes,
      endReminderLeadMinutes: endReminderLeadMinutes,
    );
    if (failure != null) return Failure(failure);

    return Success(
      TemplateTask(
        id: id,
        templateId: templateId,
        title: title,
        startTime: startTime,
        endTime: endTime,
        type: type,
        priority: priority,
        energyLevel: energyLevel,
        estimatedCost: estimatedCost,
        description: description,
        reminderEnabled: reminderEnabled,
        reminderLeadMinutes: reminderLeadMinutes,
        reminderStyle: reminderStyle,
        reminderSound: reminderSound,
        endReminderEnabled: endReminderEnabled,
        endReminderLeadMinutes: endReminderLeadMinutes,
      ),
    );
  }

  TemplateTask copyWith({
    String? id,
    String? templateId,
    String? title,
    String? startTime,
    String? endTime,
    TaskType? type,
    TaskPriority? priority,
    TaskEnergyLevel? energyLevel,
    double? estimatedCost,
    String? description,
    bool? reminderEnabled,
    int? reminderLeadMinutes,
    ReminderStyle? reminderStyle,
    String? reminderSound,
    bool? endReminderEnabled,
    int? endReminderLeadMinutes,
  }) {
    return TemplateTask(
      id: id ?? this.id,
      templateId: templateId ?? this.templateId,
      title: title ?? this.title,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      type: type ?? this.type,
      priority: priority ?? this.priority,
      energyLevel: energyLevel ?? this.energyLevel,
      estimatedCost: estimatedCost ?? this.estimatedCost,
      description: description ?? this.description,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      reminderLeadMinutes: reminderLeadMinutes ?? this.reminderLeadMinutes,
      reminderStyle: reminderStyle ?? this.reminderStyle,
      reminderSound: reminderSound ?? this.reminderSound,
      endReminderEnabled: endReminderEnabled ?? this.endReminderEnabled,
      endReminderLeadMinutes:
          endReminderLeadMinutes ?? this.endReminderLeadMinutes,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'templateId': templateId,
        'title': title,
        'startTime': startTime,
        'endTime': endTime,
        'type': type.name,
        'priority': priority.name,
        'energyLevel': energyLevel.name,
        'estimatedCost': estimatedCost,
        'description': description,
        'reminderEnabled': reminderEnabled,
        'reminderLeadMinutes': reminderLeadMinutes,
        'reminderStyle': reminderStyle.name,
        'reminderSound': reminderSound,
        'endReminderEnabled': endReminderEnabled,
        'endReminderLeadMinutes': endReminderLeadMinutes,
      };

  factory TemplateTask.fromJson(Map<String, dynamic> json) {
    return TemplateTask(
      id: json['id'] as String,
      templateId: json['templateId'] as String,
      title: json['title'] as String,
      startTime: json['startTime'] as String,
      endTime: json['endTime'] as String,
      type: TaskType.values.firstWhere(
        (e) => e.name == json['type'],
        orElse: () => TaskType.work,
      ),
      priority: TaskPriority.values.firstWhere(
        (e) => e.name == json['priority'],
        orElse: () => TaskPriority.medium,
      ),
      energyLevel: TaskEnergyLevel.values.firstWhere(
        (e) => e.name == (json['energyLevel'] ?? 'medium'),
        orElse: () => TaskEnergyLevel.medium,
      ),
      estimatedCost: ((json['estimatedCost'] as num?) ?? 0.0).toDouble(),
      description: (json['description'] ?? '') as String,
      reminderEnabled: (json['reminderEnabled'] ?? false) as bool,
      reminderLeadMinutes:
          (json['reminderLeadMinutes'] ?? defaultReminderLeadMinutes) as int,
      reminderStyle: ReminderStyle.fromName(json['reminderStyle'] as String?),
      reminderSound: (json['reminderSound'] ?? '') as String,
      endReminderEnabled: (json['endReminderEnabled'] ?? false) as bool,
      endReminderLeadMinutes: (json['endReminderLeadMinutes'] ?? 0) as int,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TemplateTask &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          templateId == other.templateId &&
          title == other.title &&
          startTime == other.startTime &&
          endTime == other.endTime &&
          type == other.type &&
          priority == other.priority &&
          energyLevel == other.energyLevel &&
          estimatedCost == other.estimatedCost &&
          description == other.description &&
          reminderEnabled == other.reminderEnabled &&
          reminderLeadMinutes == other.reminderLeadMinutes &&
          reminderStyle == other.reminderStyle &&
          reminderSound == other.reminderSound &&
          endReminderEnabled == other.endReminderEnabled &&
          endReminderLeadMinutes == other.endReminderLeadMinutes;

  @override
  int get hashCode =>
      id.hashCode ^
      templateId.hashCode ^
      title.hashCode ^
      startTime.hashCode ^
      endTime.hashCode ^
      type.hashCode ^
      priority.hashCode ^
      energyLevel.hashCode ^
      estimatedCost.hashCode ^
      description.hashCode ^
      reminderEnabled.hashCode ^
      reminderLeadMinutes.hashCode ^
      reminderStyle.hashCode ^
      reminderSound.hashCode ^
      endReminderEnabled.hashCode ^
      endReminderLeadMinutes.hashCode;
}

/// Reusable template for creating recurring day plans.
@immutable
class PlanTemplate {
  final String id;
  final String name;
  final String description;
  final List<TemplateTask> tasks;
  final List<int> activeDays;

  /// Sample content, hidden when the demo-data switch is off.
  final bool isDemo;

  bool get isRecurring => activeDays.isNotEmpty;

  const PlanTemplate({
    required this.id,
    required this.name,
    required this.description,
    required this.tasks,
    this.activeDays = const [],
    this.isDemo = false,
  });

  PlanTemplate copyWith({
    String? id,
    String? name,
    String? description,
    List<TemplateTask>? tasks,
    List<int>? activeDays,
    bool? isDemo,
  }) {
    return PlanTemplate(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      tasks: tasks ?? this.tasks,
      activeDays: activeDays ?? this.activeDays,
      isDemo: isDemo ?? this.isDemo,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'tasks': tasks.map((t) => t.toJson()).toList(),
        'activeDays': activeDays,
        'isDemo': isDemo,
      };

  factory PlanTemplate.fromJson(Map<String, dynamic> json) {
    return PlanTemplate(
      id: json['id'] as String,
      name: json['name'] as String,
      description: (json['description'] ?? '') as String,
      tasks: List<TemplateTask>.unmodifiable(
        (json['tasks'] as List)
            .map((t) => TemplateTask.fromJson(t as Map<String, dynamic>)),
      ),
      activeDays: List<int>.unmodifiable(
        (json['activeDays'] as List<dynamic>?)?.map((e) => e as int) ??
            const [],
      ),
      isDemo: (json['isDemo'] ?? false) as bool,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlanTemplate &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name &&
          description == other.description &&
          listEquals(tasks, other.tasks) &&
          listEquals(activeDays, other.activeDays) &&
          isDemo == other.isDemo;

  // Both collections are compared with listEquals above, so both must be
  // hashed by content. See the note on DayPlan.hashCode.
  @override
  int get hashCode => Object.hash(
        id,
        name,
        description,
        Object.hashAll(tasks),
        Object.hashAll(activeDays),
        isDemo,
      );
}
