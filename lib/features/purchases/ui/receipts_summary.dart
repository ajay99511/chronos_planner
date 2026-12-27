import 'package:flutter/material.dart';

import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/features/purchases/data/purchase_model.dart';
import 'package:chronosky/features/purchases/receipts/receipt_import.dart';
import 'package:chronosky/features/purchases/ui/purchase_cards.dart';

/// What the top of the Receipts tab says: how many returns are still open,
/// how many close this week, the money they hold, and the next deadline.
///
/// The point of the tab in one look, so nobody has to scan the list to learn
/// whether anything is about to close.
@immutable
class ReceiptsSummary {
  const ReceiptsSummary({
    required this.openReturns,
    required this.closingThisWeek,
    required this.refundableCents,
    required this.refundableIsPartial,
    required this.warranties,
    required this.next,
    required this.nextDaysLeft,
    required this.soonestReturnDaysLeft,
  });

  /// Returns closing within this many days count as "this week".
  static const int weekDays = 7;

  /// Items whose return is still possible and undecided.
  final int openReturns;

  /// Of [openReturns], those whose last day is within [weekDays].
  final int closingThisWeek;

  /// What the open returns were bought for, or null when none has a price.
  final int? refundableCents;

  /// Whether some open return has no price, so [refundableCents] is a floor.
  final bool refundableIsPartial;

  /// Items not returnable any more whose warranty still runs.
  final int warranties;

  /// The purchase with the soonest deadline that matters, if any.
  final Purchase? next;

  /// Days until [next]'s deadline.
  final int? nextDaysLeft;

  /// Days until the soonest open return closes, or null when none is open.
  ///
  /// Kept apart from [nextDaysLeft], which may be a warranty's: the card's
  /// urgency is about returns, as its headline is.
  final int? soonestReturnDaysLeft;

  /// Whether there is anything to summarise at all.
  bool get isEmpty => openReturns == 0 && warranties == 0;

  /// Whether the soonest open return closes within [urgentReturnDays]. A
  /// warranty ending soon does not count: the headline would be about
  /// returns while the colour said one was closing.
  bool get urgent =>
      soonestReturnDaysLeft != null &&
      soonestReturnDaysLeft! <= urgentReturnDays;

  static ReceiptsSummary of(Iterable<Purchase> purchases, CalendarDate today) {
    var open = 0;
    var week = 0;
    var warranties = 0;
    int? cents;
    var partial = false;
    Purchase? next;
    CalendarDate? nextDate;
    int? soonestReturn;
    for (final p in purchases) {
      if (p.isReturnOpen(today)) {
        open++;
        final left = p.returnDaysLeft(today)!;
        if (left <= weekDays) week++;
        if (soonestReturn == null || left < soonestReturn) {
          soonestReturn = left;
        }
        final price = p.priceCents;
        if (price == null) {
          partial = true;
        } else {
          cents = (cents ?? 0) + price;
        }
      } else if (p.hasLiveWarranty(today)) {
        warranties++;
      }
      final deadline = p.nextDeadline(today);
      if (deadline != null &&
          (nextDate == null || deadline.compareTo(nextDate) < 0)) {
        next = p;
        nextDate = deadline;
      }
    }
    return ReceiptsSummary(
      openReturns: open,
      closingThisWeek: week,
      refundableCents: cents,
      refundableIsPartial: partial && cents != null,
      warranties: warranties,
      next: next,
      nextDaysLeft: nextDate == null ? null : today.daysUntil(nextDate),
      soonestReturnDaysLeft: soonestReturn,
    );
  }

  /// The one sentence that matters most.
  String get headline {
    if (closingThisWeek == 1) return '1 return closes this week';
    if (closingThisWeek > 1) return '$closingThisWeek returns close this week';
    if (openReturns == 1) return '1 return still open';
    if (openReturns > 1) return '$openReturns returns still open';
    return 'No returns left to decide';
  }

  /// The supporting facts, each short enough for a pill.
  List<String> get facts => [
        if (refundableCents != null)
          '${formatPriceCents(refundableCents!)}'
              '${refundableIsPartial ? '+' : ''} still refundable',
        if (warranties == 1) '1 under warranty',
        if (warranties > 1) '$warranties under warranty',
        if (next != null && nextDaysLeft != null)
          // When first: if the pill runs out of room, the name is cut,
          // not the deadline.
          'Next, ${_when(nextDaysLeft!)}: ${next!.itemName}',
      ];

  static String _when(int days) => switch (days) {
        0 => 'today',
        1 => 'tomorrow',
        _ => 'in $days days',
      };
}

/// The card at the top of the tab that shows a [ReceiptsSummary].
///
/// Orange when a return closes within [urgentReturnDays], calm cyan
/// otherwise; the headline says the same in words. One stop for a screen
/// reader, read as a sentence.
class ReceiptsSummaryCard extends StatelessWidget {
  const ReceiptsSummaryCard({super.key, required this.summary});

  final ReceiptsSummary summary;

  @override
  Widget build(BuildContext context) {
    final accent = summary.urgent
        ? PurchaseTone.urgent.color
        : summary.openReturns > 0
            ? AppColors.neonCyan
            : AppColors.neonPurple;
    // The lightest point of the gradient: text is measured against it.
    final fill = Color.alphaBlend(
      accent.withValues(alpha: 0.2),
      AppColors.surface,
    );
    final pillFill = Color.alphaBlend(accent.withValues(alpha: 0.16), fill);
    final pillInk = AppColors.readable(accent, on: pillFill);
    final facts = summary.facts;

    return Semantics(
      container: true,
      label: [summary.headline, ...facts].join('. '),
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.xl),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [fill, AppColors.surface],
            ),
            border: Border.all(color: accent.withValues(alpha: 0.45)),
            boxShadow: AppShadows.neonGlow(accent, intensity: 0.18),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accent.withValues(alpha: 0.2),
                  border: Border.all(color: accent.withValues(alpha: 0.5)),
                ),
                child: Text(
                  summary.urgent
                      ? '⏳'
                      : summary.openReturns > 0
                          ? '🧾'
                          : '🛡️',
                  style: const TextStyle(fontSize: 22),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      summary.headline,
                      key: const Key('receipts-summary-headline'),
                      style: AppTextStyles.heading3.copyWith(fontSize: 18),
                    ),
                    if (facts.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xs + 2,
                        children: [
                          for (final fact in facts)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: pillFill,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.pill),
                              ),
                              child: Text(
                                fact,
                                // Two lines before an ellipsis: one cut
                                // "$489.98 still refun…" at large text.
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.bodySmall.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: pillInk,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
