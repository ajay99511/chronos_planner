# Feature map

**[FEATURE_MAP.md](FEATURE_MAP.md)** (reads on GitHub) and
**[feature_map.html](feature_map.html)** (interactive: open it in a browser from
your checkout) answer three questions:

1. What does the app do, in business terms?
2. Where does each capability live (files, tests, decision records)?
3. If I change *this*, what else can break?

It has two parts. **[features.yaml](features.yaml)** is the part you edit. It is
short and holds what only a human knows: what each feature is for, the area it
belongs to, the decisions that govern it and the risks. **The file links and
dependency arrows are computed** from the code's imports by
[`tool/feature_map.dart`](../../tool/feature_map.dart), which refuses to let the
two disagree.

## Commands

```bash
dart run tool/feature_map.dart check     # validate; CI runs this
dart run tool/feature_map.dart render    # regenerate FEATURE_MAP.md + feature_map.html
dart run tool/feature_map.dart impact    # what does my branch touch? (vs master)
dart run tool/feature_map.dart impact --base origin/master
dart run tool/feature_map.dart impact lib/features/task_reminders/services/task_reminders.dart
```

**Interactive view.** Click a feature to light up what it depends on (blue)
and what uses it (orange), with its files, tests, ADRs and risk in the side
panel. Search finds the feature behind any file path. `feature_map.html#schedule`
opens with a feature selected, so you can link to it in a review. It is a
developer tool: it lives under `docs/`, which is not a Flutter asset, so it
never ships in the app, and it loads nothing from the network.

`impact` prints the touched features with their risk notes, their direct
dependents, the further-downstream features, the ADRs to re-read, and a ready
`flutter test …` line covering the touched and directly dependent features.
Use it before opening a PR. The output goes straight into the template's
*What is NOT verified* section.

## When `check` fails

| Message | Meaning | Fix |
|---|---|---|
| `X is not claimed by any feature` | A new file under `lib/` or a new `*_test.dart` | Add it to the owning feature's `files` / `tests` |
| `entry "…" matches no file` | A file was renamed or deleted | Update the path |
| `A uses B but does not declare it (src -> dst)` | Code now depends on another feature | Add `B` to `A.depends_on`, **or** decide the import is wrong and remove it |
| `declared depends_on "B" is not used` | A coupling was removed | Delete it from `depends_on` (the map gets simpler) |
| `… is out of date` | Manifest or structure changed | `dart run tool/feature_map.dart render` and commit both outputs |

**For agents.** `AGENTS.md` (which `CLAUDE.md` imports) carries this table as
a rule, and in Claude Code a project Stop hook
(`.claude/settings.json` → `.claude/hooks/feature_map_check.sh`) runs `check`
whenever an agent tries to finish a turn that touched `lib/`, `test/` or
`features.yaml`, and hands the errors back instead of letting it stop. It
blocks once per stop, so something the agent cannot fix surfaces in CI rather
than looping. CI stays the final gate for everyone.

The "undeclared dependency" error is the important one. It makes a new
cross-feature coupling a **visible, reviewable line in the PR**, not a
side effect nobody chose.

## Rules of the manifest

- **Every `lib/**/*.dart` file (except generated `*.g.dart`) and every
  `test/**/*_test.dart` belongs to at least one feature.** A file may belong to
  several features when it really serves both, e.g. `schedule_state_provider.dart`
  (schedule + work-plans) and `settings_provider.dart` (settings + demo-data).
- **`depends_on` must match the imports exactly**, no more and no less.
  Importing a shared file is satisfied by declaring any one of its owners;
  pick the one that describes *why*. For example, the schedule reads
  `SettingsProvider` only for sample-content visibility, so it declares
  `demo-data`, not `settings`.
- **Foundation features are implicit.** Never list `persistence`, `core`,
  `domain`, `design-system` or `dev-tooling` in `depends_on`. `kind: shell`
  (`app-shell`, the composition root) may import anything.
- **Features are capabilities a user or the business would name**, not
  folders. Split one only when the parts change for different reasons or carry
  different risk. Alarms and alarm sound are separate for exactly that reason.
- The generated doc contains no line counts or dates, so it changes **only when
  the app's structure changes**. A diff of `FEATURE_MAP.md` in a PR is a
  readable architecture change.

## Why this approach

Options considered, from cheapest to heaviest:

| Approach | Accurate over time | Business meaning | Cost | Verdict |
|---|---|---|---|---|
| Hand-drawn diagram / prose doc (e.g. the old `FEATURES.md`, `ARCHITECTURE.md`) | ✗ rots silently (`ARCHITECTURE.md` still calls desktop the primary platform) | ✓ | Low | Rejected as the source of truth |
| Pure generated import graph (`lakos`, DCM, `dart pub deps`) | ✓ | ✗ 67 file nodes, no notion of "reminders" or risk | Low | Too low-level to read; good as a complement |
| Folder-per-feature restructure | ✓ by construction | ~ | High: moves every file, churns history | Not worth it at this size; revisit if the team grows |
| Service catalog (Backstage, etc.) | ~ | ✓ | High: infra for one app | Overkill |
| **Curated manifest + derived edges + CI gate** (chosen) | ✓ enforced | ✓ | One ~800-line Dart tool, one dev dependency already in the lockfile | ✓ |

The chosen design borrows from tools that already work at scale. The
manifest-as-code idea comes from `CODEOWNERS` and Backstage's
`catalog-info.yaml`. Verifying declared dependencies against real imports comes
from Nx module-boundary tags and ArchUnit. The generated-file staleness gate is
the same one CI already applies to Drift's `*.g.dart`.

**Performance:** one `git ls-files` plus a regex pass over ~70 files. It runs in
well under a second, and the time is dominated by the Dart VM's start-up.

## What it deliberately does not do

- **No call graph or symbol-level analysis.** Imports are a coarse but honest
  proxy, and they are what a refactor actually has to untangle.
- **No runtime wiring.** Dependencies created only through `Provider` lookups in
  `main.dart` are invisible to it. That is why `app-shell` is exempt.
- **Findings are advisory.** Tangles, mutual dependencies, layering inversions
  and untested features are listed in FEATURE_MAP.md but do not fail CI. Making
  them blocking would freeze today's tangle in place without fixing it. To
  ratchet, make `check` fail when the tangle grows.

## Upgrading later

- Per-feature coverage: CI already uploads `lcov.info`. Joining it with
  `filesOf(feature)` would give a coverage number per feature.
- Ownership: when there is more than one maintainer, add `owner:` to features
  and generate `CODEOWNERS` from the manifest.
