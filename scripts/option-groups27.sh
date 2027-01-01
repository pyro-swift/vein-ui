#!/usr/bin/env bash
# Isolate the existing passive-group projection; no patched engine source.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 ]] || { echo "usage: $0 <Blood-0.0.27-pin>" >&2; exit 2; }
pin=$(cd "$1" && pwd -P)
scratch_parent=$(cd "${TMPDIR:-/tmp}" && pwd -P)
scratch=$(mktemp -d "$scratch_parent/vein-option-groups.XXXXXX")
trap 'rm -rf "$scratch"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
export TMPDIR="$scratch"
source "$repo/scripts/prepare-blood27.sh" "$pin"
clang=${WASM_CLANG:-$(command -v "$BLOOD_CC")}
ld=${WASM_LD:-$(command -v wasm-ld || true)}
if [[ ! -x "$ld" ]] && command -v rustc >/dev/null; then
    ld="$(rustc --print sysroot)/lib/rustlib/$(rustc -vV | awk '/^host:/ {print $2}')/bin/gcc-ld/wasm-ld"
fi
[[ -x "$clang" && -x "$ld" ]] || { echo 'Set WASM_CLANG and WASM_LD to installed executables' >&2; exit 2; }
git --no-replace-objects -C "$pin/source" archive "$source" std tools/ui-preview | tar -xf - -C "$out/stock"
for lane in locked current; do
    if [[ $lane == locked ]]; then profile=web-common-roles; else profile=web-common-roles-editable; fi
    build="$out/$lane-build"
    target="$out/$lane"
    blood27_workspace "$build" "$profile"
    cp -R "$out/stock/std" "$out/stock/tools" "$build/"
    mkdir -p "$target"
    (
        cd "$build"
        mkdir -p bc pkg/preview
        cp tools/ui-preview/{frame,package}.blood "$repo/fixtures/option-groups27/"*.blood pkg/preview/
        echo "Workspace { members:[$members,\"std\",\"pkg/ui/web\",\"pkg/preview\"] }" >workspace.blood
        sed -e '/data-example/d' -e 's/data-height="134"/data-height="340"/' tools/ui-preview/index.html >"$target/index.html"
        export BLOOD_STD_STORE=0
        "$blood" --db "$build/db" load .
        "$blood" --db "$build/db" test pkg/preview/native_probe.blood --engine native | tee native.log
        grep -Fq 'executed=2 passed=2 failed=0 skipped=0 refused=0' native.log
        "$blood" --db "$build/db" build preview --cdylib --target wasm32-unknown-unknown --emit-ir -o "$build/ir"
        grep -Fxq 'target: wasm32-unknown-unknown' ir/MANIFEST.txt
        for file in ir/*.ll; do
            "$clang" --target=wasm32-unknown-unknown -x ir -emit-llvm -c -O0 "$file" -o "bc/$(basename "$file" .ll).bc"
        done
        "$ld" --gc-sections --stack-first -z stack-size=1048576 --no-entry --export-if-defined=__wasm_call_ctors             --export-memory --lto-O3 -O3 --strip-all bc/*.bc -o "$target/surface.wasm"
        node -e 'if(WebAssembly.Module.imports(new WebAssembly.Module(require("fs").readFileSync(process.argv[1]))).length)process.exit(1)' "$target/surface.wasm"
        cp pkg/ui/web/js/{abi,editor,host,render,trap,window}.js "$target/"
        cp pkg/ui/linux/shaders.wgsl.inc "$target/ui.wgsl"
        (cd "$target" && shasum -a 256 *) >"$target.sha256"
    )
done
CHROME="${CHROME:?Set CHROME to the local browser executable}" node "$repo/fixtures/option-groups27/browser.cjs" "$out" locked,current
