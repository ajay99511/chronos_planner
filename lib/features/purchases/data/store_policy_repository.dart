import 'package:chronosky/core/result.dart';
import 'package:chronosky/features/purchases/data/store_policy.dart';

/// Storage for policies the user confirmed per store or seller.
abstract class StorePolicyRepository {
  /// Every confirmed policy, re-emitted on any change.
  Stream<List<StorePolicy>> watchAll();

  /// Stores [policy], replacing any for the same store and seller.
  /// Fails with a [ValidationFailure] before touching the database if it
  /// breaks the rules.
  Future<Result<void>> save(StorePolicy policy);

  /// Forgets the policy for [store] and [seller] (empty for the whole
  /// store), so its typical policy applies again. Removing one that does not
  /// exist is not an error.
  Future<Result<void>> remove(String store, {String seller = ''});
}
