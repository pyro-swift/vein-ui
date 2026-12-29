#!/bin/bash
# Optional, exact Blood Web text measurement patch (after Web triangles). Never apply to a checkout.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 ]] || { echo "usage: $0 <unpacked Blood 0.0.26 workspace>" >&2; exit 2; }
cd -P "$1"
# Do not let inherited Git path/discovery overrides conceal an enclosing worktree.
unset GIT_CEILING_DIRECTORIES GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR GIT_INDEX_FILE
export GIT_DISCOVERY_ACROSS_FILESYSTEM=1
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo 'Refusing to patch a Git checkout; stage a disposable archive.' >&2
    exit 2
fi
trap 'printf "%s\n" "Stage failed; discard this disposable workspace." >&2' ERR
patch="$repo/patches/blood-v0.0.26-web-measured-text"
shasum -a 256 -c "$patch.before.sha256"
test ! -e pkg/ui/web/browser_text.blood
git apply --check "$patch.patch"
git apply "$patch.patch"
shasum -a 256 -c "$patch.after.sha256"
