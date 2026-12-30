# 0022 — A form with unsaved changes asks before it closes

**Status:** Accepted.

**Decision:** The add/edit item sheet and the edit receipt sheet are wrapped
in `DiscardGuard` (`lib/design_system/discard_guard.dart`). When what the
form holds differs from what it opened with, the close button, the back
gesture and a tap outside the sheet ask "Discard changes?", with *Keep
editing* focused. An untouched form closes at once. Saving closes the sheet
without asking. These sheets are shown with `enableDrag: false`.

## Context

A UX review on 2026-12-24 found that the close button, a tap outside, or a
drag closed a half-filled sheet at once and dropped what was typed: an item
name, a price, a changed return window. That breaks the rule that user input
is never lost (the ux-quality-standards skill). Entering a receipt is the
data entry the Receipts feature depends on.

## Rules

- **Ask only when something would be lost.** The guard compares the form
  with its opening values; a sheet opened by mistake closes with one tap.
- **Dismissing the question keeps the edits.** Only an explicit *Discard*
  throws them away.
- **Close buttons call `Navigator.maybePop`**, so they go through the guard.
  Saving calls `Navigator.pop`, which does not.

## Trade-offs

- **No drag-to-close on these sheets.** A modal sheet's drag calls
  `Navigator.pop` directly, which no `PopScope` can intercept, so leaving it
  on would keep the data-loss path open. The sheets show no drag handle, so
  the gesture was undiscoverable anyway. The close button, back gesture and
  a tap outside still close them.
- **No predictive-back animation while the form is changed.** Android does
  not animate a back gesture that `canPop: false` blocks; the dialog appears
  instead.
- An alternative, saving drafts and restoring them on reopen, keeps input
  without a question, but needs storage and a "restore draft?" state of its
  own. The question costs one tap and fits forms this short.

## Amendment (2026-12-29): the receipt review is guarded too

The receipt review (`ReceiptReviewScreen`) is a full page, not a sheet, and
was left out: correcting a scanned receipt and pressing Back threw the
corrections away. It now uses the same `DiscardGuard`. It counts as changed
when the store, date, window, warranty, reminders, the policy offer, an
item's name or tick, or the number of items differs from what was read. An
untouched review still closes at once, because reading the receipt again is
the same tap. Tested in `receipt_import_sheet_test.dart`.
