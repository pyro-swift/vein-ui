#!/bin/bash
# Direct Blood witness on pristine and staged 0.0.26, plus the existing Vein identity baseline.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 ]] || { echo "usage: $0 <Blood-v0.0.26-directory>" >&2; exit 2; }
source "$repo/scripts/prepare-blood26-portable.sh" "$1"
members='"pkg/ui","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/ui/tokens","pkg/abi","pkg/color","pkg/gpu","pkg/motion","pkg/verify"'
mkdir "$out/pristine"
git -C "$pin/source" archive "$source" pkg/{ui,abi,color,gpu,motion,verify} | tar -xf - -C "$out/pristine"
for lane in pristine ws; do
    (
        cd "$out/$lane"
        printf 'Workspace { members:[%s] }\n' "$members" > workspace.blood
        cp "$repo/fixtures/retained-overlap/native_overlap_tests.blood" pkg/ui/vein_native_overlap_tests.blood
        "$blood" --db "$vein_build_root/$lane-db" test pkg/ui/vein_native_overlap_tests.blood --show-output | tee "$out/$lane-overlap.txt"
    )
done
cd "$out/ws"
mkdir fixtures
cp -R "$repo/fixtures/identity" fixtures/identity
cp -R "$repo/engine" engine
printf 'Workspace { members:[%s,"engine","fixtures/identity"] }\n' "$members" > workspace.blood
"$blood" --db "$vein_build_root/ws-db" test 'vein_identity_replay.typed keyed edit, reorder, insert and remove retain owner until successful removal' --show-output | tee "$out/vein-identity.txt"
shasum -a 256 "$repo/fixtures/retained-overlap/native_overlap_tests.blood" | tee "$out/witness.sha256"
