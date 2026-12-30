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
import 'package:chronosky/design_system/discard_guard.dart';
import 'package:chronosky/design_system/neo_button.dart';
import 'package:chronosky/features/purchases/ui/entry_fields.dart';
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
    _storeFocus.dispose();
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

  /// What the review held when it opened, to tell whether leaving would
  /// lose the user's corrections.
  late final Object _opened = _snapshot();

  Object _snapshot() => (
        _store.text,
        _window.text,
        _warranty.text,
        _windowUnit,
        _warrantyUnit,
        _date,
        _remindersEnabled,
        _rememberPolicy,
        _items.length,
        [for (final i in _items) '${i.selected}:${i.controller.text}']
            .join('|'),
      );

  /// A store picked from the list: the same as typing it, all at once.
  void _pickStore(StoreSuggestion s) {
    _store.text = s.store;
    _onStoreChanged(s.store);
    FocusManager.instance.primaryFocus?.unfocus();
  }

  late final FocusNode _storeFocus = FocusNode();

  @override
  Widget build(BuildContext context) {
    final existing = context.watch<PurchaseProvider>().purchases;
    final preset = storePresetFor(_store.text);
    final chosen = _chosen;
    final chosenCount = chosen.length;
    final printedCount =
        chosen.where((i) => i.printedWindow(i.startOr(_date)) != null).length;
    final secondary =
        AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary);
    const gap = SizedBox(height: AppSpacing.md);

    // The footer's deadlines: one date when every chosen item shares it,
    // otherwise a plain "varies", never a date that is wrong for some.
    final windowAmount = _optionalInt(_window.text);
    final ownWindow =
        chosen.any((i) => i.returnBy != null || i.sellerWindow.value != null);
    final returnBy = windowAmount == null
        ? null
        : _date.addDays(returnWindowDaysFor(windowAmount, _windowUnit, _date));
    final warrantyAmount = _optionalInt(_warranty.text);
    final ownWarranty = chosen.any((i) => i.warranty.value != null);
    final warrantyLength = warrantyAmount == null
        ? null
        : PolicyLength(warrantyAmount, _warrantyUnit);
    final totalCents = chosen.fold<int?>(null, (sum, i) {
      final price = i.priceCents;
      return price == null ? sum : (sum ?? 0) + price * i.quantity;
    });
    final money = NumberFormat.simpleCurrency(locale: 'en_US');
    final prefix = [
      chosenCount == 1 ? '1 item' : '$chosenCount items',
      if (totalCents != null) money.format(totalCents / 100),
    ].join(' · ');

    return DiscardGuard(
      changes: Listenable.merge([
        _store,
        _window,
        _warranty,
        for (final i in _items) i.controller,
      ]),
      isDirty: () => _snapshot() != _opened,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.background,
          surfaceTintColor: Colors.transparent,
          titleSpacing: 0,
          title: Text('Review receipt', style: AppTextStyles.heading3),
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              Expanded(
                // Built whole, not lazily: a receipt is a short form, and a
                // field scrolled out of view must still exist to hold its
                // value and its error.
                child: SingleChildScrollView(
                  padding: AppResponsive.screenPadding(context),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.lock_outline_rounded,
                            size: 16,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(width: AppSpacing.xs + 2),
                          Expanded(
                            child: Text(
                              'Read on this device. Check it against your '
                              'receipt; nothing is saved until you add it.',
                              style: secondary,
                            ),
                          ),
                        ],
                      ),
                      if (_gapsLine() case final gaps?) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Container(
                          key: const Key('receipt-gaps'),
                          padding: const EdgeInsets.all(AppSpacing.sm + 4),
                          decoration: BoxDecoration(
                            color:
                                AppColors.surfaceLight.withValues(alpha: 0.4),
                            borderRadius: BorderRadius.circular(AppRadius.md),
                          ),
                          child: Row(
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
                        ),
                      ],
                      const SizedBox(height: AppSpacing.md),
                      EntrySection(
                        title: 'Receipt',
                        icon: Icons.receipt_long_outlined,
                        children: [
                          StoreField(
                            fieldKey: const Key('receipt-store'),
                            controller: _store,
                            focusNode: _storeFocus,
                            onPicked: _pickStore,
                            onChanged: _onStoreChanged,
                            decoration: _field('Store').copyWith(
                              hintText: 'Type or pick a store',
                              counterText: '',
                              prefixIcon: const Icon(
                                Icons.search_rounded,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                          if (preset != null)
                            SourceNote(
                              '${preset.caveat}.',
                              icon: Icons.storefront_outlined,
                            ),
                          gap,
                          PurchaseDateField(
                            pickKey: const Key('receipt-date'),
                            date: _date,
                            today: _today,
                            onChanged: (d) => setState(() => _date = d),
                            onPick: _pickDate,
                            note: _dateFound
                                ? null
                                : const SourceNote(
                                    'No date found on the receipt, so this is '
                                    'today. Change it if needed.',
                                    key: Key('receipt-date-missing'),
                                    warning: true,
                                  ),
                          ),
                        ],
                      ),
                      // What was read comes first: it is what most needs
                      // checking. The receipt-wide window and warranty
                      // follow, and apply to every item without its own.
                      EntrySection(
                        title: 'Items',
                        icon: Icons.shopping_bag_outlined,
                        trailing: Text(
                          '$chosenCount of ${_items.length} chosen',
                          style: secondary,
                        ),
                        children: [
                          if (widget.receipt.items.isEmpty)
                            const Padding(
                              padding: EdgeInsets.only(bottom: AppSpacing.sm),
                              child: SourceNote(
                                'No items found — add them here',
                                warning: true,
                              ),
                            ),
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
                              onPressed: () => setState(
                                () => _items.add(_DraftItem(name: '')),
                              ),
                              icon: const Icon(Icons.add_rounded),
                              label: const Text('Add another item'),
                            ),
                          ),
                        ],
                      ),
                      EntrySection(
                        title: 'Return and warranty',
                        icon: Icons.verified_user_outlined,
                        children: [
                          Text('Return window', style: secondary),
                          const SizedBox(height: AppSpacing.sm),
                          LengthChoices(
                            options: LengthChoices.returnWindows,
                            amount: _window.text,
                            unit: _windowUnit,
                            onSelected: (v) => setState(() {
                              _windowEdited = true;
                              _window.text = v?.amount.toString() ?? '';
                              if (v != null) _windowUnit = v.unit;
                            }),
                          ),
                          gap,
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
                            onChanged: (_) =>
                                setState(() => _windowEdited = true),
                            decoration: _field(
                              'Or type the window',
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
                            SourceNote(
                              printedCount == chosenCount
                                  ? 'Every item uses the last return day printed '
                                      'on the receipt instead.'
                                  : '$printedCount of $chosenCount items use '
                                      'the last return day printed on the '
                                      'receipt instead.',
                              key: const Key('receipt-printed-dates'),
                              icon: Icons.event_available_outlined,
                            ),
                          const SizedBox(height: AppSpacing.lg),
                          Text('Warranty', style: secondary),
                          const SizedBox(height: AppSpacing.sm),
                          LengthChoices(
                            options: LengthChoices.warranties,
                            amount: _warranty.text,
                            unit: _warrantyUnit,
                            onSelected: (v) => setState(() {
                              _warrantyEdited = true;
                              _warranty.text = v?.amount.toString() ?? '';
                              if (v != null) _warrantyUnit = v.unit;
                            }),
                          ),
                          gap,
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
                            onChanged: (_) =>
                                setState(() => _warrantyEdited = true),
                            decoration: _field(
                              'Or type the warranty',
                              helper: [
                                warrantyHint(
                                  _warranty.text,
                                  _date,
                                  unit: _warrantyUnit,
                                ),
                                if (_warrantySource() case final source?)
                                  source,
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
                                'Later receipts from ${offer.store} start with '
                                'this. A date printed on a receipt still comes '
                                'first.',
                                style: secondary,
                              ),
                            ),
                          SwitchListTile(
                            key: const Key('receipt-reminders'),
                            contentPadding: EdgeInsets.zero,
                            value: _remindersEnabled,
                            onChanged: (v) =>
                                setState(() => _remindersEnabled = v),
                            title: Text('Remind me', style: AppTextStyles.body),
                            subtitle: Text(
                              'Before the last return day and before the '
                              'warranty ends, at 9 AM.',
                              style: secondary,
                            ),
                          ),
                        ],
                      ),
                      Theme(
                        data: Theme.of(context)
                            .copyWith(dividerColor: Colors.transparent),
                        child: ExpansionTile(
                          key: const Key('receipt-source-text'),
                          tilePadding: EdgeInsets.zero,
                          leading: const Icon(
                            Icons.text_snippet_outlined,
                            color: AppColors.textSecondary,
                          ),
                          title: Text(
                            'Text read from the receipt',
                            style: secondary,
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
              ),
              DecoratedBox(
                decoration: const BoxDecoration(
                  color: AppColors.background,
                  border: Border(top: BorderSide(color: AppColors.glassBorder)),
                ),
                child: Padding(
                  padding: AppResponsive.screenPadding(context),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DeadlineSummary(
                        prefix: prefix,
                        returnBy: returnBy,
                        warrantyUntil: warrantyLength != null &&
                                warrantyLength.isValidWarranty
                            ? warrantyLength.after(_date)
                            : null,
                        returnNote:
                            ownWindow ? 'Return dates vary by item' : null,
                        warrantyNote:
                            ownWarranty ? 'Warranties vary by item' : null,
                        reminders: _remindersEnabled,
                      ),
                      const SizedBox(height: AppSpacing.sm + 2),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: Semantics(
                            liveRegion: true,
                            child: Text(
                              _error!,
                              key: const Key('receipt-error'),
                              style: AppTextStyles.bodySmall
                                  .copyWith(color: Colors.orangeAccent),
                            ),
                          ),
                        ),
                      Semantics(
                        button: true,
                        enabled: !_saving && chosenCount > 0,
                        label: _saving
                            ? 'Saving'
                            : chosenCount == 1
                                ? 'Add 1 item'
                                : 'Add $chosenCount items',
                        excludeSemantics: true,
                        // The child's own tap is excluded with its semantics,
                        // so the wrapper carries it for screen readers.
                        onTap: _saving || chosenCount == 0 ? null : _save,
                        // The same main button as adding by hand: these are
                        // two ways into one task, so they look like one.
                        child: NeoButton(
                          key: const Key('receipt-save'),
                          onPressed: _saving || chosenCount == 0 ? null : _save,
                          child: _saving
                              ? const SizedBox.square(
                                  key: Key('receipt-saving'),
                                  dimension: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: Colors.white,
                                    semanticsLabel: 'Saving',
                                  ),
                                )
                              : Text(
                                  chosenCount == 1
                                      ? 'Add 1 item'
                                      : 'Add $chosenCount items',
                                  style: AppTextStyles.button,
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One item read from the receipt: whether to add it, its name (editable),
/// and what the receipt said about it, as small labelled facts.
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
    final details = <(IconData, String)>[
      if (facts.isNotEmpty) (Icons.sell_outlined, facts),
      if (item.returnBy != null)
        (
          Icons.event_available_outlined,
          item.returnBySource == ValueSource.holiday
              ? 'Return by ${fullDay(item.returnBy!)} (holiday window, '
                  'from the receipt)'
              : 'Return by ${fullDay(item.returnBy!)} (from the receipt)',
        ),
      if (item.returnBy == null && item.sellerWindow.value != null)
        (
          Icons.person_outline_rounded,
          'Return within ${item.sellerWindow.value} days (your policy for '
              '${item.seller})',
        ),
      if (item.warranty.value case final w?)
        (
          Icons.verified_user_outlined,
          item.warranty.source == ValueSource.printed
              ? 'Warranty ${w.label} (from the receipt)'
              : 'Warranty ${w.label} (your policy for ${item.seller})',
        ),
    ];

    // Unticked items fade, so what will be added stands out, but stay
    // readable and editable: unticking is a choice, not a deletion.
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm + 2),
      child: Material(
        color: item.selected
            ? AppColors.background.withValues(alpha: 0.6)
            : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(
            color: item.selected
                ? AppColors.accentText.withValues(alpha: 0.4)
                : AppColors.glassBorder,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xs,
            AppSpacing.sm,
            AppSpacing.sm + 4,
            AppSpacing.sm + 4,
          ),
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
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    for (final (icon, line) in details)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.sm),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              icon,
                              size: 16,
                              color: AppColors.textSecondary,
                            ),
                            const SizedBox(width: AppSpacing.xs + 2),
                            Expanded(
                              child: Text(
                                line,
                                style: AppTextStyles.bodySmall.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (duplicate)
                      const SourceNote(
                        'Already in your list',
                        warning: true,
                        icon: Icons.content_copy_rounded,
                      ),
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
