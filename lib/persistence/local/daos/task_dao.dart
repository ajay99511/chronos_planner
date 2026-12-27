import 'package:drift/drift.dart';

import 'package:chronosky/persistence/local/app_database.dart';
import 'package:chronosky/persistence/local/tables.dart';

part 'task_dao.g.dart';

@DriftAccessor(tables: [Tasks])
class TaskDao extends DatabaseAccessor<AppDatabase> with _$TaskDaoMixin {
  TaskDao(super.db);

  /// Get all tasks for a specific day plan.
  Future<List<Task>> getTasksForDay(String dayPlanId) {
    return (select(tasks)..where((t) => t.dayPlanId.equals(dayPlanId))).get();
  }

  /// Get tasks for several day plans in one query, ordered by start time.
  ///
  /// The schedule loads a whole rolling window at once, so reading it one day
  /// at a time is the N+1 pattern. Callers group the result by `dayPlanId`;
  /// the ordering holds within each group.
  Future<List<Task>> getTasksForDays(List<String> dayPlanIds) {
    if (dayPlanIds.isEmpty) return Future.value(const []);
    return (select(tasks)
          ..where((t) => t.dayPlanId.isIn(dayPlanIds))
          ..orderBy([(t) => OrderingTerm.asc(t.startTime)]))
        .get();
  }

  /// Insert a single task. Upserts on id so a retried write cannot fail with
  /// a UNIQUE violation and abort the surrounding transaction.
  Future<void> insertTask(TasksCompanion task) {
    return into(tasks).insertOnConflictUpdate(task);
  }

  /// Insert multiple tasks at once (within a transaction), upserting on id.
  Future<void> insertTasks(List<TasksCompanion> taskList) {
    return batch((b) => b.insertAllOnConflictUpdate(tasks, taskList));
  }

  /// Update a task by its id.
  Future<void> updateTask(String taskId, TasksCompanion updates) {
    return (update(tasks)..where((t) => t.id.equals(taskId))).write(updates);
  }

  /// Delete a single task.
  Future<int> deleteTaskById(String taskId) {
    return (delete(tasks)..where((t) => t.id.equals(taskId))).go();
  }

  /// Watches every task whose owning day plan falls in `[from, to)`, paired
  /// with the date and id of that day.
  ///
  /// Reactive rather than a one-shot read because the OS notification
  /// schedule has to follow every write — an add, an edit, a completion, a
  /// deletion, a plan being applied, a recurring template auto-applying. A
  /// caller that recomputed only when it remembered to would silently drift
  /// out of step with what the user sees, which is exactly what
  /// `ScheduledNotifier.sync`'s wholesale replacement exists to prevent.
  ///
  /// [readsFrom] names both tables, so an emission follows a change to either.
  /// The window is bound at subscription, so a caller that must follow the
  /// calendar past midnight has to re-subscribe; `NotificationCoordinator`
  /// does that in `refresh()`.
  Stream<List<({String planId, DateTime date, Task task})>> watchTasksBetween(
    DateTime from,
    DateTime to,
  ) {
    return customSelect(
      'SELECT t.*, d.date AS plan_date, d.id AS plan_id FROM tasks t '
      'INNER JOIN day_plans d ON t.day_plan_id = d.id '
      'WHERE d.date >= ? AND d.date < ? '
      'ORDER BY d.date ASC, t.start_time ASC',
      variables: [
        Variable.withDateTime(from),
        Variable.withDateTime(to),
      ],
      readsFrom: {tasks, attachedDatabase.dayPlans},
    ).watch().map(
          (rows) => [
            for (final row in rows)
              (
                planId: row.read<String>('plan_id'),
                date: row.read<DateTime>('plan_date'),
                task: tasks.map(row.data),
              ),
          ],
        );
  }

  /// Returns all tasks whose owning day plan falls on or after [since],
  /// joined across the `day_plans` table by date.
  ///
  /// Used by the analytics/intelligence layer to derive energy peaks and
  /// other history-based insights. A raw join is used so this DAO does not
  /// need a generated accessor for [DayPlans].
  Future<List<Task>> getTasksSince(DateTime since) async {
    final rows = await customSelect(
      'SELECT t.* FROM tasks t '
      'INNER JOIN day_plans d ON t.day_plan_id = d.id '
      'WHERE d.date >= ? '
      'ORDER BY d.date ASC, t.start_time ASC',
      variables: [Variable.withDateTime(since)],
      readsFrom: {tasks},
    ).get();
    return rows.map((row) => tasks.map(row.data)).toList();
  }
}
