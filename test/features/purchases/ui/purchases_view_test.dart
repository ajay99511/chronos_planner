import 'package:intl/intl.dart';
import 'dart:async';

import 'package:chronosky/core/result.dart';
import 'package:chronosky/core/logger.dart';
import 'package:chronosky/features/purchases/data/purchase_model.dart';
import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/features/purchases/state/purchase_provider.dart';
import 'package:chronosky/features/purchases/state/store_policy_provider.dart';
import 'package:chronosky/features/purchases/data/store_policy.dart';
import 'package:chronosky/features/settings/state/settings_provider.dart';
import 'package:chronosky/features/purchases/ui/purchases_view.dart';
import 'package:chronosky/features/purchases/ui/purchase_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/fake_purchase_repository.dart';
import '../../../helpers/fake_store_policy_repository.dart';
import '../../../helpers/mocks.dart';
import '../../../helpers/widget_harness.dart';

/// Never manages to read the list until [healed].
class _UnreadableRepository extends FakePurchaseRepository {
  _UnreadableRepository(super.initial);

  bool healed = false;

  @override
  Stream<List<Purchase>> watchAll() =>
      healed ? super.watchAll() : Stream.error(StateError('disk unavailable'));
}

/// Holds every write until [release] is called: a slow disk.
class _SlowWrites extends FakePurchaseRepository {
  _SlowWrites() : super(const []);

  final Completer<void> _gate = Completer<void>();

  void release() => _gate.complete();

  @override
  Future<Result<void>> add(Purchase purchase) async {
    await _gate.future;
    return super.add(purchase);
  }
}

/// The Returns tab, end to end over an in-memory store: what the user sees,
/// in what order, and that every action actually lands.
void main() {
  setUpAll(registerCommonFallbacks);

  final today = CalendarDate(2026, 12, 10);
  final dec1 = CalendarDate(2026, 12, 1);

  Future<FakePurchaseRepository> pump(
    WidgetTester tester, {
    List<Purchase> purchases = const [],
    bool demoVisible = true,
    FakePurchaseRepository? repository,
    List<StorePolicy> policies = const [],
    Size size = const Size(411, 900),
    double textScale = 1,
  }) async {
    final repo = repository ?? FakePurchaseRepository(purchases);
    final provider = PurchaseProvider(repo, retryBaseDelay: Duration.zero);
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
    when(() => prefRepo.get(SettingsProvider.demoVisiblePrefKey))
        .thenAnswer((_) async => Success(demoVisible.toString()));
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

    // A real phone's screen: the sheets size themselves from MediaQuery,
    // which otherwise stays at the test default (800x600) while only
    // 411x900 is drawn, leaving part of a sheet off-screen.
    tester.view.physicalSize = size;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpWithProviders(
      tester,
      PurchasesView(today: today),
      scheduleProvider: schedule,
      settingsProvider: settings,
      purchaseProvider: provider,
      storePolicyProvider: () {
        final p = StorePolicyProvider(FakeStorePolicyRepository(policies));
        addTearDown(p.dispose);
        return p;
      }(),
      surfaceSize: size,
    );
    await tester.pumpAndSettle();
    return repo;
  }

  Future<void> openMenuFor(WidgetTester tester, String itemName) async {
    await tester.tap(find.byTooltip('Actions for $itemName'));
    await tester.pumpAndSettle();
  }

  testWidgets('explains the feature when there is nothing yet', (tester) async {
    await pump(tester);
    expect(find.text('Never miss a return window'), findsOneWidget);
  });

  testWidgets('lists the soonest deadline first, in words', (tester) async {
    await pump(
      tester,
      purchases: [
        purchaseFixture(
          id: 'a',
          itemName: 'Sooner',
          startDate: dec1,
          returnWindowDays: 15,
        ),
        purchaseFixture(
          id: 'b',
          itemName: 'Urgent',
          startDate: dec1,
          returnWindowDays: 10,
        ),
        purchaseFixture(
          id: 'c',
          itemName: 'Last',
          startDate: dec1,
          returnWindowDays: 9,
        ),
      ],
    );

    expect(find.text('Last day to return is today'), findsOneWidget);
    expect(find.text('1 day left to return'), findsOneWidget);
    expect(find.text('6 days left to return'), findsOneWidget);
    double y(String name) => tester.getTopLeft(find.text(name)).dy;
    expect(y('Last'), lessThan(y('Urgent')));
    expect(y('Urgent'), lessThan(y('Sooner')));
  });

  testWidgets('a purchase can be added with only a name', (tester) async {
    final repo = await pump(tester);

    await tester.tap(find.byKey(const Key('add-purchase')));
    await tester.pumpAndSettle();
    expect(find.byType(PurchaseSheet), findsOneWidget);

    await tester.enterText(find.byKey(const Key('purchase-name')), 'Kettle');
    await tester.ensureVisible(find.byKey(const Key('purchase-save')));
    await tester.tap(find.byKey(const Key('purchase-save')));
    await tester.pumpAndSettle();

    expect(find.byType(PurchaseSheet), findsNothing);
    final saved = repo.all.single;
    expect(saved.itemName, 'Kettle');
    // The prefilled default, so the counter case is one field.
    expect(saved.returnWindowDays, 30);
    expect(saved.remindersEnabled, isTrue);
  });

  testWidgets('a purchase tracking nothing is refused, in place',
      (tester) async {
    final repo = await pump(tester);

    await tester.tap(find.byKey(const Key('add-purchase')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('purchase-name')), 'Mug');
    await tester.enterText(find.byKey(const Key('purchase-window')), '');
    await tester.ensureVisible(find.byKey(const Key('purchase-save')));
    await tester.tap(find.byKey(const Key('purchase-save')));
    await tester.pumpAndSettle();

    expect(find.byType(PurchaseSheet), findsOneWidget);
    expect(
      find.textContaining('Add a return window or a warranty'),
      findsOneWidget,
    );
    expect(repo.all, isEmpty);
  });

  testWidgets('a bad price is marked on the price field, which gets focus',
      (tester) async {
    final repo = await pump(tester);
    await tester.tap(find.byKey(const Key('add-purchase')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('purchase-name')), 'Kettle');
    await tester.enterText(find.byKey(const Key('purchase-price')), '5.5.5');
    await tester.tap(find.byKey(const Key('purchase-save')));
    await tester.pumpAndSettle();

    String? errorOn(String key) =>
        tester.widget<TextField>(find.byKey(Key(key))).decoration!.errorText;
    expect(errorOn('purchase-price'), 'Price must be an amount like 49.99.');
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('purchase-price')))
          .focusNode!
          .hasFocus,
      isTrue,
    );
    // Said once, on the field; not repeated in the footer.
    expect(find.byKey(const Key('purchase-error')), findsNothing);
    expect(repo.all, isEmpty);

    // Fixing it clears the mark.
    await tester.enterText(find.byKey(const Key('purchase-price')), '5.55');
    await tester.pump();
    expect(errorOn('purchase-price'), isNull);
  });

  testWidgets('a warranty in days and a window in months save exactly',
      (tester) async {
    final repo = await pump(tester);
    await tester.tap(find.byKey(const Key('add-purchase')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('purchase-name')), 'Drill');

    Future<void> pickUnit(String key, String unit) async {
      await tester.ensureVisible(find.byKey(Key(key)));
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
      await tester.tap(find.text(unit).last);
      await tester.pumpAndSettle();
    }

    await tester.enterText(find.byKey(const Key('purchase-window')), '1');
    await pickUnit('purchase-window-unit', 'months');
    await tester.enterText(find.byKey(const Key('purchase-warranty')), '90');
    await pickUnit('purchase-warranty-unit', 'days');
    expect(find.textContaining('Covered until'), findsOneWidget);

    await tester.tap(find.byKey(const Key('purchase-save')));
    await tester.pumpAndSettle();

    final saved = repo.all.single;
    expect(saved.warranty, const PolicyLength(90, DurationUnit.day));
    expect(saved.warrantyEndsOn, saved.startDate.addDays(90));
    expect(saved.returnBy, saved.startDate.addMonths(1));
  });

  testWidgets('your store policy comes first in the sheet, and fills it',
      (tester) async {
    final repo = await pump(
      tester,
      policies: const [StorePolicy(store: 'Costco', returnWindowDays: 45)],
    );
    await tester.tap(find.byKey(const Key('add-purchase')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('purchase-name')), 'Sofa');

    // Focusing the store lists the stores: yours first, labelled as yours,
    // and the typical Costco it replaces not at all.
    await tester.tap(find.byKey(const Key('purchase-store')));
    await tester.pumpAndSettle();
    final options = find.byKey(const Key('store-option-Costco'));
    expect(options, findsOneWidget);
    expect(
      find.descendant(
        of: options,
        matching: find.text('45-day returns · your policy'),
      ),
      findsOneWidget,
      reason: 'your policy replaces the typical one',
    );

    await tester.tap(options);
    await tester.pumpAndSettle();
    expect(
      find.text('Your policy for Costco: 45-day returns.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('purchase-save')));
    await tester.pumpAndSettle();

    expect(repo.all.single.store, 'Costco');
    expect(repo.all.single.returnWindowDays, 45);
  });

  testWidgets('a slow save shows that it is saving', (tester) async {
    final repo = _SlowWrites();
    await pump(tester, repository: repo);
    await tester.tap(find.byKey(const Key('add-purchase')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('purchase-name')), 'Kettle');
    await tester.tap(find.byKey(const Key('purchase-save')));
    await tester.pump();

    expect(find.byKey(const Key('purchase-saving')), findsOneWidget);
    expect(find.bySemanticsLabel('Saving'), findsOneWidget);

    repo.release();
    await tester.pumpAndSettle();
    expect(find.byType(PurchaseSheet), findsNothing);
    expect(repo.all.single.itemName, 'Kettle');
  });

  testWidgets(
      'with the keyboard up on a small phone, the first row of fields '
      'still shows above Save', (tester) async {
    await pump(tester, size: const Size(320, 568), textScale: 1.5);
    await tester.tap(find.byKey(const Key('add-purchase')));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 238);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();

    final saveTop =
        tester.getTopLeft(find.byKey(const Key('purchase-save'))).dy;
    final priceBottom =
        tester.getBottomLeft(find.byKey(const Key('purchase-price'))).dy;
    expect(
      priceBottom,
      lessThanOrEqualTo(saveTop),
      reason: 'the price field is not hidden behind the footer',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('nothing to track is marked on the return window',
      (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const Key('add-purchase')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('purchase-name')), 'Mug');
    await tester.enterText(find.byKey(const Key('purchase-window')), '');
    await tester.tap(find.byKey(const Key('purchase-save')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('purchase-window')))
          .decoration!
          .errorText,
      startsWith('Add a return window or a warranty'),
    );
  });

  testWidgets('editing changes the stored purchase', (tester) async {
    final repo = await pump(
      tester,
      purchases: [purchaseFixture(startDate: dec1)],
    );

    await tester.tap(find.text('Headphones'));
    await tester.pumpAndSettle();
    expect(find.text('Edit item'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('purchase-window')), '60');
    await tester.ensureVisible(find.byKey(const Key('purchase-save')));
    await tester.tap(find.byKey(const Key('purchase-save')));
    await tester.pumpAndSettle();

    expect(repo.all.single.returnWindowDays, 60);
    expect(find.text('51 days left to return'), findsOneWidget);
  });

  testWidgets('marking returned moves it to Closed', (tester) async {
    final repo = await pump(
      tester,
      purchases: [purchaseFixture(startDate: dec1)],
    );

    await openMenuFor(tester, 'Headphones');
    await tester.tap(find.text('Mark returned'));
    await tester.pumpAndSettle();

    expect(repo.all.single.status, PurchaseStatus.returned);
    expect(find.text('Active (0)'), findsOneWidget);
    await tester.tap(find.text('Closed (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Returned'), findsOneWidget);
  });

  testWidgets('keeping it ends the return but shows the warranty',
      (tester) async {
    await pump(
      tester,
      purchases: [purchaseFixture(startDate: dec1, warrantyMonths: 1)],
    );

    await openMenuFor(tester, 'Headphones');
    await tester.tap(find.text('Keep it'));
    await tester.pumpAndSettle();

    expect(find.text('Warranty ends in 22 days'), findsOneWidget);
  });

  testWidgets('delete offers an undo that restores it', (tester) async {
    final original = purchaseFixture(startDate: dec1);
    final repo = await pump(tester, purchases: [original]);

    await openMenuFor(tester, 'Headphones');
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(repo.all, isEmpty);
    expect(find.text('Deleted "Headphones"'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(repo.all.single, original);
    expect(find.text('Headphones'), findsOneWidget);
  });

  testWidgets('a failed write is reported, not swallowed', (tester) async {
    final repo = await pump(
      tester,
      purchases: [purchaseFixture(startDate: dec1)],
    );
    repo.failWrites = const DatabaseFailure('disk full');

    await openMenuFor(tester, 'Headphones');
    await tester.tap(find.text('Mark returned'));
    await tester.pumpAndSettle();

    expect(
      find.text('Could not save that change. Please try again.'),
      findsOneWidget,
    );
  });

  testWidgets('sample purchases hide with the demo switch', (tester) async {
    await pump(
      tester,
      demoVisible: false,
      purchases: [
        purchaseFixture(id: 'mine', itemName: 'Mine', startDate: dec1),
        purchaseFixture(
          id: 'demo',
          itemName: 'Sample TV',
          startDate: dec1,
          isDemo: true,
        ),
      ],
    );

    expect(find.text('Mine'), findsOneWidget);
    expect(find.text('Sample TV'), findsNothing);
  });

  testWidgets('each row reads as one sentence to a screen reader',
      (tester) async {
    final handle = tester.ensureSemantics();
    await pump(
      tester,
      purchases: [purchaseFixture(startDate: dec1, returnWindowDays: 15)],
    );
    expect(
      find.bySemanticsLabel('Headphones from Amazon, 6 days left to return'),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('reminder choices are saved with the purchase', (tester) async {
    final repo = await pump(tester);

    await tester.tap(find.byKey(const Key('add-purchase')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('purchase-name')), 'Lamp');
    await tester.ensureVisible(find.text('7 days before'));
    await tester.tap(find.text('7 days before'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('purchase-save')));
    await tester.tap(find.byKey(const Key('purchase-save')));
    await tester.pumpAndSettle();

    expect(repo.all.single.returnLeadDays, 7);
    expect(repo.all.single.remindersEnabled, isTrue);
  });

  testWidgets('reminders can be switched off for one purchase', (tester) async {
    final repo = await pump(tester);

    await tester.tap(find.byKey(const Key('add-purchase')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('purchase-name')), 'Lamp');
    await tester.ensureVisible(find.byKey(const Key('purchase-reminders')));
    await tester.tap(find.byKey(const Key('purchase-reminders')));
    await tester.pumpAndSettle();
    expect(find.text('7 days before'), findsNothing);
    await tester.ensureVisible(find.byKey(const Key('purchase-save')));
    await tester.tap(find.byKey(const Key('purchase-save')));
    await tester.pumpAndSettle();

    expect(repo.all.single.remindersEnabled, isFalse);
    // Nothing to deliver, so nothing to warn about.
    expect(find.textContaining('notifications are off'), findsNothing);
  });

  testWidgets('saving with reminders while notifications are refused says so',
      (tester) async {
    // The harness coordinator sits on a notifier that grants nothing.
    await pump(tester);

    await tester.tap(find.byKey(const Key('add-purchase')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('purchase-name')), 'Lamp');
    await tester.ensureVisible(find.byKey(const Key('purchase-save')));
    await tester.tap(find.byKey(const Key('purchase-save')));
    await tester.pumpAndSettle();
    // The warning is queued behind "Added Lamp.", which must time out
    // rather than hold it back forever.
    // (The tab's own banner is not what this checks: it says something
    // similar, and matching it here let a missing warning pass.)
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(SnackBar),
        matching: find.textContaining('deadline reminders will not arrive'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('swiping right marks it returned, and undo reopens it',
      (tester) async {
    final repo = await pump(
      tester,
      purchases: [purchaseFixture(startDate: dec1)],
    );

    await tester.drag(find.text('Headphones'), const Offset(500, 0));
    await tester.pumpAndSettle();
    expect(repo.all.single.status, PurchaseStatus.returned);
    expect(find.text('Marked "Headphones" returned'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(repo.all.single.status, PurchaseStatus.open);
    expect(find.text('Headphones'), findsOneWidget);
  });

  testWidgets('swiping left keeps it', (tester) async {
    final repo = await pump(
      tester,
      purchases: [purchaseFixture(startDate: dec1)],
    );

    await tester.drag(find.text('Headphones'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(repo.all.single.status, PurchaseStatus.kept);
  });

  testWidgets('a store preset fills the store and the window', (tester) async {
    final repo = await pump(tester);

    await tester.tap(find.byKey(const Key('add-purchase')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('purchase-name')), 'TV');
    // Typing narrows the store list; picking fills the store and window.
    await tester.enterText(find.byKey(const Key('purchase-store')), 'walm');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('store-option-Walmart')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Typically 90-day returns'), findsOneWidget);
    await tester.tap(find.byKey(const Key('purchase-save')));
    await tester.pumpAndSettle();

    final saved = repo.all.single;
    expect(saved.store, 'Walmart');
    expect(saved.returnWindowDays, 90);
  });

  testWidgets('resuming the app rebuilds the countdowns', (tester) async {
    await pump(tester, purchases: [purchaseFixture(startDate: dec1)]);
    final before = tester.widget<Text>(find.text('21 days left to return'));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();

    // Same injected date, so the same text, but a fresh widget: the screen
    // re-read the date rather than holding the old build.
    final after = tester.widget<Text>(find.text('21 days left to return'));
    expect(identical(before, after), isFalse);
  });

  group('receipts with several items', () {
    testWidgets('show under one header with the count and total',
        (tester) async {
      await pump(
        tester,
        purchases: [
          purchaseFixture(
            id: 'a',
            itemName: 'Charger',
            receiptId: 'r',
            priceCents: 2599,
            orderNumber: '112-4',
          ),
          purchaseFixture(
            id: 'b',
            itemName: 'Mouse',
            receiptId: 'r',
            quantity: 2,
            priceCents: 19800,
          ),
          purchaseFixture(id: 'solo', itemName: 'Kettle', store: 'Target'),
        ],
      );

      expect(find.byKey(const ValueKey('receipt-r')), findsOneWidget);
      expect(
        find.textContaining('3 items · \$223.99 · Order 112-4'),
        findsOneWidget,
      );
      expect(find.textContaining('Qty 2 · \$198.00'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('receipt-solo')),
        findsNothing,
        reason: 'a single item needs no header',
      );
    });

    testWidgets("the header's edit button renames the store on every item",
        (tester) async {
      final repo = await pump(
        tester,
        purchases: [
          purchaseFixture(id: 'a', itemName: 'Charger', receiptId: 'r'),
          purchaseFixture(id: 'b', itemName: 'Mouse', receiptId: 'r'),
        ],
      );

      await tester.tap(find.byKey(const ValueKey('receipt-edit-r')));
      await tester.pumpAndSettle();
      expect(find.text('Edit receipt'), findsOneWidget);
      expect(find.text('Changes here apply to all 2 items.'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('receipt-store')), 'Target');
      await tester.ensureVisible(find.byKey(const Key('receipt-save')));
      await tester.tap(find.byKey(const Key('receipt-save')));
      await tester.pumpAndSettle();

      expect(find.text('Edit receipt'), findsNothing);
      expect(repo.all.map((p) => p.store), everyElement('Target'));
    });

    testWidgets('a receipt that cannot be saved keeps the sheet open',
        (tester) async {
      final repo = await pump(
        tester,
        purchases: [
          purchaseFixture(id: 'a', itemName: 'Charger', receiptId: 'r'),
          purchaseFixture(id: 'b', itemName: 'Mouse', receiptId: 'r'),
        ],
      );
      repo.failWrites = const DatabaseFailure('disk full');

      await tester.tap(find.byKey(const ValueKey('receipt-edit-r')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('receipt-store')), 'Target');
      await tester.ensureVisible(find.byKey(const Key('receipt-save')));
      await tester.tap(find.byKey(const Key('receipt-save')));
      await tester.pumpAndSettle();

      expect(find.text('Edit receipt'), findsOneWidget);
      expect(find.textContaining('Nothing was changed'), findsOneWidget);
      expect(repo.all.map((p) => p.store), everyElement('Amazon'));
    });

    testWidgets("the header's add button joins the new item to the receipt",
        (tester) async {
      final repo = await pump(
        tester,
        purchases: [
          purchaseFixture(id: 'a', itemName: 'Charger', receiptId: 'r'),
          purchaseFixture(id: 'b', itemName: 'Mouse', receiptId: 'r'),
        ],
      );

      await tester.tap(find.byKey(const ValueKey('receipt-add-r')));
      await tester.pumpAndSettle();
      expect(find.text('Add to this receipt'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('purchase-store')))
            .controller!
            .text,
        'Amazon',
        reason: 'the receipt-wide details carry over',
      );

      await tester.enterText(find.byKey(const Key('purchase-name')), 'Cable');
      await tester.ensureVisible(find.byKey(const Key('purchase-save')));
      await tester.tap(find.byKey(const Key('purchase-save')));
      await tester.pumpAndSettle();

      final cable = repo.all.singleWhere((p) => p.itemName == 'Cable');
      expect(cable.receiptKey, 'r');
    });

    testWidgets('after adding an item, "Add another" continues the receipt',
        (tester) async {
      final repo = await pump(tester);

      await tester.tap(find.byKey(const Key('add-purchase')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('purchase-name')), 'Kettle');
      await tester.enterText(find.byKey(const Key('purchase-quantity')), '2');
      await tester.enterText(find.byKey(const Key('purchase-price')), '39.50');
      await tester.ensureVisible(find.byKey(const Key('purchase-save')));
      await tester.tap(find.byKey(const Key('purchase-save')));
      await tester.pumpAndSettle();

      final kettle = repo.all.single;
      expect(kettle.quantity, 2);
      expect(kettle.priceCents, 3950);

      await tester.tap(find.byKey(const Key('add-another-item')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('purchase-name')), 'Mugs');
      await tester.ensureVisible(find.byKey(const Key('purchase-save')));
      await tester.tap(find.byKey(const Key('purchase-save')));
      await tester.pumpAndSettle();

      final mugs = repo.all.singleWhere((p) => p.itemName == 'Mugs');
      expect(mugs.receiptKey, kettle.receiptKey);
      expect(find.text('Kettle'), findsOneWidget);
      expect(find.text('Mugs'), findsOneWidget);
    });
  });

  group('the summary at the top', () {
    testWidgets('says how many returns close this week, and what they cost',
        (tester) async {
      await pump(
        tester,
        purchases: [
          purchaseFixture(
            id: 'a',
            itemName: 'Lamp',
            startDate: dec1,
            returnWindowDays: 11,
            priceCents: 4999,
          ),
          purchaseFixture(id: 'b', startDate: dec1, returnWindowDays: 40),
        ],
      );
      expect(find.text('1 return closes this week'), findsOneWidget);
      expect(find.text(r'$49.99+ still refundable'), findsOneWidget);
      expect(find.text('Next, in 2 days: Lamp'), findsOneWidget);
    });

    testWidgets('is one sentence to a screen reader', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester, purchases: [purchaseFixture(startDate: dec1)]);
      expect(
        find.bySemanticsLabel(
          RegExp(r'^1 return still open\. Next, in 21 days: Headphones$'),
        ),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('is not shown when nothing is open', (tester) async {
      await pump(tester);
      expect(find.byKey(const Key('receipts-summary-headline')), findsNothing);
    });
  });

  group('search', () {
    List<Purchase> many() => [
          for (var i = 0; i < PurchasesView.searchThreshold; i++)
            purchaseFixture(id: 'p$i', itemName: 'Item $i'),
          purchaseFixture(
            id: 'tv',
            itemName: 'Television',
            store: 'Best Buy',
            orderNumber: 'BB-77',
          ),
        ];

    testWidgets('is offered only once the list is long', (tester) async {
      await pump(tester, purchases: [purchaseFixture()]);
      expect(find.byKey(const Key('purchases-search')), findsNothing);
    });

    testWidgets('finds by store or order number, and says when nothing does',
        (tester) async {
      await pump(tester, purchases: many());
      await tester.enterText(
        find.byKey(const Key('purchases-search')),
        'bb-77',
      );
      await tester.pumpAndSettle();
      expect(find.text('Television'), findsOneWidget);
      expect(find.text('Item 0'), findsNothing);

      await tester.enterText(
        find.byKey(const Key('purchases-search')),
        'nothing like it',
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Nothing matches'), findsOneWidget);

      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();
      expect(find.text('Item 0'), findsOneWidget);
    });

    testWidgets('points to matches under the other filter', (tester) async {
      await pump(
        tester,
        purchases: [
          ...many(),
          purchaseFixture(
            id: 'shoes',
            itemName: 'Running shoes',
            status: PurchaseStatus.returned,
          ),
        ],
      );
      await tester.enterText(
        find.byKey(const Key('purchases-search')),
        'shoes',
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Nothing matches'), findsNothing);
      expect(find.text('No active items match “shoes”'), findsOneWidget);
      expect(find.text('1 match in Closed.'), findsOneWidget);

      await tester.tap(find.byKey(const Key('search-show-other')));
      await tester.pumpAndSettle();
      expect(find.text('Running shoes'), findsOneWidget);
    });
  });

  group('unsaved changes', () {
    testWidgets('closing a filled-in sheet asks first, and can keep editing',
        (tester) async {
      final repo = await pump(tester);
      await tester.tap(find.byKey(const Key('add-purchase')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('purchase-name')), 'Kettle');
      // The frame a real keystroke gets before any tap can follow it.
      await tester.pump();

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('discard-dialog')), findsOneWidget);
      await tester.tap(find.byKey(const Key('discard-keep-editing')));
      await tester.pumpAndSettle();
      expect(find.byType(PurchaseSheet), findsOneWidget);
      expect(find.text('Kettle'), findsOneWidget);

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('discard-confirm')));
      await tester.pumpAndSettle();
      expect(find.byType(PurchaseSheet), findsNothing);
      expect(repo.all, isEmpty);
    });

    testWidgets('a tap outside an edited sheet asks too', (tester) async {
      final repo = await pump(
        tester,
        purchases: [purchaseFixture(startDate: dec1)],
      );
      await tester.tap(find.text('Headphones'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('purchase-window')), '60');
      await tester.pump();

      await tester.tapAt(const Offset(200, 20));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('discard-dialog')), findsOneWidget);
      await tester.tap(find.byKey(const Key('discard-keep-editing')));
      await tester.pumpAndSettle();
      expect(find.byType(PurchaseSheet), findsOneWidget);
      expect(repo.all.single.returnWindowDays, 30);
    });

    testWidgets('an untouched sheet closes without asking', (tester) async {
      await pump(tester);
      await tester.tap(find.byKey(const Key('add-purchase')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('discard-dialog')), findsNothing);
      expect(find.byType(PurchaseSheet), findsNothing);
    });

    testWidgets('the receipt sheet asks before dropping a changed store',
        (tester) async {
      await pump(
        tester,
        purchases: [
          purchaseFixture(id: 'a', startDate: dec1, receiptId: 'r'),
          purchaseFixture(
            id: 'b',
            itemName: 'Case',
            startDate: dec1,
            receiptId: 'r',
          ),
        ],
      );
      await tester.tap(find.byTooltip('Edit receipt'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('receipt-store')), 'Target');
      await tester.pump();
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('discard-dialog')), findsOneWidget);
    });
  });

  testWidgets('the first visit offers both ways in, in words', (tester) async {
    await pump(tester);
    expect(find.byKey(const Key('empty-import-receipt')), findsOneWidget);
    await tester.tap(find.byKey(const Key('empty-add-purchase')));
    await tester.pumpAndSettle();
    expect(find.byType(PurchaseSheet), findsOneWidget);
  });

  testWidgets('a list that cannot be read offers to try again', (tester) async {
    final repo = _UnreadableRepository([purchaseFixture(startDate: dec1)]);
    await pump(tester, repository: repo);
    expect(find.text("Couldn't load your receipts."), findsOneWidget);

    repo.healed = true;
    await tester.tap(find.byKey(const Key('purchases-retry')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('purchases-load-error')), findsNothing);
    expect(find.text('Headphones'), findsOneWidget);
  });

  testWidgets('the item sheet keeps Save in reach without scrolling',
      (tester) async {
    await pump(tester, purchases: [purchaseFixture(startDate: dec1)]);
    await tester.tap(find.text('Headphones'));
    await tester.pumpAndSettle();

    // No ensureVisible: on a phone-sized screen it is already there.
    expect(
      find.byKey(const Key('purchase-save')).hitTestable(),
      findsOneWidget,
    );
    await tester.enterText(find.byKey(const Key('purchase-name')), 'Earbuds');
    await tester.tap(find.byKey(const Key('purchase-save')));
    await tester.pumpAndSettle();
    expect(find.text('Earbuds'), findsOneWidget);
  });
  testWidgets('one-tap choices fill the sheet, and the summary follows',
      (tester) async {
    final repo = await pump(tester);
    await tester.tap(find.byKey(const Key('add-purchase')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('purchase-name')), 'Kettle');

    await tester.ensureVisible(find.text('Yesterday'));
    await tester.tap(find.text('Yesterday'));
    await tester.ensureVisible(find.text('60 days'));
    await tester.tap(find.text('60 days'));
    await tester.ensureVisible(find.text('2 years'));
    await tester.tap(find.text('2 years'));
    await tester.pumpAndSettle();

    // The deadlines beside Save follow every choice.
    final start = CalendarDate.today().addDays(-1);
    String day(CalendarDate d) =>
        DateFormat.yMMMd().format(DateTime(d.year, d.month, d.day));
    expect(find.text('Return by ${day(start.addDays(60))}'), findsOneWidget);
    expect(
      find.text(
        'Warranty to ${day(const PolicyLength(2, DurationUnit.year).after(start))}',
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('purchase-save')));
    await tester.pumpAndSettle();
    final saved = repo.all.single;
    expect(saved.startDate, start);
    expect(saved.returnWindowDays, 60);
    expect(saved.warranty, const PolicyLength(2, DurationUnit.year));
  });

  testWidgets('"No returns" and "None" leave the windows blank',
      (tester) async {
    final repo = await pump(tester);
    await tester.tap(find.byKey(const Key('add-purchase')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('purchase-name')), 'Gift card');
    await tester.ensureVisible(find.byKey(const Key('choice-window-none')));
    await tester.tap(find.byKey(const Key('choice-window-none')));
    await tester.pumpAndSettle();
    expect(find.text('No returns'), findsWidgets);

    await tester.tap(find.byKey(const Key('purchase-save')));
    await tester.pumpAndSettle();
    // Neither window: the model refuses an item with nothing to track.
    expect(repo.all, isEmpty);
    expect(
      find.textContaining('Add a return window or a warranty'),
      findsOneWidget,
    );
  });

  testWidgets('order number and notes are folded until wanted, and saved',
      (tester) async {
    final repo = await pump(tester);
    await tester.tap(find.byKey(const Key('add-purchase')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('purchase-name')), 'Lamp');
    expect(find.byKey(const Key('purchase-order')), findsNothing);

    await tester.ensureVisible(find.byKey(const Key('purchase-more')));
    await tester.tap(find.byKey(const Key('purchase-more')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('purchase-order')), 'A-17');
    await tester.ensureVisible(find.byKey(const Key('purchase-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('purchase-more')));
    await tester.pumpAndSettle();
    // Folded again, it still says what is inside.
    expect(find.text('Order A-17'), findsOneWidget);

    await tester.tap(find.byKey(const Key('purchase-save')));
    await tester.pumpAndSettle();
    expect(repo.all.single.orderNumber, 'A-17');
  });
}
