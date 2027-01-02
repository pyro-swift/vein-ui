#!/usr/bin/env bash
# Native execution of the existing Web semantic writer; no browser or GPU.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 ]] || { echo "usage: $0 <Blood-0.0.27-pin>" >&2; exit 2; }
source "$repo/scripts/prepare-blood27.sh" "$1"
profile=web-font-radio-group-wrapped-runs-passive-leaves-horizontal-reveal-heading-level
blood27_workspace "$out/probe" "$profile"
(
    cd "$out/probe"
    mkdir probe
    cp "$repo/fixtures/passive-list-boundary27/probe.blood" probe/
    echo 'Package {name:"preview",deps:[Dep{name:"ui",allow_ffi:true},Dep{name:"ui.web"}]}' >probe/package.blood
    echo "Workspace { members:[$members,\"pkg/ui/web\",\"probe\"] }" >workspace.blood
    "$blood" --db "$out/probe-db" test probe/probe.blood --engine native --show-output --timeout 60
) | tee "$out/passive-list.log"
grep -Fq 'executed=1 passed=1 failed=0 skipped=0 refused=0' "$out/passive-list.log"
echo "Passive list boundary evidence: $out"
