import 'package:chronosky/features/purchases/receipts/ocr_layout.dart';
import 'package:flutter_test/flutter_test.dart';

/// OCR returns a receipt's names and prices as separate column blocks; the
/// parser needs them back on one printed row.
void main() {
  /// A fragment ten pixels wide per character, twenty high.
  OcrFragment at(String text, double left, double top, [double height = 20]) =>
      OcrFragment(
        text: text,
        left: left,
        top: top,
        right: left + text.length * 10,
        bottom: top + height,
      );

  test('a name column and a price column become rows again', () {
    // Delivered in block order — every name first, then every price — the
    // way a recogniser groups the two columns.
    final rows = rowsFromFragments([
      at('ONN 32IN ROKU TV', 10, 100),
      at('GV WHOLE MILK', 10, 130),
      at('SUBTOTAL', 10, 160),
      at('98.00 N', 300, 101),
      at('3.62 N', 300, 131),
      at('101.62', 300, 159),
    ]);

    expect(rows, [
      'ONN 32IN ROKU TV 98.00 N',
      'GV WHOLE MILK 3.62 N',
      'SUBTOTAL 101.62',
    ]);
  });

  test('a slightly skewed photo still pairs each row', () {
    // Each fragment further right sits a few pixels lower, as in a photo
    // taken at a small angle.
    final rows = rowsFromFragments([
      at('HAMMER', 10, 100),
      at('14.99', 300, 106),
      at('NAILS', 10, 130),
      at('3.49', 300, 136),
    ]);

    expect(rows, ['HAMMER 14.99', 'NAILS 3.49']);
  });

  test('fragments on one row read left to right', () {
    expect(
      rowsFromFragments([at('world', 70, 50), at('hello', 10, 52)]),
      ['hello world'],
    );
  });

  test('columns side by side stay separate lines', () {
    // An order page: address, payment and summary columns on one row. A
    // price still joins the label to its left, however far right it is.
    final rows = rowsFromFragments([
      at('100 Main St', 50, 240),
      at('Gift Card', 570, 241),
      at('Subtotal:', 1010, 245),
      at(r'$79.98', 1350, 243),
    ]);

    expect(rows, ['100 Main St', 'Gift Card', r'Subtotal: $79.98']);
  });

  test('a gap taller than a line becomes a paragraph break', () {
    // A wrapped name (no gap) under a delivery note (a gap).
    final rows = rowsFromFragments([
      at('Package was left in a locker', 50, 100),
      at('Rose gold watch, lavender', 220, 150),
      at('dial, crystal bezel', 220, 175),
    ]);

    expect(rows, [
      'Package was left in a locker',
      '',
      'Rose gold watch, lavender',
      'dial, crystal bezel',
    ]);
  });

  test('blank fragments and no fragments yield nothing', () {
    expect(rowsFromFragments([]), isEmpty);
    expect(rowsFromFragments([at('  ', 0, 0)]), isEmpty);
  });
}
