import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'package:chronosky/core/result.dart';
import 'package:chronosky/features/notifications/services/notification_coordinator.dart';
import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/features/purchases/data/purchase_model.dart';
import 'package:chronosky/features/purchases/data/store_presets.dart';
import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/features/purchases/state/purchase_provider.dart';
import 'package:chronosky/features/purchases/state/store_policy_provider.dart';
import 'package:chronosky/design_system/strings.dart';
import 'package:chronosky/design_system/neo_button.dart';
import 'package:chronosky/design_system/discard_guard.dart';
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

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    // With the keyboard up on a short screen, the header and footer took
    // most of what was left: at 320x568 and 1.5x text, about one field
    // showed (UX review #8). Tighter while typing; full size otherwise.
    final compact = bottomInset > 0 && MediaQuery.sizeOf(context).height < 700;
    final dateLabel = DateFormat.yMMMEd().format(
      DateTime(_startDate.year, _startDate.month, _startDate.day),
    );
    final pad = AppResponsive.pagePadding(context);
    final secondary =
        AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary);
    const gap = SizedBox(height: AppSpacing.md);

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
              maxHeight: MediaQuery.of(context).size.height * 0.9,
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
                    children: [
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            _isEditing
                                ? 'Edit item'
                                : _joining != null
                                    ? 'Add to this receipt'
                                    : 'New receipt',
                            style: compact
                                ? AppTextStyles.subtitle
                                : AppTextStyles.heading3,
                          ),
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
                    padding: EdgeInsets.fromLTRB(pad, AppSpacing.sm, pad, pad),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const _SectionLabel('What you bought'),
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
                                onChanged: (_) => _edited(PurchaseField.price),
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
                        const _SectionLabel('Where and when'),
                        TextField(
                          key: const Key('purchase-store'),
                          focusNode: _focus[PurchaseField.store],
                          controller: _store,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
                          maxLength: PurchaseLimits.maxStore,
                          onChanged: (_) => _edited(PurchaseField.store),
                          decoration: _field(
                            'Store (optional)',
                            field: PurchaseField.store,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _StorePresets(
                          onPicked: (preset) {
                            _edited(PurchaseField.store);
                            _edited(PurchaseField.returnWindow);
                            setState(() {
                              _store.text = preset.store;
                              _window.text = preset.returnWindowDays.toString();
                              _windowUnit = DurationUnit.day;
                            });
                          },
                        ),
                        gap,
                        Semantics(
                          button: true,
                          label:
                              'Purchase or delivery date, $dateLabel. Change date.',
                          excludeSemantics: true,
                          // The child's own tap action is excluded with its semantics, so
                          // the wrapper carries it, or a screen reader could not activate it.
                          onTap: _pickDate,
                          child: OutlinedButton.icon(
                            key: const Key('purchase-date'),
                            onPressed: _pickDate,
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(52),
                              alignment: Alignment.centerLeft,
                              shape: RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(AppRadius.sm),
                              ),
                            ),
                            icon: const Icon(Icons.event_outlined),
                            label: Text(
                              'Bought or delivered: $dateLabel',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        const _SectionLabel('Return and warranty'),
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
                            'Return window',
                            helper: returnWindowHint(
                              _window.text,
                              _startDate,
                              unit: _windowUnit,
                            ),
                            field: PurchaseField.returnWindow,
                          ),
                        ),
                        gap,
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
                            'Warranty (optional)',
                            helper: warrantyHint(
                              _warranty.text,
                              _startDate,
                              unit: _warrantyUnit,
                            ),
                            field: PurchaseField.warranty,
                          ),
                        ),
                        const _SectionLabel('Reminders'),
                        SwitchListTile(
                          key: const Key('purchase-reminders'),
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
                        if (_remindersEnabled) ...[
                          Text('First return reminder', style: secondary),
                          const SizedBox(height: AppSpacing.xs),
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.xs,
                            children: [
                              for (final days
                                  in {..._leadChoices, _leadDays}.toList()
                                    ..sort())
                                ChoiceChip(
                                  label: Text(AppStrings.leadDaysLabel(days)),
                                  selected: _leadDays == days,
                                  onSelected: (_) =>
                                      setState(() => _leadDays = days),
                                ),
                            ],
                          ),
                        ],
                        const _SectionLabel('More details'),
                        TextField(
                          key: const Key('purchase-order'),
                          focusNode: _focus[PurchaseField.orderNumber],
                          controller: _orderNumber,
                          textInputAction: TextInputAction.next,
                          maxLength: PurchaseLimits.maxOrderNumber,
                          onChanged: (_) => _edited(PurchaseField.orderNumber),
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
                          // The child's own tap action is excluded with its semantics, so
                          // the wrapper carries it, or a screen reader could not activate it.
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

/// A small heading over a group of fields, so the form reads as four short
/// steps rather than one wall of boxes.
class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        top: AppSpacing.lg,
        bottom: AppSpacing.sm + 4,
      ),
      child: Semantics(
        header: true,
        child: Text(
          text.toUpperCase(),
          style: AppTextStyles.label,
        ),
      ),
    );
  }
}

/// Typical store windows, offered as one-tap starting values.
///
/// Labelled as typical and paired with each store's main exception, because
/// a preset trusted over the receipt is the failure this feature exists to
/// prevent. Tapping fills the store and the window; both stay editable.
class _StorePresets extends StatelessWidget {
  const _StorePresets({required this.onPicked});

  final ValueChanged<StorePreset> onPicked;

  /// The chips to offer: the user's own store policies first, labelled as
  /// theirs, then the typical ones they have not replaced.
  static List<(StorePreset, bool)> _choices(BuildContext context) {
    final book = context.watch<StorePolicyProvider>().book;
    final yours = [
      for (final p in book.confirmed)
        if (p.seller.isEmpty && p.returnWindowDays != null)
          StorePreset(
            store: p.store,
            returnWindowDays: p.returnWindowDays!,
            caveat: 'Your policy for ${p.store}',
          ),
    ];
    bool replaced(StorePreset preset) => yours.any(
          (y) => y.store.toLowerCase() == preset.store.toLowerCase(),
        );
    return [
      for (final y in yours) (y, true),
      for (final preset in usStorePresets)
        if (!replaced(preset)) (preset, false),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final choices = _choices(context);
    final anyYours = choices.any((c) => c.$2);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          anyYours
              ? 'Your stores, then typical windows — check your receipt'
              : 'Typical windows — check your receipt',
          style:
              AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.xs),
        // One scrolling row, not a wall: eight stores in a wrap took four
        // rows and pushed the date and the window off the screen.
        SizedBox(
          height: AppResponsive.scaled(context, 48),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: choices.length,
            separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
            itemBuilder: (context, i) {
              final (preset, yours) = choices[i];
              final label = AppStrings.storePresetLabel(
                store: preset.store,
                days: preset.returnWindowDays,
              );
              return Center(
                child: Tooltip(
                  message: preset.caveat,
                  child: ActionChip(
                    avatar: yours
                        ? const Icon(Icons.person_outline_rounded, size: 18)
                        : null,
                    label: Text(yours ? '$label (yours)' : label),
                    onPressed: () => onPicked(preset),
                  ),
                ),
              );
            },
          ),
        ),
      ],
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
