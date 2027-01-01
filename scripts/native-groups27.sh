#!/usr/bin/env bash
# Native logical choice-owner coverage; no platform accessibility bridge claim.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# -ge 1 && $# -le 2 ]] || { echo "usage: $0 <Blood-0.0.27-pin> [verified-win-d3d11-workspace]" >&2; exit 2; }
pin=$(cd "$1" && pwd -P)
win=
if [[ $# == 2 ]]; then win=$(cd "$2" && pwd -P); fi
scratch=$(mktemp -d "$(cd "${TMPDIR:-/tmp}" && pwd -P)/vein-native-groups.XXXXXX")
trap 'rm -rf "$scratch"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
export TMPDIR="$scratch"
source "$repo/scripts/prepare-blood27.sh" "$pin"
members=$(echo "$members" | sed 's|,"pkg/ui/app"||')
suffix=-roles-input-inline-hug-anchor-flow
field=mac-field-focus-roles-input-anchor-flow-action-reveal
bases=(portable-focus mac-focus mac-image-focus mac-font-focus mac-outline-focus
    mac-outline-field-focus mac-trace-focus mac-active-trace-focus mac-outline-trace-focus)
if [[ -n $win ]]; then bases+=(win-d3d11-focus); fi
bases+=(mac-field-focus)

old="$out/old-owner"
blood27_workspace "$old" "$field"
direct_fixture() {
    mkdir "$1/choice_probe"
    cp "$repo/fixtures/option-groups27/"{view,native_direct}.blood "$1/choice_probe/"
    printf '%s\n' 'Package {name:"preview",deps:[Dep{name:"ui",allow_ffi:true}]}' >"$1/choice_probe/package.blood"
    echo "Workspace {members:[$members,\"choice_probe\"]}" >"$1/workspace.blood"
}
direct_fixture "$old"
(
    cd "$old"
    rc=0
    "$blood" --db "$out/old-owner-db" test choice_probe/native_direct.blood --engine native --show-output -k "covered owner and ordered actions" 2>&1 | tee "$out/old-owner.log" || rc=$?
    [[ $rc != 0 ]]
    grep -Fq 'executed=2 passed=1 failed=1 skipped=0 refused=0' "$out/old-owner.log"
    grep -Fq 'grouped=true mixed=false covered choice owners=0' "$out/old-owner.log"
)
python3 -B "$repo/fixtures/option-groups27/fragment_checks.py" "$repo" "$out/stock" "$old"

for base in "${bases[@]}"; do
    profile="$base$suffix-groups"
    case "$base" in
        mac-outline-focus|mac-trace-focus) parent="mac-focus$suffix-groups" ;;
        mac-active-trace-focus) parent="mac-trace-focus$suffix-groups" ;;
        mac-outline-field-focus|mac-outline-trace-focus) parent="mac-outline-focus$suffix-groups" ;;
        mac-field-focus) profile="$field-groups"; parent="$field" ;;
        *) parent=stock ;;
    esac
    ws="$out/$profile"
    if [[ $base == win-d3d11-focus ]]; then
        mkdir -p "$ws/pkg"
        cp -R "$win/pkg/ui" "$ws/pkg/"
        cp -R "$out/stock/pkg/"{abi,color,gpu,motion,verify} "$ws/pkg/"
        python3 -B "$repo/scripts/stage-blood27.py" "$ws" "$profile" --from win-d3d11
    elif [[ $parent == stock ]]; then
        blood27_workspace "$ws" "$profile"
    else
        predecessor="$out/$parent"
        if [[ $base == mac-field-focus ]]; then predecessor="$old"; fi
        mkdir -p "$ws/pkg"
        cp -R "$out/stock/pkg/"{abi,color,gpu,motion,verify} "$ws/pkg/"
        cp -R "$predecessor/pkg/ui" "$ws/pkg/"
        python3 -B "$repo/scripts/stage-blood27.py" "$ws" "$profile" --from "$parent"
    fi
    (
        cd "$ws"
        mkdir declaration_probe
        cp "$repo/fixtures/common-roles27/package.blood" declaration_probe/
        cp "$repo/fixtures/common-input27/declarations.blood" declaration_probe/
        echo "Workspace { members:[$members,\"declaration_probe\"] }" >workspace.blood
        "$blood" --db "$out/$profile-db" test declaration_probe/declarations.blood --engine vm | tee "$out/$profile.log"
        grep -Fq 'executed=1 passed=1 failed=0 skipped=0 refused=0' "$out/$profile.log"
        if [[ $base == portable-focus || ( $(uname -sm) == 'Darwin arm64' &&
              ( $base == mac-field-focus || $base == mac-outline-field-focus ) ) ]]; then
            direct_fixture "$ws"
            "$blood" --db "$out/$profile-db" test choice_probe/native_direct.blood --engine native --show-output | tee "$out/$profile.direct.log"
            grep -Fq 'executed=3 passed=3 failed=0 skipped=0 refused=0' "$out/$profile.direct.log"
        fi
    )
done
echo 'PASS native group declarations, ordered logical owners, and exact incremental profiles'
