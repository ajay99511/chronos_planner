import 'package:intl/intl.dart';

import 'package:chronosky/data/models/purchase_model.dart';
import 'package:chronosky/domain/calendar_date.dart';

/// Notes saved with a purchase created from a receipt: what a return desk
/// asks for, so the user does not have to find the receipt again.
///
/// The price lives here rather than in a column of its own (the table has
/// none, deliberately — see plan Q9): it is for showing at the counter, not
/// for arithmetic.
String receiptItemNotes({
  String? orderNumber,
  int quantity = 1,
  int? priceCents,
}) {
  final parts = <String>[
    if (orderNumber != null && orderNumber.isNotEmpty) 'Order $orderNumber',
    if (quantity > 1) 'Qty $quantity',
    if (priceCents != null)
      NumberFormat.simpleCurrency(locale: 'en_US').format(priceCents / 100),
  ];
  final notes = parts.join(' · ');
  return notes.length <= PurchaseLimits.maxNotes
      ? notes
      : notes.substring(0, PurchaseLimits.maxNotes);
}

/// Whether [existing] already tracks this item from this receipt.
///
/// Importing the same receipt twice is the easy mistake — a photo and then
/// the email for the same order — so a match is flagged on the review screen
/// and left unticked. Same name, store and date, ignoring case and spacing;
/// anything looser would hide a genuine second purchase.
bool isAlreadyTracked({
  required String name,
  required String store,
  required CalendarDate date,
  required Iterable<Purchase> existing,
}) {
  String key(String s) =>
      s.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  final n = key(name);
  final s = key(store);
  return existing.any(
    (p) =>
        !p.isDemo &&
        p.startDate == date &&
        key(p.itemName) == n &&
        key(p.store) == s,
  );
}
