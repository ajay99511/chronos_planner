import 'package:drift/drift.dart';

import 'package:chronosky/core/logger.dart';
import 'package:chronosky/core/result.dart';
import 'package:chronosky/features/purchases/data/policy_length.dart';
import 'package:chronosky/features/purchases/data/receipt_finding.dart';
import 'package:chronosky/features/purchases/data/receipt_finding_repository.dart';
import 'package:chronosky/features/purchases/data/store_policy.dart';
import 'package:chronosky/persistence/db_guard.dart';
import 'package:chronosky/persistence/local/app_database.dart';
import 'package:chronosky/persistence/local/daos/receipt_finding_dao.dart';

/// Drift-backed [ReceiptFindingRepository]; owns the row/model mapping.
class LocalReceiptFindingRepository implements ReceiptFindingRepository {
  LocalReceiptFindingRepository(
    this._dao, {
    Logger logger = const NoOpLogger(),
  }) : _logger = logger;

  final ReceiptFindingDao _dao;

  /// A finding is never worth failing an import over, so callers may ignore
  /// [record]'s result; a failure is logged here instead.
  final Logger _logger;

  @override
  Stream<List<ReceiptFinding>> watchAll() =>
      _dao.watchAll().map((rows) => [for (final r in rows) _toModel(r)]);

  @override
  Future<Result<void>> record(ReceiptFinding f) async {
    final result = await _insert(f);
    if (result case Failure(:final failure)) {
      _logger.warning('Could not record a receipt finding', failure);
    }
    return result;
  }

  Future<Result<void>> _insert(ReceiptFinding f) => guardDb(
        () => _dao.insertCapped(
          ReceiptFindingsCompanion.insert(
            observedAt: f.observedAt,
            store: Value(f.store.trim()),
            parserVersion: f.parserVersion,
            itemCount: f.itemCount,
            itemsWithPrice: f.itemsWithPrice,
            itemsWithReturnBy: f.itemsWithReturnBy,
            itemsWithWarranty: f.itemsWithWarranty,
            sellerCount: f.sellerCount,
            hasDate: f.hasDate,
            hasOrderNumber: f.hasOrderNumber,
            holiday: f.holiday,
            printedWindowDays: Value(f.printedWindowDays),
            printedWarrantyAmount: Value(f.printedWarranty?.amount),
            printedWarrantyUnit: Value(f.printedWarranty?.unit.name),
            suggestedWindowDays: Value(f.suggestedWindow.value),
            suggestedWindowSource: f.suggestedWindow.source.name,
            savedWindowDays: Value(f.savedWindowDays),
            savedWarrantyAmount: Value(f.savedWarranty?.amount),
            savedWarrantyUnit: Value(f.savedWarranty?.unit.name),
          ),
          keep: ReceiptFindingRepository.keep,
        ),
      );

  @override
  Stream<List<SuggestionDismissal>> watchDismissals() =>
      _dao.watchDismissals().map(
            (rows) => [
              for (final r in rows)
                SuggestionDismissal(
                  store: r.storeKey,
                  field: r.field,
                  value: r.value,
                ),
            ],
          );

  @override
  Future<Result<void>> dismiss(SuggestionDismissal d) => guardDb(
        () => _dao.dismiss(
          SuggestionDismissalsCompanion.insert(
            storeKey: StorePolicy.key(d.store),
            field: d.field,
            value: d.value,
          ),
        ),
      );

  static PolicyLength? _length(int? amount, String? unit) {
    final u = DurationUnit.fromStored(unit);
    return amount == null || u == null ? null : PolicyLength(amount, u);
  }

  static ReceiptFinding _toModel(ReceiptFindingRow r) => ReceiptFinding(
        observedAt: r.observedAt,
        store: r.store,
        parserVersion: r.parserVersion,
        itemCount: r.itemCount,
        itemsWithPrice: r.itemsWithPrice,
        itemsWithReturnBy: r.itemsWithReturnBy,
        itemsWithWarranty: r.itemsWithWarranty,
        sellerCount: r.sellerCount,
        hasDate: r.hasDate,
        hasOrderNumber: r.hasOrderNumber,
        holiday: r.holiday,
        printedWindowDays: r.printedWindowDays,
        printedWarranty:
            _length(r.printedWarrantyAmount, r.printedWarrantyUnit),
        suggestedWindow: Sourced(
          r.suggestedWindowDays,
          ValueSource.values.firstWhere(
            (s) => s.name == r.suggestedWindowSource,
            orElse: () => ValueSource.none,
          ),
        ),
        savedWindowDays: r.savedWindowDays,
        savedWarranty: _length(r.savedWarrantyAmount, r.savedWarrantyUnit),
      );
}
