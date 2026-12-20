import 'package:flutter_test/flutter_test.dart';

import 'package:chronosky/core/result.dart';
import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/features/purchases/data/purchase_model.dart';
import 'package:chronosky/features/purchases/state/purchase_provider.dart';

import '../../../helpers/fake_purchase_repository.dart';

void main() {
  final now = DateTime(2026, 12, 19, 9);

  // Two items delivered on different days, one order.
  List<Purchase> receipt() => [
        purchaseFixture(
          id: 'a',
          itemName: 'Charger',
          receiptId: 'r',
          orderNumber: '111-2',
          startDate: CalendarDate(2026, 12, 1),
        ),
        purchaseFixture(
          id: 'b',
          itemName: 'Mouse',
          receiptId: 'r',
          startDate: CalendarDate(2026, 12, 3),
        ),
      ];

  Future<(PurchaseProvider, FakePurchaseRepository)> subject() async {
    final repo = FakePurchaseRepository(receipt());
    final provider = PurchaseProvider(repo, clock: () => now);
    addTearDown(provider.dispose);
    await pumpEventQueue();
    return (provider, repo);
  }

  ReceiptGroup group(PurchaseProvider p) => groupByReceipt(p.purchases).single;

  test('store and order number change on every item, dates kept', () async {
    final (provider, repo) = await subject();

    final result = await provider.saveReceipt(
      group(provider),
      store: 'Best Buy',
      orderNumber: 'BB-9',
    );

    expect(result, isA<Success<void>>());
    final byId = {for (final p in repo.all) p.id: p};
    expect(byId.values.map((p) => p.store), everyElement('Best Buy'));
    expect(byId.values.map((p) => p.orderNumber), everyElement('BB-9'));
    expect(byId['a']!.startDate, CalendarDate(2026, 12, 1));
    expect(byId['b']!.startDate, CalendarDate(2026, 12, 3));
    expect(byId['a']!.updatedAt, now);
    expect(byId['a']!.itemName, 'Charger', reason: 'item fields untouched');
  });

  test('a new date moves every item, and its deadlines', () async {
    final (provider, repo) = await subject();

    await provider.saveReceipt(
      group(provider),
      store: 'Amazon',
      orderNumber: '111-2',
      date: CalendarDate(2026, 12, 5),
    );

    for (final p in repo.all) {
      expect(p.startDate, CalendarDate(2026, 12, 5));
      expect(p.returnBy, CalendarDate(2027, 1, 4), reason: '30-day window');
    }
  });

  test('a failed save changes nothing', () async {
    final (provider, repo) = await subject();
    repo.failWrites = const DatabaseFailure('disk full');

    final result = await provider.saveReceipt(
      group(provider),
      store: 'Best Buy',
      orderNumber: '',
    );

    expect(result, isA<Failure<void>>());
    expect(repo.all.map((p) => p.store), everyElement('Amazon'));
  });
}
