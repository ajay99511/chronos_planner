import 'dart:ui';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';

import 'package:chronosky/features/calendars/state/phone_calendars_provider.dart';
import 'package:chronosky/features/notifications/services/alarm_ringer.dart';
import 'package:chronosky/features/alarms/services/alarm_scheduler_service.dart';
import 'package:chronosky/features/notifications/services/scheduled_notification.dart';
import 'package:chronosky/features/notifications/services/notification_coordinator.dart';
import 'package:chronosky/design_system/strings.dart';
import 'package:chronosky/features/alarm_audio/services/alarm_output.dart';
import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/design_system/motion.dart';
import 'package:chronosky/features/schedule/state/schedule_state_provider.dart';
import 'package:chronosky/app/feature_tabs.dart';
import 'package:chronosky/features/focus_mode/ui/focus_hud.dart';

class ChronosHome extends StatefulWidget {
  const ChronosHome({super.key});

  @override
  State<ChronosHome> createState() => _ChronosHomeState();
}

class _ChronosHomeState extends State<ChronosHome> with WidgetsBindingObserver {
  int _currentIndex = 0;
  bool _isFocusMode = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // On resume (foreground again), advance the rolling week if the calendar
    // day changed while the app was backgrounded. Covers mobile; on desktop
    // the window-focus listener in main.dart does the same. Both no-op when
    // the date is unchanged.
    if (state == AppLifecycleState.resumed) {
      context.read<ScheduleStateProvider>().refreshIfDateChanged();
      // A Dart Timer does not survive the machine sleeping through its
      // deadline, so a resumed app would hold an already-expired timer.
      context.read<AlarmSchedulerService>().refreshSchedule();
      // The OS schedule goes stale for two reasons while backgrounded: moments
      // that have since passed, and a rolling window still anchored to
      // yesterday. Both need a re-subscribe, not just a recompute.
      context.read<NotificationCoordinator>().refresh();
      // Events change in other apps, and calendar access can be revoked in
      // settings while away. Nullable: a host without calendars skips it.
      Provider.of<PhoneCalendarsProvider?>(context, listen: false)?.refresh();
    }
  }

  /// Tells the user about alarms that passed while the app was not running.
  ///
  /// Scheduling is in-process (docs/decisions/0006), so a closed app misses its
  /// alarms. They were previously disarmed in silence, which is what turns a
  /// missed alarm into lost trust.
  void _reportMissedAlarms(AlarmSchedulerService service) {
    final missed = service.missedAlarms;
    if (missed.isEmpty) return;
    // Scheduled out of build: showing a snackbar is a side effect.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final still = service.missedAlarms;
      if (still.isEmpty) return;
      service.acknowledgeMissedAlarms();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.surfaceLight,
          duration: const Duration(seconds: 8),
          content: Text(AppStrings.missedAlarms(still.map((a) => a.title))),
        ),
      );
    });
  }

  Future<void> _toggleFocusMode() async {
    setState(() {
      _isFocusMode = !_isFocusMode;
    });

    if (!kIsWeb &&
        (Platform.isWindows || Platform.isMacOS || Platform.isLinux)) {
      if (_isFocusMode) {
        await windowManager.setAlwaysOnTop(true);
        await windowManager.setSize(const Size(320, 200));
        await windowManager.setAlignment(Alignment.topRight);
      } else {
        await windowManager.setAlwaysOnTop(false);
        await windowManager.setSize(const Size(1200, 800));
        await windowManager.center();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // The ringing overlay sits above everything (including focus mode) so an
    // alarm can always be dismissed no matter where the user is.
    final alarmService = context.watch<AlarmSchedulerService>();
    final ringing = alarmService.ringing;
    final rung = alarmService.rung;
    _reportMissedAlarms(alarmService);
    return Stack(
      children: [
        _buildMain(context),
        // What the OS ringer is ringing (Android, iOS): Stop and Snooze go
        // back to it, so the sound stops wherever it is playing.
        if (rung != null)
          _AlarmRingingOverlay(
            key: const Key('alarm-ringing'),
            kind: rung.kind,
            title: rung.title,
            body: rung.body,
            when: rung.originalFireAt,
            onDismiss: () => context.read<AlarmSchedulerService>().stopRung(),
            onSnooze: rung.snoozable
                ? () => context.read<AlarmSchedulerService>().snoozeRung()
                : null,
          )
        // The in-process path, where nothing can ring with the OS (desktop).
        else if (ringing != null)
          _AlarmRingingOverlay(
            key: const Key('alarm-ringing'),
            kind: ScheduledNotificationKind.alarm,
            title: ringing.title,
            body: ringing.description,
            when: ringing.scheduledAt,
            soundFailure: alarmService.soundFailure,
            onDismiss: () => context.read<AlarmSchedulerService>().dismiss(),
          ),
      ],
    );
  }

  Widget _buildMain(BuildContext context) {
    if (_isFocusMode) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: FocusHudWidget(onExit: _toggleFocusMode),
      );
    }

    final isDesktop = MediaQuery.of(context).size.width > 800;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Row(
        children: [
          if (isDesktop)
            _DesktopSidebar(
              currentIndex: _currentIndex,
              onSelect: (idx) => setState(() => _currentIndex = idx),
              onToggleFocus: _toggleFocusMode,
            ),
          Expanded(
            child: SafeArea(
              // IndexedStack keeps every tab alive so per-screen state
              // (selected task, view mode, sub-tabs, search queries) survives
              // navigation. Trades the switch animation for state retention,
              // which is the standard pattern for primary navigation.
              child: IndexedStack(
                index: _currentIndex,
                children: [
                  for (final tab in appFeatureTabs) tab.screen,
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: isDesktop
          ? null
          : ClipRRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                child: Container(
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: Colors.white10)),
                    color: Color(0xCC0F172A), // background at 80%
                  ),
                  child: BottomNavigationBar(
                    backgroundColor: Colors.transparent,
                    elevation: 0,
                    currentIndex: _currentIndex,
                    onTap: (idx) => setState(() => _currentIndex = idx),
                    // accentText, not neonBlue: neonBlue is 2.8:1 on this
                    // bar, too dim for a 12px label (AA needs 4.5).
                    selectedItemColor: AppColors.accentText,
                    unselectedItemColor: AppColors.textSecondary,
                    showSelectedLabels: true,
                    showUnselectedLabels: true,
                    type: BottomNavigationBarType.fixed,
                    selectedFontSize: 12,
                    unselectedFontSize: 12,
                    items: [
                      for (final tab in appFeatureTabs)
                        BottomNavigationBarItem(
                          icon: Icon(tab.icon),
                          activeIcon: _ActiveNavIcon(icon: tab.icon),
                          label: tab.compactLabel,
                        ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

// ─── Alarm ringing overlay ──────────────────────
class _AlarmRingingOverlay extends StatelessWidget {
  final ScheduledNotificationKind kind;
  final String title;
  final String body;
  final DateTime? when;

  /// Null where snoozing makes no sense: a finished timer, or the desktop
  /// path, which has nothing to re-arm.
  final VoidCallback? onSnooze;

  /// Why the alarm made no sound, or null if it played.
  ///
  /// Shown explicitly, because a silent alarm is otherwise indistinguishable
  /// from a muted device — and the reason decides whether the user can do
  /// anything about it.
  final SoundFailure? soundFailure;
  final VoidCallback onDismiss;

  const _AlarmRingingOverlay({
    super.key,
    required this.kind,
    required this.title,
    required this.body,
    required this.onDismiss,
    this.when,
    this.onSnooze,
    this.soundFailure,
  });

  IconData get _icon => switch (kind) {
        ScheduledNotificationKind.timer => Icons.timer_rounded,
        ScheduledNotificationKind.reminder => Icons.event_available_rounded,
        ScheduledNotificationKind.reminderEnd => Icons.flag_rounded,
        ScheduledNotificationKind.calendarEvent ||
        ScheduledNotificationKind.calendarEventEnd =>
          Icons.event_rounded,
        _ => Icons.alarm_rounded,
      };

  String get _soundMessage => switch (soundFailure) {
        SoundFailure.fileMissing =>
          "Sound couldn't be played — the file may have moved.",
        // Not the user's problem to fix, so it is not phrased as though it is.
        SoundFailure.unsupportedPlatform =>
          'Alarm sound is not supported on this platform.',
        SoundFailure.playbackFailed => "Sound couldn't be played.",
        null => '',
      };

  @override
  Widget build(BuildContext context) {
    final scheduled = when;
    return Material(
      color: Colors.black.withValues(alpha: 0.75),
      child: Center(
        child: Container(
          margin: const EdgeInsets.all(AppSpacing.lg),
          padding: const EdgeInsets.all(AppSpacing.xl),
          constraints: const BoxConstraints(maxWidth: 380),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.xl),
            border: Border.all(
              color: AppColors.neonBlue.withValues(alpha: 0.4),
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.neonBlue.withValues(alpha: 0.3),
                blurRadius: 40,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _icon,
                color: AppColors.neonBlue,
                size: 56,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                title,
                style: AppTextStyles.heading3,
                textAlign: TextAlign.center,
              ),
              if (body.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  body,
                  style: AppTextStyles.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
              if (scheduled != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  DateFormat('EEE, MMM d • HH:mm').format(scheduled),
                  style: AppTextStyles.bodySmall
                      .copyWith(color: AppColors.textSecondary),
                ),
              ],
              if (soundFailure != null) ...[
                const SizedBox(height: AppSpacing.md),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.volume_off_rounded,
                      color: Colors.orangeAccent,
                      size: 16,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        _soundMessage,
                        style: AppTextStyles.bodySmall
                            .copyWith(color: Colors.orangeAccent),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.neonBlue,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                ),
                onPressed: onDismiss,
                child: Text(
                  onSnooze == null ? 'DISMISS' : 'STOP',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              if (onSnooze != null) ...[
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton(
                  key: const Key('alarm-snooze'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                  ),
                  onPressed: onSnooze,
                  child: Text(
                    'Snooze ${snoozeDuration.inMinutes} min',
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Desktop Sidebar ────────────────────────────
class _DesktopSidebar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onToggleFocus;

  const _DesktopSidebar({
    required this.currentIndex,
    required this.onSelect,
    required this.onToggleFocus,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 250,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(right: BorderSide(color: Colors.white10)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 40),
          // Branding
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    gradient: AppGradients.primaryBlue,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: const Icon(
                    Icons.access_time_filled,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'CHRONOS',
                  style: AppTextStyles.heading3
                      .copyWith(letterSpacing: 1.2, fontSize: 18),
                ),
              ],
            ),
          ),
          const SizedBox(height: 40),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.neonBlue.withValues(alpha: 0.1),
                foregroundColor: AppColors.neonCyan,
                minimumSize: const Size(double.infinity, 44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                side: BorderSide(
                  color: AppColors.neonBlue.withValues(alpha: 0.3),
                ),
              ),
              onPressed: onToggleFocus,
              icon: const Icon(Icons.bolt, size: 18),
              label: const Text('Enter Focus HUD'),
            ),
          ),
          const SizedBox(height: 20),
          for (var i = 0; i < appFeatureTabs.length; i++)
            _SidebarItem(
              index: i,
              icon: appFeatureTabs[i].icon,
              label: appFeatureTabs[i].label,
              isSelected: currentIndex == i,
              onTap: () => onSelect(i),
            ),
          const Spacer(),
          // Footer
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Text(
              'Chronos v1.0',
              style: AppTextStyles.bodySmall
                  .copyWith(color: AppColors.textTertiary),
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarItem extends StatefulWidget {
  final int index;
  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _SidebarItem({
    required this.index,
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<_SidebarItem> createState() => _SidebarItemState();
}

class _SidebarItemState extends State<_SidebarItem> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final isActive = widget.isSelected;
    final showHighlight = isActive || _isHovered;

    return Semantics(
      button: true,
      selected: isActive,
      label: widget.label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          onHover: (hovering) => setState(() => _isHovered = hovering),
          borderRadius: BorderRadius.circular(AppRadius.md),
          focusColor: AppColors.neonBlue.withValues(alpha: 0.12),
          child: AnimatedContainer(
            duration: context.motion(AppAnimDurations.fast),
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: showHighlight
                  ? AppColors.neonBlue.withValues(alpha: isActive ? 0.15 : 0.08)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              children: [
                // Active indicator bar
                AnimatedContainer(
                  duration: context.motion(AppAnimDurations.fast),
                  width: 3,
                  height: isActive ? 24 : 0,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [AppColors.neonCyan, AppColors.neonPurple],
                    ),
                    borderRadius: BorderRadius.circular(2),
                    boxShadow: AppShadows.neonGlow(
                      AppColors.neonBlue,
                      intensity: 0.5,
                    ),
                  ),
                ),
                SizedBox(width: isActive ? 12 : 0),
                Icon(
                  widget.icon,
                  color: isActive
                      ? AppColors.accentText
                      : (_isHovered ? Colors.white70 : AppColors.textSecondary),
                  size: 20,
                ),
                const SizedBox(width: 12),
                Text(
                  widget.label,
                  style: TextStyle(
                    color: isActive
                        ? Colors.white
                        : (_isHovered
                            ? Colors.white70
                            : AppColors.textSecondary),
                    fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The selected tab's icon in the bottom bar: on a soft gradient pill with a
/// glow, so where you are reads at a glance. The colour comes from the bar's
/// selectedItemColor via IconTheme.
class _ActiveNavIcon extends StatelessWidget {
  const _ActiveNavIcon({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        gradient: LinearGradient(
          colors: [
            AppColors.neonBlue.withValues(alpha: 0.35),
            AppColors.neonPurple.withValues(alpha: 0.25),
          ],
        ),
        border: Border.all(color: AppColors.accentText.withValues(alpha: 0.4)),
        boxShadow: AppShadows.neonGlow(AppColors.neonBlue, intensity: 0.3),
      ),
      child: Icon(icon),
    );
  }
}
