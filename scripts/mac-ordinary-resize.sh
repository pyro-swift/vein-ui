#!/usr/bin/env bash
# Offscreen ordinary Runner resize regression on the stock pinned Mac renderer.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 && $(uname -sm) == 'Darwin arm64' ]] || exit 2
source "$repo/scripts/prepare-blood26-portable.sh" "$1"
cd "$out/ws"
echo 'Workspace { members:["pkg/ui","pkg/ui/app","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/ui/tokens","pkg/abi","pkg/color","pkg/gpu","pkg/motion","pkg/verify"] }' >workspace.blood
cp "$repo/fixtures/blood26-ordinary-resize/resize_tests.blood" pkg/ui/app/vein_ordinary_resize_tests.blood
"$blood" --db "$vein_build_root/test-db" test 'ui.app.ordinary headless Runner reflows viewport-dependent declaration and backing through narrow and wide sizes' --engine native --timeout 40 --show-output | tee "$out/resize.log"
