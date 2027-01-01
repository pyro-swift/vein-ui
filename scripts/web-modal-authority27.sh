#!/usr/bin/env bash
# Final paired Web authority + layout qualification; one disposable build
# workspace, one independently linked Wasm per fixture, two actual hosts.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 2 || $# == 3 ]] || { echo "usage: $0 <Blood-0.0.27-pin> <new evidence directory> [all|comma-separated modal,hidden,lifecycle,preferred,composed,ime-press|ellipsis]" >&2; exit 2; }
which_case=${3:-all}
if [[ $which_case != all && $which_case != ellipsis ]]; then
    IFS=, read -r -a cases <<<"$which_case"
    for name in "${cases[@]}"; do
        case "$name" in modal|hidden|lifecycle|preferred|composed|ime-press) ;; *) exit 2;; esac
    done
fi
evidence="$(cd "$(dirname "$2")" && pwd -P)/$(basename "$2")"
mkdir "$evidence"
scratch_parent=$(cd "${TMPDIR:-/tmp}" && pwd -P)
scratch=$(mktemp -d "$scratch_parent/vein-web-modal-authority.XXXXXX")
trap 'rm -rf "$scratch"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
export TMPDIR="$scratch" PYTHONDONTWRITEBYTECODE=1
source "$repo/scripts/prepare-blood27.sh" "$1"
cp "$out/pin.txt" "$out/pristine.log" "$evidence/"
clang=${WASM_CLANG:-$(command -v "$BLOOD_CC")}
ld=${WASM_LD:-$(command -v wasm-ld || true)}
if [[ ! -x "$ld" ]] && command -v rustc >/dev/null; then
    ld="$(rustc --print sysroot)/lib/rustlib/$(rustc -vV | awk '/^host:/ {print $2}')/bin/gcc-ld/wasm-ld"
fi
[[ -x "$clang" && -x "$ld" ]] || { echo 'Set WASM_CLANG and WASM_LD to installed executables' >&2; exit 2; }
{ node --version; "$ld" --version; shasum -a 256 "$clang" "$ld"; } | tee "$evidence/toolchain.txt"

for kind in ordinary font; do
    prefix=web
    [[ $kind != font ]] || prefix=web-font
    profile="$prefix-common-roles-groups-anchor-flow-action-reveal-hidden-action-reveal-modal-authority-preferred-fit"
    if [[ $which_case == ellipsis ]]; then profile="$profile-declared-text-ellipsis"; fi
    if [[ $which_case == composed ]]; then profile="$profile-declared-text-ellipsis-ordinary-groups-direct-outside-composed-action-reveal"; fi
    if [[ $which_case == ime-press ]]; then profile="$profile-declared-text-ellipsis-ordinary-groups-direct-outside-composed-action-reveal-dialog-trigger-ordinary-lists-web-ime-pointer-order"; fi
    build="$out/$kind-build"
    blood27_workspace "$build" "$profile" | tee "$evidence/$kind.stage.txt"
    git --no-replace-objects -C "$pin/source" archive "$source" std tools/ui-preview | tar -xf - -C "$build"
    node --input-type=module - "$build" <<'JS'
import {pathToFileURL} from 'node:url'
import path from 'node:path'
const root=process.argv[2],m=await import(pathToFileURL(path.join(root,'pkg/ui/web/js/abi_check.js')))
await m.assertAbiSync(root);console.log('ABI sync: ok')
JS
    node "$build/pkg/ui/web/js/window_render_test.js" | tee "$evidence/$kind.host-tests.txt"
done
python3 -B - "$out/ordinary-build" "$out/font-build" <<'PY' | tee "$evidence/peer-inputs.txt"
import hashlib,sys
from pathlib import Path
def inputs(root):
    files=[p for p in root.rglob('*') if p.is_file()]
    return {p.relative_to(root).as_posix():hashlib.sha256(p.read_bytes()).hexdigest() for p in files}
a,b=map(lambda p:inputs(Path(p)),sys.argv[1:])
different={k for k in a.keys()|b.keys() if a.get(k)!=b.get(k)}
expected={'pkg/ui/web/js/'+n for n in ('host.js','render.js','window.js')}
if different!=expected: raise SystemExit(f'unexpected source difference {different}')
print('Identical compiler inputs; distinct exact host modules:',sorted(different))
PY

build="$out/ordinary-build"
fonts="$repo/fixtures/font-roles26/fonts"
(cd "$fonts" && shasum -a 256 -c SHA256SUMS) | tee "$evidence/font-hashes.txt"
export BLOOD_STD_STORE=0
: > "$evidence/wasms.sha256"

build_case() {
    local name=$1
    local dest="$evidence/$name"
    mkdir "$dest" "$dest/ordinary"
    local font_kind=font
    [[ $name != lifecycle ]] || font_kind=fonts
    mkdir "$dest/$font_kind"
    # This directory is allocated by prepare-blood27 above. Drop only the
    # previous fixture's app and output files; keep the compiler DB warm.
    rm -rf "$build/pkg/preview" "$build/ir" "$build/bc"
    mkdir "$build/pkg/preview" "$build/bc"
    cp "$build/tools/ui-preview/"{frame,package}.blood "$build/pkg/preview/"
    case "$name" in
        modal)
            # Only the namespace changes when binding the shared pure View.
            sed '1s/namespace modal_probe/namespace preview/' "$repo/fixtures/modal-authority27/model.blood" >"$build/pkg/preview/model.blood"
            cp "$repo/fixtures/modal-authority-web27/web-export.blood" "$build/pkg/preview/view.blood"
            cp "$repo/fixtures/modal-authority-web27/index.html" "$dest/ordinary/"
            ;;
        hidden|composed|ime-press)
            grep -Fq -- '--include-nested' "$repo/fixtures/web-hidden-action-reveal27/browser.cjs"
            grep -Fq -- '--presentation-gap' "$repo/fixtures/web-hidden-action-reveal27/browser.cjs"
            cp "$repo/fixtures/web-hidden-action-reveal27/view.blood" "$build/pkg/preview/"
            cp "$repo/fixtures/option-groups27/export.blood" "$repo/fixtures/option-groups27/candidate/group_export.blood" "$repo/fixtures/web-anchor-flow27/field_export.blood" "$build/pkg/preview/"
            cp "$repo/fixtures/web-hidden-action-reveal27/index.html" "$dest/ordinary/"
            ;;
        lifecycle)
            cp "$repo/fixtures/web-lifecycle27/view.blood" "$build/pkg/preview/"
            ;;
        ellipsis)
            cp "$repo/fixtures/text-ellipsis27/"{view,state_export}.blood "$build/pkg/preview/"
            cp "$repo/fixtures/option-groups27/export.blood" "$repo/fixtures/option-groups27/candidate/group_export.blood" "$repo/fixtures/web-anchor-flow27/field_export.blood" "$build/pkg/preview/"
            cp "$repo/fixtures/text-ellipsis27/index.html" "$dest/ordinary/"
            ;;
        preferred)
            cp "$repo/fixtures/web-preferred-fit27/export.blood" "$build/pkg/preview/view.blood"
            for part in model plan; do
                sed '1s/namespace autofit_preferred27/namespace preview/' "$repo/fixtures/autofit-preferred27/$part.blood" >"$build/pkg/preview/$part.blood"
            done
            cp "$repo/fixtures/web-preferred-fit27/index.html" "$dest/ordinary/"
            ;;
    esac
    (
        cd "$build"
        echo "Workspace { members:[$members,\"std\",\"pkg/ui/web\",\"pkg/preview\"] }" >workspace.blood
        python3 -B - "$name" <<'PY'
from pathlib import Path
import sys
for filename,old,new in [
    ('package','path: "../ui/web" } }','path: "../ui/web" }, allow_ffi: true }'),
    ('frame','s.surface.step_with(mut s.model, now_ns, kind, mods, a, b, draw, on)',
     'provide { ui.web.BrowserTextHost, ui.web.BrowserTextProbe } { s.surface.step_measured_with(mut s.model, now_ns, kind, mods, a, b, draw, on) }'),
]:
    p=Path(f'pkg/preview/{filename}.blood');s=p.read_text()
    if s.count(old)!=1:raise SystemExit(f'unexpected official binder {p}')
    p.write_text(s.replace(old,new))
if sys.argv[1]=='preferred':
    p=Path('pkg/preview/frame.blood');s=p.read_text()
    for old,new in [('Surface<Msg>','Surface<u64>'),('Surface.open<Msg>','Surface.open<u64>'),('model: Model {}','model: Model {offer:100.0}')]:
        if s.count(old)!=1:raise SystemExit(f'unexpected shared View binding {old}')
        s=s.replace(old,new)
    p.write_text(s)
    p=Path('pkg/preview/view.blood');s=p.read_text()
    if s.count('namespace autofit_preferred27')!=1:raise SystemExit('unexpected fit fixture namespace')
    p.write_text(s.replace('namespace autofit_preferred27','namespace preview'))
PY
        shasum -a 256 workspace.blood pkg/preview/*.blood >"$dest/binder.sha256"
        "$blood" --db "$out/wasm-db" load .
        "$blood" --db "$out/wasm-db" build preview --cdylib --target wasm32-unknown-unknown --emit-ir -o ir
        grep -Fxq 'target: wasm32-unknown-unknown' ir/MANIFEST.txt
        shasum -a 256 ir/*.ll >"$dest/ir.sha256"
        for file in ir/*.ll; do "$clang" --target=wasm32-unknown-unknown -x ir -emit-llvm -c -O0 "$file" -o "bc/$(basename "$file" .ll).bc"; done
        shasum -a 256 -c "$dest/ir.sha256" >"$dest/ir-check.txt"
        printf '%s\n' blood_web_font_metrics_v1 blood_web_measure_text_v1 >imports.txt
        "$ld" --gc-sections --stack-first -z stack-size=1048576 --no-entry --export-if-defined=__wasm_call_ctors \
            --export-memory --lto-O3 -O3 --strip-all --allow-undefined-file=imports.txt bc/*.bc -o "$dest/ordinary/surface.wasm"
    ) 2>&1 | tee "$dest/build.log"
    node - "$dest/ordinary/surface.wasm" "$name" <<'JS' | tee "$dest/exports.txt"
const fs=require('node:fs'),assert=require('node:assert/strict')
const m=new WebAssembly.Module(fs.readFileSync(process.argv[2])),kind=process.argv[3]
assert.deepEqual(WebAssembly.Module.imports(m).map(i=>[i.module,i.kind,i.name]).sort(),[
 ['env','function','blood_web_font_metrics_v1'],['env','function','blood_web_measure_text_v1']])
const required=['read_surface_initialize']
if(kind==='modal'||kind==='hidden'||kind==='composed'||kind==='ime-press'||kind==='ellipsis')required.push('read_surface_semantic_owners','read_surface_field_owners','read_surface_group_owners')
if(kind!=='modal'&&kind!=='hidden'&&kind!=='composed'&&kind!=='ime-press')required.push('read_surface_state')
for(const name of required)assert(WebAssembly.Module.exports(m).some(e=>e.name===name&&e.kind==='function'),name)
console.log('Verified exact measured imports and fixture exports',required)
JS
    local wasm_sha
    wasm_sha=$(shasum -a 256 "$dest/ordinary/surface.wasm" | awk '{print $1}')
    if grep -Fq "$wasm_sha  " "$evidence/wasms.sha256"; then echo 'stale or duplicate fixture Wasm' >&2; exit 1; fi
    echo "$wasm_sha  $name" >>"$evidence/wasms.sha256"
    cp "$dest/ordinary/surface.wasm" "$dest/$font_kind/"
    if [[ -f "$dest/ordinary/index.html" ]]; then cp "$dest/ordinary/index.html" "$dest/$font_kind/"; fi
    for kind in ordinary font; do
        local lane=$kind
        [[ $kind != font ]] || lane=$font_kind
        cp "$out/$kind-build/pkg/ui/web/js/"{abi,editor,host,render,trap,window}.js "$dest/$lane/"
        cp "$out/$kind-build/pkg/ui/linux/shaders.wgsl.inc" "$dest/$lane/ui.wgsl"
    done
    cmp "$dest/ordinary/surface.wasm" "$dest/$font_kind/surface.wasm"
    if [[ $name == lifecycle ]]; then
        cp "$fonts/"{InterVariable.ttf,IBMPlexMono-Regular.ttf} "$dest/$font_kind/"
    else
        cp "$fonts/Figtree.ttf" "$dest/$font_kind/"
    fi
    for lane in ordinary "$font_kind"; do
        (cd "$dest/$lane" && shasum -a 256 *) >"$dest/$lane.sha256"
    done
    case "$name" in
        modal)
            for lane in ordinary font; do
                local flag=""
                [[ $lane != font ]] || flag=--font
                node "$repo/fixtures/modal-authority-web27/browser.cjs" "$dest/$lane" "$flag" | tee "$dest/$lane.normal.log"
                [[ $(grep -c '^PASS ACTUAL MODAL' "$dest/$lane.normal.log") == 6 ]]
                node "$repo/fixtures/modal-authority-web27/browser.cjs" "$dest/$lane" "$flag" --gap | tee "$dest/$lane.gap.log"
                [[ $(grep -c '^PASS GAP' "$dest/$lane.gap.log") == 6 ]]
            done
            ;;
        hidden)
            node "$repo/fixtures/web-hidden-action-reveal27/browser.cjs" "$dest" --include-nested --presentation-gap | tee "$dest/browser.log"
            [[ $(grep -c '^PASS ' "$dest/browser.log") == 28 ]]
            [[ $(grep -c '^PASS NESTED' "$dest/browser.log") == 12 ]]
            ;;
        composed)
            node "$repo/fixtures/web-hidden-action-reveal27/browser.cjs" "$dest" --composed-only 2>&1 | tee "$dest/browser.log"
            [[ $(grep -c '^PASS COMPOSED' "$dest/browser.log") == 12 ]]
            node "$repo/fixtures/web-hidden-action-reveal27/browser.cjs" "$dest" --include-nested --presentation-gap | tee "$dest/regressions.log"
            [[ $(grep -c '^PASS ' "$dest/regressions.log") == 28 ]]
            ;;
        ime-press)
            node "$repo/fixtures/web-ime-press27/browser.cjs" "$dest" --revalidate | tee "$dest/browser.log"
            [[ $(grep -c '^PASS ' "$dest/browser.log") == 40 ]]
            ;;
        lifecycle)
            node "$repo/fixtures/web-lifecycle27/browser.cjs" "$dest" --ordinary-unsupported | tee "$dest/unsupported.log"
            [[ $(grep -c 'unsupported-face PASS$' "$dest/unsupported.log") == 2 ]]
            node "$repo/fixtures/web-lifecycle27/browser.cjs" "$dest" --later-only | tee "$dest/browser.log"
            [[ $(grep -c 'later PASS$' "$dest/browser.log") == 4 ]]
            ;;
        ellipsis)
            node "$repo/fixtures/text-ellipsis27/browser.cjs" "$dest" | tee "$dest/browser.log"
            [[ $(grep -c '^PASS ' "$dest/browser.log") == 4 ]]
            ;;
        preferred)
            for lane in ordinary font; do
                local flag=""
                [[ $lane != font ]] || flag=--font
                node "$repo/fixtures/web-preferred-fit27/browser.cjs" "$dest/$lane" "$flag" | tee "$dest/$lane.browser.log"
                [[ $(grep -c '^PASS FIT EXPLICIT' "$dest/$lane.browser.log") == 8 ]]
                [[ $(grep -c '^PASS FIT MEASURED' "$dest/$lane.browser.log") == 2 ]]
                [[ $(grep -c '^PASS FIT HARD CONTROL' "$dest/$lane.browser.log") == 2 ]]
            done
            ;;
    esac
    echo "$name: PASS" | tee "$dest/result.txt"
}

if [[ $which_case == ellipsis ]]; then
    build_case ellipsis
else
    for name in modal hidden lifecycle preferred composed ime-press; do
        if [[ ($which_case == all && $name != composed && $name != ime-press) || ",$which_case," == *",$name,"* ]]; then build_case "$name"; fi
    done
fi
echo "Web authority evidence: $evidence"
