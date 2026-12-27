import 'dart:convert';
import 'package:drift/drift.dart';

import 'package:chronosky/core/result.dart';
import 'package:chronosky/persistence/db_guard.dart';
import 'package:chronosky/features/workspace/data/todo_item_model.dart' as domain;
import 'package:chronosky/persistence/local/app_database.dart';
import 'package:chronosky/persistence/local/daos/todo_item_dao.dart';
import 'package:chronosky/features/workspace/data/todo_repository.dart';

/// Drift-backed implementation of [TodoRepository].
class LocalTodoRepository implements TodoRepository {
  final TodoItemDao _todoItemDao;

  LocalTodoRepository(this._todoItemDao);

  @override
  Stream<List<domain.TodoItem>> watchTodos() {
    return _todoItemDao
        .watchAllTodos()
        .map((list) => list.map(_dbTodoToModel).toList());
  }

  @override
  Stream<List<domain.TodoItem>> watchByType(domain.TodoItemType type) {
    return _todoItemDao
        .watchByType(type.name)
        .map((list) => list.map(_dbTodoToModel).toList());
  }

  @override
  Future<Result<void>> addTodo(domain.TodoItem todo) {
    return guardDb(() async {
      // Validate title 1-200 chars as per Task 5.4
      if (todo.title.isEmpty || todo.title.length > 200) {
        throw Exception('Invalid title length');
      }

      await _todoItemDao.insertTodo(_modelTodoToCompanion(todo));
    });
  }

  @override
  Future<Result<void>> updateTodo(domain.TodoItem todo) {
    return guardDb(() async {
      await _todoItemDao.db
          .update(_todoItemDao.todoItems)
          .replace(_modelTodoToDataClass(todo));
    });
  }

  @override
  Future<Result<void>> deleteTodo(String id) {
    return guardDb(() async {
      await _todoItemDao.deleteTodoById(id);
    });
  }

  // ── Mappers ───────────────────────────────────

  domain.TodoItem _dbTodoToModel(TodoItem dbTodo) {
    List<dynamic> decodedChecklist = [];
    if (dbTodo.checklistJson.isNotEmpty) {
      try {
        decodedChecklist = jsonDecode(dbTodo.checklistJson) as List<dynamic>;
      } catch (e) {
        // Fallback to empty if corrupted
        decodedChecklist = [];
      }
    }
    return domain.TodoItem(
      id: dbTodo.id,
      title: dbTodo.title,
      description: dbTodo.description,
      completed: dbTodo.completed,
      createdAt: dbTodo.createdAt,
      updatedAt: dbTodo.updatedAt,
      itemType: domain.TodoItemType.values.firstWhere(
        (e) => e.name == dbTodo.itemType,
        orElse: () => domain.TodoItemType.note,
      ),
      durationMinutes: dbTodo.durationMinutes,
      checklist: decodedChecklist
          .map((i) => domain.ChecklistItem.fromJson(i as Map<String, dynamic>))
          .toList(),
      audioFilePath: dbTodo.audioFilePath,
      scheduledAt: dbTodo.scheduledAt,
      enabled: dbTodo.enabled,
      isDemo: dbTodo.isDemo,
      repeatDays: dbTodo.repeatDays,
      timerEndsAt: dbTodo.timerEndsAt,
      timerRemainingSeconds: dbTodo.timerRemainingSeconds,
    );
  }

  TodoItemsCompanion _modelTodoToCompanion(domain.TodoItem todo) {
    return TodoItemsCompanion.insert(
      id: todo.id,
      title: todo.title,
      description: Value(todo.description),
      completed: Value(todo.completed),
      createdAt: Value(todo.createdAt),
      updatedAt: Value(todo.updatedAt),
      itemType: Value(todo.itemType.name),
      durationMinutes: Value(todo.durationMinutes),
      checklistJson:
          Value(jsonEncode(todo.checklist.map((i) => i.toJson()).toList())),
      audioFilePath: Value(todo.audioFilePath),
      scheduledAt: Value(todo.scheduledAt),
      enabled: Value(todo.enabled),
      isDemo: Value(todo.isDemo),
      repeatDays: Value(todo.repeatDays),
      timerEndsAt: Value(todo.timerEndsAt),
      timerRemainingSeconds: Value(todo.timerRemainingSeconds),
    );
  }

  TodoItem _modelTodoToDataClass(domain.TodoItem todo) {
    return TodoItem(
      id: todo.id,
      title: todo.title,
      description: todo.description,
      completed: todo.completed,
      createdAt: todo.createdAt,
      updatedAt: todo.updatedAt,
      itemType: todo.itemType.name,
      durationMinutes: todo.durationMinutes,
      checklistJson: jsonEncode(todo.checklist.map((i) => i.toJson()).toList()),
      audioFilePath: todo.audioFilePath,
      scheduledAt: todo.scheduledAt,
      enabled: todo.enabled,
      isDemo: todo.isDemo,
      repeatDays: todo.repeatDays,
      timerEndsAt: todo.timerEndsAt,
      timerRemainingSeconds: todo.timerRemainingSeconds,
    );
  }
}
