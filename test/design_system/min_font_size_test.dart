import 'dart:io';

import 'package:chronosky/design_system/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';

/// Source-level guards for readability that widget tests cannot see.
///
/// The contrast guideline only measures what a test happens to render; these
/// scan all of lib/ so a dialog no test opens cannot slip under the floor.
void main() {
  final sources = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart') && !f.path.endsWith('.g.dart'))
      .toList();

  List<String> offenders(RegExp pattern, bool Function(Match) bad) => [
        for (final file in sources)
          for (final (i, line) in file.readAsLinesSync().indexed)
            for (final m in pattern.allMatches(line))
              if (bad(m)) '${file.path}:${i + 1}: ${line.trim()}',
      ];

  test('no literal font size is below AppTextStyles.minFontSize', () {
    final found = offenders(
      RegExp(r'fontSize:\s*(\d+(?:\.\d+)?)'),
      (m) => double.parse(m.group(1)!) < AppTextStyles.minFontSize,
    );
    expect(found, isEmpty,
        reason: 'use AppTextStyles.minFontSize (11) or larger:\n'
            '${found.join('\n')}',);
  });

  test('no white24/30/38 — they fail WCAG AA on every app surface', () {
    final found = offenders(
      RegExp(r'Colors\.white(24|30|38)\b'),
      (_) => true,
    );
    expect(found, isEmpty,
        reason: 'use AppColors.textTertiary:\n${found.join('\n')}',);
  });

  test('every font weight lib/ uses has a bundled Inter file', () {
    // Inter is bundled, not downloaded, so a weight with no file is
    // synthesised from the nearest one on a device: faux-bold, not Inter.
    final pubspec = File('pubspec.yaml').readAsStringSync();
    const files = {
      'w200': 'ExtraLight',
      'w400': 'Regular',
      'normal': 'Regular',
      'w500': 'Medium',
      'w600': 'SemiBold',
      'w700': 'Bold',
      'bold': 'Bold',
      'w800': 'ExtraBold',
      'w900': 'Black',
    };
    final used = {
      for (final file in sources)
        for (final m
            in RegExp(r'FontWeight\.(\w+)').allMatches(file.readAsStringSync()))
          m.group(1)!,
    };
    for (final weight in used) {
      final name = files[weight];
      expect(name, isNotNull,
          reason: 'FontWeight.$weight has no bundled Inter file; add '
              'assets/fonts/Inter-<Weight>.ttf, declare it in pubspec.yaml, and map it here',);
      expect(File('assets/fonts/Inter-$name.ttf').existsSync(), isTrue,
          reason: 'FontWeight.$weight needs assets/fonts/Inter-$name.ttf',);
      expect(pubspec, contains('assets/fonts/Inter-$name.ttf'),
          reason: 'declare Inter-$name.ttf under fonts: in pubspec.yaml',);
    }
  });
}
