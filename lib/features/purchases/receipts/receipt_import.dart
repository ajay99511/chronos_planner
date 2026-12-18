import 'package:intl/intl.dart';

import 'package:chronosky/features/purchases/data/purchase_model.dart';
import 'package:chronosky/domain/calendar_date.dart';

/// [cents] as money for showing at the counter, e.g. `$1,299.99`.
///
/// US dollars, matching the US-only store presets (plan 0001). Kept in one
/// place so a later locale change is one edit.
String formatPriceCents(int cents) =>
    NumberFormat.simpleCurrency(locale: 'en_US').format(cents / 100);

/// A parsed quantity clamped to what an item can hold, so one misread
/// "Qty 1200" from OCR does not reject the whole receipt.
int clampQuantity(int quantity) => quantity.clamp(
      PurchaseLimits.minQuantity,
      PurchaseLimits.maxQuantity,
    );

/// A parsed order number trimmed to what an item can hold.
String fitOrderNumber(String? orderNumber) {
  final o = (orderNumber ?? '').trim();
  return o.length <= PurchaseLimits.maxOrderNumber
      ? o
      : o.substring(0, PurchaseLimits.maxOrderNumber);
}

/// A parsed price, or null when it is outside what an item can hold.
int? fitPriceCents(int? cents) =>
    cents == null || cents < 0 || cents > PurchaseLimits.maxPriceCents
        ? null
        : cents;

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

/// The return window that ends on a printed last day to return, counted from
/// [start], or null when that window is not one a purchase can hold (the
/// date is before [start], or more than a year after it).
///
/// A purchase stores a start date and a window rather than a deadline, so a
/// receipt's "Eligible through January 31, 2027" becomes the window that
/// reaches exactly that day: the deadline the user sees is the one printed.
int? printedWindowDays({
  required CalendarDate start,
  required CalendarDate returnBy,
}) {
  final days = start.daysUntil(returnBy);
  return days >= PurchaseLimits.minReturnWindowDays &&
          days <= PurchaseLimits.maxReturnWindowDays
      ? days
      : null;
}
