import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/features/calendars/services/device_calendars.dart';
import 'package:chronosky/features/calendars/state/phone_calendars_provider.dart';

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
                  SwitchListTile(
                    key: Key('calendar-${calendar.id}'),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: provider.isVisible(calendar),
                    onChanged: (v) => provider.setVisible(calendar, v),
                    secondary: Icon(
                      Icons.circle,
                      size: 12,
                      color: calendar.color ?? AppColors.neonCyan,
                    ),
                    title: Text(
                      calendar.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.body.copyWith(fontSize: 14),
                    ),
                  ),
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
