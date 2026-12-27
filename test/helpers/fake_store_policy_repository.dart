import 'dart:async';

import 'package:chronosky/core/result.dart';
import 'package:chronosky/features/purchases/data/store_policy.dart';
import 'package:chronosky/features/purchases/data/store_policy_repository.dart';

/// An in-memory [StorePolicyRepository] that behaves like the real one: it
/// validates, replaces by store and seller, and replays the current list to
/// each new listener.
class FakeStorePolicyRepository implements StorePolicyRepository {
  FakeStorePolicyRepository([Iterable<StorePolicy> initial = const []]) {
    for (final p in initial) {
      _byKey[_key(p.store, p.seller)] = p;
    }
  }

  final Map<String, StorePolicy> _byKey = {};
  final StreamController<List<StorePolicy>> _changes =
      StreamController.broadcast();

  /// When set, every write fails with this.
  AppFailure? failWrites;

  List<StorePolicy> get all => List.unmodifiable(_byKey.values);

  static String _key(String store, String seller) =>
      '${StorePolicy.key(store)}|${StorePolicy.key(seller)}';

  @override
  Stream<List<StorePolicy>> watchAll() async* {
    yield all;
    yield* _changes.stream;
  }

  @override
  Future<Result<void>> save(StorePolicy policy) async {
    final failure = failWrites;
    if (failure != null) return Failure(failure);
    final invalid = validateStorePolicy(policy);
    if (invalid != null) return Failure(invalid);
    _byKey[_key(policy.store, policy.seller)] = policy;
    _changes.add(all);
    return const Success(null);
  }

  @override
  Future<Result<void>> remove(String store, {String seller = ''}) async {
    final failure = failWrites;
    if (failure != null) return Failure(failure);
    _byKey.remove(_key(store, seller));
    _changes.add(all);
    return const Success(null);
  }
}
