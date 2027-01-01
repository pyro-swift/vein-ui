#!/usr/bin/env bash
# Native pixel and encoder regression of the optional Blood 0.0.27 composition profile.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 && $(uname -sm) == 'Darwin arm64' ]] || { echo "usage: $0 <Blood-0.0.27-pin> (Apple Silicon Mac)" >&2; exit 2; }
source "$repo/scripts/prepare-blood27.sh" "$1"
blood27_workspace "$out/ws" mac-field-focus-srgb
cd "$out/ws"
cp "$repo/fixtures/blood27-srgb-blend/encode_tests.blood" pkg/ui/srgb_blend_tests.blood
cp "$repo/fixtures/blood27-focus-fill/fill_tests.blood" pkg/ui/fill_tests.blood
"$blood" --db "$vein_build_root/db" test pkg/ui/{srgb_blend,fill,focus_visible}_tests.blood --engine native | tee "$out/encoder.log"
grep -Fq 'executed=15 passed=15 failed=0 skipped=0 refused=0' "$out/encoder.log"
xcrun clang -std=c23 -Wall -Wextra -Werror -fobjc-arc -I. "$repo/fixtures/blood27-srgb-blend/pixels.m" \
    pkg/ui/mac/{shell_mac,metal_mac,a11y_mac}.m -framework Cocoa -framework Metal -framework QuartzCore \
    -framework CoreText -framework ImageIO -framework UniformTypeIdentifiers -framework Carbon \
    -framework CoreVideo -framework IOSurface -o "$out/pixels"
"$out/pixels" | tee "$out/pixels.log"
grep -Fq 'srgb_blend=ok legacy=ok ordering=ok nonopaque=linear' "$out/pixels.log"
