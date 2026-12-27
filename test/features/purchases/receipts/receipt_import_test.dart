import 'package:chronosky/features/purchases/receipts/receipt_import.dart';
import 'package:chronosky/domain/calendar_date.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_purchase_repository.dart';

void main() {
  group('receipt fields', () {
    test('prices read as dollars, thousands grouped', () {
      expect(formatPriceCents(1999), '\$19.99');
      expect(formatPriceCents(129999), '\$1,299.99');
    });

    test('a misread quantity is clamped, not rejected', () {
      expect(clampQuantity(0), 1);
      expect(clampQuantity(2), 2);
      expect(clampQuantity(1200), 999);
    });

    test('an order number is trimmed to fit', () {
      expect(fitOrderNumber(null), '');
      expect(fitOrderNumber(' 112-45 '), '112-45');
      expect(fitOrderNumber('x' * 80).length, 64);
    });

    test('an impossible price is dropped', () {
      expect(fitPriceCents(1999), 1999);
      expect(fitPriceCents(-1), isNull);
      expect(fitPriceCents(100000001), isNull);
    });
  });

  group('isAlreadyTracked', () {
    final dec1 = CalendarDate(2026, 12, 1);
    final existing = [
      purchaseFixture(itemName: 'Echo Dot', store: 'Amazon', startDate: dec1),
    ];

    test('same item, store and date, ignoring case and spacing', () {
      expect(
        isAlreadyTracked(
          name: '  echo   DOT ',
          store: 'amazon',
          date: dec1,
          existing: existing,
        ),
        isTrue,
      );
    });

    test('a different date or store is a genuine second purchase', () {
      expect(
        isAlreadyTracked(
          name: 'Echo Dot',
          store: 'Amazon',
          date: dec1.addDays(1),
          existing: existing,
        ),
        isFalse,
      );
      expect(
        isAlreadyTracked(
          name: 'Echo Dot',
          store: 'Target',
          date: dec1,
          existing: existing,
        ),
        isFalse,
      );
    });

    test('sample purchases never count', () {
      expect(
        isAlreadyTracked(
          name: 'Echo Dot',
          store: 'Amazon',
          date: dec1,
          existing: [
            purchaseFixture(
              itemName: 'Echo Dot',
              store: 'Amazon',
              startDate: dec1,
              isDemo: true,
            ),
          ],
        ),
        isFalse,
      );
    });
  });

  group('printedWindowDays', () {
    test('reaches exactly the printed day', () {
      final start = CalendarDate(2026, 11, 24);
      final returnBy = CalendarDate(2027, 1, 31);
      final days = printedWindowDays(start: start, returnBy: returnBy)!;

      expect(days, 68);
      expect(start.addDays(days), returnBy);
    });

    test('a date before the start or over a year away is not a window', () {
      final start = CalendarDate(2026, 11, 24);
      expect(printedWindowDays(start: start, returnBy: start), isNull);
      expect(
        printedWindowDays(start: start, returnBy: CalendarDate(2026, 11, 1)),
        isNull,
      );
      expect(
        printedWindowDays(start: start, returnBy: start.addDays(366)),
        isNull,
      );
    });
  });
}
