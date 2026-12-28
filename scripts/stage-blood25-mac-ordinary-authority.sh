#!/bin/bash
# Opt-in diagnostic stage only. Requires exact pristine Blood v0.0.25 plus
# the separately verified #205 glyph + icon workarounds.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
[[ $# == 1 || ($# == 2 && $2 == --after-portable) ]] || { echo "usage: $0 <staged Blood workspace, after #205>" >&2; exit 2; }
cd "$1"
trap 'printf "%s\n" "Stage failed; discard this disposable workspace." >&2' ERR
# Verify the complete #205 final postimage before applying any carry.
shasum -a 256 -c "$repo/patches/blood-v0.0.25-mac-shared-icons.after.sha256"
export GIT_CEILING_DIRECTORIES="$(dirname "$PWD")"
stages=(composite mac-receipts mac-runner-receipts)
if [[ ${2:-} == --after-portable ]]; then
    # Composite was applied before the common layout stages. Verify the
    # composed postimage, not the no-longer-current composite-only digests.
    shasum -a 256 -c "$repo/patches/blood-v0.0.25-portable.after.sha256"
    stages=(mac-receipts mac-runner-receipts)
fi
for name in "${stages[@]}"; do
    patch="$repo/patches/blood-v0.0.25-$name"
    shasum -a 256 -c "$patch.before.sha256"
    git apply --check "$patch.patch"
    git apply "$patch.patch"
    shasum -a 256 -c "$patch.after.sha256"
    shasum -a 256 "$patch.patch"
done
