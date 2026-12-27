import 'package:drift/drift.dart';

import 'package:chronosky/core/result.dart';
import 'package:chronosky/features/purchases/data/policy_length.dart';
import 'package:chronosky/features/purchases/data/store_policy.dart';
import 'package:chronosky/features/purchases/data/store_policy_repository.dart';
import 'package:chronosky/persistence/db_guard.dart';
import 'package:chronosky/persistence/local/app_database.dart';
import 'package:chronosky/persistence/local/daos/store_policy_dao.dart';

/// Drift-backed [StorePolicyRepository]; owns the row/model mapping.
class LocalStorePolicyRepository implements StorePolicyRepository {
  LocalStorePolicyRepository(this._dao, {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final StorePolicyDao _dao;
  final DateTime Function() _clock;

  @override
  Stream<List<StorePolicy>> watchAll() => _dao.watchAll().map(
        (rows) => [for (final row in rows) _toModel(row)],
      );

  @override
  Future<Result<void>> save(StorePolicy policy) async {
    final invalid = validateStorePolicy(policy);
    if (invalid != null) return Failure(invalid);
    return guardDb(
      () => _dao.upsert(
        StorePoliciesCompanion(
          storeKey: Value(StorePolicy.key(policy.store)),
          sellerKey: Value(StorePolicy.key(policy.seller)),
          store: Value(policy.store.trim()),
          seller: Value(policy.seller.trim()),
          returnWindowDays: Value(policy.returnWindowDays),
          warrantyAmount: Value(policy.warranty?.amount),
          warrantyUnit: Value(policy.warranty?.unit.name),
          updatedAt: Value(_clock()),
        ),
      ),
    );
  }

  @override
  Future<Result<void>> remove(String store, {String seller = ''}) => guardDb(
        () => _dao.deleteFor(StorePolicy.key(store), StorePolicy.key(seller)),
      );

  static StorePolicy _toModel(StorePolicyRow row) {
    final amount = row.warrantyAmount;
    final unit = DurationUnit.fromStored(row.warrantyUnit);
    return StorePolicy(
      store: row.store,
      seller: row.seller,
      returnWindowDays: row.returnWindowDays,
      warranty:
          amount == null || unit == null ? null : PolicyLength(amount, unit),
    );
  }
}
