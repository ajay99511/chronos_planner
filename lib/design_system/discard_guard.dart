import 'package:flutter/material.dart';

import 'package:chronosky/design_system/app_theme.dart';

/// Keeps a form from being closed with unsaved changes unless the user says
/// so: the back gesture, a tap outside a sheet, and any close button that
/// calls [Navigator.maybePop] all ask first. Saving pops with
/// [Navigator.pop], which is not stopped.
///
/// A sheet guarded by this must be shown with `enableDrag: false`: a modal
/// sheet's drag-to-close calls [Navigator.pop] directly, which no guard can
/// intercept. See ADR 0022.
class DiscardGuard extends StatelessWidget {
  const DiscardGuard({
    super.key,
    required this.changes,
    required this.isDirty,
    required this.child,
  });

  /// Notifies when the form's contents change, so the guard re-reads
  /// [isDirty]; typically `Listenable.merge` of its text controllers.
  final Listenable changes;

  /// Whether the form differs from what it was opened with.
  final bool Function() isDirty;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: changes,
      builder: (context, child) => PopScope<Object?>(
        canPop: !isDirty(),
        onPopInvokedWithResult: (didPop, _) async {
          if (didPop) return;
          final discard = await confirmDiscard(context);
          if (discard && context.mounted) Navigator.of(context).pop();
        },
        child: child!,
      ),
      child: child,
    );
  }
}

/// Asks whether to throw away unsaved changes. Completes with true only when
/// the user chooses to discard; dismissing the dialog keeps editing.
Future<bool> confirmDiscard(BuildContext context) async {
  final discard = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      key: const Key('discard-dialog'),
      title: const Text('Discard changes?'),
      content: const Text('What you entered will not be saved.'),
      actions: [
        TextButton(
          key: const Key('discard-keep-editing'),
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Keep editing'),
        ),
        TextButton(
          key: const Key('discard-confirm'),
          onPressed: () => Navigator.of(context).pop(true),
          style: TextButton.styleFrom(
            foregroundColor: AppColors.readable(Colors.redAccent),
          ),
          child: const Text('Discard'),
        ),
      ],
    ),
  );
  return discard ?? false;
}
