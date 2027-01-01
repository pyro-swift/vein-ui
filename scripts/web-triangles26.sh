#!/bin/bash
# Reproduce the optional .26 render-host patch using one unchanged Blood fixture.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 || ( $# == 2 && $2 == --view-paint ) ]] || { echo "usage: $0 <Blood-v0.0.26-directory> [--view-paint]" >&2; exit 2; }
fixture=web-triangle26
if [[ ${2:-} == --view-paint ]]; then fixture=blood26-view-paint; fi
[[ $(uname -s) == Darwin && $(uname -m) == arm64 ]] || { echo 'Browser proof currently qualifies arm64 Mac only' >&2; exit 2; }
# The common stage creates its archive below TMPDIR. Reject an enclosing
# checkout first, even if Git's inherited discovery environment is misleading.
unset GIT_CEILING_DIRECTORIES GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR GIT_INDEX_FILE
export GIT_DISCOVERY_ACROSS_FILESYSTEM=1
if git -C "${TMPDIR:-/tmp}" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo 'TMPDIR must be outside Git worktrees' >&2; exit 2
fi
source "$repo/scripts/prepare-blood26-portable.sh"
clang=${WASM_CLANG:-$(command -v clang)}
ld=${WASM_LD:-$(command -v wasm-ld || true)}
if [[ -z "$ld" ]] && command -v rustc >/dev/null; then
    ld="$(rustc --print sysroot)/lib/rustlib/aarch64-apple-darwin/bin/gcc-ld/wasm-ld"
fi
[[ -x "$clang" && -x "$ld" ]] || { echo 'Clang and wasm-ld required' >&2; exit 2; }
echo "clang_sha256=$(shasum -a 256 "$clang" | cut -d ' ' -f1) linker_sha256=$(shasum -a 256 "$ld" | cut -d ' ' -f1)" >>"$out/pin.txt"
git -C "$pin/source" archive "$source" std tools/ui-preview | tar -xf - -C "$out/ws"
mkdir "$out/ws/pkg/preview"
cp "$out/ws/tools/ui-preview/"{frame,package}.blood "$out/ws/pkg/preview/"
cp "$repo/fixtures/$fixture/view.blood" "$out/ws/pkg/preview/view.blood"
cat >"$out/ws/workspace.blood" <<'EOF'
Workspace { members: ["std", "pkg/verify", "pkg/abi", "pkg/color", "pkg/gpu", "pkg/motion", "pkg/ui", "pkg/ui/tokens", "pkg/ui/authority", "pkg/ui/doc", "pkg/ui/handoff", "pkg/ui/render_plan", "pkg/ui/web", "pkg/preview"] }
EOF
(
    cd "$out/ws"
    export BLOOD_STD_STORE=0
    "$blood" --db "$vein_build_root/db" load .
    "$blood" --db "$vein_build_root/db" build preview --cdylib --target wasm32-unknown-unknown --emit-ir -o "$out/ir"
)
cp "$repo/fixtures/$fixture/native_probe.blood" "$out/ws/pkg/preview/"
(
    cd "$out/ws"
    export BLOOD_STD_STORE=0
    "$blood" --db "$vein_build_root/native-db" load .
    "$blood" --db "$vein_build_root/native-db" test pkg/preview/native_probe.blood --show-output
) | tee "$out/native-probe.txt"
mkdir "$out/bc" "$out/stock" "$out/patched"
# Current emitter manifest uses BLAKE3. Check entries and target explicitly; record SHA256
# of exact emitted bytes and recheck after local Clang/LLD, not an invented digest comparison.
PYTHONOPTIMIZE= python3 - "$out/ir" <<'PY'
from pathlib import Path
import re, sys, hashlib
root=Path(sys.argv[1])
lines=(root/'MANIFEST.txt').read_text().splitlines()
assert 'schema: b2.seed.ir.v1' in lines and 'entry: preview' in lines and 'target: wasm32-unknown-unknown' in lines
seen=set()
for line in lines:
    words=line.split()
    if not words or not words[0].endswith('.ll'): continue
    name,size,digest=words
    assert re.fullmatch(r'[A-Za-z0-9_-]+\.ll',name) and re.fullmatch(r'[a-f0-9]{64}',digest) and name not in seen
    data=(root/name).read_bytes()
    assert len(data)==int(size) and b'target triple = "wasm32-unknown-unknown"' in data
    seen.add(name)
assert seen and seen=={p.name for p in root.glob('*.ll')}
with (root.parent/'ir-shards.sha256').open('w') as f:
    for name in sorted(seen): f.write(hashlib.sha256((root/name).read_bytes()).hexdigest()+'  '+name+'\n')
PY
for ir in "$out/ir/"*.ll; do
    name=${ir##*/}
    "$clang" --target=wasm32-unknown-unknown -x ir -emit-llvm -c -O0 "$ir" -o "$out/bc/${name%.ll}.bc"
done
(cd "$out/ir" && shasum -a 256 -c "$out/ir-shards.sha256") >"$out/ir-check.txt"
"$ld" --gc-sections --stack-first -z stack-size=1048576 --no-entry --export-if-defined=__wasm_call_ctors --export-memory --lto-O3 -O3 --strip-all "$out/bc/"*.bc -o "$out/stock/surface.wasm"
js="$out/ws/pkg/ui/web/js"
cp "$js/"{abi,trap,host,window,render,editor}.js "$out/stock/"
cp "$out/ws/pkg/ui/linux/shaders.wgsl.inc" "$out/stock/ui.wgsl"
"$repo/scripts/stage-blood26-web-triangles.sh" "$out/ws"
"$repo/scripts/stage-blood26-web-measured-text.sh" "$out/ws"
"$repo/scripts/test-stage-blood26-web-triangle-aa.sh" "$out/ws"
"$repo/scripts/stage-blood26-web-triangle-aa.sh" "$out/ws"
"$repo/scripts/test-stage-blood26-web-backing-scale.sh" "$out/ws"
"$repo/scripts/stage-blood26-web-backing-scale.sh" "$out/ws"
(
    cd "$repo"
    shasum -a 256 fixtures/"$fixture"/{view.blood,native_probe.blood,*.cjs} scripts/web-triangles26.sh \
        scripts/stage-blood26-web-triangles.sh scripts/test-stage-blood26-web-triangles.sh \
        scripts/stage-blood26-web-measured-text.sh \
        scripts/stage-blood26-web-triangle-aa.sh scripts/test-stage-blood26-web-triangle-aa.sh \
        patches/blood-v0.0.26-web-triangles.* patches/blood-v0.0.26-web-measured-text.* patches/blood-v0.0.26-web-triangle-aa.* \
        scripts/stage-blood26-web-backing-scale.sh scripts/test-stage-blood26-web-backing-scale.sh patches/blood-v0.0.26-web-backing-scale.*
) >"$out/source.sha256"
if [[ $fixture == blood26-view-paint ]]; then
    "$repo/scripts/stage-blood26-web-composition.sh" "$out/ws"
    (cd "$repo" && shasum -a 256 scripts/stage-blood26-web-composition.sh patches/blood-v0.0.26-web-composition.*) >>"$out/source.sha256"
    sed -e '/data-example/d' -e 's/data-height="134"/data-height="64"/' "$out/ws/tools/ui-preview/index.html" >"$out/stock/index.html"
    echo '<style>#surface{position:fixed;left:0;top:0;width:128px;margin:0;border-radius:0;outline:0;background:black}</style>' >>"$out/stock/index.html"
else
    sed -e '/data-example/d' -e 's/data-height="134"/data-height="240"/' "$out/ws/tools/ui-preview/index.html" >"$out/stock/index.html"
fi
cp "$out/stock/"* "$out/patched/"
(cd "$out/ws" && node pkg/ui/web/js/abi_check.js && node pkg/ui/web/js/window_render_test.js) | tee "$out/host-tests.txt"
cp "$js/"{abi,host,render,window}.js "$out/patched/"
cp "$out/ws/pkg/ui/linux/shaders.wgsl.inc" "$out/patched/ui.wgsl"
(cd "$out/stock" && shasum -a 256 *) >"$out/stock.sha256"
(cd "$out/patched" && shasum -a 256 *) >"$out/patched.sha256"
echo "Engine commit: $(git -C "$repo" rev-parse HEAD)" >>"$out/pin.txt"
printf 'Stock: %s\nPatched: %s\n' "$out/stock" "$out/patched"
