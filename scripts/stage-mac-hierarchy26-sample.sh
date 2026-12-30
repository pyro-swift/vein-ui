#!/usr/bin/env bash
# Stage the hierarchy sample in the caller's disposable Blood workspace.
set -euo pipefail
fixture=$(cd "$(dirname "$0")/../fixtures/blood26-mac-hierarchy" && pwd -P)
sample=$1
metadata=$2
echo 'Workspace { members:["pkg/ui","pkg/ui/app","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/ui/tokens","pkg/abi","pkg/color","pkg/gpu","pkg/motion","pkg/verify","sample"] }' >workspace.blood
mkdir -p sample
cp "$fixture/package.blood" "$fixture/keyboard.h" "$sample/observer.m" sample/
cp "$fixture/$metadata.blood" sample/metadata.blood
if [[ $metadata == stock ]]; then
    cp "$sample/main.blood" sample/
else
    sed 's/ui.WindowHost, Observer/ui.WindowHost, ui.MacReceiptHost, Observer/g' "$sample/main.blood" >sample/main.blood
fi
