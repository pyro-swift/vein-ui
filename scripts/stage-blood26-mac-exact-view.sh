#!/usr/bin/env bash
# Optional Mac exact document backing stage, on the existing .26 Mac receipt stage.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 ]] || { echo "Usage: $0 <disposable .26 Mac-receipt workspace>" >&2; exit 2; }
cd "$1"
export GIT_CEILING_DIRECTORIES="$(dirname "$(pwd -P)")"
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo 'Refusing to patch a Git checkout; stage a disposable git archive.' >&2
    exit 2
fi
trap 'printf "%s\n" "Stage failed; discard this disposable workspace." >&2' ERR
p="$repo/patches/blood-v0.0.26-mac-exact-view"
shasum -a 256 -c "$repo/patches/blood-v0.0.26-portable.after.sha256"
shasum -a 256 -c "$p.before.sha256"
git apply --check "$p.patch"
git apply "$p.patch"
shasum -a 256 -c "$p.after.sha256"
shasum -a 256 -c "$repo/patches/blood-v0.0.26-portable.after.sha256"
