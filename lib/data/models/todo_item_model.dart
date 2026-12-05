import 'package:flutter/foundation.dart';

import 'package:chronosky/domain/repeat_days.dart';

/// Type of todo item.
enum TodoItemType { note, timer, list, alarm }

/// Represents a single item in a checklist.
@immutable
class ChecklistItem {
  final String text;
  final bool done;

  const ChecklistItem({
    required this.text,
    this.done = false,
  });

  ChecklistItem copyWith({
    String? text,
    bool? done,
  }) {
    return ChecklistItem(
      text: text ?? this.text,
      done: done ?? this.done,
    );
  }

  Map<String, dynamic> toJson() => {
        'text': text,
        'done': done,
      };

  factory ChecklistItem.fromJson(Map<String, dynamic> json) {
    return ChecklistItem(
      text: json['text'] as String,
      done: json['done'] as bool,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ChecklistItem &&
          runtimeType == other.runtimeType &&
          text == other.text &&
          done == other.done;

  @override
  int get hashCode => text.hashCode ^ done.hashCode;
}

/// Core domain model representing a standalone todo item.
@immutable
class TodoItem {
  final String id;
  final String title;
  final String description;
  final bool completed;
  final DateTime createdAt;

  /// Last modification time. Falls back to [createdAt] for never-edited items.
  final DateTime updatedAt;
  final TodoItemType itemType;
  final int durationMinutes;
  final List<ChecklistItem> checklist;
  final String audioFilePath;

  /// Wall-clock moment an alarm item should fire. Null for non-alarm items.
  final DateTime? scheduledAt;

  /// Whether an alarm is armed. One-shot alarms flip to false after firing.
  final bool enabled;

  /// Sample content, hidden when the demo-data switch is off.
  ///
  /// Demo items are never scheduled with the OS, so a sample alarm cannot
  /// actually go off on the user's phone.
  final bool isDemo;

  /// v14: the weekdays an alarm repeats on ([RepeatDays.mask]); 0 for a
  /// one-shot alarm. For a repeating alarm [scheduledAt] is the anchor: its
  /// time of day is when it rings, and it never switches itself off.
  final int repeatDays;

  /// v14: when a running timer reaches zero, or null when it is not running.
  /// Persisted so the timer rings with the app closed and shows the right
  /// time when reopened.
  final DateTime? timerEndsAt;

  /// v14: seconds left on a paused timer, or null when not paused.
  final int? timerRemainingSeconds;

  /// The repeat days as a value.
  RepeatDays get repeat => RepeatDays.fromStored(repeatDays);

  /// Whether this is a repeating alarm.
  bool get repeats => repeatDays != 0;

  /// Whether this timer is counting down.
  bool get timerRunning => timerEndsAt != null;

  TodoItem({
    required this.id,
    required this.title,
    this.description = '',
    this.completed = false,
    required this.createdAt,
    DateTime? updatedAt,
    this.itemType = TodoItemType.note,
    this.durationMinutes = 0,
    this.checklist = const [],
    this.audioFilePath = '',
    this.scheduledAt,
    this.enabled = true,
    this.isDemo = false,
    this.repeatDays = 0,
    this.timerEndsAt,
    this.timerRemainingSeconds,
  }) : updatedAt = updatedAt ?? createdAt {
    assert(title.isNotEmpty && title.length <= 200,
        'Title must be 1-200 characters',);
  }

  TodoItem copyWith({
    String? id,
    String? title,
    String? description,
    bool? completed,
    DateTime? createdAt,
    DateTime? updatedAt,
    TodoItemType? itemType,
    int? durationMinutes,
    List<ChecklistItem>? checklist,
    String? audioFilePath,
    DateTime? scheduledAt,
    bool? enabled,
    bool? isDemo,
    int? repeatDays,
    DateTime? timerEndsAt,
    int? timerRemainingSeconds,
    bool clearTimer = false,
  }) {
    return TodoItem(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      completed: completed ?? this.completed,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      itemType: itemType ?? this.itemType,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      checklist: checklist ?? this.checklist,
      audioFilePath: audioFilePath ?? this.audioFilePath,
      scheduledAt: scheduledAt ?? this.scheduledAt,
      enabled: enabled ?? this.enabled,
      isDemo: isDemo ?? this.isDemo,
      repeatDays: repeatDays ?? this.repeatDays,
      // A timer is in exactly one state: running, paused, or reset (both
      // null). [clearTimer] resets; setting one field clears the other.
      timerEndsAt: clearTimer || timerRemainingSeconds != null
          ? null
          : timerEndsAt ?? this.timerEndsAt,
      timerRemainingSeconds: clearTimer || timerEndsAt != null
          ? null
          : timerRemainingSeconds ?? this.timerRemainingSeconds,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'completed': completed,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'itemType': itemType.name,
        'durationMinutes': durationMinutes,
        'checklist': checklist.map((i) => i.toJson()).toList(),
        'audioFilePath': audioFilePath,
        'scheduledAt': scheduledAt?.toIso8601String(),
        'enabled': enabled,
        'isDemo': isDemo,
        'repeatDays': repeatDays,
        'timerEndsAt': timerEndsAt?.toIso8601String(),
        'timerRemainingSeconds': timerRemainingSeconds,
      };

  factory TodoItem.fromJson(Map<String, dynamic> json) {
    return TodoItem(
      id: json['id'] as String,
      title: json['title'] as String,
      description: (json['description'] ?? '') as String,
      completed: (json['completed'] ?? false) as bool,
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : DateTime.now(),
      updatedAt: json['updatedAt'] != null
          ? DateTime.parse(json['updatedAt'] as String)
          : null,
      itemType: TodoItemType.values.firstWhere(
        (e) => e.name == json['itemType'],
        orElse: () => TodoItemType.note,
      ),
      durationMinutes: (json['durationMinutes'] ?? 0) as int,
      checklist: List<ChecklistItem>.unmodifiable(
        (json['checklist'] as List?)?.map(
                (i) => ChecklistItem.fromJson(i as Map<String, dynamic>),) ??
            const [],
      ),
      audioFilePath: (json['audioFilePath'] ?? '') as String,
      scheduledAt: json['scheduledAt'] != null
          ? DateTime.parse(json['scheduledAt'] as String)
          : null,
      enabled: (json['enabled'] ?? true) as bool,
      isDemo: (json['isDemo'] ?? false) as bool,
      repeatDays: (json['repeatDays'] ?? 0) as int,
      timerEndsAt: json['timerEndsAt'] != null
          ? DateTime.parse(json['timerEndsAt'] as String)
          : null,
      timerRemainingSeconds: json['timerRemainingSeconds'] as int?,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TodoItem &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          title == other.title &&
          description == other.description &&
          completed == other.completed &&
          createdAt == other.createdAt &&
          updatedAt == other.updatedAt &&
          itemType == other.itemType &&
          durationMinutes == other.durationMinutes &&
          listEquals(checklist, other.checklist) &&
          audioFilePath == other.audioFilePath &&
          scheduledAt == other.scheduledAt &&
          enabled == other.enabled &&
          isDemo == other.isDemo &&
          repeatDays == other.repeatDays &&
          timerEndsAt == other.timerEndsAt &&
          timerRemainingSeconds == other.timerRemainingSeconds;

  // Object.hashAll over the checklist to match the listEquals in operator ==;
  // List.hashCode is identity-based. See the note on DayPlan.hashCode.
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
        Object.hashAll(checklist),
        audioFilePath,
        scheduledAt,
        enabled,
        isDemo,
        repeatDays,
        timerEndsAt,
        timerRemainingSeconds,
      );
}
