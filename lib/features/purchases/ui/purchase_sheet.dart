import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'package:chronosky/core/result.dart';
import 'package:chronosky/features/notifications/services/notification_coordinator.dart';
import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/features/purchases/data/purchase_model.dart';
import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/features/purchases/state/purchase_provider.dart';
import 'package:chronosky/design_system/strings.dart';
import 'package:chronosky/design_system/choice_chips.dart';
import 'package:chronosky/design_system/neo_button.dart';
import 'package:chronosky/design_system/discard_guard.dart';
import 'package:chronosky/features/purchases/ui/entry_fields.dart';
import 'package:chronosky/features/purchases/ui/length_field.dart';

/// Adds an item from a receipt, or edits one.
///
/// Built for the moment at the counter: only the item, the date and one of
/// the two windows are needed, and the date starts at today. Everything else
/// is optional and can be filled in later.
///
/// With [addingTo], the new item joins that item's receipt: the store, date,
/// order number and windows start as the receipt's, so a second product is
/// a name and a tap.
class PurchaseSheet extends StatefulWidget {
  const PurchaseSheet({super.key, this.editing, this.addingTo, this.today});

  /// The item being edited, or null to add a new one.
  final Purchase? editing;

  /// An item on the receipt the new item joins; ignored when [editing].
  final Purchase? addingTo;

  /// Overrides today's date; for tests.
  final CalendarDate? today;

  /// Opens the sheet. Completes with the item added, or null when the sheet
  /// was closed or an item was edited.
  static Future<Purchase?> show(
    BuildContext context, {
    Purchase? editing,
    Purchase? addingTo,
  }) {
    return showModalBottomSheet<Purchase>(
      context: context,
      isScrollControlled: true,
      // A drag closes a sheet without asking, so it would throw away what
      // was typed; the close button, the back gesture and a tap outside all
      // ask first (DiscardGuard, ADR 0022).
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (_) => PurchaseSheet(editing: editing, addingTo: addingTo),
    );
  }

  /// Asks for notification permission at the first save that wants
  /// reminders — the first moment the request has a reason the user can see —
  /// and says plainly if the answer means nothing will arrive.
  static Future<void> confirmReminderDelivery(
    NotificationCoordinator coordinator,
    ScaffoldMessengerState messenger,
  ) async {
    final granted = await coordinator.ensureNotificationPermission();
    if (granted) return;
    messenger.showSnackBar(
      const SnackBar(
        content: Text(
          'Saved, but notifications are off so deadline reminders will not '
          'arrive. Enable them in system settings.',
        ),
        duration: Duration(seconds: 6),
      ),
    );
  }

  @override
  State<PurchaseSheet> createState() => _PurchaseSheetState();
}

class _PurchaseSheetState extends State<PurchaseSheet> {
  late final TextEditingController _name;
  late final TextEditingController _store;
  late final TextEditingController _window;
  late final TextEditingController _warranty;
  late final TextEditingController _notes;
  late final TextEditingController _orderNumber;
  late final TextEditingController _quantity;
  late final TextEditingController _price;
  late CalendarDate _startDate;

  /// The unit the return window is typed in; it is saved as days.
  DurationUnit _windowUnit = DurationUnit.day;

  /// The unit the warranty is typed and saved in.
  late DurationUnit _warrantyUnit;
  late bool _remindersEnabled;
  late int _leadDays;
  String? _error;

  /// The field [_error] belongs to, marked on that field; null for a failure
  /// no one field caused, which the footer reports instead.
  PurchaseField? _errorField;

  /// The fields an error can be shown on, so focus can be moved to it.
  final Map<PurchaseField, FocusNode> _focus = {
    for (final f in const [
      PurchaseField.itemName,
      PurchaseField.quantity,
      PurchaseField.price,
      PurchaseField.store,
      PurchaseField.returnWindow,
      PurchaseField.warranty,
      PurchaseField.orderNumber,
      PurchaseField.notes,
    ])
      f: FocusNode(),
  };
  bool _saving = false;

  bool get _isEditing => widget.editing != null;

  /// The receipt a new item joins, or null.
  Purchase? get _joining => _isEditing ? null : widget.addingTo;
  CalendarDate get _today => widget.today ?? CalendarDate.today();

  @override
  void initState() {
    super.initState();
    final p = widget.editing;
    // Receipt-wide details come from the receipt being joined; the item's
    // own (name, quantity, price, notes) start empty.
    final base = p ?? _joining;
    _name = TextEditingController(text: p?.itemName ?? '');
    _store = TextEditingController(text: base?.store ?? '');
    // A new item starts with a 30-day window: the most common policy, and a
    // prompt to check rather than a blank the user has to think about.
    _window = TextEditingController(
      text: base == null ? '30' : (base.returnWindowDays?.toString() ?? ''),
    );
    _warranty = TextEditingController(
      text: base?.warranty?.amount.toString() ?? '',
    );
    _warrantyUnit = base?.warranty?.unit ?? DurationUnit.month;
    _notes = TextEditingController(text: p?.notes ?? '');
    _orderNumber = TextEditingController(text: base?.orderNumber ?? '');
    _quantity = TextEditingController(text: '${p?.quantity ?? 1}');
    _price = TextEditingController(
      text: p?.priceCents == null ? '' : _formatCents(p!.priceCents!),
    );
    _startDate = base?.startDate ?? _today;
    _remindersEnabled = base?.remindersEnabled ?? true;
    _leadDays = base?.returnLeadDays ?? PurchaseLimits.defaultLeadDays;
    _opened = _snapshot();
  }

  /// What the form held when it opened, to tell whether closing it would
  /// lose anything.
  late final Object _opened;

  /// Everything the user can change, as one comparable value.
  Object _snapshot() => (
        _name.text,
        _store.text,
        _window.text,
        _warranty.text,
        _notes.text,
        _orderNumber.text,
        _quantity.text,
        _price.text,
        _startDate,
        _windowUnit,
        _warrantyUnit,
        _remindersEnabled,
        _leadDays,
      );

  bool get _isDirty => _snapshot() != _opened;

  late final Listenable _textChanges = Listenable.merge([
    _name,
    _store,
    _window,
    _warranty,
    _notes,
    _orderNumber,
    _quantity,
    _price,
  ]);

  /// Lead times offered for the first return nudge. A short list rather than
  /// a free number: these cover "this week" to "plan a trip", and a picker is
  /// faster than typing at a counter. An edited purchase keeps whatever it
  /// already has, even if it is not one of these.
  static const List<int> _leadChoices = [1, 3, 7, 14];

  @override
  void dispose() {
    _name.dispose();
    _store.dispose();
    _window.dispose();
    _warranty.dispose();
    _notes.dispose();
    _orderNumber.dispose();
    _quantity.dispose();
    _price.dispose();
    for (final node in _focus.values) {
      node.dispose();
    }
    super.dispose();
  }

  /// Cents as the user would type them: `19.99`, or `20` for whole dollars.
  static String _formatCents(int cents) => cents % 100 == 0
      ? '${cents ~/ 100}'
      : '${cents ~/ 100}.${(cents % 100).toString().padLeft(2, '0')}';

  /// Blank is "not tracked"; anything else must be a whole number, or the
  /// field is reported rather than silently dropped.
  int? _parseOptional(String raw, String field) {
    final text = raw.trim();
    if (text.isEmpty) return null;
    final value = int.tryParse(text);
    if (value == null) throw FormatException('$field must be a whole number.');
    return value;
  }

  Future<void> _pickDate() async {
    final today = _today;
    final picked = await showDatePicker(
      context: context,
      helpText: 'Purchase or delivery date',
      initialDate: DateTime(_startDate.year, _startDate.month, _startDate.day),
      // Twenty years back matches the longest warranty accepted, for cover
      // bought long before the app was installed; a year ahead covers a
      // pre-order or a delayed delivery.
      firstDate: DateTime(today.year - 20, today.month, today.day),
      lastDate: DateTime(today.year + 1, today.month, today.day),
    );
    if (picked != null && mounted) {
      setState(() => _startDate = CalendarDate.fromDateTime(picked));
    }
  }

  /// Reports [message] on [field], and moves focus there so the field is in
  /// view and a screen reader reads the field with its error.
  void _fail(PurchaseField? field, String message) {
    setState(() {
      _saving = false;
      _error = message;
      _errorField = field;
    });
    _focus[field]?.requestFocus();
  }

  /// Clears [field]'s error once the user starts fixing it.
  void _edited(PurchaseField field) {
    if (_errorField == field) {
      setState(() {
        _error = null;
        _errorField = null;
      });
    }
  }

  /// [field]'s error, if it has the current one.
  String? _errorOn(PurchaseField field) => _errorField == field ? _error : null;

  Future<void> _save() async {
    if (_saving) return;
    final int? window;
    final PolicyLength? warranty;
    final int quantity;
    final int? priceCents;
    try {
      final amount = _parseOptional(_window.text, 'Return window');
      window = amount == null
          ? null
          : returnWindowDaysFor(amount, _windowUnit, _startDate);
    } on FormatException catch (e) {
      return _fail(PurchaseField.returnWindow, e.message);
    }
    try {
      final amount = _parseOptional(_warranty.text, 'Warranty');
      warranty = amount == null ? null : PolicyLength(amount, _warrantyUnit);
    } on FormatException catch (e) {
      return _fail(PurchaseField.warranty, e.message);
    }
    try {
      quantity = _parseOptional(_quantity.text, 'Quantity') ?? 1;
    } on FormatException catch (e) {
      return _fail(PurchaseField.quantity, e.message);
    }
    try {
      priceCents = parsePriceCents(_price.text);
    } on FormatException catch (e) {
      return _fail(PurchaseField.price, e.message);
    }
    final orderNumber = _orderNumber.text.trim();

    // Checked here as well as on save, to learn which field to mark.
    final invalid = validatePurchaseFieldsAt(
      itemName: _name.text,
      store: _store.text.trim(),
      notes: _notes.text.trim(),
      returnWindowDays: window,
      warranty: warranty,
      returnLeadDays: _leadDays,
      orderNumber: orderNumber,
      quantity: quantity,
      priceCents: priceCents,
    );
    if (invalid case (final field, final failure)) {
      return _fail(field, failure.message);
    }

    final provider = context.read<PurchaseProvider>();
    final editing = widget.editing;
    final Result<void> result;
    Purchase? added;
    setState(() {
      _saving = true;
      _error = null;
      _errorField = null;
    });

    if (editing == null) {
      final created = Purchase.create(
        itemName: _name.text,
        store: _store.text,
        startDate: _startDate,
        returnWindowDays: window,
        warranty: warranty,
        notes: _notes.text.trim(),
        remindersEnabled: _remindersEnabled,
        returnLeadDays: _leadDays,
        receiptId: _joining?.receiptKey,
        orderNumber: orderNumber,
        quantity: quantity,
        priceCents: priceCents,
      );
      if (created case Success(:final value)) added = value;
      result = switch (created) {
        Success(:final value) => await provider.add(value),
        Failure(:final failure) => Failure(failure),
      };
    } else {
      result = await provider.save(
        editing.copyWith(
          itemName: _name.text.trim(),
          store: _store.text.trim(),
          startDate: _startDate,
          returnWindowDays: () => window,
          warranty: () => warranty,
          notes: _notes.text.trim(),
          remindersEnabled: _remindersEnabled,
          returnLeadDays: _leadDays,
          orderNumber: orderNumber,
          quantity: quantity,
          priceCents: () => priceCents,
        ),
      );
    }

    if (!mounted) return;
    switch (result) {
      case Success():
        final coordinator = context.read<NotificationCoordinator>();
        final messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).pop(added);
        if (_remindersEnabled) {
          await PurchaseSheet.confirmReminderDelivery(coordinator, messenger);
        }
      case Failure(:final failure):
        _fail(
          null,
          failure is ValidationFailure
              ? failure.message
              : 'Could not save. Please try again.',
        );
    }
  }

  /// A field's look. The length limit is still enforced, but its counter
  /// ("6/100") is hidden: under every box it was noise, and nobody comes
  /// near 100 characters for a store.
  InputDecoration _field(
    String label, {
    String? hint,
    String? helper,
    String? prefix,
    String? suffix,
    PurchaseField? field,
  }) =>
      InputDecoration(
        labelText: label,
        hintText: hint,
        helperText: helper,
        helperMaxLines: 2,
        // On the field, not only in the footer: the footer said "Price must
        // be an amount like 49.99" under a price box that looked fine.
        errorText: field == null ? null : _errorOn(field),
        errorMaxLines: 3,
        prefixText: prefix,
        suffixText: suffix,
        counterText: '',
        border: const OutlineInputBorder(),
      );

  /// Fills the store and its return window from a store picked in the list.
  void _pickStore(StoreSuggestion s) {
    _edited(PurchaseField.store);
    _edited(PurchaseField.returnWindow);
    setState(() {
      _store.text = s.store;
      _window.text = s.returnWindowDays.toString();
      _windowUnit = DurationUnit.day;
    });
    // On to the next thing to check, not the list again.
    _focus[PurchaseField.store]?.unfocus();
  }

  /// Sets a length field from a one-tap choice; null clears it.
  void _choose(
    PurchaseField field,
    TextEditingController controller,
    PolicyLength? value,
    void Function(DurationUnit) setUnit,
  ) {
    _edited(field);
    setState(() {
      controller.text = value?.amount.toString() ?? '';
      if (value != null) setUnit(value.unit);
    });
  }

  /// The last return day as the form stands, or null for none or invalid.
  CalendarDate? get _returnBy {
    final amount = int.tryParse(_window.text.trim());
    if (amount == null) return null;
    final days = returnWindowDaysFor(amount, _windowUnit, _startDate);
    if (days < PurchaseLimits.minReturnWindowDays ||
        days > PurchaseLimits.maxReturnWindowDays) {
      return null;
    }
    return _startDate.addDays(days);
  }

  /// When cover ends as the form stands, or null for none or invalid.
  CalendarDate? get _warrantyUntil {
    final amount = int.tryParse(_warranty.text.trim());
    if (amount == null) return null;
    final length = PolicyLength(amount, _warrantyUnit);
    return length.isValidWarranty ? length.after(_startDate) : null;
  }

  /// The order number and notes, folded away until wanted: most receipts
  /// are added without either. Open when editing an item that has them.
  late bool _moreOpen = (widget.editing?.orderNumber.isNotEmpty ?? false) ||
      (widget.editing?.notes.isNotEmpty ?? false);

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    // With the keyboard up on a short screen, the header and footer took
    // most of what was left: at 320x568 and 1.5x text, about one field
    // showed (UX review #8). Tighter while typing; full size otherwise.
    final compact = bottomInset > 0 && MediaQuery.sizeOf(context).height < 700;
    final pad = AppResponsive.pagePadding(context);
    final secondary =
        AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary);
    const gap = SizedBox(height: AppSpacing.md);
    final typed = _store.text.trim().toLowerCase();
    final known = typed.isEmpty
        ? null
        : storeSuggestions(context)
            .where((s) => s.store.toLowerCase() == typed)
            .firstOrNull;
    // An error on a folded field opens the fold, so the error is seen.
    final moreOpen = _moreOpen ||
        _errorField == PurchaseField.orderNumber ||
        _errorField == PurchaseField.notes;

    return DiscardGuard(
      changes: _textChanges,
      isDirty: () => _isDirty,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        // A Material surface rather than a decorated Container: the switch row
        // paints its ink on the nearest Material, which a coloured box above
        // it would hide.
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
              maxHeight: MediaQuery.of(context).size.height * 0.92,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    pad,
                    compact ? AppSpacing.xs : pad,
                    pad - 8,
                    0,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Semantics(
                              header: true,
                              child: Text(
                                _isEditing
                                    ? 'Edit item'
                                    : _joining != null
                                        ? 'Add to this receipt'
                                        : 'Add an item',
                                style: compact
                                    ? AppTextStyles.subtitle
                                    : AppTextStyles.heading3,
                              ),
                            ),
                            if (!compact && !_isEditing) ...[
                              const SizedBox(height: 2),
                              Text(
                                _joining != null
                                    ? 'Same store, date and windows as the '
                                        'receipt.'
                                    : 'Only the item and a date are needed.',
                                style: secondary,
                              ),
                            ],
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        // maybePop, so unsaved changes are asked about.
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(
                          Icons.close,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      pad,
                      compact ? AppSpacing.xs : AppSpacing.md,
                      pad,
                      pad,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        EntrySection(
                          dense: compact,
                          title: 'What you bought',
                          icon: Icons.shopping_bag_outlined,
                          children: [
                            TextField(
                              key: const Key('purchase-name'),
                              focusNode: _focus[PurchaseField.itemName],
                              controller: _name,
                              autofocus: !_isEditing,
                              textCapitalization: TextCapitalization.sentences,
                              textInputAction: TextInputAction.next,
                              maxLength: PurchaseLimits.maxItemName,
                              onChanged: (_) => _edited(PurchaseField.itemName),
                              decoration: _field(
                                'Item',
                                hint: 'e.g. Headphones',
                                field: PurchaseField.itemName,
                              ),
                            ),
                            gap,
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: TextField(
                                    key: const Key('purchase-quantity'),
                                    focusNode: _focus[PurchaseField.quantity],
                                    controller: _quantity,
                                    keyboardType: TextInputType.number,
                                    textInputAction: TextInputAction.next,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly,
                                      LengthLimitingTextInputFormatter(3),
                                    ],
                                    onChanged: (_) =>
                                        _edited(PurchaseField.quantity),
                                    decoration: _field(
                                      'Qty',
                                      field: PurchaseField.quantity,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  flex: 2,
                                  child: TextField(
                                    key: const Key('purchase-price'),
                                    focusNode: _focus[PurchaseField.price],
                                    controller: _price,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    textInputAction: TextInputAction.next,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.allow(
                                        RegExp(r'[0-9.,]'),
                                      ),
                                    ],
                                    onChanged: (_) =>
                                        _edited(PurchaseField.price),
                                    decoration: _field(
                                      'Price paid (optional)',
                                      hint: '49.99',
                                      prefix: r'$ ',
                                      field: PurchaseField.price,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        EntrySection(
                          dense: compact,
                          title: 'Where and when',
                          icon: Icons.storefront_outlined,
                          children: [
                            StoreField(
                              fieldKey: const Key('purchase-store'),
                              controller: _store,
                              focusNode: _focus[PurchaseField.store]!,
                              onPicked: _pickStore,
                              onChanged: (_) {
                                _edited(PurchaseField.store);
                                setState(() {});
                              },
                              decoration: _field(
                                'Store (optional)',
                                hint: 'Type or pick a store',
                                field: PurchaseField.store,
                              ).copyWith(
                                prefixIcon: const Icon(
                                  Icons.search_rounded,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                            if (known != null)
                              SourceNote(
                                known.yours
                                    ? 'Your policy for ${known.store}: '
                                        '${known.returnWindowDays}-day returns.'
                                    : 'Typically ${known.returnWindowDays}-day '
                                        'returns. ${known.caveat}. Check your '
                                        'receipt.',
                                icon: known.yours
                                    ? Icons.person_outline_rounded
                                    : null,
                                warning: !known.yours,
                              ),
                            gap,
                            PurchaseDateField(
                              pickKey: const Key('purchase-date'),
                              date: _startDate,
                              today: _today,
                              onChanged: (d) => setState(() => _startDate = d),
                              onPick: _pickDate,
                            ),
                          ],
                        ),
                        EntrySection(
                          dense: compact,
                          title: 'Return and warranty',
                          icon: Icons.verified_user_outlined,
                          children: [
                            Text('Return window', style: secondary),
                            const SizedBox(height: AppSpacing.sm),
                            LengthChoices(
                              options: LengthChoices.returnWindows,
                              amount: _window.text,
                              unit: _windowUnit,
                              onSelected: (v) => _choose(
                                PurchaseField.returnWindow,
                                _window,
                                v,
                                (u) => _windowUnit = u,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            LengthField(
                              fieldKey: const Key('purchase-window'),
                              unitKey: const Key('purchase-window-unit'),
                              focusNode: _focus[PurchaseField.returnWindow],
                              controller: _window,
                              unit: _windowUnit,
                              units: DurationUnit.returnUnits,
                              unitLabel: 'Return window unit',
                              onUnitChanged: (u) {
                                _edited(PurchaseField.returnWindow);
                                setState(() => _windowUnit = u);
                              },
                              onChanged: (_) {
                                _edited(PurchaseField.returnWindow);
                                setState(() {});
                              },
                              decoration: _field(
                                'Or type the window',
                                helper: returnWindowHint(
                                  _window.text,
                                  _startDate,
                                  unit: _windowUnit,
                                ),
                                field: PurchaseField.returnWindow,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            Text('Warranty', style: secondary),
                            const SizedBox(height: AppSpacing.sm),
                            LengthChoices(
                              options: LengthChoices.warranties,
                              amount: _warranty.text,
                              unit: _warrantyUnit,
                              onSelected: (v) => _choose(
                                PurchaseField.warranty,
                                _warranty,
                                v,
                                (u) => _warrantyUnit = u,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            LengthField(
                              fieldKey: const Key('purchase-warranty'),
                              unitKey: const Key('purchase-warranty-unit'),
                              focusNode: _focus[PurchaseField.warranty],
                              controller: _warranty,
                              unit: _warrantyUnit,
                              units: DurationUnit.warrantyUnits,
                              unitLabel: 'Warranty unit',
                              onUnitChanged: (u) {
                                _edited(PurchaseField.warranty);
                                setState(() => _warrantyUnit = u);
                              },
                              onChanged: (_) {
                                _edited(PurchaseField.warranty);
                                setState(() {});
                              },
                              decoration: _field(
                                'Or type the warranty',
                                helper: warrantyHint(
                                  _warranty.text,
                                  _startDate,
                                  unit: _warrantyUnit,
                                ),
                                field: PurchaseField.warranty,
                              ),
                            ),
                          ],
                        ),
                        EntrySection(
                          dense: compact,
                          title: 'Reminders',
                          icon: Icons.notifications_outlined,
                          children: [
                            SwitchListTile(
                              key: const Key('purchase-reminders'),
                              contentPadding: EdgeInsets.zero,
                              value: _remindersEnabled,
                              onChanged: (v) =>
                                  setState(() => _remindersEnabled = v),
                              title: Text(
                                'Remind me',
                                style: AppTextStyles.body,
                              ),
                              subtitle: Text(
                                'Before the last return day and before the '
                                'warranty ends, at 9 AM.',
                                style: secondary,
                              ),
                            ),
                            if (_remindersEnabled) ...[
                              const SizedBox(height: AppSpacing.xs),
                              Text('First return reminder', style: secondary),
                              const SizedBox(height: AppSpacing.sm),
                              ChoiceRow<int>(
                                options: [
                                  for (final days
                                      in {..._leadChoices, _leadDays}.toList()
                                        ..sort())
                                    Choice(
                                      AppStrings.leadDaysLabel(days),
                                      days,
                                    ),
                                ],
                                selected: (d) => d == _leadDays,
                                onSelected: (d) =>
                                    setState(() => _leadDays = d),
                              ),
                            ],
                          ],
                        ),
                        _MoreDetails(
                          open: moreOpen,
                          summary: [
                            if (_orderNumber.text.trim().isNotEmpty)
                              'Order ${_orderNumber.text.trim()}',
                            if (_notes.text.trim().isNotEmpty) 'Notes',
                          ].join(' · '),
                          onToggle: () => setState(() => _moreOpen = !moreOpen),
                          children: [
                            TextField(
                              key: const Key('purchase-order'),
                              focusNode: _focus[PurchaseField.orderNumber],
                              controller: _orderNumber,
                              textInputAction: TextInputAction.next,
                              maxLength: PurchaseLimits.maxOrderNumber,
                              onChanged: (_) =>
                                  _edited(PurchaseField.orderNumber),
                              decoration: _field(
                                'Order or receipt number (optional)',
                                field: PurchaseField.orderNumber,
                              ),
                            ),
                            gap,
                            TextField(
                              key: const Key('purchase-notes'),
                              focusNode: _focus[PurchaseField.notes],
                              controller: _notes,
                              maxLines: 3,
                              minLines: 1,
                              maxLength: PurchaseLimits.maxNotes,
                              onChanged: (_) => _edited(PurchaseField.notes),
                              decoration: _field(
                                'Notes (optional)',
                                hint: 'Size, colour, where the receipt is',
                                field: PurchaseField.notes,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                // The action stays in view: a one-word fix should not need a
                // scroll to the bottom of the form to save.
                DecoratedBox(
                  decoration: const BoxDecoration(
                    color: AppColors.background,
                    border:
                        Border(top: BorderSide(color: AppColors.glassBorder)),
                  ),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      pad,
                      compact ? AppSpacing.xs : AppSpacing.sm + 4,
                      pad,
                      compact ? AppSpacing.xs : AppSpacing.sm + 4,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // What saving sets up, beside the button that does
                        // it. Hidden while typing on a short screen, where
                        // every line is needed for the field in use.
                        if (!compact) ...[
                          DeadlineSummary(
                            returnBy: _returnBy,
                            warrantyUntil: _warrantyUntil,
                            reminders: _remindersEnabled,
                          ),
                          const SizedBox(height: AppSpacing.sm + 2),
                        ],
                        // Field errors show on their field; this is for the
                        // rest, such as a save that failed.
                        if (_error != null &&
                            !_focus.containsKey(_errorField)) ...[
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              _error!,
                              key: const Key('purchase-error'),
                              style: AppTextStyles.bodySmall
                                  .copyWith(color: Colors.orangeAccent),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                        ],
                        Semantics(
                          button: true,
                          label: _saving
                              ? 'Saving'
                              : _isEditing
                                  ? 'Save changes'
                                  : 'Add item',
                          excludeSemantics: true,
                          // The child's own tap action is excluded with its
                          // semantics, so the wrapper carries it, or a
                          // screen reader could not activate it.
                          onTap: _saving ? null : _save,
                          child: NeoButton(
                            key: const Key('purchase-save'),
                            onPressed: _saving ? null : _save,
                            // A spinner while saving, so a slow write does
                            // not look like a tap that did nothing.
                            child: _saving
                                ? const SizedBox.square(
                                    key: Key('purchase-saving'),
                                    dimension: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: Colors.white,
                                    ),
                                  )
                                : Text(
                                    _isEditing ? 'Save changes' : 'Add item',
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
      ),
    );
  }
}

/// The optional details, folded behind one row that says what is inside.
class _MoreDetails extends StatelessWidget {
  const _MoreDetails({
    required this.open,
    required this.summary,
    required this.onToggle,
    required this.children,
  });

  final bool open;

  /// What is filled in, shown while folded ("Order 112-4 · Notes").
  final String summary;
  final VoidCallback onToggle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.glassBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              button: true,
              expanded: open,
              child: InkWell(
                key: const Key('purchase-more'),
                onTap: onToggle,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.md - 2,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.notes_rounded,
                        size: 18,
                        color: AppColors.accentText,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ORDER NUMBER AND NOTES',
                              style: AppTextStyles.label,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              summary.isEmpty ? 'Optional' : summary,
                              style: AppTextStyles.bodySmall
                                  .copyWith(color: AppColors.textSecondary),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        open
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                        color: AppColors.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (open)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.md,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A typed price in cents: blank is "not recorded"; `49.99`, `49,99`,
/// `1,299.99` and `$49` all read, and anything else is reported rather than
/// dropped. A comma is a decimal point only when there is no point.
int? parsePriceCents(String raw) {
  var text = raw.trim().replaceAll(r'$', '');
  text =
      text.contains('.') ? text.replaceAll(',', '') : text.replaceAll(',', '.');
  if (text.isEmpty) return null;
  final m = RegExp(r'^(\d{1,7})(?:\.(\d{1,2}))?$').firstMatch(text);
  if (m == null) {
    throw const FormatException('Price must be an amount like 49.99.');
  }
  final cents = (m.group(2) ?? '0').padRight(2, '0');
  return int.parse(m.group(1)!) * 100 + int.parse(cents);
}

/// The return window, in days, that [amount] [unit]s from [start] reaches:
/// weeks are seven days, and a month is counted on the calendar, so "1
/// month" from December 1st is 31 days. A purchase stores days, so the
/// deadline is exactly what was typed.
int returnWindowDaysFor(int amount, DurationUnit unit, CalendarDate start) =>
    start.daysUntil(PolicyLength(amount, unit).after(start));

/// The helper line under the return-window field, recomputed as the user
/// types so a custom window is checked against a real date before it is
/// saved.
///
/// Says the consequence rather than restating the number: "Last day to
/// return: Fri, Jan 1, 2027" is what someone actually needs to compare with
/// their receipt.
String returnWindowHint(
  String raw,
  CalendarDate start, {
  DurationUnit unit = DurationUnit.day,
}) {
  final text = raw.trim();
  if (text.isEmpty) {
    return 'Leave blank if it cannot be returned. Check your receipt.';
  }
  final amount = int.tryParse(text);
  final days = amount == null ? null : returnWindowDaysFor(amount, unit, start);
  if (days == null ||
      days < PurchaseLimits.minReturnWindowDays ||
      days > PurchaseLimits.maxReturnWindowDays) {
    return 'Enter ${PurchaseLimits.minReturnWindowDays} to '
        '${PurchaseLimits.maxReturnWindowDays} days (12 months) from the '
        'purchase date.';
  }
  final last = start.addDays(days);
  final label = DateFormat.yMMMEd().format(
    DateTime(last.year, last.month, last.day),
  );
  return 'Last day to return: $label. Check your receipt.';
}

/// The helper line under the warranty field: when cover ends, so the length
/// is checked against a real date, as the return window is.
String warrantyHint(
  String raw,
  CalendarDate start, {
  DurationUnit unit = DurationUnit.month,
}) {
  final text = raw.trim();
  if (text.isEmpty) return 'Leave blank if there is none.';
  final amount = int.tryParse(text);
  final length = amount == null ? null : PolicyLength(amount, unit);
  if (length == null || !length.isValidWarranty) {
    return 'Enter 1 day to 20 years.';
  }
  final end = length.after(start);
  final label = DateFormat.yMMMEd().format(
    DateTime(end.year, end.month, end.day),
  );
  return 'Covered until $label.';
}
