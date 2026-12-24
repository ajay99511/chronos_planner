import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/design_system/strings.dart';
import 'package:chronosky/domain/event_alert.dart';
import 'package:chronosky/features/calendars/services/device_calendars.dart';
import 'package:chronosky/features/calendars/state/phone_calendars_provider.dart';
import 'package:chronosky/features/schedule/ui/calendar_event_sheet.dart';

/// Turns the phone's calendars on or off for the schedule, and picks which
/// ones show, grouped by account. The settings section frames it.
class PhoneCalendarsControl extends StatelessWidget {
  const PhoneCalendarsControl({super.key});

  Future<void> _connect(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final provider = context.read<PhoneCalendarsProvider>();
    final access = await provider.connect();
    if (access == CalendarAccess.granted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          access == CalendarAccess.denied
              ? 'Calendar access is off for Chronos. Turn it on in Settings.'
              : 'Chronos needs calendar access to show your events.',
        ),
        action: access == CalendarAccess.denied
            ? SnackBarAction(
                label: 'Settings',
                onPressed: provider.openSettings,
              )
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PhoneCalendarsProvider>();
    final secondary =
        AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary);

    if (provider.access == CalendarAccess.unavailable) {
      return Text(
        'Phone calendars can be shown on Android and iPhone.',
        style: secondary,
      );
    }

    if (!provider.enabled) {
      return Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          key: const Key('calendars-connect'),
          onPressed: provider.busy ? null : () => _connect(context),
          icon: const Icon(Icons.event_available_outlined, size: 18),
          label: const Text('Show my calendars'),
          style: _buttonStyle,
        ),
      );
    }

    if (provider.access == CalendarAccess.denied ||
        provider.access == CalendarAccess.notAsked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Calendar access is off for Chronos, so no events show.',
            style: secondary,
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            children: [
              OutlinedButton(
                key: const Key('calendars-allow'),
                onPressed: () => provider.access == CalendarAccess.denied
                    ? provider.openSettings()
                    : _connect(context),
                style: _buttonStyle,
                child: Text(
                  provider.access == CalendarAccess.denied
                      ? 'Open Settings'
                      : 'Allow access',
                ),
              ),
              TextButton(
                onPressed: provider.disconnect,
                child: const Text('Stop showing calendars'),
              ),
            ],
          ),
        ],
      );
    }

    final byAccount = provider.calendarsByAccount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (provider.error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Text(
              provider.error!,
              style:
                  AppTextStyles.bodySmall.copyWith(color: Colors.orangeAccent),
            ),
          ),
        if (byAccount.isEmpty)
          Text(
            provider.busy ? 'Reading your calendars…' : 'No calendars found.',
            style: secondary,
          ),
        // Transparent Material so the switches' ink shows on the card.
        Material(
          color: Colors.transparent,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final MapEntry(key: account, value: calendars)
                  in byAccount.entries) ...[
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: Text(
                    account.isEmpty ? 'On this phone' : account,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.label
                        .copyWith(color: AppColors.textPrimary),
                  ),
                ),
                for (final calendar in calendars)
                  _CalendarRow(calendar: calendar, provider: provider),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'To add another Google account, add it in your phone\'s Settings '
          '→ Accounts; its calendars appear here.',
          style: secondary,
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            key: const Key('calendars-disconnect'),
            onPressed: provider.disconnect,
            child: const Text('Stop showing calendars'),
          ),
        ),
      ],
    );
  }

  static final ButtonStyle _buttonStyle = OutlinedButton.styleFrom(
    foregroundColor: AppColors.accentText,
    side: BorderSide(color: AppColors.neonBlue.withValues(alpha: 0.4)),
  );
}

/// "Rings 10 minutes before", "Notifies at start and at end",
/// "Notifies 5 minutes before the end", "No reminder".
String alertSummary(EventAlert alert) {
  if (!alert.anyOn) return 'No reminder';
  final parts = [
    if (alert.enabled)
      AppStrings.reminderLeadLabel(alert.leadMinutes).toLowerCase(),
    if (alert.endEnabled)
      alert.endLeadMinutes == 0
          ? 'at end'
          : '${AppStrings.reminderLeadLabel(alert.endLeadMinutes).toLowerCase()} '
              'the end',
  ];
  return '${alert.rings ? 'Rings' : 'Notifies'} ${parts.join(' and ')}';
}

/// One calendar: shown or not, and the reminder its events get by default.
class _CalendarRow extends StatelessWidget {
  const _CalendarRow({required this.calendar, required this.provider});

  final PhoneCalendar calendar;
  final PhoneCalendarsProvider provider;

  @override
  Widget build(BuildContext context) {
    final visible = provider.isVisible(calendar);
    final alert = provider.calendarAlert(calendar);
    return Row(
      children: [
        Icon(
          Icons.circle,
          size: 12,
          color: calendar.color ?? AppColors.neonCyan,
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                calendar.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.body.copyWith(fontSize: 14),
              ),
              if (visible)
                Text(
                  alertSummary(alert),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: alert.anyOn
                        ? AppColors.accentText
                        : AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
            ],
          ),
        ),
        if (visible)
          IconButton(
            key: Key('calendar-alert-${calendar.id}'),
            tooltip: 'Reminder for ${calendar.name} events',
            onPressed: () => _editAlert(context),
            icon: Icon(
              alert.anyOn
                  ? (alert.rings
                      ? Icons.alarm_rounded
                      : Icons.notifications_active_rounded)
                  : Icons.notifications_none_rounded,
              color:
                  alert.anyOn ? AppColors.accentText : AppColors.textSecondary,
            ),
          ),
        Semantics(
          label: 'Show ${calendar.name}',
          child: Switch(
            key: Key('calendar-${calendar.id}'),
            value: visible,
            onChanged: (v) => provider.setVisible(calendar, v),
          ),
        ),
      ],
    );
  }

  void _editAlert(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => _CalendarAlertSheet(
        calendar: calendar,
        provider: provider,
      ),
    );
  }
}

/// A calendar's default reminder, applied to every event on it that has
/// none of its own.
class _CalendarAlertSheet extends StatefulWidget {
  const _CalendarAlertSheet({required this.calendar, required this.provider});

  final PhoneCalendar calendar;
  final PhoneCalendarsProvider provider;

  @override
  State<_CalendarAlertSheet> createState() => _CalendarAlertSheetState();
}

class _CalendarAlertSheetState extends State<_CalendarAlertSheet> {
  late EventAlert _alert = widget.provider.calendarAlert(widget.calendar);

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.calendar.name,
              style:
                  AppTextStyles.heading3.copyWith(color: AppColors.textPrimary),
            ),
            const SizedBox(height: 4),
            Text(
              'Every timed event on this calendar gets this reminder, '
              'unless you set one on the event itself.',
              style: AppTextStyles.bodySmall
                  .copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: AppSpacing.lg),
            EventAlertEditor(
              alert: _alert,
              title: 'Default reminder',
              onChanged: (alert) {
                setState(() => _alert = alert);
                widget.provider.setCalendarAlert(widget.calendar, alert);
              },
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Reminders are set for the next three weeks and refreshed '
              'whenever you open Chronos. An event added or moved in '
              'another app is picked up the next time you open it.',
              style: AppTextStyles.bodySmall
                  .copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Done'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
