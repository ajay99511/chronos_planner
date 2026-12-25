import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/features/purchases/data/policy_length.dart';
import 'package:chronosky/features/purchases/ui/purchase_sheet.dart';
import 'package:flutter_test/flutter_test.dart';

/// The line under the return-window field: a custom number of days has to be
/// visible as a date before it is saved, because the date is what a receipt
/// states and what the user will compare.
void main() {
  final start = CalendarDate(2026, 12, 1);

  test('a custom window shows the inclusive last day', () {
    expect(
      returnWindowHint('45', start),
      'Last day to return: Fri, Jan 15, 2027. Check your receipt.',
    );
  });

  test('one day means the day after the purchase', () {
    expect(returnWindowHint('1', start), contains('Wed, Dec 2, 2026'));
  });

  test('blank explains that it means not returnable', () {
    expect(returnWindowHint('  ', start), startsWith('Leave blank'));
  });

  test('out of range says the accepted range instead of a date', () {
    for (final raw in ['0', '366', '9999']) {
      expect(
        returnWindowHint(raw, start),
        'Enter 1 to 365 days (12 months) from the purchase date.',
        reason: raw,
      );
    }
  });

  test('weeks and months reach their exact calendar day', () {
    expect(
      returnWindowHint('2', start, unit: DurationUnit.week),
      startsWith('Last day to return: Tue, Dec 15, 2026'),
    );
    expect(
      returnWindowHint('1', start, unit: DurationUnit.month),
      startsWith('Last day to return: Fri, Jan 1, 2027'),
    );
    expect(returnWindowDaysFor(1, DurationUnit.month, start), 31);
    expect(
      returnWindowHint('13', start, unit: DurationUnit.month),
      startsWith('Enter 1 to 365 days'),
      reason: 'over a year once converted',
    );
  });
}
