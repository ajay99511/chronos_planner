import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:chronosky/features/alarm_audio/ui/default_ring_sound_control.dart';
import 'package:chronosky/features/calendars/ui/phone_calendars_control.dart';
import 'package:chronosky/features/diagnostics/ui/diagnostics_control.dart';
import 'package:chronosky/features/notifications/services/notification_coordinator.dart';
import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/domain/reminder_lead.dart';
import 'package:chronosky/domain/reminder_tone.dart';
import 'package:chronosky/features/settings/state/settings_provider.dart';
import 'package:chronosky/design_system/strings.dart';
import 'package:chronosky/features/notifications/ui/notification_permission_banner.dart';

/// The app's settings: reminder sound, ring sound, calendars, reminder
/// default, sample content, and diagnostics.
///
/// Deliberately small. Each row here exists because the setting cannot
/// sensibly live anywhere else — a reminder tone is global by nature, the
/// default lead time is the starting point for every new reminder, and the
/// demo switch governs content across two tabs at once. Anything that belongs
/// on the thing it affects stays on the thing it affects: a task's own
/// reminder is set on the task.
///
/// A column of sections rather than a screen, so the Profile tab can place it
/// under the insights summary without either one owning the other's scroll
/// view. The caller provides the scrolling: at 320px with a large text scale
/// these rows exceed the viewport, and this is exactly the content where the
/// text scale is likely to be large.
class SettingsSections extends StatelessWidget {
  const SettingsSections({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NotificationPermissionBanner(
          message: 'Notifications are off — reminders will not arrive.',
        ),
        _ReminderToneSection(),
        SizedBox(height: AppSpacing.lg),
        _RingSoundSection(),
        SizedBox(height: AppSpacing.lg),
        _CalendarsSection(),
        SizedBox(height: AppSpacing.lg),
        _DefaultLeadSection(),
        SizedBox(height: AppSpacing.lg),
        _DemoDataSection(),
        SizedBox(height: AppSpacing.lg),
        _DiagnosticsSection(),
      ],
    );
  }
}

/// A titled card, so every section reads the same way.
class _Section extends StatelessWidget {
  const _Section({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.child,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(
        AppResponsive.isTiny(context) ? AppSpacing.md : AppSpacing.lg,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: AppColors.neonBlue),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.label.copyWith(
                    color: AppColors.accentText,
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            subtitle,
            style: AppTextStyles.bodySmall
                .copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.md),
          child,
        ],
      ),
    );
  }
}

/// The phone's calendars — every account on it — shown on the schedule.
class _CalendarsSection extends StatelessWidget {
  const _CalendarsSection();

  @override
  Widget build(BuildContext context) {
    return const _Section(
      icon: Icons.calendar_month_outlined,
      title: 'Calendars',
      subtitle: 'Show events from the calendars on this phone, including '
          'every Google account added to it, on your schedule. Read-only; '
          'nothing leaves the phone.',
      child: PhoneCalendarsControl(),
    );
  }
}

/// Recent problems, for a bug report. Last: it is for when something is
/// wrong, not something to set.
class _DiagnosticsSection extends StatelessWidget {
  const _DiagnosticsSection();

  @override
  Widget build(BuildContext context) {
    return const _Section(
      icon: Icons.bug_report_outlined,
      title: 'Diagnostics',
      subtitle: 'If something goes wrong, Chronos notes it here. Copy it '
          'into your message when you report a problem. It stays on this '
          'phone unless you paste it somewhere.',
      child: DiagnosticsControl(),
    );
  }
}

/// The app-wide default for everything that rings until stopped.
class _RingSoundSection extends StatelessWidget {
  const _RingSoundSection();

  @override
  Widget build(BuildContext context) {
    return const _Section(
      icon: Icons.alarm_rounded,
      title: 'Ring sound',
      subtitle: 'Alarms, timers and reminders set to Ring play this, unless '
          'you picked a song for that one item.',
      child: DefaultRingSoundControl(),
    );
  }
}

class _ReminderToneSection extends StatelessWidget {
  const _ReminderToneSection();

  /// Plays the chosen tone by posting a real reminder.
  ///
  /// There is no way to make the sound audible from inside the app: a
  /// channel's sound belongs to the operating system, and the tone files are
  /// Android raw resources Flutter cannot read. Posting a notification is
  /// therefore both the only option and the most useful one — it proves
  /// permission, the channel and the sound all work.
  Future<void> _play(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final delivered =
        await context.read<NotificationCoordinator>().previewReminderTone();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          delivered
              ? 'Sent a test reminder. If you hear nothing, check your '
                  'notification volume and Do Not Disturb.'
              : 'Notifications are off, so the test could not be delivered.',
        ),
        duration: const Duration(seconds: 5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final coordinator = context.watch<NotificationCoordinator>();
    final selected = coordinator.reminderTone;

    return _Section(
      icon: Icons.music_note_rounded,
      title: 'Reminder sound',
      subtitle: 'For task reminders and return or warranty deadlines. The '
          'bundled tones ring for ten seconds and stop. Anything set to Ring '
          'uses the ring sound below.',
      // RadioGroup rather than per-tile onChanged, which is deprecated: the
      // group owns the selection and the tiles only declare their value.
      child: RadioGroup<ReminderTone>(
        groupValue: selected,
        onChanged: (chosen) {
          if (chosen != null) coordinator.setReminderTone(chosen);
        },
        // Transparent Material around the tiles. A ListTile paints its ripple
        // on the nearest Material ancestor, and the section card is a
        // DecoratedBox with a background — so without this the tap feedback
        // would be painted underneath the card and never seen. Flutter
        // asserts on exactly this, which the responsive gate surfaced.
        child: Material(
          color: Colors.transparent,
          child: Column(
            children: [
              for (final tone in ReminderTone.values)
                RadioListTile<ReminderTone>(
                  value: tone,
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  activeColor: AppColors.neonBlue,
                  title: Text(
                    tone.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.body.copyWith(fontSize: 14),
                  ),
                  subtitle: Text(
                    tone.description,
                    style: AppTextStyles.bodySmall
                        .copyWith(color: AppColors.textSecondary, fontSize: 12),
                  ),
                ),
              // Not a per-row play button: the sound comes from the channel the
              // *chosen* tone owns, so what can be heard is the current
              // selection, not an arbitrary row.
              const SizedBox(height: AppSpacing.sm),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: () => _play(context),
                  icon: const Icon(Icons.volume_up_rounded, size: 18),
                  label: const Text('Hear it'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.accentText,
                    side: BorderSide(
                      color: AppColors.neonBlue.withValues(alpha: 0.4),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DefaultLeadSection extends StatelessWidget {
  const _DefaultLeadSection();

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();

    return _Section(
      icon: Icons.timer_outlined,
      title: 'Default reminder time',
      subtitle: 'Where a newly switched-on reminder starts. Changing it does '
          'not alter reminders you have already set.',
      child: Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          for (final minutes in reminderLeadChoices)
            ChoiceChip(
              label: Text(
                AppStrings.reminderLeadLabel(minutes),
                style: const TextStyle(fontSize: 12),
              ),
              selected: settings.defaultLeadMinutes == minutes,
              onSelected: (chosen) {
                if (chosen) settings.setDefaultLeadMinutes(minutes);
              },
            ),
        ],
      ),
    );
  }
}

class _DemoDataSection extends StatelessWidget {
  const _DemoDataSection();

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();

    return _Section(
      icon: Icons.science_outlined,
      title: 'Sample content',
      subtitle: 'Shows the starter plans, the sample notes, timers, alarms '
          'and checklists, and the sample purchases. Switching this off '
          'hides them — nothing is '
          'deleted, and your own items are never affected.',
      trailing: Semantics(
        label: settings.demoVisible
            ? 'Sample content shown'
            : 'Sample content hidden',
        child: Switch(
          value: settings.demoVisible,
          onChanged: settings.loaded ? settings.setDemoVisible : null,
        ),
      ),
      child: Row(
        children: [
          Icon(
            settings.demoVisible
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
            size: 16,
            color: AppColors.textSecondary,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              settings.demoVisible
                  ? 'Samples are listed alongside your own items.'
                  : 'Only your own items are listed.',
              style: AppTextStyles.bodySmall
                  .copyWith(color: AppColors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}
