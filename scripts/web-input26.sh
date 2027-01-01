#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 ]] || { echo "usage: $0 <pin26>" >&2; exit 2; }
source "$repo/scripts/prepare-blood26-portable.sh" "$1"
fixture="$repo/fixtures/web-input26"
web="$out/web"
mkdir "$web"
mode=control
source "$repo/scripts/build-measured-preview26.sh"
for stage in backing-scale composition; do
    "$repo/scripts/stage-blood26-web-$stage.sh" "$web/ws" --font-set
done
cp "$web/ws/pkg/ui/web/js/"{abi,editor,trap,host,window,render}.js "$web/site/"
cp "$web/ws/pkg/ui/linux/shaders.wgsl.inc" "$web/site/ui.wgsl"
node "$repo/fixtures/web-composition26/pixels.cjs" "$web/site" >"$out/composition.json"
cp "$fixture/index.html" "$web/site/"
for phase in original composite-keys pointer-modifiers; do
    if [[ $phase != original ]]; then
        if [[ $phase == composite-keys ]]; then
            "$repo/scripts/test-stage-blood26-web-composite-keys.sh" "$web/ws" --font-set
        fi
        "$repo/scripts/stage-blood26-web-$phase.sh" "$web/ws" --font-set
        (cd "$web/ws/pkg/ui/web/js"; node abi_check.js; node window_render_test.js)
        cp "$web/ws/pkg/ui/web/js/host.js" "$web/site/"
    fi
    (cd "$web/site"; shasum -a 256 *) >"$out/$phase.sha256"
    node "$fixture/browser.cjs" "$web/site" "$phase" | tee "$out/$phase.jsonl"
done
for phase in original composite-keys pointer-modifiers; do
    grep -v '  host.js$' "$out/$phase.sha256" >"$out/$phase.common"
    cmp "$out/original.common" "$out/$phase.common"
    [[ $(wc -l <"$out/$phase.jsonl") -eq 2 ]]
done
