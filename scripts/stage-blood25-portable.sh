#!/bin/bash
# Common engine/Kit stage; never patch the pinned source checkout.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 ]] || { echo "usage: $0 <unpacked Blood workspace>" >&2; exit 2; }
cd "$1"
# An archive may be under a consumer's build/. Don't let git apply discover
# that outer repository and silently skip workspace-relative paths.
export GIT_CEILING_DIRECTORIES="$(dirname "$(pwd -P)")"
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo 'Refusing to patch a Git checkout; stage a disposable git archive.' >&2
    exit 2
fi
prefix="$repo/patches/blood-v0.0.25"
for name in composite layout environment; do
    patch="$prefix-$name"
    shasum -a 256 -c "$patch.before.sha256"
    git apply --check "$patch.patch"
    git apply "$patch.patch"
    shasum -a 256 -c "$patch.after.sha256"
done
shasum -a 256 -c "$prefix-portable.after.sha256"
