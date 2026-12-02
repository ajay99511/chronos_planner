import 'package:flutter/foundation.dart';

/// One run of text that OCR found, with where it sits on the image.
@immutable
class OcrFragment {
  const OcrFragment({
    required this.text,
    required this.left,
    required this.top,
    required this.bottom,
  });

  final String text;
  final double left;
  final double top;
  final double bottom;

  double get _centre => (top + bottom) / 2;
  double get _height => bottom - top;
}

/// Rebuilds the printed rows of a receipt from OCR fragments.
///
/// ## Why this is needed
/// OCR engines group text into *blocks* by proximity, and on a receipt the
/// item names form one column and the prices another. Read block by block,
/// "ONN 32IN ROKU TV" and "98.00" arrive dozens of lines apart, and nothing
/// downstream can pair them. Rows are rebuilt by geometry instead: fragments
/// whose vertical centres fall within half a line-height of each other are
/// on the same printed row, and within a row they read left to right.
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
    final last = rows.isEmpty ? -1 : rows.length - 1;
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

  return [
    for (final row in rows)
      (row..sort((a, b) => a.left.compareTo(b.left)))
          .map((f) => f.text.trim())
          .join(' '),
  ];
}
