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
  });

  /// No alert. The default for every calendar: the calendar app already
  /// notifies, so Chronos adds one only when asked.
  static const EventAlert off = EventAlert(enabled: false);

  final bool enabled;

  /// Minutes before the event starts.
  final int leadMinutes;
  final ReminderStyle style;

  /// Song to ring, as stored by `AudioStore`; empty for the app's default.
  final String sound;

  bool get rings => enabled && style == ReminderStyle.ring;

  EventAlert copyWith({
    bool? enabled,
    int? leadMinutes,
    ReminderStyle? style,
    String? sound,
  }) =>
      EventAlert(
        enabled: enabled ?? this.enabled,
        leadMinutes: leadMinutes ?? this.leadMinutes,
        style: style ?? this.style,
        sound: sound ?? this.sound,
      );

  Map<String, Object> toJson() => {
        'on': enabled,
        'lead': leadMinutes,
        'style': style.name,
        if (sound.isNotEmpty) 'sound': sound,
      };

  /// Reads what [toJson] wrote. Anything unreadable is off: a corrupt
  /// preference must never make a meeting ring.
  static EventAlert fromJson(Object? json) {
    if (json is! Map) return off;
    final on = json['on'];
    final lead = json['lead'];
    final sound = json['sound'];
    return EventAlert(
      enabled: on == true,
      leadMinutes: lead is int && isValidReminderLead(lead)
          ? lead
          : defaultReminderLeadMinutes,
      style: ReminderStyle.fromName(json['style'] as String?),
      sound: sound is String ? sound : '',
    );
  }

  @override
  bool operator ==(Object other) =>
      other is EventAlert &&
      other.enabled == enabled &&
      other.leadMinutes == leadMinutes &&
      other.style == style &&
      other.sound == sound;

  @override
  int get hashCode => Object.hash(enabled, leadMinutes, style, sound);

  @override
  String toString() =>
      enabled ? 'EventAlert(${style.name} ${leadMinutes}m)' : 'EventAlert(off)';
}
