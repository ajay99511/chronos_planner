import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:chronosky/core/logger.dart';
import 'package:chronosky/core/result.dart';
import 'package:chronosky/features/purchases/data/store_policy.dart';
import 'package:chronosky/features/purchases/data/store_policy_repository.dart';

/// The store policies the user confirmed, as a [PolicyBook].
///
/// Advisory data: if they cannot be read, suggestions fall back to typical
/// policies, which are always labelled as such. So a read failure is logged
/// and leaves [book] typical-only rather than blocking anything.
class StorePolicyProvider extends ChangeNotifier {
  StorePolicyProvider(this._repository, {Logger logger = const NoOpLogger()})
      : _logger = logger {
    _sub = _repository.watchAll().listen(
      (policies) {
        _book = PolicyBook(confirmed: List.unmodifiable(policies));
        notifyListeners();
      },
      onError: (Object e, StackTrace st) =>
          _logger.error('Could not read store policies', e, st),
    );
  }

  final StorePolicyRepository _repository;
  final Logger _logger;
  late final StreamSubscription<List<StorePolicy>> _sub;
  PolicyBook _book = const PolicyBook();

  /// Every policy known now: confirmed ones over typical ones.
  PolicyBook get book => _book;

  Future<Result<void>> save(StorePolicy policy) => _repository.save(policy);

  Future<Result<void>> remove(String store, {String seller = ''}) =>
      _repository.remove(store, seller: seller);

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
