import 'package:chronosky/features/purchases/data/purchase_model.dart';
import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/features/schedule/ui/deadline_chips.dart';

/// Return and warranty deadlines as the schedule shows them, by day.
///
/// A deadline is shown while it can still be acted on: the last day to
/// return while the purchase is undecided, and the warranty's end unless the
/// item went back. The same rules as the Receipts tab and its reminders, so
/// the three never disagree. Built once per change to the purchases and
/// indexed by day, since the schedule asks once per day it draws.
class PurchaseScheduleDeadlines implements ScheduleDeadlines {
  PurchaseScheduleDeadlines(
    Iterable<Purchase> purchases, {
    required bool includeDemo,
  }) : _byDay = _index(purchases, includeDemo: includeDemo);

  final Map<CalendarDate, List<ScheduleDeadline>> _byDay;

  static Map<CalendarDate, List<ScheduleDeadline>> _index(
    Iterable<Purchase> purchases, {
    required bool includeDemo,
  }) {
    final byDay = <CalendarDate, List<ScheduleDeadline>>{};
    void add(CalendarDate day, ScheduleDeadline deadline) =>
        (byDay[day] ??= []).add(deadline);

    for (final p in purchases) {
      if (p.isDemo && !includeDemo) continue;
      final returnBy = p.returnBy;
      if (returnBy != null && p.status == PurchaseStatus.open) {
        add(
          returnBy,
          ScheduleDeadline(
            id: '${p.id}-return',
            title: p.itemName,
            kind: ScheduleDeadlineKind.returnBy,
          ),
        );
      }
      final warrantyEnds = p.warrantyEndsOn;
      if (warrantyEnds != null && p.status != PurchaseStatus.returned) {
        add(
          warrantyEnds,
          ScheduleDeadline(
            id: '${p.id}-warranty',
            title: p.itemName,
            kind: ScheduleDeadlineKind.warrantyEnds,
          ),
        );
      }
    }
    for (final list in byDay.values) {
      // Returns first, since missing one costs money; then by name, then id
      // so the order never flickers between rebuilds.
      list.sort((a, b) {
        final byKind = a.kind.index.compareTo(b.kind.index);
        if (byKind != 0) return byKind;
        final byTitle = a.title.toLowerCase().compareTo(b.title.toLowerCase());
        return byTitle != 0 ? byTitle : a.id.compareTo(b.id);
      });
    }
    return byDay;
  }

  @override
  List<ScheduleDeadline> on(DateTime date) =>
      _byDay[CalendarDate.fromDateTime(date)] ?? const [];
}
