import 'package:chronosky/core/feature_flags.dart';
import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/features/purchases/data/policy_length.dart';
import 'package:chronosky/features/purchases/data/store_policy.dart';
import 'package:chronosky/features/purchases/receipts/receipt_analyzer.dart';
import 'package:chronosky/features/purchases/receipts/receipt_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const analyzer = OnDeviceReceiptAnalyzer();
  const typicalOnly = PolicyBook();
  final nov28 = CalendarDate(2026, 11, 28);

  ReceiptAnalysis analyze(
    ParsedReceipt r, {
    String? store,
    PolicyBook policies = typicalOnly,
  }) =>
      analyzer.analyze(r, store: store ?? r.store ?? '', policies: policies);

  group('the return window for items with nothing printed', () {
    test('a window the receipt states beats everything else', () {
      final a = analyze(
        const ParsedReceipt(
          store: 'Walmart',
          items: [ParsedReceiptItem(name: 'Lamp')],
          returnWindowDays: 30,
        ),
      );
      expect(a.returnWindowDays, const Sourced(30, ValueSource.printed));
    });

    test('a policy you confirmed beats the typical one', () {
      final a = analyze(
        const ParsedReceipt(
          store: 'Costco',
          items: [ParsedReceiptItem(name: 'TV')],
        ),
        policies: const PolicyBook(
          confirmed: [StorePolicy(store: 'Costco', returnWindowDays: 45)],
        ),
      );
      expect(a.returnWindowDays, const Sourced(45, ValueSource.yourPolicy));
    });

    test("a seller's policy beats its store's", () {
      final a = analyzer.analyze(
        const ParsedReceipt(
          store: 'Amazon',
          items: [ParsedReceiptItem(name: 'Cable', seller: 'CBAZY')],
        ),
        store: 'Amazon',
        policies: const PolicyBook(
          confirmed: [
            StorePolicy(store: 'Amazon', returnWindowDays: 30),
            StorePolicy(store: 'Amazon', seller: 'cbazy', returnWindowDays: 14),
          ],
        ),
      );
      expect(
        a.items.single.returnWindowDays,
        const Sourced(14, ValueSource.yourPolicy),
      );
      expect(a.returnWindowDays, const Sourced(30, ValueSource.yourPolicy));
    });

    test('then the typical window, then none', () {
      expect(
        analyze(const ParsedReceipt(store: 'Target', items: []))
            .returnWindowDays,
        const Sourced(90, ValueSource.typical),
      );
      expect(
        analyze(const ParsedReceipt(items: [])).returnWindowDays,
        const Sourced<int>(null, ValueSource.none),
      );
    });
  });

  group('per item', () {
    test("an item's printed return date is its own, and printed", () {
      final a = analyze(
        ParsedReceipt(
          store: 'Amazon',
          date: nov28,
          items: [
            ParsedReceiptItem(
              name: 'Cable',
              startDate: nov28,
              returnBy: nov28.addDays(30),
            ),
            const ParsedReceiptItem(name: 'Mouse'),
          ],
        ),
      );
      expect(
        a.items.first.returnBy,
        Sourced(nov28.addDays(30), ValueSource.printed),
      );
      expect(
        a.items.last.returnBy,
        const Sourced<CalendarDate>(null, ValueSource.none),
      );
    });

    test("Amazon's January 31st for a November delivery is a holiday window",
        () {
      final a = analyze(
        ParsedReceipt(
          store: 'Amazon',
          items: [
            ParsedReceiptItem(
              name: 'Watch',
              startDate: nov28,
              returnBy: CalendarDate(2027, 1, 31),
            ),
          ],
        ),
      );
      expect(a.items.single.returnBy.source, ValueSource.holiday);
    });

    test('a January date within the typical window is not a holiday', () {
      final dec20 = CalendarDate(2026, 12, 20);
      final a = analyze(
        ParsedReceipt(
          store: 'Amazon',
          items: [
            ParsedReceiptItem(
              name: 'Watch',
              startDate: dec20,
              returnBy: CalendarDate(2027, 1, 19),
            ),
          ],
        ),
      );
      expect(a.items.single.returnBy.source, ValueSource.printed);
    });

    test("an item's printed warranty beats the receipt's", () {
      final a = analyze(
        const ParsedReceipt(
          items: [
            ParsedReceiptItem(
              name: 'Drill',
              warranty: PolicyLength(3, DurationUnit.year),
            ),
            ParsedReceiptItem(name: 'Bits'),
          ],
          warranty: PolicyLength(90, DurationUnit.day),
        ),
      );
      expect(
        a.items.first.warranty,
        const Sourced(PolicyLength(3, DurationUnit.year), ValueSource.printed),
      );
      expect(a.items.last.warranty.source, ValueSource.none);
      expect(
        a.warranty,
        const Sourced(PolicyLength(90, DurationUnit.day), ValueSource.printed),
      );
    });
  });

  test('says what the receipt did not have', () {
    final a = analyze(
      const ParsedReceipt(
        items: [
          ParsedReceiptItem(name: 'Lamp', priceCents: 2400),
          ParsedReceiptItem(name: 'Bulb'),
        ],
      ),
    );
    expect(a.gaps, {
      ReceiptGap.store,
      ReceiptGap.date,
      ReceiptGap.orderNumber,
      ReceiptGap.price,
      ReceiptGap.returnInfo,
      ReceiptGap.warranty,
    });
    expect(a.itemsWithoutPrice, 1);
  });

  test('a receipt that prints everything has no gaps', () {
    final a = analyze(
      ParsedReceipt(
        store: 'Amazon',
        date: nov28,
        orderNumber: '111-0000000-0000000',
        items: [
          ParsedReceiptItem(
            name: 'Drill',
            priceCents: 8900,
            returnBy: nov28.addDays(30),
            warranty: const PolicyLength(1, DurationUnit.year),
          ),
        ],
      ),
    );
    expect(a.gaps, isEmpty);
  });

  test('cloud analysis is off: nothing about a receipt leaves the device', () {
    expect(FeatureFlags.cloudReceiptAnalysis, isFalse);
    expect(defaultReceiptAnalyzer(), isA<OnDeviceReceiptAnalyzer>());
  });
}
