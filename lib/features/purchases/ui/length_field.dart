import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/features/purchases/data/policy_length.dart';

/// A number and the unit it is in: "90 days", "2 years".
///
/// One box with the unit picker at its end rather than two fields, so the
/// pair reads as one value and keeps one label, one helper and one error.
/// The unit is announced with the field's label ("Warranty unit, years"), so
/// a screen reader does not hear an unlabelled menu.
class LengthField extends StatelessWidget {
  const LengthField({
    super.key,
    required this.controller,
    required this.unit,
    required this.units,
    required this.onUnitChanged,
    required this.decoration,
    required this.unitLabel,
    this.focusNode,
    this.onChanged,
    this.fieldKey,
    this.unitKey,
  });

  final TextEditingController controller;
  final DurationUnit unit;

  /// The units offered, in order.
  final List<DurationUnit> units;
  final ValueChanged<DurationUnit> onUnitChanged;

  /// The field's look; its suffix is replaced by the unit picker.
  final InputDecoration decoration;

  /// What the unit picker is called to a screen reader, e.g. "Warranty unit".
  final String unitLabel;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;

  /// On the text field itself, so a test can read it as a [TextField].
  final Key? fieldKey;
  final Key? unitKey;

  @override
  Widget build(BuildContext context) {
    final amount = int.tryParse(controller.text.trim()) ?? 2;
    return TextField(
      key: fieldKey,
      controller: controller,
      focusNode: focusNode,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.next,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(4),
      ],
      onChanged: onChanged,
      decoration: decoration.copyWith(
        suffixText: null,
        // Merged, not excluded: the dropdown's own node carries the tap that
        // opens it, and this adds what it is for ("Warranty unit"). An
        // excluding wrapper announced the button but could not open it.
        suffixIcon: MergeSemantics(
          child: Semantics(
            label: unitLabel,
            child: Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<DurationUnit>(
                  key: unitKey,
                  value: unit,
                  // Centred on the number it qualifies, not on the label line.
                  alignment: AlignmentDirectional.centerEnd,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  dropdownColor: AppColors.surface,
                  style: AppTextStyles.body
                      .copyWith(color: AppColors.textSecondary),
                  // The menu lists units ("days", "months"); the button reads
                  // with the amount ("1 day", "2 days").
                  items: [
                    for (final u in units)
                      DropdownMenuItem(value: u, child: Text(u.noun(2))),
                  ],
                  selectedItemBuilder: (_) => [
                    for (final u in units)
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: Text(u.noun(amount)),
                      ),
                  ],
                  onChanged: (u) {
                    if (u != null && u != unit) onUnitChanged(u);
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
