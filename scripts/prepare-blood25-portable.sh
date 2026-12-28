#!/bin/bash
# Sourced by portable gates. Produces a verified compiler and a disposable workspace.
pin=$(cd "$1" && pwd)
case "$(uname -s)/$(uname -m)" in
    Linux/x86_64)
        platform=linux-x86_64
        export BLOOD_CC=${BLOOD_CC:-clang-20}
        release=0c5e90877eda2a174500dbe02f37b35b0c5e771a7e60919b3eb42cb517fd7e84
        compiler=1b4f8035447afe307ce1c48239579948ddab8b0014e09f44661e7eafd63192de
        sysroot=5e55cc267da52fbc17e7158882d713a93feb3ca865fb4b65ffd3a9dddb9ae86a ;;
    Darwin/arm64)
        platform=macos-arm64
        export BLOOD_CC=${BLOOD_CC:-clang}
        release=d480f13c805a11a829297fd5dcc9cb0cef71fbcbbacae87725dd3edaabdbe566
        compiler=50913458f1b8177e8a094bb49efec55f5c7d13c6fedd06feef828207a2eba1c6
        sysroot=ec7992c5dc738493bd6a5e23d82da63645cf621a8634bfd6c4d57615edd0e84c ;;
    *) echo "Unsupported replay host: $(uname -sm)" >&2; exit 2 ;;
esac
archive="blood-0.0.25-$platform.tar.gz"
source=427981f4d5a53da52eaa1f70b75170bd23c2de46
ui_tree=6f5d1479cabdc37d868eb579316750dbcc9ce141
[[ $(shasum -a 256 "$pin/$archive" | cut -d ' ' -f1) == "$release" ]]
grep -Fxq "$release  $archive" "$pin/SHA256SUMS.txt"
[[ $(git -C "$pin/source" rev-parse HEAD) == "$source" ]]
[[ $(git -C "$pin/source" rev-parse "$source:pkg/ui") == "$ui_tree" ]]
out=$(mktemp -d "${TMPDIR:-/tmp}/vein-portable.XXXXXX")
mkdir "$out/toolchain" "$out/ws"
printf 'Evidence directory: %s\n' "$out"
# Fresh extraction avoids trusting a possibly changed installed std-store; only the pinned Git tree is staged.
tar -xzf "$pin/$archive" -C "$out/toolchain"
blood="$out/toolchain/blood"
export BLOOD_STD_STORE="$out/toolchain/std-store"
export BLOOD_OBJ_CACHE="$out/obj-cache" BLOOD_PKG_CACHE="$out/pkg-cache" BLOOD_NO_VERDICT_CACHE=1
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
        "$blood" --db "$out/stock-db" test pkg/ui/phase0_contract_tests.blood pkg/ui/slab_tests.blood | tee "$out/stock-style-tests.txt"
    )
fi
"$repo/scripts/stage-blood25-portable.sh" "$out/ws" | tee "$out/portable-stage.txt"
