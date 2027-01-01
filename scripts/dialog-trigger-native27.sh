#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 2 && $(uname -sm) == 'Darwin arm64' ]] || { echo "usage: $0 <Blood-0.0.27-pin> <new evidence directory>" >&2; exit 2; }
evidence="$(cd "$(dirname "$2")" && pwd -P)/$(basename "$2")"
mkdir "$evidence"
scratch=$(mktemp -d "${TMPDIR:-/tmp}/vein-dialog-native.XXXXXX")
trap 'rm -rf "$scratch"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
export TMPDIR="$scratch" PYTHONDONTWRITEBYTECODE=1
source "$repo/scripts/prepare-blood27.sh" "$1"
cp "$out/pin.txt" "$out/pristine.log" "$evidence/"
fixture="$repo/fixtures/dialog-trigger27"
parent=mac-field-focus-roles-input-anchor-flow-action-reveal-groups-hidden-action-reveal-preferred-fit-declared-text-ellipsis-direct-outside-composed-action-reveal
for kind in baseline typed; do
    profile="$parent"; [[ $kind != typed ]] || profile="$parent-dialog-trigger"
    blood27_workspace "$out/$kind" "$profile" | tee "$evidence/$kind.stage.txt"
    (
        cd "$out/$kind"
        mkdir pkg/preview
        cp "$fixture/"{model,native_tests}.blood pkg/preview/
        if [[ $kind == typed ]]; then
            cp "$fixture/typed_trigger.blood" pkg/preview/
            python3 -B "$fixture/prepare_typed.py" pkg/preview --nonmodal
        fi
        shasum -a 256 pkg/preview/*.blood >"$evidence/$kind.source.sha256"
        echo 'Package {name:"preview",deps:[Dep{name:"ui",allow_ffi:true},Dep{name:"ui.authority"}]}' >pkg/preview/package.blood
        member_list=$(echo "$members" | sed 's|,"pkg/ui/app"||')
        echo "Workspace { members:[$member_list,\"pkg/preview\"] }" >workspace.blood
        set +e
        "$blood" --db "$out/$kind-db" test pkg/preview/native_tests.blood --engine native --show-output --timeout 45 >"$evidence/$kind.log" 2>&1
        rc=$?
        set -e
        cat "$evidence/$kind.log"
        if [[ $kind == baseline ]]; then
            [[ $rc == 1 ]]
            grep -Fq 'executed=2 passed=1 failed=1 skipped=0 refused=0' "$evidence/$kind.log"
            line=$(grep -n 'assert scene.control(anchor_a()).is_none()' pkg/preview/native_tests.blood | cut -d: -f1)
            grep -Fq "(pkg/preview/native_tests.blood:$line)" "$evidence/$kind.log"
        else
            [[ $rc == 0 ]]
            grep -Fq 'executed=2 passed=2 failed=0 skipped=0 refused=0' "$evidence/$kind.log"
            grep -Fq 'mode=0 native labels=' "$evidence/$kind.log"
            grep -Fq 'mode=2 native labels=' "$evidence/$kind.log"
        fi
    )
done
