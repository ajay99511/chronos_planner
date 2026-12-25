import 'package:chronosky/core/result.dart';
import 'package:chronosky/features/purchases/data/purchase_model.dart';
import 'package:chronosky/domain/calendar_date.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_purchase_repository.dart';

/// The deadline is the product. These pin what "30-day window" means, and
/// which purchases still need the user's attention.
void main() {
  final dec1 = CalendarDate(2026, 12, 1);

  group('returnBy', () {
    test('is the start date plus the window, inclusive', () {
      // Bought Dec 1 with a 30-day window: Dec 31 is the last day to return.
      expect(purchaseFixture(startDate: dec1).returnBy, CalendarDate(2026, 12, 31));
    });

    test('is null when no return is tracked', () {
      final p = purchaseFixture(returnWindowDays: null, warrantyMonths: 12);
      expect(p.returnBy, isNull);
      expect(p.returnDaysLeft(dec1), isNull);
    });

    test('counts down to 0 on the last day, then goes negative', () {
      final p = purchaseFixture(startDate: dec1, returnWindowDays: 30);
      expect(p.returnDaysLeft(CalendarDate(2026, 12, 28)), 3);
      expect(p.returnDaysLeft(CalendarDate(2026, 12, 31)), 0);
      expect(p.returnDaysLeft(CalendarDate(2027, 1, 1)), -1);
    });
  });

  group('warrantyEndsOn', () {
    test('adds months with end-of-month clamping', () {
      final p = purchaseFixture(
        startDate: CalendarDate(2027, 1, 31),
        warrantyMonths: 1,
      );
      expect(p.warrantyEndsOn, CalendarDate(2027, 2, 28));
    });
  });

  group('attention', () {
    final today = CalendarDate(2026, 12, 10);

    test('an open purchase inside its window is active', () {
      final p = purchaseFixture(startDate: dec1);
      expect(p.isReturnOpen(today), isTrue);
      expect(p.isActive(today), isTrue);
      expect(p.nextDeadline(today), CalendarDate(2026, 12, 31));
    });

    test('kept ends the return but not the warranty', () {
      final p = purchaseFixture(
        startDate: dec1,
        warrantyMonths: 12,
        status: PurchaseStatus.kept,
      );
      expect(p.isReturnOpen(today), isFalse);
      expect(p.hasLiveWarranty(today), isTrue);
      expect(p.nextDeadline(today), CalendarDate(2027, 12, 1));
    });

    test('returned ends everything, warranty included', () {
      final p = purchaseFixture(
        startDate: dec1,
        warrantyMonths: 12,
        status: PurchaseStatus.returned,
      );
      expect(p.isActive(today), isFalse);
      expect(p.nextDeadline(today), isNull);
    });

    test('a lapsed window with no warranty is no longer active', () {
      final p = purchaseFixture(startDate: dec1, returnWindowDays: 5);
      expect(p.isActive(today), isFalse);
    });

    test('a lapsed window falls through to a running warranty', () {
      final p = purchaseFixture(
        startDate: dec1,
        returnWindowDays: 5,
        warrantyMonths: 24,
      );
      expect(p.nextDeadline(today), CalendarDate(2028, 12, 1));
    });
  });

  group('create', () {
    test('needs only a name, a date and one window', () {
      final result = Purchase.create(
        itemName: '  Headphones ',
        startDate: dec1,
        returnWindowDays: 30,
      );
      final p = (result as Success<Purchase>).value;
      expect(p.itemName, 'Headphones');
      expect(p.store, '');
      expect(p.status, PurchaseStatus.open);
      expect(p.remindersEnabled, isTrue);
      expect(p.returnLeadDays, PurchaseLimits.defaultLeadDays);
      expect(p.id, isNotEmpty);
    });

    test('refuses a purchase that tracks nothing', () {
      expect(
        Purchase.create(itemName: 'Mug', startDate: dec1),
        isA<Failure<Purchase>>(),
      );
    });

    test('enforces every bound', () {
      final cases = <String, Result<Purchase>>{
        'blank name': Purchase.create(
          itemName: '   ',
          startDate: dec1,
          returnWindowDays: 30,
        ),
        'long name': Purchase.create(
          itemName: 'x' * 201,
          startDate: dec1,
          returnWindowDays: 30,
        ),
        'long store': Purchase.create(
          itemName: 'Mug',
          store: 's' * 101,
          startDate: dec1,
          returnWindowDays: 30,
        ),
        'zero window': Purchase.create(
          itemName: 'Mug',
          startDate: dec1,
          returnWindowDays: 0,
        ),
        'huge window': Purchase.create(
          itemName: 'Mug',
          startDate: dec1,
          returnWindowDays: 366,
        ),
        'zero warranty': Purchase.create(
          itemName: 'Mug',
          startDate: dec1,
          warranty: const PolicyLength(0, DurationUnit.month),
        ),
        'huge warranty': Purchase.create(
          itemName: 'Mug',
          startDate: dec1,
          warranty: const PolicyLength(241, DurationUnit.month),
        ),
        'lead 0': Purchase.create(
          itemName: 'Mug',
          startDate: dec1,
          returnWindowDays: 30,
          returnLeadDays: 0,
        ),
        'lead 31': Purchase.create(
          itemName: 'Mug',
          startDate: dec1,
          returnWindowDays: 30,
          returnLeadDays: 31,
        ),
      };
      cases.forEach((name, result) {
        expect(result, isA<Failure<Purchase>>(), reason: name);
        final failure = (result as Failure<Purchase>).failure;
        expect(failure, isA<ValidationFailure>(), reason: name);
      });
    });
  });

  test('status falls back to open for an unknown stored value', () {
    expect(PurchaseStatus.fromName('lost'), PurchaseStatus.open);
    expect(PurchaseStatus.fromName('kept'), PurchaseStatus.kept);
  });

  test('copyWith can clear a window', () {
    final p = purchaseFixture(warrantyMonths: 12);
    final cleared = p.copyWith(returnWindowDays: () => null);
    expect(cleared.returnWindowDays, isNull);
    expect(cleared.warranty, const PolicyLength(12, DurationUnit.month));
  });

  group('sortPurchases', () {
    final today = CalendarDate(2026, 12, 10);

    test('soonest live deadline first, then the closed ones', () {
      final later = purchaseFixture(id: 'a', itemName: 'Later', returnWindowDays: 60);
      final sooner = purchaseFixture(id: 'b', itemName: 'Sooner', returnWindowDays: 15);
      final warranty = purchaseFixture(
        id: 'c',
        itemName: 'Warranty',
        returnWindowDays: null,
        warrantyMonths: 1,
      );
      final done = purchaseFixture(
        id: 'd',
        itemName: 'Done',
        status: PurchaseStatus.returned,
      );
      final sorted = sortPurchases([done, later, warranty, sooner], today);
      // Sooner: Dec 16. Warranty: Jan 1. Later: Jan 30. Then closed.
      expect(sorted.map((p) => p.id), ['b', 'c', 'a', 'd']);
    });

    test('ties are broken by name then id, so order is stable', () {
      final b = purchaseFixture(id: '2', itemName: 'b');
      final a2 = purchaseFixture(id: '1', itemName: 'A');
      final a1 = purchaseFixture(id: '0', itemName: 'a');
      expect(
        sortPurchases([b, a2, a1], today).map((p) => p.id),
        ['0', '1', '2'],
      );
    });

    test('closed purchases are most recently changed first', () {
      final old = purchaseFixture(
        id: 'old',
        status: PurchaseStatus.kept,
        updatedAt: DateTime(2026, 12, 2),
      );
      final recent = purchaseFixture(
        id: 'recent',
        status: PurchaseStatus.returned,
        updatedAt: DateTime(2026, 12, 9),
      );
      expect(
        sortPurchases([old, recent], today).map((p) => p.id),
        ['recent', 'old'],
      );
    });
  });

  group('receipt fields', () {
    ValidationFailure? check({
      String orderNumber = '',
      int quantity = 1,
      int? priceCents,
    }) =>
        validatePurchaseFields(
          itemName: 'Mug',
          store: '',
          notes: '',
          returnWindowDays: 30,
          warranty: null,
          returnLeadDays: 3,
          orderNumber: orderNumber,
          quantity: quantity,
          priceCents: priceCents,
        );

    test('accept the ordinary and reject the impossible', () {
      expect(
        check(quantity: 2, priceCents: 1999, orderNumber: '112-4'),
        isNull,
      );
      expect(check(priceCents: 0), isNull, reason: 'a free item is real');
      expect(check(quantity: 0), isNotNull);
      expect(check(quantity: 1000), isNotNull);
      expect(check(priceCents: -1), isNotNull);
      expect(check(orderNumber: 'x' * 65), isNotNull);
    });

    test('an item with no receipt id is a receipt of its own', () {
      expect(purchaseFixture(id: 'a').receiptKey, 'a');
      expect(purchaseFixture(id: 'b', receiptId: 'r').receiptKey, 'r');
    });

    test('create trims the order number and keeps the receipt id', () {
      final created = Purchase.create(
        itemName: 'Mug',
        startDate: dec1,
        returnWindowDays: 30,
        receiptId: 'r-1',
        orderNumber: ' 112-4 ',
        quantity: 2,
        priceCents: 1500,
      );
      final p = (created as Success<Purchase>).value;
      expect(p.receiptId, 'r-1');
      expect(p.orderNumber, '112-4');
      expect(p.quantity, 2);
      expect(p.priceCents, 1500);
    });
  });

  group('groupByReceipt', () {
    test('keeps list order, and gathers a receipt where it first appears',
        () {
      final groups = groupByReceipt([
        purchaseFixture(id: 'a', receiptId: 'r'),
        purchaseFixture(id: 'solo'),
        purchaseFixture(id: 'b', receiptId: 'r'),
      ]);
      expect(
        groups.map((g) => g.items.map((p) => p.id).toList()),
        [
          ['a', 'b'],
          ['solo'],
        ],
      );
    });

    test('an item joining another by its id groups with it', () {
      final groups = groupByReceipt([
        purchaseFixture(id: 'first'),
        purchaseFixture(id: 'second', receiptId: 'first'),
      ]);
      expect(groups.single.items, hasLength(2));
    });

    test('totals priced lines, counts units, and says when it is partial',
        () {
      final group = ReceiptGroup([
        purchaseFixture(id: 'a', quantity: 2, priceCents: 1000),
        purchaseFixture(id: 'b', priceCents: 550, orderNumber: 'O-1'),
        purchaseFixture(id: 'c', startDate: CalendarDate(2026, 11, 30)),
      ]);
      expect(group.totalCents, 1550, reason: 'line prices, not unit prices');
      expect(group.totalIsPartial, isTrue);
      expect(group.unitCount, 4);
      expect(group.orderNumber, 'O-1');
      expect(group.date, CalendarDate(2026, 11, 30));
    });

    test('has no total when nothing is priced', () {
      final group = ReceiptGroup([purchaseFixture()]);
      expect(group.totalCents, isNull);
      expect(group.totalIsPartial, isFalse);
    });
  });

  test('each problem names the field a form should mark', () {
    PurchaseField? fieldOf({
      String itemName = 'Mug',
      int? returnWindowDays = 30,
      PolicyLength? warranty,
      int quantity = 1,
      int? priceCents,
    }) =>
        validatePurchaseFieldsAt(
          itemName: itemName,
          store: '',
          notes: '',
          returnWindowDays: returnWindowDays,
          warranty: warranty,
          returnLeadDays: 3,
          quantity: quantity,
          priceCents: priceCents,
        )?.$1;

    expect(fieldOf(), isNull);
    expect(fieldOf(itemName: ' '), PurchaseField.itemName);
    expect(fieldOf(returnWindowDays: null), PurchaseField.returnWindow);
    expect(fieldOf(returnWindowDays: 400), PurchaseField.returnWindow);
    expect(
      fieldOf(warranty: const PolicyLength(0, DurationUnit.month)),
      PurchaseField.warranty,
    );
    expect(fieldOf(quantity: 0), PurchaseField.quantity);
    expect(fieldOf(priceCents: -1), PurchaseField.price);
  });
}
