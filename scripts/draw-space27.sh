#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 && $(uname -sm) == "Darwin arm64" ]] || { echo 'usage: draw-space27.sh <0.0.27 pin> (arm64 Mac)' >&2; exit 2; }
source "$repo/scripts/prepare-blood27.sh" "$1"
blood27_workspace "$out/mac" mac-field-focus
cd "$out/mac"
cp -R "$repo/engine" .
cp -R "$repo/fixtures/draw-space27" probe
members=$(echo "$members" | sed 's|,"pkg/ui/app"||')
echo "Workspace { members:[$members,\"engine\",\"probe\"] }" >workspace.blood
(cd "$repo/fixtures/draw-space27" && shasum -a 256 *.blood) >"$out/fixture.sha256"
git -C "$repo" rev-parse HEAD:engine >>"$out/pin.txt"
"$blood" --db "$out/mac-db" test probe/direct_tests.blood --engine native --show-output --timeout 60 2>&1 | tee "$out/direct.log"
grep -Fq 'executed=3 passed=3 failed=0 skipped=0 refused=0' "$out/direct.log"
"$blood" --db "$out/mac-db" test probe/retained_tests.blood --engine native --show-output --timeout 60 2>&1 | tee "$out/retained.log"
grep -Fq 'executed=1 passed=1 failed=0 skipped=0 refused=0' "$out/retained.log"
echo "Drawing-space evidence: $out"
