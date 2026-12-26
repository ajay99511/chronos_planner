import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:chronosky/core/result.dart';
import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/design_system/discard_guard.dart';
import 'package:chronosky/design_system/neo_button.dart';
import 'package:chronosky/features/purchases/data/policy_length.dart';
import 'package:chronosky/features/purchases/data/store_policy.dart';
import 'package:chronosky/features/purchases/state/store_policy_provider.dart';
import 'package:chronosky/features/purchases/ui/length_field.dart';

/// Sets the return window and warranty the user wants for a store, or for
/// one seller at a store. Either may be left blank; at least one is needed.
///
/// A policy has no start date, so its window is entered in days or weeks,
/// which are the same length from any date. A month is not.
class StorePolicySheet extends StatefulWidget {
  const StorePolicySheet({
    super.key,
    required this.store,
    this.seller = '',
    this.current,
    this.typicalWindowDays,
  });

  final String store;
  final String seller;

  /// The policy being edited, if the user already set one.
  final StorePolicy? current;

  /// The store's typical window, to start from when there is no policy.
  final int? typicalWindowDays;

  static Future<void> show(
    BuildContext context, {
    required String store,
    String seller = '',
    StorePolicy? current,
    int? typicalWindowDays,
  }) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        // No drag-to-close: it cannot ask before discarding (ADR 0022).
        enableDrag: false,
        backgroundColor: Colors.transparent,
        builder: (_) => StorePolicySheet(
          store: store,
          seller: seller,
          current: current,
          typicalWindowDays: typicalWindowDays,
        ),
      );

  @override
  State<StorePolicySheet> createState() => _StorePolicySheetState();
}

class _StorePolicySheetState extends State<StorePolicySheet> {
  late final TextEditingController _window;
  late final TextEditingController _warranty;
  late DurationUnit _windowUnit;
  late DurationUnit _warrantyUnit;
  late final Object _opened;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final days = widget.current?.returnWindowDays ?? widget.typicalWindowDays;
    final weeks = days != null && days % 7 == 0 && days >= 14;
    _window = TextEditingController(
      text: days == null ? '' : '${weeks ? days ~/ 7 : days}',
    );
    _windowUnit = weeks ? DurationUnit.week : DurationUnit.day;
    final warranty = widget.current?.warranty;
    _warranty = TextEditingController(text: warranty?.amount.toString() ?? '');
    _warrantyUnit = warranty?.unit ?? DurationUnit.year;
    _opened = _snapshot();
  }

  Object _snapshot() =>
      (_window.text, _windowUnit, _warranty.text, _warrantyUnit);

  @override
  void dispose() {
    _window.dispose();
    _warranty.dispose();
    super.dispose();
  }

  String get _title => widget.seller.isEmpty
      ? 'Policy for ${widget.store}'
      : 'Policy for ${widget.seller} at ${widget.store}';

  int? _windowDays() {
    final amount = int.tryParse(_window.text.trim());
    if (amount == null) return null;
    return _windowUnit == DurationUnit.week ? amount * 7 : amount;
  }

  PolicyLength? _warrantyLength() {
    final amount = int.tryParse(_warranty.text.trim());
    return amount == null ? null : PolicyLength(amount, _warrantyUnit);
  }

  /// Forgets the policy, so the store's typical one (or, for a seller, the
  /// store's own) applies again.
  Future<void> _reset() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final result = await context
        .read<StorePolicyProvider>()
        .remove(widget.store, seller: widget.seller);
    if (!mounted) return;
    switch (result) {
      case Success():
        Navigator.of(context).pop();
      case Failure():
        setState(() {
          _saving = false;
          _error = 'Could not reset the policy. Please try again.';
        });
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    final policy = StorePolicy(
      store: widget.store,
      seller: widget.seller,
      returnWindowDays: _windowDays(),
      warranty: _warrantyLength(),
    );
    setState(() {
      _saving = true;
      _error = null;
    });
    final result = await context.read<StorePolicyProvider>().save(policy);
    if (!mounted) return;
    switch (result) {
      case Success():
        Navigator.of(context).pop();
      case Failure(:final failure):
        setState(() {
          _saving = false;
          _error = failure is ValidationFailure
              ? failure.message
              : 'Could not save the policy. Please try again.';
        });
    }
  }

  InputDecoration _field(String label, String helper) => InputDecoration(
        labelText: label,
        helperText: helper,
        helperMaxLines: 3,
        border: const OutlineInputBorder(),
      );

  @override
  Widget build(BuildContext context) {
    final pad = AppResponsive.pagePadding(context);
    return DiscardGuard(
      changes: Listenable.merge([_window, _warranty]),
      isDirty: () => _snapshot() != _opened,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Material(
          color: AppColors.background,
          clipBehavior: Clip.antiAlias,
          shape: const RoundedRectangleBorder(
            borderRadius:
                BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
            side: BorderSide(color: Colors.white10),
          ),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(pad, pad, pad, pad),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(_title, style: AppTextStyles.heading3),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(
                        Icons.close,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                Text(
                  'New receipts from here start with these. A date printed '
                  'on a receipt still comes first.',
                  style: AppTextStyles.bodySmall
                      .copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: AppSpacing.md),
                LengthField(
                  fieldKey: const Key('policy-window'),
                  unitKey: const Key('policy-window-unit'),
                  controller: _window,
                  unit: _windowUnit,
                  units: const [DurationUnit.day, DurationUnit.week],
                  unitLabel: 'Return window unit',
                  onUnitChanged: (u) => setState(() => _windowUnit = u),
                  onChanged: (_) => setState(() {}),
                  decoration: _field(
                    'Return window',
                    'Leave blank if items from here cannot be returned.',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                LengthField(
                  fieldKey: const Key('policy-warranty'),
                  unitKey: const Key('policy-warranty-unit'),
                  controller: _warranty,
                  unit: _warrantyUnit,
                  units: DurationUnit.warrantyUnits,
                  unitLabel: 'Warranty unit',
                  onUnitChanged: (u) => setState(() => _warrantyUnit = u),
                  onChanged: (_) => setState(() {}),
                  decoration: _field(
                    'Warranty (optional)',
                    'Only if everything from here has the same warranty.',
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      _error!,
                      key: const Key('policy-error'),
                      style: AppTextStyles.bodySmall
                          .copyWith(color: Colors.orangeAccent),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                Semantics(
                  button: true,
                  label: 'Save policy',
                  excludeSemantics: true,
                  // The child's own tap action is excluded with its semantics, so
                  // the wrapper carries it, or a screen reader could not activate it.
                  onTap: _saving ? null : _save,
                  child: NeoButton(
                    key: const Key('policy-save'),
                    onPressed: _saving ? null : _save,
                    child: Text('Save policy', style: AppTextStyles.button),
                  ),
                ),
                if (widget.current != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  TextButton(
                    key: const Key('policy-reset'),
                    onPressed: _saving ? null : _reset,
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.textSecondary,
                      minimumSize: const Size.fromHeight(48),
                    ),
                    child: Text(
                      widget.seller.isEmpty
                          ? 'Use the typical policy instead'
                          : "Use ${widget.store}'s policy instead",
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
