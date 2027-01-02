#!/usr/bin/env bash
# One shared consumer against the old declaration and three distinct native routing families.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 3 && $(uname -sm) == 'Darwin arm64' ]] || {
    echo 'usage: native-roving-tab27.sh <Blood-0.0.27-pin> <pinned D3D11 renderer> <new evidence directory> (arm64 Mac)' >&2; exit 2;
}
pin=$1
renderer=$(cd "$2" && pwd -P)
evidence="$(cd "$(dirname "$3")" && pwd -P)/$(basename "$3")"
mkdir "$evidence"
scratch=$(mktemp -d "${TMPDIR:-/tmp}/vein-native-roving.XXXXXX")
trap 'rm -rf "$scratch"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
export TMPDIR="$scratch" PYTHONDONTWRITEBYTECODE=1
source "$repo/scripts/prepare-blood27.sh" "$pin"
cp "$out/"{pin.txt,pristine.log} "$evidence/"
members=$(echo "$members" | sed 's|,"pkg/ui/app"||')
fixture="$repo/fixtures/native-roving-tab27/consumer.blood"
probe() {
    local tree=$1
    mkdir "$tree/probe"
    cp "$fixture" "$tree/probe/"
    printf '%s\n' 'Package {name:"native_roving_tab27",deps:[Dep{name:"ui",allow_ffi:true}]}' >"$tree/probe/package.blood"
    echo "Workspace { members:[$members,\"probe\"] }" >"$tree/workspace.blood"
}
tree="$out/baseline"
blood27_workspace "$tree" portable-polite-notice-declaration
probe "$tree"
set +e
(cd "$tree" && "$blood" --db "$out/baseline-db" test probe/consumer.blood --engine native --show-output --timeout 60) >"$evidence/baseline.log" 2>&1
red=$?
set -e
printf '%s\n' "$red" >"$evidence/baseline.exit"
[[ $red != 0 ]]
grep -Fq 'no method `.describe_roving_tab`' "$evidence/baseline.log"
grep -Fq 'executed=0 passed=0 failed=0 skipped=0 refused=2' "$evidence/baseline.log"
rm -rf "$tree" "$out/baseline-db"
# Every successor must round-trip through the official source stager. Only
# the three distinct native routing families are executed here.
python3 -B - "$repo/patches/blood-v0.0.27-profiles.json" <<'PY' >"$out/profiles.txt"
import json,sys
profiles=json.load(open(sys.argv[1]))['profiles']
for name,p in profiles.items():
    if name.endswith('-roving-tab') and not name.startswith('web'):
        print(p['base'],name)
PY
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
    python3 -B "$repo/scripts/stage-blood27.py" "$tree" "$leaf" --from "$prior" | tee -a "$evidence/profiles.log"
    case "$leaf" in
        portable-roving-tab|mac-field-roving-tab|mac-outline-field-roving-tab)
            probe "$tree"
            if [[ "$leaf" == mac-field-roving-tab ]]; then
                cp -R "$repo/fixtures/hidden-action-reveal27" "$tree/reveal"
                echo "Workspace { members:[$members,\"probe\",\"reveal\"] }" >"$tree/workspace.blood"
            fi
            (cd "$tree" && "$blood" --db "$out/native-db" test probe/consumer.blood --engine native --show-output --timeout 60) 2>&1 | tee "$evidence/$leaf.log"
            grep -Fq 'executed=1 passed=1 failed=0 skipped=0 refused=0' "$evidence/$leaf.log"
            if [[ "$leaf" == mac-field-roving-tab ]]; then
                (cd "$tree" && "$blood" --db "$out/native-db" test \
                    'hidden_action_reveal27.Keyboard reaches an initially clipped then wholly hidden append action' \
                    'hidden_action_reveal27.Hidden press does not enter initial or wrapping traversal' \
                    'hidden_action_reveal27.Wholly clipped ordinary action reveals both scroll ancestors before focus and exit' \
                    'hidden_action_reveal27.Nested impossible or disabled ordinary action cannot steal focus or scroll' \
                    --engine native --show-output --timeout 60) 2>&1 | tee "$evidence/hidden-reveal.log"
                grep -Fq 'executed=4 passed=4 failed=0 skipped=0 refused=0' "$evidence/hidden-reveal.log"
            fi
            rm -rf "$out/native-db"
            ;;
    esac
    rm -rf "$tree"
done <"$out/profiles.txt"
[[ $(grep -c '^Blood 0.0.27 profile=' "$evidence/profiles.log") == 11 ]]
