#!/usr/bin/env bash
# Headless, independent public consumer. The staged Runner adds a receipt effect.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 && $(uname -sm) == 'Darwin arm64' ]] || exit 2
source "$repo/scripts/prepare-blood26-portable.sh" "$1"
mkdir "$out/stock"
git -C "$pin/source" archive "$source" pkg/{ui,abi,color,gpu,motion,verify} | tar -xf - -C "$out/stock"
for profile in stock ws; do
    cd "$out/$profile"
    echo "Profile $profile"
    git -C "$pin/source" archive "$source" pkg/{svg,xml} | tar -xf -
    echo 'Workspace { members:["pkg/ui","pkg/ui/app","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/ui/tokens","pkg/abi","pkg/color","pkg/gpu","pkg/motion","pkg/verify","pkg/svg","pkg/xml","sample"] }' >workspace.blood
    mkdir sample
    cp "$repo/fixtures/blood26-view-paint/"{package,view,paint_tests}.blood sample/
    if [[ $profile == ws ]]; then
        "$repo/scripts/stage-blood26-mac-host.sh" "$PWD"
        "$repo/scripts/stage-blood26-mac-image-retirement.sh" "$PWD"
        cp "$repo/fixtures/blood26-view-paint/binding_tests.blood" sample/
        sed 's/{ui.WindowHost}/{ui.WindowHost,ui.MacReceiptHost}/g' "$repo/fixtures/blood26-view-paint/paint_tests.blood" >sample/paint_tests.blood
    fi
    "$blood" --db "$vein_build_root/$profile-db" test sample/ --engine native --timeout 40 --show-output | tee "$out/$profile.log"
    grep -E 'scale=|side=|first sharp miss' "$out/$profile.log" >"$out/$profile-pixels.txt"
done
diff -u "$out/stock-pixels.txt" "$out/ws-pixels.txt"
