#!/usr/bin/env bash
# The two exact opt-in hosts share one measured Wasm build.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 2 ]] || { echo "usage: $0 <Blood-0.0.27-pin> <new evidence directory>" >&2; exit 2; }
evidence="$(cd "$(dirname "$2")" && pwd -P)/$(basename "$2")"
mkdir "$evidence" "$evidence/ordinary" "$evidence/font"
scratch=$(mktemp -d "${TMPDIR:-/tmp}/vein-direct-outside-web.XXXXXX")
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
for lane in ordinary font; do
    prefix=web; [[ $lane != font ]] || prefix=web-font
    profile="$prefix-common-roles-groups-anchor-flow-action-reveal-hidden-action-reveal-modal-authority-preferred-fit-declared-text-ellipsis-ordinary-groups-direct-outside"
    blood27_workspace "$out/$lane" "$profile" | tee "$evidence/$lane.stage.txt"
    cp "$out/$lane/pkg/ui/web/js/"{abi,editor,host,render,trap,window}.js "$evidence/$lane/"
    cp "$out/$lane/pkg/ui/linux/shaders.wgsl.inc" "$evidence/$lane/ui.wgsl"
    cp "$repo/fixtures/direct-outside-web27/index.html" "$evidence/$lane/"
done
python3 -B - "$out/ordinary/pkg" "$out/font/pkg" <<'PY'
from pathlib import Path
import sys,hashlib
def snapshot(p):return {x.relative_to(p).as_posix():hashlib.sha256(x.read_bytes()).hexdigest() for x in p.rglob('*') if x.is_file()}
a,b=map(lambda v:snapshot(Path(v)),sys.argv[1:]);diff={k for k in a.keys()|b.keys() if a.get(k)!=b.get(k)}
assert diff=={'ui/web/js/'+n for n in ('host.js','render.js','window.js')},diff
print('Identical Wasm compiler inputs; two exact host variants')
PY
build="$out/ordinary"
cd "$build"
git --no-replace-objects -C "$pin/source" archive "$source" std tools/ui-preview | tar -xf -
mkdir pkg/preview bc
cp tools/ui-preview/{frame,package}.blood pkg/preview/
sed '1s/namespace ordinary_overlay_probe/namespace preview/' "$repo/fixtures/direct-outside27/model.blood" >pkg/preview/model.blood
cp "$repo/fixtures/direct-outside-web27/web-export.blood" pkg/preview/view.blood
printf 'Workspace {members:[%s,"std","pkg/ui/web","pkg/preview"]}\n' "$members" >workspace.blood
python3 -B - <<'PY'
from pathlib import Path
for filename,old,new in [('package','path: "../ui/web" } }','path: "../ui/web" }, allow_ffi: true }'),('frame','s.surface.step_with(mut s.model, now_ns, kind, mods, a, b, draw, on)','provide { ui.web.BrowserTextHost, ui.web.BrowserTextProbe } { s.surface.step_measured_with(mut s.model, now_ns, kind, mods, a, b, draw, on) }')]:
 p=Path(f'pkg/preview/{filename}.blood');s=p.read_text();assert s.count(old)==1; p.write_text(s.replace(old,new))
PY
shasum -a 256 workspace.blood pkg/preview/*.blood >"$evidence/binder.sha256"
export BLOOD_STD_STORE=0
("$blood" --db "$out/wasm-db" load .; "$blood" --db "$out/wasm-db" build preview --cdylib --target wasm32-unknown-unknown --emit-ir -o ir; grep -Fxq 'target: wasm32-unknown-unknown' ir/MANIFEST.txt; for f in ir/*.ll; do "$clang" --target=wasm32-unknown-unknown -x ir -emit-llvm -c -O0 "$f" -o "bc/$(basename "$f" .ll).bc"; done; printf '%s\n' blood_web_font_metrics_v1 blood_web_measure_text_v1 >imports.txt; "$ld" --gc-sections --stack-first -z stack-size=1048576 --no-entry --export-if-defined=__wasm_call_ctors --export-memory --lto-O3 -O3 --strip-all --allow-undefined-file=imports.txt bc/*.bc -o "$evidence/ordinary/surface.wasm") 2>&1 | tee "$evidence/build.log"
cp "$evidence/ordinary/surface.wasm" "$evidence/font/"
(cd "$repo/fixtures/font-roles26/fonts" && shasum -a 256 -c SHA256SUMS)
cp "$repo/fixtures/font-roles26/fonts/Figtree.ttf" "$evidence/font/"
for lane in ordinary font; do
    (cd "$evidence/$lane" && shasum -a 256 *) >"$evidence/$lane.sha256"
    if [[ $lane == font ]]; then
        node "$repo/fixtures/direct-outside-web27/browser.cjs" "$evidence/$lane" --font | tee "$evidence/$lane.log"
    else
        node "$repo/fixtures/direct-outside-web27/browser.cjs" "$evidence/$lane" | tee "$evidence/$lane.log"
    fi
done
