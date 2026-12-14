import 'package:chronosky/features/purchases/data/purchase_model.dart';
import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/features/analytics/state/analytics_provider.dart';
import 'package:chronosky/features/purchases/state/purchase_provider.dart';
import 'package:chronosky/features/workspace/state/todo_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'fake_purchase_repository.dart';
import 'mocks.dart';
import 'widget_harness.dart';

// Shared by the responsive and accessibility suites, so both measure the
// same populated screens: an empty screen is the easy case for both layout
// and contrast.

/// Mounts [build] under the app's providers at a given size and text scale.
///
/// The schedule is seeded with one task that has a reminder armed, because an
/// empty screen is the easy case: the pills on a task card and the reminder
/// badge are what actually run out of room.
Future<void> pumpPopulatedScreen(
  WidgetTester tester, {
  required Widget Function() build,
  required Size size,
  required double textScale,
}) async {
  final todoRepo = MockTodoRepository();
  final prefRepo = MockPreferenceRepository();
  final templateRepo = MockTemplateRepository();
  final scheduleRepo = MockScheduleRepository();
  stubTodoRepoEmpty(todoRepo);
  stubScheduleRepoSuccess(
    scheduleRepo,
    days: sevenEmptyDays(
      tasksOnFirstDay: [
        taskFixture(
          title: 'Deep work block',
          reminderEnabled: true,
          reminderLeadMinutes: 30,
        ),
      ],
    ),
  );
  stubTemplateAndPrefsSuccess(templateRepo, prefRepo);

  final provider = scheduleProviderWith(
    scheduleRepo: scheduleRepo,
    templateRepo: templateRepo,
    prefRepo: prefRepo,
  );
  final todo = TodoProvider(todoRepo, prefRepo: prefRepo);
  // A long name, a long store and an urgent deadline: the row's worst case.
  final purchases = PurchaseProvider(
    FakePurchaseRepository([
      longPurchaseFixture(),
      purchaseFixture(id: 'p-2', itemName: 'Kettle', store: ''),
    ]),
  );
  addTearDown(provider.dispose);
  addTearDown(todo.dispose);
  addTearDown(purchases.dispose);

  await pumpWithProviders(
    tester,
    ChangeNotifierProvider<TodoProvider>.value(
      value: todo,
      child: Builder(
        // The real app clamps the text scale once in `MyApp.builder`; this
        // mirrors it so the matrix measures what ships rather than a scale
        // the app would never pass through.
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: build(),
        ),
      ),
    ),
    scheduleProvider: provider,
    analyticsProvider: AnalyticsProvider(provider),
    purchaseProvider: purchases,
    surfaceSize: size,
  );
  await tester.pumpAndSettle();
}

/// A purchase whose every text field is at the long end, due tomorrow.
Purchase longPurchaseFixture() => purchaseFixture(
      id: 'p-long',
      itemName: 'Noise-cancelling over-ear wireless headphones, midnight blue',
      store: 'An Extremely Long Department Store Name Inc.',
      startDate: CalendarDate.today().addDays(-29),
      warrantyMonths: 24,
    );
