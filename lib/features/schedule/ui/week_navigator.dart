// Schedule tab: the bar above the day strip that pages a week back or
// forward, says which week is showing, and jumps back to today.

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:chronosky/design_system/app_theme.dart';

/// "This week", "Next week", "3 weeks ago" for week [offset] from today's.
String weekTitle(int offset) => switch (offset) {
      0 => 'This week',
      1 => 'Next week',
      -1 => 'Last week',
      > 1 => 'In $offset weeks',
      _ => '${-offset} weeks ago',
    };

/// "Dec 23 – 29", or "Dec 30 – Jan 5" across a month.
String weekRange(DateTime start, {int days = 7}) {
  final end = DateTime(start.year, start.month, start.day + days - 1);
  final from = DateFormat.MMMd().format(start);
  final to = end.month == start.month
      ? DateFormat.d().format(end)
      : DateFormat.MMMd().format(end);
  return '$from – $to';
}

/// Previous / next week, with the week's name and dates between them, and
/// "Today" while another week is showing.
class WeekNavigator extends StatelessWidget {
  const WeekNavigator({
    super.key,
    required this.offset,
    required this.start,
    required this.onPrevious,
    required this.onNext,
    required this.onToday,
    this.busy = false,
  });

  final int offset;

  /// The week's first day.
  final DateTime start;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onToday;

  /// Another week is being read: a thin bar shows it, the buttons stay.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final range = weekRange(start);
    return Padding(
      padding: AppResponsive.horizontalPadding(context),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              IconButton(
                key: const Key('week-previous'),
                tooltip: 'Previous week',
                onPressed: onPrevious,
                icon: const Icon(Icons.chevron_left_rounded),
                color: AppColors.textPrimary,
              ),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  label: '${weekTitle(offset)}, $range',
                  child: ExcludeSemantics(
                    child: Column(
                      children: [
                        Text(
                          weekTitle(offset),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.label
                              .copyWith(color: AppColors.textPrimary),
                        ),
                        Text(
                          range,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.bodySmall
                              .copyWith(color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (offset != 0)
                TextButton.icon(
                  key: const Key('week-today'),
                  onPressed: onToday,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.action,
                  ),
                  icon: const Icon(Icons.today_rounded, size: 18),
                  label: const Text('Today'),
                ),
              IconButton(
                key: const Key('week-next'),
                tooltip: 'Next week',
                onPressed: onNext,
                icon: const Icon(Icons.chevron_right_rounded),
                color: AppColors.textPrimary,
              ),
            ],
          ),
          SizedBox(
            height: 2,
            child: busy
                ? const LinearProgressIndicator(
                    minHeight: 2,
                    backgroundColor: Colors.transparent,
                  )
                : null,
          ),
        ],
      ),
    );
  }
}
