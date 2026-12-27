import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import 'package:chronosky/core/result.dart';
import 'package:chronosky/features/notifications/services/notification_coordinator.dart';
import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/features/purchases/data/purchase_model.dart';
import 'package:chronosky/features/purchases/receipts/receipt_import.dart';
import 'package:chronosky/features/purchases/receipts/receipt_analyzer.dart';
import 'package:chronosky/features/purchases/receipts/receipt_findings.dart';
import 'package:chronosky/features/purchases/data/receipt_finding_repository.dart';
import 'package:chronosky/features/purchases/receipts/receipt_parser.dart';
import 'package:chronosky/features/purchases/data/store_presets.dart';
import 'package:chronosky/features/purchases/ui/length_field.dart';
import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/features/purchases/state/purchase_provider.dart';
import 'package:chronosky/features/purchases/state/store_policy_provider.dart';
import 'package:chronosky/features/purchases/data/store_policy.dart';
import 'package:chronosky/features/purchases/ui/purchase_sheet.dart';

/// Shows what was read from a receipt and creates purchases from it — but
/// only what the user confirms.
///
/// Nothing is saved on the way in. Receipt text is unreliable by nature, so
/// every field is an editable suggestion: the store and its typical window,
/// the date, and one row per item, ticked unless it is already tracked.
class ReceiptReviewScreen extends StatefulWidget {
  const ReceiptReviewScreen({
    super.key,
    required this.receipt,
    required this.sourceText,
    this.today,
  });

  final ParsedReceipt receipt;

  /// The text the receipt was read from, shown on request so the user can
  /// see why something was or was not found.
  final String sourceText;

  /// Injected by tests; the device's today otherwise.
  final CalendarDate? today;

  /// Opens the review and resolves to the number of purchases added.
  static Future<int?> push(
    BuildContext context, {
    required ParsedReceipt receipt,
    required String sourceText,
    CalendarDate? today,
  }) =>
      Navigator.of(context).push<int>(
        MaterialPageRoute(
          builder: (_) => ReceiptReviewScreen(
            receipt: receipt,
            sourceText: sourceText,
            today: today,
          ),
        ),
      );

  /// Window used when the store is not one with a known typical window: the
  /// most common policy, and the same default as adding by hand.
  static const int defaultWindowDays = 30;

  @override
  State<ReceiptReviewScreen> createState() => _ReceiptReviewScreenState();
}

class _DraftItem {
  _DraftItem({
    required String name,
    this.quantity = 1,
    this.priceCents,
    this.startDate,
    this.returnBy,
    this.returnBySource = ValueSource.none,
    this.awaitingDelivery = false,
    this.seller = '',
    this.selected = true,
  }) : controller = TextEditingController(text: name);

  final TextEditingController controller;
  final int quantity;
  final int? priceCents;

  /// This item's own delivery date, which beats the receipt's date.
  final CalendarDate? startDate;

  /// The last return day printed for this item, or for the whole receipt,
  /// which beats the window.
  final CalendarDate? returnBy;

  /// [ValueSource.printed] or [ValueSource.holiday] when [returnBy] is set.
  final ValueSource returnBySource;

  /// "Sold by", or empty.
  final String seller;

  /// A window confirmed for [seller], which beats the receipt's window.
  Sourced<int> sellerWindow = const Sourced.none();

  /// This item's own warranty: printed for it, or its seller's policy.
  Sourced<PolicyLength> warranty = const Sourced.none();

  final bool awaitingDelivery;
  bool selected;

  /// When this item's window starts, given the receipt-wide [fallback].
  CalendarDate startOr(CalendarDate fallback) => startDate ?? fallback;

  /// The window that ends on the printed return day, if there is a usable
  /// one from [start].
  int? printedWindow(CalendarDate start) => returnBy == null
      ? null
      : printedWindowDays(start: start, returnBy: returnBy!);
}

class _ReceiptReviewScreenState extends State<ReceiptReviewScreen> {
  late final TextEditingController _store;
  late final TextEditingController _window;
  late final TextEditingController _warranty;
  late CalendarDate _date;
  late final bool _dateFound;
  late final List<_DraftItem> _items;
  late ReceiptAnalysis _analysis;

  /// Store policies the suggestions draw on, read once on opening.
  late final PolicyBook _policies;

  /// Whether to keep this receipt's window and warranty as the store's
  /// policy. Unticked by default: a policy changes only when the user says
  /// so (ADR 0023).
  bool _rememberPolicy = false;
  final ReceiptAnalyzer _analyzer = defaultReceiptAnalyzer();

  /// Once the user types a warranty, it is theirs, not a suggestion.
  bool _warrantyEdited = false;
  bool _remindersEnabled = true;
  DurationUnit _windowUnit = DurationUnit.day;
  DurationUnit _warrantyUnit = DurationUnit.month;

  /// Once the user types a window, a store change must not overwrite it.
  bool _windowEdited = false;
  bool _saving = false;
  String? _error;

  CalendarDate get _today => widget.today ?? CalendarDate.today();

  @override
  void initState() {
    super.initState();
    final receipt = widget.receipt;
    _store = TextEditingController(text: receipt.store ?? '');
    _policies = context.read<StorePolicyProvider>().book;
    _analysis = _analyze();
    _window = TextEditingController(
      text: (_analysis.returnWindowDays.value ??
              ReceiptReviewScreen.defaultWindowDays)
          .toString(),
    );
    final warranty = _analysis.warranty.value;
    _warranty = TextEditingController(text: warranty?.amount.toString() ?? '');
    if (warranty != null) _warrantyUnit = warranty.unit;
    _dateFound = receipt.date != null;
    _date = receipt.date ?? _today;
    final receiptReturnBy = _analysis.returnBy.value;

    final existing = context.read<PurchaseProvider>().purchases;
    _items = [
      for (final (i, item) in receipt.items.indexed)
        _DraftItem(
          name: item.name,
          quantity: item.quantity,
          priceCents: item.priceCents,
          startDate: item.startDate,
          // A date printed for the item, else one printed for the whole
          // receipt: either is a fact that beats any window.
          returnBy: item.returnBy ?? receiptReturnBy,
          returnBySource: item.returnBy != null
              ? _analysis.items[i].returnBy.source
              : receiptReturnBy != null
                  ? ValueSource.printed
                  : ValueSource.none,
          awaitingDelivery: item.awaitingDelivery,
          seller: item.seller ?? '',
          selected: !isAlreadyTracked(
            name: item.name,
            store: _store.text,
            date: item.startDate ?? _date,
            existing: existing,
          ),
        ),
    ];
    _applyItemAnalysis();
    // Nothing recognised as an item: start with one empty row rather than an
    // empty list, so the screen is still a quick way in.
    if (_items.isEmpty) _items.add(_DraftItem(name: ''));
  }

  ReceiptAnalysis _analyze() => _analyzer.analyze(
        widget.receipt,
        store: _store.text,
        policies: _policies,
      );

  /// Copies each parsed item's own suggestions onto its row. Rows the user
  /// added have none.
  void _applyItemAnalysis() {
    for (final (i, a) in _analysis.items.indexed) {
      _items[i]
        ..sellerWindow = a.returnWindowDays
        ..warranty = a.warranty;
    }
  }

  @override
  void dispose() {
    _store.dispose();
    _window.dispose();
    _warranty.dispose();
    for (final item in _items) {
      item.controller.dispose();
    }
    super.dispose();
  }

  List<_DraftItem> get _chosen => [
        for (final item in _items)
          if (item.selected && item.controller.text.trim().isNotEmpty) item,
      ];

  /// Re-reads the policies for the store as typed: a different store has a
  /// different usual window, unless the user already chose one.
  void _onStoreChanged(String value) {
    setState(() {
      _analysis = _analyze();
      _applyItemAnalysis();
      final window = _analysis.returnWindowDays.value;
      if (window != null && !_windowEdited) {
        _window.text = window.toString();
        _windowUnit = DurationUnit.day;
      }
      final warranty = _analysis.warranty.value;
      if (!_warrantyEdited) {
        _warranty.text = warranty?.amount.toString() ?? '';
        if (warranty != null) _warrantyUnit = warranty.unit;
      }
    });
  }

  Future<void> _pickDate() async {
    final today = _today;
    final picked = await showDatePicker(
      context: context,
      helpText: 'Purchase or delivery date',
      initialDate: DateTime(_date.year, _date.month, _date.day),
      firstDate: DateTime(today.year - 20, today.month, today.day),
      lastDate: DateTime(today.year + 1, today.month, today.day),
    );
    if (picked != null && mounted) {
      setState(() => _date = CalendarDate.fromDateTime(picked));
    }
  }

  int? _optionalInt(String raw) {
    final text = raw.trim();
    return text.isEmpty ? null : int.tryParse(text);
  }

  Future<void> _save() async {
    if (_saving) return;
    final chosen = _chosen;
    if (chosen.isEmpty) {
      setState(() => _error = 'Tick at least one item with a name.');
      return;
    }
    final windowAmount = _optionalInt(_window.text);
    final warrantyAmount = _optionalInt(_warranty.text);
    final warranty = warrantyAmount == null
        ? null
        : PolicyLength(warrantyAmount, _warrantyUnit);

    // Every purchase is built and validated before any is saved, so a bad
    // field never leaves half a receipt imported.
    final drafts = <Purchase>[];
    // One receipt, so one shared id: the list shows its items together, and
    // each still keeps its own date, window and status.
    final receiptId = const Uuid().v4();
    for (final item in chosen) {
      final start = item.startOr(_date);
      final created = Purchase.create(
        itemName: item.controller.text,
        store: _store.text,
        startDate: start,
        // A month-based window is counted from each item's own start, so
        // items delivered on different days each get exactly a month.
        returnWindowDays: item.printedWindow(start) ??
            item.sellerWindow.value ??
            (windowAmount == null
                ? null
                : returnWindowDaysFor(windowAmount, _windowUnit, start)),
        warranty: item.warranty.value ?? warranty,
        seller: item.seller,
        remindersEnabled: _remindersEnabled,
        receiptId: receiptId,
        orderNumber: fitOrderNumber(widget.receipt.orderNumber),
        quantity: clampQuantity(item.quantity),
        priceCents: fitPriceCents(item.priceCents),
      );
      switch (created) {
        case Success(:final value):
          drafts.add(value);
        case Failure(:final failure):
          setState(() => _error = failure.message);
          return;
      }
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    // The policy first: if it cannot be kept, nothing has changed yet and
    // the user can untick it or try again.
    final offer = _rememberPolicy ? _policyOffer() : null;
    if (offer != null) {
      final kept = await context.read<StorePolicyProvider>().save(offer);
      if (!mounted) return;
      if (kept case Failure(:final failure)) {
        setState(() {
          _saving = false;
          _error = failure is ValidationFailure
              ? failure.message
              : 'Could not keep the policy for ${offer.store}. Nothing was '
                  'saved; untick it or try again.';
        });
        return;
      }
    }
    final provider = context.read<PurchaseProvider>();
    var added = 0;
    for (final draft in drafts) {
      final result = await provider.add(draft);
      if (result is Failure) break;
      added++;
    }
    if (!mounted) return;

    if (added < drafts.length) {
      setState(() {
        _saving = false;
        _error = added == 0
            ? 'Could not save. Please try again.'
            : 'Added $added of ${drafts.length}. The rest could not be '
                'saved — untick the added ones and try again.';
        // Untick what was saved so a retry does not duplicate it.
        for (final item in chosen.take(added)) {
          item.selected = false;
        }
      });
      return;
    }

    // What this receipt had and what the user kept, anonymously (ADR
    // 0023). Not awaited and never blocking: the repository logs a failure,
    // and a finding is not worth delaying or failing an import over.
    unawaited(
      context.read<ReceiptFindingRepository>().record(
            findingFor(
              receipt: widget.receipt,
              analysis: _analysis,
              store: _store.text,
              savedWindowDays: windowAmount == null
                  ? null
                  : returnWindowDaysFor(windowAmount, _windowUnit, _date),
              savedWarranty: warranty,
              at: DateTime.now(),
            ),
          ),
    );
    final coordinator = context.read<NotificationCoordinator>();
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop(added);
    if (_remindersEnabled) {
      await PurchaseSheet.confirmReminderDelivery(coordinator, messenger);
    }
  }

  InputDecoration _field(String label, {String? helper}) => InputDecoration(
        labelText: label,
        helperText: helper,
        helperMaxLines: 4,
        border: const OutlineInputBorder(),
      );

  /// Where the receipt-wide window came from, in words, or null once the
  /// user has typed their own.
  String? _windowSource() {
    if (_windowEdited) return null;
    final store = _store.text.trim();
    return switch (_analysis.returnWindowDays.source) {
      ValueSource.printed || ValueSource.holiday => 'From the receipt.',
      ValueSource.yourPolicy => 'Your policy for $store.',
      ValueSource.typical => 'Typical for $store, not from the receipt: '
          'check it.',
      ValueSource.none => 'Not on the receipt. 30 days is common: check '
          'yours.',
    };
  }

  /// Where the receipt-wide warranty came from, in words, or null once the
  /// user has typed their own.
  String? _warrantySource() {
    if (_warrantyEdited) return null;
    return switch (_analysis.warranty.source) {
      ValueSource.printed || ValueSource.holiday => 'From the receipt.',
      ValueSource.yourPolicy => 'Your policy for ${_store.text.trim()}.',
      ValueSource.typical || ValueSource.none => 'Not on the receipt.',
    };
  }

  /// What this receipt did not say, as one sentence, or null.
  String? _gapsLine() {
    final gaps = _analysis.gaps;
    final missing = [
      if (gaps.contains(ReceiptGap.store)) 'store',
      if (gaps.contains(ReceiptGap.date)) 'date',
      if (gaps.contains(ReceiptGap.returnInfo)) 'return policy',
      if (gaps.contains(ReceiptGap.warranty)) 'warranty',
      if (gaps.contains(ReceiptGap.price))
        _analysis.itemsWithoutPrice == widget.receipt.items.length
            ? 'prices'
            : _analysis.itemsWithoutPrice == 1
                ? 'a price for 1 item'
                : 'prices for ${_analysis.itemsWithoutPrice} items',
      if (gaps.contains(ReceiptGap.orderNumber)) 'order number',
    ];
    if (missing.isEmpty) return null;
    return 'Not on this receipt: ${missing.join(', ')}.';
  }

  /// What this receipt would teach the store's policy, when that differs
  /// from what the app already uses for the store; null when there is
  /// nothing new to offer.
  ///
  /// Only values the user typed, or printed for the whole receipt, count:
  /// a typical value is what the policy already says, and an item's own
  /// printed date (Amazon's holiday January 31st) is about that item.
  StorePolicy? _policyOffer() {
    final store = _store.text.trim();
    if (store.isEmpty) return null;
    final windowSource = _analysis.returnWindowDays.source;
    int? window;
    if (_windowEdited || windowSource == ValueSource.printed) {
      final amount = _optionalInt(_window.text);
      window = amount == null
          ? null
          : returnWindowDaysFor(amount, _windowUnit, _date);
    }
    PolicyLength? warranty;
    if (_warrantyEdited || _analysis.warranty.source == ValueSource.printed) {
      final amount = _optionalInt(_warranty.text);
      warranty = amount == null ? null : PolicyLength(amount, _warrantyUnit);
    }
    final current = _policies.returnWindow(store);
    final currentWarranty = _policies.warranty(store);
    final newWindow = window != null &&
        (current.source != ValueSource.yourPolicy || current.value != window);
    final newWarranty = warranty != null &&
        warranty.isValidWarranty &&
        currentWarranty.value != warranty;
    if (!newWindow && !newWarranty) return null;
    final confirmed =
        _policies.confirmed.where((p) => p.matches(store, '')).firstOrNull;
    return StorePolicy(
      store: store,
      returnWindowDays: newWindow ? window : confirmed?.returnWindowDays,
      warranty: newWarranty ? warranty : confirmed?.warranty,
    );
  }

  /// "Use 45-day returns for Costco from now on", naming only what changes.
  String _offerTitle(StorePolicy offer) {
    final store = offer.store;
    final current = _policies.returnWindow(store);
    final parts = [
      if (offer.returnWindowDays != null &&
          (current.source != ValueSource.yourPolicy ||
              current.value != offer.returnWindowDays))
        '${offer.returnWindowDays}-day returns',
      if (offer.warranty != null &&
          _policies.warranty(store).value != offer.warranty)
        'a ${offer.warranty!.label} warranty',
    ];
    return 'Use ${parts.join(' and ')} for $store from now on';
  }

  @override
  Widget build(BuildContext context) {
    final existing = context.watch<PurchaseProvider>().purchases;
    final preset = storePresetFor(_store.text);
    final chosen = _chosen;
    final chosenCount = chosen.length;
    final printedCount =
        chosen.where((i) => i.printedWindow(i.startOr(_date)) != null).length;
    final dateLabel = DateFormat.yMMMEd()
        .format(DateTime(_date.year, _date.month, _date.day));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('Review receipt'),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: AppResponsive.screenPadding(context),
                children: [
                  Text(
                    'Check these against your receipt. Nothing is saved until '
                    'you add it.',
                    style: AppTextStyles.bodySmall
                        .copyWith(color: AppColors.textSecondary),
                  ),
                  if (_gapsLine() case final gaps?) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      key: const Key('receipt-gaps'),
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.info_outline_rounded,
                          size: 18,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            gaps,
                            style: AppTextStyles.bodySmall
                                .copyWith(color: AppColors.textPrimary),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    key: const Key('receipt-store'),
                    controller: _store,
                    textCapitalization: TextCapitalization.words,
                    maxLength: PurchaseLimits.maxStore,
                    onChanged: _onStoreChanged,
                    decoration: _field(
                      'Store',
                      helper: preset?.caveat,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Semantics(
                    button: true,
                    label:
                        'Purchase or delivery date, $dateLabel. Change date.',
                    excludeSemantics: true,
                    // The child's own tap action is excluded with its semantics, so
                    // the wrapper carries it, or a screen reader could not activate it.
                    onTap: _pickDate,
                    child: OutlinedButton.icon(
                      key: const Key('receipt-date'),
                      onPressed: _pickDate,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      icon: const Icon(Icons.event_outlined),
                      label: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Bought or delivered: $dateLabel',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                  if (!_dateFound)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.xs),
                      child: Text(
                        'No date found on the receipt, so this is today. '
                        'Change it if needed.',
                        key: const Key('receipt-date-missing'),
                        style: AppTextStyles.bodySmall
                            .copyWith(color: Colors.amberAccent),
                      ),
                    ),
                  const SizedBox(height: AppSpacing.md),
                  LengthField(
                    fieldKey: const Key('receipt-window'),
                    unitKey: const Key('receipt-window-unit'),
                    controller: _window,
                    unit: _windowUnit,
                    units: DurationUnit.returnUnits,
                    unitLabel: 'Return window unit',
                    onUnitChanged: (u) => setState(() {
                      _windowEdited = true;
                      _windowUnit = u;
                    }),
                    onChanged: (_) => setState(() => _windowEdited = true),
                    decoration: _field(
                      'Return window',
                      helper: [
                        returnWindowHint(
                          _window.text,
                          _date,
                          unit: _windowUnit,
                        ),
                        if (_windowSource() case final source?) source,
                      ].join('\n'),
                    ),
                  ),
                  if (printedCount > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.xs),
                      child: Text(
                        printedCount == chosenCount
                            ? 'Every item uses the last return day printed '
                                'on the receipt instead.'
                            : '$printedCount of $chosenCount items use the '
                                'last return day printed on the receipt '
                                'instead.',
                        key: const Key('receipt-printed-dates'),
                        style: AppTextStyles.bodySmall
                            .copyWith(color: AppColors.textSecondary),
                      ),
                    ),
                  const SizedBox(height: AppSpacing.md),
                  LengthField(
                    fieldKey: const Key('receipt-warranty'),
                    unitKey: const Key('receipt-warranty-unit'),
                    controller: _warranty,
                    unit: _warrantyUnit,
                    units: DurationUnit.warrantyUnits,
                    unitLabel: 'Warranty unit',
                    onUnitChanged: (u) => setState(() {
                      _warrantyEdited = true;
                      _warrantyUnit = u;
                    }),
                    onChanged: (_) => setState(() => _warrantyEdited = true),
                    decoration: _field(
                      'Warranty (optional)',
                      helper: [
                        warrantyHint(
                          _warranty.text,
                          _date,
                          unit: _warrantyUnit,
                        ),
                        if (_warrantySource() case final source?) source,
                      ].join('\n'),
                    ),
                  ),
                  if (_policyOffer() case final offer?)
                    CheckboxListTile(
                      key: const Key('receipt-remember-policy'),
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: _rememberPolicy,
                      onChanged: (v) =>
                          setState(() => _rememberPolicy = v ?? false),
                      title: Text(
                        _offerTitle(offer),
                        style: AppTextStyles.body,
                      ),
                      subtitle: Text(
                        'Later receipts from ${offer.store} start with this. '
                        'A date printed on a receipt still comes first.',
                        style: AppTextStyles.bodySmall
                            .copyWith(color: AppColors.textSecondary),
                      ),
                    ),
                  SwitchListTile(
                    key: const Key('receipt-reminders'),
                    contentPadding: EdgeInsets.zero,
                    value: _remindersEnabled,
                    onChanged: (v) => setState(() => _remindersEnabled = v),
                    title: Text('Remind me', style: AppTextStyles.body),
                    subtitle: Text(
                      'Before the last return day and before the warranty '
                      'ends, at 9 AM.',
                      style: AppTextStyles.bodySmall
                          .copyWith(color: AppColors.textSecondary),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    widget.receipt.items.isEmpty
                        ? 'No items found — add them here'
                        : 'Items',
                    style: AppTextStyles.subtitle,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  for (var i = 0; i < _items.length; i++)
                    _ItemRow(
                      key: Key('receipt-item-$i'),
                      index: i,
                      item: _items[i],
                      duplicate: isAlreadyTracked(
                        name: _items[i].controller.text,
                        store: _store.text,
                        date: _items[i].startOr(_date),
                        existing: existing,
                      ),
                      onChanged: () => setState(() {}),
                    ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      key: const Key('receipt-add-item'),
                      onPressed: () =>
                          setState(() => _items.add(_DraftItem(name: ''))),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Add another item'),
                    ),
                  ),
                  Theme(
                    data: Theme.of(context)
                        .copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      key: const Key('receipt-source-text'),
                      tilePadding: EdgeInsets.zero,
                      title: Text(
                        'Text read from the receipt',
                        style: AppTextStyles.bodySmall
                            .copyWith(color: AppColors.textSecondary),
                      ),
                      children: [
                        SelectableText(
                          widget.sourceText,
                          style: AppTextStyles.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: AppResponsive.screenPadding(context),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          _error!,
                          key: const Key('receipt-error'),
                          style: AppTextStyles.bodySmall
                              .copyWith(color: Colors.redAccent),
                        ),
                      ),
                    ),
                  FilledButton(
                    key: const Key('receipt-save'),
                    onPressed: _saving || chosenCount == 0 ? null : _save,
                    // The app's main-action colour, as on every sheet's
                    // main button.
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.action,
                      foregroundColor: AppColors.onAction,
                      minimumSize: const Size.fromHeight(52),
                      textStyle: AppTextStyles.button,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                      ),
                    ),
                    child: _saving
                        ? const SizedBox.square(
                            key: Key('receipt-saving'),
                            dimension: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: AppColors.onAction,
                              semanticsLabel: 'Saving',
                            ),
                          )
                        : Text(
                            chosenCount == 1
                                ? 'Add 1 item'
                                : 'Add $chosenCount items',
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({
    super.key,
    required this.index,
    required this.item,
    required this.duplicate,
    required this.onChanged,
  });

  final int index;
  final _DraftItem item;
  final bool duplicate;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    String day(CalendarDate d) =>
        DateFormat.MMMd().format(DateTime(d.year, d.month, d.day));
    String fullDay(CalendarDate d) =>
        DateFormat.yMMMd().format(DateTime(d.year, d.month, d.day));
    // Never cut: the return date and the warranty are what the user is here
    // to check, and an ellipsis hid them. The short facts share a line; the
    // deadlines get one each.
    final facts = [
      if (item.quantity > 1) 'Qty ${item.quantity}',
      if (item.priceCents != null)
        NumberFormat.simpleCurrency(locale: 'en_US')
            .format(item.priceCents! / 100),
      if (item.startDate != null) 'Delivered ${day(item.startDate!)}',
      if (item.awaitingDelivery) 'Not delivered yet, counted from the order',
      if (item.seller.isNotEmpty) 'Sold by ${item.seller}',
    ].join(' · ');
    final details = [
      if (facts.isNotEmpty) facts,
      if (item.returnBy != null)
        item.returnBySource == ValueSource.holiday
            ? 'Return by ${fullDay(item.returnBy!)} (holiday window, '
                'from the receipt)'
            : 'Return by ${fullDay(item.returnBy!)} (from the receipt)',
      if (item.returnBy == null && item.sellerWindow.value != null)
        'Return within ${item.sellerWindow.value} days (your policy for '
            '${item.seller})',
      if (item.warranty.value case final w?)
        item.warranty.source == ValueSource.printed
            ? 'Warranty ${w.label} (from the receipt)'
            : 'Warranty ${w.label} (your policy for ${item.seller})',
      if (duplicate) 'Already in your list',
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Checkbox(
            key: Key('receipt-item-$index-selected'),
            value: item.selected,
            semanticLabel: 'Add ${item.controller.text}',
            onChanged: (v) {
              item.selected = v ?? false;
              onChanged();
            },
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  key: Key('receipt-item-$index-name'),
                  controller: item.controller,
                  maxLength: PurchaseLimits.maxItemName,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (_) => onChanged(),
                  decoration: const InputDecoration(
                    labelText: 'Item',
                    counterText: '',
                    border: OutlineInputBorder(),
                  ),
                ),
                for (final line in details)
                  Padding(
                    padding: const EdgeInsets.only(
                      left: AppSpacing.md,
                      top: AppSpacing.xs,
                    ),
                    child: Text(
                      line,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: duplicate && line == 'Already in your list'
                            ? Colors.amberAccent
                            : AppColors.textSecondary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
