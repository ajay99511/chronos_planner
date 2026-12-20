// Release helpers for the GitHub Actions release flow (ADR 0021).
//
//   dart run tool/release.dart prepare <patch|minor|major>
//       Bumps pubspec.yaml's version (and always the build number) and moves
//       CHANGELOG.md's [Unreleased] section under the new version, dated
//       today. Prints the new version (without the build number).
//   dart run tool/release.dart version
//       Prints pubspec.yaml's version, without the build number.
//   dart run tool/release.dart notes <version>
//       Prints that version's CHANGELOG section, for the release page.
//
// The pure functions below hold the rules and are tested in
// test/tool/release_test.dart; main() only reads and writes the files.
import 'dart:io';

const String repoUrl = 'https://github.com/ajay99511/chronos_planner';

/// `1.2.3+4` bumped by [part]: the named part goes up, the ones after it
/// reset, and the build number always goes up (Android refuses an update
/// whose versionCode is not higher).
String bumpVersion(String current, String part) {
  final match = RegExp(r'^(\d+)\.(\d+)\.(\d+)\+(\d+)$').firstMatch(current);
  if (match == null) {
    throw FormatException('Expected a version like 1.2.3+4, got "$current".');
  }
  var [
    major,
    minor,
    patch,
    build
  ] = [for (var i = 1; i <= 4; i++) int.parse(match.group(i)!)];
  switch (part) {
    case 'major':
      major++;
      minor = 0;
      patch = 0;
    case 'minor':
      minor++;
      patch = 0;
    case 'patch':
      patch++;
    default:
      throw FormatException('Bump must be patch, minor or major, not "$part".');
  }
  return '$major.$minor.$patch+${build + 1}';
}

/// The `version:` line's value in [pubspec].
String pubspecVersion(String pubspec) {
  final match = RegExp(r'^version:[ \t]*(\S+)[ \t]*$', multiLine: true)
      .firstMatch(pubspec);
  if (match == null) throw const FormatException('pubspec has no version.');
  return match.group(1)!;
}

String withPubspecVersion(String pubspec, String version) =>
    pubspec.replaceFirst(
      RegExp(r'^version:[ \t]*\S+[ \t]*$', multiLine: true),
      'version: $version',
    );

/// [changelog] with its Unreleased entries moved under [version], dated
/// [date] (YYYY-MM-DD), and a fresh empty Unreleased section above them.
///
/// Refuses an empty Unreleased section: a release that changes nothing a
/// user can see has nothing to say on its release page.
String cutChangelog(String changelog, String version, String date) {
  const heading = '## [Unreleased]';
  final start = changelog.indexOf(heading);
  if (start < 0) throw const FormatException('No ## [Unreleased] section.');
  final bodyStart = start + heading.length;
  final next = RegExp(r'^## \[', multiLine: true)
      .allMatches(changelog, bodyStart)
      .map((m) => m.start)
      .firstWhere((_) => true, orElse: () => -1);
  final linksAt =
      changelog.indexOf(RegExp(r'^\[Unreleased\]: ', multiLine: true));
  final bodyEnd = next >= 0
      ? next
      : linksAt >= 0
          ? linksAt
          : changelog.length;
  final body = changelog.substring(bodyStart, bodyEnd).trim();
  if (body.isEmpty) {
    throw const FormatException('Nothing under ## [Unreleased] to release.');
  }

  var out = '${changelog.substring(0, start)}$heading\n\n'
      '## [$version] - $date\n\n$body\n\n'
      '${changelog.substring(bodyEnd)}';

  // The "nothing has been released yet" notice stops being true now.
  out = out.replaceFirst(
    RegExp(
      r'^> \*\*Nothing has been released yet\.\*\*.*?\n\n',
      multiLine: true,
      dotAll: true,
    ),
    '',
  );

  // Compare links, as Keep a Changelog has them.
  final previous = RegExp(r'^## \[(\d+\.\d+\.\d+)\]', multiLine: true)
      .allMatches(out)
      .map((m) => m.group(1)!)
      .where((v) => v != version)
      .firstOrNull;
  out = out.replaceFirst(
    RegExp(r'^\[Unreleased\]: .*$', multiLine: true),
    '[Unreleased]: $repoUrl/compare/v$version...HEAD\n'
    '[$version]: ${previous == null ? '$repoUrl/releases/tag/v$version' : '$repoUrl/compare/v$previous...v$version'}',
  );
  return out;
}

/// The body of [version]'s section in [changelog], or null if it has none.
String? releaseNotes(String changelog, String version) {
  final heading =
      RegExp('^## \\[${RegExp.escape(version)}\\].*\$', multiLine: true)
          .firstMatch(changelog);
  if (heading == null) return null;
  final rest = changelog.substring(heading.end);
  final end = RegExp(r'^(## \[|\[Unreleased\]: )', multiLine: true)
      .firstMatch(rest)
      ?.start;
  return rest.substring(0, end ?? rest.length).trim();
}

void main(List<String> args) {
  final pubspecFile = File('pubspec.yaml');
  final changelogFile = File('CHANGELOG.md');
  try {
    switch (args) {
      case ['version']:
        final version = pubspecVersion(pubspecFile.readAsStringSync());
        stdout.writeln(version.split('+').first);
      case ['notes', final version]:
        final notes = releaseNotes(changelogFile.readAsStringSync(), version);
        if (notes == null) {
          stderr.writeln('CHANGELOG.md has no section for $version.');
          exitCode = 1;
          return;
        }
        stdout.writeln(notes);
      case ['prepare', final part]:
        final pubspec = pubspecFile.readAsStringSync();
        final next = bumpVersion(pubspecVersion(pubspec), part);
        final plain = next.split('+').first;
        final today = DateTime.now().toUtc().toIso8601String().substring(0, 10);
        changelogFile.writeAsStringSync(
          cutChangelog(changelogFile.readAsStringSync(), plain, today),
        );
        pubspecFile.writeAsStringSync(withPubspecVersion(pubspec, next));
        stdout.writeln(plain);
      default:
        stderr.writeln(
          'Usage: dart run tool/release.dart '
          '(version | notes <version> | prepare <patch|minor|major>)',
        );
        exitCode = 64;
    }
  } on FormatException catch (e) {
    stderr.writeln(e.message);
    exitCode = 1;
  }
}
