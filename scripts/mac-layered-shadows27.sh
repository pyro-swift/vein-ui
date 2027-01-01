#!/usr/bin/env bash
# Verify ordered layered rounded shadows through the locked Blood profile.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 && $(uname -sm) == 'Darwin arm64' ]] || { echo "usage: $0 <Blood-0.0.27-pin> (Apple Silicon Mac)" >&2; exit 2; }
source "$repo/scripts/prepare-blood27.sh" "$1"
blood27_workspace "$out/ws" mac-field-focus-srgb-shadows
cd "$out/ws"
cp "$repo/fixtures/blood27-layered-shadows/encode_tests.blood" pkg/ui/layered_shadow_tests.blood
"$blood" --db "$vein_build_root/db" test pkg/ui/{layered_shadow,focus_visible,gpu_abi}_tests.blood --engine native --show-output | tee "$out/encoder.log"
for fixture in blood27-layered-shadows blood27-srgb-blend; do
    xcrun clang -std=c23 -Wall -Wextra -Werror -fobjc-arc -I. "$repo/fixtures/$fixture/pixels.m" \
        pkg/ui/mac/{shell_mac,metal_mac,a11y_mac}.m -framework Cocoa -framework Metal -framework QuartzCore \
        -framework CoreText -framework ImageIO -framework UniformTypeIdentifiers -framework Carbon \
        -framework CoreVideo -framework IOSurface -o "$out/$fixture"
    "$out/$fixture" | tee "$out/$fixture.log"
done
grep -Fq 'layered_shadow=ok order=ok finite_caster=ok inset=ok dpr=1,2 stripes=48' "$out/blood27-layered-shadows.log"
grep -Fq 'srgb_blend=ok legacy=ok ordering=ok nonopaque=linear' "$out/blood27-srgb-blend.log"

# Headless encoder control, not a browser render.
blood27_workspace "$out/control" web-hover-focus-srgb-shadows
cd "$out/control"
cp "$repo/fixtures/blood27-layered-shadows/fallback_tests.blood" pkg/ui/shadow_fallback_tests.blood
"$blood" --db "$vein_build_root/control-db" test pkg/ui/shadow_fallback_tests.blood --engine native | tee "$out/control.log"
grep -Fq 'executed=1 passed=1 failed=0 skipped=0 refused=0' "$out/control.log"
