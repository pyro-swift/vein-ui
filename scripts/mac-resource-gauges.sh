#!/bin/bash
# A local, network-free native Mac resource gauge gate against Blood v0.0.22.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
if [[ $# -lt 1 || $# -gt 2 ]]; then echo "usage: $0 <Blood-v0.0.22-directory> [--confirm-owned-window]" >&2; exit 2; fi
if [[ $# == 2 && $2 != --confirm-owned-window ]]; then echo "usage: $0 <Blood-v0.0.22-directory> [--confirm-owned-window]" >&2; exit 2; fi
pin=$(cd "$1" && pwd)
[[ $(uname -s) == Darwin && $(uname -m) == arm64 ]] || { echo 'BLOCKED: resource-gauges requires an arm64 Mac' >&2; exit 2; }
archive=blood-0.0.22-macos-arm64.tar.gz
release=c25990eff1787df0a1be04a66173f5f46c32d0c9c90766ec3b28a70d6f17d5c4
source=0d07ddcf89721ce27cff19f8a346029fc0f28937
ui_tree=7111e3714d6d4dee768ee731dde412490493e1c9
[[ $(shasum -a 256 "$pin/$archive" | cut -d ' ' -f1) == "$release" ]]
grep -Fxq "$release  $archive" "$pin/SHA256SUMS.txt"
[[ $(git -C "$pin/source" rev-parse HEAD) == "$source" ]]
[[ $(git -C "$pin/source" rev-parse "$source:pkg/ui") == "$ui_tree" ]]

# Portability guard: engine/*.blood must stay host-agnostic.
if grep -rnE 'ui\.Window|ui\.WindowHost|MacReceiptHost|vein_host_mac|blood_mac_' "$repo/engine/"*.blood; then
    echo "FAIL: engine/*.blood must remain 100% portable without Window/Mac host references" >&2
    exit 1
fi

mkdir -p "$repo/build"
export GIT_CEILING_DIRECTORIES="$repo/build"
out=$(mktemp -d "$repo/build/resource-gauges.XXXXXX")
printf 'Evidence directory: %s\n' "$out"
echo "archive_sha256=$release source=$source ui_tree=$ui_tree" > "$out/pin.txt"
# Only tracked sources, with an exact Git commit and independently verified manifest.
git -C "$repo" diff --quiet HEAD --
head=$(git -C "$repo" rev-parse HEAD)
(cd "$repo" && shasum -a 256 engine/*.blood fixtures/resource-gauges/*.blood fixtures/resource-gauges/*.{m,h,py} scripts/{resource-gauges.sh,resource-gauges.py,mac-resource-gauges.sh,run-mac-onscreen-gates.sh} scripts/stage-*.sh patches/*.patch) > "$out/sources.sha256"
(cd "$repo" && shasum -a 256 -c "$out/sources.sha256" >/dev/null)
echo "$head" > "$out/git.txt"
# Native Mac #140 CGContext/CGImage + Metal atlas/staging/target + ri_phys_footprint/RSS gauge probe.
mkdir -p "$out/native_ws"
git -C "$pin/source" archive "$source" pkg/ui pkg/abi pkg/verify | tar -xf - -C "$out/native_ws"
for patch in constraint-flow overlay-anchors planned-grid composite-semantics environment mac-receipts mac-native-text mac-native-offsets mac-native-layout mac-input mac-a11y mac-native-cpu-host mac-native-cpu-paint; do
    "$repo/scripts/stage-$patch.sh" "$out/native_ws" >/dev/null
done
pm="$out/native_ws/pkg/ui/mac"
# Observe only this pinned fixture renderer immediately before its owner is freed.
python3 - "$pm/metal_mac.m" "$out/gauge_renderer.m" <<'PYOWNER'
import pathlib, sys
src = pathlib.Path(sys.argv[1]).read_text()
needle = '    m->glyph_stage[i] = nil;\n    }\n    free(m);'
if src.count(needle) != 1: raise SystemExit("renderer destructor changed")
for hook, replacement in [
    ('dispatch_group_enter(slot_done);', 'dispatch_group_enter(slot_done); flight_submit();'),
    ('dispatch_group_leave(slot_done);', 'flight_complete(done.status == MTLCommandBufferStatusCompleted); dispatch_group_leave(slot_done);'),
]:
    if src.count(hook) != 1:
        raise SystemExit("unexpected Metal slot lifetime")
    src = src.replace(hook, replacement)
pathlib.Path(sys.argv[2]).write_text(src.replace(needle, needle.replace('free(m);', 'gauge_owner_retired(m);\n    free(m);')))
PYOWNER
xcrun clang -std=c23 -fobjc-arc -Wall -Wextra -Werror -O1 -I"$out" -I"$pm" \
    "$repo/fixtures/resource-gauges/mac_native_gauge.m" \
    "$pm/shell_mac.m" "$pm/a11y_mac.m" \
    -framework Cocoa -framework Metal -framework QuartzCore -framework CoreText -framework CoreGraphics \
    -framework ImageIO -framework UniformTypeIdentifiers -framework Carbon -framework CoreVideo -framework IOSurface \
    -o "$out/mac_native_gauge"
shasum -a 256 "$out/mac_native_gauge" "$out/gauge_renderer.m" | awk '{print $1}' > "$out/native-artifacts.sha256"
native_args=()
if [[ ${2:-} == --confirm-owned-window ]]; then
    native_args+=(--onscreen)
fi
# Bash 3.2 treats an empty array as unset under nounset.
"$out/mac_native_gauge" ${native_args[@]+"${native_args[@]}"} | tee "$out/native_gauge.txt"
grep -q '^MAC_NATIVE_GAUGE_OK$' "$out/native_gauge.txt"
python3 -I "$repo/fixtures/resource-gauges/verify_mac.py" "$out/native_gauge.txt" "$out/native_summary.json" "${2:-}"
(cd "$repo" && shasum -a 256 -c "$out/sources.sha256" >/dev/null)
