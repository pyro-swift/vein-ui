#!/usr/bin/env bash
# The reveal patch is JS-only; verify staged inputs, then reuse each exact Wasm.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 || ( $# == 2 && $2 == --passive-leaves ) ]] || { echo "usage: $0 evidence-directory [--passive-leaves]" >&2; exit 2; }
out=$(cd "$1" && pwd -P)
lanes=(baseline current)
if [[ ${2:-} == --passive-leaves ]]; then lanes=(current); fi
for lane in "${lanes[@]}"; do
    profile=stock
    fixed=web-field-horizontal-reveal
    if [[ $lane == current ]]; then
        profile=web-font-radio-group-wrapped-runs-passive-leaves-field-presentation-disabled-progress-separator
        if [[ ${2:-} == --passive-leaves ]]; then profile=web-font-radio-group-wrapped-runs-passive-leaves; fi
        fixed="$profile-horizontal-reveal"
    fi
    (cd "$out/$lane" && shasum -a 256 -c "../$lane.sha256")
    stage="$out/$lane-reveal-source"
    mkdir -p "$stage/pkg"
    cp -R "$out/$lane-build/pkg/ui" "$stage/pkg/"
    python3 -B "$repo/scripts/stage-blood27.py" "$stage" "$fixed" --from "$profile"
    [[ $(find "$stage/pkg/ui" -name editor.js | wc -l | tr -d ' ') == 1 ]]
    [[ $(find "$out/$lane-build/pkg/ui" -name editor.js | wc -l | tr -d ' ') == 1 ]]
    diff -r -x editor.js "$out/$lane-build/pkg/ui" "$stage/pkg/ui"
    dest="$out/$lane-fixed"
    test ! -e "$dest"
    cp -R "$out/$lane" "$dest"
    cp "$stage/pkg/ui/web/js/editor.js" "$dest/"
    diff -r -x editor.js "$out/$lane" "$dest"
    (cd "$dest" && shasum -a 256 *) >"$dest.sha256"
done
