#!/usr/bin/env bash
# Native-only accepted modal route authority; opt-in negative replay.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
mode=candidate
case "${1:-}" in
    --controls) mode=controls; shift ;;
    --baseline) mode=baseline; shift ;;
esac
[[ $# == 1 && $(uname -sm) == 'Darwin arm64' ]] || { echo "usage: $0 [--controls|--baseline] <Blood-0.0.27-pin> (arm64 Mac)" >&2; exit 2; }
scratch_parent=$(cd "${TMPDIR:-/tmp}" && pwd -P)
scratch=$(mktemp -d "$scratch_parent/vein-modal-authority.XXXXXX")
trap 'rm -rf "$scratch"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
export TMPDIR="$scratch" PYTHONDONTWRITEBYTECODE=1
source "$repo/scripts/prepare-blood27.sh" "$1"
profile=mac-field-focus-roles-input-anchor-flow-action-reveal-groups-modal-authority
if [[ $mode != candidate ]]; then profile=mac-field-focus-roles-input; fi
blood27_workspace "$out/native" "$profile"
cd "$out/native"
cp -R "$repo/fixtures/modal-authority27" probe
member_list=$(echo "$members" | sed 's|,"pkg/ui/app"||')
echo "Workspace { members:[$member_list,\"probe\"] }" >workspace.blood
run() {
    "$blood" --db "$out/native-db" test "probe/${1}_tests.blood" --engine native --show-output --timeout 45 | tee "$out/$1.log"
    grep -Fq "executed=$2 passed=$2 failed=0 skipped=0 refused=0" "$out/$1.log"
}
run controls 2
if [[ $mode == baseline ]]; then
    # Intentionally strict. A red result must be actual execution, not refusal.
    "$blood" --db "$out/native-db" test probe/modal_tests.blood --engine native --show-output --timeout 45
elif [[ $mode == candidate ]]; then
    run modal 6
    run boundary 3
fi
