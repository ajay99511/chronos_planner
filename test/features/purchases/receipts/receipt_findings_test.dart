import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/features/purchases/data/policy_length.dart';
import 'package:chronosky/features/purchases/data/receipt_finding.dart';
import 'package:chronosky/features/purchases/data/store_policy.dart';
import 'package:chronosky/features/purchases/receipts/receipt_analyzer.dart';
import 'package:chronosky/features/purchases/receipts/receipt_findings.dart';
import 'package:chronosky/features/purchases/receipts/receipt_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final at = DateTime(2026, 12, 24);
  final nov28 = CalendarDate(2026, 11, 28);

  ReceiptFinding finding({
    String store = 'Walmart',
    int? saved = 30,
    Sourced<int> suggested = const Sourced(90, ValueSource.typical),
    PolicyLength? savedWarranty,
    PolicyLength? printedWarranty,
    bool holiday = false,
    bool hasDate = true,
    int items = 2,
    int priced = 2,
  }) =>
      ReceiptFinding(
        observedAt: at,
        store: store,
        parserVersion: receiptParserVersion,
        itemCount: items,
        itemsWithPrice: priced,
        itemsWithReturnBy: 0,
        itemsWithWarranty: 0,
        sellerCount: 0,
        hasDate: hasDate,
        hasOrderNumber: false,
        holiday: holiday,
        suggestedWindow: suggested,
        savedWindowDays: saved,
        savedWarranty: savedWarranty,
        printedWarranty: printedWarranty,
      );

  group('findingFor', () {
    test('counts what the receipt had, and copies nothing about the items', () {
      final receipt = ParsedReceipt(
        store: 'Amazon',
        date: nov28,
        orderNumber: '111-0000000-0000000',
        items: [
          ParsedReceiptItem(
            name: 'Secret Gift For Alex',
            priceCents: 4999,
            seller: 'CBAZY',
            startDate: nov28,
            returnBy: CalendarDate(2027, 1, 31),
          ),
          const ParsedReceiptItem(
            name: 'Cable',
            seller: 'cbazy ',
            warranty: PolicyLength(1, DurationUnit.year),
          ),
        ],
      );
      final analysis = const OnDeviceReceiptAnalyzer()
          .analyze(receipt, store: 'Amazon', policies: const PolicyBook());

      final f = findingFor(
        receipt: receipt,
        analysis: analysis,
        store: 'Amazon',
        savedWindowDays: 30,
        savedWarranty: null,
        at: at,
      );

      expect(f.store, 'Amazon');
      expect(f.itemCount, 2);
      expect(f.itemsWithPrice, 1);
      expect(f.itemsWithReturnBy, 1);
      expect(f.itemsWithWarranty, 1);
      expect(f.sellerCount, 1, reason: 'one seller, however it is spelt');
      expect(f.hasDate, isTrue);
      expect(f.hasOrderNumber, isTrue);
      expect(f.holiday, isTrue);
      expect(f.suggestedWindow, const Sourced(30, ValueSource.typical));

      // The privacy promise (ADR 0023): no name, price, order number or
      // seller name anywhere in the record.
      final everything = [
        f.store,
        f.itemCount,
        f.itemsWithPrice,
        f.itemsWithReturnBy,
        f.itemsWithWarranty,
        f.sellerCount,
        f.printedWindowDays,
        f.printedWarranty,
        f.suggestedWindow,
        f.savedWindowDays,
        f.savedWarranty,
      ].join('|');
      for (final secret in [
        'Secret',
        'Alex',
        '4999',
        '49.99',
        '0000000',
        'CBAZY',
      ]) {
        expect(everything.contains(secret), isFalse, reason: secret);
      }
    });
  });

  group('suggestPolicies', () {
    test('the same correction twice suggests it', () {
      expect(
        suggestPolicies([finding(), finding()], const PolicyBook(), {}),
        [
          const PolicySuggestion(
            store: 'Walmart',
            count: 2,
            returnWindowDays: 30,
          ),
        ],
      );
    });

    test('once is a one-off', () {
      expect(suggestPolicies([finding()], const PolicyBook(), {}), isEmpty);
    });

    test('a printed window, a holiday or no change is not a correction', () {
      final none = [
        finding(suggested: const Sourced(30, ValueSource.printed)),
        finding(suggested: const Sourced(30, ValueSource.printed)),
        finding(holiday: true),
        finding(holiday: true),
        finding(saved: 90),
        finding(saved: 90),
      ];
      expect(suggestPolicies(none, const PolicyBook(), {}), isEmpty);
    });

    test('nothing to suggest once it is your policy, or after a dismissal', () {
      final twice = [finding(), finding()];
      expect(
        suggestPolicies(
          twice,
          const PolicyBook(
            confirmed: [StorePolicy(store: 'walmart', returnWindowDays: 30)],
          ),
          {},
        ),
        isEmpty,
      );
      expect(
        suggestPolicies(twice, const PolicyBook(), {
          const SuggestionDismissal(
            store: 'WALMART',
            field: 'window',
            value: '30',
          ),
        }),
        isEmpty,
      );
    });

    test('a warranty kept twice, not printed, is suggested', () {
      const year = PolicyLength(1, DurationUnit.year);
      expect(
        suggestPolicies(
          [
            finding(store: 'Best Buy', saved: null, savedWarranty: year),
            finding(store: 'best buy', saved: null, savedWarranty: year),
          ],
          const PolicyBook(),
          {},
        ),
        [const PolicySuggestion(store: 'Best Buy', count: 2, warranty: year)],
      );
    });
  });

  group('usualGaps', () {
    test('needs three receipts, then names what most lacked', () {
      expect(usualGaps('Walmart', [finding(), finding()]), isEmpty);
      expect(
        usualGaps('walmart', [
          finding(priced: 1),
          finding(priced: 1),
          finding(hasDate: false),
        ]),
        {
          ReceiptGap.price,
          ReceiptGap.returnInfo,
          ReceiptGap.warranty,
          ReceiptGap.orderNumber,
        },
      );
    });
  });
}
