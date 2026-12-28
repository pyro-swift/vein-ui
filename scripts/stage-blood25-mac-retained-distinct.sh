#!/bin/bash
# Optional experiment on exact .25 current-paint CPU stage. Stock unchanged.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
[[ $# == 1 ]] || { echo "usage: $0 <disposable Blood workspace after #208>" >&2; exit 2; }
cd "$1"
trap 'printf "%s\n" "Stage failed; discard this disposable workspace." >&2' ERR
shasum -a 256 -c "$repo/patches/blood-v0.0.25-mac-cpu-current-paint.after.sha256"
p="$repo/patches/blood-v0.0.25-mac-retained-distinct"
export GIT_CEILING_DIRECTORIES="$(dirname "$PWD")"
shasum -a 256 -c "$p.before.sha256"
git apply --check "$p.patch"
git apply "$p.patch"
shasum -a 256 -c "$p.after.sha256"
