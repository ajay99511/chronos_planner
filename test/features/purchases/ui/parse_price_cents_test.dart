import 'package:flutter_test/flutter_test.dart';

import 'package:chronosky/features/purchases/ui/purchase_sheet.dart';

void main() {
  test('blank means no price', () {
    expect(parsePriceCents(''), isNull);
    expect(parsePriceCents('  '), isNull);
  });

  test('reads the ways people type an amount', () {
    expect(parsePriceCents('49.99'), 4999);
    expect(parsePriceCents('49,99'), 4999);
    expect(parsePriceCents(r'$49'), 4900);
    expect(parsePriceCents('49.5'), 4950);
    expect(parsePriceCents('1,299.99'), 129999);
    expect(parsePriceCents('0'), 0);
  });

  test('reports anything else rather than guessing', () {
    expect(() => parsePriceCents('abc'), throwsFormatException);
    expect(() => parsePriceCents('4.999'), throwsFormatException);
    expect(() => parsePriceCents('1.2.3'), throwsFormatException);
  });
}
