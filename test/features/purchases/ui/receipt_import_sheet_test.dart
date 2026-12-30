import 'package:chronosky/design_system/neo_button.dart';
import 'package:chronosky/core/result.dart';
import 'package:chronosky/core/logger.dart';
import 'package:chronosky/features/purchases/services/receipt_capture.dart';
import 'package:chronosky/features/purchases/data/purchase_model.dart';
import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/features/purchases/state/purchase_provider.dart';
import 'package:chronosky/features/purchases/state/store_policy_provider.dart';
import 'package:chronosky/features/purchases/data/store_policy.dart';
import 'package:chronosky/features/settings/state/settings_provider.dart';
import 'package:chronosky/features/purchases/ui/purchases_view.dart';
import 'package:chronosky/features/purchases/ui/receipt_review_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/fake_purchase_repository.dart';
import '../../../helpers/fake_store_policy_repository.dart';
import '../../../helpers/fake_receipt_finding_repository.dart';
import '../../../helpers/mocks.dart';
import '../../../helpers/widget_harness.dart';

/// A capture that answers from a script instead of a camera or file picker.
class _ScriptedCapture implements ReceiptCapture {
  _ScriptedCapture(this.answer);

  Result<String>? Function(ReceiptSource) answer;
  final List<ReceiptSource> asked = [];

  @override
  Set<ReceiptSource> get supported => ReceiptSource.values.toSet();

  @override
  Future<Result<String>?> capture(ReceiptSource source) async {
    asked.add(source);
    return answer(source);
  }
}

const String _amazonEmail = '''
amazon.com
Order #112-4567890-1234567
Ordered on November 28, 2026
Anker Nano Charger 30W USB-C
Quantity: 1
\$19.99
Logitech MX Master 3S Wireless Mouse
Quantity: 2
\$198.00
Order Total: \$233.25
''';

/// An Amazon order page as copied from a browser: one item delivered with a
/// printed return date, one still on its way.
const String _amazonOrderPage = '''
Order placed November 21, 2026 Order # 111-0000001-0000001
Delivered November 24
Package was left in a parcel locker
Rose Gold Watch, Lavender Dial
Sold by: WatchWorldUSA
Return or replace items: Eligible through January 31, 2027
\$39.99
Now arriving tomorrow
USB-C Cable 6ft
Sold by: Anker
\$9.99
''';

/// Receipt import, end to end over an in-memory store: choosing a source,
/// reviewing what was read, and what is saved.
void main() {
  setUpAll(registerCommonFallbacks);

  final today = CalendarDate(2026, 12, 1);

  Future<FakePurchaseRepository> pump(
    WidgetTester tester, {
    ReceiptCapture? capture,
    List<Purchase> purchases = const [],
    FakeStorePolicyRepository? policies,
    FakeReceiptFindingRepository? findings,
  }) async {
    final repo = FakePurchaseRepository(purchases);
    final provider = PurchaseProvider(repo);
    addTearDown(provider.dispose);

    final prefRepo = MockPreferenceRepository();
    final todoRepo = MockTodoRepository();
    final templateRepo = MockTemplateRepository();
    final scheduleRepo = MockScheduleRepository();
    stubTodoRepoEmpty(todoRepo);
    stubScheduleRepoSuccess(scheduleRepo);
    stubTemplateAndPrefsSuccess(templateRepo, prefRepo);
    when(() => prefRepo.get(any()))
        .thenAnswer((_) async => const Success(null));
    when(() => prefRepo.set(any(), any()))
        .thenAnswer((_) async => const Success(null));
    final settings = SettingsProvider(
      prefRepo: prefRepo,
      todoRepo: todoRepo,
      logger: const NoOpLogger(),
    );
    addTearDown(settings.dispose);
    final schedule = scheduleProviderWith(
      scheduleRepo: scheduleRepo,
      templateRepo: templateRepo,
      prefRepo: prefRepo,
    );
    addTearDown(schedule.dispose);

    await pumpWithProviders(
      tester,
      PurchasesView(today: today),
      scheduleProvider: schedule,
      settingsProvider: settings,
      purchaseProvider: provider,
      storePolicyProvider: () {
        final p = StorePolicyProvider(policies ?? FakeStorePolicyRepository());
        addTearDown(p.dispose);
        return p;
      }(),
      findingRepository: findings,
      receiptCapture: capture,
      surfaceSize: const Size(411, 900),
    );
    await tester.pumpAndSettle();
    return repo;
  }

  Future<void> openImport(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('import-receipt')));
    await tester.pumpAndSettle();
  }

  Future<void> pasteAndRead(WidgetTester tester, String text) async {
    await tester.tap(find.byKey(const Key('receipt-source-paste')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('receipt-paste-field')), text);
    await tester.tap(find.byKey(const Key('receipt-paste-read')));
    await tester.pumpAndSettle();
  }

  Future<void> save(WidgetTester tester) async {
    final button = find.byKey(const Key('receipt-save'));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  testWidgets('pasting an order email creates one purchase per item',
      (tester) async {
    final repo = await pump(tester);
    await openImport(tester);
    await pasteAndRead(tester, _amazonEmail);

    expect(find.byType(ReceiptReviewScreen), findsOneWidget);
    expect(find.text('Add 2 items'), findsOneWidget);

    await save(tester);

    expect(find.byType(ReceiptReviewScreen), findsNothing);
    expect(find.text('Added 2 items.'), findsOneWidget);
    final saved = {for (final p in repo.all) p.itemName: p};
    expect(saved.keys, {
      'Anker Nano Charger 30W USB-C',
      'Logitech MX Master 3S Wireless Mouse',
    });
    final mouse = saved['Logitech MX Master 3S Wireless Mouse']!;
    expect(mouse.store, 'Amazon');
    expect(mouse.startDate, CalendarDate(2026, 11, 28));
    expect(mouse.returnWindowDays, 30, reason: "Amazon's typical window");
    expect(mouse.notes, '', reason: 'receipt details have their own fields');
    expect(mouse.orderNumber, '112-4567890-1234567');
    expect(mouse.quantity, 2);
    expect(mouse.priceCents, 19800);
    final charger = saved['Anker Nano Charger 30W USB-C']!;
    expect(charger.receiptId, isNotNull);
    expect(
      charger.receiptId,
      mouse.receiptId,
      reason: 'items from one receipt share its id',
    );
    expect(mouse.remindersEnabled, isTrue);
  });

  testWidgets('an order page keeps each item\'s delivery and return dates',
      (tester) async {
    final repo = await pump(tester);
    await openImport(tester);
    await pasteAndRead(tester, _amazonOrderPage);

    expect(find.textContaining('Return by Jan 31'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('Not delivered yet'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('Not delivered yet'), findsOneWidget);
    expect(
      find.text('1 of 2 items use the last return day printed on the '
          'receipt instead.'),
      findsOneWidget,
    );

    await save(tester);

    final saved = {for (final p in repo.all) p.itemName: p};
    final watch = saved['Rose Gold Watch, Lavender Dial']!;
    expect(watch.startDate, CalendarDate(2026, 11, 24));
    expect(
      watch.startDate.addDays(watch.returnWindowDays!),
      CalendarDate(2027, 1, 31),
      reason: 'the printed last day, not a typical window',
    );
    final cable = saved['USB-C Cable 6ft']!;
    expect(cable.startDate, CalendarDate(2026, 11, 21), reason: 'order date');
    expect(cable.returnWindowDays, 30, reason: "Amazon's typical window");
  });

  testWidgets('a custom window and an unticked item are respected',
      (tester) async {
    final repo = await pump(tester);
    await openImport(tester);
    await pasteAndRead(tester, _amazonEmail);

    await tester.enterText(find.byKey(const Key('receipt-window')), '45');
    await tester.pump();
    expect(
      find.textContaining('Last day to return: Tue, Jan 12, 2027'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.byKey(const Key('receipt-item-0-selected')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('receipt-item-0-selected')));
    await tester.pump();
    expect(find.text('Add 1 item'), findsOneWidget);

    await save(tester);

    expect(repo.all.single.itemName, 'Logitech MX Master 3S Wireless Mouse');
    expect(repo.all.single.returnWindowDays, 45);
  });

  testWidgets('says where each suggestion came from, and what is missing',
      (tester) async {
    await pump(tester);
    await openImport(tester);
    await pasteAndRead(tester, _amazonEmail);

    expect(
      find.textContaining('Typical for Amazon, not from the receipt'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Not on the receipt.'),
      findsOneWidget,
      reason: 'the warranty field',
    );
    expect(
      find.text('Not on this receipt: return policy, warranty.'),
      findsOneWidget,
    );

    // A store with no known policy: the window is a common default, and
    // says so.
    await tester.enterText(find.byKey(const Key('receipt-store')), 'Etsy');
    await tester.pump();
    expect(find.textContaining('30 days is common'), findsOneWidget);
  });

  testWidgets("an order page's holiday return date is labelled as one",
      (tester) async {
    await pump(tester);
    await openImport(tester);
    await pasteAndRead(tester, _amazonOrderPage);
    expect(
      find.textContaining('Return by Jan 31, 2027 (holiday window'),
      findsOneWidget,
    );
    expect(find.textContaining('Sold by WatchWorldUSA'), findsOneWidget);
  });

  testWidgets('a printed warranty and the seller are saved with their item',
      (tester) async {
    final repo = await pump(tester);
    await openImport(tester);
    await pasteAndRead(tester, '''
Ordered on November 28, 2026
Cordless Drill Kit
1 Year Limited Warranty
Sold by: ToolCo
\$89.00
Phone Case
\$12.00
''');
    expect(
      find.textContaining('Warranty 1 year (from the receipt)'),
      findsOneWidget,
    );

    await save(tester);

    final saved = {for (final p in repo.all) p.itemName: p};
    expect(
      saved['Cordless Drill Kit']!.warranty,
      const PolicyLength(1, DurationUnit.year),
    );
    expect(saved['Cordless Drill Kit']!.seller, 'ToolCo');
    expect(
      saved['Phone Case']!.warranty,
      isNull,
      reason: "the drill's warranty is not the receipt's",
    );
    expect(saved['Phone Case']!.seller, '');
  });

  testWidgets('a whole-receipt return date and warranty are applied',
      (tester) async {
    final repo = await pump(tester);
    await openImport(tester);
    await pasteAndRead(tester, '''
BEST BUY
12/01/2026
USB-C Cable 6543210 19.99
TOTAL 19.99
Return by 12/15/2026
All products include a 90-day manufacturer warranty.
''');
    expect(
      find.textContaining('From the receipt.'),
      findsOneWidget,
      reason: 'the warranty field',
    );

    await save(tester);

    final cable = repo.all.single;
    expect(cable.returnBy, CalendarDate(2026, 12, 15));
    expect(cable.warranty, const PolicyLength(90, DurationUnit.day));
  });

  testWidgets('a confirmed import is recorded anonymously', (tester) async {
    final findings = FakeReceiptFindingRepository();
    await pump(tester, findings: findings);
    await openImport(tester);
    await pasteAndRead(tester, _amazonEmail);
    await tester.enterText(find.byKey(const Key('receipt-window')), '45');
    await tester.pump();
    await save(tester);

    final f = findings.all.single;
    expect(f.store, 'Amazon');
    expect(f.itemCount, 2);
    expect(f.itemsWithPrice, 2);
    expect(f.hasOrderNumber, isTrue);
    expect(f.suggestedWindow.value, 30);
    expect(f.savedWindowDays, 45);
    expect(f.correctedWindow, isTrue);
  });

  testWidgets('if the finding cannot be recorded, the import still saves',
      (tester) async {
    final findings = FakeReceiptFindingRepository()
      ..failWrites = const DatabaseFailure('disk full');
    final repo = await pump(tester, findings: findings);
    await openImport(tester);
    await pasteAndRead(tester, _amazonEmail);
    await save(tester);

    expect(repo.all, hasLength(2));
    expect(find.byType(ReceiptReviewScreen), findsNothing);
  });

  group('store policies, kept only when asked', () {
    Future<void> remember(WidgetTester tester) async {
      await tester.scrollUntilVisible(
        find.byKey(const Key('receipt-remember-policy')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const Key('receipt-remember-policy')));
      await tester.pump();
    }

    testWidgets('a typed window is offered for the store, unticked',
        (tester) async {
      final policies = FakeStorePolicyRepository();
      final repo = await pump(tester, policies: policies);
      await openImport(tester);
      await pasteAndRead(tester, 'COSTCO\n12/01/2026\nTelevision 499.99');
      expect(
        find.byKey(const Key('receipt-remember-policy')),
        findsNothing,
        reason: 'nothing new yet: the window is the typical one',
      );

      await tester.enterText(find.byKey(const Key('receipt-window')), '45');
      await tester.pump();
      expect(
        find.text('Use 45-day returns for Costco from now on'),
        findsOneWidget,
      );

      await save(tester);
      expect(repo.all.single.returnWindowDays, 45);
      expect(policies.all, isEmpty, reason: 'it was not ticked');
    });

    testWidgets('ticked, it is kept and the next receipt starts with it',
        (tester) async {
      final policies = FakeStorePolicyRepository();
      await pump(tester, policies: policies);
      await openImport(tester);
      await pasteAndRead(tester, 'COSTCO\n12/01/2026\nTelevision 499.99');
      await tester.enterText(find.byKey(const Key('receipt-window')), '45');
      await tester.pump();
      await remember(tester);
      await save(tester);

      expect(policies.all, [
        const StorePolicy(store: 'Costco', returnWindowDays: 45),
      ]);

      await openImport(tester);
      await pasteAndRead(tester, 'COSTCO\n12/02/2026\nSoundbar 199.99');
      final window = find.byKey(const Key('receipt-window'));
      expect(tester.widget<TextField>(window).controller!.text, '45');
      expect(find.textContaining('Your policy for Costco.'), findsOneWidget);
    });

    testWidgets('a printed holiday date is never offered as the policy',
        (tester) async {
      await pump(tester);
      await openImport(tester);
      await pasteAndRead(tester, _amazonOrderPage);
      expect(find.byKey(const Key('receipt-remember-policy')), findsNothing);
    });

    testWidgets('a window printed for the receipt is offered', (tester) async {
      await pump(tester);
      await openImport(tester);
      await pasteAndRead(
        tester,
        'WALMART\n12/01/2026\nKettle 24.00\n'
        'Returns accepted within 30 days with receipt.',
      );
      expect(
        find.text('Use 30-day returns for Walmart from now on'),
        findsOneWidget,
      );
    });

    testWidgets('if the policy cannot be kept, nothing is saved',
        (tester) async {
      final policies = FakeStorePolicyRepository()
        ..failWrites = const DatabaseFailure('disk full');
      final repo = await pump(tester, policies: policies);
      await openImport(tester);
      await pasteAndRead(tester, 'COSTCO\n12/01/2026\nTelevision 499.99');
      await tester.enterText(find.byKey(const Key('receipt-window')), '45');
      await tester.pump();
      await remember(tester);
      await save(tester);

      expect(repo.all, isEmpty);
      expect(
        find.textContaining('Could not keep the policy for Costco'),
        findsOneWidget,
      );
    });
  });

  testWidgets('a warranty in years is saved in years for every item',
      (tester) async {
    final repo = await pump(tester);
    await openImport(tester);
    await pasteAndRead(tester, _amazonEmail);

    await tester.enterText(find.byKey(const Key('receipt-warranty')), '2');
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('receipt-warranty-unit')));
    await tester.tap(find.byKey(const Key('receipt-warranty-unit')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('years').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('Covered until'), findsOneWidget);

    await save(tester);

    expect(repo.all, hasLength(2));
    for (final p in repo.all) {
      expect(p.warranty, const PolicyLength(2, DurationUnit.year));
      expect(p.warrantyEndsOn, p.startDate.addMonths(24));
    }
  });

  testWidgets('choosing a known store fills its window until one is typed',
      (tester) async {
    await pump(tester);
    await openImport(tester);
    await pasteAndRead(tester, 'Desk Lamp \$24.00');

    final window = find.byKey(const Key('receipt-window'));
    expect(tester.widget<TextField>(window).controller!.text, '30');

    await tester.enterText(find.byKey(const Key('receipt-store')), 'Best Buy');
    await tester.pump();
    expect(tester.widget<TextField>(window).controller!.text, '15');

    await tester.enterText(window, '60');
    await tester.enterText(find.byKey(const Key('receipt-store')), 'Walmart');
    await tester.pump();
    expect(tester.widget<TextField>(window).controller!.text, '60');
  });

  testWidgets('an item already tracked starts unticked and is flagged',
      (tester) async {
    final repo = await pump(
      tester,
      purchases: [
        purchaseFixture(
          id: 'existing',
          itemName: 'Anker Nano Charger 30W USB-C',
          store: 'Amazon',
          startDate: CalendarDate(2026, 11, 28),
        ),
      ],
    );
    await openImport(tester);
    await pasteAndRead(tester, _amazonEmail);

    expect(find.textContaining('Already in your list'), findsOneWidget);
    expect(find.text('Add 1 item'), findsOneWidget);

    await save(tester);
    expect(repo.all, hasLength(2));
  });

  testWidgets('a receipt with no recognisable items starts one blank row',
      (tester) async {
    final repo = await pump(tester);
    await openImport(tester);
    await pasteAndRead(tester, 'Walmart\nOrder date: 11/30/2026');

    expect(find.text('No items found — add them here'), findsOneWidget);
    final saveButton = find.byKey(const Key('receipt-save'));
    expect(tester.widget<NeoButton>(saveButton).onPressed, isNull);

    await tester.enterText(
      find.byKey(const Key('receipt-item-0-name')),
      'Air fryer',
    );
    await tester.pump();
    await save(tester);

    expect(repo.all.single.itemName, 'Air fryer');
    expect(repo.all.single.returnWindowDays, 90, reason: 'Walmart');
    expect(repo.all.single.startDate, CalendarDate(2026, 11, 30));
  });

  testWidgets('a missing date is called out and defaults to today',
      (tester) async {
    final repo = await pump(tester);
    await openImport(tester);
    await pasteAndRead(tester, 'Desk Lamp \$24.00');

    expect(find.byKey(const Key('receipt-date-missing')), findsOneWidget);
    await save(tester);
    expect(repo.all.single.startDate, today);
  });

  testWidgets('an invalid window saves nothing and says why', (tester) async {
    final repo = await pump(tester);
    await openImport(tester);
    await pasteAndRead(tester, _amazonEmail);

    await tester.enterText(find.byKey(const Key('receipt-window')), '0');
    await tester.pump();
    await save(tester);

    expect(find.byKey(const Key('receipt-error')), findsOneWidget);
    expect(find.byType(ReceiptReviewScreen), findsOneWidget);
    expect(repo.all, isEmpty);
  });

  testWidgets('a store failure keeps the review open with nothing lost',
      (tester) async {
    final repo = await pump(tester);
    repo.failWrites = const DatabaseFailure('disk full');
    await openImport(tester);
    await pasteAndRead(tester, _amazonEmail);
    await save(tester);

    expect(find.text('Could not save. Please try again.'), findsOneWidget);
    expect(find.byType(ReceiptReviewScreen), findsOneWidget);
  });

  testWidgets('text with nothing receipt-like offers manual entry instead',
      (tester) async {
    await pump(tester);
    await openImport(tester);
    await pasteAndRead(tester, 'Dear diary, today I went for a walk.');

    expect(find.byType(ReceiptReviewScreen), findsNothing);
    expect(find.textContaining('No receipt details found'), findsOneWidget);
  });

  testWidgets('pasting nothing is refused in place', (tester) async {
    await pump(tester);
    await openImport(tester);
    await pasteAndRead(tester, '   ');

    expect(find.byKey(const Key('receipt-import-error')), findsOneWidget);
    expect(find.byKey(const Key('receipt-paste-field')), findsOneWidget);
  });

  group('device sources', () {
    testWidgets('only paste is offered where nothing can be captured',
        (tester) async {
      await pump(tester);
      await openImport(tester);

      expect(find.byKey(const Key('receipt-source-paste')), findsOneWidget);
      expect(find.byKey(const Key('receipt-source-camera')), findsNothing);
      expect(find.byKey(const Key('receipt-source-gallery')), findsNothing);
      expect(find.byKey(const Key('receipt-source-pdf')), findsNothing);
    });

    testWidgets('a photo read on the device goes to review', (tester) async {
      final capture = _ScriptedCapture((_) => const Success(_amazonEmail));
      await pump(tester, capture: capture);
      await openImport(tester);
      await tester.tap(find.byKey(const Key('receipt-source-gallery')));
      await tester.pumpAndSettle();

      expect(capture.asked, [ReceiptSource.gallery]);
      expect(find.byType(ReceiptReviewScreen), findsOneWidget);
    });

    testWidgets('a failed read stays on the sheet with the reason',
        (tester) async {
      final capture = _ScriptedCapture(
        (_) => const Failure(ValidationFailure('That PDF has no text.')),
      );
      await pump(tester, capture: capture);
      await openImport(tester);
      await tester.tap(find.byKey(const Key('receipt-source-pdf')));
      await tester.pumpAndSettle();

      expect(find.text('That PDF has no text.'), findsOneWidget);
      expect(find.byKey(const Key('receipt-source-camera')), findsOneWidget);
      expect(find.byType(ReceiptReviewScreen), findsNothing);
    });

    testWidgets('cancelling the picker is not an error', (tester) async {
      final capture = _ScriptedCapture((_) => null);
      await pump(tester, capture: capture);
      await openImport(tester);
      await tester.tap(find.byKey(const Key('receipt-source-camera')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('receipt-import-error')), findsNothing);
      expect(find.byKey(const Key('receipt-source-camera')), findsOneWidget);
    });
  });

  testWidgets('leaving the review after a correction asks first',
      (tester) async {
    final repo = await pump(tester);
    await openImport(tester);
    await pasteAndRead(tester, 'Walmart\nAir fryer 59.99');

    // Untouched, it closes at once: reading again is the same tap.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(ReceiptReviewScreen), findsNothing);

    await openImport(tester);
    await pasteAndRead(tester, 'Walmart\nAir fryer 59.99');
    await tester.enterText(
      find.byKey(const Key('receipt-item-0-name')),
      'Air fryer XL',
    );
    await tester.pump();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('discard-dialog')), findsOneWidget);
    await tester.tap(find.byKey(const Key('discard-keep-editing')));
    await tester.pumpAndSettle();
    expect(find.text('Air fryer XL'), findsOneWidget, reason: 'kept');
    expect(repo.all, isEmpty);
  });
}
