#!/usr/bin/env bash
# Offscreen ordinary Runner text qualification on the pinned Mac host.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 && $(uname -sm) == 'Darwin arm64' ]] || exit 2
source "$repo/scripts/prepare-blood26-portable.sh" "$1"
"$repo/scripts/stage-blood26-mac-host.sh" "$out/ws"
cd "$out/ws"
echo 'Workspace { members:["pkg/ui","pkg/ui/app","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/ui/tokens","pkg/abi","pkg/color","pkg/gpu","pkg/motion","pkg/verify"] }' >workspace.blood
cp "$repo/fixtures/blood26-ordinary-text/text_tests.blood" pkg/ui/app/vein_ordinary_text_tests.blood
"$blood" --db "$vein_build_root/test-db" test 'ui.app.ordinary headless Runner measures and paints current text at 1x and 2x' --engine native --timeout 22 --show-output | tee "$out/text.log"
