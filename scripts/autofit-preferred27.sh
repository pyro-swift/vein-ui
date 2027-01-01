#!/usr/bin/env bash
# Direct public View qualification for the optional preferred fit threshold.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ ( $# == 1 || ( $# == 2 && $2 == --parent ) ) && $(uname -sm) == "Darwin arm64" ]] || { echo 'usage: autofit-preferred27.sh <0.0.27 pin> [--parent] (arm64 Mac)' >&2; exit 2; }
source "$repo/scripts/prepare-blood27.sh" "$1"
members=$(echo "$members" | sed 's|,"pkg/ui/app"||')
mac=mac-field-focus-roles-input-anchor-flow-action-reveal-groups
portable=portable-focus-roles-input-inline-hug-anchor-flow-groups
fixture="$repo/fixtures/autofit-preferred27"
probe() {
    mkdir "$1/probe"
    cp "$fixture/"{package,model,view}.blood "$1/probe/"
    cp "$fixture/$2" "$1/probe/plan.blood"
    echo "Workspace { members:[$members,\"probe\"] }" > "$1/workspace.blood"
}
if [[ ${2:-} == --parent ]]; then
    blood27_workspace "$out/mac" "$mac"
    probe "$out/mac" legacy_plan.inc
    cd "$out/mac"
    rc=0
    "$blood" --db "$out/mac-db" test probe/view.blood --engine native --show-output --timeout 60 2>&1 | tee "$out/parent.log" || rc=$?
    [[ "$rc" == 1 ]]
    grep -Fq 'executed=2 passed=1 failed=1 skipped=0 refused=0' "$out/parent.log"
    grep -Fq 'pixel_out=true pick_out=true hits_out=1' "$out/parent.log"
    grep -Fq 'preferred containment failures=24' "$out/parent.log"
    exit
fi
blood27_workspace "$out/mac" "$mac-preferred-fit"
probe "$out/mac" plan.blood
cd "$out/mac"
cp -R "$repo/fixtures/autofit-bounds27" hard
echo "Workspace { members:[$members,\"probe\",\"hard\"] }" > workspace.blood
"$blood" --db "$out/mac-db" test probe/view.blood hard/grid_tests.blood --engine native --show-output --timeout 60 | tee "$out/mac.log"
grep -Fq 'executed=3 passed=3 failed=0 skipped=0 refused=0' "$out/mac.log"
blood27_workspace "$out/portable" "$portable-preferred-fit"
probe "$out/portable" plan.blood
cd "$out/portable"
cp "$fixture/outline.blood" probe/
"$blood" --db "$out/portable-db" test \
    'autofit_preferred27.OutlineText respects preferred fit without hiding hard column or child demand' \
    'autofit_preferred27.preferred fit validates only finite bounded fractional auto-fit columns' \
    --engine native --show-output --timeout 60 | tee "$out/outline.log"
grep -Fq 'executed=2 passed=2 failed=0 skipped=0 refused=0' "$out/outline.log"
echo "Preferred-fit evidence: $out"
