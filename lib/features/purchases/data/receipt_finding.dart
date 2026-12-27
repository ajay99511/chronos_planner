import 'package:flutter/foundation.dart';

import 'package:chronosky/features/purchases/data/policy_length.dart';
import 'package:chronosky/features/purchases/data/store_policy.dart';

/// One confirmed receipt import, as the app saw it: what the receipt had,
/// what the app suggested, and what the user kept.
///
/// Deliberately anonymous: counts, flags, policy numbers and the store (a
/// policy key). No item names, prices, order numbers, addresses or free
/// text, and nothing reads it off the device (ADR 0023). It exists so the
/// app can notice patterns ("Walmart receipts never print a warranty", "you
/// keep changing Costco to 45 days") and, one day and with consent, so the
/// defaults can improve for everyone.
@immutable
class ReceiptFinding {
  const ReceiptFinding({
    required this.observedAt,
    required this.store,
    required this.parserVersion,
    required this.itemCount,
    required this.itemsWithPrice,
    required this.itemsWithReturnBy,
    required this.itemsWithWarranty,
    required this.sellerCount,
    required this.hasDate,
    required this.hasOrderNumber,
    required this.holiday,
    required this.suggestedWindow,
    this.printedWindowDays,
    this.printedWarranty,
    this.savedWindowDays,
    this.savedWarranty,
  });

  final DateTime observedAt;
  final String store;
  final int parserVersion;
  final int itemCount;
  final int itemsWithPrice;
  final int itemsWithReturnBy;
  final int itemsWithWarranty;
  final int sellerCount;
  final bool hasDate;
  final bool hasOrderNumber;
  final bool holiday;
  final int? printedWindowDays;
  final PolicyLength? printedWarranty;

  /// The window the app suggested for items with no printed date, and why.
  final Sourced<int> suggestedWindow;

  /// What the user kept for those items.
  final int? savedWindowDays;
  final PolicyLength? savedWarranty;

  /// Whether the user kept a different window from the one suggested,
  /// where the suggestion was not printed on the receipt.
  bool get correctedWindow =>
      savedWindowDays != null &&
      savedWindowDays != suggestedWindow.value &&
      suggestedWindow.source != ValueSource.printed;

  @override
  bool operator ==(Object other) =>
      other is ReceiptFinding &&
      other.observedAt == observedAt &&
      other.store == store &&
      other.parserVersion == parserVersion &&
      other.itemCount == itemCount &&
      other.itemsWithPrice == itemsWithPrice &&
      other.itemsWithReturnBy == itemsWithReturnBy &&
      other.itemsWithWarranty == itemsWithWarranty &&
      other.sellerCount == sellerCount &&
      other.hasDate == hasDate &&
      other.hasOrderNumber == hasOrderNumber &&
      other.holiday == holiday &&
      other.printedWindowDays == printedWindowDays &&
      other.printedWarranty == printedWarranty &&
      other.suggestedWindow == suggestedWindow &&
      other.savedWindowDays == savedWindowDays &&
      other.savedWarranty == savedWarranty;

  @override
  int get hashCode => Object.hashAll([
        observedAt,
        store,
        parserVersion,
        itemCount,
        itemsWithPrice,
        itemsWithReturnBy,
        itemsWithWarranty,
        sellerCount,
        hasDate,
        hasOrderNumber,
        holiday,
        printedWindowDays,
        printedWarranty,
        suggestedWindow,
        savedWindowDays,
        savedWarranty,
      ]);
}

/// A policy suggestion the user turned down, so it is not offered again.
@immutable
class SuggestionDismissal {
  const SuggestionDismissal({
    required this.store,
    required this.field,
    required this.value,
  });

  final String store;

  /// `window` or `warranty`.
  final String field;

  /// Days ("30") or a warranty label ("1 year").
  final String value;

  @override
  bool operator ==(Object other) =>
      other is SuggestionDismissal &&
      StorePolicy.key(other.store) == StorePolicy.key(store) &&
      other.field == field &&
      other.value == value;

  @override
  int get hashCode => Object.hash(StorePolicy.key(store), field, value);
}
