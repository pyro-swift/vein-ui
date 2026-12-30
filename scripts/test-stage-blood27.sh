#!/usr/bin/env bash
# Exercise the public stage with a pristine archive, a changed file and a nested checkout.
set -euo pipefail
[[ $# == 1 ]] || { echo "usage: $0 <stock Blood 0.0.27 workspace>" >&2; exit 2; }
repo=$(cd "$(dirname "$0")/.." && pwd -P)
stock=$(cd "$1" && pwd -P)
stage="$repo/scripts/stage-blood27.py"
tmp=$(mktemp -d "${TMPDIR:-/tmp}/vein-stage27.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/ws/pkg"
cp -R "$stock/pkg/ui" "$tmp/ws/pkg/"
cd "$tmp/ws"
refuse() {
    if python3 "$stage" . "$@" >"$tmp/refused" 2>&1; then
        echo "unexpected staging success: $*" >&2
        exit 1
    fi
    cat "$tmp/refused"
}
git init -q pkg
GIT_DIR="$tmp/missing" GIT_CEILING_DIRECTORIES="$tmp/ws" refuse portable
grep -Fq 'Git checkout' "$tmp/refused"
diff -qr "$stock/pkg/ui" pkg/ui
mv pkg/.git "$tmp/pkg-git"
printf '\n' >>pkg/ui/step.blood
refuse portable
grep -Fq 'stock UI mismatch' "$tmp/refused"
cmp "$stock/pkg/ui/view.blood" pkg/ui/view.blood
cp "$stock/pkg/ui/step.blood" pkg/ui/
# Neither corrupt patch bytes nor a false postimage may publish partial changes.
mkdir "$tmp/scripts" "$tmp/patches"
cp "$stage" "$repo/scripts/blood27_stage.py" "$tmp/scripts/"
cp "$repo/patches/"blood-v0.0.26-{composite,layout-environment}.patch \
    "$repo/patches/"blood-v0.0.27-{layout-environment.rebase.patch,profiles.json} "$tmp/patches/"
stage="$tmp/scripts/stage-blood27.py"
echo >>"$tmp/patches/blood-v0.0.26-composite.patch"
refuse portable
grep -Fq 'composite patch mismatch' "$tmp/refused"
diff -qr "$stock/pkg/ui" pkg/ui
cp "$repo/patches/blood-v0.0.26-composite.patch" "$tmp/patches/"
python3 - "$tmp/patches/blood-v0.0.27-profiles.json" <<'PYTHON'
import json, sys
from pathlib import Path
path = Path(sys.argv[1])
lock = json.loads(path.read_text())
lock["profiles"]["portable"]["sha256"] = "0" * 64
path.write_text(json.dumps(lock))
PYTHON
refuse portable
grep -Fq 'portable postimage mismatch' "$tmp/refused"
diff -qr "$stock/pkg/ui" pkg/ui
stage="$repo/scripts/stage-blood27.py"
python3 "$stage" . portable
refuse portable
grep -Fq 'stock UI mismatch' "$tmp/refused"
refuse mac-outline --from mac-active
grep -Fq 'mac-active UI mismatch' "$tmp/refused"
python3 "$stage" . mac-outline --from portable
mkdir "$tmp/checkout"
git -C "$tmp/checkout" init -q
mv "$tmp/ws" "$tmp/checkout/nested"
cd "$tmp/checkout/nested"
GIT_DIR="$tmp/missing" GIT_CEILING_DIRECTORIES="$tmp/checkout" refuse mac-kit --from mac-outline
grep -Fq 'Git checkout' "$tmp/refused"
echo 'PASS exact stage, changed source/patch/postimage, repeated stage, wrong profile and nested checkout refusal'
