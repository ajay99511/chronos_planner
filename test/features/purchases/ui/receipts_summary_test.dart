import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/features/purchases/data/purchase_model.dart';
import 'package:chronosky/features/purchases/ui/receipts_summary.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_purchase_repository.dart';

void main() {
  final today = CalendarDate(2026, 12, 10);
  final dec1 = CalendarDate(2026, 12, 1);

  ReceiptsSummary of(List<Purchase> purchases) =>
      ReceiptsSummary.of(purchases, today);

  test('nothing open or under warranty is empty', () {
    final s = of([
      purchaseFixture(status: PurchaseStatus.returned),
      // A window that closed on Dec 6.
      purchaseFixture(id: 'old', returnWindowDays: 5),
    ]);
    expect(s.isEmpty, isTrue);
  });

  test('counts returns closing this week apart from later ones', () {
    final s = of([
      purchaseFixture(id: 'a', startDate: dec1, returnWindowDays: 9), // today
      purchaseFixture(id: 'b', startDate: dec1, returnWindowDays: 16), // 7
      purchaseFixture(id: 'c', startDate: dec1, returnWindowDays: 30), // 21
    ]);
    expect(s.openReturns, 3);
    expect(s.closingThisWeek, 2);
    expect(s.headline, '2 returns close this week');
    expect(s.urgent, isTrue, reason: 'one closes today');
  });

  test('says how many are open when none closes this week', () {
    final s = of([purchaseFixture(startDate: dec1, returnWindowDays: 30)]);
    expect(s.headline, '1 return still open');
    expect(s.urgent, isFalse);
  });

  test('a warranty ending soon does not make the returns card urgent', () {
    final s = of([
      // Return open, 21 days left.
      purchaseFixture(id: 'lamp', startDate: dec1, returnWindowDays: 30),
      // Return long closed; a 12-month warranty ending Dec 12, in 2 days.
      purchaseFixture(
        id: 'blender',
        itemName: 'Blender',
        startDate: CalendarDate(2025, 12, 12),
        warrantyMonths: 12,
      ),
    ]);
    expect(s.nextDaysLeft, 2, reason: 'the warranty is still the next date');
    expect(s.facts, contains('Next: Blender, in 2 days'));
    expect(s.headline, '1 return still open');
    expect(s.urgent, isFalse);
  });

  test('adds up what the open returns cost, and marks a partial sum', () {
    final s = of([
      purchaseFixture(id: 'a', priceCents: 2599),
      purchaseFixture(id: 'b', priceCents: 19800),
      purchaseFixture(id: 'c'),
      // Returned items are money already back, not refundable.
      purchaseFixture(
        id: 'd',
        priceCents: 5000,
        status: PurchaseStatus.returned,
      ),
    ]);
    expect(s.refundableCents, 22399);
    expect(s.refundableIsPartial, isTrue);
    expect(s.facts, contains(r'$223.99+ still refundable'));
  });

  test('no prices means no money fact rather than \$0', () {
    final s = of([purchaseFixture()]);
    expect(s.refundableCents, isNull);
    expect(s.facts.where((f) => f.contains('refundable')), isEmpty);
  });

  test('a kept item with a warranty counts under warranty, not returns', () {
    final s = of([
      purchaseFixture(
        status: PurchaseStatus.kept,
        warrantyMonths: 12,
      ),
    ]);
    expect(s.openReturns, 0);
    expect(s.warranties, 1);
    expect(s.headline, 'No returns left to decide');
    expect(s.facts, contains('1 under warranty'));
  });

  test('names the soonest deadline in words', () {
    final s = of([
      purchaseFixture(id: 'a', itemName: 'Lamp', returnWindowDays: 30),
      purchaseFixture(id: 'b', itemName: 'Kettle', returnWindowDays: 10),
    ]);
    expect(s.next?.itemName, 'Kettle');
    expect(s.facts, contains('Next: Kettle, tomorrow'));
  });
}
