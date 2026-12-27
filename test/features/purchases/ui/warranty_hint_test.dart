import 'package:chronosky/domain/calendar_date.dart';
import 'package:chronosky/features/purchases/data/policy_length.dart';
import 'package:chronosky/features/purchases/ui/purchase_sheet.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final start = CalendarDate(2026, 12, 1);

  test('says when cover ends, as a date to check', () {
    expect(warrantyHint('12', start), 'Covered until Wed, Dec 1, 2027.');
  });

  test('blank means no warranty, not an error', () {
    expect(warrantyHint('  ', start), startsWith('Leave blank'));
  });

  test('out of range says what is accepted', () {
    for (final raw in ['0', '241', 'x']) {
      expect(warrantyHint(raw, start), 'Enter 1 day to 20 years.', reason: raw);
    }
  });

  test('any unit gives its exact end date', () {
    expect(
      warrantyHint('90', start, unit: DurationUnit.day),
      'Covered until Mon, Mar 1, 2027.',
    );
    expect(
      warrantyHint('2', start, unit: DurationUnit.year),
      'Covered until Fri, Dec 1, 2028.',
    );
    expect(
      warrantyHint('21', start, unit: DurationUnit.year),
      'Enter 1 day to 20 years.',
    );
  });
}
