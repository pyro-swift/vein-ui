#!/usr/bin/env bash
# Offscreen Metal at the portable .26 stage. Reuse the untouched #251 control.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 && $(uname -sm) == 'Darwin arm64' ]] || {
    echo "Usage: $0 <Blood-0.0.26-pin> on arm64 macOS with Metal" >&2
    exit 2
}
source "$repo/scripts/prepare-blood26-portable.sh" "$1"
cd "$out/ws"
cp -R "$repo/engine" engine
cp -R "$repo/fixtures/blood26-canvas-faces" sample
cp "$repo/fixtures/blood26-view-paint/view.blood" sample/
echo 'Workspace { members:["pkg/ui","pkg/ui/app","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/ui/tokens","pkg/abi","pkg/color","pkg/gpu","pkg/motion","pkg/verify","engine","sample"] }' > workspace.blood
"$blood" --db "$vein_build_root/db" test sample/ --engine native --timeout 90 --show-output | tee "$out/faces.log"
