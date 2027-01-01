#!/usr/bin/env bash
# Compare host clear with explicit palette paint on unmodified native renderers.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
if [[ $# == 1 && $(uname -sm) == 'Darwin arm64' ]]; then
    native=mac
elif [[ $# == 2 && $2 == --linux && $(uname -sm) == 'Linux x86_64' ]]; then
    native=linux
elif [[ $# == 2 && $2 == --portable ]]; then
    native=false
else
    echo "usage: $0 <Blood-v0.0.26-directory> [--portable|--linux]" >&2
    exit 2
fi
source "$repo/scripts/prepare-blood26-portable.sh" "$1"
cd "$out/ws"
cp -R "$repo/engine" .
mkdir sample grid
cp "$repo/fixtures/responsive-grid/"{package,responsive_tests}.blood grid/
cp "$repo/fixtures/responsive-grid/palette-root.inc" grid/palette_root_tests.blood
cp "$repo/fixtures/environment/"{package,environment_tests}.blood sample/
echo 'Workspace { members:["pkg/ui","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/ui/tokens","pkg/abi","pkg/color","pkg/gpu","pkg/motion","pkg/verify","engine","sample","grid"] }' >workspace.blood
"$blood" --db "$vein_build_root/db" test sample/environment_tests.blood grid/palette_root_tests.blood | tee "$out/portable.log"
grep -Fq 'executed=44 passed=44 failed=0 skipped=0 refused=0' "$out/portable.log"
if [[ $native != false ]]; then
    if [[ $native == mac ]]; then
        "$repo/scripts/stage-blood26-mac-host.sh" "$out/ws" | tee "$out/mac-stage.txt"
    else
        unset WAYLAND_DISPLAY DISPLAY
        export XDG_RUNTIME_DIR="$vein_build_root/runtime"
        mkdir -m 700 "$XDG_RUNTIME_DIR"
    fi
    cp "$repo/fixtures/environment/surface_tests.blood" sample/
    "$blood" --db "$vein_build_root/native-db" test sample/surface_tests.blood --engine native --timeout 60 --show-output | tee "$out/surface.log"
    grep -Fq 'executed=1 passed=1 failed=0 skipped=0 refused=0' "$out/surface.log"
    expected=24
    if [[ $native == mac ]]; then
        expected=48
        [[ $(grep -c 'zoom=1250 ' "$out/surface.log") == 12 ]]
    fi
    [[ $(grep -c 'SURFACE width=' "$out/surface.log") == "$expected" ]]
fi
shasum -a 256 engine/*.blood sample/*.blood grid/*.blood >"$out/sources.sha256"
