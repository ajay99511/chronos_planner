import 'package:flutter_test/flutter_test.dart';

// The tool lives outside lib/ on purpose -- it is not shipped -- so it is
// reached by path rather than through the package.
import '../../tool/feature_map.dart';

void main() {
  group('globToRegExp', () {
    bool matches(String glob, String path) => globToRegExp(glob).hasMatch(path);

    test('a plain path matches only itself', () {
      expect(matches('lib/main.dart', 'lib/main.dart'), isTrue);
      expect(matches('lib/main.dart', 'lib/main.dart.bak'), isFalse);
      expect(matches('lib/main.dart', 'xlib/main.dart'), isFalse);
    });

    test('dots are literal, not regex wildcards', () {
      expect(matches('lib/a.dart', 'lib/aXdart'), isFalse);
    });

    test('* stays within one directory', () {
      expect(matches('lib/*.dart', 'lib/main.dart'), isTrue);
      expect(matches('lib/*.dart', 'lib/ui/strings.dart'), isFalse);
    });

    test('** spans directories, including none', () {
      expect(
        matches('lib/data/local/**', 'lib/data/local/tables.dart'),
        isTrue,
      );
      expect(
        matches('lib/data/local/**', 'lib/data/local/daos/task_dao.dart'),
        isTrue,
      );
      expect(matches('test/**/x_test.dart', 'test/x_test.dart'), isTrue);
      expect(matches('test/**/x_test.dart', 'test/a/b/x_test.dart'), isTrue);
    });
  });

  // The same validation CI runs, so a plain `flutter test` catches an unmapped
  // new file or an undeclared feature dependency before a push does.
  test('docs/features/features.yaml agrees with the code', () {
    final map = FeatureMap.load(Repo.load());
    expect(map.validate(), isEmpty);
  });
}
