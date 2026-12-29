#!/bin/bash
# Verify safe opt-in staging and refusal before tracked files can change.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 ]] || { echo "usage: $0 <triangle-staged-Blood-v0.0.26-workspace>" >&2; exit 2; }
pin=$(cd "$1" && pwd -P)
unset GIT_CEILING_DIRECTORIES GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR GIT_INDEX_FILE
export GIT_DISCOVERY_ACROSS_FILESYSTEM=1
scratch=$(mktemp -d /tmp/vein-web-text-stage.XXXXXX)
trap 'rm -rf "$scratch"' EXIT
paths=(pkg/ui/host/text.blood pkg/ui/step.blood pkg/ui/web/surface.blood pkg/ui/web/package.blood pkg/ui/web/js/window.js pkg/ui/web/js/render.js pkg/ui/web/js/window_render_test.js)
archive() { mkdir -p "$1"; tar -C "$pin" -cf - "${paths[@]}" | tar -xf - -C "$1"; }
stage="$repo/scripts/stage-blood26-web-measured-text.sh"
archive "$scratch/good"
"$stage" "$scratch/good"
archive "$scratch/bad"
printf '\n' >>"$scratch/bad/pkg/ui/web/js/render.js"
(cd "$scratch/bad" && shasum -a 256 "${paths[@]}") >"$scratch/before"
if "$stage" "$scratch/bad"; then echo 'accepted changed preimage' >&2; exit 1; fi
(cd "$scratch/bad" && shasum -a 256 "${paths[@]}") >"$scratch/after"
cmp "$scratch/before" "$scratch/after"
mkdir -p "$scratch/repo"
git -C "$scratch/repo" init -q
nested="$scratch/repo/fixtures/nested"
archive "$nested"
git -C "$scratch/repo" add .
git -C "$scratch/repo" status --porcelain >"$scratch/status-before"
(cd "$nested" && shasum -a 256 "${paths[@]}") >"$scratch/before"
# An inherited ceiling or separate Git directory must not hide the true ancestor.
if GIT_CEILING_DIRECTORIES="$scratch/repo/fixtures" GIT_DIR="$scratch/good/.git" "$stage" "$nested"; then
    echo 'accepted nested Git worktree' >&2; exit 1
fi
(cd "$nested" && shasum -a 256 "${paths[@]}") >"$scratch/after"
git -C "$scratch/repo" status --porcelain >"$scratch/status-after"
cmp "$scratch/before" "$scratch/after"
cmp "$scratch/status-before" "$scratch/status-after"
echo 'PASS exact disposable stage, tampered preimage refusal and nested tracked-file refusal'
