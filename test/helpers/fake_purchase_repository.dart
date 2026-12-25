import 'dart:async';

import 'package:chronosky/core/result.dart';
import 'package:chronosky/features/purchases/data/purchase_model.dart';
import 'package:chronosky/features/purchases/data/purchase_repository.dart';
import 'package:chronosky/domain/calendar_date.dart';

/// An in-memory [PurchaseRepository] that behaves like the real one: it
/// validates, emits the whole list on every change, and replays the current
/// list to each new listener.
///
/// A fake rather than a mock because the screens under test react to the
/// stream, and stubbing a stream per interaction would test the stubs.
class FakePurchaseRepository implements PurchaseRepository {
  FakePurchaseRepository([Iterable<Purchase> initial = const []]) {
    for (final p in initial) {
      _byId[p.id] = p;
    }
  }

  final Map<String, Purchase> _byId = {};
  final StreamController<List<Purchase>> _changes =
      StreamController<List<Purchase>>.broadcast();

  /// When set, every write fails with this.
  AppFailure? failWrites;

  List<Purchase> get all => List.unmodifiable(_byId.values);

  void _emit() => _changes.add(all);

  @override
  Stream<List<Purchase>> watchAll() async* {
    yield all;
    yield* _changes.stream;
  }

  Future<Result<void>> _write(Purchase p, {required bool mustExist}) async {
    final failure = failWrites;
    if (failure != null) return Failure(failure);
    final invalid = validatePurchaseFields(
      itemName: p.itemName,
      store: p.store,
      notes: p.notes,
      returnWindowDays: p.returnWindowDays,
      warranty: p.warranty,
      returnLeadDays: p.returnLeadDays,
    );
    if (invalid != null) return Failure(invalid);
    if (mustExist != _byId.containsKey(p.id)) {
      return Failure(DatabaseFailure('id ${p.id} ${mustExist ? 'missing' : 'taken'}'));
    }
    _byId[p.id] = p;
    _emit();
    return const Success(null);
  }

  @override
  Future<Result<void>> add(Purchase purchase) =>
      _write(purchase, mustExist: false);

  @override
  Future<Result<void>> update(Purchase purchase) =>
      _write(purchase, mustExist: true);

  @override
  Future<Result<void>> updateAll(List<Purchase> purchases) async {
    final failure = failWrites;
    if (failure != null) return Failure(failure);
    for (final p in purchases) {
      if (!_byId.containsKey(p.id)) {
        return Failure(DatabaseFailure('id ${p.id} missing'));
      }
    }
    for (final p in purchases) {
      _byId[p.id] = p;
    }
    _emit();
    return const Success(null);
  }

  @override
  Future<Result<void>> delete(String id) async {
    final failure = failWrites;
    if (failure != null) return Failure(failure);
    _byId.remove(id);
    _emit();
    return const Success(null);
  }
}

/// A valid purchase. Override only what the test is about.
Purchase purchaseFixture({
  String id = 'p-1',
  String itemName = 'Headphones',
  String store = 'Amazon',
  CalendarDate? startDate,
  int? returnWindowDays = 30,
  int? warrantyMonths,
  PurchaseStatus status = PurchaseStatus.open,
  bool remindersEnabled = true,
  int returnLeadDays = 3,
  bool isDemo = false,
  String? receiptId,
  String orderNumber = '',
  int quantity = 1,
  int? priceCents,
  DateTime? updatedAt,
}) =>
    Purchase(
      id: id,
      itemName: itemName,
      store: store,
      startDate: startDate ?? CalendarDate(2026, 12, 1),
      returnWindowDays: returnWindowDays,
      warranty: warrantyMonths == null
          ? null
          : PolicyLength(warrantyMonths, DurationUnit.month),
      status: status,
      remindersEnabled: remindersEnabled,
      returnLeadDays: returnLeadDays,
      isDemo: isDemo,
      receiptId: receiptId,
      orderNumber: orderNumber,
      quantity: quantity,
      priceCents: priceCents,
      createdAt: DateTime(2026, 12, 1),
      updatedAt: updatedAt ?? DateTime(2026, 12, 1),
    );
