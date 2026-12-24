import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/features/purchases/data/purchase_model.dart';
import 'package:chronosky/features/purchases/receipts/receipt_parser.dart';
import 'package:chronosky/features/purchases/ui/purchase_sheet.dart';
import 'package:chronosky/features/purchases/ui/purchases_view.dart';
import 'package:chronosky/features/purchases/ui/receipt_import_sheet.dart';
import 'package:chronosky/features/purchases/ui/receipt_review_screen.dart';
import 'package:chronosky/features/purchases/ui/receipt_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_purchase_repository.dart';
import '../../../helpers/mocks.dart';
import '../../../helpers/populated_screen.dart';

/// Every screen of the Receipts flow against Flutter's accessibility
/// guidelines, not just the tab: the sheets and the review screen are where
/// buttons kept the theme's indigo (2.8:1) and failed contrast unnoticed,
/// because only the tab was measured.
void main() {
  setUpAll(registerCommonFallbacks);

  const phone = Size(411, 731);

  final screens = <String, Widget Function()>{
    'Receipts tab': () => const PurchasesView(),
    'New item sheet': () => const PurchaseSheet(),
    'Edit item sheet': () => PurchaseSheet(editing: longPurchaseFixture()),
    'Edit receipt sheet': () => Material(
          child: ReceiptSheet(
            receipt: ReceiptGroup([
              longPurchaseFixture(),
              purchaseFixture(id: 'p-2', itemName: 'Kettle'),
            ]),
          ),
        ),
    'Receipt import sheet': () => const ReceiptImportSheet(),
    'Receipt review': () => ReceiptReviewScreen(
          receipt: ParsedReceipt(
            store: 'Home Depot',
            items: [
              ParsedReceiptItem(
                name: 'Hammer',
                priceCents: 1499,
                returnBy: CalendarDate(2027, 1, 31),
              ),
              const ParsedReceiptItem(name: 'Cable', priceCents: 999),
            ],
          ),
          sourceText: 'HOME DEPOT\nHammer 14.99',
          today: CalendarDate(2026, 12, 1),
        ),
  };

  final guidelines = <String, AccessibilityGuideline>{
    'tap targets are at least 48dp': androidTapTargetGuideline,
    'text meets WCAG AA contrast': textContrastGuideline,
    'every tappable target is labelled': labeledTapTargetGuideline,
  };

  for (final screen in screens.entries) {
    group(screen.key, () {
      for (final guideline in guidelines.entries) {
        testWidgets(guideline.key, (tester) async {
          final handle = tester.ensureSemantics();
          await pumpPopulatedScreen(
            tester,
            build: screen.value,
            size: phone,
            textScale: 1.0,
          );
          await expectLater(tester, meetsGuideline(guideline.value));
          handle.dispose();
        });
      }
    });
  }

  // The paste form's buttons only exist after choosing to paste.
  group('Receipt import sheet, pasting', () {
    for (final guideline in guidelines.entries) {
      testWidgets(guideline.key, (tester) async {
        final handle = tester.ensureSemantics();
        await pumpPopulatedScreen(
          tester,
          build: () => const ReceiptImportSheet(),
          size: phone,
          textScale: 1.0,
        );
        await tester.tap(find.byKey(const Key('receipt-source-paste')));
        await tester.pumpAndSettle();
        await expectLater(tester, meetsGuideline(guideline.value));
        handle.dispose();
      });
    }
  });
}
