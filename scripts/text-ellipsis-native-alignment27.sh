#!/usr/bin/env bash
# Qualify the existing declared ellipsis patch against the independent native leaves.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ ( $# == 2 || $# == 3 ) && $(uname -sm) == "Darwin arm64" ]] || { echo "usage: $0 <Blood-0.0.27-pin> <pinned D3D11 renderer repository> [new evidence directory] (arm64 Mac)" >&2; exit 2; }
renderer=$(cd "$2" && pwd -P)
evidence=
if [[ $# == 3 ]]; then
    evidence="$(cd "$(dirname "$3")" && pwd -P)/$(basename "$3")"
    mkdir "$evidence"
fi
scratch=$(mktemp -d "${TMPDIR:-/tmp}/vein-ellipsis-native-alignment.XXXXXX")
trap 'rm -rf "$scratch"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
export TMPDIR="$scratch" PYTHONDONTWRITEBYTECODE=1
source "$repo/scripts/prepare-blood27.sh" "$1"
members=$(echo "$members" | sed 's|,"pkg/ui/app"||')
fixture="$repo/fixtures/text-ellipsis27"
portable=portable-focus-roles-input-inline-hug-anchor-flow-groups-preferred-fit
while IFS= read -r profile; do
    tree="$out/profile"
    if [[ "$profile" == win-d3d11-* ]]; then
        mkdir "$tree"
        cp -R "$out/stock/pkg" "$tree/"
        python3 -B "$repo/scripts/stage-win-d3d11.py" "$tree" "$renderer" --blood-version 0.0.27
        python3 -B "$repo/scripts/stage-blood27.py" "$tree" "$profile" --from d3d11 | tee -a "$out/profiles.log"
    else
        blood27_workspace "$tree" "$profile" | tee -a "$out/profiles.log"
    fi
    if [[ "$profile" == "$portable" ]]; then
        (
            cd "$tree"
            mkdir probe
            cp "$fixture/portable_declaration.blood" probe/
            printf '%s\n' 'Package {name:"preview",deps:[Dep{name:"ui",allow_ffi:true}]}' >probe/package.blood
            echo "Workspace { members:[$members,\"probe\"] }" >workspace.blood
            rc=0
            "$blood" --db "$out/portable-parent-db" test probe/portable_declaration.blood --engine native --show-output --timeout 60 || rc=$?
            [[ $rc != 0 ]] || { echo "Expected predecessor declaration refusal"; exit 1; }
        ) 2>&1 | tee "$out/portable-parent.log"
        grep -Fq 'extra_struct_field' "$out/portable-parent.log"
        grep -Fq 'text_ellipsis' "$out/portable-parent.log"
    fi
    python3 -B "$repo/scripts/stage-blood27.py" "$tree" "$profile-declared-text-ellipsis" --from "$profile" | tee -a "$out/profiles.log"
    if [[ "$profile" == "$portable" ]]; then
        (
            cd "$tree"
            cp "$fixture/"{view,portable}.blood probe/
            "$blood" --db "$out/portable-aligned-db" test probe/portable_declaration.blood probe/portable.blood --engine native --show-output --timeout 60
        ) 2>&1 | tee "$out/portable-aligned.log"
        grep -Fq 'executed=2 passed=2 failed=0 skipped=0 refused=0' "$out/portable-aligned.log"
    fi
    rm -rf "$tree"
done <"$fixture/native_alignment_profiles.txt"
[[ $(grep -c '^Blood 0.0.27 profile=' "$out/profiles.log") == 20 ]]
if [[ -n "$evidence" ]]; then
    cp "$out/"{pin.txt,pristine.log,profiles.log,portable-parent.log,portable-aligned.log} "$evidence/"
fi
