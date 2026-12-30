#!/usr/bin/env bash
# Serial E01 input on two freshly built, owned children. Requires existing AX and posting access.
set -euo pipefail
[[ $(uname -sm) == 'Darwin arm64' && $# == 1 ]] || exit 2
repo=$(cd "$(dirname "$0")/.." && pwd -P)
kit=$(cd "${VEIN_FIELD27_KIT:?set VEIN_FIELD27_KIT to a trusted local Kit checkout}" && pwd -P)
pin=$(cd "$1" && pwd -P)
fixture="$repo/fixtures/blood27-mac-field-route"
proof="$repo/evidence/blood26-mac-field-route"
work=$(mktemp -d "${TMPDIR:-/tmp}/vein-e01.XXXXXX")
echo "Evidence directory: $work"
unset BLOOD_UI_MAC_CPU_RASTER BLOOD_UI_CPU_INTERACTIVE VEIN_TRACE_ACCEPTED_FRAME
cp "$proof/replay.swift" "$work/"
(cd "$work" && git apply "$fixture/overlap.patch")

build_trace() (
    out="$work/$1-dev"
    mkdir "$out"
    cp -R "$2/ws" "$2/toolchain" "$out/"
    export BLOOD_TOOLCHAIN=local BLOOD_STD_STORE="$out/toolchain/std-store" BLOOD_NO_VERDICT_CACHE=1
    export BLOOD_OBJ_CACHE="$out/obj-cache" BLOOD_PKG_CACHE="$out/pkg-cache"
    export XDG_CACHE_HOME="$out/cache" TMPDIR="$out/tmp/" CLANG_MODULE_CACHE_PATH="$out/cc-cache"
    mkdir -p "$TMPDIR"
    cd "$out/ws"
    git apply "$proof/trace.patch"
    git apply "$fixture/prefix.patch"
    "$out/toolchain/blood" --db "$out/db" build --dev kit_window_root.main -o "$out/kit-consumer"
)

cd "$kit"
for profile in mac mac-outline; do
    packages/vein/verify.sh "$repo" "$pin" "--kit-window-$profile" examples/window-process-exam kit_window_process_exam |
        tee "$work/$profile.log"
    stage=$(sed -n 's/^Evidence directory: //p' "$work/$profile.log")
    [[ -x "$stage/kit-consumer" ]]
    grep -Fq "Blood 0.0.27 profile=$profile " "$work/$profile.log"
    echo "f93810d0580ea3b3fef7c6d5ce45292e120b524e1cb2749b054ca090d4e2ee10  $stage/lock.json" | shasum -a 256 -c -
    grep -Fq 'refresh_ms:1000u32' "$stage/ws/consumer/window-process-exam/main.blood"
    build_trace "$profile" "$stage"
done
cd "$work"
/usr/bin/swift -module-cache-path "$work/swift-cache" replay.swift "$work/mac-dev" "$work/mac-outline-dev" | tee overlap.txt
python3 "$fixture/check-overlap.py" overlap.txt
