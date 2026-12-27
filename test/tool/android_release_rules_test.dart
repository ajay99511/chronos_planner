import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The R8 rules a release build needs and `flutter test` cannot exercise.
///
/// Debug builds are not shrunk, so a missing keep rule shows only on a
/// release build on a phone. On 2026-12-26 that is how receipt OCR broke:
/// R8 stripped the constructors ML Kit finds by reflection, and every photo
/// and scanned PDF failed on the owner's phone while Windows (no OCR)
/// worked. This pins the rules so removing one fails here, not on a device.
void main() {
  final rules = File('android/app/proguard-rules.pro').readAsStringSync();

  test('ML Kit components survive shrinking', () {
    for (final rule in [
      '-keep class com.google.mlkit.** { *; }',
      '-keep class com.google.android.gms.internal.mlkit_vision_text_common.** '
          '{ *; }',
      '-keep class * implements com.google.firebase.components.ComponentRegistrar '
          '{ <init>(); }',
    ]) {
      expect(rules, contains(rule));
    }
  });

  test('the unused ML Kit scripts are still only warnings', () {
    for (final script in ['chinese', 'devanagari', 'japanese', 'korean']) {
      expect(
        rules,
        contains('-dontwarn com.google.mlkit.vision.text.$script.**'),
      );
    }
  });
}
