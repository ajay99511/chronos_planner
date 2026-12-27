import 'package:flutter_test/flutter_test.dart';

import '../../tool/device_data_check.dart';

Snapshot snap(int version, Map<String, int> counts) =>
    Snapshot(schemaVersion: version, counts: counts, sha256: '');

void main() {
  group('compareSnapshots', () {
    test('the same or more rows, and new tables, lose nothing', () {
      final c = compareSnapshots(
        snap(18, {'purchases': 3, 'tasks': 10}),
        snap(19, {'purchases': 3, 'tasks': 12, 'receipt_findings': 0}),
      );
      expect(c.lost, isFalse);
      expect(c.lines.last, 'No rows lost.');
      expect(c.lines, contains('  + receipt_findings: new table, 0 rows'));
    });

    test('fewer rows in any table is data lost', () {
      final c = compareSnapshots(
        snap(19, {'purchases': 3, 'tasks': 10}),
        snap(19, {'purchases': 1, 'tasks': 10}),
      );
      expect(c.lost, isTrue);
      expect(c.lines, contains('  ! purchases: 3 -> 1 rows (2 lost)'));
      expect(c.lines.last, 'DATA LOST.');
    });

    test('a removed table is lost only if it had rows', () {
      expect(
        compareSnapshots(snap(19, {'old': 0}), snap(19, {})).lost,
        isFalse,
      );
      expect(
        compareSnapshots(snap(19, {'old': 2}), snap(19, {})).lost,
        isTrue,
      );
    });

    test('a schema version going down is reported as a loss', () {
      final c = compareSnapshots(snap(19, {}), snap(18, {}));
      expect(c.lost, isTrue);
    });
  });

  test('a snapshot survives its JSON file', () {
    const s = Snapshot(
      schemaVersion: 19,
      counts: {'tasks': 4},
      sha256: 'ab',
    );
    final back = Snapshot.fromJson(s.toJson());
    expect(back.schemaVersion, 19);
    expect(back.counts, {'tasks': 4});
    expect(back.sha256, 'ab');
  });

  group('install failures are explained', () {
    test('a different signing key', () {
      expect(
        explainInstallFailure(
          'Failure [INSTALL_FAILED_UPDATE_INCOMPATIBLE: Existing package '
          'signatures do not match]',
        ),
        contains('signed with a different key'),
      );
    });

    test('a lower build number', () {
      expect(
        explainInstallFailure('Failure [INSTALL_FAILED_VERSION_DOWNGRADE]'),
        contains('build number'),
      );
    });

    test('anything else shows adb output instead', () {
      expect(explainInstallFailure('Failure [SOMETHING_NEW]'), isNull);
    });
  });

  test('run-as failures are explained', () {
    expect(
      explainRunAsFailure('run-as: package not debuggable: x'),
      contains('debug build'),
    );
    expect(
      explainRunAsFailure('run-as: unknown package: x'),
      contains('not installed'),
    );
    expect(explainRunAsFailure('cat: x: No such file'), contains('open it'));
  });
}
