import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:chronosky/core/result.dart';
import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/features/purchases/data/purchase_model.dart';
import 'package:chronosky/features/purchases/data/purchase_repository.dart';

/// State for the Receipts tab: the purchases, and the writes made from it.
///
/// Holds them unsorted and unfiltered. Sort order depends on today's date and
/// visibility on the demo switch, both of which the screen already knows, so
/// deriving them there keeps this free of a clock and of settings.
class PurchaseProvider extends ChangeNotifier {
  PurchaseProvider(
    this._repository, {
    Duration retryBaseDelay = const Duration(seconds: 1),
    DateTime Function()? clock,
  })  : _retryBaseDelay = retryBaseDelay,
        _clock = clock ?? DateTime.now {
    _subscribe();
  }

  final PurchaseRepository _repository;
  final Duration _retryBaseDelay;
  final DateTime Function() _clock;

  /// Resubscribe attempts before giving up and leaving [loadError] set.
  static const int maxSubscribeRetries = 5;

  StreamSubscription<List<Purchase>>? _sub;
  Timer? _retryTimer;
  int _retryAttempt = 0;
  bool _gaveUp = false;
  bool _disposed = false;

  List<Purchase> _purchases = const [];
  bool _loaded = false;
  String? _loadError;

  /// Every purchase, in storage order.
  List<Purchase> get purchases => _purchases;

  /// Whether the first emission has arrived, so an empty list means "none"
  /// rather than "not yet".
  bool get loaded => _loaded;

  /// Why the list could not be read, while it cannot.
  String? get loadError => _loadError;

  void _subscribe() {
    _sub?.cancel();
    _sub = _repository.watchAll().listen(
      (items) {
        if (_disposed) return;
        _purchases = items;
        _loaded = true;
        _loadError = null;
        _retryAttempt = 0;
        notifyListeners();
      },
      onError: _handleStreamError,
    );
  }

  /// Same bounded, doubling backoff as the other providers: a dropped stream
  /// must not end the screen for the session, nor retry forever.
  void _handleStreamError(Object error) {
    if (_disposed) return;
    _loadError = 'Could not load purchases: $error';
    _gaveUp = _retryAttempt >= maxSubscribeRetries;
    notifyListeners();
    if (_gaveUp) return;
    final delay = _retryBaseDelay * (1 << _retryAttempt);
    _retryAttempt++;
    _retryTimer?.cancel();
    _retryTimer = Timer(delay, () {
      if (!_disposed) _subscribe();
    });
  }

  /// Whether the provider is still trying to read the list on its own after
  /// a failure. False once the retries are used up: the screen then offers
  /// [retry] rather than promising a retry that will not come.
  bool get retrying => _loadError != null && !_gaveUp;

  /// Tries to read the list again now, starting a fresh round of retries.
  void retry() {
    if (_disposed) return;
    _retryTimer?.cancel();
    _retryAttempt = 0;
    _gaveUp = false;
    _subscribe();
  }

  /// Stores a new purchase.
  Future<Result<void>> add(Purchase purchase) => _repository.add(purchase);

  /// Saves edits, stamping [Purchase.updatedAt].
  Future<Result<void>> save(Purchase purchase) =>
      _repository.update(purchase.copyWith(updatedAt: _clock()));

  /// Changes what a whole receipt shares — its store, order number and,
  /// when [date] is given, the date every item counts from — in one write,
  /// so it never ends up half-changed. Return and warranty deadlines follow
  /// the new date, because they are derived from it.
  Future<Result<void>> saveReceipt(
    ReceiptGroup receipt, {
    required String store,
    required String orderNumber,
    CalendarDate? date,
  }) {
    final now = _clock();
    return _repository.updateAll([
      for (final p in receipt.items)
        p.copyWith(
          store: store,
          orderNumber: orderNumber,
          startDate: date,
          updatedAt: now,
        ),
    ]);
  }

  /// Marks a purchase returned, kept, or open again.
  ///
  /// The reminder consequences follow from the notification projection, not
  /// from anything done here: the coordinator re-syncs on the change.
  Future<Result<void>> setStatus(Purchase purchase, PurchaseStatus status) =>
      save(purchase.copyWith(status: status));

  /// Deletes a purchase. Returns the removed purchase on success so the
  /// caller can offer an undo through [restore].
  Future<Result<Purchase>> delete(Purchase purchase) async {
    final result = await _repository.delete(purchase.id);
    return switch (result) {
      Success() => Success(purchase),
      Failure(:final failure) => Failure(failure),
    };
  }

  /// Puts back a purchase removed by [delete], with its original id, so
  /// anything keyed on it — its notification ids included — is unchanged.
  Future<Result<void>> restore(Purchase purchase) => _repository.add(purchase);

  @override
  void dispose() {
    _disposed = true;
    _retryTimer?.cancel();
    _sub?.cancel();
    super.dispose();
  }
}
