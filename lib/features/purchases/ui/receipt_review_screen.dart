import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import 'package:chronosky/core/result.dart';
import 'package:chronosky/features/notifications/services/notification_coordinator.dart';
import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/features/purchases/data/purchase_model.dart';
import 'package:chronosky/features/purchases/receipts/receipt_import.dart';
import 'package:chronosky/features/purchases/receipts/receipt_parser.dart';
import 'package:chronosky/features/purchases/data/store_presets.dart';
import 'package:chronosky/features/purchases/ui/length_field.dart';
import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/features/purchases/state/purchase_provider.dart';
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
    this.awaitingDelivery = false,
    this.selected = true,
  }) : controller = TextEditingController(text: name);

  final TextEditingController controller;
  final int quantity;
  final int? priceCents;

  /// This item's own delivery date, which beats the receipt's date.
  final CalendarDate? startDate;

  /// The last return day printed for this item, which beats the window.
  final CalendarDate? returnBy;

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
  final TextEditingController _warranty = TextEditingController();
  late CalendarDate _date;
  late final bool _dateFound;
  late final List<_DraftItem> _items;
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
    _window = TextEditingController(
      text: (receipt.preset?.returnWindowDays ??
              ReceiptReviewScreen.defaultWindowDays)
          .toString(),
    );
    _dateFound = receipt.date != null;
    _date = receipt.date ?? _today;

    final existing = context.read<PurchaseProvider>().purchases;
    _items = [
      for (final item in receipt.items)
        _DraftItem(
          name: item.name,
          quantity: item.quantity,
          priceCents: item.priceCents,
          startDate: item.startDate,
          returnBy: item.returnBy,
          awaitingDelivery: item.awaitingDelivery,
          selected: !isAlreadyTracked(
            name: item.name,
            store: _store.text,
            date: item.startDate ?? _date,
            existing: existing,
          ),
        ),
    ];
    // Nothing recognised as an item: start with one empty row rather than an
    // empty list, so the screen is still a quick way in.
    if (_items.isEmpty) _items.add(_DraftItem(name: ''));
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

  void _onStoreChanged(String value) {
    final preset = storePresetFor(value);
    setState(() {
      if (preset != null && !_windowEdited) {
        _window.text = preset.returnWindowDays.toString();
        _windowUnit = DurationUnit.day;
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
            (windowAmount == null
                ? null
                : returnWindowDaysFor(windowAmount, _windowUnit, start)),
        warranty: warranty,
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
        helperMaxLines: 2,
        border: const OutlineInputBorder(),
      );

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
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    key: const Key('receipt-store'),
                    controller: _store,
                    textCapitalization: TextCapitalization.words,
                    maxLength: PurchaseLimits.maxStore,
                    onChanged: _onStoreChanged,
                    decoration: _field(
                      'Store',
                      helper: preset == null
                          ? null
                          : 'Typically ${preset.returnWindowDays} days · '
                              '${preset.caveat}',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Semantics(
                    button: true,
                    label:
                        'Purchase or delivery date, $dateLabel. Change date.',
                    excludeSemantics: true,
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
                      helper: returnWindowHint(
                        _window.text,
                        _date,
                        unit: _windowUnit,
                      ),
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
                    onUnitChanged: (u) => setState(() => _warrantyUnit = u),
                    onChanged: (_) => setState(() {}),
                    decoration: _field(
                      'Warranty (optional)',
                      helper: warrantyHint(
                        _warranty.text,
                        _date,
                        unit: _warrantyUnit,
                      ),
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
                    child: Text(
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
    final details = [
      if (item.quantity > 1) 'Qty ${item.quantity}',
      if (item.priceCents != null)
        NumberFormat.simpleCurrency(locale: 'en_US')
            .format(item.priceCents! / 100),
      if (item.startDate != null) 'Delivered ${day(item.startDate!)}',
      if (item.awaitingDelivery) 'Not delivered yet, counted from the order',
      if (item.returnBy != null) 'Return by ${fullDay(item.returnBy!)}',
      if (duplicate) 'Already in your list',
    ].join(' · ');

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
            child: TextField(
              key: Key('receipt-item-$index-name'),
              controller: item.controller,
              maxLength: PurchaseLimits.maxItemName,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => onChanged(),
              decoration: InputDecoration(
                labelText: 'Item',
                helperText: details.isEmpty ? null : details,
                helperMaxLines: 3,
                helperStyle: duplicate
                    ? const TextStyle(color: Colors.amberAccent)
                    : null,
                counterText: '',
                border: const OutlineInputBorder(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
