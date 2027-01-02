#!/usr/bin/env bash
# The two changed files are host-only. Verify exact source and reuse the
# qualified historical ABI 2 field site instead of recompiling its fixture.
set -euo pipefail
repo=$(cd "$(dirname "$0")/../.." && pwd -P)
[[ $# == 4 ]] || { echo "usage: $0 staged-parent-workspace historical-fixed-field-site site-sha256 empty-output-directory" >&2; exit 2; }
source=$(cd "$1" && pwd -P)
site=$(cd "$2" && pwd -P)
manifest=$(cd "$(dirname "$3")" && pwd -P)/$(basename "$3")
out=$(cd "$4" && pwd -P)
[[ -z $(ls -A "$out") ]]
base=web-font-radio-group-wrapped-runs-passive-leaves-horizontal-reveal-heading-level-reading-list
fixed="$base-caret-narrowing"
(cd "$site" && shasum -a 256 -c "$manifest")
(cd "$site" && shasum -a 256 *) >"$out/site.sha256"
cmp "$manifest" "$out/site.sha256"
echo "36a1db418dc0e80a94df344accb9cf730e5f2c5bae811421eb54c1ee58f761b3  $site/surface.wasm" | shasum -a 256 -c -
mkdir -p "$out/source/pkg"
cp -R "$source/pkg/ui" "$out/source/pkg/"
python3 -B "$repo/scripts/stage-blood27.py" "$out/source" "$fixed" --from "$base"
diff -r -x editor.js -x host.js "$source/pkg/ui" "$out/source/pkg/ui"
cp -R "$site" "$out/parent"
for f in abi.js window.js host.js; do cp "$source/pkg/ui/web/js/$f" "$out/parent/"; done
for f in editor.js render.js trap.js; do cmp "$source/pkg/ui/web/js/$f" "$out/parent/$f"; done
diff -r -x abi.js -x window.js -x host.js "$site" "$out/parent"
cp -R "$out/parent" "$out/candidate"
for f in editor.js host.js; do cp "$out/source/pkg/ui/web/js/$f" "$out/candidate/"; done
diff -r -x editor.js -x host.js "$out/parent" "$out/candidate"
for lane in parent candidate; do
  (cd "$out/$lane" && shasum -a 256 *) >"$out/$lane.sha256"
done
