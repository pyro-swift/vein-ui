#!/usr/bin/env bash
# Measured Web profiles from the same declarations and preview binder.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
editable=false
if [[ ${1:-} == --editable ]]; then editable=true; shift; fi
[[ $# == 1 || $# == 2 ]] || { echo "usage: $0 [--editable] <Blood-0.0.27-pin> [new-artifact-directory]" >&2; exit 2; }
pin=$(cd "$1" && pwd -P)
artifacts=
if [[ $# == 2 ]]; then
    artifacts="$(cd "$(dirname "$2")" && pwd -P)/$(basename "$2")"
    mkdir "$artifacts"
fi
scratch_parent=$(cd "${TMPDIR:-/tmp}" && pwd -P)
scratch=$(mktemp -d "$scratch_parent/vein-web-common-roles.XXXXXX")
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
node --version
"$ld" --version
shasum -a 256 "$clang" "$ld"
git --no-replace-objects -C "$pin/source" archive "$source" std tools/ui-preview | tar -xf - -C "$out/stock"
fixture="$repo/fixtures/web-common-roles27"

build_web() (
    local kind="$1" profile="$2" build="$out/$1-build" site="$out/$1"
    blood27_workspace "$build" "$profile"
    mkdir "$site" "$build/bc" "$build/pkg/preview"
    cp -R "$out/stock/std" "$build/"
    cp "$out/stock/tools/ui-preview/"{frame,package}.blood "$fixture/view.blood" "$build/pkg/preview/"
    if $editable; then
        local choice="$repo/fixtures/editable-choice27" key="$repo/fixtures/editable-key27"
        cp "$choice/"{current,export,choice_export,native_probe}.blood "$build/pkg/preview/"
        python3 "$key/compose.py" "$choice/view.blood" "$build/pkg/preview/view.blood"
        cp "$key/key.blood" "$build/pkg/preview/"
        cp "$key/native_probe.blood" "$build/pkg/preview/key_probe_tests.blood"
        cp "$key/index.html" "$site/"
    else
        cp "$fixture/index.html" "$site/"
    fi
    cd "$build"
    echo "Workspace { members:[$members,\"std\",\"pkg/ui/web\",\"pkg/preview\"] }" >workspace.blood
    if $editable && [[ $kind == ordinary ]]; then
        export BLOOD_STD_STORE=0
        "$blood" --db "$build/db" test pkg/preview/native_probe.blood pkg/preview/key_probe_tests.blood --engine native --show-output | tee native.log
        grep -Fq 'executed=3 passed=3 failed=0 skipped=0 refused=0' native.log
    fi
    python3 - <<'PY'
from pathlib import Path
for name,old,new in [
    ('package','path: "../ui/web" } }','path: "../ui/web" }, allow_ffi: true }'),
    ('frame','s.surface.step_with(mut s.model, now_ns, kind, mods, a, b, draw, on)',
     'provide { ui.web.BrowserTextHost, ui.web.BrowserTextProbe } { s.surface.step_measured_with(mut s.model, now_ns, kind, mods, a, b, draw, on) }'),
]:
    path=Path(f'pkg/preview/{name}.blood')
    data=path.read_text()
    if data.count(old)!=1: raise SystemExit(f'Unexpected preview template {path}')
    path.write_text(data.replace(old,new))
PY
    if [[ $kind == font ]]; then
        local fonts="$repo/fixtures/font-roles26/fonts"
        (cd "$fonts" && awk '$2=="Figtree.ttf"' SHA256SUMS | shasum -a 256 -c -)
        cp "$fonts/Figtree.ttf" "$site/"
        node pkg/ui/web/js/window_render_test.js
    elif $editable; then
        node pkg/ui/web/js/window_render_test.js
    fi
    export BLOOD_STD_STORE=0
    if $editable && [[ $kind == font ]]; then
        # The two exact staged source trees differ only in runtime JavaScript.
        # Verify all package/compiler inputs byte-for-byte before sharing the module.
        python3 - "$out/ordinary-build" "$build" <<'PY'
from pathlib import Path
import hashlib,sys
skip={"pkg/ui/web/js/host.js","pkg/ui/web/js/render.js","pkg/ui/web/js/window.js"}
def inputs(root):
    result={}
    for prefix in ("pkg","std"):
        for p in (root/prefix).rglob("*"):
            if p.is_file():
                key=p.relative_to(root).as_posix()
                if key not in skip:
                    result[key]=hashlib.sha256(p.read_bytes()).hexdigest()
    result["workspace.blood"]=(root/"workspace.blood").read_bytes()
    return result
if inputs(Path(sys.argv[1])) != inputs(Path(sys.argv[2])):
    raise SystemExit("ordinary and font compilation inputs differ")
PY
        cp "$out/ordinary/surface.wasm" "$site/"
        printf '%s\n' blood_web_font_metrics_v1 blood_web_measure_text_v1 >imports.txt
    else
        "$blood" --db "$build/db" load .
        "$blood" --db "$build/db" build preview --cdylib --target wasm32-unknown-unknown --emit-ir -o "$build/ir"
        grep -Fxq 'target: wasm32-unknown-unknown' ir/MANIFEST.txt
        shasum -a 256 ir/*.ll >ir.sha256
        for file in ir/*.ll; do
            "$clang" --target=wasm32-unknown-unknown -x ir -emit-llvm -c -O0 "$file" -o "bc/$(basename "$file" .ll).bc"
        done
        shasum -a 256 -c ir.sha256 >ir-check.log
        printf '%s\n' blood_web_font_metrics_v1 blood_web_measure_text_v1 >imports.txt
        "$ld" --gc-sections --stack-first -z stack-size=1048576 --no-entry --export-if-defined=__wasm_call_ctors \
            --export-memory --lto-O3 -O3 --strip-all --allow-undefined-file=imports.txt bc/*.bc -o "$site/surface.wasm"
    fi
    node - "$site/surface.wasm" <<'JS'
const fs=require('node:fs'),assert=require('node:assert/strict')
const module_=new WebAssembly.Module(fs.readFileSync(process.argv[2]))
const expected=fs.readFileSync('imports.txt','utf8').trim().split('\n').map(n=>['env','function',n])
assert.deepEqual(WebAssembly.Module.imports(module_).map(i=>[i.module,i.kind,i.name]).sort(),expected)
for(const name of ['read_surface_semantic_owners','read_surface_field_owners'])
  assert(WebAssembly.Module.exports(module_).some(e=>e.name===name&&e.kind==='function'))
console.log('Verified imports and two independent owner exports',expected)
JS
    cp pkg/ui/web/js/{abi,editor,host,render,trap,window}.js "$site/"
    cp pkg/ui/linux/shaders.wgsl.inc "$site/ui.wgsl"
    (cd "$site" && shasum -a 256 *) | tee "$site.sha256"
    if [[ -n "$artifacts" ]]; then cp -R "$site" "$artifacts/$kind"; if $editable; then cp "$site.sha256" "$artifacts/$kind.sha256"; fi; fi
)
if $editable; then
    build_web ordinary web-common-roles-editable
    build_web font web-font-common-roles-editable
    key="$repo/fixtures/editable-key27"
    node "$key/browser.cjs" "$out/ordinary" fixed controls --combined
    node "$key/browser.cjs" "$out/font" fixed controls --combined --font
    node "$repo/fixtures/editable-choice27/browser.cjs" "$out" ordinary,font
    # The old reader ignores the new reserved bit; no extra Wasm build.
    blood27_workspace "$out/legacy-reader-build" web-common-roles
    cp -R "$out/ordinary" "$out/legacy-reader"
    cp "$out/legacy-reader-build/pkg/ui/web/js/"{abi,editor,host,render,trap,window}.js "$out/legacy-reader/"
    (cd "$out/legacy-reader" && shasum -a 256 *) >"$out/legacy-reader.sha256"
    node "$key/browser.cjs" "$out/legacy-reader" legacy basic --combined
else
    build_web ordinary web-common-roles
    build_web font web-font-common-roles
    node "$fixture/browser.cjs" "$out"
fi
