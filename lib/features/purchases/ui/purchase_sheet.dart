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
import 'package:chronosky/design_system/strings.dart';
import 'package:chronosky/design_system/neo_button.dart';

/// Adds a purchase, or edits one.
///
/// Built for the moment at the counter: only the item, the date and one of
/// the two windows are needed, and the date starts at today. Everything else
/// is optional and can be filled in later.
class PurchaseSheet extends StatefulWidget {
  const PurchaseSheet({super.key, this.editing, this.today});

  /// The purchase being edited, or null to add a new one.
  final Purchase? editing;

  /// Overrides today's date; for tests.
  final CalendarDate? today;

  /// Opens the sheet. Completes once it is closed.
  static Future<void> show(BuildContext context, {Purchase? editing}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PurchaseSheet(editing: editing),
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
  late CalendarDate _startDate;
  late bool _remindersEnabled;
  late int _leadDays;
  String? _error;
  bool _saving = false;

  bool get _isEditing => widget.editing != null;
  CalendarDate get _today => widget.today ?? CalendarDate.today();

  @override
  void initState() {
    super.initState();
    final p = widget.editing;
    _name = TextEditingController(text: p?.itemName ?? '');
    _store = TextEditingController(text: p?.store ?? '');
    // A new purchase starts with a 30-day window: the most common policy, and
    // a prompt to check rather than a blank the user has to think about.
    _window = TextEditingController(
      text: p == null ? '30' : (p.returnWindowDays?.toString() ?? ''),
    );
    _warranty = TextEditingController(
      text: p?.warrantyMonths?.toString() ?? '',
    );
    _notes = TextEditingController(text: p?.notes ?? '');
    _startDate = p?.startDate ?? _today;
    _remindersEnabled = p?.remindersEnabled ?? true;
    _leadDays = p?.returnLeadDays ?? PurchaseLimits.defaultLeadDays;
  }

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
    super.dispose();
  }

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

  Future<void> _save() async {
    if (_saving) return;
    final int? window;
    final int? warranty;
    try {
      window = _parseOptional(_window.text, 'Return window');
      warranty = _parseOptional(_warranty.text, 'Warranty');
    } on FormatException catch (e) {
      setState(() => _error = e.message);
      return;
    }

    final provider = context.read<PurchaseProvider>();
    final editing = widget.editing;
    final Result<void> result;
    setState(() {
      _saving = true;
      _error = null;
    });

    if (editing == null) {
      final created = Purchase.create(
        itemName: _name.text,
        store: _store.text,
        startDate: _startDate,
        returnWindowDays: window,
        warrantyMonths: warranty,
        notes: _notes.text.trim(),
        remindersEnabled: _remindersEnabled,
        returnLeadDays: _leadDays,
      );
      result = switch (created) {
        Success(:final value) => await provider.add(value),
        Failure(:final failure) => Failure(failure),
      };
    } else {
      final invalid = validatePurchaseFields(
        itemName: _name.text,
        store: _store.text.trim(),
        notes: _notes.text.trim(),
        returnWindowDays: window,
        warrantyMonths: warranty,
        returnLeadDays: _leadDays,
      );
      result = invalid != null
          ? Failure(invalid)
          : await provider.save(
              editing.copyWith(
                itemName: _name.text.trim(),
                store: _store.text.trim(),
                startDate: _startDate,
                returnWindowDays: () => window,
                warrantyMonths: () => warranty,
                notes: _notes.text.trim(),
                remindersEnabled: _remindersEnabled,
                returnLeadDays: _leadDays,
              ),
            );
    }

    if (!mounted) return;
    switch (result) {
      case Success():
        final coordinator = context.read<NotificationCoordinator>();
        final messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).pop();
        if (_remindersEnabled) {
          await PurchaseSheet.confirmReminderDelivery(coordinator, messenger);
        }
      case Failure(:final failure):
        setState(() {
          _saving = false;
          _error = failure is ValidationFailure
              ? failure.message
              : 'Could not save. Please try again.';
        });
    }
  }

  InputDecoration _field(String label, {String? hint, String? helper}) =>
      InputDecoration(
        labelText: label,
        hintText: hint,
        helperText: helper,
        helperMaxLines: 2,
        border: const OutlineInputBorder(),
      );

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final dateLabel = DateFormat.yMMMEd().format(
      DateTime(_startDate.year, _startDate.month, _startDate.day),
    );

    return Padding(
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
                        _isEditing ? 'Edit purchase' : 'New purchase',
                        style: AppTextStyles.heading3,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close, color: Colors.white54),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  key: const Key('purchase-name'),
                  controller: _name,
                  autofocus: !_isEditing,
                  textCapitalization: TextCapitalization.sentences,
                  maxLength: PurchaseLimits.maxItemName,
                  decoration: _field('Item', hint: 'e.g. Headphones'),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  key: const Key('purchase-store'),
                  controller: _store,
                  textCapitalization: TextCapitalization.words,
                  maxLength: PurchaseLimits.maxStore,
                  decoration: _field('Store (optional)'),
                ),
                _StorePresets(
                  onPicked: (preset) => setState(() {
                    _store.text = preset.store;
                    _window.text = preset.returnWindowDays.toString();
                  }),
                ),
                const SizedBox(height: AppSpacing.md),
                Semantics(
                  button: true,
                  label: 'Purchase or delivery date, $dateLabel. Change date.',
                  excludeSemantics: true,
                  child: OutlinedButton.icon(
                    key: const Key('purchase-date'),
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
                const SizedBox(height: AppSpacing.md),
                TextField(
                  key: const Key('purchase-window'),
                  controller: _window,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) => setState(() {}),
                  decoration: _field(
                    'Return window (days)',
                    helper: returnWindowHint(_window.text, _startDate),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  key: const Key('purchase-warranty'),
                  controller: _warranty,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: _field('Warranty (months, optional)'),
                ),
                const SizedBox(height: AppSpacing.sm),
                SwitchListTile(
                  key: const Key('purchase-reminders'),
                  contentPadding: EdgeInsets.zero,
                  value: _remindersEnabled,
                  onChanged: (v) => setState(() => _remindersEnabled = v),
                  title: Text('Remind me', style: AppTextStyles.body),
                  subtitle: Text(
                    'Before the last return day and before the warranty ends, '
                    'at 9 AM.',
                    style: AppTextStyles.bodySmall
                        .copyWith(color: AppColors.textSecondary),
                  ),
                ),
                if (_remindersEnabled) ...[
                  Text(
                    'First return reminder',
                    style: AppTextStyles.bodySmall
                        .copyWith(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    children: [
                      for (final days
                          in {..._leadChoices, _leadDays}.toList()..sort())
                        ChoiceChip(
                          label: Text(AppStrings.leadDaysLabel(days)),
                          selected: _leadDays == days,
                          onSelected: (_) => setState(() => _leadDays = days),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                TextField(
                  key: const Key('purchase-notes'),
                  controller: _notes,
                  maxLines: 3,
                  minLines: 1,
                  maxLength: PurchaseLimits.maxNotes,
                  decoration: _field(
                    'Notes (optional)',
                    hint: 'Order number, size, where the receipt is',
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      _error!,
                      style: AppTextStyles.bodySmall
                          .copyWith(color: Colors.orangeAccent),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                Semantics(
                  button: true,
                  label: _isEditing ? 'Save changes' : 'Add purchase',
                  excludeSemantics: true,
                  child: NeoButton(
                    key: const Key('purchase-save'),
                    onPressed: _saving ? null : _save,
                    child: Text(
                      _isEditing ? 'Save changes' : 'Add purchase',
                      style: AppTextStyles.button,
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

/// Typical store windows, offered as one-tap starting values.
///
/// Labelled as typical and paired with each store's main exception, because
/// a preset trusted over the receipt is the failure this feature exists to
/// prevent. Tapping fills the store and the window; both stay editable.
class _StorePresets extends StatelessWidget {
  const _StorePresets({required this.onPicked});

  final ValueChanged<StorePreset> onPicked;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Typical windows — check your receipt',
          style:
              AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            for (final preset in usStorePresets)
              Tooltip(
                message: preset.caveat,
                child: ActionChip(
                  label: Text(
                    AppStrings.storePresetLabel(
                      store: preset.store,
                      days: preset.returnWindowDays,
                    ),
                  ),
                  onPressed: () => onPicked(preset),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// The helper line under the return-window field, recomputed as the user
/// types so a custom number of days is checked against a real date before
/// it is saved.
///
/// Says the consequence rather than restating the number: "Last day to
/// return: Fri, Jan 1, 2027" is what someone actually needs to compare with
/// their receipt.
String returnWindowHint(String raw, CalendarDate start) {
  final text = raw.trim();
  if (text.isEmpty) {
    return 'Leave blank if it cannot be returned. Check your receipt.';
  }
  final days = int.tryParse(text);
  if (days == null ||
      days < PurchaseLimits.minReturnWindowDays ||
      days > PurchaseLimits.maxReturnWindowDays) {
    return 'Enter ${PurchaseLimits.minReturnWindowDays} to '
        '${PurchaseLimits.maxReturnWindowDays} days from the purchase date.';
  }
  final last = start.addDays(days);
  final label = DateFormat.yMMMEd().format(
    DateTime(last.year, last.month, last.day),
  );
  return 'Last day to return: $label. Check your receipt.';
}
