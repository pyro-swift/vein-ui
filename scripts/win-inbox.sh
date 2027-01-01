#!/usr/bin/env bash
# Compile the locked Windows queue producers on a POSIX build host.
set -euo pipefail
[[ $# == 1 ]] || { echo "usage: $0 <Blood-v0.0.22-directory>" >&2; exit 2; }
repo=$(cd "$(dirname "$0")/.." && pwd -P)
rev=0d07ddcf89721ce27cff19f8a346029fc0f28937
[[ $(git -C "$1/source" rev-parse HEAD) == "$rev" ]]
out=$(mktemp -d "${TMPDIR:-/tmp}/vein-inbox.XXXXXX")
trap 'rm -rf "$out"' EXIT
export GIT_CEILING_DIRECTORIES="$(dirname "$out")"
git -C "$1/source" archive "$rev" pkg/ui pkg/abi pkg/verify | tar -xf - -C "$out"
for stage in constraint-flow overlay-anchors planned-grid composite-semantics environment live-resize win-host win-uia-ime; do
    "$repo/scripts/stage-$stage.sh" "$out"
done
bash "$repo/fixtures/win-input-authority/check-inbox.sh" "$out/pkg/ui" "$out"
