#!/usr/bin/env bash
# Stock and opt-in exact document backing qualification. No visible window.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 && $(uname -sm) == 'Darwin arm64' ]] || exit 2
source "$repo/scripts/prepare-blood26-portable.sh" "$1"
cd "$out/ws"
fixture="$repo/fixtures/blood26-native-scale"
base='["pkg/ui","pkg/ui/app","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/ui/tokens","pkg/abi","pkg/color","pkg/gpu","pkg/motion","pkg/verify","scale_probe"'
printf 'Workspace { members:%s] }\n' "$base" >workspace.blood
mkdir scale_probe
cp "$fixture/"{package.blood,main.blood,native.blood,native.m} scale_probe/
cp "$fixture/scale_tests.blood" pkg/ui/app/vein_native_scale_tests.blood
"$blood" --db "$vein_build_root/test-db" test 'ui.app.native offscreen ordinary scale matrix retains logical geometry and rasterizes at actual target density' --engine native --timeout 40 --show-output | tee "$out/scale.log"
rm pkg/ui/app/vein_native_scale_tests.blood
"$blood" --db "$vein_build_root/test-db" build vein_native_scale.main -o "$out/stock-probe"
stock_status=0
"$out/stock-probe" 2>&1 | tee "$out/stock-geometry.log" || stock_status=${PIPESTATUS[0]}
[[ $stock_status == 0 || $stock_status == 5 ]]
printf 'Stock geometry probe exited %s (5 = actual extent mismatch observed)\n' "$stock_status" | tee "$out/stock-verdict.txt"
"$repo/scripts/stage-blood26-mac-host.sh" "$out/ws" | tee "$out/macos-receipt-stage.txt"
"$repo/scripts/stage-blood26-mac-image-retirement.sh" "$out/ws" | tee "$out/image-retirement-stage.txt"
"$repo/scripts/stage-blood26-mac-exact-view.sh" "$out/ws" | tee "$out/exact-view-stage.txt"
shasum -a 256 -c "$repo/patches/blood-v0.0.26-mac-image-retirement.after.sha256"
xcrun clang -std=c23 -fobjc-arc -Wall -Wextra -Wshadow -Werror -Wstrict-prototypes -fsyntax-only pkg/ui/mac/ui_abi.h pkg/ui/mac/{metal_mac,shell_mac}.m
# The ordinary receipt stage adds MacReceiptHost to Runner.next's effect set.
sed 's/{ui.WindowHost}/{ui.WindowHost,ui.MacReceiptHost}/g' "$fixture/scale_tests.blood" >pkg/ui/app/vein_native_scale_tests.blood
"$blood" --db "$vein_build_root/exact-db" test 'ui.app.native offscreen ordinary scale matrix retains logical geometry and rasterizes at actual target density' --engine native --timeout 40 --show-output | tee "$out/exact-scale.log"
rm pkg/ui/app/vein_native_scale_tests.blood
cp "$fixture/exact_gate.blood" scale_probe/main.blood
"$blood" --db "$vein_build_root/exact-db" build vein_native_scale.main -o "$out/exact-gate"
"$out/exact-gate" 2>&1 | tee "$out/exact-geometry.log"
# Compile an ordinary, visible Runner witness for manual use; do not launch it.
cp "$fixture/owner_gate.blood" scale_probe/main.blood
printf '%s\n' 'Package { name:"vein_native_scale",entry:"vein_native_scale.main",caps:[.Stdio],deps:[Dep{name:"ui",allow_ffi:true},Dep{name:"ui.app",allow_ffi:true}] }' >scale_probe/package.blood
rm scale_probe/native.blood
"$blood" --db "$vein_build_root/owner-db" build vein_native_scale.main -o "$out/vein-dpi-owner"
shasum -a 256 "$out/vein-dpi-owner" | tee "$out/owner.sha256"
