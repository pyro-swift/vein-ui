#!/bin/bash
# Sourced by portable gates. Produces a verified compiler and a disposable workspace.
pin=$(cd "$1" && pwd)
case "$(uname -s)/$(uname -m)" in
    Linux/x86_64)
        platform=linux-x86_64
        export BLOOD_CC=${BLOOD_CC:-clang-20}
        release=48d8559540831112ae35d5699db990eec5176566eee8e3ac29505fd34e62c1e6
        compiler=f6f1c44da629d35f7fc79dfb3fe16bbc4ed8aaeaba0877659229b579e2413f40
        sysroot=20cb6ff2bc0701e208424acc598615955917a9f5d0e2bec102db88945e90a587 ;;
    Darwin/arm64)
        platform=macos-arm64
        export BLOOD_CC=${BLOOD_CC:-clang}
        release=d057a989731a975d68da322a5cee546b72dff5a0553ae9a7df0bf3cdbe2bf028
        compiler=24396022cdd65d8bbf61c8f4d4e3e091847107a4add767a15f679929cf5aef7b
        sysroot=c30f7b6f7afea9e9391b97c34fe57943b6229eb311d0a2fc84a59b415f92c873 ;;
    *) echo "Unsupported replay host: $(uname -sm)" >&2; exit 2 ;;
esac
archive="blood-0.0.26-$platform.tar.gz"
source=5e39bf1df33b6f948a10ad29dc8060682bf0233d
ui_tree=b3426c1b1eb57aec47bd85e4e2729298e14d70dd
[[ $(shasum -a 256 "$pin/$archive" | cut -d ' ' -f1) == "$release" ]]
[[ $(shasum -a 256 "$pin/SHA256SUMS.txt" | cut -d ' ' -f1) == 52d9e93dadad7a858957e3ec37fc831cbd6251f8b777c04eb5026dcd41285f61 ]]
grep -Fxq "$release  $archive" "$pin/SHA256SUMS.txt"
[[ $(git -C "$pin/source" rev-parse HEAD) == "$source" ]]
[[ $(git -C "$pin/source" rev-parse "$source:pkg/ui") == "$ui_tree" ]]
out=$(mktemp -d "${TMPDIR:-/tmp}/vein-portable.XXXXXX")
source "$repo/scripts/blood-build-root.sh"
mkdir "$vein_build_root/toolchain" "$out/ws"
printf 'Evidence directory: %s\n' "$out"
# Fresh extraction avoids trusting a possibly changed installed std-store; only the pinned Git tree is staged.
tar -xzf "$pin/$archive" -C "$vein_build_root/toolchain"
blood="$vein_build_root/toolchain/blood"
export BLOOD_STD_STORE="$vein_build_root/toolchain/std-store"
export BLOOD_OBJ_CACHE="$vein_build_root/obj-cache" BLOOD_PKG_CACHE="$vein_build_root/pkg-cache" BLOOD_NO_VERDICT_CACHE=1
{
    echo "archive_sha256=$release source=$source ui_tree=$ui_tree"
    shasum -a 256 "$blood" "$BLOOD_STD_STORE/sysroot.k2" | awk '{ print $1 }'
    "$blood" --version
    uname -sm; "$BLOOD_CC" --version
} | tee "$out/pin.txt"
[[ $(shasum -a 256 "$blood" | cut -d ' ' -f1) == "$compiler" ]]
[[ $(shasum -a 256 "$BLOOD_STD_STORE/sysroot.k2" | cut -d ' ' -f1) == "$sysroot" ]]
git -C "$pin/source" archive "$source" pkg/{ui,abi,color,gpu,motion,verify} | tar -xf - -C "$out/ws"
if [[ ${check_stock_style:-false} == true ]]; then
    (
        cd "$out/ws"
        echo 'Workspace { members:["pkg/ui","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/ui/tokens","pkg/abi","pkg/color","pkg/gpu","pkg/motion","pkg/verify"] }' >workspace.blood
        "$blood" --db "$vein_build_root/stock-db" test pkg/ui/phase0_contract_tests.blood pkg/ui/slab_tests.blood | tee "$out/stock-style-tests.txt"
    )
fi
"$repo/scripts/stage-blood26-portable.sh" "$out/ws" | tee "$out/portable-stage.txt"
