import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/design_system/strings.dart';

/// What a deadline on the schedule is about.
enum ScheduleDeadlineKind { returnBy, warrantyEnds }

/// A deadline from elsewhere in the app that falls on a schedule day.
@immutable
class ScheduleDeadline {
  const ScheduleDeadline({
    required this.id,
    required this.title,
    required this.kind,
  });

  /// Stable per deadline, for keys: the owner's id and the kind.
  final String id;

  /// What it is about, such as the item to return.
  final String title;
  final ScheduleDeadlineKind kind;

  String get label => switch (kind) {
        ScheduleDeadlineKind.returnBy => AppStrings.returnLastDayTitle(title),
        ScheduleDeadlineKind.warrantyEnds => AppStrings.warrantyEndTitle(title),
      };

  @override
  bool operator ==(Object other) =>
      other is ScheduleDeadline &&
      other.id == id &&
      other.title == title &&
      other.kind == kind;

  @override
  int get hashCode => Object.hash(id, title, kind);
}

/// The deadlines the schedule shows, by day.
///
/// The schedule does not know where they come from. The app shell registers
/// an implementation (today, Returns), so `schedule` never imports the
/// feature that owns them — plan 0001, D4.
abstract interface class ScheduleDeadlines {
  /// What falls due on [date]'s calendar day, in display order.
  List<ScheduleDeadline> on(DateTime date);
}

/// Read-only chips for the deadlines on [date]. Nothing when there are none,
/// or when no [ScheduleDeadlines] is registered.
///
/// Read-only on purpose: a deadline is acted on where it lives (the Receipts
/// tab). Here it only has to be seen while the day is being planned.
class DeadlineChips extends StatelessWidget {
  const DeadlineChips({super.key, required this.date, this.centered = false});

  final DateTime date;

  /// Centred under a header that is itself centred, as the schedule's is on
  /// a phone; start-aligned otherwise.
  final bool centered;

  @override
  Widget build(BuildContext context) {
    final List<ScheduleDeadline> deadlines;
    try {
      deadlines = context.watch<ScheduleDeadlines>().on(date);
    } on ProviderNotFoundException {
      return const SizedBox.shrink();
    }
    if (deadlines.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: AppResponsive.horizontalPadding(context)
          .add(const EdgeInsets.only(top: AppSpacing.sm)),
      child: Align(
        alignment: centered ? Alignment.center : Alignment.centerLeft,
        child: Wrap(
          alignment: centered ? WrapAlignment.center : WrapAlignment.start,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            for (final deadline in deadlines) _DeadlineChip(deadline),
          ],
        ),
      ),
    );
  }
}

class _DeadlineChip extends StatelessWidget {
  const _DeadlineChip(this.deadline);

  final ScheduleDeadline deadline;

  @override
  Widget build(BuildContext context) {
    final isReturn = deadline.kind == ScheduleDeadlineKind.returnBy;
    // Amber for a return, which is lost if missed; cyan for a warranty end.
    final color = isReturn ? AppColors.leisure : AppColors.neonCyan;
    return Container(
      key: Key('deadline-chip-${deadline.id}'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: Icon(
              isReturn
                  ? Icons.assignment_return_outlined
                  : Icons.verified_user_outlined,
              size: 14,
              color: color,
            ),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              deadline.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.chip.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}
