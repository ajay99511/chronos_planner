import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'package:chronosky/design_system/empty_state.dart';
import 'package:chronosky/core/result.dart';
import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/features/purchases/data/purchase_model.dart';
import 'package:chronosky/features/purchases/receipts/receipt_import.dart';
import 'package:chronosky/features/purchases/receipts/receipt_parser.dart';
import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/features/purchases/state/purchase_provider.dart';
import 'package:chronosky/features/settings/state/settings_provider.dart';
import 'package:chronosky/design_system/strings.dart';
import 'package:chronosky/design_system/neo_button.dart';
import 'package:chronosky/features/notifications/ui/notification_permission_banner.dart';
import 'package:chronosky/features/purchases/ui/receipt_review_screen.dart';
import 'package:chronosky/features/purchases/ui/purchase_sheet.dart';
import 'package:chronosky/features/purchases/ui/receipt_sheet.dart';
import 'package:chronosky/features/purchases/ui/receipt_import_sheet.dart';

/// Which part of the list is showing.
enum PurchaseFilter {
  /// A return still possible, or a warranty still running.
  active,

  /// Returned, kept with nothing left running, or past every deadline.
  closed,
}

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

/// The Receipts tab: what was bought, and how long is left to change your
/// mind. Items from one receipt are shown together under its header.
class PurchasesView extends StatefulWidget {
  const PurchasesView({super.key, this.today});

  /// Overrides today's date; for tests.
  final CalendarDate? today;

  @override
  State<PurchasesView> createState() => _PurchasesViewState();
}

class _PurchasesViewState extends State<PurchasesView>
    with WidgetsBindingObserver {
  PurchaseFilter _filter = PurchaseFilter.active;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Every countdown is relative to today, and nothing else rebuilds this
  /// screen when the date changes under it. Re-reading the date on resume
  /// keeps "Last day to return is today" from being yesterday's news.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) setState(() {});
  }

  CalendarDate get _today => widget.today ?? CalendarDate.today();

  void _showSnack(SnackBar snack) {
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(snack);
  }

  void _reportFailure(AppFailure failure) {
    _showSnack(
      SnackBar(
        backgroundColor: AppColors.surfaceLight,
        content: Text(
          failure is ValidationFailure
              ? failure.message
              : 'Could not save that change. Please try again.',
        ),
      ),
    );
  }

  /// Changes a purchase's status. Returns whether it was saved.
  ///
  /// Returned and kept offer an undo: both can be done by a stray swipe, and
  /// "returned" also silences a warranty reminder.
  Future<bool> _setStatus(Purchase p, PurchaseStatus status) async {
    final provider = context.read<PurchaseProvider>();
    final result = await provider.setStatus(p, status);
    if (!mounted) return false;
    switch (result) {
      case Failure(:final failure):
        _reportFailure(failure);
        return false;
      case Success():
        if (status != PurchaseStatus.open) {
          _showSnack(
            SnackBar(
              backgroundColor: AppColors.surfaceLight,
              content: Text(
                AppStrings.purchaseMarked(
                  itemName: p.itemName,
                  returned: status == PurchaseStatus.returned,
                ),
              ),
              action: SnackBarAction(
                label: 'Undo',
                onPressed: () async {
                  final undone = await provider.setStatus(p, p.status);
                  if (!mounted) return;
                  if (undone case Failure(:final failure)) {
                    _reportFailure(failure);
                  }
                },
              ),
            ),
          );
        }
        return true;
    }
  }

  Future<void> _delete(Purchase p) async {
    final provider = context.read<PurchaseProvider>();
    final result = await provider.delete(p);
    if (!mounted) return;
    switch (result) {
      case Success(:final value):
        _showSnack(
          SnackBar(
            backgroundColor: AppColors.surfaceLight,
            content: Text(AppStrings.deletedPurchase(value.itemName)),
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () async {
                final restored = await provider.restore(value);
                if (!mounted) return;
                if (restored case Failure(:final failure)) {
                  _reportFailure(failure);
                }
              },
            ),
          ),
        );
      case Failure(:final failure):
        _reportFailure(failure);
    }
  }

  /// Reads a receipt, then hands it to the review screen. Nothing is saved
  /// until the user confirms there.
  Future<void> _importReceipt() async {
    final text = await ReceiptImportSheet.show(context);
    if (text == null || !mounted) return;
    final receipt = parseReceipt(text, today: _today);
    final messenger = ScaffoldMessenger.of(context);
    if (receipt.isEmpty) {
      messenger.showSnackBar(
        SnackBar(
          content: const Text(
            'No receipt details found in that text. Add the items by hand '
            'instead.',
          ),
          action: SnackBarAction(
            label: 'Add',
            onPressed: _addReceipt,
          ),
        ),
      );
      return;
    }
    final added = await ReceiptReviewScreen.push(
      context,
      receipt: receipt,
      sourceText: text,
      today: _today,
    );
    if (added == null || added == 0 || !mounted) return;
    setState(() => _filter = PurchaseFilter.active);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          added == 1 ? 'Added 1 item.' : 'Added $added items.',
        ),
      ),
    );
  }

  /// Opens the add sheet — for a new receipt, or to join [addingTo]'s — and
  /// offers to add the next item of the same receipt once one is saved, so
  /// entering a receipt of several products is a loop, not a hunt.
  Future<void> _addReceipt({Purchase? addingTo}) async {
    final added = await PurchaseSheet.show(context, addingTo: addingTo);
    if (added == null || !mounted) return;
    setState(() => _filter = PurchaseFilter.active);
    _showSnack(
      SnackBar(
        backgroundColor: AppColors.surfaceLight,
        content: Text('Added ${added.itemName}.'),
        action: SnackBarAction(
          key: const Key('add-another-item'),
          label: 'Add another',
          onPressed: () => _addReceipt(addingTo: added),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PurchaseProvider>();
    final demoVisible = context.watch<SettingsProvider>().demoVisible;
    final today = _today;

    final visible = [
      for (final p in provider.purchases)
        if (demoVisible || !p.isDemo) p,
    ];
    final sorted = sortPurchases(visible, today);
    final active = [
      for (final p in sorted)
        if (p.isActive(today)) p,
    ];
    final closed = [
      for (final p in sorted)
        if (!p.isActive(today)) p,
    ];
    final shown = _filter == PurchaseFilter.active ? active : closed;
    // Whole receipts, for the header's count and total: a receipt whose items
    // are split between Active and Closed still says what it held.
    final receipts = {
      for (final g in groupByReceipt(visible)) g.key: g,
    };
    final entries = <Object>[
      for (final group in groupByReceipt(shown))
        if (receipts[group.key]!.items.length > 1) ...[
          receipts[group.key]!,
          for (final p in group.items) (p, true),
        ] else
          (group.items.single, false),
    ];

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: AppResponsive.screenPadding(context),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Receipts',
                        style: AppTextStyles.heading1.copyWith(
                          fontSize: AppResponsive.heading1Size(context),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Return windows and warranties',
                        style: AppTextStyles.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Tooltip(
                  message: 'Read a receipt',
                  child: Semantics(
                    button: true,
                    label: 'Read a receipt',
                    excludeSemantics: true,
                    child: NeoButton(
                      key: const Key('import-receipt'),
                      width: 48,
                      height: 48,
                      onPressed: _importReceipt,
                      child: const Icon(
                        Icons.document_scanner_outlined,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Tooltip(
                  message: 'Add receipt',
                  child: Semantics(
                    button: true,
                    label: 'Add receipt',
                    excludeSemantics: true,
                    child: NeoButton(
                      key: const Key('add-purchase'),
                      width: 48,
                      height: 48,
                      onPressed: _addReceipt,
                      child: const Icon(Icons.add_rounded, color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: AppResponsive.horizontalPadding(context),
            child: Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                _FilterChip(
                  label: 'Active (${active.length})',
                  selected: _filter == PurchaseFilter.active,
                  onSelected: () =>
                      setState(() => _filter = PurchaseFilter.active),
                ),
                _FilterChip(
                  label: 'Closed (${closed.length})',
                  selected: _filter == PurchaseFilter.closed,
                  onSelected: () =>
                      setState(() => _filter = PurchaseFilter.closed),
                ),
              ],
            ),
          ),
          const NotificationPermissionBanner(
            message: 'Notifications are off — deadline reminders will not '
                'arrive.',
          ),
          if (provider.loadError != null)
            Padding(
              padding: AppResponsive.horizontalPadding(context),
              child: Text(
                'Could not load your receipts. Retrying…',
                style: AppTextStyles.bodySmall
                    .copyWith(color: Colors.orangeAccent),
              ),
            ),
          const SizedBox(height: AppSpacing.sm),
          Expanded(
            child: !provider.loaded
                ? const SizedBox.shrink()
                : shown.isEmpty
                    ? _EmptyState(filter: _filter, hasAny: visible.isNotEmpty)
                    : ListView.separated(
                        padding: EdgeInsets.fromLTRB(
                          AppResponsive.pagePadding(context),
                          0,
                          AppResponsive.pagePadding(context),
                          AppSpacing.xl,
                        ),
                        itemCount: entries.length,
                        separatorBuilder: (_, i) => SizedBox(
                          // Items of one receipt sit closer together than
                          // separate receipts, so the grouping reads at a
                          // glance.
                          height: _isGroupedItem(entries[i + 1])
                              ? AppSpacing.xs
                              : AppSpacing.sm,
                        ),
                        itemBuilder: (context, i) {
                          final entry = entries[i];
                          if (entry is ReceiptGroup) {
                            return _ReceiptHeader(
                              key: ValueKey('receipt-${entry.key}'),
                              receipt: entry,
                              onAddItem: () =>
                                  _addReceipt(addingTo: entry.items.first),
                              onEdit: () => ReceiptSheet.show(context, entry),
                            );
                          }
                          final (p, grouped) = entry as (Purchase, bool);
                          final row = _PurchaseRow(
                            key: ValueKey(p.id),
                            purchase: p,
                            today: today,
                            grouped: grouped,
                            onOpen: () =>
                                PurchaseSheet.show(context, editing: p),
                            onStatus: (s) => _setStatus(p, s),
                            onDelete: () => _delete(p),
                            onAddToReceipt: () => _addReceipt(addingTo: p),
                          );
                          final child = p.status != PurchaseStatus.open
                              ? row
                              : _SwipeToDecide(
                                  key: ValueKey('swipe-${p.id}'),
                                  onDecided: (s) => _setStatus(p, s),
                                  child: row,
                                );
                          if (!grouped) return child;
                          // Indented under its receipt's header.
                          return Padding(
                            padding: const EdgeInsets.only(
                              left: AppSpacing.md,
                            ),
                            child: child,
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

/// Whether a list entry is an item shown under its receipt's header.
bool _isGroupedItem(Object entry) => entry is (Purchase, bool) && entry.$2;

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onSelected(),
      selectedColor: AppColors.neonBlue.withValues(alpha: 0.35),
      backgroundColor: AppColors.surface,
      // Explicit colour: AppTextStyles.chip carries none, and the chip's
      // default selected label colour measured 1.9:1 on this fill.
      labelStyle: AppTextStyles.chip.copyWith(
        color: selected ? AppColors.textPrimary : AppColors.textSecondary,
      ),
      side: const BorderSide(color: Colors.white10),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.filter, required this.hasAny});

  final PurchaseFilter filter;
  final bool hasAny;

  @override
  Widget build(BuildContext context) {
    final (emoji, title, body) = switch ((filter, hasAny)) {
      (PurchaseFilter.active, false) => (
          '🧾',
          'Never miss a return window',
          'Add a receipt, or read one from a photo or PDF. Each item gets '
              'its return window or warranty, and a nudge before the '
              'deadline.',
        ),
      (PurchaseFilter.active, true) => (
          '✅',
          'Nothing needs attention',
          'Every item is returned, kept or past its deadlines.',
        ),
      (PurchaseFilter.closed, _) => (
          '📦',
          'Nothing closed yet',
          'Items you return or keep, and expired windows, end up here.',
        ),
    };
    return ListView(
      padding: AppResponsive.screenPadding(context),
      children: [
        EmptyState(
          emoji: emoji,
          title: title,
          message: body,
          accent: AppColors.leisure,
        ),
      ],
    );
  }
}

/// Swipe right to mark returned, left to keep.
///
/// A shortcut, never the only way: the row's menu offers both, because a
/// swipe is invisible to a screen reader and awkward with a switch device.
///
/// The swipe always springs back (`confirmDismiss` resolves false) and the
/// row leaves when the list rebuilds from the saved change. Letting
/// [Dismissible] remove it would race the database: if the rebuild arrived
/// after the animation, the framework asserts that a dismissed row is still
/// in the tree.
class _SwipeToDecide extends StatelessWidget {
  const _SwipeToDecide({
    super.key,
    required this.onDecided,
    required this.child,
  });

  final Future<bool> Function(PurchaseStatus status) onDecided;
  final Widget child;

  Widget _background(Alignment align, IconData icon, String label, Color c) =>
      Container(
        alignment: align,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        decoration: BoxDecoration(
          color: c.withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: c, size: 20),
            const SizedBox(width: AppSpacing.sm),
            Text(label, style: AppTextStyles.bodySmall.copyWith(color: c)),
          ],
        ),
      );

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
class _ReceiptHeader extends StatelessWidget {
  const _ReceiptHeader({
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
      child: Padding(
        padding: const EdgeInsets.only(top: AppSpacing.xs),
        child: Row(
          children: [
            const ExcludeSemantics(
              child: Text('🧾', style: TextStyle(fontSize: 18)),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: ExcludeSemantics(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.label
                          .copyWith(color: AppColors.textPrimary),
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
              icon: const Icon(Icons.edit_outlined, color: Colors.white70),
              onPressed: onEdit,
            ),
            IconButton(
              key: ValueKey('receipt-add-${receipt.key}'),
              tooltip: 'Add an item to this receipt',
              icon: const Icon(Icons.add_circle_outline, color: Colors.white70),
              onPressed: onAddItem,
            ),
          ],
        ),
      ),
    );
  }
}

/// Actions offered from a row's menu.
enum _RowAction { edit, addToReceipt, returned, kept, reopen, delete }

class _PurchaseRow extends StatelessWidget {
  const _PurchaseRow({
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

  /// Within this many days a return is shown as urgent. The words already
  /// say how close it is; the colour only reinforces it.
  static const int _urgentDays = 3;

  @override
  Widget build(BuildContext context) {
    final p = purchase;
    final status = purchaseStatusLine(p, today);
    final returnLeft = p.isReturnOpen(today) ? p.returnDaysLeft(today) : null;
    final urgent = returnLeft != null && returnLeft <= _urgentDays;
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

    return Semantics(
      container: true,
      label: AppStrings.purchaseRowLabel(
        itemName: p.itemName,
        store: p.store,
        status: status,
      ),
      child: Material(
        color: AppColors.surfaceLight.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          onTap: onOpen,
          child: Container(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.xs,
              AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(
                color: urgent
                    ? Colors.orangeAccent.withValues(alpha: 0.6)
                    : Colors.white10,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: ExcludeSemantics(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p.itemName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.body
                              .copyWith(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          status,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.bodySmall.copyWith(
                            color: urgent
                                ? Colors.orangeAccent
                                : AppColors.accentText,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.bodySmall
                              .copyWith(color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ),
                PopupMenuButton<_RowAction>(
                  tooltip: 'Actions for ${p.itemName}',
                  icon: const Icon(Icons.more_vert, color: Colors.white70),
                  onSelected: (action) => switch (action) {
                    _RowAction.edit => onOpen(),
                    _RowAction.addToReceipt => onAddToReceipt(),
                    _RowAction.returned => onStatus(PurchaseStatus.returned),
                    _RowAction.kept => onStatus(PurchaseStatus.kept),
                    _RowAction.reopen => onStatus(PurchaseStatus.open),
                    _RowAction.delete => onDelete(),
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: _RowAction.edit,
                      child: Text('Edit'),
                    ),
                    const PopupMenuItem(
                      value: _RowAction.addToReceipt,
                      child: Text('Add item to this receipt'),
                    ),
                    if (p.status != PurchaseStatus.returned)
                      const PopupMenuItem(
                        value: _RowAction.returned,
                        child: Text('Mark returned'),
                      ),
                    if (p.status == PurchaseStatus.open)
                      const PopupMenuItem(
                        value: _RowAction.kept,
                        child: Text('Keep it'),
                      ),
                    if (p.status != PurchaseStatus.open)
                      const PopupMenuItem(
                        value: _RowAction.reopen,
                        child: Text('Mark as undecided'),
                      ),
                    const PopupMenuItem(
                      value: _RowAction.delete,
                      child: Text('Delete'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
