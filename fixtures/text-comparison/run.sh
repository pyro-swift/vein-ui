#!/bin/bash
set -euo pipefail
src=$(cd "$1" && pwd -P)
cd "$(dirname "$0")"
test "$(git -C "$src" rev-parse HEAD)" = 5efea40fba346e8f81540ba851b9c5e12fbde042
git -C "$src" diff --quiet HEAD -- pkg/ui
fonts=$(cd ../font-roles26/fonts && pwd -P)
(cd "$fonts"; shasum -a 256 -c SHA256SUMS >&2)
p="$src/pkg/ui/mac"
out=$(mktemp -d)
xcrun clang -std=c23 -Wall -Wextra -Werror -fobjc-arc -DUI_METAL_TEST -I"$p" \
    probe.m "$p/metal_mac.m" "$p/shell_mac.m" "$p/a11y_mac.m" \
    -framework Cocoa -framework Metal -framework QuartzCore -framework CoreText \
    -framework ImageIO -framework UniformTypeIdentifiers -framework Carbon \
    -framework CoreVideo -framework IOSurface -o "$out/probe"
"$out/probe" "$fonts/InterVariable.ttf" "$fonts/IBMPlexMono-Regular.ttf"
