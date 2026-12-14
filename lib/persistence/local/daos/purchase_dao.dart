import 'package:drift/drift.dart';

import 'package:chronosky/persistence/local/app_database.dart';
import 'package:chronosky/persistence/local/tables.dart';

part 'purchase_dao.g.dart';

/// Row-level access to [Purchases].
///
/// Returns drift rows, never the domain model: this file belongs to the
/// persistence foundation, and importing a feature's model from here would
/// make the foundation depend on the feature. The mapping lives in
/// `LocalPurchaseRepository`.
@DriftAccessor(tables: [Purchases])
class PurchaseDao extends DatabaseAccessor<AppDatabase>
    with _$PurchaseDaoMixin {
  PurchaseDao(super.db);

  /// Every purchase. Ordering for display is a domain rule (soonest live
  /// deadline first), so it is applied above this layer.
  Stream<List<PurchaseRow>> watchAll() => select(purchases).watch();

  Future<void> insertPurchase(PurchasesCompanion row) =>
      into(purchases).insert(row);

  /// Replaces the row with the same id; false if there was none.
  Future<bool> replacePurchase(PurchasesCompanion row) =>
      update(purchases).replace(row);

  Future<int> deleteById(String id) =>
      (delete(purchases)..where((p) => p.id.equals(id))).go();
}
