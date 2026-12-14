import 'package:chronosky/features/schedule/ui/deadline_chips.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _Fixed implements ScheduleDeadlines {
  _Fixed(this.byDay);

  final Map<DateTime, List<ScheduleDeadline>> byDay;

  @override
  List<ScheduleDeadline> on(DateTime date) =>
      byDay[DateTime(date.year, date.month, date.day)] ?? const [];
}

/// The schedule's read-only deadline chips.
void main() {
  final day = DateTime(2026, 12, 31);
  const headphones = ScheduleDeadline(
    id: 'p1-return',
    title: 'Noise-cancelling over-ear headphones with a very long name',
    kind: ScheduleDeadlineKind.returnBy,
  );
  const blender = ScheduleDeadline(
    id: 'p2-warranty',
    title: 'Blender',
    kind: ScheduleDeadlineKind.warrantyEnds,
  );

  Future<void> pump(
    WidgetTester tester, {
    ScheduleDeadlines? source,
    Size size = const Size(411, 300),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final chips = MediaQuery(
      data: MediaQueryData(
        size: size,
        textScaler: TextScaler.linear(textScale),
      ),
      child: Scaffold(body: DeadlineChips(date: day)),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: source == null
            ? chips
            : Provider<ScheduleDeadlines>.value(value: source, child: chips),
      ),
    );
  }

  testWidgets("shows the day's deadlines as labelled chips", (tester) async {
    await pump(
      tester,
      source: _Fixed({
        day: [headphones, blender],
      }),
    );
    expect(find.byKey(const Key('deadline-chip-p1-return')), findsOneWidget);
    expect(find.text('Warranty ending: Blender'), findsOneWidget);
  });

  testWidgets('nothing on a day without deadlines', (tester) async {
    await pump(tester, source: _Fixed({}));
    expect(find.byType(Wrap), findsNothing);
  });

  testWidgets('nothing, and no error, when no source is registered',
      (tester) async {
    await pump(tester);
    expect(tester.takeException(), isNull);
    expect(find.byType(Wrap), findsNothing);
  });

  testWidgets('a long name ellipsizes on a narrow phone at a large text scale',
      (tester) async {
    await pump(
      tester,
      source: _Fixed({
        day: [headphones, blender],
      }),
      size: const Size(320, 300),
      textScale: 1.5,
    );
    expect(tester.takeException(), isNull);
  });
}
