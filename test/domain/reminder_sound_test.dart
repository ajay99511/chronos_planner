import 'package:flutter_test/flutter_test.dart';

import 'package:chronosky/domain/reminder_sound.dart';
import 'package:chronosky/domain/reminder_tone.dart';

void main() {
  const chosen = ReminderSound.custom(
    uri: 'content://media/internal/audio/media/42',
    name: 'Bell',
  );

  test('a tone is stored by its name, as before chosen sounds existed', () {
    const sound = ReminderSound.tone(ReminderTone.marimba);
    expect(sound.encode(), 'marimba');
    expect(ReminderSound.decode('marimba'), sound);
  });

  test('a chosen sound round-trips', () {
    expect(ReminderSound.decode(chosen.encode()), chosen);
    expect(chosen.isCustom, isTrue);
    expect(chosen.label, 'Bell');
    expect(chosen.ringsForTenSeconds, isFalse);
  });

  test('anything unreadable falls back to the default tone', () {
    expect(ReminderSound.decode(null), ReminderSound.fallback);
    expect(ReminderSound.decode('didgeridoo'), ReminderSound.fallback);
    expect(ReminderSound.decode('custom:not json'), ReminderSound.fallback);
    expect(ReminderSound.decode('custom:{"uri":""}'), ReminderSound.fallback);
  });

  test('each chosen sound has its own stable channel suffix', () {
    expect(
      chosen.channelSuffix,
      const ReminderSound.custom(
              uri: 'content://media/internal/audio/media/42', name: 'x',)
          .channelSuffix,
      reason: 'the name does not change the channel',
    );
    expect(
      chosen.channelSuffix,
      isNot(
        const ReminderSound.custom(uri: 'content://other', name: 'Bell')
            .channelSuffix,
      ),
    );
    expect(
      const ReminderSound.tone(ReminderTone.chime).channelSuffix,
      ReminderTone.chime.channelSuffix,
    );
  });
}
