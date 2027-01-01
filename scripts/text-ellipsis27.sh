#!/usr/bin/env bash
# Real native View qualification for the opt-in ordinary single-line ellipsis.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ ( $# == 1 || $# == 2 ) && $(uname -sm) == "Darwin arm64" ]] || { echo "usage: $0 <Blood-0.0.27-pin> [new evidence directory] (arm64 Mac)" >&2; exit 2; }
evidence=
if [[ $# == 2 ]]; then
    evidence="$(cd "$(dirname "$2")" && pwd -P)/$(basename "$2")"
    mkdir "$evidence"
fi
scratch=$(mktemp -d "${TMPDIR:-/tmp}/vein-text-ellipsis.XXXXXX")
trap 'rm -rf "$scratch"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
export TMPDIR="$scratch" PYTHONDONTWRITEBYTECODE=1
source "$repo/scripts/prepare-blood27.sh" "$1"
profile=mac-field-focus-roles-input-anchor-flow-action-reveal-groups-hidden-action-reveal-preferred-fit-declared-text-ellipsis
native="$out/native"
blood27_workspace "$native" "$profile" | tee "$out/native.stage.txt"
(
    cd "$native"
    mkdir probe
    cp "$repo/fixtures/text-ellipsis27/"{view,native_tests}.blood probe/
    printf '%s\n' 'Package { name:"preview",deps:[Dep{name:"ui",allow_ffi:true}] }' >probe/package.blood
    echo "Workspace { members:[$members,\"probe\"] }" >workspace.blood
    "$blood" --db "$out/native-db" test probe/native_tests.blood --engine native --show-output --timeout 60
) 2>&1 | tee "$out/native.log"
grep -Fq 'executed=1 passed=1 failed=0 skipped=0 refused=0' "$out/native.log"
if [[ -n $evidence ]]; then cp "$out/"{pin.txt,pristine.log,native.stage.txt,native.log} "$evidence/"; fi
