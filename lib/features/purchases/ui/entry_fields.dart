import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/features/purchases/data/policy_length.dart';
import 'package:chronosky/features/purchases/data/store_presets.dart';
import 'package:chronosky/features/purchases/state/store_policy_provider.dart';

/// A selected choice chip: indigo with white text (6.3:1), a tick and a
/// border. The theme's purple measured 3.96:1 with white text, under the
/// WCAG AA 4.5:1 for text.
ChoiceChip entryChip({
  Key? key,
  required String label,
  required bool selected,
  required ValueChanged<bool> onSelected,
  Widget? avatar,
  String? tooltip,
}) =>
    ChoiceChip(
      key: key,
      label: Text(label),
      avatar: selected ? null : avatar,
      selected: selected,
      showCheckmark: true,
      tooltip: tooltip,
      onSelected: onSelected,
      selectedColor: AppColors.neonBlue,
      checkmarkColor: Colors.white,
      labelStyle: AppTextStyles.body.copyWith(
        color: selected ? Colors.white : AppColors.textPrimary,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
      ),
      side: BorderSide(
        color: selected ? AppColors.neonBlue : AppColors.surfaceLight,
      ),
    );

// The pieces both ways in to Receipts are built from (the item sheet and the
// receipt review), so a date, a window or a store is chosen the same way in
// both. Each common value is one tap; an exact value is still typed.

/// A group of related fields on a card, under a short heading, so a long
/// form reads as a few steps rather than one wall of boxes.
class EntrySection extends StatelessWidget {
  const EntrySection({
    super.key,
    required this.title,
    required this.icon,
    required this.children,
    this.trailing,
    this.dense = false,
  });

  final String title;

  /// Tighter, for a short screen with the keyboard up, where every line is
  /// needed for the field being typed in.
  final bool dense;
  final IconData icon;
  final List<Widget> children;

  /// Beside the heading, e.g. an item count.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    // A Material, not a coloured box: switches and list rows paint their
    // ink on the nearest Material, which a coloured box would hide.
    return Padding(
      padding: EdgeInsets.only(bottom: dense ? AppSpacing.sm : AppSpacing.md),
      child: Material(
        color: AppColors.surface.withValues(alpha: 0.55),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: const BorderSide(color: AppColors.glassBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.md,
            dense ? AppSpacing.sm : AppSpacing.md - 2,
            AppSpacing.md,
            dense ? AppSpacing.sm : AppSpacing.md,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(icon, size: 18, color: AppColors.accentText),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        title.toUpperCase(),
                        style: AppTextStyles.label,
                      ),
                    ),
                  ),
                  // Shares the row rather than pushing past its edge: at
                  // 320 pt and 1.5x text, "3 of 3 chosen" overflowed.
                  if (trailing != null) ...[
                    const SizedBox(width: AppSpacing.sm),
                    Flexible(
                      child: DefaultTextStyle.merge(
                        textAlign: TextAlign.end,
                        child: trailing!,
                      ),
                    ),
                  ],
                ],
              ),
              SizedBox(height: dense ? AppSpacing.sm : AppSpacing.sm + 4),
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}

/// A row of mutually exclusive one-tap choices.
///
/// Chips, not a dropdown: every option is visible at once and one tap
/// chooses it. The chosen chip has a tick as well as its colour, so the
/// choice never depends on colour alone, and a screen reader announces it
/// as selected.
class ChoiceRow<T> extends StatelessWidget {
  const ChoiceRow({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final List<Choice<T>> options;

  /// Whether [value] is the current choice.
  final bool Function(T value) selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        for (final option in options)
          entryChip(
            key: option.key,
            label: option.label,
            avatar: option.icon == null ? null : Icon(option.icon, size: 18),
            selected: selected(option.value),
            tooltip: option.tooltip,
            onSelected: (_) => onSelected(option.value),
          ),
      ],
    );
  }
}

/// One option in a [ChoiceRow].
class Choice<T> {
  const Choice(this.label, this.value, {this.key, this.icon, this.tooltip});

  final String label;
  final T value;
  final Key? key;
  final IconData? icon;
  final String? tooltip;
}

String _longDate(CalendarDate d) =>
    DateFormat.yMMMEd().format(DateTime(d.year, d.month, d.day));

/// The day a purchase's windows count from: Today, Yesterday, or a day
/// from the calendar, each one tap.
///
/// Most receipts are added the day they are bought or the day after, so
/// those are offered directly; the calendar is the third chip, and shows
/// the chosen day once one is picked.
class PurchaseDateField extends StatelessWidget {
  const PurchaseDateField({
    super.key,
    required this.date,
    required this.today,
    required this.onChanged,
    required this.onPick,
    this.pickKey,
    this.note,
  });

  final CalendarDate date;
  final CalendarDate today;
  final ValueChanged<CalendarDate> onChanged;

  /// Opens the calendar.
  final VoidCallback onPick;

  /// On the calendar chip.
  final Key? pickKey;

  /// A line under the choices, e.g. that no date was found.
  final Widget? note;

  @override
  Widget build(BuildContext context) {
    final yesterday = today.addDays(-1);
    final other = date != today && date != yesterday;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            children: [
              const TextSpan(text: 'Bought or delivered · '),
              TextSpan(
                text: _longDate(date),
                style: const TextStyle(color: AppColors.textPrimary),
              ),
            ],
          ),
          style:
              AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            entryChip(
              label: 'Today',
              selected: date == today,
              onSelected: (_) => onChanged(today),
            ),
            entryChip(
              label: 'Yesterday',
              selected: date == yesterday,
              onSelected: (_) => onChanged(yesterday),
            ),
            Semantics(
              label: 'Purchase or delivery date, ${_longDate(date)}. '
                  'Change date.',
              button: true,
              selected: other,
              excludeSemantics: true,
              // The chip's own tap is excluded with its semantics, so the
              // wrapper carries it, or a screen reader could not press it.
              onTap: onPick,
              child: entryChip(
                key: pickKey,
                avatar: const Icon(Icons.event_outlined, size: 18),
                label: other
                    ? DateFormat.MMMd()
                        .format(DateTime(date.year, date.month, date.day))
                    : 'Pick a date',
                selected: other,
                onSelected: (_) => onPick(),
              ),
            ),
          ],
        ),
        if (note != null) ...[
          const SizedBox(height: AppSpacing.sm),
          note!,
        ],
      ],
    );
  }
}

/// Common lengths for a return window or a warranty, as one-tap choices
/// above the exact field (a [LengthField]).
///
/// A choice fills the field; typing in the field selects whichever choice
/// matches, or none. So the chips are a shortcut, never a second place the
/// value lives.
class LengthChoices extends StatelessWidget {
  const LengthChoices({
    super.key,
    required this.options,
    required this.amount,
    required this.unit,
    required this.onSelected,
  });

  /// The common values; null is "none" (no returns, no warranty).
  final List<Choice<PolicyLength?>> options;

  /// What the field holds now: its text, and the unit beside it.
  final String amount;
  final DurationUnit unit;

  /// A choice was tapped: null clears the field.
  final ValueChanged<PolicyLength?> onSelected;

  /// Return windows most stores use.
  static const List<Choice<PolicyLength?>> returnWindows = [
    Choice('No returns', null, key: Key('choice-window-none')),
    Choice('14 days', PolicyLength(14, DurationUnit.day)),
    Choice('30 days', PolicyLength(30, DurationUnit.day)),
    Choice('60 days', PolicyLength(60, DurationUnit.day)),
    Choice('90 days', PolicyLength(90, DurationUnit.day)),
  ];

  /// Warranties most products come with.
  static const List<Choice<PolicyLength?>> warranties = [
    Choice('None', null, key: Key('choice-warranty-none')),
    Choice('90 days', PolicyLength(90, DurationUnit.day)),
    Choice('1 year', PolicyLength(1, DurationUnit.year)),
    Choice('2 years', PolicyLength(2, DurationUnit.year)),
    Choice('3 years', PolicyLength(3, DurationUnit.year)),
  ];

  PolicyLength? get _current {
    final n = int.tryParse(amount.trim());
    return n == null ? null : PolicyLength(n, unit);
  }

  @override
  Widget build(BuildContext context) {
    final current = _current;
    final blank = amount.trim().isEmpty;
    return ChoiceRow<PolicyLength?>(
      options: options,
      selected: (value) => value == null ? blank : value == current,
      onSelected: onSelected,
    );
  }
}

/// A store the user can pick: one with their own policy, or a typical one.
class StoreSuggestion {
  const StoreSuggestion({
    required this.store,
    required this.returnWindowDays,
    required this.yours,
    this.caveat = '',
  });

  final String store;
  final int returnWindowDays;

  /// The user's own policy, rather than a typical one.
  final bool yours;
  final String caveat;

  /// "45-day returns · your policy".
  String get detail => yours
      ? '$returnWindowDays-day returns · your policy'
      : '$returnWindowDays-day returns · typical, check your receipt';
}

/// The stores to suggest: the user's own policies first, then the typical
/// ones they have not replaced.
List<StoreSuggestion> storeSuggestions(BuildContext context) {
  final book = context.watch<StorePolicyProvider>().book;
  final yours = [
    for (final p in book.confirmed)
      if (p.seller.isEmpty && p.returnWindowDays != null)
        StoreSuggestion(
          store: p.store,
          returnWindowDays: p.returnWindowDays!,
          yours: true,
        ),
  ];
  bool replaced(StorePreset preset) =>
      yours.any((y) => y.store.toLowerCase() == preset.store.toLowerCase());
  return [
    ...yours,
    for (final preset in usStorePresets)
      if (!replaced(preset))
        StoreSuggestion(
          store: preset.store,
          returnWindowDays: preset.returnWindowDays,
          yours: false,
          caveat: preset.caveat,
        ),
  ];
}

/// The store, typed or picked from the stores the app knows.
///
/// A search box rather than a row of chips: the list was cut off at the
/// screen's edge, scrolled sideways where nobody looks, and grew with every
/// policy. Focusing the field lists the user's stores first; typing
/// narrows the list. Picking one fills the store and its return window.
/// Any other name can still be typed.
class StoreField extends StatelessWidget {
  const StoreField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.decoration,
    required this.onPicked,
    this.onChanged,
    this.fieldKey,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final InputDecoration decoration;
  final ValueChanged<StoreSuggestion> onPicked;
  final ValueChanged<String>? onChanged;
  final Key? fieldKey;

  @override
  Widget build(BuildContext context) {
    final suggestions = storeSuggestions(context);
    // The list matches the field's width, not the screen's.
    return LayoutBuilder(
      builder: (context, constraints) => RawAutocomplete<StoreSuggestion>(
        textEditingController: controller,
        focusNode: focusNode,
        displayStringForOption: (s) => s.store,
        optionsBuilder: (value) {
          final query = value.text.trim().toLowerCase();
          return suggestions.where(
            (s) =>
                query.isEmpty ||
                (s.store.toLowerCase().contains(query) &&
                    s.store.toLowerCase() != query),
          );
        },
        onSelected: onPicked,
        fieldViewBuilder: (context, controller, focusNode, onSubmitted) =>
            TextField(
          key: fieldKey,
          controller: controller,
          focusNode: focusNode,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          onChanged: onChanged,
          onSubmitted: (_) => onSubmitted(),
          decoration: decoration,
        ),
        optionsViewBuilder: (context, onSelected, options) => _StoreOptions(
          options: options.toList(),
          onSelected: onSelected,
          width: constraints.maxWidth,
        ),
      ),
    );
  }
}

class _StoreOptions extends StatelessWidget {
  const _StoreOptions({
    required this.options,
    required this.onSelected,
    required this.width,
  });

  final List<StoreSuggestion> options;
  final ValueChanged<StoreSuggestion> onSelected;
  final double width;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topLeft,
      child: Padding(
        padding: const EdgeInsets.only(top: AppSpacing.xs),
        child: Material(
          color: AppColors.surfaceLight,
          elevation: 2,
          shadowColor: Colors.black54,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            side: BorderSide(
              color: AppColors.accentText.withValues(alpha: 0.35),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: 260, maxWidth: width),
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              shrinkWrap: true,
              itemCount: options.length,
              itemBuilder: (context, i) {
                final s = options[i];
                return ListTile(
                  key: Key('store-option-${s.store}'),
                  dense: true,
                  leading: Icon(
                    s.yours
                        ? Icons.person_outline_rounded
                        : Icons.storefront_outlined,
                    color: s.yours
                        ? AppColors.accentText
                        : AppColors.textSecondary,
                  ),
                  title: Text(s.store, style: AppTextStyles.body),
                  subtitle: Text(
                    s.detail,
                    style: AppTextStyles.bodySmall
                        .copyWith(color: AppColors.textSecondary),
                  ),
                  onTap: () => onSelected(s),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// A short line saying where a value came from ("Your policy for Costco",
/// "From the receipt"), with an icon so it is not carried by colour.
class SourceNote extends StatelessWidget {
  const SourceNote(this.text, {super.key, this.icon, this.warning = false});

  final String text;
  final IconData? icon;

  /// Something to check (a typical value, a missing date), not a fact.
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final color = warning ? Colors.amberAccent : AppColors.textSecondary;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon ??
                (warning
                    ? Icons.error_outline_rounded
                    : Icons.info_outline_rounded),
            size: 16,
            color: color,
          ),
          const SizedBox(width: AppSpacing.xs + 2),
          Expanded(
            child: Text(
              text,
              style: AppTextStyles.bodySmall.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

/// What saving will set up, kept beside the save button: the last return
/// day and the end of the warranty, or that there is none.
///
/// The answer to "did I get it right?" is the deadline, not the number of
/// days typed, so it is shown where the decision to save is made, and
/// updates as the form changes.
class DeadlineSummary extends StatelessWidget {
  const DeadlineSummary({
    super.key,
    required this.returnBy,
    required this.warrantyUntil,
    required this.reminders,
    this.prefix,
    this.returnNote,
    this.warrantyNote,
  });

  /// The last day to return, or null for no returns.
  final CalendarDate? returnBy;

  /// When cover ends, or null for no warranty.
  final CalendarDate? warrantyUntil;
  final bool reminders;

  /// Before the deadlines, e.g. "3 items · $163.97".
  final String? prefix;

  /// Said instead of one date when items differ, e.g. "Return dates vary
  /// by item": one date would be wrong for some of them.
  final String? returnNote;
  final String? warrantyNote;

  @override
  Widget build(BuildContext context) {
    String short(CalendarDate d) =>
        DateFormat.yMMMd().format(DateTime(d.year, d.month, d.day));
    final style =
        AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary);
    Widget fact(IconData icon, String text) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: AppColors.textSecondary),
            const SizedBox(width: AppSpacing.xs),
            Flexible(child: Text(text, style: style)),
          ],
        );
    final returnText = returnNote ??
        (returnBy == null ? 'No returns' : 'Return by ${short(returnBy!)}');
    final warrantyText = warrantyNote ??
        (warrantyUntil == null
            ? 'No warranty'
            : 'Warranty to ${short(warrantyUntil!)}');
    return Semantics(
      key: const Key('deadline-summary'),
      container: true,
      label: [
        if (prefix != null) prefix!,
        returnText,
        warrantyText,
        reminders ? 'Reminders on' : 'Reminders off',
      ].join('. '),
      excludeSemantics: true,
      // On a short screen at large text (320x568 at 1.5x is about 380 pt
      // of 16-pt lines), three wrapped lines plus the button left room for
      // one field. There it is one line of the two deadlines; the reminders
      // switch is in the form above.
      child: _isCompact(context)
          ? Text(
              [if (prefix != null) prefix!, returnText, warrantyText]
                  .join(' · '),
              key: const Key('deadline-summary-compact'),
              // Wraps rather than cutting a deadline off with an ellipsis.
              style: style,
            )
          : Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (prefix != null)
                  Text(
                    prefix!,
                    style: AppTextStyles.bodySmall
                        .copyWith(color: AppColors.textPrimary),
                  ),
                fact(Icons.assignment_return_outlined, returnText),
                fact(Icons.verified_user_outlined, warrantyText),
                fact(
                  reminders
                      ? Icons.notifications_active_outlined
                      : Icons.notifications_off_outlined,
                  reminders ? 'Reminders on' : 'Reminders off',
                ),
              ],
            ),
    );
  }

  /// A screen short for its text size: under 520 pt of height once the
  /// text scale is taken out.
  static bool _isCompact(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    return height / scale < 520;
  }
}
