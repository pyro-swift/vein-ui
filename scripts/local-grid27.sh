#!/usr/bin/env bash
# #299 direct View control. No Kit checkout or native window.
set -euo pipefail
[[ $# == 1 ]] || { echo "usage: $0 <Blood-0.0.27-pin>" >&2; exit 2; }
repo=$(cd "$(dirname "$0")/.." && pwd -P)
scratch=$(mktemp -d "${TMPDIR:-/tmp}/vein-grid27.XXXXXX")
scratch=$(cd "$scratch" && pwd -P)
trap 'rm -rf -- "$scratch"' EXIT
export TMPDIR="$scratch"
source "$repo/scripts/prepare-blood27.sh" "$1"
blood27_workspace "$out/portable" portable
fixture="$repo/fixtures/blood27-local-grid"
for pair in stock:explicit portable:explicit portable:planned; do
    (
        cd "$out/${pair%:*}"
        mkdir -p local_grid
        cp "$fixture"/*.blood local_grid/
        cp "$fixture/${pair#*:}.inc" local_grid/variant.blood
        expected=1
        if [[ $pair == portable:planned ]]; then
            cp "$fixture/actions.inc" local_grid/actions_tests.blood
            expected=3
        fi
        echo "Workspace { members:[$members,\"local_grid\"] }" > workspace.blood
        echo "$pair"
        "$blood" --db "$out/${pair%:*}-db" test local_grid/ --engine native --show-output --timeout 60 |
            tee "$out/$pair.log"
        grep -Fq "executed=$expected passed=$expected failed=0 skipped=0 refused=0" "$out/$pair.log"
    )
done
