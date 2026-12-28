#!/bin/bash
# Headless focused native correctness only; does not launch the product or change defaults.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
[[ $# == 1 ]] || { echo "usage: $0 <Blood-v0.0.22-pin-directory>" >&2; exit 2; }
pin=$(cd "$1" && pwd)
source=0d07ddcf89721ce27cff19f8a346029fc0f28937
[[ $(uname -s) == Darwin && $(uname -m) == arm64 ]]
[[ $(git -C "$pin/source" rev-parse "$source:pkg/ui") == 7111e3714d6d4dee768ee731dde412490493e1c9 ]]
out=$(mktemp -d /tmp/vein-mac-shared-glyphs.XXXXXX)
mkdir "$out/ws"
echo "Evidence directory: $out"
git -C "$pin/source" archive "$source" pkg/ui pkg/abi pkg/verify | tar -xf - -C "$out/ws"
for patch in constraint-flow overlay-anchors planned-grid composite-semantics environment live-resize mac-receipts mac-input mac-a11y; do
    "$repo/scripts/stage-$patch.sh" "$out/ws"
done
"$repo/scripts/stage-mac-shared-glyphs.sh" "$out/ws"
# Reapplication must reject the changed preimage before modifying anything.
if "$repo/scripts/stage-mac-shared-glyphs.sh" "$out/ws" >"$out/reapply.txt" 2>&1; then
    echo "Unexpected success reapplying optional patch" >&2; exit 1
fi
(cd "$out/ws"; shasum -a 256 -c "$repo/patches/blood-v0.0.22-mac-shared-glyphs.after.sha256")
p="$out/ws/pkg/ui/mac"
xcrun clang -std=c23 -fobjc-arc -Wall -Wextra -Werror -O1 -I"$p" "$repo/fixtures/mac-shared-glyphs/probe.m" "$p/shell_mac.m" "$p/a11y_mac.m" \
    -framework Cocoa -framework Metal -framework QuartzCore -framework CoreText -framework CoreGraphics -framework ImageIO -framework UniformTypeIdentifiers \
    -framework Carbon -framework CoreVideo -framework IOSurface -o "$out/shared-glyphs"
shasum -a 256 "$out/shared-glyphs"
"$out/shared-glyphs" 2>&1 | tee "$out/native.txt"
grep -q '^GLYPH_FOCUSED_OK exact_pixels forced_busy_permits atlas_reset color_lazy dedicated_large$' "$out/native.txt"
