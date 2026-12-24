import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/features/schedule/ui/week_navigator.dart';

void main() {
  test('names weeks relative to this one', () {
    expect(weekTitle(0), 'This week');
    expect(weekTitle(1), 'Next week');
    expect(weekTitle(-1), 'Last week');
    expect(weekTitle(3), 'In 3 weeks');
    expect(weekTitle(-2), '2 weeks ago');
  });

  test('gives the dates, naming the month again only when it changes', () {
    expect(weekRange(DateTime(2026, 12, 7)), 'Dec 7 – 13');
    expect(weekRange(DateTime(2026, 12, 28)), 'Dec 28 – Jan 3');
  });

  Future<List<String>> pump(WidgetTester tester, int offset) async {
    final calls = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: WeekNavigator(
            offset: offset,
            start: DateTime(2026, 12, 23),
            onPrevious: () => calls.add('previous'),
            onNext: () => calls.add('next'),
            onToday: () => calls.add('today'),
          ),
        ),
      ),
    );
    return calls;
  }

  testWidgets('pages back and forward', (tester) async {
    final calls = await pump(tester, 0);
    await tester.tap(find.byKey(const Key('week-previous')));
    await tester.tap(find.byKey(const Key('week-next')));
    expect(calls, ['previous', 'next']);
    expect(find.text('This week'), findsOneWidget);
  });

  testWidgets('offers "Today" only away from this week', (tester) async {
    await pump(tester, 0);
    expect(find.byKey(const Key('week-today')), findsNothing);

    final calls = await pump(tester, 2);
    await tester.tap(find.byKey(const Key('week-today')));
    expect(calls, ['today']);
  });
}
