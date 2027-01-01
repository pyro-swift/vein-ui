#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ ( $# == 1 || ( $# == 2 && $2 == --proportional ) ) && $(uname -sm) == "Darwin arm64" ]] || { echo 'usage: draw-space27.sh <Blood 0.0.27 pin> [--proportional] (arm64 Mac)' >&2; exit 2; }
source "$repo/scripts/prepare-blood27.sh" "$1"
if [[ ${2:-} == --proportional ]]; then
    blood27_workspace "$out/mac" mac-field-focus-roles-input-anchor-flow-action-reveal-groups-hidden-action-reveal-preferred-fit
    cd "$out/mac"
    mkdir probe
    cp "$repo/fixtures/draw-space27/proportional.blood" probe/
    printf '%s\n' 'Package {name:"draw_space_relative27",deps:[Dep{name:"ui",allow_ffi:true},Dep{name:"ui.authority"}]}' >probe/package.blood
    members=$(echo "$members" | sed 's|,"pkg/ui/app"||')
    echo "Workspace { members:[$members,\"probe\"] }" >workspace.blood
    (cd probe && shasum -a 256 proportional.blood package.blood) >"$out/fixture.sha256"
    "$blood" --db "$out/mac-db" check probe/proportional.blood --offline
    "$blood" --db "$out/mac-db" test \
        'draw_space27_relative.proportional rectangular drawing and axis layout agree while local mesh loses the target on resize' \
        'draw_space27_relative.proportional target never admits a dropped or retired route' \
        --engine native --show-output --timeout 60 2>&1 | tee "$out/proportional.log"
    grep -Fq 'executed=2 passed=2 failed=0 skipped=0 refused=0' "$out/proportional.log"
    echo "Proportional drawing evidence: $out"
    exit
fi
blood27_workspace "$out/mac" mac-field-focus
cd "$out/mac"
cp -R "$repo/engine" .
mkdir probe
cp "$repo/fixtures/draw-space27/"{package,direct_tests,retained_tests}.blood probe/
members=$(echo "$members" | sed 's|,"pkg/ui/app"||')
echo "Workspace { members:[$members,\"engine\",\"probe\"] }" >workspace.blood
(cd "$repo/fixtures/draw-space27" && shasum -a 256 direct_tests.blood package.blood retained_tests.blood) >"$out/fixture.sha256"
git -C "$repo" rev-parse HEAD:engine >>"$out/pin.txt"
"$blood" --db "$out/mac-db" test probe/direct_tests.blood --engine native --show-output --timeout 60 2>&1 | tee "$out/direct.log"
grep -Fq 'executed=3 passed=3 failed=0 skipped=0 refused=0' "$out/direct.log"
"$blood" --db "$out/mac-db" test probe/retained_tests.blood --engine native --show-output --timeout 60 2>&1 | tee "$out/retained.log"
grep -Fq 'executed=1 passed=1 failed=0 skipped=0 refused=0' "$out/retained.log"
echo "Drawing-space evidence: $out"
