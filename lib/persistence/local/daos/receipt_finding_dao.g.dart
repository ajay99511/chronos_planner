// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'receipt_finding_dao.dart';

// ignore_for_file: type=lint
mixin _$ReceiptFindingDaoMixin on DatabaseAccessor<AppDatabase> {
  $ReceiptFindingsTable get receiptFindings => attachedDatabase.receiptFindings;
  $SuggestionDismissalsTable get suggestionDismissals =>
      attachedDatabase.suggestionDismissals;
  ReceiptFindingDaoManager get managers => ReceiptFindingDaoManager(this);
}

class ReceiptFindingDaoManager {
  final _$ReceiptFindingDaoMixin _db;
  ReceiptFindingDaoManager(this._db);
  $$ReceiptFindingsTableTableManager get receiptFindings =>
      $$ReceiptFindingsTableTableManager(
          _db.attachedDatabase, _db.receiptFindings);
  $$SuggestionDismissalsTableTableManager get suggestionDismissals =>
      $$SuggestionDismissalsTableTableManager(
          _db.attachedDatabase, _db.suggestionDismissals);
}
