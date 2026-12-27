import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/features/purchases/data/purchase_model.dart';
import 'package:chronosky/features/purchases/data/receipt_finding.dart';
import 'package:chronosky/features/purchases/data/store_policy.dart';
import 'package:chronosky/features/purchases/receipts/receipt_parser.dart';
import 'package:chronosky/features/purchases/state/purchase_provider.dart';
import 'package:chronosky/features/purchases/state/store_policy_provider.dart';
import 'package:chronosky/features/purchases/ui/purchases_view.dart';
import 'package:chronosky/features/purchases/ui/store_policy_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_purchase_repository.dart';
import '../../../helpers/fake_receipt_finding_repository.dart';
import '../../../helpers/fake_store_policy_repository.dart';
import '../../../helpers/mocks.dart';
import '../../../helpers/widget_harness.dart';

/// The Stores view of the Receipts tab, over in-memory stores.
void main() {
  setUpAll(registerCommonFallbacks);

  ReceiptFinding walmartKept30() => ReceiptFinding(
        observedAt: DateTime(2026, 12, 1),
        store: 'Walmart',
        parserVersion: receiptParserVersion,
        itemCount: 2,
        itemsWithPrice: 1,
        itemsWithReturnBy: 0,
        itemsWithWarranty: 0,
        sellerCount: 0,
        hasDate: true,
        hasOrderNumber: false,
        holiday: false,
        suggestedWindow: const Sourced(90, ValueSource.typical),
        savedWindowDays: 30,
      );

  Future<
      ({
        FakeStorePolicyRepository policies,
        FakeReceiptFindingRepository findings,
      })> pump(
    WidgetTester tester, {
    List<Purchase> purchases = const [],
    List<StorePolicy> policies = const [],
    List<ReceiptFinding> findings = const [],
  }) async {
    final purchaseProvider = PurchaseProvider(
      FakePurchaseRepository(purchases),
      retryBaseDelay: Duration.zero,
    );
    addTearDown(purchaseProvider.dispose);
    final policyRepo = FakeStorePolicyRepository(policies);
    final policyProvider = StorePolicyProvider(policyRepo);
    addTearDown(policyProvider.dispose);
    final findingRepo = FakeReceiptFindingRepository(findings);
    final scheduleRepo = MockScheduleRepository();
    final templateRepo = MockTemplateRepository();
    final prefRepo = MockPreferenceRepository();
    stubScheduleRepoSuccess(scheduleRepo);
    stubTemplateAndPrefsSuccess(templateRepo, prefRepo);
    final schedule = scheduleProviderWith(
      scheduleRepo: scheduleRepo,
      templateRepo: templateRepo,
      prefRepo: prefRepo,
    );
    addTearDown(schedule.dispose);
    tester.view.physicalSize = const Size(411, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpWithProviders(
      tester,
      PurchasesView(today: CalendarDate(2026, 12, 10)),
      scheduleProvider: schedule,
      purchaseProvider: purchaseProvider,
      storePolicyProvider: policyProvider,
      findingRepository: findingRepo,
      surfaceSize: const Size(411, 900),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stores'));
    await tester.pumpAndSettle();
    return (policies: policyRepo, findings: findingRepo);
  }

  testWidgets('with no receipts, offers every store to set up', (tester) async {
    await pump(tester);
    expect(find.byKey(const Key('stores-empty')), findsOneWidget);
    await tester.tap(find.byKey(const Key('stores-others')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('other-Costco')), findsOneWidget);
  });

  testWidgets('each store says where its policy came from, and its sellers',
      (tester) async {
    await pump(
      tester,
      purchases: [
        purchaseFixture(id: 'a', store: 'Amazon').copyWith(seller: 'CBAZY'),
        purchaseFixture(id: 'b', store: 'Costco'),
      ],
      policies: const [StorePolicy(store: 'Costco', returnWindowDays: 45)],
    );

    expect(find.text('Returns: 45 days · your policy'), findsOneWidget);
    expect(
      find.text('Returns: 30 days · typical, check your receipts'),
      findsOneWidget,
      reason: 'Amazon',
    );
    expect(find.text("Sold by CBAZY · uses Amazon's policy"), findsOneWidget);
  });

  testWidgets('a policy is set from the sheet, and reset to typical',
      (tester) async {
    final repos = await pump(
      tester,
      purchases: [purchaseFixture(store: 'Target')],
    );
    await tester.tap(find.byKey(const ValueKey('store-edit-target')));
    await tester.pumpAndSettle();
    expect(find.byType(StorePolicySheet), findsOneWidget);
    await tester.enterText(find.byKey(const Key('policy-window')), '60');
    await tester.enterText(find.byKey(const Key('policy-warranty')), '1');
    await tester.tap(find.byKey(const Key('policy-save')));
    await tester.pumpAndSettle();

    expect(repos.policies.all, [
      const StorePolicy(
        store: 'Target',
        returnWindowDays: 60,
        warranty: PolicyLength(1, DurationUnit.year),
      ),
    ]);
    expect(find.text('Returns: 60 days · your policy'), findsOneWidget);
    expect(find.text('Warranty: 1 year · your policy'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('store-edit-target')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use the typical policy instead'));
    await tester.pumpAndSettle();
    expect(repos.policies.all, isEmpty);
    expect(
      find.text('Returns: 90 days · typical, check your receipts'),
      findsOneWidget,
    );
  });

  testWidgets('a seller can have its own policy', (tester) async {
    final repos = await pump(
      tester,
      purchases: [
        purchaseFixture(store: 'Amazon').copyWith(seller: 'CBAZY'),
      ],
    );
    await tester.tap(find.byKey(const ValueKey('seller-edit-amazon-cbazy')));
    await tester.pumpAndSettle();
    expect(find.text('Policy for CBAZY at Amazon'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('policy-window')), '14');
    await tester.tap(find.byKey(const Key('policy-save')));
    await tester.pumpAndSettle();

    expect(
      repos.policies.all,
      [
        const StorePolicy(
          store: 'Amazon',
          seller: 'CBAZY',
          returnWindowDays: 14,
        ),
      ],
    );
    expect(find.text('Sold by CBAZY · 14 days, your policy'), findsOneWidget);
  });

  testWidgets('a suggestion from past imports can be used', (tester) async {
    final repos = await pump(
      tester,
      findings: [walmartKept30(), walmartKept30()],
    );
    expect(
      find.text(
        'You kept 30-day returns on 2 Walmart receipts. Use that for Walmart '
        'from now on?',
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('suggestion-accept')));
    await tester.pumpAndSettle();

    expect(
      repos.policies.all,
      [const StorePolicy(store: 'Walmart', returnWindowDays: 30)],
    );
    expect(find.byKey(const Key('suggestion-accept')), findsNothing);
  });

  testWidgets('a dismissed suggestion does not come back', (tester) async {
    final repos = await pump(
      tester,
      findings: [walmartKept30(), walmartKept30()],
    );
    await tester.tap(find.byKey(const Key('suggestion-dismiss')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('suggestion-accept')), findsNothing);
    expect(repos.findings.dismissed, hasLength(1));
    expect(repos.policies.all, isEmpty);
  });

  testWidgets("names what a store's receipts usually leave out",
      (tester) async {
    await pump(
      tester,
      purchases: [purchaseFixture(store: 'Walmart')],
      findings: [walmartKept30(), walmartKept30(), walmartKept30()],
    );
    expect(
      find.text(
        "Receipts from here usually don't include: order number, prices, "
        'return policy, warranty.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('meets the tap-target, label and contrast guidelines',
      (tester) async {
    await pump(
      tester,
      purchases: [
        purchaseFixture(store: 'Amazon').copyWith(seller: 'CBAZY'),
      ],
      findings: [walmartKept30(), walmartKept30()],
    );
    final handle = tester.ensureSemantics();
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });
}
