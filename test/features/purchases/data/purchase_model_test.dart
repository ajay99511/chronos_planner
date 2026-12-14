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
          warrantyMonths: 0,
        ),
        'huge warranty': Purchase.create(
          itemName: 'Mug',
          startDate: dec1,
          warrantyMonths: 241,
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
    expect(cleared.warrantyMonths, 12);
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
}
