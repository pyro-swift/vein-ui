#!/usr/bin/env bash
# Sourced only by the opt-in .27 gates. Run pristine controls before creating any derivative.
pin=$(cd "$1" && pwd -P)
case "$(uname -sm)" in
    'Darwin arm64')
        platform=macos-arm64
        export BLOOD_CC=${BLOOD_CC:-clang}
        compiler=46658db85fb6f459f9c483be2286b0ebd7692dee026e1f2144df73248adda9cc
        sysroot=7f7bdafb6fd2902b00ceb24172149ad37c1653d314e653e0a8654db55d9fa44d
        banner='blood 0.0.27 (#fcb6d629, store vintage #b6a0044a)' ;;
    'Linux x86_64')
        platform=linux-x86_64
        export BLOOD_CC=${BLOOD_CC:-clang-23}
        compiler=56875836675404255cedcf0958773d954955e3f8b75611410aecd569285cbf6f
        sysroot=86e1cf62295ce6d7ebfb5ae54f04c18ad73e7d9dc37600717b48695cef56d883
        banner='blood 0.0.27 (#b574eb11, store vintage #b6a0044a)' ;;
    *) echo "Unsupported host $(uname -sm)" >&2; exit 2 ;;
esac
archive="blood-0.0.27-$platform.tar.gz"
source=635fdfc3b31d20361847ba01d5da6d3fd8193937
ui_tree=e899f50c8da8e98976f5ef6e2c5a22707985cb95
manifest=7601c4ded26900f8f0223a9a6fa65b8d715552dbe40bd9b4fd11b62ae6e5ca65
out=$(mktemp -d "${TMPDIR:-/tmp}/vein-blood27.XXXXXX")
source "$repo/scripts/blood-build-root.sh"
echo "Evidence directory: $out"
mkdir "$vein_build_root/toolchain" "$out/stock"
(
    cd "$pin"
    echo "$manifest  SHA256SUMS.txt" | shasum -a 256 -c -
    for entry in "$archive" UPGRADE.md api-diff.txt; do
        awk -v file="$entry" '$2 == file' SHA256SUMS.txt | shasum -a 256 -c -
    done
    [[ $(git --no-replace-objects -C source rev-parse HEAD) == "$source" ]]
    [[ $(git --no-replace-objects -C source rev-parse "$source:pkg/ui") == "$ui_tree" ]]
    tar -xzf "$archive" -C "$vein_build_root/toolchain"
    git --no-replace-objects -C source archive "$source" pkg/{ui,abi,color,gpu,motion,verify} | tar -xf - -C "$out/stock"
)
blood="$vein_build_root/toolchain/blood"
export BLOOD_TOOLCHAIN=local BLOOD_STD_STORE="$vein_build_root/toolchain/std-store" BLOOD_NO_VERDICT_CACHE=1
export BLOOD_OBJ_CACHE="$vein_build_root/obj-cache" BLOOD_PKG_CACHE="$vein_build_root/pkg-cache"
{
    echo "source=$source ui_tree=$ui_tree"
    grep -F "  $archive" "$pin/SHA256SUMS.txt"
    echo "$compiler  $blood" | shasum -a 256 -c -
    echo "$sysroot  $BLOOD_STD_STORE/sysroot.k2" | shasum -a 256 -c -
    "$blood" --version | tee "$out/banner"
    printf '%s\n' "$banner" | cmp - "$out/banner"
    "$BLOOD_CC" --version
    shasum -a 256 "$repo/patches/blood-v0.0.27-profiles.json"
} | tee "$out/pin.txt"

members='"pkg/ui","pkg/ui/app","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/ui/tokens","pkg/abi","pkg/color","pkg/gpu","pkg/motion","pkg/verify"'
(
    cd "$out/stock"
    cp -R "$repo/fixtures/blood27-doc" pure
    cp -R "$repo/fixtures/tracer" tracer
    echo "Workspace { members:[$members,\"pure\",\"tracer\"] }" >workspace.blood
    "$blood" --db "$vein_build_root/stock-db" test pure/ --engine vm
    "$blood" --db "$vein_build_root/stock-db" test tracer/tracer_tests.blood pkg/ui/phase0_contract_tests.blood pkg/ui/slab_tests.blood --engine native
) | tee "$out/pristine.log"
grep -Fq 'executed=1 passed=1 failed=0 skipped=0 refused=0' "$out/pristine.log"
grep -Fq 'executed=48 passed=48 failed=0 skipped=0 refused=0' "$out/pristine.log"

blood27_workspace() {
    mkdir "$1"
    cp -R "$out/stock/pkg" "$1/"
    python3 "$repo/scripts/stage-blood27.py" "$1" "$2"
    echo "Workspace { members:[$members] }" >"$1/workspace.blood"
}
