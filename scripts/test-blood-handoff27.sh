#!/usr/bin/env bash
# Qualify two fresh gates and verify the handoff after both build roots are gone.
set -euo pipefail
[[ $# == 1 ]] || { echo "usage: $0 <Blood-0.0.27-pin>" >&2; exit 2; }
repo=$(cd "$(dirname "$0")/.." && pwd -P)
pin=$(cd "$1" && pwd -P)
root=$(mktemp -d "${TMPDIR:-/tmp}/vein-handoff.XXXXXX")
root=$(cd "$root" && pwd -P)
echo "Handoff directory: $root"
for name in first second; do
    mkdir "$root/$name"
    TMPDIR="$root/$name" "$repo/scripts/qualify-blood27.sh" "$pin" >"$root/$name.log" 2>&1 || {
        tail -20 "$root/$name.log" >&2
        exit 1
    }
    stage=$(sed -n '1s/^Evidence directory: //p' "$root/$name.log")
    [[ $(dirname "$stage") == "$root/$name" ]]
    (
        cd "$stage"
        [[ -z $(find . -name '.build.*' -o -name toolchain -o -name db -o -name '*-db') ]]
        shasum -a 256 -c handoff.sha256
        ./collection >replay.log 2>&1
        grep -F 'logical_commits=64 fake_presented=64' replay.log
    )
done
