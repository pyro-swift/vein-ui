#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 && $(uname -sm) == "Darwin arm64" ]] || { echo 'usage: inline-anchor-hug27.sh <0.0.27 pin> (arm64 Mac)' >&2; exit 2; }
source "$repo/scripts/prepare-blood27.sh" "$1"
parent=mac-orphan-portal-focus-multiple-lists
fixture="$repo/fixtures/inline-anchor-hug27"
blood27_workspace "$out/parent" "$parent"
blood27_workspace "$out/candidate" "$parent-inline-anchor-hug"
members=$(echo "$members" | sed 's|,"pkg/ui/app"||')
status=0
for lane in parent candidate; do
    (
        cd "$out/$lane"
        cp -R "$fixture" probe
        printf 'namespace inline_anchor_hug\nfn historical()->bool {%s}\n' "$([[ $lane == parent ]] && echo true || echo false)" >probe/expect.blood
        echo "Workspace { members:[$members,\"probe\"] }" >workspace.blood
        "$blood" --db "$out/$lane-db" test probe/tests.blood --engine native --show-output --timeout 60
    ) | tee "$out/$lane.log" || status=1
    grep -Fq 'executed=3 passed=3 failed=0 skipped=0 refused=0' "$out/$lane.log" || status=1
done
if [[ $status == 0 ]]; then
    python3 -B "$fixture/pixels.py" "$out/candidate" "$out/candidate.log" | tee "$out/pixels.log"
    (
        cd "$out/candidate"
        cp -R "$repo/engine" .
        cp -R "$repo/fixtures/anchored-overlays" retained
        mkdir focus
        cp "$repo/fixtures/orphan-focus27/"{view,native_tests}.blood focus/
        printf 'namespace preview\nfn historical()->bool {false}\n' >focus/expect.blood
        echo 'Package {name:"preview",deps:[Dep{name:"ui",allow_ffi:true}]}' >focus/package.blood
        echo "Workspace { members:[$members,\"engine\",\"probe\",\"retained\",\"focus\"] }" >workspace.blood
        "$blood" --db "$out/candidate-db" test retained/overlay_tests.blood focus/native_tests.blood --engine native --show-output --timeout 60
    ) | tee "$out/regression.log"
    grep -Fq 'executed=13 passed=13 failed=0 skipped=0 refused=0' "$out/regression.log" || status=1
fi
echo "Inline anchor evidence: $out"
exit "$status"
