import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:chronosky/app/home_screen.dart';
import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/features/analytics/ui/insights_screen.dart';
import 'package:chronosky/features/purchases/data/policy_length.dart';
import 'package:chronosky/features/purchases/receipts/receipt_parser.dart';
import 'package:chronosky/features/purchases/ui/purchases_view.dart';
import 'package:chronosky/features/purchases/ui/receipt_review_screen.dart';
import 'package:chronosky/features/workspace/state/todo_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../helpers/mocks.dart';
import '../helpers/widget_harness.dart';
import 'store_snapshots/capture.dart';
import 'store_snapshots/device_frame.dart';
import 'store_snapshots/marketing.dart';
import 'store_snapshots/synthetic_world.dart';

/// Google Play listing images: the feature graphic, eight phone screenshots
/// and two tablet ones, written to `snapshots/` (see snapshots/README.md).
///
/// Each is the real app (its theme, widgets and the bundled Inter font)
/// running on invented data inside a marketing frame, drawn headlessly by
/// `flutter test`; no emulator, no personal data, no third-party brands.
///
/// Skipped in CI and once the images exist, so ordinary test runs stay
/// fast and never rewrite tracked files. To regenerate:
///   touch snapshots/.regenerate && flutter test test/tool/play_store_snapshots_test.dart
/// To preview elsewhere without touching snapshots/:
///   flutter test test/tool/play_store_snapshots_test.dart `--dart-define=SNAP_OUT=some/dir`
const _previewDir = String.fromEnvironment('SNAP_OUT');
final String _outDir = _previewDir.isEmpty ? 'snapshots' : _previewDir;

/// Every file this writes, in Play Console order.
const snapshotFiles = [
  '00_feature_graphic_1024x500.png',
  '01_schedule_week_at_a_glance.png',
  '02_add_task_in_seconds.png',
  '03_receipts_return_windows.png',
  '04_scan_receipt_on_device.png',
  '05_insights_energy_peaks.png',
  '06_alarms_that_ring.png',
  '07_workplans_reusable_days.png',
  '08_personalize_reminder_sounds.png',
  '09_tablet_schedule.png',
  '10_tablet_receipts.png',
];

String? _skipReason() {
  if (_previewDir.isNotEmpty) return null;
  if (Platform.environment['CI'] == 'true') return 'not run in CI';
  if (File('snapshots/.regenerate').existsSync()) return null;
  final all = snapshotFiles.every((f) => File('snapshots/$f').existsSync());
  return all ? 'snapshots/ is complete; add snapshots/.regenerate' : null;
}

Finder _inDevice(Finder finder, {int device = 0}) => find.descendant(
      of: find.byType(AppOnDevice).at(device),
      matching: finder,
    );

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

Future<void> _openTab(WidgetTester tester, String label, {int device = 0}) =>
    tester.tap(_inDevice(find.text(label), device: device).last);

/// One phone screenshot: its copy and how to reach its screen.
class _PhoneSlide {
  const _PhoneSlide(
    this.file,
    this.pill,
    this.icon,
    this.first,
    this.second,
    this.subtitle,
    this.prepare,
  );

  final String file;
  final String pill;
  final IconData icon;
  final String first;
  final String second;
  final String subtitle;
  final Future<void> Function(WidgetTester, NavigatorState) prepare;
}

Future<void> _none(WidgetTester tester, NavigatorState nav) async {}

final _phoneSlides = [
  _PhoneSlide(
    snapshotFiles[1],
    'Planner',
    Icons.calendar_today,
    'Your whole week,',
    'at a glance',
    'Tasks, reminders and energy levels in one calm, rolling schedule.',
    _none,
  ),
  _PhoneSlide(
    snapshotFiles[2],
    'Quick add',
    Icons.bolt,
    'Add a task',
    'in seconds',
    'Pick a length, or let it find you a free time.',
    (tester, nav) async {
      await tester.tap(_inDevice(find.text('ADD TASK')));
      await _settle(tester);
      await tester.enterText(
        _inDevice(find.byType(TextField)).first,
        'Book flights for the summit',
      );
      FocusManager.instance.primaryFocus?.unfocus();
      // A free time from the user's own energy history, explained.
      await tester
          .ensureVisible(_inDevice(find.byKey(const Key('suggest-time'))));
      await _settle(tester);
      await tester.tap(_inDevice(find.byKey(const Key('suggest-time'))));
    },
  ),
  _PhoneSlide(
    snapshotFiles[3],
    'Returns & warranties',
    Icons.receipt_long,
    'Never miss a',
    'return window',
    'Every purchase counts down to its last return day and warranty end.',
    (tester, nav) => _openTab(tester, 'Receipts'),
  ),
  _PhoneSlide(
    snapshotFiles[4],
    'On-device scan',
    Icons.document_scanner_outlined,
    'Scan a receipt.',
    'We do the typing.',
    'Read on your phone and never uploaded.',
    (tester, nav) async {
      final today = CalendarDate.today();
      unawaited(
        nav.push(
          MaterialPageRoute<void>(
            builder: (_) => ReceiptReviewScreen(
              receipt: ParsedReceipt(
                store: 'Northwind Electronics',
                date: today.addDays(-1),
                orderNumber: 'NW-48213-7730',
                returnWindowDays: 30,
                warranty: const PolicyLength(1, DurationUnit.year),
                items: [
                  const ParsedReceiptItem(
                    name: 'Wireless earbuds',
                    priceCents: 12999,
                  ),
                  const ParsedReceiptItem(
                    name: 'Phone case, clear',
                    priceCents: 1899,
                  ),
                  ParsedReceiptItem(
                    name: 'USB-C cable, 2 m',
                    priceCents: 1499,
                    seller: 'Cobalt Cables',
                    returnBy: today.addDays(20),
                  ),
                ],
              ),
              sourceText: '',
            ),
          ),
        ),
      );
    },
  ),
  _PhoneSlide(
    snapshotFiles[5],
    'Insights',
    Icons.insights,
    'See when you',
    'work best',
    'Your energy peaks, worked out from your own history, on your phone.',
    (tester, nav) async {
      unawaited(nav.push(InsightsScreen.route()));
      await _settle(tester);
      await tester.drag(
        _inDevice(find.byType(Scrollable)).first,
        const Offset(0, -305),
      );
    },
  ),
  _PhoneSlide(
    snapshotFiles[6],
    'Alarms',
    Icons.alarm,
    'Alarms that',
    'actually ring',
    'Alarms, timers and reminders ring with Chronos closed.',
    (tester, nav) async {
      await _openTab(tester, 'Tasks');
      await _settle(tester);
      await tester.tap(_inDevice(find.text('Alarms')).first);
    },
  ),
  _PhoneSlide(
    snapshotFiles[7],
    'WorkPlans',
    Icons.layers_outlined,
    'Reuse your',
    'perfect day',
    'Save a day as a plan, then apply it to any week.',
    (tester, nav) => _openTab(tester, 'Plans'),
  ),
  _PhoneSlide(
    snapshotFiles[8],
    'Personalize',
    Icons.music_note,
    'Make it',
    'sound like you',
    'Gentle tones, your phone sounds, or a song you pick.',
    (tester, nav) => _openTab(tester, 'Profile'),
  ),
];

void main() {
  final skip = _skipReason();

  setUpAll(() async {
    // setUpAll runs even when every test is skipped; loading fonts (and
    // downloading the emoji font) is for drawing only.
    if (skip != null) return;
    registerCommonFallbacks();
    await loadSnapshotFonts();
  });

  /// Pumps [card] at its own size under providers full of invented data.
  Future<void> mount(WidgetTester tester, Widget card, Size size) async {
    final world = SyntheticWorld.create();
    await pumpWithProviders(
      tester,
      ChangeNotifierProvider<TodoProvider>.value(
        value: world.todos,
        child: Align(alignment: Alignment.topLeft, child: card),
      ),
      scheduleProvider: world.schedule,
      analyticsProvider: world.analytics,
      notificationCoordinator: world.coordinator,
      purchaseProvider: world.purchases,
      storePolicyProvider: world.policies,
      surfaceSize: size,
    );
    await _settle(tester);
  }

  testWidgets(snapshotFiles[0], skip: skip != null, (tester) async {
    final key = GlobalKey();
    late List<int> icon;
    await tester.runAsync(() async {
      icon = await File('assets/icon/app_icon_foreground.png').readAsBytes();
    });
    await mount(
      tester,
      RepaintBoundary(
        key: key,
        child: FeatureGraphic(
          icon: Uint8List.fromList(icon),
          back: const AppOnDevice(home: ChronosHome()),
          // Its navigation bar is below the graphic's edge, so it opens
          // straight on the Receipts screen.
          front: const AppOnDevice(
            home: Scaffold(body: SafeArea(child: PurchasesView())),
          ),
        ),
      ),
      FeatureGraphic.size,
    );
    // Image.memory decodes off the test clock.
    await tester.runAsync(() async {
      await precacheImage(
        MemoryImage(Uint8List.fromList(icon)),
        tester.element(find.byType(FeatureGraphic)),
      );
    });
    await _settle(tester);
    await capturePng(
      tester,
      key,
      '$_outDir/${snapshotFiles[0]}',
      pixelRatio: 2,
    );
  });

  for (final (i, slide) in _phoneSlides.indexed) {
    testWidgets(slide.file, skip: skip != null, (tester) async {
      final key = GlobalKey();
      final nav = GlobalKey<NavigatorState>();
      await mount(
        tester,
        RepaintBoundary(
          key: key,
          child: PhoneCard(
            seed: i,
            pill: slide.pill,
            pillIcon: slide.icon,
            first: slide.first,
            second: slide.second,
            subtitle: slide.subtitle,
            device: AppOnDevice(home: const ChronosHome(), navigatorKey: nav),
          ),
        ),
        PhoneCard.size,
      );
      await slide.prepare(tester, nav.currentState!);
      await _settle(tester);
      await capturePng(tester, key, '$_outDir/${slide.file}', pixelRatio: 3);
    });
  }

  // Wide enough that the schedule's content area (beside the sidebar)
  // reaches its 800-pt two-column layout.
  const tablet = Size(1152, 720);
  final tabletSlides = [
    (
      snapshotFiles[9],
      'Tablet & desktop',
      Icons.tablet_mac,
      'More room',
      'to plan',
      'A sidebar and two columns of tasks on tablets and desktops.',
      null as String?,
    ),
    (
      snapshotFiles[10],
      'Tablet & desktop',
      Icons.receipt_long,
      'Deadlines,',
      'in one view',
      'See what is still refundable and what is due next.',
      'Receipts',
    ),
  ];
  for (final (i, s) in tabletSlides.indexed) {
    testWidgets(s.$1, skip: skip != null, (tester) async {
      final key = GlobalKey();
      await mount(
        tester,
        RepaintBoundary(
          key: key,
          child: TabletCard(
            seed: 10 + i,
            pill: s.$2,
            pillIcon: s.$3,
            first: s.$4,
            second: s.$5,
            subtitle: s.$6,
            deviceSize: tablet,
            device: const AppOnDevice(home: ChronosHome(), size: tablet),
          ),
        ),
        TabletCard.size,
      );
      if (s.$7 != null) {
        await _openTab(tester, s.$7!);
        await _settle(tester);
      }
      await capturePng(tester, key, '$_outDir/${s.$1}', pixelRatio: 2);
    });
  }
}
