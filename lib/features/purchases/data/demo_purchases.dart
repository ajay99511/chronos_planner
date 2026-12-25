import 'package:uuid/uuid.dart';

import 'package:chronosky/core/logger.dart';
import 'package:chronosky/features/purchases/data/purchase_model.dart';
import 'package:chronosky/persistence/preference_repository.dart';
import 'package:chronosky/features/purchases/data/purchase_repository.dart';
import 'package:chronosky/domain/calendar_date.dart';

/// Preference key recording that the sample purchases have been written.
///
/// Its own key, not the Workspace samples' `demo_items_seeded`: every existing
/// install already has that one set, so sharing it would mean nobody who
/// upgrades ever sees these.
const String demoPurchasesSeededPrefKey = 'demo_purchases_seeded';

/// Sample purchases for the Receipts tab, dated relative to [today] so the
/// list shows live countdowns on the day it is first opened.
///
/// They age like real purchases and drift into Closed over the following
/// weeks; that is honest, and the samples have done their job by then.
///
/// Flagged `isDemo` (ADR 0014) **and** created with reminders off: a sample
/// that buzzes the user's phone is indefensible, so there are two guards —
/// the projection skips demo rows regardless, and these would not notify
/// even if it did not.
List<Purchase> demoPurchases(CalendarDate today) {
  const uuid = Uuid();
  final stamp = DateTime.now();
  // The Amazon order holds two items, so a first look at the tab shows what
  // a receipt of several products looks like.
  final amazonOrder = uuid.v4();
  Purchase sample({
    required String item,
    required String store,
    required int daysAgo,
    int? window,
    int? warranty, // months
    String notes = '',
    PurchaseStatus status = PurchaseStatus.open,
    String? receiptId,
    String orderNumber = '',
    int quantity = 1,
    int? priceCents,
  }) =>
      Purchase(
        id: uuid.v4(),
        itemName: item,
        store: store,
        startDate: today.addDays(-daysAgo),
        returnWindowDays: window,
        warranty: warranty == null
            ? null
            : PolicyLength(warranty, DurationUnit.month),
        notes: notes,
        status: status,
        remindersEnabled: false,
        isDemo: true,
        receiptId: receiptId,
        orderNumber: orderNumber,
        quantity: quantity,
        priceCents: priceCents,
        createdAt: stamp,
        updatedAt: stamp,
      );

  return [
    sample(
      item: 'Wireless earbuds',
      store: 'Amazon',
      daysAgo: 26,
      window: 30,
      warranty: 12,
      notes: 'Box is in the hall closet.',
      receiptId: amazonOrder,
      orderNumber: '112-4471',
      priceCents: 7999,
    ),
    sample(
      item: 'USB-C cables',
      store: 'Amazon',
      daysAgo: 26,
      window: 30,
      receiptId: amazonOrder,
      orderNumber: '112-4471',
      quantity: 2,
      priceCents: 1798,
    ),
    sample(
      item: 'Winter jacket',
      store: 'Target',
      daysAgo: 12,
      window: 90,
      notes: 'Size M. Try the L before deciding.',
    ),
    sample(
      item: 'Coffee grinder',
      store: 'Best Buy',
      daysAgo: 40,
      window: 15,
      warranty: 24,
      status: PurchaseStatus.kept,
    ),
  ];
}

/// Writes [demoPurchases] once per install.
///
/// Same contract as the Workspace samples: gated on a preference rather than
/// on "the list is empty", so a user who deletes every sample is not given
/// them back; and the flag is set even if a write failed, because retrying
/// would duplicate whatever did land.
Future<void> seedDemoPurchasesIfNeeded({
  required PurchaseRepository purchaseRepo,
  required PreferenceRepository prefRepo,
  required Logger logger,
  CalendarDate? today,
}) async {
  final seeded = await prefRepo.get(demoPurchasesSeededPrefKey);
  final already = seeded.fold(
    onSuccess: (value) => value == 'true',
    onFailure: (failure) {
      // Unreadable: do not seed. A duplicate set of samples is worse than
      // none, and the next launch tries again.
      logger.warning('Could not read $demoPurchasesSeededPrefKey: '
          '${failure.message}');
      return true;
    },
  );
  if (already) return;

  for (final purchase in demoPurchases(today ?? CalendarDate.today())) {
    final result = await purchaseRepo.add(purchase);
    result.fold(
      onSuccess: (_) => null,
      onFailure: (failure) => logger.error(
        'Could not seed sample purchase "${purchase.itemName}": '
        '${failure.message}',
      ),
    );
  }
  final written = await prefRepo.set(demoPurchasesSeededPrefKey, 'true');
  written.fold(
    onSuccess: (_) => null,
    onFailure: (failure) => logger.error(
      'Could not record that sample purchases were seeded: ${failure.message}',
    ),
  );
}
