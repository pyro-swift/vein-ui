#!/usr/bin/env bash
# Shared source declaration qualification, not native announcement delivery.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 2 && $(uname -sm) == 'Darwin arm64' ]] || { echo "usage: $0 <Blood-0.0.27-pin> <pinned D3D11 renderer repository> (arm64 Mac)" >&2; exit 2; }
renderer=$(cd "$2" && pwd -P)
scratch=$(mktemp -d "${TMPDIR:-/tmp}/vein-notice-declaration.XXXXXX")
trap 'rm -rf "$scratch"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
export TMPDIR="$scratch" PYTHONDONTWRITEBYTECODE=1
source "$repo/scripts/prepare-blood27.sh" "$1"
members=$(echo "$members" | sed 's|,"pkg/ui/app"||')
fixture="$repo/fixtures/polite-event-notice27"
while IFS=' ' read -r prior leaf; do
    tree="$out/profile"
    if [[ "$prior" == win-d3d11-* ]]; then
        mkdir "$tree"
        cp -R "$out/stock/pkg" "$tree/"
        python3 -B "$repo/scripts/stage-win-d3d11.py" "$tree" "$renderer" --blood-version 0.0.27
        python3 -B "$repo/scripts/stage-blood27.py" "$tree" "$prior" --from d3d11
    else
        blood27_workspace "$tree" "$prior"
    fi
    python3 -B "$repo/scripts/stage-blood27.py" "$tree" "$leaf" --from "$prior" | tee -a "$out/profiles.log"
    if [[ "$leaf" == portable-polite-notice-declaration ]]; then
        (
            cd "$tree"
            mkdir probe
            cp "$fixture/portable_declaration.blood" probe/
            printf '%s\n' 'Package {name:"preview",deps:[Dep{name:"ui",allow_ffi:true}]}' >probe/package.blood
            echo "Workspace { members:[$members,\"probe\"] }" >workspace.blood
            "$blood" --db "$out/declaration-db" test probe/portable_declaration.blood --engine native --show-output --timeout 45
        ) 2>&1 | tee "$out/portable.log"
        grep -Fq 'executed=1 passed=1 failed=0 skipped=0 refused=0' "$out/portable.log"
    fi
    rm -rf "$tree"
done <"$fixture/declaration_profiles.txt"
[[ $(grep -c '^Blood 0.0.27 profile=' "$out/profiles.log") == 11 ]]
