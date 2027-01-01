#!/usr/bin/env bash
# Compare the same public consumer in two disposable Blood 0.0.26 archives.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
if [[ $# == 1 && $(uname -sm) == 'Darwin arm64' ]]; then
    cases=8
elif [[ $# == 2 && $2 == --portable ]]; then
    cases=3
else
    echo "usage: $0 <Blood-v0.0.26-directory> [--portable] (full replay requires macOS arm64)" >&2
    exit 2
fi
source "$repo/scripts/prepare-blood26-portable.sh" "$1"
mkdir "$out/stock"
git -C "$pin/source" archive "$source" pkg/{ui,abi,color,gpu,motion,verify} | tar -xf - -C "$out/stock"
if [[ $# == 1 ]]; then
    "$repo/scripts/stage-blood26-mac-host.sh" "$out/ws" | tee "$out/mac-stage.txt"
fi
fixture="$repo/fixtures/blood26-line-stops"
for profile in stock ws; do
    cd "$out/$profile"
    echo "Profile $profile"
    echo 'Workspace { members:["pkg/ui","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/ui/tokens","pkg/abi","pkg/color","pkg/gpu","pkg/motion","pkg/verify","sample"] }' >workspace.blood
    mkdir sample
    cp "$fixture"/{package,line_tests}.blood sample/
    if [[ $# == 1 ]]; then cp "$fixture/mac_tests.blood" sample/; fi
    "$blood" --db "$vein_build_root/$profile-db" test sample/ --engine native --timeout 30 --show-output | tee "$out/$profile.log"
    grep -Fq "executed=$cases passed=$cases failed=0 skipped=0 refused=0" "$out/$profile.log"
    grep '^sample/' "$out/$profile.log" >"$out/$profile.txt"
done
diff -u "$out/stock.txt" "$out/ws.txt"
if [[ $# == 1 ]]; then
    echo "Matched diagnostics. Immutable displayed stops remain unavailable on this pin."
else
    echo "Matched hostless diagnostics. Native shaping was not exercised."
fi
