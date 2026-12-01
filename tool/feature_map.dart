// Feature map: a hand-curated manifest of what the app does, checked against
// what the code actually imports.
//
//   dart run tool/feature_map.dart check            validate + fail if the map is stale
//   dart run tool/feature_map.dart render           regenerate FEATURE_MAP.md + feature_map.html
//   dart run tool/feature_map.dart impact [--base master] [paths...]
//                                                   which features a change touches
//
// Why a manifest *and* derived edges: business meaning (what a feature is for,
// which decision records govern it) cannot be inferred from code, and file
// links written by hand rot within a week. So humans own the first, the tool
// owns the second, and `check` refuses to let them disagree. See
// docs/features/README.md.

import 'dart:convert';
import 'dart:io';

import 'package:yaml/yaml.dart';

import 'feature_map_html.dart';

const _manifestPath = 'docs/features/features.yaml';
const _outputPath = 'docs/features/FEATURE_MAP.md';
const _htmlPath = 'docs/features/feature_map.html';

/// Every generated output with its renderer. `check` compares each against
/// disk; `render` writes each.
final _outputs = <String, String Function(FeatureMap)>{
  _outputPath: renderMarkdown,
  _htmlPath: renderHtml,
};
const _packagePrefix = 'package:chronosky/';

const _kinds = {'feature', 'foundation', 'shell'};
const _statuses = {'stable', 'beta', 'planned', 'deprecated'};

Future<void> main(List<String> args) async {
  final command = args.isEmpty ? 'check' : args.first;
  try {
    final repo = Repo.load();
    final map = FeatureMap.load(repo);
    switch (command) {
      case 'check':
        exitCode = _check(map);
      case 'render':
        exitCode = _render(map);
      case 'impact':
        exitCode = _impact(map, repo, args.skip(1).toList());
      default:
        stderr.writeln(
          'Unknown command "$command". Use check | render | impact.',
        );
        exitCode = 64;
    }
  } on FormatException catch (e) {
    stderr.writeln('$_manifestPath: ${e.message}');
    exitCode = 1;
  }
}

// ---------------------------------------------------------------------------
// Commands
// ---------------------------------------------------------------------------

int _check(FeatureMap map) {
  final problems = map.validate();
  for (final MapEntry(key: path, value: render) in _outputs.entries) {
    final file = File(path);
    final onDisk = file.existsSync() ? file.readAsStringSync() : '';
    if (_normalise(onDisk) != _normalise(render(map))) {
      problems.add(
        '$path is out of date. Run: dart run tool/feature_map.dart render',
      );
    }
  }
  for (final w in map.warnings()) {
    stdout.writeln('warning: $w');
  }
  if (problems.isEmpty) {
    stdout.writeln(
      'Feature map OK: ${map.features.length} features, '
      '${map.libFiles.length} source files, ${map.testFiles.length} test files.',
    );
    return 0;
  }
  for (final p in problems) {
    stderr.writeln('error: $p');
  }
  stderr
      .writeln('\n${problems.length} problem(s). See docs/features/README.md.');
  return 1;
}

int _render(FeatureMap map) {
  final problems = map.validate();
  // Render anyway: a half-right map is still the fastest way to see what is
  // wrong. The exit code keeps it from passing as done.
  for (final MapEntry(key: path, value: render) in _outputs.entries) {
    File(path).writeAsStringSync(render(map));
    stdout.writeln('Wrote $path');
  }
  for (final p in problems) {
    stderr.writeln('error: $p');
  }
  return problems.isEmpty ? 0 : 1;
}

int _impact(FeatureMap map, Repo repo, List<String> args) {
  var base = 'master';
  final paths = <String>[];
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--base' && i + 1 < args.length) {
      base = args[++i];
    } else {
      paths.add(args[i].replaceAll(r'\', '/'));
    }
  }
  final changed = paths.isNotEmpty ? paths.toSet() : repo.changedSince(base);
  if (changed.isEmpty) {
    stdout.writeln('No changes against $base.');
    return 0;
  }

  final touched = <String>{};
  final unmapped = <String>[];
  for (final path in changed) {
    final owners = map.featuresForPath(path);
    if (owners.isNotEmpty) {
      touched.addAll(owners);
    } else if ((path.startsWith('lib/') && path.endsWith('.dart')) ||
        path.endsWith('_test.dart')) {
      unmapped.add(path);
    }
  }

  // Tests cover the touched features and their direct dependents: the ring
  // most likely to break. The wider transitive ring is listed for awareness,
  // not tested by default -- through a dependency tangle it is nearly all.
  final direct = {
    for (final f in map.features)
      if (!touched.contains(f.id) && f.dependsOn.any(touched.contains)) f.id,
  };
  final further = map.dependentsOf(touched)
    ..removeAll(touched)
    ..removeAll(direct);
  final tests = <String>{
    for (final id in {...touched, ...direct}) ...map.testsOf(id),
  }.toList()
    ..sort();
  final adrs = <String>{for (final id in touched) ...map.byId[id]!.adrs}
      .toList()
    ..sort();

  final out = StringBuffer()
    ..writeln('Changed files: ${changed.length}')
    ..writeln('\nTouched features:');
  for (final id in touched.toList()..sort()) {
    final f = map.byId[id]!;
    out.writeln(
      '  - ${f.name} [$id]${f.risk == null ? '' : '\n      risk: ${f.risk}'}',
    );
  }
  void list(String heading, Set<String> ids) {
    out.writeln('\n$heading');
    if (ids.isEmpty) out.writeln('  (none)');
    for (final id in ids.toList()..sort()) {
      out.writeln('  - ${map.byId[id]!.name} [$id]');
    }
  }

  list('Direct dependents (their tests are included below):', direct);
  list('Further downstream (transitive; not tested by default):', further);
  if (adrs.isNotEmpty) {
    out.writeln('\nDecision records to re-read: ${adrs.join(', ')}');
  }
  if (unmapped.isNotEmpty) {
    out
      ..writeln('\nNot in the manifest (add them to $_manifestPath):')
      ..writeAll(unmapped.map((p) => '  - $p\n'));
  }
  out.writeln('\nTests to run:');
  out.writeln(
    tests.isEmpty ? '  (none mapped)' : '  flutter test ${tests.join(' ')}',
  );
  stdout.write(out);
  return 0;
}

String _normalise(String s) => s.replaceAll('\r\n', '\n').trimRight();

// ---------------------------------------------------------------------------
// Repository view
// ---------------------------------------------------------------------------

class Repo {
  Repo(this.files);

  /// Tracked plus untracked-but-not-ignored files that exist on disk, so a new
  /// file is caught before it is committed and `build/` never is.
  final List<String> files;

  static Repo load() {
    final result = Process.runSync(
      'git',
      ['ls-files', '--cached', '--others', '--exclude-standard'],
    );
    if (result.exitCode != 0) {
      throw FormatException('git ls-files failed: ${result.stderr}');
    }
    final files = (result.stdout as String)
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty && File(l).existsSync())
        .toSet()
        .toList()
      ..sort();
    return Repo(files);
  }

  Set<String> changedSince(String base) {
    Iterable<String> git(List<String> a) {
      final r = Process.runSync('git', a);
      if (r.exitCode != 0) return const [];
      return (r.stdout as String).split('\n').map((l) => l.trim());
    }

    return {
      ...git(['diff', '--name-only', '$base...HEAD']),
      ...git(['diff', '--name-only', 'HEAD']),
      ...git(['ls-files', '--others', '--exclude-standard']),
    }.where((l) => l.isNotEmpty).toSet();
  }
}

// ---------------------------------------------------------------------------
// Model
// ---------------------------------------------------------------------------

class Area {
  Area(this.id, this.name, this.summary);
  final String id;
  final String name;
  final String summary;
}

class Feature {
  Feature({
    required this.id,
    required this.name,
    required this.area,
    required this.kind,
    required this.status,
    required this.summary,
    required this.entry,
    required this.files,
    required this.tests,
    required this.assets,
    required this.adrs,
    required this.dependsOn,
    required this.risk,
  });

  final String id;
  final String name;
  final String area;
  final String kind;
  final String status;
  final String summary;
  final String? entry;
  final List<String> files;
  final List<String> tests;
  final List<String> assets;
  final List<String> adrs;
  final List<String> dependsOn;
  final String? risk;

  bool get isFoundation => kind == 'foundation';
  bool get isShell => kind == 'shell';
}

class FeatureMap {
  FeatureMap._(this.repo, this.areas, this.features);

  final Repo repo;
  final List<Area> areas;
  final List<Feature> features;
  late final Map<String, Feature> byId = {for (final f in features) f.id: f};

  late final List<String> libFiles = repo.files
      .where((f) => f.startsWith('lib/') && f.endsWith('.dart'))
      .where((f) => !f.endsWith('.g.dart'))
      .toList();
  late final List<String> testFiles = repo.files
      .where((f) => f.startsWith('test/') && f.endsWith('_test.dart'))
      .toList();

  /// file -> features that claim it. Shared files are allowed and common: a
  /// provider can serve two features without either owning it alone.
  late final Map<String, Set<String>> owners = _claim(libFiles, (f) => f.files);
  late final Map<String, Set<String>> testOwners =
      _claim(testFiles, (f) => f.tests);
  late final Map<String, Set<String>> assetOwners =
      _claim(repo.files, (f) => f.assets);

  late final Map<String, Set<String>> imports = {
    for (final file in libFiles) file: _importsOf(file),
  };

  static final _directive =
      RegExp(r'^\s*(?:import|export)\s[^;]*;', multiLine: true);
  static final _uri = RegExp(r"""['"]([^'"]+\.dart)['"]""");

  Set<String> _importsOf(String file) {
    final source = File(file).readAsStringSync();
    final dir = file.substring(0, file.lastIndexOf('/'));
    final result = <String>{};
    for (final d in _directive.allMatches(source)) {
      for (final u in _uri.allMatches(d.group(0)!)) {
        final uri = u.group(1)!;
        String? target;
        if (uri.startsWith(_packagePrefix)) {
          target = 'lib/${uri.substring(_packagePrefix.length)}';
        } else if (!uri.contains(':')) {
          target = _joinPath(dir, uri);
        }
        if (target != null && !target.endsWith('.g.dart')) result.add(target);
      }
    }
    return result;
  }

  Map<String, Set<String>> _claim(
    List<String> universe,
    List<String> Function(Feature) globs,
  ) {
    final result = <String, Set<String>>{};
    for (final f in features) {
      for (final g in globs(f)) {
        final re = globToRegExp(g);
        for (final path in universe.where(re.hasMatch)) {
          result.putIfAbsent(path, () => {}).add(f.id);
        }
      }
    }
    return result;
  }

  /// Feature-level edges observed in imports, with one example import each as
  /// evidence. An import inside a shared boundary (both files share an owner)
  /// is internal and produces no edge.
  late final Map<(String, String), String> observedEdges = () {
    final edges = <(String, String), String>{};
    for (final MapEntry(key: src, value: targets) in imports.entries) {
      final from = owners[src] ?? const <String>{};
      for (final dst in targets) {
        final to = owners[dst] ?? const <String>{};
        if (from.intersection(to).isNotEmpty) continue;
        for (final a in from) {
          for (final b in to) {
            edges.putIfAbsent((a, b), () => '$src -> $dst');
          }
        }
      }
    }
    return edges;
  }();

  List<String> validate() {
    final problems = <String>[];
    final areaIds = {for (final a in areas) a.id};

    for (final f in features) {
      if (!areaIds.contains(f.area)) {
        problems.add('${f.id}: unknown area "${f.area}"');
      }
      for (final d in f.dependsOn) {
        if (!byId.containsKey(d)) {
          problems.add('${f.id}: depends_on unknown feature "$d"');
        }
        if (d == f.id) problems.add('${f.id}: depends on itself');
        if (byId[d]?.isFoundation ?? false) {
          problems.add(
            '${f.id}: remove "$d" from depends_on -- foundation is implicit',
          );
        }
      }
      void globsMustMatch(
        String field,
        List<String> globs,
        Iterable<String> universe,
      ) {
        for (final g in globs) {
          final re = globToRegExp(g);
          if (!universe.any(re.hasMatch)) {
            problems.add(
              '${f.id}: $field entry "$g" matches no file (renamed or deleted?)',
            );
          }
        }
      }

      globsMustMatch('files', f.files, libFiles);
      globsMustMatch('tests', f.tests, testFiles);
      globsMustMatch('assets', f.assets, repo.files);
      for (final adr in f.adrs) {
        if (_adrPath(adr) == null) {
          problems.add('${f.id}: ADR $adr not found in docs/decisions/');
        }
      }
    }

    for (final file in libFiles) {
      if (!owners.containsKey(file)) {
        problems.add('$file is not claimed by any feature');
      }
    }
    for (final file in testFiles) {
      if (!testOwners.containsKey(file)) {
        problems.add('$file is not claimed by any feature');
      }
    }

    // Undeclared: the code depends on a feature the manifest does not admit.
    // Importing a shared file is satisfied by declaring any one of its owners,
    // and is reported once per owner set rather than once per owner.
    final reported = <String>{};
    for (final MapEntry(key: src, value: targets) in imports.entries) {
      final from = owners[src] ?? const <String>{};
      for (final dst in targets) {
        final to = owners[dst] ?? const <String>{};
        if (to.isEmpty || from.intersection(to).isNotEmpty) continue;
        if (to.any((o) => byId[o]!.isFoundation)) continue;
        final names = (to.toList()..sort()).join(' or ');
        for (final a in from) {
          final f = byId[a]!;
          if (f.isShell || to.any(f.dependsOn.contains)) continue;
          if (reported.add('$a|$names')) {
            problems
                .add('$a uses $names but does not declare it ($src -> $dst)');
          }
        }
      }
    }

    // Stale: the manifest claims a dependency nothing in the code exercises.
    for (final f in features) {
      for (final d in f.dependsOn) {
        if (byId.containsKey(d) && !observedEdges.containsKey((f.id, d))) {
          problems.add(
            '${f.id}: declared depends_on "$d" is not used by any import',
          );
        }
      }
    }
    return problems;
  }

  List<String> warnings() => [
        for (final t in tangles()) 'dependency tangle: ${t.join(', ')}',
        for (final (a, b) in mutualPairs()) 'mutual dependency: $a <-> $b',
        for (final (a, b) in inversions())
          'layering inversion: foundation $a depends on feature $b',
        for (final f in features)
          if (f.kind == 'feature' && f.status != 'planned' && f.tests.isEmpty)
            '${f.id} has no tests mapped',
      ];

  /// Foundation code that reaches up into a feature. Foundation is meant to
  /// sit below everything, so each of these is a seam in the wrong direction.
  List<(String, String)> inversions() => [
        for (final f in features.where((f) => f.isFoundation))
          for (final d in f.dependsOn)
            if (byId[d]?.kind == 'feature') (f.id, d),
      ];

  /// Groups of features that all reach each other through depends_on
  /// (strongly connected components, Tarjan). One tangle is one finding, where
  /// listing every loop through it would print every permutation. Linear time.
  List<List<String>> tangles() {
    var index = 0;
    final indices = <String, int>{};
    final low = <String, int>{};
    final stack = <String>[];
    final onStack = <String>{};
    final result = <List<String>>[];

    void connect(String v) {
      indices[v] = low[v] = index++;
      stack.add(v);
      onStack.add(v);
      for (final w in byId[v]!.dependsOn.where(byId.containsKey)) {
        if (!indices.containsKey(w)) {
          connect(w);
          low[v] = low[v]! < low[w]! ? low[v]! : low[w]!;
        } else if (onStack.contains(w)) {
          low[v] = low[v]! < indices[w]! ? low[v]! : indices[w]!;
        }
      }
      if (low[v] == indices[v]) {
        final component = <String>[];
        String w;
        do {
          w = stack.removeLast();
          onStack.remove(w);
          component.add(w);
        } while (w != v);
        if (component.length > 1) result.add(component..sort());
      }
    }

    for (final f in features) {
      if (!indices.containsKey(f.id)) connect(f.id);
    }
    return result;
  }

  /// Pairs that depend on each other directly: the cheapest cycles to break.
  List<(String, String)> mutualPairs() => [
        for (final f in features)
          for (final d in f.dependsOn)
            if (f.id.compareTo(d) < 0 &&
                (byId[d]?.dependsOn.contains(f.id) ?? false))
              (f.id, d),
      ];

  Set<String> featuresForPath(String changed) {
    // Generated code belongs to whoever owns the source it is generated from.
    final path = changed.endsWith('.g.dart')
        ? '${changed.substring(0, changed.length - '.g.dart'.length)}.dart'
        : changed;
    final result = <String>{
      ...?owners[path],
      ...?testOwners[path],
      ...?assetOwners[path],
    };
    // A deleted file is in no ownership index (those cover files on disk), but
    // the manifest's globs still name it -- and a deletion is a change too.
    if (result.isEmpty) {
      for (final f in features) {
        if ([...f.files, ...f.tests, ...f.assets]
            .any((g) => globToRegExp(g).hasMatch(path))) {
          result.add(f.id);
        }
      }
    }
    final adr = RegExp(r'^docs/decisions/(\d{4})-').firstMatch(path);
    if (adr != null) {
      result.addAll(
        features.where((f) => f.adrs.contains(adr.group(1))).map((f) => f.id),
      );
    }
    return result;
  }

  /// Every feature that transitively depends on any of [ids], including them.
  Set<String> dependentsOf(Set<String> ids) {
    final result = {...ids};
    var grew = true;
    while (grew) {
      grew = false;
      for (final f in features) {
        if (!result.contains(f.id) && f.dependsOn.any(result.contains)) {
          grew = result.add(f.id) || grew;
        }
      }
    }
    return result;
  }

  List<String> filesOf(String id) => [
        for (final e in owners.entries)
          if (e.value.contains(id)) e.key,
      ]..sort();
  List<String> testsOf(String id) => [
        for (final e in testOwners.entries)
          if (e.value.contains(id)) e.key,
      ]..sort();
  List<String> assetsOf(String id) => [
        for (final e in assetOwners.entries)
          if (e.value.contains(id)) e.key,
      ]..sort();
  List<String> usedBy(String id) => [
        for (final f in features)
          if (f.dependsOn.contains(id)) f.id,
      ];

  // -------------------------------------------------------------------------
  // Loading
  // -------------------------------------------------------------------------

  static FeatureMap load(Repo repo) {
    final file = File(_manifestPath);
    if (!file.existsSync()) throw const FormatException('manifest not found');
    final doc = loadYaml(file.readAsStringSync());
    if (doc is! YamlMap) throw const FormatException('top level must be a map');

    final areas = <Area>[];
    for (final MapEntry(:key, :value) in _map(doc['areas'], 'areas').entries) {
      final m = _map(value, 'areas.$key');
      areas.add(
        Area(
          '$key',
          _str(m, 'name', 'areas.$key')!,
          _str(m, 'summary', 'areas.$key')!,
        ),
      );
    }

    final features = <Feature>[];
    final seen = <String>{};
    for (final (i, raw) in _list(doc['features'], 'features').indexed) {
      final m = _map(raw, 'features[$i]');
      final id = _str(m, 'id', 'features[$i]')!;
      if (!seen.add(id)) throw FormatException('duplicate feature id "$id"');
      final kind = _str(m, 'kind', id, fallback: 'feature')!;
      final status = _str(m, 'status', id, fallback: 'stable')!;
      if (!_kinds.contains(kind)) {
        throw FormatException('$id: kind must be one of $_kinds');
      }
      if (!_statuses.contains(status)) {
        throw FormatException('$id: status must be one of $_statuses');
      }
      features.add(
        Feature(
          id: id,
          name: _str(m, 'name', id)!,
          area: _str(m, 'area', id)!,
          kind: kind,
          status: status,
          summary: _str(m, 'summary', id)!.trim(),
          entry: _str(m, 'entry', id, optional: true),
          files: _strings(m['files'], '$id.files'),
          tests: _strings(m['tests'], '$id.tests'),
          assets: _strings(m['assets'], '$id.assets'),
          adrs: _strings(m['adrs'], '$id.adrs')
              .map((a) => a.padLeft(4, '0'))
              .toList(),
          dependsOn: _strings(m['depends_on'], '$id.depends_on'),
          risk: _str(m, 'risk', id, optional: true)?.trim(),
        ),
      );
    }
    return FeatureMap._(repo, areas, features);
  }
}

YamlMap _map(Object? v, String where) =>
    v is YamlMap ? v : throw FormatException('$where must be a map');
YamlList _list(Object? v, String where) =>
    v is YamlList ? v : throw FormatException('$where must be a list');

String? _str(
  YamlMap m,
  String key,
  String where, {
  bool optional = false,
  String? fallback,
}) {
  final v = m[key];
  if (v == null) {
    if (fallback != null || optional) return fallback;
    throw FormatException('$where: "$key" is required');
  }
  return '$v';
}

List<String> _strings(Object? v, String where) {
  if (v == null) return const [];
  return [for (final e in _list(v, where)) '$e'];
}

String? _adrPath(String number) {
  final dir = Directory('docs/decisions');
  if (!dir.existsSync()) return null;
  for (final e in dir.listSync()) {
    final name = e.uri.pathSegments.last;
    if (name.startsWith('$number-')) return 'docs/decisions/$name';
  }
  return null;
}

String _joinPath(String dir, String relative) {
  final parts = dir.split('/');
  for (final seg in relative.split('/')) {
    if (seg == '..') {
      if (parts.isNotEmpty) parts.removeLast();
    } else if (seg != '.') {
      parts.add(seg);
    }
  }
  return parts.join('/');
}

/// Minimal glob: `**` spans directories, `*` and `?` stay within one segment.
/// A path without wildcards matches exactly.
RegExp globToRegExp(String glob) {
  final b = StringBuffer('^');
  for (var i = 0; i < glob.length; i++) {
    final c = glob[i];
    if (c == '*') {
      if (i + 1 < glob.length && glob[i + 1] == '*') {
        final slash = i + 2 < glob.length && glob[i + 2] == '/';
        b.write(slash ? '(?:.*/)?' : '.*');
        i += slash ? 2 : 1;
      } else {
        b.write('[^/]*');
      }
    } else if (c == '?') {
      b.write('[^/]');
    } else {
      b.write(RegExp.escape(c));
    }
  }
  return RegExp('$b\$');
}

// ---------------------------------------------------------------------------
// Rendering
// ---------------------------------------------------------------------------

/// Output depends only on structure (features, files, edges), never on line
/// counts or timestamps, so the generated doc changes exactly when the shape
/// of the app does -- and a diff of it is a readable architecture change log.
String renderMarkdown(FeatureMap map) {
  final b = StringBuffer();
  String node(String id) => id.replaceAll('-', '_');
  String link(String path) => '[`$path`](../../$path)';
  String adrLink(String n) {
    final p = _adrPath(n);
    return p == null ? n : '[$n](../../$p)';
  }

  b
    ..writeln(
      '<!-- GENERATED by tool/feature_map.dart from features.yaml. Do not edit by hand. -->',
    )
    ..writeln(
      '<!-- Update: edit features.yaml, then `dart run tool/feature_map.dart render`. -->',
    )
    ..writeln()
    ..writeln('# Chronos Planner — Feature Map')
    ..writeln()
    ..writeln(
      'What the app does, where each capability lives, and how capabilities depend '
      'on each other. Arrows read "depends on" and are **verified against imports** '
      'on every CI run. How to maintain this: [README.md](README.md).',
    )
    ..writeln()
    ..writeln('## Graph')
    ..writeln()
    ..writeln('```mermaid')
    ..writeln('flowchart LR');

  final untested = {
    for (final f in map.features)
      if (f.kind == 'feature' && f.tests.isEmpty) f.id,
  };
  for (final area in map.areas) {
    final members = map.features.where((f) => f.area == area.id).toList();
    if (members.isEmpty) continue;
    b.writeln('  subgraph ${area.id}["${area.name}"]');
    for (final f in members) {
      final files = _count(map.filesOf(f.id).length, 'file');
      final tests = _count(map.testsOf(f.id).length, 'test');
      final label = f.name.replaceAll('&', '#amp;').replaceAll('"', '#quot;');
      b.writeln(
        '    ${node(f.id)}["$label<br/><small>$files · $tests</small>"]',
      );
    }
    b.writeln('  end');
  }
  for (final f in map.features) {
    if (f.isShell) continue;
    for (final d in f.dependsOn) {
      if (map.byId[d]?.isFoundation ?? true) continue;
      b.writeln('  ${node(f.id)} --> ${node(d)}');
    }
  }
  b
    ..writeln('  classDef foundation fill:#eef2f7,stroke:#8a99ad,color:#1f2a37')
    ..writeln(
      '  classDef untested stroke:#d4483b,stroke-width:2px,stroke-dasharray:4 3',
    );
  final foundations = map.features
      .where((f) => f.isFoundation || f.isShell)
      .map((f) => node(f.id));
  if (foundations.isNotEmpty) {
    b.writeln('  class ${foundations.join(',')} foundation');
  }
  if (untested.isNotEmpty) {
    b.writeln('  class ${untested.map(node).join(',')} untested');
  }
  b
    ..writeln('```')
    ..writeln()
    ..writeln(
      '_Grey = foundation and shell. Arrows **into** foundation are omitted because '
      'every feature may use it; arrows **out of** foundation are shown because '
      'they are layering inversions. Red dashed border = no tests mapped._',
    )
    ..writeln();

  // Areas
  b
    ..writeln('## Business areas')
    ..writeln()
    ..writeln('| Area | What it covers | Features |')
    ..writeln('|---|---|---|');
  for (final a in map.areas) {
    final ids = map.features
        .where((f) => f.area == a.id)
        .map((f) => '[${f.name}](#${f.id})');
    b.writeln('| **${a.name}** | ${a.summary} | ${ids.join(', ')} |');
  }
  b.writeln();

  // Health findings
  final tangles = map.tangles();
  final pairs = map.mutualPairs();
  final inversions = map.inversions();
  if (tangles.isNotEmpty || inversions.isNotEmpty || untested.isNotEmpty) {
    b
      ..writeln('## Findings')
      ..writeln()
      ..writeln(
        'Advisory -- these do not fail CI. They show where the architecture is '
        'drifting from the layered design in ARCHITECTURE.md.',
      )
      ..writeln();
    for (final t in tangles) {
      b.writeln(
        '- **Tangle (${t.length} features reach each other):** '
        '${t.map((id) => '`$id`').join(', ')}',
      );
    }
    for (final (x, y) in pairs) {
      b.writeln('- **Mutual dependency:** `$x` ⇄ `$y`');
    }
    for (final (x, y) in inversions) {
      b.writeln('- **Layering inversion:** foundation `$x` depends on `$y`');
    }
    for (final id in untested) {
      b.writeln('- **No tests:** `$id`');
    }
    b.writeln();
  }

  // Catalogue
  b
    ..writeln('## Features')
    ..writeln();
  for (final f in map.features) {
    final area = map.areas.firstWhere(
      (a) => a.id == f.area,
      orElse: () => Area(f.area, f.area, ''),
    );
    b
      ..writeln('<a id="${f.id}"></a>')
      ..writeln('### ${f.name}')
      ..writeln()
      ..writeln('`${f.id}` · ${area.name} · ${f.kind} · **${f.status}**')
      ..writeln()
      ..writeln(f.summary)
      ..writeln();
    if (f.entry != null) b.writeln('- **Where users meet it:** ${f.entry}');
    if (f.dependsOn.isNotEmpty) {
      b.writeln(
        '- **Depends on:** ${f.dependsOn.map((d) => '[`$d`](#$d)').join(', ')}',
      );
    }
    final users = map.usedBy(f.id);
    if (users.isNotEmpty) {
      b.writeln('- **Used by:** ${users.map((d) => '[`$d`](#$d)').join(', ')}');
    }
    if (f.adrs.isNotEmpty) {
      b.writeln('- **Decisions:** ${f.adrs.map(adrLink).join(', ')}');
    }
    if (f.risk != null) b.writeln('- **Risk:** ${f.risk}');
    b.writeln();
    final files = map.filesOf(f.id);
    final tests = map.testsOf(f.id);
    final assets = map.assetsOf(f.id);
    b
      ..writeln(
          '<details><summary>${files.length} source · ${tests.length} test'
          '${assets.isEmpty ? '' : ' · ${assets.length} asset'} files</summary>')
      ..writeln();
    for (final p in files) {
      final shared = map.owners[p]!.length > 1 ? ' _(shared)_' : '';
      b.writeln('- ${link(p)}$shared');
    }
    for (final p in tests) {
      b.writeln('- 🧪 ${link(p)}');
    }
    for (final p in assets) {
      b.writeln('- 📦 ${link(p)}');
    }
    b
      ..writeln()
      ..writeln('</details>')
      ..writeln();
  }

  // Reverse index
  b
    ..writeln('## File index')
    ..writeln()
    ..writeln(
      'Every source file under `lib/` and the feature(s) it belongs to.',
    )
    ..writeln()
    ..writeln('| File | Feature |')
    ..writeln('|---|---|');
  for (final p in map.libFiles) {
    final ids = (map.owners[p] ?? const <String>{}).toList()..sort();
    b.writeln('| ${link(p)} | ${ids.map((i) => '[`$i`](#$i)').join(' ')} |');
  }
  return b.toString();
}

String _count(int n, String noun) => '$n $noun${n == 1 ? '' : 's'}';

/// The interactive developer view: the same model as FEATURE_MAP.md, as JSON
/// inside a static HTML shell (see feature_map_html.dart).
String renderHtml(FeatureMap map) {
  final untested = [
    for (final f in map.features)
      if (f.kind == 'feature' && f.tests.isEmpty) f.id,
  ];
  final data = {
    'areas': [
      for (final a in map.areas) {'id': a.id, 'name': a.name},
    ],
    'totals': {'files': map.libFiles.length, 'tests': map.testFiles.length},
    'findings': {
      'tangles': map.tangles(),
      'pairs': [
        for (final (a, b) in map.mutualPairs()) [a, b],
      ],
      'inversions': [
        for (final (a, b) in map.inversions()) [a, b],
      ],
      'untested': untested,
    },
    'features': [
      for (final f in map.features)
        {
          'id': f.id,
          'name': f.name,
          'area': f.area,
          'kind': f.kind,
          'status': f.status,
          'summary': f.summary,
          'entry': f.entry,
          'risk': f.risk,
          'dependsOn': f.dependsOn,
          'usedBy': map.usedBy(f.id),
          'adrs': [
            for (final n in f.adrs) {'n': n, 'path': _adrPath(n) ?? ''},
          ],
          'files': map.filesOf(f.id),
          'shared': [
            for (final p in map.filesOf(f.id))
              if (map.owners[p]!.length > 1) p,
          ],
          'tests': map.testsOf(f.id),
          'assets': map.assetsOf(f.id),
        },
    ],
  };
  // `<\/` keeps a path or summary containing "</script" from closing the tag;
  // it is still valid JSON.
  final json = jsonEncode(data).replaceAll('</', r'<\/');
  return featureMapHtml.replaceFirst('/*DATA*/', json);
}
