import 'dart:async';

import 'package:chronosky/core/result.dart';
import 'package:chronosky/features/purchases/data/receipt_finding.dart';
import 'package:chronosky/features/purchases/data/receipt_finding_repository.dart';

/// An in-memory [ReceiptFindingRepository] with the real one's cap.
class FakeReceiptFindingRepository implements ReceiptFindingRepository {
  FakeReceiptFindingRepository([Iterable<ReceiptFinding> initial = const []])
      : _findings = [...initial];

  final List<ReceiptFinding> _findings;
  final Set<SuggestionDismissal> _dismissed = {};
  final StreamController<void> _changes = StreamController.broadcast();

  /// When set, every write fails with this.
  AppFailure? failWrites;

  List<ReceiptFinding> get all => List.unmodifiable(_findings);
  Set<SuggestionDismissal> get dismissed => Set.unmodifiable(_dismissed);

  @override
  Stream<List<ReceiptFinding>> watchAll() async* {
    yield all;
    await for (final _ in _changes.stream) {
      yield all;
    }
  }

  @override
  Future<Result<void>> record(ReceiptFinding finding) async {
    final failure = failWrites;
    if (failure != null) return Failure(failure);
    _findings.add(finding);
    while (_findings.length > ReceiptFindingRepository.keep) {
      _findings.removeAt(0);
    }
    _changes.add(null);
    return const Success(null);
  }

  @override
  Stream<List<SuggestionDismissal>> watchDismissals() async* {
    yield dismissed.toList();
    await for (final _ in _changes.stream) {
      yield dismissed.toList();
    }
  }

  @override
  Future<Result<void>> dismiss(SuggestionDismissal dismissal) async {
    final failure = failWrites;
    if (failure != null) return Failure(failure);
    _dismissed.add(dismissal);
    _changes.add(null);
    return const Success(null);
  }
}
