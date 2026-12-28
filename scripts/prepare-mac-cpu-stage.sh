#!/bin/bash
# Sourced from the two isolated Mac CPU gates.
repo=$(cd "$(dirname "$0")/.." && pwd)
pin=$(cd "$1" && pwd)
ws=$(mktemp -d /tmp/vein-invalidation.XXXXXX)
echo "Evidence directory: $ws"
archive="$pin/blood-0.0.25-macos-arm64.tar.gz"
[[ $(shasum -a 256 "$archive" | cut -d' ' -f1) == d480f13c805a11a829297fd5dcc9cb0cef71fbcbbacae87725dd3edaabdbe566 ]]
cd "$ws"
mkdir tool
tar xf "$archive" -C tool
git -C "$pin/source" archive 427981f4d5a53da52eaa1f70b75170bd23c2de46 pkg/{ui,abi,color,gpu,motion,verify} | tar xf -
for stage in shared-glyphs shared-icons ordinary-authority cpu-current-paint; do
    "$repo/scripts/stage-blood25-mac-$stage.sh" "$ws" >>stage.log
done
