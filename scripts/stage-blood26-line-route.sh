#!/usr/bin/env bash
# Experimental line geometry. Never invoked by an ordinary stage.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
if [[ $# != 2 || ! $2 =~ ^(stock|portable|mac)$ ]]; then
    echo "usage: $0 <disposable Blood 0.0.26 archive> stock|portable|mac" >&2
    exit 2
fi
cd -P "$1"
unset GIT_CEILING_DIRECTORIES GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR GIT_INDEX_FILE
export GIT_DISCOVERY_ACROSS_FILESYSTEM=1
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo 'Refusing to patch a Git checkout. Use a disposable archive.' >&2
    exit 2
fi
patch="$repo/patches/blood-v0.0.26-line-route"
shasum -a 256 -c "$patch.$2.before.sha256"
git apply --check "$patch.patch"
git apply "$patch.patch"
shasum -a 256 -c "$patch.$2.after.sha256"
