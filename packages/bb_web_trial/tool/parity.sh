#!/usr/bin/env bash
# Is every web part still as its Flutter widget? Fails when a part leaves out a
# parameter, has no scenario, or looks, reads or behaves differently.
#
#   packages/bb_web_trial/tool/parity.sh [work folder]
#
# Needs Flutter, Node and Chrome (CHROME, if it is not where it usually is).
# The work folder keeps the recording, the pages and the report.
set -euo pipefail

trial=$(cd "$(dirname "$0")/.." && pwd)
repo=$(cd "$trial/../.." && pwd)
work=${1:-$trial/build/parity}
mkdir -p "$work"
work=$(cd "$work" && pwd)
failed=()

step() { printf '\n== %s\n' "$1"; }

(cd "$repo" && flutter pub get >/dev/null)
(cd "$trial" && dart pub get >/dev/null)
[ -d "$repo/packages/bb_web/node_modules" ] || (cd "$repo/packages/bb_web" && npm ci --silent)

step 'Contract: every parameter read or refused, every part with a scenario'
(cd "$trial" && dart run tool/contract.dart) || failed+=('contract')

step 'Flutter records the scenarios'
rm -rf "$work/reference" "$work/pages"
(cd "$repo/apps/gallery" && PARITY_OUT="$work/reference" flutter test --tags parity) || failed+=('Flutter recording')

step 'The web pages against the recording'
(cd "$trial" && dart run tool/build.dart --parity --agent-chat --out "$work/pages") || failed+=('web build')
if [ -d "$work/pages/parity" ]; then
  node "$trial/parity/run.mjs" "$work/pages" --reference "$work/reference" | tee "$work/run.log" || failed+=("differences (report: $work/pages/parity-recording/report.html)")
fi

step 'Result'
if [ ${#failed[@]} -gt 0 ]; then
  printf 'FAIL: %s\n' "${failed[@]}"
  exit 1
fi
if grep ': open, known' "$work/run.log"; then
  echo 'Every web part is as its Flutter widget, but for the open cases above.'
else
  echo 'Every web part is as its Flutter widget.'
fi
