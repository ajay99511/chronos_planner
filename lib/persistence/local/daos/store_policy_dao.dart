import 'package:drift/drift.dart';

import 'package:chronosky/persistence/local/app_database.dart';
import 'package:chronosky/persistence/local/tables.dart';

part 'store_policy_dao.g.dart';

/// Row-level access to [StorePolicies]. Rows only; the mapping to the
/// domain type lives in `LocalStorePolicyRepository`, for the reason
/// `PurchaseDao` gives.
@DriftAccessor(tables: [StorePolicies])
class StorePolicyDao extends DatabaseAccessor<AppDatabase>
    with _$StorePolicyDaoMixin {
  StorePolicyDao(super.db);

  Stream<List<StorePolicyRow>> watchAll() => select(storePolicies).watch();

  /// Inserts the policy, or replaces the one for the same store and seller.
  Future<void> upsert(StorePoliciesCompanion row) =>
      into(storePolicies).insertOnConflictUpdate(row);

  Future<int> deleteFor(String storeKey, String sellerKey) =>
      (delete(storePolicies)
            ..where(
              (p) =>
                  p.storeKey.equals(storeKey) & p.sellerKey.equals(sellerKey),
            ))
          .go();
}
