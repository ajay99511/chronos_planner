import 'package:chronosky/features/purchases/receipts/receipt_import.dart';
import 'package:chronosky/domain/calendar_date.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_purchase_repository.dart';

void main() {
  group('receiptItemNotes', () {
    test('order, quantity and price, in that order', () {
      expect(
        receiptItemNotes(
          orderNumber: '112-4567890-1234567',
          quantity: 2,
          priceCents: 19800,
        ),
        'Order 112-4567890-1234567 · Qty 2 · \$198.00',
      );
    });

    test('a single item says no quantity, and missing parts are skipped', () {
      expect(receiptItemNotes(priceCents: 1999), '\$19.99');
      expect(receiptItemNotes(), '');
    });

    test('thousands are grouped', () {
      expect(receiptItemNotes(priceCents: 129999), '\$1,299.99');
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
