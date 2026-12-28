#!/bin/bash
# Ordinary Metal receipts on top of the complete portable stage. CPU paint
# and the synthetic-only probes remain separate qualification lanes.
set -euo pipefail
[[ $# == 1 ]] || { echo "usage: $0 <portable-staged Blood workspace>" >&2; exit 2; }
scripts=$(cd "$(dirname "$0")" && pwd -P)
cd "$1"
export GIT_CEILING_DIRECTORIES="$(dirname "$(pwd -P)")"
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo 'Refusing to patch a Git checkout; stage a disposable git archive.' >&2
    exit 2
fi
shasum -a 256 -c "$scripts/../patches/blood-v0.0.25-portable.after.sha256"
"$scripts/stage-blood25-mac-shared-glyphs.sh" "$PWD"
"$scripts/stage-blood25-mac-shared-icons.sh" "$PWD"
"$scripts/stage-blood25-mac-ordinary-authority.sh" "$PWD" --after-portable
# A headless surface can identify its Metal device, never a displayed layer.
patch="$scripts/../patches/blood-v0.0.25-mac-headless-identity"
shasum -a 256 -c "$patch.before.sha256"
git apply --check "$patch.patch"
git apply "$patch.patch"
shasum -a 256 -c "$patch.after.sha256"
