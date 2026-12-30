import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/features/purchases/data/policy_length.dart';
import 'package:chronosky/features/purchases/ui/entry_fields.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    );

void main() {
  group('LengthChoices', () {
    Future<List<PolicyLength?>> pumpChoices(
      WidgetTester tester, {
      required String amount,
      DurationUnit unit = DurationUnit.day,
    }) async {
      final picked = <PolicyLength?>[];
      await _pump(
        tester,
        LengthChoices(
          options: LengthChoices.returnWindows,
          amount: amount,
          unit: unit,
          onSelected: picked.add,
        ),
      );
      return picked;
    }

    bool selected(WidgetTester tester, String label) => tester
        .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, label))
        .selected;

    testWidgets('the typed value selects its choice, and only it',
        (tester) async {
      await pumpChoices(tester, amount: '30');
      expect(selected(tester, '30 days'), isTrue);
      expect(selected(tester, '14 days'), isFalse);
      expect(selected(tester, 'No returns'), isFalse);
    });

    testWidgets('a blank field is "No returns"; an odd value selects none',
        (tester) async {
      await pumpChoices(tester, amount: '');
      expect(selected(tester, 'No returns'), isTrue);

      await pumpChoices(tester, amount: '45');
      for (final label in ['No returns', '14 days', '30 days', '60 days']) {
        expect(selected(tester, label), isFalse, reason: label);
      }
    });

    testWidgets('the same number in another unit is not the choice',
        (tester) async {
      await pumpChoices(tester, amount: '30', unit: DurationUnit.week);
      expect(selected(tester, '30 days'), isFalse);
    });

    testWidgets('tapping a choice reports it; "No returns" reports none',
        (tester) async {
      final picked = await pumpChoices(tester, amount: '30');
      await tester.tap(find.text('60 days'));
      await tester.tap(find.text('No returns'));
      expect(picked, [const PolicyLength(60, DurationUnit.day), null]);
    });

    testWidgets('the chosen chip has a tick, not only a colour',
        (tester) async {
      await pumpChoices(tester, amount: '30');
      final chip =
          tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '30 days'));
      expect(chip.showCheckmark, isTrue);
      expect(chip.selected, isTrue);
    });
  });

  group('PurchaseDateField', () {
    final today = CalendarDate(2026, 12, 29);

    Future<(List<CalendarDate>, List<int>)> pumpDate(
      WidgetTester tester,
      CalendarDate date,
    ) async {
      final changed = <CalendarDate>[];
      final picks = <int>[];
      await _pump(
        tester,
        PurchaseDateField(
          pickKey: const Key('pick'),
          date: date,
          today: today,
          onChanged: changed.add,
          onPick: () => picks.add(1),
        ),
      );
      return (changed, picks);
    }

    testWidgets('Today and Yesterday are one tap each', (tester) async {
      final (changed, _) = await pumpDate(tester, today);
      expect(
        find.textContaining('Tue, Dec 29, 2026', findRichText: true),
        findsOneWidget,
      );
      await tester.tap(find.text('Yesterday'));
      expect(changed, [CalendarDate(2026, 12, 28)]);
    });

    testWidgets(
        'another day shows on the calendar chip, which opens the '
        'calendar', (tester) async {
      final (_, picks) = await pumpDate(tester, CalendarDate(2026, 12, 3));
      expect(find.text('Dec 3'), findsOneWidget);
      expect(find.text('Pick a date'), findsNothing);
      await tester.tap(find.byKey(const Key('pick')));
      expect(picks, [1]);
    });

    testWidgets('a screen reader hears the date and can change it',
        (tester) async {
      final handle = tester.ensureSemantics();
      await pumpDate(tester, today);
      expect(
        find.bySemanticsLabel(
          'Purchase or delivery date, Tue, Dec 29, 2026. Change date.',
        ),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  group('DeadlineSummary', () {
    testWidgets('says the deadlines, or that there are none', (tester) async {
      await _pump(
        tester,
        DeadlineSummary(
          returnBy: CalendarDate(2027, 1, 28),
          warrantyUntil: null,
          reminders: true,
        ),
      );
      expect(find.text('Return by Jan 28, 2027'), findsOneWidget);
      expect(find.text('No warranty'), findsOneWidget);
      expect(find.text('Reminders on'), findsOneWidget);
    });

    testWidgets('says "varies" rather than one date that is wrong for some',
        (tester) async {
      await _pump(
        tester,
        DeadlineSummary(
          prefix: '3 items · \$163.97',
          returnBy: CalendarDate(2027, 1, 28),
          warrantyUntil: CalendarDate(2027, 12, 28),
          returnNote: 'Return dates vary by item',
          reminders: false,
        ),
      );
      expect(find.text('Return dates vary by item'), findsOneWidget);
      expect(find.textContaining('Jan 28'), findsNothing);
      expect(find.text('Warranty to Dec 28, 2027'), findsOneWidget);
      expect(find.text('Reminders off'), findsOneWidget);
    });

    testWidgets('is read as one sentence', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        DeadlineSummary(
          returnBy: CalendarDate(2027, 1, 28),
          warrantyUntil: null,
          reminders: true,
        ),
      );
      expect(
        find.bySemanticsLabel(
          'Return by Jan 28, 2027. No warranty. Reminders on',
        ),
        findsOneWidget,
      );
      handle.dispose();
    });
  });
}
