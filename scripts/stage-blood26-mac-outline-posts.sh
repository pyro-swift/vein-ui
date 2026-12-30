#!/bin/bash
# Optional outline notifications on top of the active descendant profile.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 && $(uname -sm) == 'Darwin arm64' ]] || { echo "usage: $0 <Mac-active-staged Blood 0.0.26 workspace>" >&2; exit 2; }
cd -P "$1"
unset GIT_CEILING_DIRECTORIES GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR GIT_INDEX_FILE
export GIT_DISCOVERY_ACROSS_FILESYSTEM=1
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo 'Refusing to patch a Git checkout. Stage a disposable archive.' >&2
    exit 2
fi
trap 'echo "Stage failed. Discard this disposable workspace." >&2' ERR
p="$repo/patches/blood-v0.0.26-mac"
shasum -a 256 -c "$p-active.after.sha256"
# Active replaces only the hierarchy packer. The Mac adapter is still the hierarchy output.
grep -v '  pkg/ui/a11y.blood$' "$p-hierarchy.after.sha256" | shasum -a 256 -c -
grep -Fxv -f "$p-hierarchy.before.sha256" "$repo/patches/blood-v0.0.26-portable.after.sha256" | shasum -a 256 -c -
if ! shasum -a 256 -c "$p-receipts.after.sha256" >/dev/null 2>&1; then
    grep -Fxv -f "$p-accepted-frame.before.sha256" "$p-receipts.after.sha256" | shasum -a 256 -c -
    shasum -a 256 -c "$p-accepted-frame.after.sha256"
fi
git apply --check "$p-outline-posts.patch"
git apply "$p-outline-posts.patch"
shasum -a 256 -c "$p-outline-posts.after.sha256"
