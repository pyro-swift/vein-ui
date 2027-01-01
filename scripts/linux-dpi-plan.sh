#!/bin/bash
# Stage only the exact pinned Linux source and exercise internal adapter arithmetic.
# --native intercepts protocol requests. --gpu also runs offscreen renderer readback.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
[[ $# == 1 || ( $# == 2 && ( $2 == --native || $2 == --gpu ) ) ]] || { echo "usage: $0 <Blood-v0.0.22-directory> [--native|--gpu]" >&2; exit 2; }
native=${2:-}
pin=$(cd "$1" && pwd)
source=0d07ddcf89721ce27cff19f8a346029fc0f28937
[[ $(git -C "$pin/source" rev-parse HEAD) == "$source" ]]
mkdir -p "$repo/build"
out=$(mktemp -d "$repo/build/linux-dpi-plan.XXXXXX")
printf 'Evidence directory: %s\n' "$out"
git -C "$pin/source" archive "$source" pkg/ui pkg/abi | tar -xf - -C "$out"
cd "$out"
prefix="$repo/patches/blood-v0.0.22-linux-dpi-plan"
[[ ! -e pkg/ui/linux/wayland_buffer_plan.h ]]
shasum -a 256 -c "$prefix.before.sha256"
GIT_CEILING_DIRECTORIES="$repo/build" git apply --check "$prefix.patch"
GIT_CEILING_DIRECTORIES="$repo/build" git apply "$prefix.patch"
shasum -a 256 -c "$prefix.before.sha256"
shasum -a 256 -c "$prefix.after.sha256"
shasum -a 256 "$prefix.patch"
adapter="$repo/patches/blood-v0.0.22-linux-dpi-native"
GIT_CEILING_DIRECTORIES="$repo/build" git apply --check "$adapter.patch"
GIT_CEILING_DIRECTORIES="$repo/build" git apply "$adapter.patch"
shasum -a 256 -c "$adapter.after.sha256"
shasum -a 256 "$adapter.patch"
zoom="$repo/patches/blood-v0.0.22-linux-dpi-zoom"
shasum -a 256 -c "$zoom.before.sha256"
GIT_CEILING_DIRECTORIES="$repo/build" git apply --check "$zoom.patch"
GIT_CEILING_DIRECTORIES="$repo/build" git apply "$zoom.patch"
shasum -a 256 -c "$zoom.after.sha256"
shasum -a 256 "$zoom.patch" "$repo/fixtures/linux-dpi/"*.c
compiler=${CC:-cc}
if [[ -n $native ]]; then compiler=${CC:-clang}; fi
"$compiler" --version | head -n 1
sanitizer=(-fsanitize=undefined)
if [[ -n $native ]]; then sanitizer+=(-fsanitize-trap=undefined); fi
"$compiler" -std=c11 -Wall -Wextra -Werror -Wconversion "${sanitizer[@]}" \
    -I pkg/ui/linux "$repo/fixtures/linux-dpi/wayland_buffer_plan.c" -lm -o plan
./plan
if [[ -n $native ]]; then
    [[ $(uname -s) == Linux ]] || { echo "BLOCKED: native lane requires Linux" >&2; exit 2; }
    # Supply private include directories explicitly, or use the installed pkg-config headers.
    flags=${VEIN_LINUX_CPPFLAGS:-}
    if [[ -z $flags ]]; then
        flags=$(pkg-config --cflags wayland-client xkbcommon xcb)
    fi
    read -r -a cppflags <<< "$flags"
    for file in shell_linux.c wayland_linux.c wgpu_linux.c; do
        "$compiler" -std=c23 -Wall -Wextra -Wshadow -Werror "${cppflags[@]}" -fsyntax-only "pkg/ui/linux/$file"
    done
    "$compiler" -std=c23 -Wall -Wextra -Wshadow -Werror -ffunction-sections -fdata-sections \
        -I . "${cppflags[@]}" "$repo/fixtures/linux-dpi/actual_wayland_plan.c" -Wl,--gc-sections -lm -lxkbcommon -o actual-plan
    ./actual-plan
fi
if [[ $native == --gpu ]]; then
    # Without headers the host silently builds its no-GPU stub.
    printf '#include "ui_linux.h"\n#if !UI_LINUX_HAS_WGPU\n#error --gpu requires wgpu-native headers\n#endif\n' |
        "$compiler" -std=c23 -I pkg/ui/linux "${cppflags[@]}" -x c -fsyntax-only -
    read -r -a textflags <<< "$(pkg-config --cflags --libs freetype2 harfbuzz fontconfig)"
    read -r -a gpulibs <<< "${VEIN_LINUX_WGPU_LIBS:--lwgpu_native}"
    "$compiler" -std=c23 -Wall -Wextra -Wshadow -Werror -I pkg/ui/linux "${cppflags[@]}" \
        "$repo/fixtures/linux-dpi/exact_gpu.c" pkg/ui/linux/{wgpu_linux,text_linux}.c \
        "${gpulibs[@]}" "${textflags[@]}" -lm -lpthread -o exact-gpu
    shasum -a 256 exact-gpu actual-plan
    ./exact-gpu
fi
