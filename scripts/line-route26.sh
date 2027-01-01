#!/usr/bin/env bash
# Independent opt-in trial. Keep line-stops26.sh as the unpatched control.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
if [[ $# == 1 && $(uname -sm) == 'Darwin arm64' ]]; then
    stage=mac
    cases=13
elif [[ $# == 2 && $2 == --portable ]]; then
    stage=portable
    cases=2
else
    echo "usage: $0 <Blood-v0.0.26-directory> [--portable] (full replay requires macOS arm64)" >&2
    exit 2
fi
source "$repo/scripts/prepare-blood26-portable.sh" "$1"
mkdir "$out/stock"
git -C "$pin/source" archive "$source" pkg/{ui,abi,color,gpu,motion,verify} | tar -xf - -C "$out/stock"
if [[ $stage == mac ]]; then
    "$repo/scripts/stage-blood26-mac-host.sh" "$out/ws" | tee "$out/mac-stage.txt"
fi
fixture="$repo/fixtures/blood26-line-route"
for profile in stock "$stage"; do
    if [[ $profile == stock ]]; then cd "$out/stock"; else cd "$out/ws"; fi
    "$repo/scripts/stage-blood26-line-route.sh" "$PWD" "$profile" | tee "$out/$profile-trial-stage.txt"
    echo 'Workspace { members:["pkg/ui","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/ui/tokens","pkg/abi","pkg/color","pkg/gpu","pkg/motion","pkg/verify","sample"] }' >workspace.blood
    mkdir sample
    cp "$fixture"/{package,line_tests}.blood sample/
    if [[ $stage == mac ]]; then cp "$fixture/mac_tests.blood" sample/; fi
    "$blood" --db "$vein_build_root/$profile-db" test sample/ --engine native --timeout 30 --show-output | tee "$out/$profile.log"
    grep -Fq "executed=$cases passed=$cases failed=0 skipped=0 refused=0" "$out/$profile.log"
    grep '^sample/' "$out/$profile.log" >"$out/$profile.txt"
    if [[ $stage == mac ]]; then
        "$blood" --db "$vein_build_root/$profile-db" test pkg/ui/gpu/paint_text_tests.blood pkg/ui/host/measure_text_tests.blood \
            pkg/ui/field/offsets_tests.blood pkg/ui/routing/projection_tests.blood --engine native --timeout 30 \
            | tee "$out/$profile-regression.log"
        grep -Fq 'executed=61 passed=61 failed=0 skipped=0 refused=0' "$out/$profile-regression.log"
    fi
    cp "$fixture/unconfirmed.blood.txt" sample/unconfirmed_tests.blood
    refusal=0
    "$blood" --db "$vein_build_root/$profile-db" test sample/unconfirmed_tests.blood >"$out/$profile-seal.log" 2>&1 || refusal=$?
    [[ $refusal == 2 ]]
    grep -F 'rejected sealed_field_read: `line` is private' "$out/$profile-seal.log"
    grep -Fq 'picked=1 executed=0 passed=0 failed=0 skipped=0 refused=1' "$out/$profile-seal.log"
    git apply --reverse "$repo/patches/blood-v0.0.26-line-route.patch"
    shasum -a 256 -c "$repo/patches/blood-v0.0.26-line-route.$profile.before.sha256"
done
diff -u "$out/stock.txt" "$out/$stage.txt"
echo "Matched stock + trial and $stage + trial. Both archives restored."
