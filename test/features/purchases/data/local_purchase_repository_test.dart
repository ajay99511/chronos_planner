import 'package:chronosky/core/result.dart';
import 'package:chronosky/persistence/local/app_database.dart';
import 'package:chronosky/features/purchases/data/purchase_model.dart';
import 'package:chronosky/features/purchases/data/local_purchase_repository.dart';
import 'package:chronosky/domain/calendar_date.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_purchase_repository.dart';

/// The purchases table against a real (in-memory) SQLite, created the way a
/// fresh install creates it.
void main() {
  late AppDatabase db;
  late LocalPurchaseRepository repo;

  setUp(() {
    db = AppDatabase.forTesting(DatabaseConnection(NativeDatabase.memory()));
    repo = LocalPurchaseRepository(db.purchaseDao);
  });

  tearDown(() => db.close());

  group('repository', () {
    test('round-trips every field', () async {
      final p = purchaseFixture(
        startDate: CalendarDate(2028, 2, 29),
        warrantyMonths: 24,
        status: PurchaseStatus.kept,
        remindersEnabled: false,
        returnLeadDays: 7,
        isDemo: true,
      ).copyWith(notes: 'Order #123');
      expect(await repo.add(p), isA<Success<void>>());

      final stored = (await repo.watchAll().first).single;
      expect(stored, p);
    });

    test('the date is stored as YYYY-MM-DD text', () async {
      await repo.add(purchaseFixture(startDate: CalendarDate(2027, 3, 9)));
      final row =
          await db.customSelect('SELECT start_date FROM purchases').getSingle();
      expect(row.read<String>('start_date'), '2027-03-09');
    });

    test('watchAll emits on insert, update, status change and delete',
        () async {
      final emissions = <int>[];
      final statuses = <PurchaseStatus?>[];
      final sub = repo.watchAll().listen((list) {
        emissions.add(list.length);
        statuses.add(list.isEmpty ? null : list.single.status);
      });
      addTearDown(sub.cancel);
      Future<void> settle() => pumpEventQueue(times: 20);

      await settle();
      final p = purchaseFixture();
      await repo.add(p);
      await settle();
      await repo.update(p.copyWith(itemName: 'Earbuds'));
      await settle();
      await repo.update(p.copyWith(status: PurchaseStatus.returned));
      await settle();
      await repo.delete(p.id);
      await settle();

      expect(emissions, [0, 1, 1, 1, 0]);
      expect(statuses, [
        null,
        PurchaseStatus.open,
        PurchaseStatus.open,
        PurchaseStatus.returned,
        null,
      ]);
    });

    test('rejects invalid fields before reaching the database', () async {
      final result = await repo.add(purchaseFixture(returnWindowDays: 0));
      expect((result as Failure).failure, isA<ValidationFailure>());
      expect(await repo.watchAll().first, isEmpty);
    });

    test('updating a purchase that does not exist is a failure', () async {
      expect(await repo.update(purchaseFixture()), isA<Failure<void>>());
    });

    test('updateAll changes every item together', () async {
      await repo.add(purchaseFixture(id: 'a', receiptId: 'r'));
      await repo.add(purchaseFixture(id: 'b', receiptId: 'r'));

      final result = await repo.updateAll([
        purchaseFixture(id: 'a', receiptId: 'r', store: 'Best Buy'),
        purchaseFixture(id: 'b', receiptId: 'r', store: 'Best Buy'),
      ]);

      expect(result, isA<Success<void>>());
      final stores = (await repo.watchAll().first).map((p) => p.store);
      expect(stores, everyElement('Best Buy'));
    });

    test('updateAll changes nothing if one item is missing', () async {
      await repo.add(purchaseFixture(id: 'a', receiptId: 'r'));

      final result = await repo.updateAll([
        purchaseFixture(id: 'a', receiptId: 'r', store: 'Best Buy'),
        purchaseFixture(id: 'gone', receiptId: 'r', store: 'Best Buy'),
      ]);

      expect(result, isA<Failure<void>>());
      expect(
        (await repo.watchAll().first).single.store,
        'Amazon',
        reason: 'the first replacement is rolled back',
      );
    });

    test('deleting a missing purchase is not an error', () async {
      expect(await repo.delete('nope'), isA<Success<void>>());
    });

    test('a row with an unreadable date is skipped, not fatal', () async {
      await repo.add(purchaseFixture(id: 'good'));
      // Only possible by bypassing the CHECK, which a future raw-SQL path or a
      // hand-edited file could do.
      await db.customStatement('PRAGMA ignore_check_constraints = ON');
      await db.customStatement(
        'INSERT INTO purchases (id, item_name, start_date, return_window_days) '
        "VALUES ('bad', 'Broken', 'not-a-date', 30)",
      );
      await db.customStatement('PRAGMA ignore_check_constraints = OFF');

      final ids = (await repo.watchAll().first).map((p) => p.id);
      expect(ids, ['good']);
    });
  });

  group('SQL constraints (ADR 0004)', () {
    Future<void> insert({
      String id = 'x',
      String itemName = 'Mug',
      String store = '',
      String notes = '',
      String startDate = '2026-12-01',
      int? window = 30,
      int? warranty,
      String? warrantyUnit,
      String status = 'open',
      int lead = 3,
      String seller = '',
    }) =>
        db.customStatement(
          'INSERT INTO purchases (id, item_name, store, notes, start_date, '
          'return_window_days, warranty_amount, warranty_unit, status, '
          'return_lead_days, seller) '
          'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
          [
            id,
            itemName,
            store,
            notes,
            startDate,
            window,
            warranty,
            warrantyUnit ?? (warranty == null ? null : 'month'),
            status,
            lead,
            seller,
          ],
        );

    test('a valid row is accepted', () async {
      await insert();
      await insert(id: 'y', warranty: 2, warrantyUnit: 'year');
      await insert(id: 'd', window: null, warranty: 90, warrantyUnit: 'day');
      final rows = await db.customSelect('SELECT id FROM purchases').get();
      expect(rows, hasLength(3));
    });

    final rejected = <String, Future<void> Function()>{
      'blank name': () => insert(itemName: '   '),
      'name over 200': () => insert(itemName: 'x' * 201),
      'store over 100': () => insert(store: 's' * 101),
      'notes over 1000': () => insert(notes: 'n' * 1001),
      'malformed date': () => insert(startDate: '2026-1-01'),
      'impossible date': () => insert(startDate: '2026-02-30'),
      'month 13': () => insert(startDate: '2026-13-01'),
      'window 0': () => insert(window: 0),
      'window 366': () => insert(window: 366),
      'warranty 0': () => insert(warranty: 0),
      'warranty 241': () => insert(warranty: 241),
      'warranty 7306 days': () => insert(warranty: 7306, warrantyUnit: 'day'),
      'warranty 21 years': () => insert(warranty: 21, warrantyUnit: 'year'),
      'warranty in weeks': () => insert(warranty: 4, warrantyUnit: 'week'),
      'warranty unit without amount': () =>
          insert(window: 30, warrantyUnit: 'month'),
      'seller over 100': () => insert(seller: 's' * 101),
      'tracks nothing': () => insert(window: null),
      'unknown status': () => insert(status: 'lost'),
      'lead 0': () => insert(lead: 0),
      'lead 31': () => insert(lead: 31),
    };
    rejected.forEach((name, attempt) {
      test('rejects $name', () async {
        await expectLater(attempt(), throwsA(isA<Exception>()));
      });
    });

    test('limits in SQL match the model', () {
      // The CHECK literals cannot reference these constants (drift's
      // generator would drop them), so this keeps the two from drifting.
      expect(PurchaseLimits.maxItemName, 200);
      expect(PurchaseLimits.maxStore, 100);
      expect(PurchaseLimits.maxNotes, 1000);
      expect(PurchaseLimits.maxReturnWindowDays, 365);
      expect(PolicyLength.maxWarranty, {
        DurationUnit.day: 7305,
        DurationUnit.month: 240,
        DurationUnit.year: 20,
      });
      expect(PurchaseLimits.maxSeller, 100);
      expect(PurchaseLimits.minLeadDays, 1);
      expect(PurchaseLimits.maxLeadDays, 30);
      expect(
        PurchaseStatus.values.map((s) => s.name),
        ['open', 'returned', 'kept'],
      );
    });
  });
}
