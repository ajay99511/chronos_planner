import 'package:chronosky/core/result.dart';
import 'package:chronosky/features/purchases/data/local_store_policy_repository.dart';
import 'package:chronosky/features/purchases/data/policy_length.dart';
import 'package:chronosky/features/purchases/data/store_policy.dart';
import 'package:chronosky/persistence/local/app_database.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Store policies against a real (in-memory) SQLite, as a fresh install
/// creates it.
void main() {
  late AppDatabase db;
  late LocalStorePolicyRepository repo;

  setUp(() {
    db = AppDatabase.forTesting(DatabaseConnection(NativeDatabase.memory()));
    repo = LocalStorePolicyRepository(db.storePolicyDao);
  });

  tearDown(() => db.close());

  test('round-trips a store policy and a seller policy', () async {
    const store = StorePolicy(store: 'Costco', returnWindowDays: 90);
    const seller = StorePolicy(
      store: 'Amazon',
      seller: 'CBAZY',
      returnWindowDays: 14,
      warranty: PolicyLength(1, DurationUnit.year),
    );
    expect(await repo.save(store), isA<Success<void>>());
    expect(await repo.save(seller), isA<Success<void>>());

    expect(await repo.watchAll().first, unorderedEquals([store, seller]));
  });

  test('one policy per store and seller, whatever the case or spacing',
      () async {
    await repo.save(const StorePolicy(store: 'Costco', returnWindowDays: 90));
    await repo.save(const StorePolicy(store: ' costco ', returnWindowDays: 45));

    final all = await repo.watchAll().first;
    expect(all, hasLength(1));
    expect(all.single.returnWindowDays, 45);
    expect(all.single.store, 'costco', reason: 'the name as last written');
  });

  test('removing a policy leaves the others', () async {
    await repo.save(const StorePolicy(store: 'Amazon', returnWindowDays: 30));
    await repo.save(
      const StorePolicy(store: 'Amazon', seller: 'CBAZY', returnWindowDays: 14),
    );

    expect(await repo.remove('amazon', seller: 'cbazy'), isA<Success<void>>());

    final all = await repo.watchAll().first;
    expect(all.single.seller, '');
    expect(await repo.remove('Nowhere'), isA<Success<void>>());
  });

  test('a policy that breaks the rules is refused before the database',
      () async {
    for (final bad in const [
      StorePolicy(store: '  ', returnWindowDays: 30),
      StorePolicy(store: 'Target'),
      StorePolicy(store: 'Target', returnWindowDays: 366),
      StorePolicy(
          store: 'Target', warranty: PolicyLength(21, DurationUnit.year),),
    ]) {
      expect(await repo.save(bad), isA<Failure<void>>(), reason: '$bad');
    }
    expect(await repo.watchAll().first, isEmpty);
  });

  group('SQL constraints, for rows that bypass the repository', () {
    Future<void> insert(String values) => db.customStatement(
          'INSERT INTO store_policies (store_key, seller_key, store, seller, '
          'return_window_days, warranty_amount, warranty_unit) VALUES '
          '($values)',
        );

    test('a valid row is accepted', () async {
      await insert("'target', '', 'Target', '', 90, NULL, NULL");
      await insert("'amazon', 'x', 'Amazon', 'X', NULL, 2, 'year'");
    });

    for (final (name, values) in [
      ('blank store', "'a', '', '  ', '', 30, NULL, NULL"),
      ('window 0', "'a', '', 'A', '', 0, NULL, NULL"),
      ('tracks nothing', "'a', '', 'A', '', NULL, NULL, NULL"),
      ('warranty in weeks', "'a', '', 'A', '', NULL, 4, 'week'"),
      ('unit without amount', "'a', '', 'A', '', 30, NULL, 'month'"),
    ]) {
      test('rejects $name', () async {
        await expectLater(insert(values), throwsA(isA<Exception>()));
      });
    }
  });
}
