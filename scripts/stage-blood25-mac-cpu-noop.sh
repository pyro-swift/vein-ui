#!/bin/bash
# Optional #211 extension of the isolated #208 workspace.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
cd "${1:?expected disposable Blood 0.0.25 workspace}"
export GIT_CEILING_DIRECTORIES="$(dirname "$PWD")"
p="$repo/patches/blood-v0.0.25-mac-cpu-noop"
shasum -a 256 -c "$repo/patches/blood-v0.0.25-mac-cpu-current-paint.after.sha256"
shasum -a 256 -c "$p.before.sha256"
git apply --check "$p.patch"
git apply "$p.patch"
shasum -a 256 -c "$p.after.sha256"
