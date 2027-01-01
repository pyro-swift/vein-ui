#!/usr/bin/env bash
# Compare direct View and retained layout in the same pinned 0.0.27 profile.
set -euo pipefail
[[ $# == 1 ]] || { echo "usage: $0 <Blood-0.0.27-pin>" >&2; exit 2; }
repo=$(cd "$(dirname "$0")/.." && pwd -P)
source "$repo/scripts/prepare-blood27.sh" "$1"
blood27_workspace "$out/focus" portable-focus
fixture="$repo/fixtures/blood27-local-grid"
(cd "$fixture" && shasum -a 256 *.inc *.blood) > "$out/fixture.sha256"
git -C "$repo" rev-parse HEAD:engine >> "$out/pin.txt"
cd "$out/focus"
mkdir local_grid
cp "$fixture"/*.blood local_grid/
echo "Workspace { members:[$members,\"local_grid\"] }" >workspace.blood
cp "$fixture/explicit.inc" local_grid/variant.blood
"$blood" --db "$out/focus-db" test local_grid/ --engine native --show-output --timeout 60 | tee "$out/explicit.log"
grep -Fq 'executed=1 passed=1 failed=0 skipped=0 refused=0' "$out/explicit.log"
cp "$fixture/planned.inc" local_grid/variant.blood
cp "$fixture/actions.inc" local_grid/actions_tests.blood
"$blood" --db "$out/focus-db" test local_grid/ --engine native --show-output --timeout 60 | tee "$out/planned.log"
grep -Fq 'executed=5 passed=5 failed=0 skipped=0 refused=0' "$out/planned.log"

# Reuse the retained fixture's public Tree helpers, testing only this case.
cp -R "$repo/engine" .
cp -R "$repo/fixtures/responsive-grid" grid
cp "$fixture/retained.inc" grid/retained_tests.blood
echo "Workspace { members:[$members,\"engine\",\"grid\"] }" >workspace.blood
"$blood" --db "$out/focus-db" test grid/retained_tests.blood --engine native --show-output --timeout 60 | tee "$out/retained.log"
grep -Fq 'executed=1 passed=1 failed=0 skipped=0 refused=0' "$out/retained.log"
