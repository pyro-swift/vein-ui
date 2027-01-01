#!/usr/bin/env bash
# Compile the locked Windows queue producers on a POSIX build host.
set -euo pipefail
[[ $# == 1 || ( $# == 2 && $2 == --adapter ) ]] || { echo "usage: $0 <Blood-v0.0.22-directory> [--adapter]" >&2; exit 2; }
repo=$(cd "$(dirname "$0")/.." && pwd -P)
rev=0d07ddcf89721ce27cff19f8a346029fc0f28937
[[ $(git -C "$1/source" rev-parse HEAD) == "$rev" ]]
out=$(mktemp -d "${TMPDIR:-/tmp}/vein-inbox.XXXXXX")
trap 'rm -rf "$out"' EXIT
export GIT_CEILING_DIRECTORIES="$(dirname "$out")"
git -C "$1/source" archive "$rev" pkg/ui pkg/abi pkg/verify | tar -xf - -C "$out"
for stage in constraint-flow overlay-anchors planned-grid composite-semantics environment live-resize win-host win-uia-ime; do
    "$repo/scripts/stage-$stage.sh" "$out"
done
bash "$repo/fixtures/win-input-authority/check-inbox.sh" "$out/pkg/ui" "$out"

if [[ ${2:-} == --adapter ]]; then
    tc=$(cd "$1" && pwd -P)
    if [[ -x $tc/bin/blood ]]; then tc=$tc/bin; fi
    export BLOOD_STD_STORE="$tc/std-store" BLOOD_NO_VERDICT_CACHE=1
    export BLOOD_OBJ_CACHE="$out/objects" BLOOD_PKG_CACHE="$out/packages"
    "$tc/blood" --version | grep '^blood 0\.0\.22 '
    git -C "$repo" archive d9ca396dce89a8abe72f283d24856e9f27085314 engine | tar -xf - -C "$out"
    cp -R "$repo/host_win" "$out/"
    cd "$out"
    cat > workspace.blood <<'WORKSPACE'
Workspace { members: ["pkg/ui", "pkg/ui/authority", "pkg/ui/doc", "pkg/ui/handoff", "pkg/ui/render_plan", "pkg/ui/tokens", "pkg/abi", "pkg/verify", "engine", "host_win"] }
WORKSPACE
    "$tc/blood" --db "$out/db" check host_win/input_bridge.blood
    "$tc/blood" --db "$out/db" test host_win/resize_order.blood host_win/frame_text.blood | tee "$out/tests.txt"
    grep -Fq 'picked=5 executed=5 passed=5 failed=0 skipped=0 refused=0' "$out/tests.txt"
fi
