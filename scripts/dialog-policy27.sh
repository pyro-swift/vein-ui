#!/usr/bin/env bash
# Confirmed dialog policy, direct native routes and the two measured Web hosts.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
baseline=false; authority_negative=false
case ${1:-} in
    --baseline) baseline=true; shift ;;
    --authority-negative) authority_negative=true; shift ;;
esac
[[ $# == 1 && $(uname -sm) == 'Darwin arm64' ]] || { echo "usage: $0 [--baseline|--authority-negative] <Blood-0.0.27-pin> (arm64 Mac)" >&2; exit 2; }
scratch_parent=$(cd "${TMPDIR:-/tmp}" && pwd -P)
scratch=$(mktemp -d "$scratch_parent/vein-dialog-policy.XXXXXX")
trap 'rm -rf "$scratch"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
export TMPDIR="$scratch" PYTHONDONTWRITEBYTECODE=1
source "$repo/scripts/prepare-blood27.sh" "$1"
fixture="$repo/fixtures/dialog-projection27"
blood27_workspace "$out/native" mac-field-focus-roles-input
(
    cd "$out/native"
    mkdir pkg/preview
    cp "$fixture/"{model,native_tests}.blood pkg/preview/
    echo 'Package {name:"preview",deps:[Dep{name:"ui",allow_ffi:true}]}' >pkg/preview/package.blood
    member_list=$(echo "$members" | sed 's|,"pkg/ui/app"||')
    echo "Workspace { members:[$member_list,\"pkg/preview\"] }" >workspace.blood
    "$blood" --db "$out/native-db" test pkg/preview/native_tests.blood --engine native --show-output --timeout 45
) | tee "$out/native.log"
grep -Fq 'executed=2 passed=2 failed=0 skipped=0 refused=0' "$out/native.log"
ordinary=web-common-roles-groups; font=web-font-common-roles-groups
if ! $baseline; then ordinary+=-dialog-policy; font+=-dialog-policy; fi
blood27_workspace "$out/web" "$ordinary"
blood27_workspace "$out/font" "$font"
python3 -B - "$out/web/pkg" "$out/font/pkg" <<'PY'
import hashlib,sys
from pathlib import Path
def files(root):
    return {p.relative_to(root).as_posix():hashlib.sha256(p.read_bytes()).hexdigest() for p in root.rglob('*') if p.is_file()}
a,b=map(lambda p:files(Path(p)),sys.argv[1:])
different={k for k in a.keys()|b.keys() if a.get(k)!=b.get(k)}
expected={'ui/web/js/'+name for name in ('host.js','render.js','window.js')}
if different!=expected: raise SystemExit(f'unexpected compiler or host dependency difference: {different}')
print('Verified identical package inputs; only the three qualified host JS files differ')
PY
clang=${WASM_CLANG:-$(command -v "$BLOOD_CC")}
ld=${WASM_LD:-$(command -v wasm-ld || true)}
if [[ ! -x "$ld" ]] && command -v rustc >/dev/null; then
    ld="$(rustc --print sysroot)/lib/rustlib/$(rustc -vV | awk '/^host:/ {print $2}')/bin/gcc-ld/wasm-ld"
fi
[[ -x "$clang" && -x "$ld" ]] || { echo 'Set WASM_CLANG and WASM_LD to installed executables' >&2; exit 2; }
git --no-replace-objects -C "$pin/source" archive "$source" std tools/ui-preview | tar -xf - -C "$out/web"
mkdir "$out/site" "$out/font-site"
(
    cd "$out/web"
    mkdir pkg/preview bc
    cp tools/ui-preview/{frame,package}.blood "$fixture/"{model,view}.blood pkg/preview/
    member_list=$(echo "$members" | sed 's|,"pkg/ui/app"||')
    echo "Workspace { members:[$member_list,\"pkg/ui/app\",\"std\",\"pkg/ui/web\",\"pkg/preview\"] }" >workspace.blood
    python3 -B - <<'PY'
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
    export BLOOD_STD_STORE=0
    "$blood" --db db load .
    "$blood" --db db build preview --cdylib --target wasm32-unknown-unknown --emit-ir -o ir
    grep -Fxq 'target: wasm32-unknown-unknown' ir/MANIFEST.txt
    shasum -a 256 ir/*.ll >ir.sha256
    for file in ir/*.ll; do
        "$clang" --target=wasm32-unknown-unknown -x ir -emit-llvm -c -O0 "$file" -o "bc/$(basename "$file" .ll).bc"
    done
    shasum -a 256 -c ir.sha256 >ir-check.log
    printf '%s\n' blood_web_font_metrics_v1 blood_web_measure_text_v1 >imports.txt
    "$ld" --gc-sections --stack-first -z stack-size=1048576 --no-entry --export-if-defined=__wasm_call_ctors \
        --export-memory --lto-O3 -O3 --strip-all --allow-undefined-file=imports.txt bc/*.bc -o "$out/site/surface.wasm"
)
node - "$out/site/surface.wasm" <<'JS'
const fs=require('node:fs'),assert=require('node:assert/strict')
const m=new WebAssembly.Module(fs.readFileSync(process.argv[2]))
assert.deepEqual(WebAssembly.Module.imports(m).map(i=>[i.module,i.kind,i.name]).sort(),[
 ['env','function','blood_web_font_metrics_v1'],['env','function','blood_web_measure_text_v1']])
for(const name of ['read_surface_semantic_owners','read_surface_field_owners','read_surface_group_owners'])
 assert(WebAssembly.Module.exports(m).some(e=>e.name===name&&e.kind==='function'))
JS
cp "$out/site/surface.wasm" "$out/font-site/"
cmp "$out/site/surface.wasm" "$out/font-site/surface.wasm"
for kind in web font; do
    site="$out/site"; [[ $kind != font ]] || site="$out/font-site"
    cp "$out/$kind/pkg/ui/web/js/"{abi,editor,host,render,trap,window}.js "$site/"
    cp "$out/$kind/pkg/ui/linux/shaders.wgsl.inc" "$site/ui.wgsl"
    cp "$fixture/index.html" "$site/"
done
fonts="$repo/fixtures/font-roles26/fonts"
(cd "$fonts" && awk '$2=="Figtree.ttf"' SHA256SUMS | shasum -a 256 -c -)
cp "$fonts/Figtree.ttf" "$out/font-site/"
for site in "$out/site" "$out/font-site"; do (cd "$site" && shasum -a 256 *); done
if $authority_negative; then
    status=0
    for mode in 1 7; do
        if node "$fixture/authority-negative.cjs" "$out/site" "$mode"; then :; else status=1; fi
    done
    exit "$status"
fi
node "$fixture/browser.cjs" "$out/site" --require-policy
node "$fixture/browser.cjs" "$out/font-site" --font --require-policy
