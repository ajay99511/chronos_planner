#!/usr/bin/env bash
# Claude Code Stop hook: an agent may not finish its turn with a stale
# feature map. See docs/features/README.md and AGENTS.md.
#
# Runs `dart run tool/feature_map.dart check` only when this branch touches
# what the map describes (lib/, test/, docs/features/features.yaml), counting
# both uncommitted changes and commits not yet on origin/master. On failure it
# exits 2, which hands the checker's output back to the agent instead of
# letting it stop. It blocks once per stop: if the agent is already
# continuing because of this hook (stop_hook_active), it lets it stop, so a
# problem the agent cannot fix becomes a CI failure rather than a loop.
set -u

input=$(cat)
case "$input" in
  *'"stop_hook_active":true'* | *'"stop_hook_active": true'*) exit 0 ;;
esac

cd "${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel 2>/dev/null || pwd)}" || exit 0

paths=(lib test docs/features/features.yaml)
changed=$(git status --porcelain -- "${paths[@]}" 2>/dev/null)
if [ -z "$changed" ] && git rev-parse --verify -q origin/master >/dev/null; then
  changed=$(git diff --name-only origin/master...HEAD -- "${paths[@]}" 2>/dev/null)
fi
[ -z "$changed" ] && exit 0

if ! output=$(dart run tool/feature_map.dart check 2>&1); then
  {
    echo "The feature map is out of date with this change, so the turn is not finished:"
    echo
    echo "$output" | grep -E '^(error|  )' || echo "$output"
    echo
    echo "Fix docs/features/features.yaml as docs/features/README.md ('When check fails') says,"
    echo "then run: dart run tool/feature_map.dart render. Only add a depends_on if the new"
    echo "coupling is intended; otherwise remove the import."
  } >&2
  exit 2
fi
exit 0
