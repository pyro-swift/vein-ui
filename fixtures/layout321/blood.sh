#!/bin/bash
set -euo pipefail
source=$(cd "$1" && pwd)
bin=$(cd "$2" && pwd)
test "$(git -C "$source" rev-parse HEAD)" = 5efea40fba346e8f81540ba851b9c5e12fbde042
out=$(mktemp -d)
trap 'rm -rf -- "$out"' EXIT
mkdir -p "$out/ws/sample"
git -C "$source" archive HEAD pkg/{ui,abi,color,gpu,motion,verify} | tar -xf - -C "$out/ws"
cp "$(dirname "$0")"/{layout321_tests,package}.blood "$out/ws/sample/"
here=$(cd "$(dirname "$0")" && pwd)
cd "$out/ws"
echo 'Workspace { members: ["sample","pkg/ui","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/ui/tokens","pkg/abi","pkg/color","pkg/motion","pkg/gpu","pkg/verify"] }' > workspace.blood
export BLOOD_STD_STORE="$bin/std-store" BLOOD_OBJ_CACHE="$out/obj" BLOOD_PKG_CACHE="$out/packages"
shasum -a 256 "$bin/blood" "$bin/std-store/sysroot.k2" >&2
"$bin/blood" --db "$out/db" test --show-output sample/layout321_tests.blood 2>&1 | python3 "$here/blood.py"
