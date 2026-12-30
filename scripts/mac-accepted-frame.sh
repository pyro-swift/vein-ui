#!/usr/bin/env bash
# Qualify an opt-in receipt on a synthetic window; no access to other apps.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $(uname -sm) == 'Darwin arm64' && ( $# == 1 || ( $# == 2 && $2 == --blood27 ) ) ]] || exit 2
if [[ ${2:-} == --blood27 ]]; then
    source "$repo/scripts/prepare-blood27.sh" "$1"
    blood27_workspace "$out/ws" mac-trace
else
    source "$repo/scripts/prepare-blood26-portable.sh" "$1"
    "$repo/scripts/stage-blood26-mac-host.sh" "$out/ws" --accepted-frame-trace
fi
cd "$out/ws"
echo 'Workspace { members:["pkg/ui","pkg/ui/app","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/ui/tokens","pkg/abi","pkg/color","pkg/gpu","pkg/motion","pkg/verify"] }' >workspace.blood
tests="$repo/fixtures/blood26-mac-receipts"
cp "$tests/receipt_tests.blood" pkg/ui/app/
cp "$tests/headless_identity_tests.blood" pkg/ui/
test_name='ui.app.owned Mac accepted frame tracer observes resize and rejects offscreen and hidden windows'
run() { "$blood" --db "$out/test-db" test "$@" --engine native --timeout 22 --show-output; }
VEIN_TRACE_ACCEPTED_FRAME=1 run 'ui.app.Mac receipt exact identity rejects zero time, stale generation, dropped and injected records' \
    'ui.native headless Mac identity exposes layer zero without arming or polling display authority' >"$out/negative.log" 2>&1 || { cat "$out/negative.log"; exit 1; }
! grep -q 'VEIN_FRAME' "$out/negative.log" || exit 1
VEIN_TRACE_ACCEPTED_FRAME=0 run "$test_name" >"$out/off.log" 2>&1 || { cat "$out/off.log"; exit 1; }
! grep -q 'VEIN_FRAME' "$out/off.log" || exit 1
VEIN_TRACE_ACCEPTED_FRAME=1 run "$test_name" 2>&1 | tee "$out/on.log"
python3 "$tests/check_accepted_frames.py" "$out/on.log"
