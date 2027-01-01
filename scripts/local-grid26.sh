#!/usr/bin/env bash
set -euo pipefail
[[ $# == 1 ]] || { echo "usage: $0 <Blood-v0.0.26-pin>" >&2; exit 2; }
repo=$(cd "$(dirname "$0")/.." && pwd -P)
source "$repo/scripts/prepare-blood26-portable.sh" "$1"
fixture="$repo/fixtures/local-grid26"
mkdir "$out/stock"
git -C "$pin/source" archive "$source" pkg/{ui,abi,color,gpu,motion,verify} | tar -xf - -C "$out/stock"
(cd "$fixture" && shasum -a 256 *.inc *.blood) >"$out/fixture.sha256"
for pair in stock-explicit ws-explicit ws-planned; do
    (
        cd "$out/${pair%-*}"
        mkdir -p local_grid
        cp "$fixture"/*.blood local_grid/
        cp "$fixture/${pair#*-}.inc" local_grid/variant.blood
        expected=1
        if [[ $pair == ws-planned ]]; then
            cp "$fixture/actions.inc" local_grid/actions_tests.blood
            expected=5
        fi
        echo 'Workspace { members:["pkg/ui","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/ui/tokens","pkg/abi","pkg/color","pkg/gpu","pkg/motion","pkg/verify","local_grid"] }' >workspace.blood
        echo "$pair"
        "$blood" --db "$vein_build_root/$pair-db" test local_grid/ --engine native --show-output --timeout 60 | tee "$out/$pair.log"
        grep -Fq "executed=$expected passed=$expected failed=0 skipped=0 refused=0" "$out/$pair.log"
    )
done
cd "$out/ws"
cp -R "$repo/engine" .
cp -R "$repo/fixtures/responsive-grid" grid
cp "$fixture/retained.inc" grid/retained_tests.blood
sed 's/"local_grid"/"engine","grid"/' workspace.blood >retained.workspace
mv retained.workspace workspace.blood
"$blood" --db "$vein_build_root/retained-db" test grid/retained_tests.blood --engine native --show-output --timeout 60 | tee "$out/retained.log"
grep -Fq 'executed=1 passed=1 failed=0 skipped=0 refused=0' "$out/retained.log"
