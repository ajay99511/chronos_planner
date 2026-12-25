import 'package:drift/drift.dart';

import 'package:chronosky/core/result.dart';
import 'package:chronosky/persistence/local/app_database.dart';
import 'package:chronosky/persistence/local/daos/purchase_dao.dart';
import 'package:chronosky/features/purchases/data/purchase_model.dart';
import 'package:chronosky/persistence/db_guard.dart';
import 'package:chronosky/features/purchases/data/purchase_repository.dart';
import 'package:chronosky/domain/calendar_date.dart';

/// Drift-backed [PurchaseRepository].
///
/// Owns the row↔model mapping so the DAO, which belongs to the persistence
/// foundation, never has to know the domain type.
class LocalPurchaseRepository implements PurchaseRepository {
  LocalPurchaseRepository(this._dao);

  final PurchaseDao _dao;

  @override
  Stream<List<Purchase>> watchAll() => _dao.watchAll().map(
        (rows) => [
          for (final row in rows)
            if (_toModel(row) case final purchase?) purchase,
        ],
      );

  @override
  Future<Result<void>> add(Purchase purchase) async {
    final invalid = _validate(purchase);
    if (invalid != null) return Failure(invalid);
    return guardDb(() => _dao.insertPurchase(_toCompanion(purchase)));
  }

  @override
  Future<Result<void>> update(Purchase purchase) async {
    final invalid = _validate(purchase);
    if (invalid != null) return Failure(invalid);
    return guardDb(() async {
      final found = await _dao.replacePurchase(_toCompanion(purchase));
      if (!found) {
        throw StateError('No purchase with id ${purchase.id} to update');
      }
    });
  }

  @override
  Future<Result<void>> updateAll(List<Purchase> purchases) async {
    for (final p in purchases) {
      final invalid = _validate(p);
      if (invalid != null) return Failure(invalid);
    }
    return guardDb(
      () => _dao.transaction(() async {
        for (final p in purchases) {
          final found = await _dao.replacePurchase(_toCompanion(p));
          // Throwing rolls back the ones already replaced.
          if (!found) throw StateError('No purchase with id ${p.id} to update');
        }
      }),
    );
  }

  @override
  Future<Result<void>> delete(String id) =>
      guardDb(() async => _dao.deleteById(id));

  ValidationFailure? _validate(Purchase p) => validatePurchaseFields(
        itemName: p.itemName,
        store: p.store,
        notes: p.notes,
        seller: p.seller,
        returnWindowDays: p.returnWindowDays,
        warranty: p.warranty,
        returnLeadDays: p.returnLeadDays,
        orderNumber: p.orderNumber,
        quantity: p.quantity,
        priceCents: p.priceCents,
      );

  /// Maps a row, or returns null for one whose date cannot be read.
  ///
  /// The SQL CHECK makes an unreadable date impossible for rows this schema
  /// wrote; skipping rather than throwing means a single bad row from some
  /// future path cannot take the whole list — and every reminder — down with
  /// it.
  static Purchase? _toModel(PurchaseRow row) {
    final start = CalendarDate.tryParse(row.startDate);
    if (start == null) return null;
    return Purchase(
      id: row.id,
      itemName: row.itemName,
      store: row.store,
      seller: row.seller,
      startDate: start,
      returnWindowDays: row.returnWindowDays,
      warranty: _warrantyOf(row),
      notes: row.notes,
      status: PurchaseStatus.fromName(row.status),
      remindersEnabled: row.remindersEnabled,
      returnLeadDays: row.returnLeadDays,
      isDemo: row.isDemo,
      receiptId: row.receiptId,
      orderNumber: row.orderNumber,
      quantity: row.quantity,
      priceCents: row.priceCents,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
    );
  }

  /// The row's warranty, or null when none is tracked. The SQL CHECKs keep
  /// the amount and unit set together and in range; an unknown unit from
  /// some future version reads as no warranty rather than a wrong one.
  static PolicyLength? _warrantyOf(PurchaseRow row) {
    final amount = row.warrantyAmount;
    final unit = DurationUnit.fromStored(row.warrantyUnit);
    return amount == null || unit == null ? null : PolicyLength(amount, unit);
  }

  static PurchasesCompanion _toCompanion(Purchase p) => PurchasesCompanion(
        id: Value(p.id),
        itemName: Value(p.itemName),
        store: Value(p.store),
        seller: Value(p.seller),
        startDate: Value(p.startDate.iso),
        returnWindowDays: Value(p.returnWindowDays),
        warrantyAmount: Value(p.warranty?.amount),
        warrantyUnit: Value(p.warranty?.unit.name),
        notes: Value(p.notes),
        status: Value(p.status.name),
        remindersEnabled: Value(p.remindersEnabled),
        returnLeadDays: Value(p.returnLeadDays),
        isDemo: Value(p.isDemo),
        receiptId: Value(p.receiptId),
        orderNumber: Value(p.orderNumber),
        quantity: Value(p.quantity),
        priceCents: Value(p.priceCents),
        createdAt: Value(p.createdAt),
        updatedAt: Value(p.updatedAt),
      );
}
