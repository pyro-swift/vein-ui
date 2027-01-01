#!/bin/bash
# One owned native window and the same registered-font view in browser Wasm.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 ]] || { echo "usage: $0 <Blood-v0.0.26-pin>" >&2; exit 2; }
[[ $(uname -s) == Darwin && $(uname -m) == arm64 ]] || { echo 'Native witness requires arm64 macOS' >&2; exit 2; }
fixture="$repo/fixtures/font-roles26"
(cd "$fixture/fonts"; shasum -a 256 -c SHA256SUMS)
source "$repo/scripts/prepare-blood26-portable.sh"
native="$out/native"; web="$out/web"; mkdir "$native" "$web"
cp -R "$out/ws" "$native/ws"; cp -R "$out/ws" "$web/ws"
# Keep Mac and Web compatibility stages independent.
"$repo/scripts/stage-blood26-mac-host.sh" "$native/ws"
"$repo/scripts/stage-blood26-mac-variable-font.sh" "$native/ws"
for profile in web-triangles web-measured-text web-triangle-aa web-font-set; do
    "$repo/scripts/stage-blood26-$profile.sh" "$web/ws"
done
for ws in "$native/ws" "$web/ws"; do
    git -C "$pin/source" archive "$source" std | tar -xf - -C "$ws"
    mkdir "$ws/pkg/preview"
    cp "$fixture/view.blood" "$ws/pkg/preview/view.blood"
done
cat > "$native/ws/pkg/preview/package.blood" <<'MANIFEST'
Package {name:"preview",version:"0.1.0",entry:"preview.main",caps:[.Stdio,.Env],deps:[Dep{name:"ui",allow_ffi:true},Dep{name:"ui.tokens"}]}
MANIFEST
cp "$fixture/native.blood" "$native/ws/pkg/preview/"
cat > "$native/ws/workspace.blood" <<'MANIFEST'
Workspace {members:["std","pkg/verify","pkg/abi","pkg/color","pkg/gpu","pkg/motion","pkg/ui","pkg/ui/tokens","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/preview"]}
MANIFEST
(
    cd "$native/ws"
    BLOOD_STD_STORE=0 "$blood" --db "$vein_build_root/native-db" load .
    BLOOD_STD_STORE=0 "$blood" --db "$vein_build_root/native-db" build preview.main -o "$native/window"
)
for combined in '1 1' '2 1.25'; do
    read -r backing logical <<< "$combined"
    "$native/window" "$fixture/fonts/InterVariable.ttf" "$fixture/fonts/IBMPlexMono-Regular.ttf" "$backing" "$logical" "$native/font-$backing-$logical.png"
done | tee "$native/window.txt"
p="$native/ws/pkg/ui/mac"
xcrun clang -std=c23 -Wall -Wextra -Werror -fobjc-arc -DUI_METAL_TEST -I"$p" \
    "$fixture/ink-native.m" "$p/metal_mac.m" "$p/shell_mac.m" "$p/a11y_mac.m" \
    -framework Cocoa -framework Metal -framework QuartzCore -framework CoreText \
    -framework ImageIO -framework UniformTypeIdentifiers -framework Carbon \
    -framework CoreVideo -framework IOSurface -o "$native/ink"
"$native/ink" "$fixture/fonts/InterVariable.ttf" | tee "$native/ink.txt"
git -C "$pin/source" archive "$source" tools/ui-preview | tar -xf - -C "$web/ws"
cp "$web/ws/tools/ui-preview/"{frame,package}.blood "$web/ws/pkg/preview/"
python3 - "$web/ws/pkg/preview" <<'PY'
from pathlib import Path
import sys
p=Path(sys.argv[1])
for name, old, new in [
    ("package.blood",'Dep { name: "ui.web", source: .Path { path: "../ui/web" } }','Dep { name: "ui.web", source: .Path { path: "../ui/web" }, allow_ffi: true }'),
    ("frame.blood",'let h = s.surface.step_with(mut s.model, now_ns, kind, mods, a, b, draw, on)','let h = provide { ui.web.BrowserTextHost, ui.web.BrowserTextProbe } { s.surface.step_measured_with(mut s.model, now_ns, kind, mods, a, b, draw, on) }'),
]:
    source=(p/name).read_text()
    if source.count(old)!=1: raise SystemExit("Unexpected pinned preview source")
    (p/name).write_text(source.replace(old,new))
PY
cat > "$web/ws/workspace.blood" <<'MANIFEST'
Workspace {members:["std","pkg/verify","pkg/abi","pkg/color","pkg/gpu","pkg/motion","pkg/ui","pkg/ui/tokens","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/ui/web","pkg/preview"]}
MANIFEST
(
    cd "$web/ws"
    BLOOD_STD_STORE=0 "$blood" --db "$vein_build_root/web-db" load .
    BLOOD_STD_STORE=0 "$blood" --db "$vein_build_root/web-db" build preview --cdylib --target wasm32-unknown-unknown --emit-ir -o "$web/ir"
    node pkg/ui/web/js/abi_check.js
    node pkg/ui/web/js/window_render_test.js
    node "$fixture/extent-test.mjs" "$web/ws"
)
clang=${WASM_CLANG:-$(command -v clang)}
ld=${WASM_LD:-$(command -v wasm-ld || true)}
if [[ -z "$ld" ]]; then ld="$(rustc --print sysroot)/lib/rustlib/aarch64-apple-darwin/bin/gcc-ld/wasm-ld"; fi
[[ -x "$clang" && -x "$ld" ]]
mkdir "$web/bc" "$web/site"
export clang web
find "$web/ir" -name '*.ll' -print0 | xargs -0 -P4 -I{} sh -c 'f="$1"; "$clang" --target=wasm32-unknown-unknown -x ir -emit-llvm -c -O0 "$f" -o "$web/bc/$(basename "$f" .ll).bc"' sh '{}'
printf '%s\n' blood_web_font_metrics_v1 blood_web_measure_text_v1 > "$web/imports.txt"
"$ld" --gc-sections --stack-first -z stack-size=1048576 --no-entry --export-if-defined=__wasm_call_ctors --export-memory --lto-O3 -O3 --strip-all --allow-undefined-file="$web/imports.txt" "$web/bc/"*.bc -o "$web/site/surface.wasm"
node - "$web/site/surface.wasm" <<'JS'
const fs = require('node:fs'), assert = require('node:assert/strict')
const imports=WebAssembly.Module.imports(new WebAssembly.Module(fs.readFileSync(process.argv[2])))
assert.deepEqual(imports.map(x=>[x.module,x.kind,x.name]).sort(),[['env','function','blood_web_font_metrics_v1'],['env','function','blood_web_measure_text_v1']])
JS
cp "$web/ws/pkg/ui/web/js/"{abi,editor,trap,host,window,render}.js "$web/site/"
cp "$web/ws/pkg/ui/linux/shaders.wgsl.inc" "$web/site/ui.wgsl"
cp "$fixture/index.html" "$fixture/fonts/"{*.ttf,*LICENSE.txt,SHA256SUMS} "$web/site/"
node "$fixture/browser.cjs" "$web/site" "$web/captures" | tee "$web/browser.txt"
(cd "$repo"; git rev-parse HEAD HEAD^{tree}) > "$out/git.txt"
(cd "$web/site"; shasum -a 256 *) > "$web/assets.sha256"
echo "Font witness: $out"
