import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'package:chronosky/core/result.dart';
import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/design_system/neo_button.dart';
import 'package:chronosky/design_system/discard_guard.dart';
import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/features/purchases/data/purchase_model.dart';
import 'package:chronosky/features/purchases/state/purchase_provider.dart';

/// Edits what a receipt's items share: the store, the order number and the
/// date. Each item is still edited on its own for its name, price and
/// return window.
///
/// The date changes every item only when it is changed here: items on one
/// receipt may have been delivered on different days, and opening this to
/// fix a typo in the store must not quietly move their deadlines.
class ReceiptSheet extends StatefulWidget {
  const ReceiptSheet({super.key, required this.receipt, this.today});

  final ReceiptGroup receipt;

  /// For the date picker's range. Injectable for tests.
  final DateTime? today;

  static Future<void> show(BuildContext context, ReceiptGroup receipt) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        // No drag-to-close: it cannot ask before discarding (ADR 0022).
        enableDrag: false,
        backgroundColor: Colors.transparent,
        builder: (_) => ReceiptSheet(receipt: receipt),
      );

  @override
  State<ReceiptSheet> createState() => _ReceiptSheetState();
}

class _ReceiptSheetState extends State<ReceiptSheet> {
  late final TextEditingController _store =
      TextEditingController(text: widget.receipt.store);
  late final TextEditingController _orderNumber =
      TextEditingController(text: widget.receipt.orderNumber);
  late CalendarDate _date = widget.receipt.date;
  bool _saving = false;
  String? _error;

  bool get _dateChanged => _date != widget.receipt.date;

  /// Whether closing now would lose a change.
  bool get _isDirty =>
      _dateChanged ||
      _store.text != widget.receipt.store ||
      _orderNumber.text != widget.receipt.orderNumber;

  late final Listenable _textChanges = Listenable.merge([_store, _orderNumber]);

  /// Whether the items have different dates now, so the user is told that
  /// picking one will line them all up.
  bool get _datesDiffer =>
      widget.receipt.items.map((p) => p.startDate).toSet().length > 1;

  @override
  void dispose() {
    _store.dispose();
    _orderNumber.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = widget.today ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      helpText: 'Purchase or delivery date',
      initialDate: DateTime(_date.year, _date.month, _date.day),
      // The same range as an item's own date.
      firstDate: DateTime(today.year - 20, today.month, today.day),
      lastDate: DateTime(today.year + 1, today.month, today.day),
    );
    if (picked != null && mounted) {
      setState(() => _date = CalendarDate.fromDateTime(picked));
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final result = await context.read<PurchaseProvider>().saveReceipt(
          widget.receipt,
          store: _store.text.trim(),
          orderNumber: _orderNumber.text.trim(),
          date: _dateChanged ? _date : null,
        );
    if (!mounted) return;
    switch (result) {
      case Success():
        Navigator.of(context).pop();
      case Failure(:final failure):
        setState(() {
          _saving = false;
          _error = failure is ValidationFailure
              ? failure.message
              : "Couldn't save the receipt. Nothing was changed; please try "
                  'again.';
        });
    }
  }

  InputDecoration _field(String label) => InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      );

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final dateLabel = DateFormat.yMMMEd()
        .format(DateTime(_date.year, _date.month, _date.day));
    final count = widget.receipt.items.length;
    final secondary =
        AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary);

    return DiscardGuard(
      changes: _textChanges,
      isDirty: () => _isDirty,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: Material(
          color: AppColors.background,
          clipBehavior: Clip.antiAlias,
          shape: const RoundedRectangleBorder(
            borderRadius:
                BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
            side: BorderSide(color: Colors.white10),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.9,
            ),
            child: SingleChildScrollView(
              padding: AppResponsive.screenPadding(context),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Edit receipt',
                          style: AppTextStyles.heading3,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        // maybePop, so unsaved changes are asked about.
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(Icons.close, color: Colors.white54),
                      ),
                    ],
                  ),
                  Text(
                    count == 1
                        ? 'Changes here apply to its item.'
                        : 'Changes here apply to all $count items.',
                    style: secondary,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    key: const Key('receipt-store'),
                    controller: _store,
                    textCapitalization: TextCapitalization.words,
                    maxLength: PurchaseLimits.maxStore,
                    decoration: _field('Store (optional)'),
                  ),
                  TextField(
                    key: const Key('receipt-order-number'),
                    controller: _orderNumber,
                    maxLength: PurchaseLimits.maxOrderNumber,
                    decoration: _field('Order or receipt number (optional)'),
                  ),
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
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    _dateChanged
                        ? 'Every item will use this date. Return and warranty '
                            'deadlines move with it.'
                        : _datesDiffer
                            ? 'Items have different dates. Pick one only to '
                                'give them all the same date.'
                            : 'Return and warranty deadlines count from this '
                                'date.',
                    key: const Key('receipt-date-note'),
                    style: secondary,
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      _error!,
                      style: AppTextStyles.bodySmall
                          .copyWith(color: Colors.orangeAccent),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  Semantics(
                    button: true,
                    label: 'Save receipt',
                    excludeSemantics: true,
                    // The child's own tap action is excluded with its semantics, so
                    // the wrapper carries it, or a screen reader could not activate it.
                    onTap: _saving ? null : _save,
                    child: NeoButton(
                      key: const Key('receipt-save'),
                      onPressed: _saving ? null : _save,
                      child: Text('Save receipt', style: AppTextStyles.button),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
