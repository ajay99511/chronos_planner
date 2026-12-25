import 'package:flutter/foundation.dart';

import 'package:chronosky/features/purchases/data/policy_length.dart';
import 'package:chronosky/features/purchases/data/store_presets.dart';

/// Where a suggested value came from, in the order one beats another.
///
/// Shown beside every suggestion, so the user can tell a fact from a guess:
/// a typical window is not a promise, and a printed date is.
enum ValueSource {
  /// Printed on this receipt.
  printed,

  /// Printed on this receipt, and longer than the store's usual window
  /// because of a holiday extension (Amazon's January 31st). A fact for
  /// this item, but not the store's policy.
  holiday,

  /// A policy the user confirmed for this store or seller.
  yourPolicy,

  /// The store's typical policy (`StorePreset`): a starting point to check.
  typical,

  /// Nothing known.
  none,
}

/// A suggested value and where it came from.
@immutable
class Sourced<T> {
  const Sourced(this.value, this.source);

  /// Nothing known.
  const Sourced.none()
      : value = null,
        source = ValueSource.none;

  final T? value;
  final ValueSource source;

  @override
  bool operator ==(Object other) =>
      other is Sourced<T> && other.value == value && other.source == source;

  @override
  int get hashCode => Object.hash(value, source);

  @override
  String toString() => 'Sourced($value, ${source.name})';
}

/// What a store, or one seller at a store, usually allows, as the user
/// confirmed it. Either field may be unknown.
@immutable
class StorePolicy {
  const StorePolicy({
    required this.store,
    this.seller = '',
    this.returnWindowDays,
    this.warranty,
  });

  /// The store as the user named it ("Amazon").
  final String store;

  /// A seller at [store] ("CBAZY"), or empty for the store as a whole.
  final String seller;
  final int? returnWindowDays;
  final PolicyLength? warranty;

  /// How a store or seller name is compared: case, spacing and surrounding
  /// space do not make a different store.
  static String key(String name) =>
      name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  bool matches(String store, String seller) =>
      key(this.store) == key(store) && key(this.seller) == key(seller);
}

/// Every policy the app knows, and the order they apply in: a seller's
/// confirmed policy, then its store's, then the store's typical one.
@immutable
class PolicyBook {
  const PolicyBook({this.confirmed = const []});

  /// Policies the user confirmed.
  final List<StorePolicy> confirmed;

  StorePolicy? _find(String store, String seller) {
    for (final p in confirmed) {
      if (p.matches(store, seller)) return p;
    }
    return null;
  }

  /// The return window for [store], or for [seller] there when the user
  /// confirmed one for that seller.
  Sourced<int> returnWindow(String store, {String seller = ''}) {
    if (seller.trim().isNotEmpty) {
      final own = _find(store, seller)?.returnWindowDays;
      if (own != null) return Sourced(own, ValueSource.yourPolicy);
    }
    final storeWide = _find(store, '')?.returnWindowDays;
    if (storeWide != null) return Sourced(storeWide, ValueSource.yourPolicy);
    final typical = storePresetFor(store)?.returnWindowDays;
    if (typical != null) return Sourced(typical, ValueSource.typical);
    return const Sourced.none();
  }

  /// The warranty for [store], or for [seller] there. There is no typical
  /// warranty: it depends on the product, not the store.
  Sourced<PolicyLength> warranty(String store, {String seller = ''}) {
    if (seller.trim().isNotEmpty) {
      final own = _find(store, seller)?.warranty;
      if (own != null) return Sourced(own, ValueSource.yourPolicy);
    }
    final storeWide = _find(store, '')?.warranty;
    if (storeWide != null) return Sourced(storeWide, ValueSource.yourPolicy);
    return const Sourced.none();
  }

  /// Only the policy confirmed for this exact seller, for an item whose
  /// seller's policy differs from its store's.
  Sourced<int> sellerReturnWindow(String store, String seller) {
    if (seller.trim().isEmpty) return const Sourced.none();
    final own = _find(store, seller)?.returnWindowDays;
    return own == null
        ? const Sourced.none()
        : Sourced(own, ValueSource.yourPolicy);
  }

  /// See [sellerReturnWindow].
  Sourced<PolicyLength> sellerWarranty(String store, String seller) {
    if (seller.trim().isEmpty) return const Sourced.none();
    final own = _find(store, seller)?.warranty;
    return own == null
        ? const Sourced.none()
        : Sourced(own, ValueSource.yourPolicy);
  }
}
