import 'package:chronosky/features/purchases/services/purchase_schedule_deadlines.dart';
import 'package:chronosky/features/purchases/data/purchase_model.dart';
import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/features/schedule/ui/deadline_chips.dart';
import 'package:flutter_test/flutter_test.dart';

/// Which return and warranty deadlines the schedule shows, and on which day.
/// The rules must match the Returns tab and its reminders.
void main() {
  // Bought 1 December 2026: 30-day return ends 31 December, 12-month
  // warranty ends 1 December 2027.
  final bought = CalendarDate(2026, 12, 1);
  final lastReturnDay = DateTime(2026, 12, 31);
  final warrantyEnd = DateTime(2027, 12, 1);

  Purchase purchase({
    String id = 'p1',
    String name = 'Headphones',
    PurchaseStatus status = PurchaseStatus.open,
    bool isDemo = false,
    int? warrantyMonths = 12,
  }) =>
      Purchase(
        id: id,
        itemName: name,
        startDate: bought,
        createdAt: DateTime(2026, 12, 1),
        updatedAt: DateTime(2026, 12, 1),
        returnWindowDays: 30,
        warranty: warrantyMonths == null
            ? null
            : PolicyLength(warrantyMonths, DurationUnit.month),
        status: status,
        isDemo: isDemo,
      );

  List<ScheduleDeadlineKind> kindsOn(
    DateTime day,
    List<Purchase> purchases, {
    bool includeDemo = false,
  }) =>
      [
        for (final d in PurchaseScheduleDeadlines(
          purchases,
          includeDemo: includeDemo,
        ).on(day))
          d.kind,
      ];

  test('an undecided purchase shows its last return day and warranty end', () {
    final list = [purchase()];
    expect(kindsOn(lastReturnDay, list), [ScheduleDeadlineKind.returnBy]);
    expect(kindsOn(warrantyEnd, list), [ScheduleDeadlineKind.warrantyEnds]);
    expect(kindsOn(DateTime(2026, 12, 30), list), isEmpty);
  });

  test('any time of day counts as that calendar day', () {
    expect(
      kindsOn(lastReturnDay.add(const Duration(hours: 23)), [purchase()]),
      [ScheduleDeadlineKind.returnBy],
    );
  });

  test('a kept item keeps its warranty but drops the return', () {
    final kept = [purchase(status: PurchaseStatus.kept)];
    expect(kindsOn(lastReturnDay, kept), isEmpty);
    expect(kindsOn(warrantyEnd, kept), [ScheduleDeadlineKind.warrantyEnds]);
  });

  test('a returned item shows nothing', () {
    final returned = [purchase(status: PurchaseStatus.returned)];
    expect(kindsOn(lastReturnDay, returned), isEmpty);
    expect(kindsOn(warrantyEnd, returned), isEmpty);
  });

  test('sample purchases follow the sample-content switch', () {
    final sample = [purchase(isDemo: true)];
    expect(kindsOn(lastReturnDay, sample), isEmpty);
    expect(
      kindsOn(lastReturnDay, sample, includeDemo: true),
      [ScheduleDeadlineKind.returnBy],
    );
  });

  test('returns come first, then by name, on a shared day', () {
    // Bought a year earlier, so its warranty ends the day the others'
    // return windows do.
    final older = Purchase(
      id: 'old',
      itemName: 'Blender',
      startDate: CalendarDate(2025, 12, 31),
      createdAt: DateTime(2025, 12, 31),
      updatedAt: DateTime(2025, 12, 31),
      warranty: const PolicyLength(12, DurationUnit.month),
    );
    final deadlines = PurchaseScheduleDeadlines(
      [
        older,
        purchase(id: 'b', name: 'zebra lamp', warrantyMonths: null),
        purchase(id: 'a', name: 'Apple TV', warrantyMonths: null),
      ],
      includeDemo: false,
    ).on(lastReturnDay);
    expect(
      [for (final d in deadlines) d.label],
      [
        'Last day to return Apple TV',
        'Last day to return zebra lamp',
        'Warranty ending: Blender',
      ],
    );
  });
}
