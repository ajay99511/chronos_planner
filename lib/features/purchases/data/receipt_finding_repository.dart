import 'package:chronosky/core/result.dart';
import 'package:chronosky/features/purchases/data/receipt_finding.dart';

/// Storage for anonymous import findings and dismissed suggestions.
abstract class ReceiptFindingRepository {
  /// At most this many findings are kept; the oldest go first.
  static const int keep = 500;

  /// Every finding, oldest first, re-emitted on any change.
  Stream<List<ReceiptFinding>> watchAll();

  /// Records [finding], dropping the oldest beyond [keep].
  Future<Result<void>> record(ReceiptFinding finding);

  Stream<List<SuggestionDismissal>> watchDismissals();

  Future<Result<void>> dismiss(SuggestionDismissal dismissal);
}
