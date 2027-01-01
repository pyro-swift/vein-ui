#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 ]] || { echo "usage: $0 <Blood-v0.0.26-pin>" >&2; exit 2; }
source "$repo/scripts/prepare-blood26-portable.sh" "$1"
fixture="$repo/fixtures/controlled-hover26"
for mode in control hover; do
    web="$out/$mode"
    mkdir "$web"
    source "$repo/scripts/build-measured-preview26.sh"
    cp "$fixture/index.html" "$web/site/"
    (cd "$web/site"; shasum -a 256 *) >"$web/assets.sha256"
    node "$fixture/browser.cjs" "$web/site" "$mode" | tee "$web/browser.txt"
done

cd "$out/ws"
echo 'Workspace { members:["pkg/ui","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/ui/tokens","pkg/abi","pkg/color","pkg/gpu","pkg/motion","pkg/verify"] }' >workspace.blood
"$repo/scripts/test-stage-blood26-controlled-hover.sh" "$out/ws"
"$repo/scripts/stage-blood26-controlled-hover.sh" "$out/ws"
cp "$fixture/controlled_wheel_repick_tests.blood" pkg/ui/routing/
"$blood" --db "$vein_build_root/hover-native" test pkg/ui/routing/controlled_wheel_repick_tests.blood --engine native --show-output | tee "$out/native.log"
grep -Fq 'executed=4 passed=4 failed=0 skipped=0 refused=0' "$out/native.log"
