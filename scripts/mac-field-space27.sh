#!/usr/bin/env bash
# Offscreen #291 trial on top of the four #287 patches. No foreground window or key injection.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $(uname -sm) == 'Darwin arm64' && $# == 1 ]] ||
    { echo "usage: $0 <Blood-0.0.27-pin>" >&2; exit 2; }
source "$repo/scripts/prepare-blood27.sh" "$1"
fixture="$repo/fixtures/blood27-mac-field-route"
nav="$repo/fixtures/blood27-mac-navigation"
source "$repo/scripts/mac-field-patches27.sh"
shasum -a 256 "${candidate[@]}" "$nav"/field-space{,-probe}.patch "$nav/field-space-tests.inc" |
    tee "$out/field-space.sha256"

for profile in mac mac-outline mac-kit; do
    shasum -a 256 -c "$out/field-space.sha256" >/dev/null
    blood27_workspace "$out/$profile" "$profile"
    cd "$out/$profile"
    for patch in "${candidate[@]}" "$nav/field-space.patch"; do git apply "$patch"; done
    "$repo/scripts/stage-mac-field-probe27.sh" "$members"
    git apply "$nav/field-space-probe.patch"
    cat "$nav/field-space-tests.inc" >>probe/edit_tests.blood
    "$blood" --db "$vein_build_root/${PWD##*/}-db" test probe/ --engine native --timeout 60 --show-output 2>&1 |
        tee "$out/$profile-space.log"
    # 51 combined text tests, including the stale activation case, and twelve Space cases.
    grep -Fq 'executed=63 passed=63 failed=0 skipped=0 refused=0' "$out/$profile-space.log"
done
