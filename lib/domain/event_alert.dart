import 'package:flutter/foundation.dart';

import 'package:chronosky/domain/reminder_lead.dart';
import 'package:chronosky/domain/reminder_style.dart';

/// How a phone-calendar event alerts: off, or a notification or a ring a
/// lead time before it starts (ADR 0020, amendment 2026-12-23).
///
/// The same choices a task's reminder offers, so a meeting and a time block
/// are reminded about in the same words. Stored as JSON in preferences, per
/// calendar (its default) and per event (an override).
@immutable
class EventAlert {
  const EventAlert({
    required this.enabled,
    this.leadMinutes = defaultReminderLeadMinutes,
    this.style = ReminderStyle.notify,
    this.sound = '',
    this.endEnabled = false,
    this.endLeadMinutes = 0,
  });

  /// No alert. The default for every calendar: the calendar app already
  /// notifies, so Chronos adds one only when asked.
  static const EventAlert off = EventAlert(enabled: false);

  /// Whether to alert before the event starts.
  final bool enabled;

  /// Minutes before the event starts.
  final int leadMinutes;

  /// Whether to alert before the event ends, independently of [enabled].
  /// [style] and [sound] serve both.
  final bool endEnabled;

  /// Minutes before the event ends; 0 is "when it ends".
  final int endLeadMinutes;

  /// Whether either alert is on.
  bool get anyOn => enabled || endEnabled;
  final ReminderStyle style;

  /// Song to ring, as stored by `AudioStore`; empty for the app's default.
  final String sound;

  bool get rings => anyOn && style == ReminderStyle.ring;

  EventAlert copyWith({
    bool? enabled,
    int? leadMinutes,
    ReminderStyle? style,
    String? sound,
    bool? endEnabled,
    int? endLeadMinutes,
  }) =>
      EventAlert(
        enabled: enabled ?? this.enabled,
        leadMinutes: leadMinutes ?? this.leadMinutes,
        style: style ?? this.style,
        sound: sound ?? this.sound,
        endEnabled: endEnabled ?? this.endEnabled,
        endLeadMinutes: endLeadMinutes ?? this.endLeadMinutes,
      );

  Map<String, Object> toJson() => {
        'on': enabled,
        'lead': leadMinutes,
        'style': style.name,
        if (sound.isNotEmpty) 'sound': sound,
        if (endEnabled) 'end_on': true,
        if (endLeadMinutes != 0) 'end_lead': endLeadMinutes,
      };

  /// Reads what [toJson] wrote. Anything unreadable is off: a corrupt
  /// preference must never make a meeting ring.
  static EventAlert fromJson(Object? json) {
    if (json is! Map) return off;
    final on = json['on'];
    final lead = json['lead'];
    final sound = json['sound'];
    final endLead = json['end_lead'];
    return EventAlert(
      enabled: on == true,
      leadMinutes: lead is int && isValidReminderLead(lead)
          ? lead
          : defaultReminderLeadMinutes,
      style: ReminderStyle.fromName(json['style'] as String?),
      sound: sound is String ? sound : '',
      endEnabled: json['end_on'] == true,
      endLeadMinutes:
          endLead is int && isValidReminderLead(endLead) ? endLead : 0,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is EventAlert &&
      other.enabled == enabled &&
      other.leadMinutes == leadMinutes &&
      other.style == style &&
      other.sound == sound &&
      other.endEnabled == endEnabled &&
      other.endLeadMinutes == endLeadMinutes;

  @override
  int get hashCode => Object.hash(
      enabled, leadMinutes, style, sound, endEnabled, endLeadMinutes,);

  @override
  String toString() => anyOn
      ? 'EventAlert(${style.name}'
          '${enabled ? ' start-${leadMinutes}m' : ''}'
          '${endEnabled ? ' end-${endLeadMinutes}m' : ''})'
      : 'EventAlert(off)';
}
