import 'package:chronosky/data/models/purchase_model.dart';
import 'package:chronosky/data/models/todo_item_model.dart';
import 'package:chronosky/data/receipts/receipt_parser.dart';
import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/providers/analytics_provider.dart';
import 'package:chronosky/providers/purchase_provider.dart';
import 'package:chronosky/providers/todo_provider.dart';
import 'package:chronosky/ui/screens/home_screen.dart';
import 'package:chronosky/ui/screens/insights_screen.dart';
import 'package:chronosky/ui/screens/profile_view.dart';
import 'package:chronosky/ui/screens/purchases_view.dart';
import 'package:chronosky/ui/screens/receipt_review_screen.dart';
import 'package:chronosky/ui/screens/schedule_view.dart';
import 'package:chronosky/ui/screens/todo_list_view.dart';
import 'package:chronosky/ui/screens/work_plans_view.dart';
import 'package:chronosky/ui/widgets/add_task_sheet.dart';
import 'package:chronosky/ui/widgets/alarms_panel.dart';
import 'package:chronosky/ui/widgets/purchase_sheet.dart';
import 'package:chronosky/ui/widgets/receipt_import_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../helpers/fake_purchase_repository.dart';
import '../helpers/mocks.dart';
import '../helpers/responsive_matrix.dart';
import '../helpers/widget_harness.dart';

/// Every screen must lay out without overflowing, at every size and text
/// scale the app claims to support.
///
/// ## Why this exists
/// A `RenderFlex` overflow is invisible in release mode — no exception, no
/// log, just content silently clipped or a yellow-striped bar in debug. So it
/// is only ever found by opening the app on the right device, which is exactly
/// the device nobody has. When this test was first written **every screen
/// overflowed at 320px**, and the Tasks tab overflowed at 411px with a text
/// scale of 1.3, which is an ordinary accessibility setting on an ordinary
/// phone.
///
/// ## What it actually asserts
/// Pumping a screen and taking no exception is the assertion: Flutter reports
/// an overflow as a framework error, which `flutter_test` records and
/// `takeException` surfaces. The matrix is in
/// `test/helpers/responsive_matrix.dart`, with the reasoning for each entry.
///
/// ## When this fails
/// Do not widen the matrix or raise `maxTextScale` to make it pass. The two
/// fixes that work are making the layout flexible (`Expanded`, `Flexible`,
/// `FittedBox`, `maxLines` + ellipsis) and deriving fixed dimensions from the
/// text scale via `AppResponsive.scaled`. A grid in particular should use
/// `mainAxisExtent`, never `childAspectRatio` — a ratio ties tile height to
/// tile width, so the column count silently decides whether the contents fit,
/// which is how two of these grids broke.
void main() {
  setUpAll(registerCommonFallbacks);

  /// Screens are built lazily so each case gets a fresh widget.
  final screens = <String, Widget Function()>{
    // The shell first: it is what the user actually sees, and the navigation
    // chrome is what a new destination can overflow. A gate that only covered
    // individual screens would not have noticed a fifth tab being added.
    'App shell': () => const ChronosHome(),
    'Schedule': () => const ScheduleView(),
    'WorkPlans': () => const WorkPlansView(),
    'Returns': () => const PurchasesView(),
    // Pushed from Profile rather than a tab, but still a full screen.
    'Insights': () => const InsightsScreen(),
    'Tasks': () => const TodoListView(),
    'Profile': () => const ProfileView(),
    'Edit purchase sheet': () => PurchaseSheet(editing: _longPurchase()),
    // Long names, a duplicate flag, a price and the missing-date warning: the
    // widest the review gets.
    'Receipt review': () => ReceiptReviewScreen(
          receipt: ParsedReceipt(
            store: 'Home Depot',
            orderNumber: 'WM12345678',
            items: [
              ParsedReceiptItem(
                name: _longPurchase().itemName,
                quantity: 12,
                priceCents: 129999,
                startDate: CalendarDate(2026, 11, 24),
                returnBy: CalendarDate(2027, 1, 31),
              ),
              const ParsedReceiptItem(
                name: 'USB-C Cable',
                priceCents: 999,
                awaitingDelivery: true,
              ),
              const ParsedReceiptItem(name: 'Hammer', priceCents: 1499),
            ],
          ),
          sourceText: 'HOME DEPOT\nHammer 14.99',
          today: CalendarDate(2026, 12, 1),
        ),
    'Receipt import sheet': () => const ReceiptImportSheet(),
    // Filter chips, the sort menu and a reminder row with its badge.
    'Alarms list': () => const AlarmsPanel(),
    'Alarm editor': () => Material(
          child: AlarmEditSheet(
            alarm: TodoItem(
              id: 'a',
              title: 'Wake up for the early flight to Lisbon',
              createdAt: DateTime(2026, 1, 1),
              itemType: TodoItemType.alarm,
              scheduledAt: DateTime(2026, 12, 7, 6, 30),
              repeatDays: 0x1f,
            ),
          ),
        ),
    'Add/edit task sheet': () => AddTaskSheet(
          editingTask: taskFixture(reminderEnabled: true),
          showDateControls: false,
          onAdd: (_, __) {},
          onUpdate: (_) {},
        ),
  };

  for (final entry in screens.entries) {
    group(entry.key, () {
      for (final size in responsiveProbeSizes) {
        for (final scale in responsiveProbeScales) {
          final label = '${size.width.toInt()}x${size.height.toInt()} '
              'at text scale $scale';
          testWidgets('lays out without overflow at $label', (tester) async {
            await _pumpScreen(
              tester,
              build: entry.value,
              size: size,
              textScale: scale,
            );

            expect(
              tester.takeException(),
              isNull,
              reason: '${entry.key} overflows at $label',
            );
          });
        }
      }
    });
  }
}

/// Mounts [build] under the app's providers at a given size and text scale.
///
/// The schedule is seeded with one task that has a reminder armed, because an
/// empty screen is the easy case: the pills on a task card and the reminder
/// badge are what actually run out of room.
Future<void> _pumpScreen(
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
      _longPurchase(),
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
Purchase _longPurchase() => purchaseFixture(
      id: 'p-long',
      itemName: 'Noise-cancelling over-ear wireless headphones, midnight blue',
      store: 'An Extremely Long Department Store Name Inc.',
      startDate: CalendarDate.today().addDays(-29),
      warrantyMonths: 24,
    );
