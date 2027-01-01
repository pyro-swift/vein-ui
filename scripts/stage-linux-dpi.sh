#!/bin/bash
# Stage the optional adapter in an extracted, disposable .22 archive.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
cd "${1:?staged workspace}"
out=$PWD
native=${2:-}
if [[ $native == --strict-x11 || $native == --weston || $native == --sway ]]; then mkdir base; cp -R pkg base/; fi
prefix="$repo/patches/blood-v0.0.22-linux-dpi-plan"
[[ ! -e pkg/ui/linux/wayland_buffer_plan.h ]]
shasum -a 256 -c "$prefix.before.sha256"
GIT_CEILING_DIRECTORIES="$repo/build" git apply --check "$prefix.patch"
GIT_CEILING_DIRECTORIES="$repo/build" git apply "$prefix.patch"
shasum -a 256 -c "$prefix.before.sha256"
shasum -a 256 -c "$prefix.after.sha256"
shasum -a 256 "$prefix.patch"
adapter="$repo/patches/blood-v0.0.22-linux-dpi-native"
GIT_CEILING_DIRECTORIES="$repo/build" git apply --check "$adapter.patch"
GIT_CEILING_DIRECTORIES="$repo/build" git apply "$adapter.patch"
shasum -a 256 -c "$adapter.after.sha256"
shasum -a 256 "$adapter.patch"
zoom="$repo/patches/blood-v0.0.22-linux-dpi-zoom"
shasum -a 256 -c "$zoom.before.sha256"
GIT_CEILING_DIRECTORIES="$repo/build" git apply --check "$zoom.patch"
GIT_CEILING_DIRECTORIES="$repo/build" git apply "$zoom.patch"
shasum -a 256 -c "$zoom.after.sha256"
shasum -a 256 "$zoom.patch" "$repo/fixtures/linux-dpi/"*.c
x11="$repo/patches/blood-v0.0.22-linux-dpi-x11"
shasum -a 256 -c "$x11.before.sha256"
GIT_CEILING_DIRECTORIES="$repo/build" git apply --check "$x11.patch"
GIT_CEILING_DIRECTORIES="$repo/build" git apply "$x11.patch"
shasum -a 256 -c "$x11.after.sha256"
shasum -a 256 "$x11.patch"
if [[ $native == --strict-x11 || $native == --weston || $native == --sway ]]; then
    "$repo/scripts/stage-linux-dpi-strict.sh" "$out"
fi
