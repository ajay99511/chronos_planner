import 'package:chronosky/core/result.dart';
import 'package:chronosky/features/purchases/data/local_receipt_finding_repository.dart';
import 'package:chronosky/features/purchases/data/policy_length.dart';
import 'package:chronosky/features/purchases/data/receipt_finding.dart';
import 'package:chronosky/features/purchases/data/receipt_finding_repository.dart';
import 'package:chronosky/features/purchases/data/store_policy.dart';
import 'package:chronosky/persistence/local/app_database.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late LocalReceiptFindingRepository repo;

  setUp(() {
    db = AppDatabase.forTesting(DatabaseConnection(NativeDatabase.memory()));
    repo = LocalReceiptFindingRepository(db.receiptFindingDao);
  });

  tearDown(() => db.close());

  ReceiptFinding finding(int n) => ReceiptFinding(
        observedAt: DateTime(2026, 12, 1).add(Duration(minutes: n)),
        store: 'Store $n',
        parserVersion: 2,
        itemCount: 3,
        itemsWithPrice: 2,
        itemsWithReturnBy: 1,
        itemsWithWarranty: 0,
        sellerCount: 1,
        hasDate: true,
        hasOrderNumber: false,
        holiday: false,
        printedWindowDays: 30,
        printedWarranty: const PolicyLength(90, DurationUnit.day),
        suggestedWindow: const Sourced(30, ValueSource.printed),
        savedWindowDays: 30,
        savedWarranty: const PolicyLength(1, DurationUnit.year),
      );

  test('round-trips a finding', () async {
    expect(await repo.record(finding(1)), isA<Success<void>>());
    expect((await repo.watchAll().first).single, finding(1));
  });

  test('keeps only the newest ${ReceiptFindingRepository.keep}', () async {
    for (var i = 0; i <= ReceiptFindingRepository.keep; i++) {
      await repo.record(finding(i));
    }
    final all = await repo.watchAll().first;
    expect(all, hasLength(ReceiptFindingRepository.keep));
    expect(all.first.store, 'Store 1', reason: 'the oldest went first');
  });

  test('a dismissal is kept once, whatever the store spelling', () async {
    await repo.dismiss(
      const SuggestionDismissal(store: 'Walmart', field: 'window', value: '30'),
    );
    await repo.dismiss(
      const SuggestionDismissal(
        store: 'walmart ',
        field: 'window',
        value: '30',
      ),
    );
    expect(await repo.watchDismissals().first, [
      const SuggestionDismissal(store: 'walmart', field: 'window', value: '30'),
    ]);
  });

  test('the table holds only the columns ADR 0023 allows', () async {
    // The privacy guard: a column added here must first be justified in
    // ADR 0023, then added to this list.
    final cols =
        await db.customSelect('PRAGMA table_info(receipt_findings)').get();
    expect(
      [for (final c in cols) c.read<String>('name')],
      unorderedEquals([
        'id',
        'observed_at',
        'store',
        'parser_version',
        'item_count',
        'items_with_price',
        'items_with_return_by',
        'items_with_warranty',
        'seller_count',
        'has_date',
        'has_order_number',
        'holiday',
        'printed_window_days',
        'printed_warranty_amount',
        'printed_warranty_unit',
        'suggested_window_days',
        'suggested_window_source',
        'saved_window_days',
        'saved_warranty_amount',
        'saved_warranty_unit',
      ]),
    );
  });
}
