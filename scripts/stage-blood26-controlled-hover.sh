#!/bin/bash
# Optional exact controlled-wheel hover stage: portable native, measured Web, or stock proof.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 || ( $# == 2 && ( $2 == --web || $2 == --stock ) ) ]] || { echo "usage: $0 <disposable Blood 0.0.26 workspace> [--web|--stock]" >&2; exit 2; }
profile=""
case "${2:-}" in --web) profile=.web;; --stock) profile=.stock;; esac
cd -P "$1"
unset GIT_CEILING_DIRECTORIES GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR GIT_INDEX_FILE
export GIT_DISCOVERY_ACROSS_FILESYSTEM=1
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo 'Refusing to patch a Git checkout; stage a disposable archive.' >&2
    exit 2
fi
trap 'printf "%s\n" "Stage failed; discard this disposable workspace." >&2' ERR
patch="$repo/patches/blood-v0.0.26-controlled-hover"
shasum -a 256 -c "$patch$profile.before.sha256"
git apply --check "$patch.patch"
git apply "$patch.patch"
shasum -a 256 -c "$patch$profile.after.sha256"
