import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/design_system/motion.dart';
import 'package:chronosky/design_system/strings.dart';
import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/features/purchases/data/purchase_model.dart';
import 'package:chronosky/features/purchases/receipts/receipt_import.dart';

/// The one-line status for a purchase, as of [today].
///
/// The row's meaning is carried by this text, never by colour alone.
String purchaseStatusLine(Purchase p, CalendarDate today) {
  if (p.status == PurchaseStatus.returned) return 'Returned';
  if (p.isReturnOpen(today)) {
    return AppStrings.returnCountdown(p.returnDaysLeft(today)!);
  }
  if (p.hasLiveWarranty(today)) {
    return AppStrings.warrantyCountdown(p.warrantyDaysLeft(today)!);
  }
  if (p.status == PurchaseStatus.kept) return 'Kept';
  final returnLeft = p.returnDaysLeft(today);
  if (returnLeft != null) return AppStrings.returnCountdown(returnLeft);
  return AppStrings.warrantyCountdown(p.warrantyDaysLeft(today)!);
}

/// Within this many days a return is shown as urgent. The words already say
/// how close it is; the colour only reinforces it.
const int urgentReturnDays = 3;

/// What a purchase's row is coloured by: one hue per state, so a glance down
/// the list sorts it without reading. Every state also has its own words
/// ([purchaseStatusLine]) and its own dial, so colour is never the only cue.
enum PurchaseTone {
  /// A return closing within [urgentReturnDays].
  urgent(Color(0xFFF97316)),

  /// A return still open, with time to spare.
  returnOpen(AppColors.neonCyan),

  /// Kept or past the return, with a warranty still running.
  warranty(AppColors.neonPurple),

  /// Taken back.
  returned(AppColors.health),

  /// Kept with nothing running, or past every deadline.
  settled(AppColors.textTertiary);

  const PurchaseTone(this.color);

  /// The vivid colour: the dial, the border and the tint.
  final Color color;

  static PurchaseTone of(Purchase p, CalendarDate today) {
    if (p.status == PurchaseStatus.returned) return returned;
    if (p.isReturnOpen(today)) {
      return p.returnDaysLeft(today)! <= urgentReturnDays ? urgent : returnOpen;
    }
    if (p.hasLiveWarranty(today)) return warranty;
    return settled;
  }

  /// The card's fill: opaque, so the contrast of the text on it is known
  /// rather than depending on what shows through.
  Color get fill => Color.alphaBlend(color.withValues(alpha: 0.08), _base);

  /// [color] lightened just enough to read as text on [fill].
  Color get text => AppColors.readable(color, on: fill);

  static const Color _base = AppColors.surface;
}

/// A ring showing how much of the deadline that matters is left, with the
/// days in the middle: the row's at-a-glance answer to "how long have I got".
///
/// Decorative for screen readers: the row's label already says it in words.
class DeadlineDial extends StatelessWidget {
  const DeadlineDial({super.key, required this.purchase, required this.today});

  final Purchase purchase;
  final CalendarDate today;

  static const double size = 52;

  /// How full the ring is, 0 to 1, and what is written inside it.
  ({double fraction, String? value, String? unit, IconData? icon}) _reading() {
    final p = purchase;
    if (p.status == PurchaseStatus.returned) {
      return (
        fraction: 1,
        value: null,
        unit: null,
        icon: Icons.assignment_return_rounded,
      );
    }
    if (p.isReturnOpen(today)) {
      final left = p.returnDaysLeft(today)!;
      // Plus one so the last day still shows a sliver, not an empty ring.
      return (
        fraction: (left + 1) / (p.returnWindowDays! + 1),
        value: left == 0 ? 'Today' : '$left',
        unit: left == 0 ? null : (left == 1 ? 'day' : 'days'),
        icon: null,
      );
    }
    if (p.hasLiveWarranty(today)) {
      final left = p.warrantyDaysLeft(today)!;
      final total = p.startDate.daysUntil(p.warrantyEndsOn!);
      // Months once it is far off: "540 days" is harder to picture than 18.
      final months = left ~/ 30;
      return (
        fraction: total <= 0 ? 1 : (left + 1) / (total + 1),
        value: left == 0 ? 'Today' : (left >= 90 ? '$months' : '$left'),
        unit: left == 0
            ? null
            : left >= 90
                ? 'mo'
                : (left == 1 ? 'day' : 'days'),
        icon: null,
      );
    }
    return (
      fraction: 0,
      value: null,
      unit: null,
      icon: p.status == PurchaseStatus.kept
          ? Icons.check_rounded
          : Icons.history_rounded,
    );
  }

  @override
  Widget build(BuildContext context) {
    final tone = PurchaseTone.of(purchase, today);
    final reading = _reading();
    final ink = tone.text;

    final Widget centre = reading.icon != null
        ? Icon(reading.icon, color: ink, size: 22)
        : Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                reading.value!,
                style: AppTextStyles.body.copyWith(
                  fontSize: reading.unit == null ? 12 : 17,
                  fontWeight: FontWeight.w800,
                  height: 1.05,
                  color: ink,
                ),
              ),
              if (reading.unit != null)
                Text(
                  reading.unit!,
                  style: AppTextStyles.bodySmall.copyWith(
                    fontSize: AppTextStyles.minFontSize,
                    height: 1.05,
                    color: ink,
                  ),
                ),
            ],
          );

    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: reading.fraction.clamp(0, 1)),
              duration: context.motion(AppAnimDurations.slow),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) => CircularProgressIndicator(
                value: value,
                strokeWidth: 4,
                strokeCap: StrokeCap.round,
                backgroundColor: tone.color.withValues(alpha: 0.18),
                valueColor: AlwaysStoppedAnimation(tone.color),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(7),
              // Scales down rather than spilling out of the ring at large
              // text sizes; the row's words carry the same information.
              child: FittedBox(fit: BoxFit.scaleDown, child: centre),
            ),
          ],
        ),
      ),
    );
  }
}

/// Actions offered from a row's menu.
enum _RowAction { edit, addToReceipt, returned, kept, reopen, delete }

/// One item: its deadline dial, name, status in words, and what was paid.
class PurchaseRow extends StatelessWidget {
  const PurchaseRow({
    super.key,
    required this.purchase,
    required this.today,
    required this.onOpen,
    required this.onStatus,
    required this.onDelete,
    required this.onAddToReceipt,
    this.grouped = false,
  });

  final Purchase purchase;
  final CalendarDate today;
  final VoidCallback onOpen;
  final ValueChanged<PurchaseStatus> onStatus;
  final VoidCallback onDelete;
  final VoidCallback onAddToReceipt;

  /// Under a receipt header, which already says the store, date and order.
  final bool grouped;

  @override
  Widget build(BuildContext context) {
    final p = purchase;
    final tone = PurchaseTone.of(p, today);
    final status = purchaseStatusLine(p, today);
    final bought = DateFormat.yMMMd().format(
      DateTime(p.startDate.year, p.startDate.month, p.startDate.day),
    );
    final subtitle = [
      if (p.quantity > 1) 'Qty ${p.quantity}',
      if (p.priceCents != null) formatPriceCents(p.priceCents!),
      if (!grouped) ...[
        if (p.store.isNotEmpty) p.store,
        bought,
        if (p.orderNumber.isNotEmpty) 'Order ${p.orderNumber}',
      ],
      if (p.isDemo) 'Sample',
    ].join(' · ');
    final radius = BorderRadius.circular(AppRadius.lg);

    return Semantics(
      container: true,
      label: AppStrings.purchaseRowLabel(
        itemName: p.itemName,
        store: p.store,
        status: status,
      ),
      // The swipes, for people who cannot swipe: a screen reader lists these
      // in its actions menu.
      customSemanticsActions: p.status != PurchaseStatus.open
          ? null
          : {
              const CustomSemanticsAction(label: 'Mark returned'): () =>
                  onStatus(PurchaseStatus.returned),
              const CustomSemanticsAction(label: 'Keep it'): () =>
                  onStatus(PurchaseStatus.kept),
            },
      child: Material(
        color: tone.fill,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: tone.color.withValues(
              alpha: tone == PurchaseTone.urgent ? 0.7 : 0.22,
            ),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md - 4,
              AppSpacing.sm + 2,
              0,
              AppSpacing.sm + 2,
            ),
            child: Row(
              children: [
                DeadlineDial(purchase: p, today: today),
                const SizedBox(width: AppSpacing.md - 4),
                Expanded(
                  child: ExcludeSemantics(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p.itemName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.body.copyWith(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            decoration: p.status == PurchaseStatus.returned
                                ? TextDecoration.lineThrough
                                : null,
                            decorationColor: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          status,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.bodySmall.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: tone.text,
                          ),
                        ),
                        if (subtitle.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.bodySmall
                                .copyWith(color: AppColors.textSecondary),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                _menu(p),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _menu(Purchase p) {
    PopupMenuItem<_RowAction> item(
      _RowAction value,
      IconData icon,
      String label, {
      Color? color,
    }) =>
        PopupMenuItem(
          value: value,
          child: Row(
            children: [
              Icon(icon, size: 20, color: color ?? AppColors.textSecondary),
              const SizedBox(width: AppSpacing.md),
              Flexible(
                child: Text(label, style: TextStyle(color: color)),
              ),
            ],
          ),
        );

    return PopupMenuButton<_RowAction>(
      tooltip: 'Actions for ${p.itemName}',
      color: AppColors.surface,
      icon: const Icon(Icons.more_vert, color: AppColors.textSecondary),
      onSelected: (action) => switch (action) {
        _RowAction.edit => onOpen(),
        _RowAction.addToReceipt => onAddToReceipt(),
        _RowAction.returned => onStatus(PurchaseStatus.returned),
        _RowAction.kept => onStatus(PurchaseStatus.kept),
        _RowAction.reopen => onStatus(PurchaseStatus.open),
        _RowAction.delete => onDelete(),
      },
      itemBuilder: (_) => [
        item(_RowAction.edit, Icons.edit_outlined, 'Edit'),
        item(
          _RowAction.addToReceipt,
          Icons.add_circle_outline,
          'Add item to this receipt',
        ),
        if (p.status != PurchaseStatus.returned)
          item(
            _RowAction.returned,
            Icons.assignment_return_outlined,
            'Mark returned',
          ),
        if (p.status == PurchaseStatus.open)
          item(_RowAction.kept, Icons.check_circle_outline, 'Keep it'),
        if (p.status != PurchaseStatus.open)
          item(_RowAction.reopen, Icons.undo_rounded, 'Mark as undecided'),
        const PopupMenuDivider(),
        item(
          _RowAction.delete,
          Icons.delete_outline_rounded,
          'Delete',
          color: AppColors.readable(Colors.redAccent),
        ),
      ],
    );
  }
}

/// Swipe right to mark returned, left to keep.
///
/// A shortcut, never the only way: the row's menu and its screen-reader
/// actions offer both, because a swipe is invisible to a screen reader and
/// awkward with a switch device.
///
/// The swipe always springs back (`confirmDismiss` resolves false) and the
/// row leaves when the list rebuilds from the saved change. Letting
/// [Dismissible] remove it would race the database: if the rebuild arrived
/// after the animation, the framework asserts that a dismissed row is still
/// in the tree.
class SwipeToDecide extends StatelessWidget {
  const SwipeToDecide({
    super.key,
    required this.onDecided,
    required this.child,
  });

  final Future<bool> Function(PurchaseStatus status) onDecided;
  final Widget child;

  Widget _background(Alignment align, IconData icon, String label, Color c) {
    final fill = Color.alphaBlend(c.withValues(alpha: 0.25), AppColors.surface);
    final ink = AppColors.readable(c, on: fill);
    return Container(
      alignment: align,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: ink, size: 20),
          const SizedBox(width: AppSpacing.sm),
          Text(
            label,
            style: AppTextStyles.bodySmall.copyWith(
              color: ink,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: key!,
      background: _background(
        Alignment.centerLeft,
        Icons.assignment_return_outlined,
        'Returned',
        AppColors.health,
      ),
      secondaryBackground: _background(
        Alignment.centerRight,
        Icons.check_circle_outline,
        'Keep',
        AppColors.neonCyan,
      ),
      confirmDismiss: (direction) async {
        unawaited(HapticFeedback.mediumImpact());
        await onDecided(
          direction == DismissDirection.startToEnd
              ? PurchaseStatus.returned
              : PurchaseStatus.kept,
        );
        return false;
      },
      child: child,
    );
  }
}

/// What a receipt of several items shows above them: where and when, the
/// order number, how many items, and the total paid when prices are known.
class ReceiptHeader extends StatelessWidget {
  const ReceiptHeader({
    super.key,
    required this.receipt,
    required this.onAddItem,
    required this.onEdit,
  });

  final ReceiptGroup receipt;
  final VoidCallback onAddItem;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final date = receipt.date;
    final total = receipt.totalCents;
    final line = [
      DateFormat.yMMMd().format(DateTime(date.year, date.month, date.day)),
      AppStrings.receiptItemCount(receipt.unitCount),
      if (total != null)
        receipt.totalIsPartial
            ? '${formatPriceCents(total)}+'
            : formatPriceCents(total),
      if (receipt.orderNumber.isNotEmpty) 'Order ${receipt.orderNumber}',
    ].join(' · ');
    final title = receipt.store.isEmpty ? 'Receipt' : receipt.store;

    return Semantics(
      container: true,
      header: true,
      label: 'Receipt: $title, $line',
      child: Row(
        children: [
          ExcludeSemantics(
            child: Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.neonBlue.withValues(alpha: 0.18),
                border: Border.all(
                  color: AppColors.neonBlue.withValues(alpha: 0.4),
                ),
              ),
              child: const Text('🧾', style: TextStyle(fontSize: 17)),
            ),
          ),
          const SizedBox(width: AppSpacing.sm + 4),
          Expanded(
            child: ExcludeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.body.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    line,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodySmall
                        .copyWith(color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            key: ValueKey('receipt-edit-${receipt.key}'),
            tooltip: 'Edit receipt',
            icon: const Icon(
              Icons.edit_outlined,
              color: AppColors.textSecondary,
            ),
            onPressed: onEdit,
          ),
          IconButton(
            key: ValueKey('receipt-add-${receipt.key}'),
            tooltip: 'Add an item to this receipt',
            icon: const Icon(
              Icons.add_circle_outline,
              color: AppColors.textSecondary,
            ),
            onPressed: onAddItem,
          ),
        ],
      ),
    );
  }
}
