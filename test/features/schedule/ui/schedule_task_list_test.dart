import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/features/schedule/ui/schedule_task_list.dart';
import 'package:chronosky/features/schedule/ui/task_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/mocks.dart';

void main() {
  Future<void> pump(WidgetTester tester, TaskCardViewMode mode) async {
    final actions = TaskActions(
      onToggle: (_) {},
      onDelete: (_) {},
      onEdit: (_) {},
      onDuplicate: (_) {},
      onTap: (_) {},
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: TaskListArea(
            tasks: [
              taskFixture(id: 'a', title: 'Design review'),
              taskFixture(
                id: 'b',
                title: 'Client call',
                startTime: '10:30',
                endTime: '11:30',
              ),
              taskFixture(
                id: 'c',
                title: 'Lunch',
                startTime: '12:00',
                endTime: '13:00',
              ),
            ],
            dayLabel: 'Wednesday',
            viewMode: mode,
            actions: actions,
            onSwipe: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final mode in [TaskCardViewMode.card, TaskCardViewMode.list]) {
    testWidgets('a double-booked task says so on the schedule (${mode.name})',
        (tester) async {
      await pump(tester, mode);
      // 09:00-11:00 and 10:30-11:30 clash; lunch does not.
      expect(find.byKey(const Key('task-overlap')), findsNWidgets(2));
      final lunch = find.ancestor(
        of: find.text('Lunch'),
        matching: find.byType(TaskCard),
      );
      expect(
        find.descendant(
          of: lunch,
          matching: find.byKey(const Key('task-overlap')),
        ),
        findsNothing,
      );
    });
  }
}
