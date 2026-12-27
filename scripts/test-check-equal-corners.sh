#!/usr/bin/env bash
# Tests scripts/check-equal-corners.sh in a throwaway git repository.
#
# Usage: scripts/test-check-equal-corners.sh
set -euo pipefail

src="$(cd "$(dirname "$0")" && pwd)/check-equal-corners.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
git init -q
mkdir scripts
cp "$src" scripts/check-equal-corners.sh

failures=0
expect() { # expect <pass|fail> <description> <path> <content>
  local want=$1 desc=$2 path=$3 content=$4 rc=0
  mkdir -p "$(dirname "$path")"
  printf '%s\n' "$content" > "$path"
  bash scripts/check-equal-corners.sh >/dev/null 2>&1 || rc=$?
  rm -f "$path"
  if [[ $want == pass && $rc -ne 0 ]] || [[ $want == fail && $rc -eq 0 ]]; then
    echo "FAIL: $desc (wanted $want, exit $rc)" >&2
    failures=$((failures + 1))
  else
    echo "ok: $desc"
  fi
}

lib=packages/bb_ui/lib
one='final a = BorderRadius.circular(Radii.sm);'
expect fail 'one size for a box' $lib/a.dart "$one"
expect fail 'broken after the bracket' $lib/a.dart $'final a = BorderRadius.circular(\n  Radii.md,\n);'
expect fail 'Radii.all' $lib/a.dart 'final a = Radii.all(Radii.lg);'
expect pass 'a theme shape and uneven' $lib/a.dart 'final a = [context.shape.field, Radii.uneven(Radii.md), Radii.pill];'
expect pass 'a listed file' $lib/dialogs/routes.dart "$one"
expect fail 'one more in a listed file' $lib/dialogs/routes.dart "$one$one"
expect pass 'another package' packages/other/lib/a.dart "$one"

if ((failures > 0)); then
  echo "$failures case(s) failed" >&2
  exit 1
fi
echo "All cases passed."
