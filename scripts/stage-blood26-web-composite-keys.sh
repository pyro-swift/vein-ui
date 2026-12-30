#!/bin/bash
# Optional, exact Blood Web composite navigation key patch (after existing Web stages, with or without the optional font set). Never apply to a checkout.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 || ( $# == 2 && $2 == --font-set ) ]] || { echo "usage: $0 <staged Blood 0.0.26 workspace> [--font-set]" >&2; exit 2; }
profile=""; [[ ${2:-} != --font-set ]] || profile=.font
cd -P "$1"
# Do not let inherited Git path/discovery overrides conceal an enclosing worktree.
unset GIT_CEILING_DIRECTORIES GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR GIT_INDEX_FILE
export GIT_DISCOVERY_ACROSS_FILESYSTEM=1
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo 'Refusing to patch a Git checkout; stage a disposable archive.' >&2
    exit 2
fi
trap 'printf "%s\n" "Stage failed; discard this disposable workspace." >&2' ERR
patch="$repo/patches/blood-v0.0.26-web-composite-keys"
shasum -a 256 -c "$patch$profile.before.sha256"
git apply --check "$patch.patch"
git apply "$patch.patch"
shasum -a 256 -c "$patch$profile.after.sha256"
