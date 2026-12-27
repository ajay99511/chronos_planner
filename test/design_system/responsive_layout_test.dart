import 'package:chronosky/features/workspace/data/todo_item_model.dart';
import 'package:chronosky/features/purchases/receipts/receipt_parser.dart';
import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/app/home_screen.dart';
import 'package:chronosky/features/analytics/ui/insights_screen.dart';
import 'package:chronosky/features/settings/ui/profile_view.dart';
import 'package:chronosky/features/purchases/ui/purchases_view.dart';
import 'package:chronosky/features/purchases/ui/receipt_review_screen.dart';
import 'package:chronosky/features/schedule/ui/schedule_view.dart';
import 'package:chronosky/features/workspace/ui/todo_list_view.dart';
import 'package:chronosky/features/work_plans/ui/work_plans_view.dart';
import 'package:chronosky/features/schedule/ui/add_task_sheet.dart';
import 'package:chronosky/features/alarms/ui/alarms_panel.dart';
import 'package:chronosky/features/purchases/ui/purchase_sheet.dart';
import 'package:chronosky/features/purchases/ui/receipt_import_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/mocks.dart';
import '../helpers/populated_screen.dart';
import '../helpers/responsive_matrix.dart';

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
    'Receipts': () => const PurchasesView(),
    // Pushed from Profile rather than a tab, but still a full screen.
    'Insights': () => const InsightsScreen(),
    'Tasks': () => const TodoListView(),
    'Profile': () => const ProfileView(),
    'Edit purchase sheet': () => PurchaseSheet(editing: longPurchaseFixture()),
    // Long names, a duplicate flag, a price and the missing-date warning: the
    // widest the review gets.
    'Receipt review': () => ReceiptReviewScreen(
          receipt: ParsedReceipt(
            store: 'Home Depot',
            orderNumber: 'WM12345678',
            items: [
              ParsedReceiptItem(
                name: longPurchaseFixture().itemName,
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
            await pumpPopulatedScreen(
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
