#!/usr/bin/env bash
# Scoped dialog-name and trigger capability witness; not a modal-policy replay.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ ( $# == 2 || ( $# == 3 && $3 == --typed ) || ( $# == 4 && $3 == --typed && $4 == --web-only ) ) && $(uname -sm) == 'Darwin arm64' ]] || { echo "usage: $0 <Blood-0.0.27-pin> <new evidence directory> [--typed [--web-only]] (arm64 Mac)" >&2; exit 2; }
evidence="$(cd "$(dirname "$2")" && pwd -P)/$(basename "$2")"
mkdir "$evidence"
scratch_parent=$(cd "${TMPDIR:-/tmp}" && pwd -P)
scratch=$(mktemp -d "$scratch_parent/vein-dialog-policy.XXXXXX")
trap 'rm -rf "$scratch"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
export TMPDIR="$scratch" PYTHONDONTWRITEBYTECODE=1
source "$repo/scripts/prepare-blood27.sh" "$1"
cp "$out/pin.txt" "$out/pristine.log" "$evidence/"
fixture="$repo/fixtures/dialog-trigger27"
native=mac-field-focus-roles-input-anchor-flow-action-reveal-groups-modal-authority
ordinary=web-common-roles-groups-anchor-flow-action-reveal-hidden-action-reveal-modal-authority-preferred-fit
font=web-font-common-roles-groups-anchor-flow-action-reveal-hidden-action-reveal-modal-authority-preferred-fit
browser_flags=()
if [[ ${3:-} == --typed ]]; then
    native=mac-field-focus-roles-input-anchor-flow-action-reveal-groups-hidden-action-reveal-preferred-fit-declared-text-ellipsis-direct-outside-composed-action-reveal-dialog-trigger
    ordinary=web-common-roles-groups-anchor-flow-action-reveal-hidden-action-reveal-modal-authority-preferred-fit-declared-text-ellipsis-ordinary-groups-direct-outside-composed-action-reveal-dialog-trigger
    font=web-font-common-roles-groups-anchor-flow-action-reveal-hidden-action-reveal-modal-authority-preferred-fit-declared-text-ellipsis-ordinary-groups-direct-outside-composed-action-reveal-dialog-trigger
    browser_flags=(--require-name --require-trigger --typed)
fi

native_rc=0
if [[ ${4:-} == --web-only ]]; then
    echo "Native typed replay not requested; use the independent paired native runner." >"$evidence/native.skipped"
else
    blood27_workspace "$out/native" "$native" | tee "$evidence/native.stage.txt"
    set +e
    (
        set -e
        cd "$out/native"
        mkdir pkg/preview
        cp "$fixture/"{model,native_tests}.blood pkg/preview/
        if [[ ${3:-} == --typed ]]; then
            cp "$fixture/typed_trigger.blood" pkg/preview/
            python3 -B "$fixture/prepare_typed.py" pkg/preview --nonmodal
        fi
        echo 'Package {name:"preview",deps:[Dep{name:"ui",allow_ffi:true},Dep{name:"ui.authority"}]}' >pkg/preview/package.blood
        member_list=$(echo "$members" | sed 's|,"pkg/ui/app"||')
        echo "Workspace { members:[$member_list,\"pkg/preview\"] }" >workspace.blood
        "$blood" --db "$out/native-db" test pkg/preview/native_tests.blood --engine native --show-output --timeout 45
    ) 2>&1 | tee "$evidence/native.log"
    native_rc=$?
    set -e
    if [[ $native_rc == 0 ]]; then grep -Fq 'executed=2 passed=2 failed=0 skipped=0 refused=0' "$evidence/native.log"; else echo "Native fixture result $native_rc; independent Web witness continues"; fi
fi
blood27_workspace "$out/web" "$ordinary" | tee "$evidence/ordinary.stage.txt"
blood27_workspace "$out/font" "$font" | tee "$evidence/font.stage.txt"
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
    if [[ ${3:-} == --typed ]]; then
        cp "$fixture/typed_trigger.blood" pkg/preview/
        python3 -B "$fixture/prepare_typed.py" pkg/preview
    fi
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
    shasum -a 256 workspace.blood pkg/preview/*.blood >"$evidence/binder.sha256"
    export BLOOD_STD_STORE=0
    "$blood" --db db load .
    "$blood" --db db build preview --cdylib --target wasm32-unknown-unknown --emit-ir -o ir
    grep -Fxq 'target: wasm32-unknown-unknown' ir/MANIFEST.txt
    shasum -a 256 ir/*.ll >ir.sha256
    for file in ir/*.ll; do
        "$clang" --target=wasm32-unknown-unknown -x ir -emit-llvm -c -O0 "$file" -o "bc/$(basename "$file" .ll).bc"
    done
    shasum -a 256 -c ir.sha256 >"$evidence/ir-check.log"
    cp ir.sha256 "$evidence/"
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
for site in "$out/site" "$out/font-site"; do (cd "$site" && shasum -a 256 *) >"$evidence/$(basename "$site").sha256"; done
cp -R "$out/site" "$out/font-site" "$evidence/"
node "$fixture/browser.cjs" "$evidence/site" ${browser_flags[@]+"${browser_flags[@]}"} | tee "$evidence/ordinary.log"
node "$fixture/browser.cjs" "$evidence/font-site" --font ${browser_flags[@]+"${browser_flags[@]}"} | tee "$evidence/font.log"
for lane in ordinary font; do
    [[ $(grep -c '^PASS actual controls' "$evidence/$lane.log") == 6 ]]
done

if [[ ${3:-} == --typed ]]; then
    # Exact predecessor JS only, no second Wasm compilation.
    mkdir "$evidence/previous-host"
    blood27_workspace "$out/previous-web" "${ordinary%-dialog-trigger}" | tee "$evidence/previous-web.stage.txt"
    blood27_workspace "$out/previous-font" "${font%-dialog-trigger}" | tee "$evidence/previous-font.stage.txt"
    cp "$out/previous-web/pkg/ui/web/js/host.js" "$evidence/previous-host/web.js"
    cp "$out/previous-font/pkg/ui/web/js/host.js" "$evidence/previous-host/font.js"
    (cd "$evidence/previous-host" && shasum -a 256 web.js font.js) >"$evidence/previous-host.sha256"
    node "$fixture/compat.cjs" "$evidence" | tee "$evidence/compat.log"
fi

exit "$native_rc"
