#!/usr/bin/env bash
# bb_agent reads journey files with the same parser as bb_ui_testing, but the
# two published packages cannot depend on each other by path: an app that pins
# both by tag fails pub's solve, because the path dependency resolves to the
# commit hash. The Flutter-free part lives in bb_ui_testing and bb_agent keeps
# a generated copy. `sync-shared-sources.sh` rewrites the copy, `--check`
# fails when it is stale.
#
# The web kit carries the artwork of bb_mascots as plain copies, since its
# package holds everything it ships.
set -euo pipefail
cd "$(dirname "$0")/.."

src=packages/bb_ui_testing/lib/src
dst=packages/bb_agent/lib/src/journey
files=(journey_file.dart journey_model.dart journey_steps.dart)
mode=${1:-write}

mkdir -p "$dst"
stale=0
for f in "${files[@]}"; do
  tmp=$(mktemp)
  {
    echo "// Generated copy of bb_ui_testing/lib/src/$f. Edit that file and run"
    echo "// scripts/sync-shared-sources.sh; CI fails when the copy is stale."
    echo
    cat "$src/$f"
  } > "$tmp"
  if [ "$mode" = "--check" ]; then
    if ! cmp -s "$tmp" "$dst/$f"; then
      echo "stale: $dst/$f (run scripts/sync-shared-sources.sh)" >&2
      stale=1
    fi
    rm -f "$tmp"
  else
    mv "$tmp" "$dst/$f"
  fi
done

src=packages/bb_mascots/lib/art
dst=packages/bb_web/src/mascots/art
for f in bubbles.json baron.json lilbub.json; do
  if [ "$mode" != "--check" ]; then
    cp "$src/$f" "$dst/$f"
  elif ! cmp -s "$src/$f" "$dst/$f"; then
    echo "stale: $dst/$f (run scripts/sync-shared-sources.sh)" >&2
    stale=1
  fi
done
exit $stale
