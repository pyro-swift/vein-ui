#!/usr/bin/env bash
# Observe only the instrumented controls built by mac-field-live27.sh --build-only.
set -euo pipefail
[[ $(uname -sm) == 'Darwin arm64' && $# == 2 ]] || exit 2
[[ $2 == --navigation27 || $2 == --typecheck-only ]] || exit 2
fixture="$(cd "$(dirname "$0")/../fixtures/blood27-mac-navigation" && pwd -P)"
stage=$(cd "$1" && pwd -P)
[[ $(cat "$stage/mode.txt") == --field-route27-control ]] || exit 2
unset BLOOD_UI_MAC_CPU_RASTER BLOOD_UI_CPU_INTERACTIVE VEIN_TRACE_ACCEPTED_FRAME
work=$(mktemp -d "${TMPDIR:-/tmp}/vein-navigation27.XXXXXX")
echo "Evidence directory: $work"
cd "$work"
cp "$stage/replay.swift" .
for profile in mac-dev mac-outline-dev; do
    mkdir -p "$profile/ws/kit_window_root" "$profile/ws/kit"
    cp "$stage/$profile/kit-consumer" "$profile/"
    cp "$stage/$profile/ws/kit_window_root/main.blood" "$profile/ws/kit_window_root/"
    cp "$stage/$profile/ws/kit/table_outline.blood" "$profile/ws/kit/"
done
shasum -a 256 -c "$fixture/control.sha256"
git apply "$fixture/navigation.patch"
if [[ $2 == --typecheck-only ]]; then
    /usr/bin/swiftc -module-cache-path "$work/swift-cache" -typecheck replay.swift
    cat replay.swift "$fixture/test-readback.swift" >test-readback.swift
    /usr/bin/swift -module-cache-path "$work/swift-cache" -DTEST_AX_READBACK test-readback.swift
    exit 0
fi
/usr/bin/swift -module-cache-path "$work/swift-cache" replay.swift "$work/mac-dev" "$work/mac-outline-dev" | tee navigation.txt
python3 "$fixture/check.py" navigation.txt
