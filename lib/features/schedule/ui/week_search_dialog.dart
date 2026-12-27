// Schedule tab: search every task in the rolling week and jump to one.

import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/features/schedule/data/task_model.dart';
import 'package:chronosky/features/schedule/state/schedule_state_provider.dart';
import 'package:flutter/material.dart';

/// Searches every task across the loaded week; selecting a result jumps to
/// that day and opens the task's detail view.
class WeekSearchDialog extends StatefulWidget {
  final ScheduleStateProvider provider;
  final void Function(int dayIndex, Task task) onSelect;

  const WeekSearchDialog({
    super.key,
    required this.provider,
    required this.onSelect,
  });

  @override
  State<WeekSearchDialog> createState() => _WeekSearchDialogState();
}

class _WeekSearchDialogState extends State<WeekSearchDialog> {
  String _query = '';

  List<(int, Task)> get _matches {
    if (_query.isEmpty) return const [];
    final q = _query.toLowerCase();
    final results = <(int, Task)>[];
    for (var i = 0; i < widget.provider.weekPlan.length; i++) {
      for (final task in widget.provider.weekPlan[i].tasks) {
        if (task.title.toLowerCase().contains(q) ||
            task.description.toLowerCase().contains(q)) {
          results.add((i, task));
        }
      }
    }
    return results;
  }

  @override
  Widget build(BuildContext context) {
    final matches = _matches;
    return Dialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480, maxHeight: 520),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                autofocus: true,
                onChanged: (v) => setState(() => _query = v.trim()),
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  hintText: 'Search this week\'s tasks…',
                  prefixIcon: Icon(Icons.search_rounded, size: 20),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Flexible(
                child: _query.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.all(AppSpacing.lg),
                        child: Text(
                          'Type to search across all 7 days',
                          style: TextStyle(color: AppColors.textTertiary),
                        ),
                      )
                    : matches.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.all(AppSpacing.lg),
                            child: Text(
                              'No matching tasks',
                              style: TextStyle(color: AppColors.textTertiary),
                            ),
                          )
                        : ListView.builder(
                            shrinkWrap: true,
                            itemCount: matches.length,
                            itemBuilder: (context, index) {
                              final (dayIdx, task) = matches[index];
                              final day = widget.provider.weekPlan[dayIdx];
                              return ListTile(
                                dense: true,
                                leading: Icon(
                                  task.completed
                                      ? Icons.check_circle_rounded
                                      : Icons.radio_button_unchecked,
                                  size: 18,
                                  color: task.completed
                                      ? AppColors.neonBlue
                                      : AppColors.textTertiary,
                                ),
                                title: Text(
                                  task.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Colors.white),
                                ),
                                subtitle: Text(
                                  '${day.dayOfWeek} · ${task.startTime}–${task.endTime}',
                                  style: const TextStyle(
                                    color: AppColors.textTertiary,
                                    fontSize: 12,
                                  ),
                                ),
                                onTap: () => widget.onSelect(dayIdx, task),
                              );
                            },
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
