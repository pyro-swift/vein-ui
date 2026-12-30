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
corrupt_postimage() {
    python3 - "$tmp/patches/blood-v0.0.27-profiles.json" "$1" <<'PYTHON'
import json, sys
from pathlib import Path
path = Path(sys.argv[1])
lock = json.loads(path.read_text())
lock["profiles"][sys.argv[2]]["sha256"] = "0" * 64
path.write_text(json.dumps(lock))
PYTHON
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
corrupt_postimage portable
refuse portable
grep -Fq 'portable postimage mismatch' "$tmp/refused"
diff -qr "$stock/pkg/ui" pkg/ui
stage="$repo/scripts/stage-blood27.py"
python3 "$stage" . portable
refuse portable
grep -Fq 'stock UI mismatch' "$tmp/refused"
refuse mac-outline --from mac-active
grep -Fq 'mac-active UI mismatch' "$tmp/refused"
cp -R "$tmp/ws" "$tmp/portable"
python3 "$stage" . mac-outline --from portable

# Replay the original combined candidate independently of the manifest's new chains.
source "$repo/scripts/mac-field-patches27.sh"
for base in mac mac-outline; do
    cp -R "$tmp/portable" "$tmp/$base"
    python3 "$stage" "$tmp/$base" "$base" --from portable
    cp -R "$tmp/$base" "$tmp/$base-candidate"
    (
        cd "$tmp/$base-candidate"
        for patch in "${candidate[@]}"; do git apply "$patch"; done
    )
    for start in stock portable "$base"; do
        ws="$tmp/$base-field-from-$start"
        mkdir -p "$ws/pkg"
        input="$tmp/$start"
        if [[ $start == stock ]]; then input="$stock"; fi
        cp -R "$input/pkg/ui" "$ws/pkg/"
        python3 "$stage" "$ws" "$base-field" --from "$start"
        diff -qr "$tmp/$base-candidate/pkg/ui" "$ws/pkg/ui"
    done
    (
        cd "$tmp/$base-field-from-$base"
        refuse "$base-field" --from "$base"
        grep -Fq "$base UI mismatch" "$tmp/refused"
        refuse "$base-field" --from "$base-field"
        grep -Fq 'already staged' "$tmp/refused"
        diff -qr "$tmp/$base-candidate/pkg/ui" pkg/ui
    )
done

# The outline base cannot take the plain extension. Failures leave the whole UI intact.
refuse mac-field --from mac-outline
grep -Fq 'cannot stage mac-field from mac-outline' "$tmp/refused"
printf '\n' >>pkg/ui/step.blood
refuse mac-outline-field --from mac-outline
grep -Fq 'mac-outline UI mismatch' "$tmp/refused"
cp "$tmp/mac-outline/pkg/ui/step.blood" pkg/ui/
(
    stage="$tmp/scripts/stage-blood27.py"
    cp "$repo/patches/blood-v0.0.27-profiles.json" "${candidate[@]}" "$tmp/patches/"
    last=blood-v0.0.27-mac-field-unmark-bind.patch
    echo >>"$tmp/patches/$last"
    refuse mac-outline-field --from mac-outline
    grep -Fq 'mac-field-unmark-bind patch mismatch' "$tmp/refused"
    diff -qr "$tmp/mac-outline/pkg/ui" pkg/ui
    cp "$repo/patches/$last" "$tmp/patches/"
    corrupt_postimage mac-outline-field
    refuse mac-outline-field --from mac-outline
    grep -Fq 'mac-outline-field postimage mismatch' "$tmp/refused"
    diff -qr "$tmp/mac-outline/pkg/ui" pkg/ui
)
echo 'PASS both Mac field profiles match the four-layer candidate from stock, portable and their own base'
mkdir "$tmp/checkout"
git -C "$tmp/checkout" init -q
mv "$tmp/ws" "$tmp/checkout/nested"
cd "$tmp/checkout/nested"
GIT_DIR="$tmp/missing" GIT_CEILING_DIRECTORIES="$tmp/checkout" refuse mac-kit --from mac-outline
grep -Fq 'Git checkout' "$tmp/refused"
echo 'PASS exact stage, changed source/patch/postimage, repeated stage, wrong profile and nested checkout refusal'
