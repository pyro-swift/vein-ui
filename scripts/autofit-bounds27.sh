#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ ( $# == 1 || ( $# == 2 && $2 == --negative ) ) && $(uname -sm) == "Darwin arm64" ]] || { echo 'usage: autofit-bounds27.sh <0.0.27 pin> [--negative] (arm64 Mac)' >&2; exit 2; }
source "$repo/scripts/prepare-blood27.sh" "$1"
blood27_workspace "$out/mac" mac-field-focus
cd "$out/mac"
cp -R "$repo/fixtures/autofit-bounds27" probe
members=$(echo "$members" | sed 's|,"pkg/ui/app"||')
echo "Workspace { members:[$members,\"probe\"] }" >workspace.blood
if [[ ${2:-} == --negative ]]; then
    cp probe/minimum-negative.inc pkg/ui/autofit_witness.blood
    "$blood" --db "$out/mac-db" test pkg/ui/autofit_witness.blood --engine native --show-output --timeout 60 | tee "$out/minimum.log"
    grep -Fq 'executed=1 passed=1 failed=0 skipped=0 refused=0' "$out/minimum.log"
    echo "Auto-fit evidence: $out"
    exit
fi
"$blood" --db "$out/mac-db" test probe/grid_tests.blood --engine native --show-output --timeout 60 | tee "$out/grid.log"
grep -Fq 'executed=1 passed=1 failed=0 skipped=0 refused=0' "$out/grid.log"
echo "Auto-fit evidence: $out"
