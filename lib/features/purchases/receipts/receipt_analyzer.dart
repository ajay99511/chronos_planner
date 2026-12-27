import 'package:flutter/foundation.dart';

import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/features/purchases/data/policy_length.dart';
import 'package:chronosky/features/purchases/data/store_policy.dart';
import 'package:chronosky/features/purchases/receipts/receipt_parser.dart';

export 'package:chronosky/features/purchases/data/store_policy.dart'
    show PolicyBook, Sourced, ValueSource;

/// Something a receipt did not say, so the user knows what to check or
/// fill in, and what the app had to assume.
enum ReceiptGap {
  /// No retailer recognised.
  store,

  /// No purchase or delivery date.
  date,
  orderNumber,

  /// At least one item has no price.
  price,

  /// No return date or window anywhere on the receipt.
  returnInfo,

  /// No warranty anywhere on the receipt.
  warranty,
}

/// What the analysis suggests for one item beyond the receipt's defaults.
@immutable
class ItemAnalysis {
  const ItemAnalysis({
    required this.returnBy,
    required this.returnWindowDays,
    required this.warranty,
  });

  /// The last day to return printed for this item: [ValueSource.printed],
  /// [ValueSource.holiday], or none.
  final Sourced<CalendarDate> returnBy;

  /// A window from a policy confirmed for this item's seller, when it has
  /// one; otherwise none, and the receipt's window applies.
  final Sourced<int> returnWindowDays;

  /// This item's warranty: printed for it, or its seller's confirmed
  /// policy; otherwise none, and the receipt's warranty applies.
  final Sourced<PolicyLength> warranty;
}

/// What a receipt says, what the app suggests where it is silent, and where
/// each suggestion came from.
@immutable
class ReceiptAnalysis {
  const ReceiptAnalysis({
    required this.returnWindowDays,
    required this.returnBy,
    required this.warranty,
    required this.items,
    required this.gaps,
    required this.itemsWithoutPrice,
  });

  /// The window for items with nothing printed of their own.
  final Sourced<int> returnWindowDays;

  /// A last day to return printed for the whole receipt.
  final Sourced<CalendarDate> returnBy;

  /// The warranty for items with nothing printed of their own.
  final Sourced<PolicyLength> warranty;

  /// One per parsed item, in the same order.
  final List<ItemAnalysis> items;
  final Set<ReceiptGap> gaps;
  final int itemsWithoutPrice;
}

/// Turns a parsed receipt and the known store policies into suggestions,
/// each with its source.
///
/// The seam for a second analyser: a cloud model, behind
/// `FeatureFlags.cloudReceiptAnalysis`, once consent, a privacy policy and a
/// backend exist (plan 0003). Until then [OnDeviceReceiptAnalyzer] is the
/// only one, and nothing about a receipt leaves the device.
abstract interface class ReceiptAnalyzer {
  /// [store] is the store as the user has it now, which may differ from
  /// what the parser recognised.
  ReceiptAnalysis analyze(
    ParsedReceipt receipt, {
    required String store,
    required PolicyBook policies,
  });
}

/// The analyser to use. Always the on-device one: see [ReceiptAnalyzer].
ReceiptAnalyzer defaultReceiptAnalyzer() => const OnDeviceReceiptAnalyzer();

/// Rules over the parse and the policy book; pure and synchronous.
///
/// Precedence, for a return window or a warranty: printed for the item, then
/// printed for the receipt, then the user's policy for the item's seller,
/// then for the store, then the store's typical policy. A printed date is a
/// fact; everything after it is labelled as an assumption.
class OnDeviceReceiptAnalyzer implements ReceiptAnalyzer {
  const OnDeviceReceiptAnalyzer();

  /// The window assumed when a store's usual one is unknown, for telling a
  /// holiday extension from an ordinary window.
  static const int _commonWindowDays = 30;

  @override
  ReceiptAnalysis analyze(
    ParsedReceipt receipt, {
    required String store,
    required PolicyBook policies,
  }) {
    final usual = policies.returnWindow(store);
    final window = receipt.returnWindowDays != null
        ? Sourced(receipt.returnWindowDays, ValueSource.printed)
        : usual;
    final warranty = receipt.warranty != null
        ? Sourced(receipt.warranty, ValueSource.printed)
        : policies.warranty(store);
    final usualDays = usual.value ?? _commonWindowDays;

    final items = [
      for (final item in receipt.items)
        ItemAnalysis(
          returnBy: item.returnBy == null
              ? const Sourced.none()
              : Sourced(
                  item.returnBy,
                  _isHoliday(
                    start: item.startDate ?? receipt.date,
                    returnBy: item.returnBy!,
                    usualDays: usualDays,
                  )
                      ? ValueSource.holiday
                      : ValueSource.printed,
                ),
          returnWindowDays:
              policies.sellerReturnWindow(store, item.seller ?? ''),
          warranty: item.warranty != null
              ? Sourced(item.warranty, ValueSource.printed)
              : policies.sellerWarranty(store, item.seller ?? ''),
        ),
    ];

    final withoutPrice =
        receipt.items.where((i) => i.priceCents == null).length;
    final anyReturn = receipt.returnBy != null ||
        receipt.returnWindowDays != null ||
        receipt.items.any((i) => i.returnBy != null);
    final anyWarranty = receipt.warranty != null ||
        receipt.items.any((i) => i.warranty != null);
    return ReceiptAnalysis(
      returnWindowDays: window,
      returnBy: receipt.returnBy == null
          ? const Sourced.none()
          : Sourced(receipt.returnBy, ValueSource.printed),
      warranty: warranty,
      items: items,
      itemsWithoutPrice: withoutPrice,
      gaps: {
        if (store.trim().isEmpty) ReceiptGap.store,
        if (receipt.date == null) ReceiptGap.date,
        if (receipt.orderNumber == null) ReceiptGap.orderNumber,
        if (withoutPrice > 0) ReceiptGap.price,
        if (!anyReturn) ReceiptGap.returnInfo,
        if (!anyWarranty) ReceiptGap.warranty,
      },
    );
  }

  /// Whether a printed return date is a holiday extension: an item bought
  /// in October to December whose last day falls in the next January, more
  /// than the store's usual window after it. Amazon's "returnable until
  /// January 31st" is the case this exists for; treating it as the usual
  /// window would teach the app a 60-day Amazon policy.
  static bool _isHoliday({
    required CalendarDate? start,
    required CalendarDate returnBy,
    required int usualDays,
  }) {
    if (start == null || start.month < 10) return false;
    if (returnBy.year != start.year + 1 || returnBy.month != 1) return false;
    return start.daysUntil(returnBy) > usualDays;
  }
}
