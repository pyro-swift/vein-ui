#!/usr/bin/env bash
# Isolated native client control for #287. Do not install the candidate in a release profile.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $(uname -sm) == 'Darwin arm64' && $# == 1 ]] ||
    { echo "usage: $0 <Blood-0.0.27-pin>" >&2; exit 2; }
source "$repo/scripts/prepare-blood27.sh" "$1"
fixture="$repo/fixtures/blood27-mac-field-route"

build_client() {
    xcrun clang -std=c23 -fobjc-arc -DUI_METAL_TEST -Wall -Wextra -Werror -Ipkg/ui/mac -Ipkg/ui \
        "$fixture/unmark-tests.m" pkg/ui/mac/{shell_mac,metal_mac,a11y_mac}.m \
        -framework Cocoa -framework Metal -framework QuartzCore -framework CoreText \
        -framework ImageIO -framework UniformTypeIdentifiers -framework Carbon \
        -framework CoreVideo -framework IOSurface -o "$out/$1"
}

cd "$out/stock"
build_client original
status=0
"$out/original" >"$out/original.log" 2>&1 || status=$?
cat "$out/original.log"
[[ $status == 1 ]]
grep -Fxq 'Active unmark cleared the candidate without a commit' "$out/original.log"
for profile in mac mac-outline; do
    blood27_workspace "$out/$profile" "$profile"
    cd "$out/$profile"
    git apply "$fixture/unmark-accept.patch"
    build_client "$profile-client"
    "$out/$profile-client"

    # The upstream growth probe uses unmark to cancel "keep" during cleanup.
    # Exercise its original assertions with an explicit empty mark in this disposable copy.
    git apply "$fixture/unmark-cleanup.patch"
    "$blood" --db "$out/$profile-db" test pkg/ui/mac_shell_tests.blood \
        -k "UiMetalView handles growable IME" -k "blood_ui_adopt validates live handles" \
        --engine native --timeout 60 | tee "$out/$profile.log"
    grep -Fq 'executed=2 passed=2 failed=0 skipped=0 refused=0' "$out/$profile.log"
done
