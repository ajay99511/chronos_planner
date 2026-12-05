import 'package:flutter/foundation.dart';

/// One run of text that OCR found, with where it sits on the image.
@immutable
class OcrFragment {
  const OcrFragment({
    required this.text,
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  });

  final String text;
  final double left;
  final double top;
  final double right;
  final double bottom;

  double get _centre => (top + bottom) / 2;
  double get _height => bottom - top;
}

/// A fragment that is a value belonging to whatever sits to its left: a
/// price, an amount, a quantity, a product code with a till flag. These are
/// joined to their row however far right they are printed, because that is
/// how a receipt pairs a name with its price.
final RegExp _value = RegExp(
  r'^[-−]?\$?\s?\d[\d,]*(?:\.\d{2})?(?:\s+[A-Z]{1,2})?$',
);

/// Rebuilds the reading lines of a receipt, invoice or order page from OCR
/// fragments.
///
/// ## Why this is needed
/// OCR engines group text into *blocks* by proximity. On a till slip the item
/// names form one column and the prices another, so read block by block
/// "ONN 32IN ROKU TV" and "98.00" arrive dozens of lines apart and nothing
/// downstream can pair them. Rows are rebuilt by geometry instead: fragments
/// whose vertical centres fall within half a line-height of each other are on
/// the same printed row, and within a row they read left to right.
///
/// ## Columns
/// An order page is the opposite case: "Ship to", "Payment method" and
/// "Order summary" sit side by side, and joining them would produce
/// "1708 Gold Cir Amazon Gift Card Item(s) Subtotal: \$79.98". So a row is
/// split wherever the gap between two fragments is wider than
/// [columnGapLines] line-heights — unless the right-hand fragment is a value
/// (a price, an amount, a code), which always joins what is to its left.
///
/// ## Paragraphs
/// A blank line is emitted wherever the vertical gap between two rows is
/// wider than a line, so the parser can tell a wrapped item name (no gap)
/// from the delivery note printed above it (a gap).
///
/// Tolerates the slight skew of a hand-held photo, because each fragment is
/// compared with the row's running centre rather than with a fixed band.
List<String> rowsFromFragments(List<OcrFragment> fragments) {
  final sorted = [
    for (final f in fragments)
      if (f.text.trim().isNotEmpty) f,
  ]..sort((a, b) => a._centre.compareTo(b._centre));

  final rows = <List<OcrFragment>>[];
  final centres = <double>[];
  final heights = <double>[];

  for (final fragment in sorted) {
    final last = rows.length - 1;
    final tolerance = last < 0
        ? 0
        : (heights[last] < fragment._height
                ? heights[last]
                : fragment._height) /
            2;
    if (last >= 0 && (fragment._centre - centres[last]).abs() <= tolerance) {
      final row = rows[last]..add(fragment);
      centres[last] =
          row.map((f) => f._centre).reduce((a, b) => a + b) / row.length;
      heights[last] =
          row.map((f) => f._height).reduce((a, b) => a + b) / row.length;
    } else {
      rows.add([fragment]);
      centres.add(fragment._centre);
      heights.add(fragment._height);
    }
  }

  final lines = <String>[];
  double? previousBottom;
  double? previousHeight;
  for (var r = 0; r < rows.length; r++) {
    final row = rows[r]..sort((a, b) => a.left.compareTo(b.left));
    final top = row.map((f) => f.top).reduce((a, b) => a < b ? a : b);
    final bottom = row.map((f) => f.bottom).reduce((a, b) => a > b ? a : b);
    if (previousBottom != null &&
        top - previousBottom > (previousHeight! + heights[r]) / 2) {
      lines.add('');
    }
    lines.addAll(_segments(row, heights[r]));
    previousBottom = bottom;
    previousHeight = heights[r];
  }
  return lines;
}

/// How many line-heights of empty space separate two columns.
@visibleForTesting
const double columnGapLines = 2.5;

List<String> _segments(List<OcrFragment> row, double lineHeight) {
  final segments = <List<OcrFragment>>[];
  for (final fragment in row) {
    final current = segments.isEmpty ? null : segments.last;
    final gap = current == null ? 0 : fragment.left - current.last.right;
    if (current != null &&
        (gap <= lineHeight * columnGapLines ||
            _value.hasMatch(fragment.text.trim()))) {
      current.add(fragment);
    } else {
      segments.add([fragment]);
    }
  }
  return [
    for (final segment in segments) segment.map((f) => f.text.trim()).join(' '),
  ];
}
