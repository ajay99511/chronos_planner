# 0019 — `lib/` is organised by feature, not by layer

**Status:** Accepted.

**Decision:** Source lives in `lib/features/<feature>/`, one folder per
entry in `docs/features/features.yaml`, each with the same inner folders:
`ui/`, `state/`, `services/`, `data/` (Returns also has `receipts/`).
Shared code sits in `app/` (shell), `design_system/`, `persistence/`,
`domain/` and `core/`. The layer folders `lib/ui/`, `lib/providers/`,
`lib/data/` and `lib/core/services/` are gone.

## Context

The feature map already said which business feature every file belongs to,
but the folders said only which layer: the Returns tab was spread over
`core/services/`, `data/models/`, `data/receipts/`, `data/seeds/`,
`data/repositories/`, `data/repositories/local/`, `providers/`,
`ui/screens/` and `ui/widgets/` — nine folders for one feature. Finding
"everything about alarms" meant reading the manifest first. Every new file
also needed a manifest line.

## Options

- *A — Keep layers; rely on the feature map.* No churn, but the map stays a
  lookup step between a developer and the code.
- *B — Feature folders, flat inside.* Fewer folders, but a 20-file feature
  like purchases loses the screen/state/data split that keeps it readable.
- *C — Feature folders with a fixed inner layout (chosen).* The folder is
  the feature; the inner folder is the layer; both questions answer
  themselves from the path.

## Consequences

- One mechanical commit moved ~100 files and rewrote every
  `package:chronosky/` import. No behaviour changed; the feature map
  computed the same 19 features and the same dependency warnings before and
  after. `git log --follow` and `git blame -C` still trace history.
- The manifest claims each feature with one glob (`lib/features/x/**`), so
  a file added inside a feature folder needs no manifest edit. Files shared
  across features (the schedule provider, which WorkPlans also owns; the
  settings provider, which demo data also owns) stay listed explicitly.
- `test/` mirrors the same layout (a follow-up commit): a feature's tests
  sit at `test/features/<feature>/<layer>/`, beside nothing but each other.
- `test/tool/folder_layout_test.dart` fails if a top-level folder other
  than the agreed ones appears under `lib/`, or a feature grows an inner
  folder outside the layout.
- Decision records and historical docs (BUGFIXES, plans, PR notes) keep the
  paths that were true when they were written.
