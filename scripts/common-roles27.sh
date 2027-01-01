#!/usr/bin/env bash
# Qualify shared declarations and optional inline Hug on an offscreen Mac window.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
usage() { echo "usage: $0 <Blood-0.0.27-pin> [--input|--inline-hug] [verified-win-d3d11-workspace]" >&2; exit 2; }
[[ $# -ge 1 && $# -le 3 ]] || usage
pin=$(cd "$1" && pwd -P)
shift
suffix=
inline=0
case "${1:-}" in
    --input) suffix=-input; shift ;;
    --inline-hug) suffix=-input-inline-hug; inline=1; shift ;;
esac
[[ $# -le 1 ]] || usage
win_root=
if [[ $# == 1 ]]; then win_root=$(cd "$1" && pwd -P); fi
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
    mac-active-trace-focus-roles mac-outline-trace-focus-roles)
if [[ -n "$suffix" ]]; then
    profiles+=(mac-field-focus-roles)
else
    profiles+=(mac-orphan-portal-focus-multiple-lists-inline-anchor-hug-select-only-fields)
fi
if [[ -n "$win_root" ]]; then profiles+=(win-d3d11-focus-roles); fi
for base in "${profiles[@]}"; do
    profile="$base$suffix"
    # Ordinary field already carries the same inline layout patch.
    if [[ $inline == 1 && $base == mac-field-focus-roles ]]; then profile="$base-input"; fi
    ws="$out/$profile"
    if [[ $base == win-d3d11-focus-roles ]]; then
        mkdir "$ws"
        mkdir -p "$ws/pkg"
        cp -R "$out/stock/pkg/"{abi,color,gpu,motion,verify} "$ws/pkg/"
        cp -R "$win_root/pkg/ui" "$ws/pkg/"
        python3 -B "$repo/scripts/stage-blood27.py" "$ws" "$profile" --from win-d3d11
    else
        # Prove the trace/field upgrade paths using the exact staged parents.
        case "$base" in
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
            cp -R "$out/$parent$suffix/pkg/ui" "$ws/pkg/"
            python3 -B "$repo/scripts/stage-blood27.py" "$ws" "$profile" --from "$parent$suffix"
        fi
    fi
    (
        cd "$ws"
        cp -R "$repo/fixtures/common-roles27" probe
        if [[ -n "$suffix" ]]; then
            cp "$repo/fixtures/common-input27/"{declarations,direct}.blood probe/
        fi
        echo "Workspace { members:[$members,\"probe\"] }" >workspace.blood
        "$blood" --db "$out/$profile-db" test probe/declarations.blood --engine vm | tee "$out/$profile.log"
        grep -Fq 'executed=1 passed=1 failed=0 skipped=0 refused=0' "$out/$profile.log"
        mac_probe=mac-outline-trace-focus-roles
        if [[ -n "$suffix" ]]; then mac_probe=mac-field-focus-roles; fi
        if [[ $base == portable-focus-roles || ( $base == "$mac_probe" && $(uname -sm) == 'Darwin arm64' ) ]]; then
            "$blood" --db "$out/$profile-db" test probe/direct.blood --engine native | tee "$out/$profile.direct.log"
            grep -Fq 'executed=1 passed=1 failed=0 skipped=0 refused=0' "$out/$profile.direct.log"
        fi
        if [[ $inline == 1 && $(uname -sm) == 'Darwin arm64' &&
              ( $base == mac-outline-field-focus-roles || $base == mac-field-focus-roles ) ]]; then
            cp -R "$repo/fixtures/inline-anchor-hug27" inline_probe
            printf 'namespace inline_anchor_hug\nfn historical()->bool {false}\n' >inline_probe/expect.blood
            echo "Workspace { members:[$members,\"probe\",\"inline_probe\"] }" >workspace.blood
            "$blood" --db "$out/$profile-db" test inline_probe/tests.blood --engine native --show-output --timeout 60 2>&1 | tee "$out/$profile.inline.log"
            grep -Fq 'executed=3 passed=3 failed=0 skipped=0 refused=0' "$out/$profile.inline.log"
            python3 -B inline_probe/pixels.py . "$out/$profile.inline.log"
        fi
    )
done
echo "Common role source checks passed"
