// Schedule tab: the selected day's tasks as cards or a list, the empty-day
// state, and the TaskActions callbacks every card shares.

import 'package:chronosky/design_system/empty_state.dart';
import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/design_system/strings.dart';
import 'package:chronosky/domain/clock_time.dart';
import 'package:chronosky/features/schedule/data/task_model.dart';
import 'package:chronosky/features/schedule/ui/calendar_event_card.dart';
import 'package:chronosky/features/schedule/ui/calendar_events.dart';
import 'package:chronosky/features/schedule/ui/task_card.dart';
import 'package:flutter/material.dart';

import 'package:chronosky/features/schedule/services/time_slots.dart';

/// The five things a task card can do, grouped so [TaskListArea] does not
/// need five separate callback parameters.
@immutable
class TaskActions {
  const TaskActions({
    required this.onToggle,
    required this.onDelete,
    required this.onEdit,
    required this.onDuplicate,
    required this.onTap,
  });

  final void Function(Task task) onToggle;
  final void Function(Task task) onDelete;
  final void Function(Task task) onEdit;
  final void Function(Task task) onDuplicate;
  final void Function(Task task) onTap;
}

/// One row of a day: a task, or an event from a phone calendar.
sealed class DayEntry {
  const DayEntry();
}

class TaskEntry extends DayEntry {
  const TaskEntry(this.task);
  final Task task;
}

class EventEntry extends DayEntry {
  const EventEntry(this.event);
  final ScheduleCalendarEvent event;
}

/// [tasks] and [events] as one list in time order, so a meeting sits
/// between the blocks around it.
///
/// [tasks] arrive already in the user's sort order and keep it; each event
/// goes before the first task that starts after it (or, [descending],
/// before it). All-day events lead either way: they frame the day rather
/// than take a slot in it. A task whose time cannot be read keeps its place
/// among the tasks and never moves an event.
List<DayEntry> mergeDayEntries(
  List<Task> tasks,
  List<ScheduleCalendarEvent> events,
  DateTime day, {
  bool descending = false,
}) {
  final allDay = [
    for (final e in events)
      if (e.allDay) e,
  ];
  final timed = [
    for (final e in events)
      if (!e.allDay) e,
  ]..sort((a, b) {
      final byStart = a.startMinuteOn(day).compareTo(b.startMinuteOn(day));
      return descending ? -byStart : byStart;
    });

  int? minuteOf(Task t) {
    final time = ClockTime.tryParse(t.startTime);
    return time?.minutesSinceMidnight;
  }

  bool eventFirst(ScheduleCalendarEvent e, Task t) {
    final task = minuteOf(t);
    if (task == null) return false;
    final event = e.startMinuteOn(day);
    return descending ? event > task : event < task;
  }

  final merged = <DayEntry>[for (final e in allDay) EventEntry(e)];
  var next = 0;
  for (final task in tasks) {
    while (next < timed.length && eventFirst(timed[next], task)) {
      merged.add(EventEntry(timed[next++]));
    }
    merged.add(TaskEntry(task));
  }
  for (; next < timed.length; next++) {
    merged.add(EventEntry(timed[next]));
  }
  return merged;
}

/// The selected day's tasks and calendar events: a wrapped grid on wide card
/// layouts, a plain list otherwise, with an empty state and horizontal day
/// swiping.
class TaskListArea extends StatelessWidget {
  const TaskListArea({
    super.key,
    required this.tasks,
    required this.dayLabel,
    required this.viewMode,
    required this.actions,
    required this.onSwipe,
    this.events = const [],
    this.day,
    this.descending = false,
    this.onEventTap,
  });

  final List<Task> tasks;
  final String dayLabel;
  final TaskCardViewMode viewMode;
  final TaskActions actions;

  /// Phone-calendar events on [day], merged in by time.
  final List<ScheduleCalendarEvent> events;
  final DateTime? day;

  /// Whether [tasks] are latest first, so events merge the same way.
  final bool descending;
  final void Function(ScheduleCalendarEvent event)? onEventTap;

  /// Called with -1 or 1 when the user swipes to an adjacent day.
  final void Function(int delta) onSwipe;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        if (velocity.abs() < 300) return;
        onSwipe(velocity < 0 ? 1 : -1);
      },
      child: tasks.isEmpty && events.isEmpty
          ? EmptyDay(dayLabel: dayLabel)
          : _buildList(),
    );
  }

  Widget _buildList() {
    // The day's double-booked tasks, worked out once per build rather than
    // once per card.
    final overlapping = overlappingTaskIds(tasks);
    final entries = events.isEmpty
        ? [for (final t in tasks) TaskEntry(t)]
        : mergeDayEntries(
            tasks,
            events,
            day ?? DateTime.now(),
            descending: descending,
          );
    return LayoutBuilder(
      builder: (context, constraints) {
        final pagePadding = AppResponsive.pagePadding(context);
        final padding = EdgeInsets.fromLTRB(pagePadding, 0, pagePadding, 100);
        final isWide = constraints.maxWidth >= 800;

        if (isWide && viewMode == TaskCardViewMode.card) {
          final cols = constraints.maxWidth >= 1200 ? 3 : 2;
          final cardWidth =
              (constraints.maxWidth - pagePadding * 2 - (16 * (cols - 1))) /
                  cols;
          return SingleChildScrollView(
            padding: padding,
            physics: const BouncingScrollPhysics(),
            child: Wrap(
              spacing: 16,
              // TaskCard already carries a bottom margin.
              runSpacing: 0,
              children: [
                for (final entry in entries)
                  SizedBox(
                    // One pixel narrower, so rounding cannot force an extra
                    // wrap and drop a card onto its own row.
                    width: cardWidth - 1,
                    child: _entry(entry, overlapping),
                  ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: padding,
          physics: const BouncingScrollPhysics(),
          itemCount: entries.length,
          itemBuilder: (context, index) => _entry(entries[index], overlapping),
        );
      },
    );
  }

  Widget _entry(DayEntry entry, Set<String> overlapping) => switch (entry) {
        TaskEntry(:final task) => _card(task, overlapping.contains(task.id)),
        EventEntry(:final event) => CalendarEventCard(
            key: ValueKey('event-card-${event.id}'),
            event: event,
            day: day ?? DateTime.now(),
            viewMode: viewMode,
            onTap: () => onEventTap?.call(event),
          ),
      };

  Widget _card(Task task, bool overlaps) => TaskCard(
        task: task,
        viewMode: viewMode,
        overlaps: overlaps,
        onToggle: () => actions.onToggle(task),
        onDelete: () => actions.onDelete(task),
        onEdit: () => actions.onEdit(task),
        onDuplicate: () => actions.onDuplicate(task),
        onTap: () => actions.onTap(task),
      );
}

class EmptyDay extends StatelessWidget {
  const EmptyDay({super.key, required this.dayLabel});

  final String dayLabel;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        child: EmptyState(
          emoji: '🌤️',
          title: AppStrings.noPlansFor(dayLabel),
          message: 'A free day. Add a task with +, or apply a WorkPlan.',
          accent: AppColors.neonCyan,
        ),
      ),
    );
  }
}
