#!/usr/bin/env bash
# Qualify the shared declaration source without launching a native window.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 || $# == 2 ]] || { echo "usage: $0 <Blood-0.0.27-pin> [verified-win-d3d11-workspace]" >&2; exit 2; }
pin=$(cd "$1" && pwd -P)
win_root=
if [[ $# == 2 ]]; then win_root=$(cd "$2" && pwd -P); fi
scratch_parent=$(cd "${TMPDIR:-/tmp}" && pwd -P)
scratch=$(mktemp -d "$scratch_parent/vein-common-roles.XXXXXX")
trap 'rm -rf "$scratch"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
export TMPDIR="$scratch"
source "$repo/scripts/prepare-blood27.sh" "$pin"
members=$(echo "$members" | sed 's|,"pkg/ui/app"||')
profiles=(portable-focus-roles mac-focus-roles mac-image-focus-roles mac-font-focus-roles
    mac-outline-focus-roles mac-outline-field-focus-roles mac-trace-focus-roles
    mac-active-trace-focus-roles mac-outline-trace-focus-roles
    mac-orphan-portal-focus-multiple-lists-inline-anchor-hug-select-only-fields)
if [[ -n "$win_root" ]]; then profiles+=(win-d3d11-focus-roles); fi
for profile in "${profiles[@]}"; do
    ws="$out/$profile"
    if [[ $profile == win-d3d11-focus-roles ]]; then
        mkdir "$ws"
        mkdir -p "$ws/pkg"
        cp -R "$out/stock/pkg/"{abi,color,gpu,motion,verify} "$ws/pkg/"
        cp -R "$win_root/pkg/ui" "$ws/pkg/"
        python3 -B "$repo/scripts/stage-blood27.py" "$ws" "$profile" --from win-d3d11
    else
        # Prove the trace/field upgrade paths using the exact staged parents.
        case "$profile" in
            mac-trace-focus-roles|mac-outline-focus-roles) parent=mac-focus-roles ;;
            mac-active-trace-focus-roles) parent=mac-trace-focus-roles ;;
            mac-outline-field-focus-roles|mac-outline-trace-focus-roles) parent=mac-outline-focus-roles ;;
            *) parent=stock ;;
        esac
        if [[ $parent == stock ]]; then
            blood27_workspace "$ws" "$profile"
        else
            mkdir -p "$ws/pkg"
            cp -R "$out/stock/pkg/"{abi,color,gpu,motion,verify} "$ws/pkg/"
            cp -R "$out/$parent/pkg/ui" "$ws/pkg/"
            python3 -B "$repo/scripts/stage-blood27.py" "$ws" "$profile" --from "$parent"
        fi
    fi
    (
        cd "$ws"
        cp -R "$repo/fixtures/common-roles27" probe
        echo "Workspace { members:[$members,\"probe\"] }" >workspace.blood
        "$blood" --db "$out/$profile-db" test probe/declarations.blood --engine vm | tee "$out/$profile.log"
        grep -Fq 'executed=1 passed=1 failed=0 skipped=0 refused=0' "$out/$profile.log"
        if [[ $profile == portable-focus-roles || ( $profile == mac-outline-trace-focus-roles && $(uname -sm) == 'Darwin arm64' ) ]]; then
            "$blood" --db "$out/$profile-db" test probe/direct.blood --engine native | tee "$out/$profile.direct.log"
            grep -Fq 'executed=1 passed=1 failed=0 skipped=0 refused=0' "$out/$profile.direct.log"
        fi
    )
done
echo "Common role source checks passed"
