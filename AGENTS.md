# Agent guide for Chronos Planner

Read this before changing code. It holds the rules that are easy to miss and
that CI enforces.

## Before you finish any change

All four of these run in CI (`.github/workflows/ci.yaml`); run them locally first:

```bash
flutter analyze --fatal-infos --fatal-warnings
dart run tool/feature_map.dart check
flutter test
dart run build_runner build --delete-conflicting-outputs   # only if tables/DAOs changed; commit the .g.dart diff
```

## Where code goes

`lib/` is grouped by business feature (see `docs/ARCHITECTURE.md`):
`lib/features/<feature>/{ui,state,services,data}/`, plus `app/` (shell),
`design_system/`, `persistence/`, `domain/` and `core/`. Put a new file in
the folder of the feature it serves, in the inner folder for its layer. Do
not recreate the old layer folders (`lib/ui/`, `lib/providers/`,
`lib/data/`). Tests mirror the code's path: `lib/features/x/ui/y.dart` is
tested in `test/features/x/ui/y_test.dart` (shared helpers stay in
`test/helpers/`). `test/tool/folder_layout_test.dart` enforces both trees.

## Keep the feature map current

`docs/features/features.yaml` maps every file to a business feature and
records which features depend on which. The tool computes the dependency
arrows from real imports and **fails when the manifest and the code
disagree**. In Claude Code a Stop hook (`.claude/settings.json`) runs the
check when you try to finish, and hands the errors back if it fails.

| You did this | Do this in `features.yaml` |
|---|---|
| Added a file inside a feature folder | Nothing: the folder's `lib/features/<feature>/**` glob claims it |
| Added a file elsewhere under `lib/`, or a `*_test.dart` | Add it to the owning feature's `files` / `tests` |
| Renamed or deleted a file | Update or remove its path |
| Imported another feature's file | Add that feature to `depends_on` **only if the coupling is intended**; otherwise move the file to the feature it belongs to, or remove the import |
| Removed the last import of a feature | Remove it from `depends_on` |
| Added a capability | Update the feature's `summary`, `entry`, `adrs`, `risk` |

Then run `dart run tool/feature_map.dart render` and commit `FEATURE_MAP.md`
and `feature_map.html` with the change. `dart run tool/feature_map.dart impact`
lists what your branch touches, its risks, and the tests to run; put that in
the PR. Details: `docs/features/README.md`.

Never add a `depends_on` just to silence the check: a new dependency arrow is
a design decision the reviewer has to see.

## Other rules

- **Formatting:** format only the files you changed. `dart format lib`
  rewrites about 30 untouched files.
- **Release signing:** never make the unshippable-release bypass
  (`-PallowUnshippableRelease`) implicit or a default. See
  `android/app/build.gradle.kts`.
- **Decisions:** behaviour with a trade-off gets an ADR in `docs/decisions/`
  (or an amendment to the one it changes); user-visible changes get a
  `CHANGELOG.md` entry under `[Unreleased]`.
- **Private data:** receipts and other test fixtures must be redacted. No
  real names, addresses or card digits in the repo.
- **Android native code** (`android/app/src/main/kotlin`) is not covered by
  `flutter test`; verify on a device or emulator and say so in the PR.
