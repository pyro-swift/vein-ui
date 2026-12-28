#!/bin/bash
# Explicit experimental Blood v0.0.25 overlay; the ordinary v0.0.22 build is unchanged.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
[[ $# == 1 ]] || { echo "usage: $0 <staged Blood workspace>" >&2; exit 2; }
cd "$1"
p="$repo/patches/blood-v0.0.25-mac-shared-glyphs"
shasum -a 256 -c "$p.before.sha256"
git apply --check "$p.patch"
git apply "$p.patch"
shasum -a 256 -c "$p.after.sha256"
shasum -a 256 "$p.patch"
