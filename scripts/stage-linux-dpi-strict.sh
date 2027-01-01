#!/bin/bash
# Compose verified DPI and receipt trees only in a disposable DPI workspace.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
cd "${1:?staged DPI workspace}"
export GIT_CEILING_DIRECTORIES="$repo/build"
mkdir host
cp -R base/pkg host/
for stage in constraint-flow overlay-anchors planned-grid composite-semantics environment linux-host linux-ime-atspi; do
    "$repo/scripts/stage-$stage.sh" "$PWD/host"
done
for file in shell_linux.{c,h} ui_linux.h wayland_linux.c x11_linux.c wgpu_linux.c; do
    path=pkg/ui/linux/$file
    rc=0
    git merge-file -p -L host -L base -L dpi "host/$path" "base/$path" "$path" > "$path.merged" || rc=$?
    case $file in
        shell_linux.c|x11_linux.c|wayland_linux.c) [[ $rc == 1 ]] ;;
        *) [[ $rc == 0 ]] ;;
    esac
    mv "$path.merged" "host/$path"
done
cp pkg/ui/linux/{wayland_buffer_plan,x11_global_dpi}.h host/pkg/ui/linux/
cp pkg/ui/linux/protocols/{fractional-scale-v1,viewporter}-* host/pkg/ui/linux/protocols/
cd host
prefix="$repo/patches/blood-v0.0.22-linux-dpi-strict"
shasum -a 256 -c "$prefix.before.sha256"
git apply --check "$prefix.patch"
git apply "$prefix.patch"
shasum -a 256 -c "$prefix.after.sha256"
bash "$repo/fixtures/linux-presentation/check-staged-receipt.sh" "$PWD"
