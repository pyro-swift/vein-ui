#!/usr/bin/env bash
# Run both native profiles even when stock fails the acceptance test.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $(uname -sm) == 'Darwin arm64' && ( $# == 1 || ( $# == 2 && ( $2 == --baseline || $2 == --blood27 ) ) ) ]] || {
    echo "usage: $0 <pin> [--baseline|--blood27] on arm64 macOS with Metal" >&2
    exit 2
}
if [[ ${2:-} == --blood27 ]]; then
    source "$repo/scripts/prepare-blood27.sh" "$1"
    blood27_workspace "$out/ws" mac-image
else
    source "$repo/scripts/prepare-blood26-portable.sh" "$1"
    mkdir "$out/stock"
    git -C "$pin/source" archive "$source" pkg/{ui,abi,color,gpu,motion,verify} | tar -xf - -C "$out/stock"
    "$repo/scripts/stage-blood26-mac-host.sh" "$out/ws" >"$out/mac-stage.txt"
    "$repo/scripts/stage-blood26-mac-image-retirement.sh" "$out/ws" >"$out/retirement-stage.txt"
fi
status=0
for profile in stock staged; do
    echo "Profile $profile"
    if [[ $profile == stock ]]; then cd "$out/stock"; else cd "$out/ws"; fi
    git -C "$pin/source" archive "$source" pkg/image | tar -xf -
    echo 'Workspace { members:["pkg/ui","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/ui/tokens","pkg/abi","pkg/color","pkg/gpu","pkg/motion","pkg/verify","pkg/image","sample"] }' >workspace.blood
    cp -R "$repo/fixtures/blood26-image-alpha" sample
    export BLOOD_OBJ_CACHE="$out/$profile-obj" BLOOD_PKG_CACHE="$out/$profile-pkg"
    log="$out/$profile.log"
    result=0
    "$blood" --db "$out/$profile-db" test sample/ --engine native --timeout 60 --show-output >"$log" 2>&1 || result=$?
    cat "$log"
    if [[ ${2:-} == --baseline ]]; then
        # The evidence contains the expected four failures as well as the passing controls.
        [[ $result == 1 ]] && diff -u "$repo/evidence/blood26-image-alpha/$profile.log" "$log" || status=1
    else
        [[ $result == 0 ]] && grep -Fq 'executed=5 passed=5 failed=0 skipped=0 refused=0' "$log" || status=1
    fi
done
exit "$status"
