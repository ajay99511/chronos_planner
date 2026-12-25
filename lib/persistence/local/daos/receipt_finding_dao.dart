import 'package:drift/drift.dart';

import 'package:chronosky/persistence/local/app_database.dart';
import 'package:chronosky/persistence/local/tables.dart';

part 'receipt_finding_dao.g.dart';

/// Row-level access to [ReceiptFindings] and [SuggestionDismissals].
@DriftAccessor(tables: [ReceiptFindings, SuggestionDismissals])
class ReceiptFindingDao extends DatabaseAccessor<AppDatabase>
    with _$ReceiptFindingDaoMixin {
  ReceiptFindingDao(super.db);

  Stream<List<ReceiptFindingRow>> watchAll() =>
      (select(receiptFindings)..orderBy([(f) => OrderingTerm.asc(f.id)]))
          .watch();

  /// Adds [row], then deletes the oldest rows beyond [keep], in one
  /// transaction so the table never holds more than [keep].
  Future<void> insertCapped(
    ReceiptFindingsCompanion row, {
    required int keep,
  }) =>
      transaction(() async {
        await into(receiptFindings).insert(row);
        await customStatement(
          'DELETE FROM receipt_findings WHERE id NOT IN '
          '(SELECT id FROM receipt_findings ORDER BY id DESC LIMIT ?)',
          [keep],
        );
      });

  Stream<List<SuggestionDismissalRow>> watchDismissals() =>
      select(suggestionDismissals).watch();

  Future<void> dismiss(SuggestionDismissalsCompanion row) =>
      into(suggestionDismissals).insertOnConflictUpdate(row);
}
