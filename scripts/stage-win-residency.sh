#!/bin/bash
# Apply only to a disposable, verified Blood v0.0.22 archive after scripts/stage-win-input-authority.sh.
# Never mix with scripts/stage-mac-* or scripts/stage-linux-* patches.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
[[ $# == 1 ]] || { echo "usage: $0 <staged Blood workspace>" >&2; exit 2; }
cd "$1"
export GIT_CEILING_DIRECTORIES="$(dirname "$PWD")"
before="$repo/patches/blood-v0.0.22-win-residency.before.sha256"
after="$repo/patches/blood-v0.0.22-win-residency.after.sha256"
patch="$repo/patches/blood-v0.0.22-win-residency.patch"
sha_check() {
    if command -v shasum >/dev/null 2>&1; then
        shasum -a 256 -c "$1"
    else
        sha256sum -c "$1"
    fi
}
sha_print() {
    if command -v shasum >/dev/null 2>&1; then
        shasum -a 256 "$1"
    else
        sha256sum "$1"
    fi
}
sha_check "$before"
git apply --check "$patch"
git apply "$patch"
sha_check "$after"
sha_print "$patch"
