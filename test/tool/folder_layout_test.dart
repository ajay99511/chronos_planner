import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Holds lib/ and test/ to the feature-folder layout (ADR 0019).
///
/// The layer folders were removed in one move; without this, the first file
/// dropped into a recreated `lib/ui/widgets/` would start the old layout
/// growing back next to the new one.
void main() {
  const allowedTopLevel = {
    'app',
    'core',
    'design_system',
    'domain',
    'features',
    'persistence',
  };
  const featureLayers = {'ui', 'state', 'services', 'data', 'receipts'};

  test('lib/ holds only main.dart and the agreed top-level folders', () {
    // Code only: folders and Dart files. Notes and other non-code files at
    // the top of lib/ are not a layout question.
    final entries = Directory('lib')
        .listSync()
        .where((e) => e is Directory || e.path.endsWith('.dart'))
        .map((e) => e.uri.pathSegments.where((s) => s.isNotEmpty).last);
    final unexpected = entries
        .where((name) => name != 'main.dart' && !allowedTopLevel.contains(name))
        .toList();
    expect(
      unexpected,
      isEmpty,
      reason: 'put new code under lib/features/<feature>/ or a shared folder '
          '(see AGENTS.md "Where code goes")',
    );
  });

  test('test/ mirrors lib/: same top-level folders, plus helpers and tool', () {
    final allowed = {...allowedTopLevel, 'helpers', 'tool'};
    final unexpected = Directory('test')
        .listSync()
        .where((e) => e is Directory || e.path.endsWith('.dart'))
        .map((e) => e.uri.pathSegments.where((s) => s.isNotEmpty).last)
        .where((name) => !allowed.contains(name))
        .toList();
    expect(
      unexpected,
      isEmpty,
      reason: "put a test beside its code's path: lib/x/y.dart -> "
          'test/x/y_test.dart',
    );
  });

  test('every feature with tests has a matching lib/ feature folder', () {
    final features = Directory('test/features');
    if (!features.existsSync()) return;
    for (final dir in features.listSync().whereType<Directory>()) {
      final name = dir.uri.pathSegments.where((s) => s.isNotEmpty).last;
      expect(
        Directory('lib/features/$name').existsSync(),
        isTrue,
        reason: 'test/features/$name has no lib/features/$name',
      );
    }
  });

  test('every feature folder uses the shared inner layout', () {
    for (final feature
        in Directory('lib/features').listSync().whereType<Directory>()) {
      final inner = feature
          .listSync()
          .map((e) => e.uri.pathSegments.where((s) => s.isNotEmpty).last)
          .where((name) => !featureLayers.contains(name))
          .toList();
      expect(
        inner,
        isEmpty,
        reason: '${feature.path} should contain only $featureLayers',
      );
    }
  });
}
