import 'package:flutter_test/flutter_test.dart';

import '../../tool/release.dart';

void main() {
  group('bumpVersion', () {
    test('patch, minor and major reset what follows; build always rises', () {
      expect(bumpVersion('1.2.3+7', 'patch'), '1.2.4+8');
      expect(bumpVersion('1.2.3+7', 'minor'), '1.3.0+8');
      expect(bumpVersion('1.2.3+7', 'major'), '2.0.0+8');
    });

    test('refuses what it cannot read', () {
      expect(() => bumpVersion('1.2.3', 'patch'), throwsFormatException);
      expect(() => bumpVersion('1.2.3+1', 'huge'), throwsFormatException);
    });
  });

  test('reads and replaces the pubspec version', () {
    const pubspec = 'name: chronosky\nversion: 1.0.0+1\n\nenvironment:\n';
    expect(pubspecVersion(pubspec), '1.0.0+1');
    expect(
      withPubspecVersion(pubspec, '1.0.1+2'),
      'name: chronosky\nversion: 1.0.1+2\n\nenvironment:\n',
    );
  });

  group('cutChangelog', () {
    const first = '''
# Changelog

> **Nothing has been released yet.** No tags.
> Still none.

## [Unreleased]

### Added

- **A thing.** It works.

[Unreleased]: $repoUrl/commits/master
''';

    test('moves Unreleased under the version, dated, and links it', () {
      final out = cutChangelog(first, '1.1.0', '2026-12-20');

      expect(out, contains('## [Unreleased]\n\n## [1.1.0] - 2026-12-20\n'));
      expect(out, contains('### Added\n\n- **A thing.** It works.'));
      expect(out, isNot(contains('Nothing has been released yet')));
      expect(out, contains('[Unreleased]: $repoUrl/compare/v1.1.0...HEAD'));
      expect(out, contains('[1.1.0]: $repoUrl/releases/tag/v1.1.0'));
    });

    test('a later release compares with the one before', () {
      final once = cutChangelog(first, '1.1.0', '2026-12-20');
      final withMore = once.replaceFirst(
        '## [Unreleased]\n',
        '## [Unreleased]\n\n### Fixed\n\n- A bug.\n',
      );

      final out = cutChangelog(withMore, '1.1.1', '2027-01-05');

      expect(out, contains('[1.1.1]: $repoUrl/compare/v1.1.0...v1.1.1'));
      expect(out, contains('[1.1.0]: $repoUrl/releases/tag/v1.1.0'));
      expect(releaseNotes(out, '1.1.1'), '### Fixed\n\n- A bug.');
      expect(
        releaseNotes(out, '1.1.0'),
        '### Added\n\n- **A thing.** It works.',
      );
    });

    test('refuses a release with nothing in it', () {
      final once = cutChangelog(first, '1.1.0', '2026-12-20');
      expect(
        () => cutChangelog(once, '1.1.1', '2027-01-05'),
        throwsFormatException,
      );
    });
  });

  test('notes for a version that was never cut are null', () {
    expect(releaseNotes('## [Unreleased]\n\n- x\n', '9.9.9'), isNull);
  });
}
