import 'package:chronosky/core/result.dart';
import 'package:chronosky/features/workspace/data/todo_item_model.dart';
import 'package:chronosky/features/workspace/state/todo_provider.dart';
import 'package:chronosky/features/timers/ui/timer_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';

import '../../../helpers/mocks.dart';

/// A timer survives the app closing: its run state is on the item, so the
/// screen picks up where it was left and every change is saved for the OS
/// to arm.
void main() {
  setUpAll(registerCommonFallbacks);

  TodoItem tea({DateTime? endsAt, int? paused}) => TodoItem(
        id: 'tea',
        title: 'Tea',
        createdAt: DateTime(2026, 1, 1),
        itemType: TodoItemType.timer,
        durationMinutes: 4,
        timerEndsAt: endsAt,
        timerRemainingSeconds: paused,
      );

  Future<MockTodoRepository> pump(WidgetTester tester, TodoItem timer) async {
    final repo = MockTodoRepository();
    stubTodoRepoEmpty(repo);
    final prefs = MockPreferenceRepository();
    when(() => prefs.get(any())).thenAnswer((_) async => const Success(null));
    final provider = TodoProvider(repo, prefRepo: prefs);
    addTearDown(provider.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: MaterialApp(home: TimerView(timer: timer)),
      ),
    );
    await tester.pump();
    return repo;
  }

  testWidgets('a paused timer reopens at the time it was paused on',
      (tester) async {
    await pump(tester, tea(paused: 90));
    expect(find.text('01:30'), findsOneWidget);
  });

  testWidgets('a timer that ended while the app was closed shows complete',
      (tester) async {
    await pump(
      tester,
      tea(endsAt: DateTime.now().subtract(const Duration(minutes: 1))),
    );
    expect(find.text('COMPLETE'), findsOneWidget);
    expect(find.text('00:00'), findsOneWidget);
  });

  testWidgets('starting saves the end time, so the OS can ring it',
      (tester) async {
    final repo = await pump(tester, tea());
    final before = DateTime.now();

    await tester.tap(find.byIcon(Icons.play_arrow_rounded));
    await tester.pump();

    final saved =
        verify(() => repo.updateTodo(captureAny())).captured.single as TodoItem;
    expect(saved.timerEndsAt, isNotNull);
    expect(
      saved.timerEndsAt!.difference(before).inSeconds,
      inInclusiveRange(239, 241),
    );

    // Leaving the screen must not leave the periodic tick running.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('pausing saves what is left; resetting clears the run state',
      (tester) async {
    final repo = await pump(
      tester,
      tea(endsAt: DateTime.now().add(const Duration(minutes: 2))),
    );

    await tester.tap(find.byIcon(Icons.pause_rounded));
    await tester.pump();
    final paused =
        verify(() => repo.updateTodo(captureAny())).captured.single as TodoItem;
    expect(paused.timerEndsAt, isNull);
    expect(paused.timerRemainingSeconds, inInclusiveRange(118, 120));

    await tester.tap(find.byIcon(Icons.refresh_rounded));
    await tester.pump();
    final reset =
        verify(() => repo.updateTodo(captureAny())).captured.single as TodoItem;
    expect(reset.timerEndsAt, isNull);
    expect(reset.timerRemainingSeconds, isNull);
  });
}
