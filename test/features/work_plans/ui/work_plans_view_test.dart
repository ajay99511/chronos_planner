import 'package:chronosky/features/schedule/data/task_model.dart';
import 'package:chronosky/features/work_plans/data/plan_template_model.dart';
import 'package:chronosky/features/work_plans/ui/work_plans_view.dart';
import 'package:flutter_test/flutter_test.dart';

TemplateTask _task(String id, {bool reminder = false}) => TemplateTask(
      id: id,
      templateId: 'p',
      title: id,
      startTime: '09:00',
      endTime: '10:00',
      type: TaskType.work,
      reminderEnabled: reminder,
    );

void main() {
  group('planSummary', () {
    test('a one-off plan is just its size', () {
      final plan = PlanTemplate(
        id: 'p',
        name: 'Focus',
        description: '',
        tasks: [_task('a'), _task('b')],
      );
      expect(planSummary(plan), '2 tasks');
    });

    test('a repeating plan says which days, and how many reminders', () {
      final plan = PlanTemplate(
        id: 'p',
        name: 'Weekday',
        description: '',
        // Stored Monday = 0.
        activeDays: const [0, 1, 2, 3, 4],
        tasks: [_task('a', reminder: true), _task('b'), _task('c')],
      );
      expect(planSummary(plan), '3 tasks · Repeats Weekdays · 1 reminder');
    });

    test('odd days are named', () {
      final plan = PlanTemplate(
        id: 'p',
        name: 'Gym',
        description: '',
        activeDays: const [0, 2, 4],
        tasks: [_task('a', reminder: true), _task('b', reminder: true)],
      );
      expect(
        planSummary(plan),
        '2 tasks · Repeats Mon, Wed, Fri · 2 reminders',
      );
    });
  });
}
