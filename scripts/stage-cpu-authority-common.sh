#!/usr/bin/env bash
# Shared, explicit CPU Runner input-admission patch for the canonical Kit stage.
# Apply after the portable canonical patches, not together with the historical
# standalone win-cpu-tracer/win-cpu-interactive patches.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
[[ $# == 1 ]] || { echo "usage: $0 <staged Blood workspace>" >&2; exit 2; }
cd "$1"
p="$repo/patches/blood-v0.0.22-cpu-authority-common"
shasum -a 256 -c "$p.before.sha256"
git apply --check "$p.patch"
git apply "$p.patch"
shasum -a 256 -c "$p.after.sha256"
shasum -a 256 "$p.patch"
