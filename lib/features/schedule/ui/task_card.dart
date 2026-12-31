import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:chronosky/features/schedule/ui/task_type_style.dart';
import 'package:chronosky/domain/reminder_style.dart';
import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/design_system/strings.dart';
import 'package:chronosky/features/schedule/data/task_model.dart';
import 'package:chronosky/design_system/motion.dart';

enum TaskCardViewMode { card, list, minimal }

/// Refactored TaskCard with premium design and multi-view support.
class TaskCard extends StatefulWidget {
  final Task task;
  final VoidCallback onToggle;
  final VoidCallback onDelete;
  final VoidCallback? onEdit;
  final VoidCallback? onDuplicate;
  final VoidCallback? onTap;
  final TaskCardViewMode viewMode;

  /// Whether this task overlaps another unfinished task on its day.
  final bool overlaps;

  const TaskCard({
    super.key,
    required this.task,
    required this.onToggle,
    required this.onDelete,
    this.onEdit,
    this.onDuplicate,
    this.onTap,
    this.viewMode = TaskCardViewMode.card,
    this.overlaps = false,
  });

  @override
  State<TaskCard> createState() => _TaskCardState();
}

class _TaskCardState extends State<TaskCard>
    with SingleTickerProviderStateMixin {
  bool _isHovered = false;
  late AnimationController _animController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.98).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  /// What a screen reader announces for this card.
  ///
  /// Assembled from the fields a sighted user reads off the card, in the same
  /// order, so the two experiences describe the same thing.
  String get _semanticLabel => AppStrings.taskSummary(
        title: widget.task.title,
        start: widget.task.startTime,
        end: widget.task.endTime,
        type: widget.task.type.name,
        description: widget.task.description,
        completed: widget.task.completed,
      );

  @override
  Widget build(BuildContext context) {
    // Hover scaling is decorative; skip it entirely when the user has asked
    // the platform to reduce motion.
    final Widget body = context.prefersReducedMotion
        ? _buildBody()
        : ScaleTransition(scale: _scaleAnimation, child: _buildBody());

    return Semantics(
      button: true,
      label: _semanticLabel,
      onTapHint: 'open task details',
      child: MouseRegion(
        onEnter: (_) {
          setState(() => _isHovered = true);
          if (!context.prefersReducedMotion) _animController.forward();
        },
        onExit: (_) {
          setState(() => _isHovered = false);
          if (!context.prefersReducedMotion) _animController.reverse();
        },
        child: Dismissible(
          key: Key(widget.task.id),
          direction: DismissDirection.endToStart,
          onDismissed: (_) => widget.onDelete(),
          background: _buildDismissBackground(),
          child: GestureDetector(
            // Tap is handled by the body's InkWell so it opens the detail view;
            // completion has its own explicit toggle control instead of the
            // whole card surface, so a stray tap can't flip task state.
            onLongPressStart: (details) =>
                _showContextMenu(context, details.globalPosition),
            child: body,
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    switch (widget.viewMode) {
      case TaskCardViewMode.card:
        return _buildCardView();
      case TaskCardViewMode.list:
        return _buildListView();
      case TaskCardViewMode.minimal:
        return _buildMinimalView();
    }
  }

  Widget _buildCardView() {
    final color = widget.task.type.color;

    return AnimatedContainer(
      duration: context.motion(AppAnimDurations.normal),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          // A wash of the category's colour from the strip side, so a day
          // reads as its mix of work, health and leisure at a glance. Kept at
          // 12% so text on it still clears AA.
          colors: [
            _cardWash(),
            AppColors.surface.withValues(alpha: 0.7),
          ],
        ),
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(
          color: _isHovered
              ? color.withValues(alpha: 0.4)
              : Colors.white.withValues(alpha: 0.05),
        ),
        boxShadow: [
          BoxShadow(
            color: _isHovered
                ? color.withValues(alpha: 0.2)
                : Colors.black.withValues(alpha: 0.2),
            blurRadius: _isHovered ? 16 : 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.xl),
          onTap: widget.onTap ?? widget.onToggle,
          child: Padding(
            padding: const EdgeInsets.all(16),
            // Use IntrinsicHeight to allow the left strip to fill the column's height
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Animated Type Indicator Strip - Now fills height
                  AnimatedContainer(
                    duration: context.motion(AppAnimDurations.normal),
                    width: 5,
                    decoration: BoxDecoration(
                      color: widget.task.completed
                          ? Colors.grey.withValues(alpha: 0.3)
                          : null,
                      gradient: widget.task.completed
                          ? null
                          : LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [color, widget.task.type.glowColor],
                            ),
                      borderRadius: BorderRadius.circular(3),
                      boxShadow: widget.task.completed
                          ? []
                          : [
                              BoxShadow(
                                color: color.withValues(alpha: 0.5),
                                blurRadius: 12,
                              ),
                            ],
                    ),
                  ),
                  const SizedBox(width: 16),

                  // Content
                  Expanded(
                    child: AnimatedOpacity(
                      duration: AppAnimDurations.normal,
                      opacity: widget.task.completed ? 0.5 : 1.0,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              TaskTypeBadge(type: widget.task.type),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  widget.task.title,
                                  style: AppTextStyles.body.copyWith(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    decoration: widget.task.completed
                                        ? TextDecoration.lineThrough
                                        : null,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                              _buildToggleButton(),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _buildPill(
                                icon: Icons.access_time_rounded,
                                label:
                                    '${widget.task.startTime} - ${widget.task.endTime}',
                                color: AppColors.neonCyan,
                              ),
                              // Beside the time it is about, with an icon
                              // and a word, not only a colour.
                              if (widget.overlaps)
                                KeyedSubtree(
                                  key: const Key('task-overlap'),
                                  child: _buildPill(
                                    icon: Icons.warning_amber_rounded,
                                    label: 'OVERLAP',
                                    color: AppColors.leisure,
                                  ),
                                ),
                              _buildPill(
                                icon: widget.task.energyLevel.icon,
                                label:
                                    widget.task.energyLevel.name.toUpperCase(),
                                color: widget.task.energyLevel.color,
                              ),
                              _buildPill(
                                icon: widget.task.type.icon,
                                label: widget.task.type.label.toUpperCase(),
                                color: color,
                              ),
                              if (widget.task.estimatedCost > 0)
                                _buildPill(
                                  icon: Icons.attach_money_rounded,
                                  label: widget.task.estimatedCost
                                      .toStringAsFixed(0),
                                  color: AppColors.health,
                                ),
                              // Visible without opening the task: whether a
                              // reminder is armed is exactly the sort of state
                              // a user should not have to go looking for.
                              if (widget.task.reminderEnabled)
                                _buildPill(
                                  // An alarm icon for one that rings, so the
                                  // two styles read apart at a glance.
                                  icon: widget.task.reminderStyle ==
                                          ReminderStyle.ring
                                      ? Icons.alarm_rounded
                                      : Icons.notifications_active_rounded,
                                  label: AppStrings.reminderLeadShort(
                                    widget.task.reminderLeadMinutes,
                                  ),
                                  color: AppColors.neonBlue,
                                ),
                              if (widget.task.endReminderEnabled)
                                _buildPill(
                                  icon: Icons.flag_rounded,
                                  label: AppStrings.endReminderLeadShort(
                                    widget.task.endReminderLeadMinutes,
                                  ),
                                  color: AppColors.neonBlue,
                                ),
                            ],
                          ),
                          if (widget.task.description.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Text(
                              widget.task.description,
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.textSecondary
                                    .withValues(alpha: 0.8),
                                fontSize: 13,
                                height: 1.4,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The card's surface with a wash of its category colour: 12%, or 4% once
  /// done. Kept low so text on it still clears AA.
  Color _cardWash() => Color.alphaBlend(
        widget.task.type.color
            .withValues(alpha: widget.task.completed ? 0.04 : 0.12),
        AppColors.surface,
      );

  /// A light tap under the thumb when a task is ticked off; none when it is
  /// unticked, which is a correction rather than an achievement.
  void _toggleWithFeedback() {
    if (!widget.task.completed) HapticFeedback.lightImpact();
    widget.onToggle();
  }

  /// Explicit completion control shown on every card so completing a task is
  /// always a deliberate tap, while tapping the card body opens details.
  Widget _buildToggleButton() {
    final completed = widget.task.completed;
    return IconButton(
      onPressed: _toggleWithFeedback,
      tooltip: completed ? 'Mark as incomplete' : 'Mark as complete',
      // VisualDensity.compact took this to 40x40, below the 48x48 minimum, on
      // the single most-tapped control in the app. The icon stays 22px; only
      // the hit area grows.
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      padding: EdgeInsets.zero,
      icon: Icon(
        completed
            ? Icons.check_circle_rounded
            : Icons.radio_button_unchecked_rounded,
        size: 22,
        color: completed ? AppColors.health : AppColors.textTertiary,
      ),
    );
  }

  Widget _buildListView() {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      // ListTile paints its ink on the nearest Material ancestor. Without
      // a transparent Material inside this decorated Container the splash
      // renders behind the Container's own background and is invisible --
      // and Flutter asserts about it in debug.
      child: Material(
        type: MaterialType.transparency,
        child: ListTile(
          onTap: widget.onTap ?? widget.onToggle,
          leading: IconButton(
            onPressed: _toggleWithFeedback,
            tooltip: widget.task.completed
                ? 'Mark as incomplete'
                : 'Mark as complete',
            icon: Icon(
              widget.task.completed
                  ? Icons.check_box_rounded
                  : Icons.check_box_outline_blank_rounded,
              color: widget.task.completed
                  ? AppColors.health
                  : AppColors.textTertiary,
            ),
          ),
          title: Text(
            widget.task.title,
            style: TextStyle(
              decoration:
                  widget.task.completed ? TextDecoration.lineThrough : null,
              color:
                  widget.task.completed ? AppColors.textTertiary : Colors.white,
            ),
          ),
          subtitle: Text(
            [
              '${widget.task.startTime} - ${widget.task.endTime}',
              widget.task.type.label,
              if (widget.overlaps) 'Overlaps',
            ].join(' • '),
            key: widget.overlaps ? const Key('task-overlap') : null,
            style: AppTextStyles.bodySmall,
          ),
          trailing: TaskTypeBadge(type: widget.task.type, size: 26),
        ),
      ),
    );
  }

  Widget _buildMinimalView() {
    final color = widget.task.type.color;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: widget.task.completed ? AppColors.health : color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              widget.task.title,
              style: TextStyle(
                fontSize: 14,
                decoration:
                    widget.task.completed ? TextDecoration.lineThrough : null,
                color: widget.task.completed
                    ? AppColors.textTertiary
                    : Colors.white,
              ),
            ),
          ),
          Text(
            widget.task.startTime,
            style: AppTextStyles.label
                .copyWith(fontSize: AppTextStyles.minFontSize),
          ),
        ],
      ),
    );
  }

  Widget _buildPill({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    // Vivid colour for the tint and border; a lightened one for the words
    // and icon, which raw work blue or neonBlue would leave below AA. Measured
    // against the pill's real fill: its own tint over the card's wash.
    final pillFill = Color.alphaBlend(
      color.withValues(alpha: 0.12),
      _cardWash(),
    );
    final ink = AppColors.readable(color, on: pillFill);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      // Flexible + ellipsis so a long label shrinks the pill instead of
      // overflowing the card. The pills sit in a Wrap, which hands each child
      // the full row width, so one over-long pill used to push past the edge
      // rather than wrapping.
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: ink),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.chip.copyWith(
                color: ink,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDismissBackground() {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: 24),
      decoration: BoxDecoration(
        color: Colors.red.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: const Icon(Icons.delete_rounded, color: Colors.red),
    );
  }

  void _showContextMenu(BuildContext context, Offset position) {
    final RenderBox overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox;
    showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        position & const Size(1, 1),
        Offset.zero & overlay.size,
      ),
      color: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      items: [
        if (widget.onEdit != null)
          const PopupMenuItem(value: 'edit', child: Text('Edit')),
        if (widget.onDuplicate != null)
          const PopupMenuItem(value: 'duplicate', child: Text('Duplicate')),
        const PopupMenuItem(
          value: 'delete',
          child: Text('Delete', style: TextStyle(color: Colors.redAccent)),
        ),
      ],
    ).then((value) {
      if (value == 'edit') widget.onEdit?.call();
      if (value == 'duplicate') widget.onDuplicate?.call();
      if (value == 'delete') widget.onDelete();
    });
  }
}
