#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 2 && $(uname -sm) == "Darwin arm64" ]] || {
    echo 'usage: line-geometry27.sh <0.0.27 pin> <static font directory> (arm64 Mac)' >&2
    exit 2
}
fixture="$repo/fixtures/line-geometry27"
fonts=$(cd "$2" && pwd -P)
(cd "$fonts" && shasum -a 256 -c "$fixture/SHA256SUMS")
source "$repo/scripts/prepare-blood27.sh" "$1"
blood27_workspace "$out/native" mac-font
(
    cd "$out/native"
    mkdir geometry
    cp "$fixture/native.blood" geometry/
    echo 'Package {name:"geometry",version:"0.1.0",entry:"geometry.main",caps:[.Stdio,.Env],deps:[Dep{name:"ui",allow_ffi:true}]}' >geometry/package.blood
    members=$(echo "$members" | sed 's|,"pkg/ui/app"||')
    echo "Workspace { members:[$members,\"geometry\"] }" >workspace.blood
    "$blood" --db "$out/db" load .
    "$blood" --db "$out/db" build geometry.main -o "$out/lines"
)
"$out/lines" "$fonts"/figtree-latin-{400,600}-normal.woff2 >"$out/metal.txt"
node "$fixture/browser.cjs" "$fonts" "$out/metal.txt" | tee "$out/geometry.tsv"
echo "Line evidence: $out"
