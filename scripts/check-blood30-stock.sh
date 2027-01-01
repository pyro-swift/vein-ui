#!/bin/bash
# Isolated Candidate smoke test. No patch, installation or promotion.
set -euo pipefail
[[ $# == 1 ]] || { echo "usage: $0 <directory with source/ and official archive>" >&2; exit 2; }
repo=$(cd "$(dirname "$0")/.." && pwd -P)
pin=$(cd "$1" && pwd -P)
cd "$repo"
case "$(uname -sm)" in
    'Darwin arm64') platform=macos-arm64 ;;
    'Linux x86_64') platform=linux-x86_64 ;;
    *) exit 2 ;;
esac
lock=scripts/blood30.lock.json
asset=blood-0.0.30-$platform.tar.gz
rev=$(python3 - "$lock" "$asset" "$pin" <<'PY'
import hashlib, json, sys
from pathlib import Path
manifest, asset, pin = sys.argv[1:]
lock = json.loads(Path(manifest).read_text())
for path, digest in [(Path(pin)/asset, lock["assets_sha256"][asset]),
                     (Path("fixtures/layout321/Cargo.lock"), lock["comparators"]["taffy"]["cargo_lock_sha256"])]:
    if hashlib.sha256(path.read_bytes()).hexdigest() != digest:
        sys.exit(f"SHA-256 mismatch: {path}")
print(lock["commit"])
PY
)
export GIT_NO_REPLACE_OBJECTS=1
[[ $(git -C "$pin/source" rev-parse HEAD) == "$rev" ]] || { echo "Unexpected Candidate source" >&2; exit 2; }
git -C "$pin/source" show "$rev:workspace.blood" | shasum -a 256 |
    grep -F "$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["workspace_sha256"])' "$lock")"
out=$(mktemp -d "${TMPDIR:-/tmp}/vein-stock30.XXXXXX")
source "$repo/scripts/blood-build-root.sh"
echo "Evidence directory: $out"
bin="$vein_build_root/bin"
ws="$vein_build_root/ws"
mkdir -p "$bin" "$ws/sample"
tar -xzf "$pin/$asset" -C "$bin" blood std-store
export BLOOD_STD_STORE="$bin/std-store" BLOOD_NO_VERDICT_CACHE=1
export XDG_CACHE_HOME="$vein_build_root/cache" BLOOD_OBJ_CACHE="$vein_build_root/obj" BLOOD_PKG_CACHE="$vein_build_root/packages"
export GIT_CEILING_DIRECTORIES="$vein_build_root"
{
    echo "Candidate $asset"
    git -C "$pin/source" rev-parse "$rev" "$rev:pkg/ui"
    uname -sm
    "$bin/blood" --version
    (cd "$pin" && shasum -a 256 "$asset")
    (cd "$bin" && shasum -a 256 blood std-store/sysroot.k2)
    shasum -a 256 "$lock" scripts/check-blood30-stock.sh fixtures/layout321/{Cargo.lock,blood.py,layout321_tests.blood,package.blood}
} | tee "$out/pin.txt"
git -C "$pin/source" archive "$rev" pkg/{ui,abi,color,gpu,motion,verify} \
    ':!pkg/ui/kit' ':!pkg/ui/examples' ':!**/*_tests.blood' | tar -xf - -C "$ws"
cp fixtures/layout321/{layout321_tests,package}.blood "$ws/sample/"
cd "$ws"
echo 'Workspace { members: ["pkg/ui","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/ui/tokens","pkg/abi","pkg/color","pkg/motion","pkg/gpu","pkg/verify","sample"] }' >workspace.blood
run_case() {
    "$bin/blood" --db "$vein_build_root/$1" test --show-output sample/layout321_tests.blood 2>&1 |
        python3 "$repo/fixtures/layout321/blood.py" >"$out/$1.jsonl" 2>"$out/$1.log" || return $?
    grep -Fx 'ok listed=0 picked=1 executed=1 passed=1 failed=0 skipped=0 refused=0' "$out/$1.log" || return 1
}
reference="$repo/evidence/layout321/blood.jsonl"
if run_case stock; then
    cmp "$out/stock.jsonl" "$reference"
    echo "CANDIDATE_LAYOUT_OK"
    exit 0
fi
cat "$out/stock.log" >&2
grep -Fq 'no method `.flex`' "$out/stock.log" || exit 1
# Keep the original refusal and exit nonzero even if independent cases pass.
python3 - "$reference" "$out" <<'PY'
import json, sys
from pathlib import Path
fixture = Path("sample/layout321_tests.blood")
s = fixture.read_text()
for old, new in [('        if s.kind == 2u64 { v.flex(1.0, 1.0) }', ''),
                 ('[0u64, 1u64, 2u64, 3u64, 4u64]', '[0u64, 1u64, 3u64, 4u64]')]:
    if s.count(old) != 1:
        sys.exit("Unexpected layout fixture")
    s = s.replace(old, new)
fixture.write_text(s)
rows = [line for line in Path(sys.argv[1]).read_text().splitlines() if json.loads(line)[0] != "flex"]
if len(rows) != 16:
    sys.exit("Unexpected layout reference")
(Path(sys.argv[2])/"reference.jsonl").write_text("\n".join(rows)+"\n")
PY
run_case nonflex
cmp "$out/nonflex.jsonl" "$out/reference.jsonl"
echo "16 non-Flex observations matched. Full Candidate layout refused." >&2
exit 2
