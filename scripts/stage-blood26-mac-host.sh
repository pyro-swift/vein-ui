#!/bin/bash
# Optional Mac ordinary Metal receipt qualification. Not a selected release profile.
# The .26 direct atlas uploads are upstream; no .25 GPU or CPU diagnostic patch is used.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 || ( $# == 2 && $2 == --accepted-frame-trace ) ]] || {
    echo "usage: $0 <portable-staged Blood 0.0.26 workspace> [--accepted-frame-trace]" >&2; exit 2;
}
cd "$1"
export GIT_CEILING_DIRECTORIES="$(dirname "$(pwd -P)")"
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo 'Refusing to patch a Git checkout; stage a disposable git archive.' >&2
    exit 2
fi
trap 'printf "%s\n" "Stage failed; discard this disposable workspace." >&2' ERR
shasum -a 256 -c "$repo/patches/blood-v0.0.26-portable.after.sha256"
p="$repo/patches/blood-v0.0.26-mac-receipts"
shasum -a 256 -c "$p.before.sha256"
git apply --check "$p.patch"
git apply "$p.patch"
shasum -a 256 -c "$p.after.sha256"
shasum -a 256 -c "$repo/patches/blood-v0.0.26-portable.after.sha256"

if [[ ${2:-} == --accepted-frame-trace ]]; then
    p="$repo/patches/blood-v0.0.26-mac-accepted-frame"
    shasum -a 256 -c "$p.before.sha256"
    git apply --check "$p.patch"
    git apply "$p.patch"
    shasum -a 256 -c "$p.after.sha256"
fi
