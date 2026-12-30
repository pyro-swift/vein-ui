#!/usr/bin/env bash
# Serial E01 input on two freshly built, owned children. Requires existing AX and posting access.
set -euo pipefail
[[ $(uname -sm) == 'Darwin arm64' && $# -ge 1 && $# -le 3 ]] || exit 2
mode=${2:-}
[[ $# == 1 || $mode == --field-route27-control || $mode == --field-route27-candidate ]] || exit 2
[[ $# -lt 3 || $3 == --build-only ]] || exit 2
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

patches=("$proof/trace.patch" "$fixture/prefix.patch")
check=("$fixture/check-overlap.py" "$work/overlap.txt")
if [[ -n $mode ]]; then
    (cd "$work" && git apply "$fixture/synchronize.patch")
    check+=(--synchronized)
    patches+=("$fixture/delivery.patch")
    if [[ $mode == --field-route27-candidate ]]; then
        patches=("$fixture/unmark-accept.patch" "$fixture/range.patch" "$fixture/ordered.patch"
                 "$fixture/unmark-bind.patch" "$fixture/search-binding.patch" "${patches[@]}")
    else
        check+=(--baseline)
    fi
    echo "$mode" > "$work/mode.txt"
    shasum -a 256 "$proof/replay.swift" "$fixture/overlap.patch" "$fixture/synchronize.patch" \
        "$work/replay.swift" "$fixture/check-overlap.py" "${patches[@]}" | tee "$work/inputs.sha256"
fi

build_trace() (
    out="$work/$1-dev"
    mkdir "$out"
    cp -R "$2/ws" "$2/toolchain" "$out/"
    export BLOOD_TOOLCHAIN=local BLOOD_STD_STORE="$out/toolchain/std-store" BLOOD_NO_VERDICT_CACHE=1
    export BLOOD_OBJ_CACHE="$out/obj-cache" BLOOD_PKG_CACHE="$out/pkg-cache"
    export XDG_CACHE_HOME="$out/cache" TMPDIR="$out/tmp/" CLANG_MODULE_CACHE_PATH="$out/cc-cache"
    mkdir -p "$TMPDIR"
    cd "$out/ws"
    for patch in "${patches[@]}"; do git apply "$patch"; done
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
    if [[ -n $mode ]]; then
        # Check the uninstrumented Kit artifact before touching its disposable copy.
        hash=ef085b03738abd5044583b5d4b3c4e6580b271cc318fa4aeb0109c2d17b08755
        if [[ $profile == mac-outline ]]; then
            hash=4fa94da9fda580f78178b4aa7c16d471542e909e4e4c5e275bc0202baf88145d
        fi
        echo "$hash  $stage/kit-consumer" | shasum -a 256 -c -
        shasum -a 256 -c "$work/inputs.sha256"
    fi
    build_trace "$profile" "$stage"
done
cd "$work"
if [[ -n $mode ]]; then
    shasum -a 256 -c inputs.sha256
    shasum -a 256 mac-dev/kit-consumer mac-outline-dev/kit-consumer | tee binaries.sha256
fi
if [[ ${3:-} == --build-only ]]; then
    /usr/bin/swiftc -module-cache-path "$work/swift-cache" -typecheck replay.swift
    exit 0
fi
/usr/bin/swift -module-cache-path "$work/swift-cache" replay.swift "$work/mac-dev" "$work/mac-outline-dev" | tee overlap.txt
python3 "${check[@]}"
