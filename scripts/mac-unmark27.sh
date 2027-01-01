#!/usr/bin/env bash
# Isolated native client control for #287. Do not install the candidate in a release profile.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $(uname -sm) == 'Darwin arm64' && $# == 1 ]] ||
    { echo "usage: $0 <Blood-0.0.27-pin>" >&2; exit 2; }
source "$repo/scripts/prepare-blood27.sh" "$1"
source "$repo/scripts/mac-field-patches27.sh"
fixture="$repo/fixtures/blood27-mac-field-route"

cd "$out/stock"
"$fixture/build-client.sh" -o "$out/original"
status=0
"$out/original" >"$out/original.log" 2>&1 || status=$?
cat "$out/original.log"
[[ $status == 1 ]]
grep -Fxq 'Active unmark cleared the candidate without a commit' "$out/original.log"
for profile in mac mac-outline; do
    blood27_workspace "$out/$profile" "$profile"
    cd "$out/$profile"
    git apply "$field_unmark_accept_patch"
    "$fixture/build-client.sh" -o "$out/$profile-client"
    "$out/$profile-client"

    # The upstream growth probe uses unmark to cancel "keep" during cleanup.
    # Exercise its original assertions with an explicit empty mark in this disposable copy.
    git apply "$fixture/unmark-cleanup.patch"
    "$blood" --db "$vein_build_root/$profile-db" test pkg/ui/mac_shell_tests.blood \
        -k "UiMetalView handles growable IME" -k "blood_ui_adopt validates live handles" \
        --engine native --timeout 60 | tee "$out/$profile.log"
    grep -Fq 'executed=2 passed=2 failed=0 skipped=0 refused=0' "$out/$profile.log"
done
