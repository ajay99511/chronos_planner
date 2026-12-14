import 'package:chronosky/core/result.dart';
import 'package:chronosky/core/logger.dart';
import 'package:chronosky/features/purchases/services/purchase_reminders.dart';
import 'package:chronosky/features/purchases/data/purchase_model.dart';
import 'package:chronosky/features/purchases/data/demo_purchases.dart';
import 'package:chronosky/features/purchases/data/store_presets.dart';
import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/features/settings/state/settings_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/fake_purchase_repository.dart';
import '../../../helpers/mocks.dart';

void main() {
  final today = CalendarDate(2026, 12, 10);

  group('sample purchases', () {
    test('are flagged, silent and valid', () {
      final samples = demoPurchases(today);
      expect(samples, isNotEmpty);
      for (final p in samples) {
        expect(p.isDemo, isTrue, reason: p.itemName);
        expect(p.remindersEnabled, isFalse, reason: p.itemName);
        expect(
          validatePurchaseFields(
            itemName: p.itemName,
            store: p.store,
            notes: p.notes,
            returnWindowDays: p.returnWindowDays,
            warrantyMonths: p.warrantyMonths,
            returnLeadDays: p.returnLeadDays,
          ),
          isNull,
          reason: p.itemName,
        );
      }
    });

    test('never notify, even with reminders forced on', () {
      final loud = [
        for (final p in demoPurchases(today)) p.copyWith(remindersEnabled: true),
      ];
      expect(purchaseNotifications(loud, DateTime(2026, 12, 10)), isEmpty);
    });

    test('show something live on the day they are seeded', () {
      expect(demoPurchases(today).where((p) => p.isActive(today)), isNotEmpty);
    });

    test('get fresh ids on every call', () {
      final a = demoPurchases(today).map((p) => p.id).toSet();
      final b = demoPurchases(today).map((p) => p.id).toSet();
      expect(a.intersection(b), isEmpty);
    });
  });

  group('seeding', () {
    late FakePurchaseRepository repo;
    late MockPreferenceRepository prefs;
    final stored = <String, String>{};

    setUp(() {
      stored.clear();
      repo = FakePurchaseRepository();
      prefs = MockPreferenceRepository();
      when(() => prefs.get(any())).thenAnswer(
        (inv) async => Success(stored[inv.positionalArguments.first as String]),
      );
      when(() => prefs.set(any(), any())).thenAnswer((inv) async {
        stored[inv.positionalArguments[0] as String] =
            inv.positionalArguments[1] as String;
        return const Success(null);
      });
    });

    Future<void> seed() => seedDemoPurchasesIfNeeded(
          purchaseRepo: repo,
          prefRepo: prefs,
          logger: const NoOpLogger(),
          today: today,
        );

    test('writes the samples once', () async {
      await seed();
      final count = repo.all.length;
      expect(count, demoPurchases(today).length);
      await seed();
      expect(repo.all, hasLength(count));
    });

    test('uses its own key, so upgraded installs still get them', () async {
      // An existing user has the Workspace samples' key set already.
      stored[SettingsProvider.demoSeededPrefKey] = 'true';
      await seed();
      expect(repo.all, isNotEmpty);
      expect(demoPurchasesSeededPrefKey,
          isNot(SettingsProvider.demoSeededPrefKey),);
    });

    test('deleted samples are not given back', () async {
      await seed();
      for (final p in repo.all) {
        await repo.delete(p.id);
      }
      await seed();
      expect(repo.all, isEmpty);
    });

    test('an unreadable flag does not seed, to avoid duplicates', () async {
      when(() => prefs.get(demoPurchasesSeededPrefKey)).thenAnswer(
        (_) async => const Failure(DatabaseFailure('locked')),
      );
      await seed();
      expect(repo.all, isEmpty);
    });
  });

  test('every store preset is a window the model accepts', () {
    for (final preset in usStorePresets) {
      expect(
        preset.returnWindowDays,
        inInclusiveRange(
          PurchaseLimits.minReturnWindowDays,
          PurchaseLimits.maxReturnWindowDays,
        ),
        reason: preset.store,
      );
      expect(preset.caveat, isNotEmpty, reason: preset.store);
    }
  });
}
