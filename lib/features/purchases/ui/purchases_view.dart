import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'package:chronosky/design_system/empty_state.dart';
import 'package:chronosky/core/result.dart';
import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/features/purchases/data/purchase_model.dart';
import 'package:chronosky/features/purchases/receipts/receipt_parser.dart';
import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/features/purchases/state/purchase_provider.dart';
import 'package:chronosky/features/settings/state/settings_provider.dart';
import 'package:chronosky/design_system/neo_button.dart';
import 'package:chronosky/design_system/strings.dart';
import 'package:chronosky/features/notifications/ui/notification_permission_banner.dart';
import 'package:chronosky/features/purchases/ui/receipt_review_screen.dart';
import 'package:chronosky/features/purchases/ui/purchase_sheet.dart';
import 'package:chronosky/features/purchases/ui/receipt_sheet.dart';
import 'package:chronosky/features/purchases/ui/receipt_import_sheet.dart';
import 'package:chronosky/features/purchases/ui/purchase_cards.dart';
import 'package:chronosky/features/purchases/ui/receipts_summary.dart';
import 'package:chronosky/features/purchases/ui/store_policies_view.dart';

/// The two views of the Receipts tab.
enum ReceiptsSection {
  /// What was bought, and its deadlines.
  items,

  /// What each store and seller allows (plan 0003).
  stores,
}

/// Which part of the list is showing.
enum PurchaseFilter {
  /// A return still possible, or a warranty still running.
  active,

  /// Returned, kept with nothing left running, or past every deadline.
  closed,
}

/// The Receipts tab: what was bought, and how long is left to change your
/// mind. Items from one receipt are shown together under its header.
class PurchasesView extends StatefulWidget {
  const PurchasesView({super.key, this.today});

  /// More receipts than this and a search box appears: about what one phone
  /// screen shows.
  static const int searchThreshold = 6;

  /// Overrides today's date; for tests.
  final CalendarDate? today;

  @override
  State<PurchasesView> createState() => _PurchasesViewState();
}

class _PurchasesViewState extends State<PurchasesView>
    with WidgetsBindingObserver {
  PurchaseFilter _filter = PurchaseFilter.active;
  ReceiptsSection _section = ReceiptsSection.items;

  /// What the search box holds, trimmed and lower-cased.
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _search.dispose();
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
        // A snack bar with an action stays until dismissed by default, and
        // this one would hold back what queues behind it: the warning that
        // notifications are off. "Add another" is a shortcut, not an undo,
        // so it may time out.
        persist: false,
        duration: const Duration(seconds: 6),
        content: Text('Added ${added.itemName}.'),
        action: SnackBarAction(
          key: const Key('add-another-item'),
          label: 'Add another',
          onPressed: () => _addReceipt(addingTo: added),
        ),
      ),
    );
  }

  void _setFilter(PurchaseFilter filter) {
    if (filter == _filter) return;
    HapticFeedback.selectionClick();
    setState(() => _filter = filter);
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
    final matching = [
      for (final p in sorted)
        if (purchaseMatches(p, _query)) p,
    ];
    final active = [
      for (final p in matching)
        if (p.isActive(today)) p,
    ];
    final closed = [
      for (final p in matching)
        if (!p.isActive(today)) p,
    ];
    final shown = _filter == PurchaseFilter.active ? active : closed;
    // Whole receipts, for the header's count and total: a receipt whose items
    // are split between Active and Closed still says what it held.
    final receipts = {
      for (final g in groupByReceipt(visible)) g.key: g,
    };
    final summary = ReceiptsSummary.of(visible, today);
    final searchable =
        visible.length > PurchasesView.searchThreshold || _query.isNotEmpty;
    final pad = AppResponsive.pagePadding(context);

    // One child per receipt rather than one column of them all, so the
    // list builds only what is on screen however many receipts there are.
    final List<Widget> body;
    if (!provider.loaded) {
      body = [if (provider.loadError == null) const _LoadingList()];
    } else if (shown.isEmpty) {
      body = [
        if (_query.isNotEmpty)
          _NoMatches(
            query: _search.text.trim(),
            filter: _filter,
            // Matches the other chip holds, so "nothing matches" is never
            // said while something does.
            otherCount: _filter == PurchaseFilter.active
                ? closed.length
                : active.length,
            onShowOther: () => _setFilter(
              _filter == PurchaseFilter.active
                  ? PurchaseFilter.closed
                  : PurchaseFilter.active,
            ),
          )
        else
          _EmptyState(
            filter: _filter,
            hasAny: visible.isNotEmpty,
            onImport: _importReceipt,
            onAdd: _addReceipt,
          ),
      ];
    } else {
      body = [
        for (final group in groupByReceipt(shown))
          Padding(
            key: ValueKey('entry-${group.key}'),
            padding: EdgeInsets.fromLTRB(pad, 0, pad, AppSpacing.sm + 2),
            child: receipts[group.key]!.items.length > 1
                ? _ReceiptCard(
                    receipt: receipts[group.key]!,
                    shownItems: group.items,
                    rowFor: (p) => _row(p, today, grouped: true),
                    onAddItem: () => _addReceipt(
                      addingTo: receipts[group.key]!.items.first,
                    ),
                    onEdit: () =>
                        ReceiptSheet.show(context, receipts[group.key]!),
                  )
                : _row(group.items.single, today),
          ),
      ];
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(pad, pad, pad, AppSpacing.md),
            // Measured, not read from the screen size: what matters is the
            // width this header actually gets.
            child: LayoutBuilder(
              builder: (context, constraints) => Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            'Receipts',
                            style: AppTextStyles.heading1.copyWith(
                              fontSize: AppResponsive.heading1Size(context),
                            ),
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
                  _HeaderAction(
                    key: const Key('import-receipt'),
                    label: 'Read a receipt',
                    icon: Icons.document_scanner_outlined,
                    onPressed: _importReceipt,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  _HeaderAction(
                    key: const Key('add-purchase'),
                    label: 'Add receipt',
                    icon: Icons.add_rounded,
                    // Worded where there is room; on a narrow phone at large
                    // text the title needs the width, and the icon keeps its
                    // label for screen readers and on long-press.
                    text: constraints.maxWidth /
                                MediaQuery.textScalerOf(context).scale(1) >=
                            320
                        ? 'Add'
                        : null,
                    onPressed: _addReceipt,
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(pad, 0, pad, AppSpacing.md),
            child: SegmentedButton<ReceiptsSection>(
              key: const Key('receipts-section'),
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(
                minimumSize: const Size(0, 48),
                selectedBackgroundColor:
                    AppColors.neonBlue.withValues(alpha: 0.35),
                selectedForegroundColor: AppColors.textPrimary,
                foregroundColor: AppColors.textSecondary,
                side: const BorderSide(color: AppColors.glassBorder),
              ),
              segments: const [
                ButtonSegment(
                  value: ReceiptsSection.items,
                  label: Text('Items'),
                  icon: Icon(Icons.receipt_long_outlined),
                ),
                ButtonSegment(
                  value: ReceiptsSection.stores,
                  label: Text('Stores'),
                  icon: Icon(Icons.storefront_outlined),
                ),
              ],
              selected: {_section},
              onSelectionChanged: (s) {
                HapticFeedback.selectionClick();
                setState(() => _section = s.single);
              },
            ),
          ),
          if (_section == ReceiptsSection.stores)
            const Expanded(child: StorePoliciesView())
          else
            // Everything below the title scrolls as one: the summary, search
            // and filters would otherwise leave no room for the list on a
            // small phone at a large text size.
            Expanded(
              child: ListView(
                key: const Key('purchases-list'),
                padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
                children: [
                  if (provider.loadError != null)
                    _LoadErrorBanner(
                      retrying: provider.retrying,
                      onRetry: provider.retry,
                    ),
                  if (provider.loaded && !summary.isEmpty && _query.isEmpty)
                    Padding(
                      padding: EdgeInsets.fromLTRB(pad, 0, pad, AppSpacing.md),
                      child: ReceiptsSummaryCard(summary: summary),
                    ),
                  if (searchable)
                    Padding(
                      padding: EdgeInsets.fromLTRB(pad, 0, pad, AppSpacing.sm),
                      child: _SearchField(
                        controller: _search,
                        onChanged: (text) =>
                            setState(() => _query = text.trim().toLowerCase()),
                        onClear: () => setState(() {
                          _search.clear();
                          _query = '';
                        }),
                      ),
                    ),
                  if (visible.isNotEmpty)
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: pad),
                      child: Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xs,
                        children: [
                          _FilterChip(
                            label: 'Active (${active.length})',
                            selected: _filter == PurchaseFilter.active,
                            onSelected: () => _setFilter(PurchaseFilter.active),
                          ),
                          _FilterChip(
                            label: 'Closed (${closed.length})',
                            selected: _filter == PurchaseFilter.closed,
                            onSelected: () => _setFilter(PurchaseFilter.closed),
                          ),
                        ],
                      ),
                    ),
                  const NotificationPermissionBanner(
                    message: 'Notifications are off — deadline reminders will '
                        'not arrive.',
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  ...body,
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// One item's row, swipeable while its return is undecided.
  Widget _row(Purchase p, CalendarDate today, {bool grouped = false}) {
    final row = PurchaseRow(
      key: ValueKey(p.id),
      purchase: p,
      today: today,
      grouped: grouped,
      onOpen: () => PurchaseSheet.show(context, editing: p),
      onStatus: (s) => _setStatus(p, s),
      onDelete: () => _delete(p),
      onAddToReceipt: () => _addReceipt(addingTo: p),
    );
    if (p.status != PurchaseStatus.open) return row;
    return SwipeToDecide(
      key: ValueKey('swipe-${p.id}'),
      onDecided: (s) => _setStatus(p, s),
      child: row,
    );
  }
}

/// Whether [p] matches a search for [query] (lower-cased): its name, store,
/// order number or notes contain it. An empty query matches everything.
bool purchaseMatches(Purchase p, String query) {
  if (query.isEmpty) return true;
  bool has(String field) => field.toLowerCase().contains(query);
  return has(p.itemName) || has(p.store) || has(p.orderNumber) || has(p.notes);
}

/// A round 48dp action in the header, labelled for screen readers and on
/// long-press.
class _HeaderAction extends StatelessWidget {
  const _HeaderAction({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.text,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  /// A word shown beside the icon, for the main action: an icon alone said
  /// nothing until long-pressed (UX review #9).
  final String? text;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        // The child's own tap action is excluded with its semantics, so
        // the wrapper carries it, or a screen reader could not activate it.
        onTap: onPressed,
        child: NeoButton(
          width: text == null ? 48 : null,
          height: 48,
          onPressed: onPressed,
          child: text == null
              ? Icon(icon, color: Colors.white)
              : Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, color: Colors.white),
                      const SizedBox(width: AppSpacing.xs),
                      Text(
                        text!,
                        style:
                            AppTextStyles.button.copyWith(color: Colors.white),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

/// Shown once there are more receipts than fit on a screen.
class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return TextField(
      key: const Key('purchases-search'),
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      style: AppTextStyles.body,
      decoration: InputDecoration(
        hintText: 'Search items, stores, order numbers',
        hintStyle: AppTextStyles.body.copyWith(color: AppColors.textTertiary),
        prefixIcon:
            const Icon(Icons.search_rounded, color: AppColors.textTertiary),
        suffixIcon: ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (context, value, _) => value.text.isEmpty
              ? const SizedBox.shrink()
              : IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(
                    Icons.close_rounded,
                    color: AppColors.textSecondary,
                  ),
                  onPressed: onClear,
                ),
        ),
        filled: true,
        fillColor: AppColors.surface,
        isDense: true,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          borderSide: const BorderSide(color: AppColors.glassBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          borderSide: const BorderSide(color: AppColors.glassBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          borderSide: const BorderSide(color: AppColors.accentText),
        ),
      ),
    );
  }
}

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
      showCheckmark: false,
      shape: const StadiumBorder(),
      selectedColor: AppColors.neonBlue.withValues(alpha: 0.35),
      backgroundColor: AppColors.surface,
      // Explicit colour: AppTextStyles.chip carries none, and the chip's
      // default selected label colour measured 1.9:1 on this fill.
      labelStyle: AppTextStyles.chip.copyWith(
        color: selected ? AppColors.textPrimary : AppColors.textSecondary,
      ),
      side: BorderSide(
        color: selected
            ? AppColors.accentText.withValues(alpha: 0.6)
            : AppColors.glassBorder,
      ),
    );
  }
}

/// A receipt of several items: its header and its items in one card, so the
/// grouping is a shape the eye sees, not an indent it has to notice.
class _ReceiptCard extends StatelessWidget {
  const _ReceiptCard({
    required this.receipt,
    required this.shownItems,
    required this.rowFor,
    required this.onAddItem,
    required this.onEdit,
  });

  /// The whole receipt, for the header's count and total.
  final ReceiptGroup receipt;

  /// Its items in the current filter.
  final List<Purchase> shownItems;
  final Widget Function(Purchase) rowFor;
  final VoidCallback onAddItem;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.sm,
        AppSpacing.sm,
        AppSpacing.sm,
        AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: AppColors.glassBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: AppSpacing.xs),
            child: ReceiptHeader(
              key: ValueKey('receipt-${receipt.key}'),
              receipt: receipt,
              onAddItem: onAddItem,
              onEdit: onEdit,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          for (final (i, p) in shownItems.indexed) ...[
            if (i > 0) const SizedBox(height: AppSpacing.xs + 2),
            rowFor(p),
          ],
        ],
      ),
    );
  }
}

/// Placeholder cards while the list is first read, so the screen has its
/// shape at once instead of flashing empty.
class _LoadingList extends StatelessWidget {
  const _LoadingList();

  @override
  Widget build(BuildContext context) {
    final pad = AppResponsive.pagePadding(context);
    return Semantics(
      label: 'Loading receipts',
      child: ExcludeSemantics(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: pad),
          child: Column(
            children: [
              for (var i = 0; i < 3; i++)
                Container(
                  height: 76,
                  margin: const EdgeInsets.only(bottom: AppSpacing.sm + 2),
                  decoration: BoxDecoration(
                    color: AppColors.surface.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    border: Border.all(color: AppColors.glassBorder),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Says the list could not be read, and — once the automatic retries are
/// spent — offers to try again rather than promising a retry that will not
/// come.
class _LoadErrorBanner extends StatelessWidget {
  const _LoadErrorBanner({required this.retrying, required this.onRetry});

  final bool retrying;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    const amber = Colors.orangeAccent;
    final fill = Color.alphaBlend(
      amber.withValues(alpha: 0.12),
      AppColors.surface,
    );
    final pad = AppResponsive.pagePadding(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(pad, 0, pad, AppSpacing.md),
      child: Semantics(
        liveRegion: true,
        child: Container(
          key: const Key('purchases-load-error'),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.xs,
            AppSpacing.xs,
            AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: amber.withValues(alpha: 0.5)),
          ),
          child: Row(
            children: [
              Icon(
                Icons.cloud_off_rounded,
                size: 20,
                color: AppColors.readable(amber, on: fill),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  child: Text(
                    retrying
                        ? "Couldn't load your receipts. Trying again…"
                        : "Couldn't load your receipts.",
                    style: AppTextStyles.bodySmall
                        .copyWith(color: AppColors.textPrimary),
                  ),
                ),
              ),
              if (!retrying)
                TextButton(
                  key: const Key('purchases-retry'),
                  onPressed: onRetry,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.readable(amber, on: fill),
                  ),
                  child: const Text('Try again'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A search that found nothing under the current filter. When the other
/// filter has matches it says so and offers to switch, rather than claiming
/// nothing matches.
class _NoMatches extends StatelessWidget {
  const _NoMatches({
    required this.query,
    required this.filter,
    required this.otherCount,
    required this.onShowOther,
  });

  final String query;
  final PurchaseFilter filter;

  /// How many items match under the other filter.
  final int otherCount;
  final VoidCallback onShowOther;

  @override
  Widget build(BuildContext context) {
    final here = filter == PurchaseFilter.active ? 'active' : 'closed';
    final there = filter == PurchaseFilter.active ? 'Closed' : 'Active';
    final elsewhere = otherCount > 0;
    return Padding(
      padding: AppResponsive.screenPadding(context),
      child: Column(
        children: [
          EmptyState(
            emoji: '🔍',
            title: elsewhere
                ? 'No $here items match “$query”'
                : 'Nothing matches “$query”',
            message: elsewhere
                ? (otherCount == 1
                    ? '1 match in $there.'
                    : '$otherCount matches in $there.')
                : 'Try an item name, a store or an order number.',
            accent: AppColors.neonCyan,
          ),
          if (elsewhere)
            OutlinedButton(
              key: const Key('search-show-other'),
              onPressed: onShowOther,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.accentText,
                side: const BorderSide(color: AppColors.accentText),
                minimumSize: const Size(0, 48),
              ),
              child: Text('Show $there ($otherCount)'),
            ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.filter,
    required this.hasAny,
    required this.onImport,
    required this.onAdd,
  });

  final PurchaseFilter filter;
  final bool hasAny;
  final VoidCallback onImport;
  final VoidCallback onAdd;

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
    return Padding(
      padding: AppResponsive.screenPadding(context),
      child: Column(
        children: [
          EmptyState(
            emoji: emoji,
            title: title,
            message: body,
            accent: AppColors.leisure,
          ),
          // The first visit is where the two ways in need to be obvious; the
          // header's icon buttons say nothing until long-pressed.
          if (!hasAny)
            Wrap(
              alignment: WrapAlignment.center,
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                FilledButton.icon(
                  key: const Key('empty-import-receipt'),
                  onPressed: onImport,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.action,
                    foregroundColor: AppColors.onAction,
                    minimumSize: const Size(0, 48),
                  ),
                  icon: const Icon(Icons.document_scanner_outlined),
                  label: const Text('Read a receipt'),
                ),
                OutlinedButton.icon(
                  key: const Key('empty-add-purchase'),
                  onPressed: onAdd,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.accentText,
                    side: const BorderSide(color: AppColors.accentText),
                    minimumSize: const Size(0, 48),
                  ),
                  icon: const Icon(Icons.edit_note_rounded),
                  label: const Text('Add by hand'),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
