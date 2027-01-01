#!/usr/bin/env bash
set -euo pipefail
[[ $# == 1 ]] || { echo "usage: $0 <Blood-v0.0.26-pin>" >&2; exit 2; }
repo=$(cd "$(dirname "$0")/.." && pwd -P)
source "$repo/scripts/prepare-blood26-portable.sh" "$1"
fixture="$repo/fixtures/panel26"
(cd "$fixture" && shasum -a 256 *.inc *.blood) >"$out/fixture.sha256"
mkdir "$out/stock"
git -C "$pin/source" archive "$source" pkg/{ui,abi,color,gpu,motion,verify} | tar -xf - -C "$out/stock"
members='"pkg/ui","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/ui/tokens","pkg/abi","pkg/color","pkg/gpu","pkg/motion","pkg/verify"'
run_panel() {
    local name=$1 expected=$2 file=$3
    echo "$name"
    "$blood" --db "$vein_build_root/$name-db" test "$file" --engine native --show-output --timeout 60 | tee "$out/$name.log"
    grep -Fq "executed=$expected passed=$expected failed=0 skipped=0 refused=0" "$out/$name.log"
}
for profile in stock ws; do
    cd "$out/$profile"
    mkdir panel
    cp "$fixture/package.blood" panel/
    cp "$fixture/inline.inc" panel/inline_tests.blood
    echo "Workspace { members:[$members,\"panel\"] }" >workspace.blood
    run_panel "$profile-inline" 1 panel/inline_tests.blood
done
cd "$out/ws"
cp "$fixture/panel_tests.blood" panel/
run_panel direct 6 panel/panel_tests.blood
mkdir retained
cp -R "$repo/engine" .
cp "$repo/fixtures/anchored-overlays/package.blood" retained/
cp "$fixture/retained.inc" retained/retained_tests.blood
echo "Workspace { members:[$members,\"engine\",\"retained\"] }" >workspace.blood
run_panel retained 2 retained/retained_tests.blood
shasum -a 256 engine/*.blood panel/*.blood retained/*.blood >"$out/staged.sha256"
(cd "$fixture" && shasum -a 256 -c "$out/fixture.sha256")
