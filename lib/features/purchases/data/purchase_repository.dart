import 'package:chronosky/core/result.dart';
import 'package:chronosky/features/purchases/data/purchase_model.dart';

/// Storage for purchases being tracked for a return or a warranty.
abstract class PurchaseRepository {
  /// Every purchase, re-emitted on any change. Unordered: display order is a
  /// domain rule ([sortPurchases]) that depends on today's date.
  Stream<List<Purchase>> watchAll();

  /// Stores a new purchase. Fails with a [ValidationFailure] before touching
  /// the database if the fields break the rules.
  Future<Result<void>> add(Purchase purchase);

  /// Replaces an existing purchase, validated the same way as [add].
  Future<Result<void>> update(Purchase purchase);

  /// Replaces several purchases together: all of them, or none. For edits
  /// to a whole receipt, which must never leave it half-changed.
  Future<Result<void>> updateAll(List<Purchase> purchases);

  /// Removes a purchase. Removing one that does not exist is not an error.
  Future<Result<void>> delete(String id);
}
