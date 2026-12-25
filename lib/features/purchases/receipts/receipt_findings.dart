import 'package:flutter/foundation.dart';

import 'package:chronosky/features/purchases/data/policy_length.dart';
import 'package:chronosky/features/purchases/data/receipt_finding.dart';
import 'package:chronosky/features/purchases/data/store_policy.dart';
import 'package:chronosky/features/purchases/receipts/receipt_analyzer.dart';
import 'package:chronosky/features/purchases/receipts/receipt_parser.dart';

/// The anonymous finding for a confirmed import: counts and policy numbers
/// from [receipt] and [analysis], and what the user kept. Nothing about the
/// items themselves is copied.
ReceiptFinding findingFor({
  required ParsedReceipt receipt,
  required ReceiptAnalysis analysis,
  required String store,
  required int? savedWindowDays,
  required PolicyLength? savedWarranty,
  required DateTime at,
}) {
  final items = receipt.items;
  return ReceiptFinding(
    observedAt: at,
    store: store.trim(),
    parserVersion: receiptParserVersion,
    itemCount: items.length,
    itemsWithPrice: items.where((i) => i.priceCents != null).length,
    itemsWithReturnBy: items.where((i) => i.returnBy != null).length,
    itemsWithWarranty: items.where((i) => i.warranty != null).length,
    sellerCount: {
      for (final i in items)
        if (i.seller != null) StorePolicy.key(i.seller!),
    }.length,
    hasDate: receipt.date != null,
    hasOrderNumber: receipt.orderNumber != null,
    holiday:
        analysis.items.any((i) => i.returnBy.source == ValueSource.holiday),
    printedWindowDays: receipt.returnWindowDays,
    printedWarranty: receipt.warranty,
    suggestedWindow: analysis.returnWindowDays,
    savedWindowDays: savedWindowDays,
    savedWarranty: savedWarranty,
  );
}

/// A store policy the findings suggest: the user kept the same window, or
/// the same warranty, on [count] receipts from [store] where the app
/// suggested something else.
@immutable
class PolicySuggestion {
  const PolicySuggestion({
    required this.store,
    required this.count,
    this.returnWindowDays,
    this.warranty,
  });

  final String store;
  final int count;
  final int? returnWindowDays;
  final PolicyLength? warranty;

  /// How a dismissal of this suggestion is recorded.
  SuggestionDismissal get dismissal => returnWindowDays != null
      ? SuggestionDismissal(
          store: store,
          field: 'window',
          value: '$returnWindowDays',
        )
      : SuggestionDismissal(
          store: store,
          field: 'warranty',
          value: warranty!.label,
        );

  @override
  bool operator ==(Object other) =>
      other is PolicySuggestion &&
      other.store == store &&
      other.count == count &&
      other.returnWindowDays == returnWindowDays &&
      other.warranty == warranty;

  @override
  int get hashCode => Object.hash(store, count, returnWindowDays, warranty);

  @override
  String toString() =>
      'PolicySuggestion($store, $returnWindowDays, ${warranty?.label}, x$count)';
}

/// The same correction this many times is a pattern, not a one-off.
const int suggestionThreshold = 2;

/// Policies the findings suggest, not yet in [policies] and not dismissed.
///
/// A window counts when the user kept one the app did not suggest and the
/// receipt did not print. A warranty counts when the user kept one the
/// receipt did not print. Holiday imports never count: their dates are not
/// the store's usual policy.
List<PolicySuggestion> suggestPolicies(
  Iterable<ReceiptFinding> findings,
  PolicyBook policies,
  Set<SuggestionDismissal> dismissed,
) {
  final windows = <String, Map<int, int>>{};
  final warranties = <String, Map<PolicyLength, int>>{};
  final names = <String, String>{};
  for (final f in findings) {
    final key = StorePolicy.key(f.store);
    if (key.isEmpty || f.holiday) continue;
    names.putIfAbsent(key, () => f.store);
    if (f.correctedWindow) {
      final byValue = windows.putIfAbsent(key, () => {});
      byValue[f.savedWindowDays!] = (byValue[f.savedWindowDays!] ?? 0) + 1;
    }
    final w = f.savedWarranty;
    if (w != null && f.printedWarranty == null) {
      final byValue = warranties.putIfAbsent(key, () => {});
      byValue[w] = (byValue[w] ?? 0) + 1;
    }
  }

  final out = <PolicySuggestion>[];
  windows.forEach((key, byValue) {
    final current = policies.returnWindow(key);
    byValue.forEach((days, count) {
      final s = PolicySuggestion(
        store: names[key]!,
        count: count,
        returnWindowDays: days,
      );
      if (count >= suggestionThreshold &&
          !(current.source == ValueSource.yourPolicy &&
              current.value == days) &&
          !dismissed.contains(s.dismissal)) {
        out.add(s);
      }
    });
  });
  warranties.forEach((key, byValue) {
    final current = policies.warranty(key).value;
    byValue.forEach((length, count) {
      final s = PolicySuggestion(
        store: names[key]!,
        count: count,
        warranty: length,
      );
      if (count >= suggestionThreshold &&
          current != length &&
          !dismissed.contains(s.dismissal)) {
        out.add(s);
      }
    });
  });
  return out;
}

/// What receipts from [store] usually lack, once there are at least
/// [minFindings] of them: each gap missing from more than half.
Set<ReceiptGap> usualGaps(
  String store,
  Iterable<ReceiptFinding> findings, {
  int minFindings = 3,
}) {
  final key = StorePolicy.key(store);
  final mine = [
    for (final f in findings)
      if (StorePolicy.key(f.store) == key) f,
  ];
  if (mine.length < minFindings) return const {};
  bool mostly(bool Function(ReceiptFinding) lacks) =>
      mine.where(lacks).length * 2 > mine.length;
  return {
    if (mostly((f) => !f.hasDate)) ReceiptGap.date,
    if (mostly((f) => !f.hasOrderNumber)) ReceiptGap.orderNumber,
    if (mostly((f) => f.itemsWithPrice < f.itemCount)) ReceiptGap.price,
    if (mostly(
      (f) => f.itemsWithReturnBy == 0 && f.printedWindowDays == null,
    ))
      ReceiptGap.returnInfo,
    if (mostly((f) => f.itemsWithWarranty == 0 && f.printedWarranty == null))
      ReceiptGap.warranty,
  };
}
