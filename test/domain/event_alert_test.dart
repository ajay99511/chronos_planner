import 'package:flutter_test/flutter_test.dart';

import 'package:chronosky/domain/event_alert.dart';
import 'package:chronosky/domain/reminder_lead.dart';
import 'package:chronosky/domain/reminder_style.dart';

void main() {
  test('round-trips through JSON', () {
    const alert = EventAlert(
      enabled: true,
      leadMinutes: 30,
      style: ReminderStyle.ring,
      sound: 'songs/wake.mp3',
    );
    expect(EventAlert.fromJson(alert.toJson()), alert);
    expect(alert.rings, isTrue);
  });

  test('anything unreadable is off, never a ring', () {
    expect(EventAlert.fromJson(null), EventAlert.off);
    expect(EventAlert.fromJson('nonsense'), EventAlert.off);
    expect(
      EventAlert.fromJson({'on': 'yes', 'style': 'ring'}).enabled,
      isFalse,
    );
  });

  test('an impossible lead falls back to the default', () {
    final alert = EventAlert.fromJson({'on': true, 'lead': 99999});
    expect(alert.leadMinutes, defaultReminderLeadMinutes);
    expect(alert.style, ReminderStyle.notify);
  });
}
