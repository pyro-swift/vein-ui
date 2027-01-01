#!/usr/bin/env bash
# Measured Web full-reveal evidence; both exact host profiles share one Wasm.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 || ( $# == 2 && $2 == --groups ) || ( ( $# == 2 || $# == 3 ) && ( $2 == --actions || $2 == --hidden-actions ) ) ]] || { echo "usage: $0 <Blood-0.0.27-pin> [--groups|--actions|--hidden-actions [new evidence directory]]" >&2; exit 2; }
groups=${2:-}
artifacts=
if [[ $# == 3 ]]; then
    artifacts="$(cd "$(dirname "$3")" && pwd -P)/$(basename "$3")"
    mkdir "$artifacts"
fi
scratch_parent=$(cd "${TMPDIR:-/tmp}" && pwd -P)
scratch=$(mktemp -d "$scratch_parent/vein-web-full-reveal.XXXXXX")
trap 'rm -rf "$scratch"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
export TMPDIR="$scratch" PYTHONDONTWRITEBYTECODE=1
source "$repo/scripts/prepare-blood27.sh" "$1"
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
fixture="$repo/fixtures/web-full-reveal27"
if [[ $groups == --groups ]]; then fixture="$repo/fixtures/option-groups27"; fi
if [[ $groups == --actions ]]; then fixture="$repo/fixtures/web-action-reveal27"; fi
if [[ $groups == --hidden-actions ]]; then fixture="$repo/fixtures/web-hidden-action-reveal27"; fi
for kind in ordinary font; do
    profile=web-common-roles-editable-full-reveal
    [[ $kind != font ]] || profile=web-font-common-roles-editable-full-reveal
    if [[ $groups == --groups ]]; then
        profile=web-common-roles-groups
        [[ $kind != font ]] || profile=web-font-common-roles-groups
    fi
    if [[ $groups == --actions || $groups == --hidden-actions ]]; then
        profile=web-common-roles-groups-anchor-flow-action-reveal
        [[ $kind != font ]] || profile=web-font-common-roles-groups-anchor-flow-action-reveal
        [[ $groups != --hidden-actions ]] || profile="$profile-hidden-action-reveal"
    fi
    build="$out/$kind-build"
    site="$out/$kind"
    blood27_workspace "$build" "$profile"
    mkdir "$site" "$build/pkg/preview"
    cp -R "$out/stock/std" "$out/stock/tools" "$build/"
    cp "$build/tools/ui-preview/"{frame,package}.blood "$fixture/view.blood" "$build/pkg/preview/"
    if [[ $groups == --groups ]]; then
        cp "$fixture/export.blood" "$fixture/candidate/"*.blood "$build/pkg/preview/"
        cp "$fixture/candidate/index.html" "$site/"
    elif [[ $groups == --actions || $groups == --hidden-actions ]]; then
        cp "$repo/fixtures/option-groups27/"export.blood "$repo/fixtures/option-groups27/candidate/group_export.blood" "$repo/fixtures/web-anchor-flow27/field_export.blood" "$build/pkg/preview/"
        cp "$fixture/index.html" "$site/"
    else
        cp "$fixture/index.html" "$site/"
    fi
    (
        cd "$build"
        echo "Workspace { members:[$members,\"std\",\"pkg/ui/web\",\"pkg/preview\"] }" >workspace.blood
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
        node --input-type=module - "$build" <<'JS'
import {pathToFileURL} from 'node:url'
import path from 'node:path'
const root=process.argv[2],m=await import(pathToFileURL(path.join(root,'pkg/ui/web/js/abi_check.js')))
await m.assertAbiSync(root);console.log('ABI sync: ok')
JS
    )
    cp "$build/pkg/ui/web/js/"{abi,editor,host,render,trap,window}.js "$site/"
    cp "$build/pkg/ui/linux/shaders.wgsl.inc" "$site/ui.wgsl"
done
python3 -B - "$out/ordinary-build" "$out/font-build" <<'PY'
import hashlib,sys
from pathlib import Path
def inputs(root):
    files = [p for prefix in ('pkg','std','tools') for p in (root/prefix).rglob('*') if p.is_file()]
    files.append(root/'workspace.blood')
    return {p.relative_to(root).as_posix():hashlib.sha256(p.read_bytes()).hexdigest() for p in files}
a,b=map(lambda p:inputs(Path(p)),sys.argv[1:])
different={k for k in a.keys()|b.keys() if a.get(k)!=b.get(k)}
expected={'pkg/ui/web/js/'+name for name in ('host.js','render.js','window.js')}
if different!=expected: raise SystemExit(f'unexpected compiler or host dependency difference: {different}')
print('Verified identical compilation inputs; only the three qualified host JS files differ')
PY
(
    cd "$out/ordinary-build"
    mkdir bc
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
        --export-memory --lto-O3 -O3 --strip-all --allow-undefined-file=imports.txt bc/*.bc -o "$out/ordinary/surface.wasm"
)
node - "$out/ordinary/surface.wasm" "$groups" <<'JS'
const fs=require('node:fs'),assert=require('node:assert/strict')
const m=new WebAssembly.Module(fs.readFileSync(process.argv[2]))
assert.deepEqual(WebAssembly.Module.imports(m).map(i=>[i.module,i.kind,i.name]).sort(),[
 ['env','function','blood_web_font_metrics_v1'],['env','function','blood_web_measure_text_v1']])
const required=['read_surface_semantic_owners','read_surface_field_owners']
if(['--groups','--actions','--hidden-actions'].includes(process.argv[3]))required.push('read_surface_group_owners')
for(const name of required)
 assert(WebAssembly.Module.exports(m).some(e=>e.name===name&&e.kind==='function'))
console.log('Verified two original imports and owner exports')
JS
cp "$out/ordinary/surface.wasm" "$out/font/"
cmp "$out/ordinary/surface.wasm" "$out/font/surface.wasm"
fonts="$repo/fixtures/font-roles26/fonts"
(cd "$fonts" && awk '$2=="Figtree.ttf"' SHA256SUMS | shasum -a 256 -c -)
cp "$fonts/Figtree.ttf" "$out/font/"
for kind in ordinary font; do
    (cd "$out/$kind" && shasum -a 256 *) | tee "$out/$kind.sha256"
done
if [[ -n $artifacts ]]; then
    cp "$out/"{ordinary,font}.sha256 "$out/"{pin.txt,pristine.log} "$artifacts/"
    cp -R "$out/ordinary" "$out/font" "$artifacts/"
fi
if [[ $groups == --groups ]]; then
    node "$fixture/candidate/browser.cjs" "$out" ordinary,font --combined
else
    log="$out/browser.log"
    [[ -z $artifacts ]] || log="$artifacts/browser.log"
    node "$fixture/browser.cjs" "$out" 2>&1 | tee "$log"
fi
