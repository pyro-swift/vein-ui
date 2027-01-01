#!/bin/bash
# Owned ordinary Metal image-retirement gate. Run serially with other onscreen tests.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
source "$repo/scripts/prepare-mac-gate.sh" mac-image "$@"
if [[ ${2:-} != --blood27 ]]; then
    "$repo/scripts/stage-blood26-mac-host.sh" "$out/ws"
    "$repo/scripts/stage-blood26-mac-image-retirement.sh" "$out/ws"
fi
cd "$out/ws"
echo 'Workspace { members:["pkg/ui","pkg/ui/app","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/ui/tokens","pkg/abi","pkg/color","pkg/gpu","pkg/motion","pkg/verify"] }' >workspace.blood
cp "$repo/fixtures/blood26-mac-receipts/"{receipt_tests,image_retirement_tests}.blood pkg/ui/app/
cp "$repo/fixtures/blood26-mac-receipts/headless_identity_tests.blood" pkg/ui/
"$blood" --db "$vein_build_root/test-db" test \
 'ui.app.ordinary Mac image retirement requires accepted unbind before same slot reuse' \
 'ui.app.headless ordinary Runner cannot mint a Mac displayed image binding' \
 'ui.app.Mac receipt exact identity rejects zero time, stale generation, dropped and injected records' \
 'ui.app.Mac ordinary receipt gate never transfers queued inputs across pending or retired authority' \
 'ui.native headless Mac identity exposes layer zero without arming or polling display authority' \
 --engine native --timeout 25 --show-output | tee "$out/image-retirement.log"
