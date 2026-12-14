import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/design_system/strings.dart';
import 'package:chronosky/features/settings/state/settings_provider.dart';
import 'package:chronosky/features/workspace/state/todo_provider.dart';
import 'package:chronosky/features/workspace/data/todo_item_model.dart' as domain;
import 'package:chronosky/features/workspace/ui/todo_detail_screen.dart';
import 'package:chronosky/features/timers/ui/timer_view.dart';
import 'package:chronosky/features/alarms/ui/alarms_panel.dart';
import 'package:chronosky/features/workspace/ui/new_item_sheet.dart';
import 'package:chronosky/design_system/glass_container.dart';
import 'package:chronosky/design_system/neo_button.dart';

class TodoListView extends StatefulWidget {
  const TodoListView({super.key});

  @override
  State<TodoListView> createState() => _TodoListViewState();
}

class _TodoListViewState extends State<TodoListView> {
  int _selectedTab = 0; // 0 = Notes, 1 = Timers, 2 = Alarms, 3 = Lists
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openNewItemSheet() {
    NewItemSheet.show(context, initialTab: _selectedTab);
  }

  /// Applies the demo-data switch and the search box in one pass.
  ///
  /// Both filters live here rather than in `TodoProvider` so the provider has
  /// one job — mirroring the repository — and so hiding sample content costs a
  /// list walk rather than a re-query. A hidden sample is never searchable:
  /// turning up a result the user has chosen to hide would be worse than not
  /// finding it.
  List<domain.TodoItem> _filtered(List<domain.TodoItem> items) {
    final demoVisible = context.watch<SettingsProvider>().demoVisible;
    final query = _query.toLowerCase();

    bool matchesQuery(domain.TodoItem item) =>
        query.isEmpty ||
        item.title.toLowerCase().contains(query) ||
        item.description.toLowerCase().contains(query) ||
        item.checklist.any((c) => c.text.toLowerCase().contains(query));

    return [
      for (final item in items)
        if ((demoVisible || !item.isDemo) && matchesQuery(item)) item,
    ];
  }

  void _openDetail(domain.TodoItem item) {
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            TodoDetailScreen(todo: item),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: AppResponsive.screenPadding(context),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Workspace',
                        style: AppTextStyles.heading1.copyWith(
                          fontSize: AppResponsive.heading1Size(context),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Notes, Timers, Alarms, and Checklists',
                        style: AppTextStyles.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Tooltip(
                  message: 'New item',
                  child: NeoButton(
                    width: 48,
                    height: 48,
                    semanticLabel: 'New item',
                    onPressed: _openNewItemSheet,
                    child: const Icon(Icons.add_rounded, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: AppResponsive.horizontalPadding(context),
            child: _buildTabSelector(),
          ),
          const SizedBox(height: AppSpacing.sm),
          Padding(
            padding: AppResponsive.horizontalPadding(context),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v.trim()),
              style: const TextStyle(fontSize: 14, color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Search notes, timers, and lists…',
                hintStyle: const TextStyle(
                    color: AppColors.textTertiary, fontSize: 13,),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  size: 18,
                  color: AppColors.textTertiary,
                ),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: AppColors.textTertiary,
                        ),
                        tooltip: 'Clear search',
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _query = '');
                        },
                      ),
                isDense: true,
                filled: true,
                fillColor: AppColors.surface.withValues(alpha: 0.6),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  borderSide: const BorderSide(color: Colors.white10),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  borderSide: const BorderSide(color: Colors.white10),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  borderSide: const BorderSide(color: AppColors.neonBlue),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (context.watch<TodoProvider>().errorMessage != null)
            Padding(
              padding: AppResponsive.horizontalPadding(context),
              child: Text(
                context.watch<TodoProvider>().errorMessage!,
                style: const TextStyle(color: Colors.redAccent),
              ),
            ),
          Expanded(
            child: Consumer<TodoProvider>(
              builder: (context, provider, _) {
                switch (_selectedTab) {
                  case 0:
                    return _buildNotesList(_filtered(provider.notes));
                  case 1:
                    return _buildTimersList(_filtered(provider.timers));
                  case 2:
                    return AlarmsPanel(query: _query);
                  case 3:
                    return _buildChecklistsList(_filtered(provider.lists));
                  default:
                    return const SizedBox.shrink();
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabSelector() {
    const tabs = [
      (icon: Icons.description_rounded, label: 'Notes'),
      (icon: Icons.timer_rounded, label: 'Timers'),
      (icon: Icons.alarm_rounded, label: 'Alarms'),
      (icon: Icons.checklist_rounded, label: 'Lists'),
    ];

    // Four tabs across 320px leaves ~70px each, and an icon plus "Alarms" at
    // 13pt needs about 69 — so the labels overflowed by 25-38px on the
    // narrowest real phones, and at 1.3 text scale on ordinary ones. Below
    // 360 the label is dropped and the icon carries the tab; the Semantics
    // label below keeps it announced either way, so nothing is lost to a
    // screen reader.
    final showLabels = !AppResponsive.isTiny(context);

    return GlassContainer(
      padding: const EdgeInsets.all(4),
      borderRadius: AppRadius.pill,
      animateScale: false,
      child: Row(
        children: List.generate(tabs.length, (i) {
          final isSelected = _selectedTab == i;
          return Expanded(
            child: Semantics(
              button: true,
              selected: isSelected,
              label: '${tabs[i].label} tab',
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => setState(() => _selectedTab = i),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  focusColor: Colors.white.withValues(alpha: 0.08),
                  child: AnimatedContainer(
                    duration: AppAnimDurations.fast,
                    // 48dp minimum: at 39 the tabs were the smallest targets
                    // on the screen and below Android's tap-target guideline.
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? Colors.white.withValues(alpha: 0.1)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          tabs[i].icon,
                          size: 16,
                          color: isSelected
                              ? Colors.white
                              : AppColors.textSecondary,
                        ),
                        if (showLabels) ...[
                          const SizedBox(width: 6),
                          // Flexible so a scaled label ellipsizes inside its
                          // own tab rather than pushing the row past the edge.
                          Flexible(
                            child: Text(
                              tabs[i].label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isSelected
                                    ? Colors.white
                                    : AppColors.textSecondary,
                                fontWeight: isSelected
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildNotesList(List<domain.TodoItem> notes) {
    // Hide the Create card while a search is active so results stand alone.
    final isSearching = _query.isNotEmpty;
    if (isSearching && notes.isEmpty) {
      return _buildEmptyState(Icons.search_off_rounded, 'No matches');
    }
    final extra = isSearching ? 0 : 1;
    return GridView.builder(
      padding: AppResponsive.screenPadding(context),
      // mainAxisExtent rather than childAspectRatio, for the same reason as
      // the WorkPlans grid: a ratio ties tile height to tile width, so the
      // number of columns silently decides whether the contents fit. Two
      // columns at 411px gave 152px of height, and the card needed more once
      // the text scale passed 1.2.
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 300,
        mainAxisSpacing: AppSpacing.md,
        crossAxisSpacing: AppSpacing.md,
        mainAxisExtent: AppResponsive.scaled(context, 150).clamp(150.0, 210.0),
      ),
      itemCount: notes.length + extra,
      itemBuilder: (context, index) {
        if (!isSearching && index == 0) {
          return _buildCreateNoteCard();
        }
        final note = notes[index - extra];
        return _NoteCard(note: note, onTap: () => _openDetail(note));
      },
    );
  }

  Widget _buildCreateNoteCard() {
    return Container(
      decoration: BoxDecoration(
        gradient: AppGradients.primaryBlue,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        boxShadow: [
          BoxShadow(
            color: AppColors.neonBlue.withValues(alpha: 0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.xl),
          onTap: () => NewItemSheet.show(context, initialTab: 0),
          child: const Padding(
            padding: EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.add_circle_outline_rounded,
                  color: Colors.white,
                  size: 32,
                ),
                SizedBox(height: 12),
                Text(
                  'Capture Idea',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTimersList(List<domain.TodoItem> timers) {
    if (timers.isEmpty) {
      return _query.isNotEmpty
          ? _buildEmptyState(Icons.search_off_rounded, 'No matches')
          : _buildEmptyState(Icons.timer_outlined, 'No timers yet');
    }
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(
        AppResponsive.pagePadding(context),
        0,
        AppResponsive.pagePadding(context),
        AppSpacing.xl,
      ),
      itemCount: timers.length,
      itemBuilder: (context, index) => _TimerCard(
        timer: timers[index],
        onTap: () => _openDetail(timers[index]),
      ),
    );
  }

  Widget _buildChecklistsList(List<domain.TodoItem> lists) {
    if (lists.isEmpty) {
      return _query.isNotEmpty
          ? _buildEmptyState(Icons.search_off_rounded, 'No matches')
          : _buildEmptyState(Icons.checklist_outlined, 'No lists yet');
    }
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(
        AppResponsive.pagePadding(context),
        0,
        AppResponsive.pagePadding(context),
        AppSpacing.xl,
      ),
      itemCount: lists.length,
      itemBuilder: (context, index) =>
          _ListCard(list: lists[index], onTap: () => _openDetail(lists[index])),
    );
  }

  Widget _buildEmptyState(IconData icon, String text) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 48, color: Colors.white10),
          const SizedBox(height: 16),
          Text(text, style: const TextStyle(color: AppColors.textTertiary)),
        ],
      ),
    );
  }
}

class _NoteCard extends StatelessWidget {
  final domain.TodoItem note;
  final VoidCallback onTap;
  const _NoteCard({required this.note, required this.onTap});

  String _relativeTime(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return '${diff.inHours}h ago';
    if (diff.inDays == 1) return 'yesterday';
    if (diff.inDays < 7) return '${diff.inDays} days ago';
    return DateFormat.MMMd().format(time);
  }

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            note.title,
            style: AppTextStyles.heading3.copyWith(fontSize: 16),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Text(
              note.description,
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textSecondary,
                height: 1.4,
              ),
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            note.updatedAt.isAfter(note.createdAt)
                ? 'Edited ${_relativeTime(note.updatedAt)}'
                : 'Created ${_relativeTime(note.createdAt)}',
            style: AppTextStyles.label.copyWith(
                fontSize: AppTextStyles.minFontSize,
                color: AppColors.textTertiary,),
          ),
        ],
      ),
    );
  }
}

class _TimerCard extends StatelessWidget {
  final domain.TodoItem timer;
  final VoidCallback onTap;
  const _TimerCard({required this.timer, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassContainer(
        onTap: onTap,
        child: Row(
          children: [
            const Icon(Icons.timer_rounded, color: AppColors.neonBlue),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    timer.title,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text(
                    AppStrings.timerDuration(timer.durationMinutes),
                    style: AppTextStyles.bodySmall,
                  ),
                ],
              ),
            ),
            NeoButton(
              height: 32,
              width: 80,
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => TimerView(timer: timer)),
              ),
              child: const Text('START',
                  style: TextStyle(fontSize: AppTextStyles.minFontSize),),
            ),
          ],
        ),
      ),
    );
  }
}

class _ListCard extends StatelessWidget {
  final domain.TodoItem list;
  final VoidCallback onTap;
  const _ListCard({required this.list, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final done = list.checklist.where((i) => i.done).length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassContainer(
        onTap: onTap,
        child: Row(
          children: [
            const Icon(Icons.checklist_rounded, color: AppColors.neonPurple),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    list.title,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text(
                    AppStrings.checklistProgress(
                      done,
                      list.checklist.length,
                    ),
                    style: AppTextStyles.bodySmall,
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded,
                color: AppColors.textTertiary,),
          ],
        ),
      ),
    );
  }
}
