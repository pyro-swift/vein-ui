#!/bin/bash
# After the exact ordinary Mac receipt stage; never modify a checkout.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 && $(uname -sm) == 'Darwin arm64' ]] || { echo "usage: $0 <Mac-receipt-staged Blood 0.0.26 workspace>" >&2; exit 2; }
cd -P "$1"
unset GIT_CEILING_DIRECTORIES GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR GIT_INDEX_FILE
export GIT_DISCOVERY_ACROSS_FILESYSTEM=1
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo 'Refusing to patch a Git checkout; stage a disposable archive.' >&2
    exit 2
fi
trap 'printf "%s\n" "Stage failed; discard this disposable workspace." >&2' ERR
p="$repo/patches/blood-v0.0.26-mac-image-retirement"
shasum -a 256 -c "$p.before.sha256"
git apply --check "$p.patch"
git apply "$p.patch"
shasum -a 256 -c "$p.after.sha256"
