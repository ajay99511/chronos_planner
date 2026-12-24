import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/features/purchases/data/purchase_model.dart';
import 'package:chronosky/features/purchases/ui/purchase_cards.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_purchase_repository.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  final today = CalendarDate(2026, 12, 10);
  final dec1 = CalendarDate(2026, 12, 1);

  group('PurchaseTone', () {
    test('follows the deadline that matters', () {
      PurchaseTone tone(Purchase p) => PurchaseTone.of(p, today);
      expect(
        tone(purchaseFixture(startDate: dec1, returnWindowDays: 12)),
        PurchaseTone.urgent,
        reason: '3 days left',
      );
      expect(
        tone(purchaseFixture(startDate: dec1, returnWindowDays: 13)),
        PurchaseTone.returnOpen,
      );
      expect(
        tone(
          purchaseFixture(status: PurchaseStatus.kept, warrantyMonths: 12),
        ),
        PurchaseTone.warranty,
      );
      expect(
        tone(purchaseFixture(status: PurchaseStatus.returned)),
        PurchaseTone.returned,
      );
      expect(
        tone(purchaseFixture(status: PurchaseStatus.kept)),
        PurchaseTone.settled,
      );
    });

    // Flutter's contrast guideline cannot see text on tinted fills reliably,
    // so the declared colours are measured directly.
    for (final tone in PurchaseTone.values) {
      test('${tone.name} text reads at WCAG AA on its card', () {
        expect(_contrast(tone.text, tone.fill), greaterThanOrEqualTo(4.5));
        expect(
          _contrast(AppColors.textSecondary, tone.fill),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrast(AppColors.textPrimary, tone.fill),
          greaterThanOrEqualTo(4.5),
        );
      });
    }
  });

  group('DeadlineDial', () {
    Future<void> pumpDial(WidgetTester tester, Purchase p) => tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(child: DeadlineDial(purchase: p, today: today)),
            ),
          ),
        );

    testWidgets('shows the days left to return', (tester) async {
      await pumpDial(
        tester,
        purchaseFixture(startDate: dec1, returnWindowDays: 15),
      );
      await tester.pumpAndSettle();
      expect(find.text('6'), findsOneWidget);
      expect(find.text('days'), findsOneWidget);
    });

    testWidgets('says Today on the last day', (tester) async {
      await pumpDial(
        tester,
        purchaseFixture(startDate: dec1, returnWindowDays: 9),
      );
      await tester.pumpAndSettle();
      expect(find.text('Today'), findsOneWidget);
    });

    testWidgets('a far-off warranty is counted in months', (tester) async {
      await pumpDial(
        tester,
        purchaseFixture(
          startDate: dec1,
          status: PurchaseStatus.kept,
          warrantyMonths: 24,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('mo'), findsOneWidget);
    });

    testWidgets('is silent to screen readers; the row says it in words',
        (tester) async {
      final handle = tester.ensureSemantics();
      await pumpDial(
        tester,
        purchaseFixture(startDate: dec1, returnWindowDays: 15),
      );
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('6'), findsNothing);
      handle.dispose();
    });
  });

  testWidgets('an open item offers its swipes as screen-reader actions',
      (tester) async {
    final chosen = <PurchaseStatus>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PurchaseRow(
            purchase: purchaseFixture(startDate: dec1),
            today: today,
            onOpen: () {},
            onStatus: chosen.add,
            onDelete: () {},
            onAddToReceipt: () {},
          ),
        ),
      ),
    );
    final semantics = tester.widget<Semantics>(
      find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.customSemanticsActions != null,
      ),
    );
    final actions = semantics.properties.customSemanticsActions!;
    expect(
      actions.keys.map((a) => a.label),
      ['Mark returned', 'Keep it'],
    );
    for (final action in actions.values) {
      action();
    }
    expect(chosen, [PurchaseStatus.returned, PurchaseStatus.kept]);
  });
}
