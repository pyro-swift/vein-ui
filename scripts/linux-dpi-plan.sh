#!/bin/bash
# Exercise the pinned Linux DPI adapter. --x11 adds a private Xvfb display.
# --native intercepts protocol requests. --gpu also runs offscreen renderer readback.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
[[ $# == 1 || ( $# == 2 && ( $2 == --native || $2 == --gpu || $2 == --x11 || $2 == --strict-x11 || $2 == --weston || $2 == --sway ) ) ]] || { echo "usage: $0 <Blood-v0.0.22-directory> [--native|--gpu|--x11|--strict-x11|--weston|--sway]" >&2; exit 2; }
native=${2:-}
pin=$(cd "$1" && pwd)
source=0d07ddcf89721ce27cff19f8a346029fc0f28937
[[ $(git -C "$pin/source" rev-parse HEAD) == "$source" ]]
mkdir -p "$repo/build"
out=$(mktemp -d "$repo/build/linux-dpi-plan.XXXXXX")
printf 'Evidence directory: %s\n' "$out"
git -C "$pin/source" archive "$source" pkg/ui pkg/abi | tar -xf - -C "$out"
cd "$out"
"$repo/scripts/stage-linux-dpi.sh" "$out" "$native"
if [[ $native == --strict-x11 || $native == --weston || $native == --sway ]]; then
    cd host
    if [[ $native == --strict-x11 ]]; then native=--x11; fi
fi
compiler=${CC:-cc}
if [[ -n $native ]]; then compiler=${CC:-clang}; fi
"$compiler" --version | head -n 1
sanitizer=(-fsanitize=undefined)
if [[ -n $native ]]; then sanitizer+=(-fsanitize-trap=undefined); fi
"$compiler" -std=c11 -Wall -Wextra -Werror -Wconversion "${sanitizer[@]}" \
    -I pkg/ui/linux "$repo/fixtures/linux-dpi/wayland_buffer_plan.c" -lm -o plan
./plan
"$compiler" -std=c11 -Wall -Wextra -Werror -Wconversion "${sanitizer[@]}" \
    -I pkg/ui/linux "$repo/fixtures/linux-dpi/x11_density.c" -o x11-density
./x11-density
if [[ -n $native ]]; then
    [[ $(uname -s) == Linux ]] || { echo "BLOCKED: native lane requires Linux" >&2; exit 2; }
    # Supply private include directories explicitly, or use the installed pkg-config headers.
    flags=${VEIN_LINUX_CPPFLAGS:-}
    if [[ -z $flags ]]; then
        flags=$(pkg-config --cflags wayland-client xkbcommon xcb)
    fi
    read -r -a cppflags <<< "$flags"
    for file in shell_linux.c wayland_linux.c x11_linux.c wgpu_linux.c; do
        "$compiler" -std=c23 -Wall -Wextra -Wshadow -Werror "${cppflags[@]}" -fsyntax-only "pkg/ui/linux/$file"
    done
    "$compiler" -std=c23 -Wall -Wextra -Wshadow -Werror -ffunction-sections -fdata-sections \
        -I . "${cppflags[@]}" "$repo/fixtures/linux-dpi/actual_wayland_plan.c" -Wl,--gc-sections -lm -lxkbcommon -o actual-plan
    ./actual-plan
fi
if [[ $native == --gpu || $native == --x11 || $native == --weston || $native == --sway ]]; then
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
if [[ $native == --x11 ]]; then
    read -r -a xlibs <<< "$(pkg-config --libs xcb xcb-randr xkbcommon wayland-client)"
    "$compiler" -std=c23 -Wall -Wextra -Wshadow -Werror -I . "${cppflags[@]}" \
        "$repo/fixtures/linux-dpi/x11_live.c" pkg/ui/linux/{protocols,wgpu,text}_linux.c \
        "${gpulibs[@]}" "${textflags[@]}" "${xlibs[@]}" -lm -lpthread -o x11-live
    shasum -a 256 x11-live
    env -u WAYLAND_DISPLAY -u DISPLAY xvfb-run -a -s "-screen 0 1024x768x24 -nolisten tcp" env VEIN_DISPOSABLE_XVFB=1 ./x11-live
fi
if [[ $native == --weston || $native == --sway ]]; then
    read -r -a libs <<< "$(pkg-config --libs xcb xcb-randr xkbcommon wayland-client)"
    "$compiler" -std=c23 -Wall -Wextra -Wshadow -Werror -I . "${cppflags[@]}" \
        "$repo/fixtures/linux-dpi/wayland_live.c" pkg/ui/linux/{protocols,wgpu,text}_linux.c \
        "${gpulibs[@]}" "${textflags[@]}" "${libs[@]}" -lm -lpthread -o wayland-live
    if [[ $native == --sway ]]; then
        bash "$repo/fixtures/linux-dpi/run-sway.sh"
        exit 0
    fi
    unset DISPLAY WAYLAND_SOCKET
    weston --version
    XDG_RUNTIME_DIR=$(mktemp -d /tmp/vein-weston.XXXXXX)
    export XDG_RUNTIME_DIR
    export WAYLAND_DISPLAY=vein-test
    weston --backend=headless --renderer=pixman --no-config --socket="$WAYLAND_DISPLAY" \
        --width=1024 --height=768 --scale=2 --idle-time=0 >weston.log 2>&1 &
    server=$!
    trap 'kill "$server" 2>/dev/null || true; wait "$server" || true; rmdir "$XDG_RUNTIME_DIR" || true' EXIT
    for i in {1..100}; do
        [[ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ]] && break
        sleep .05
    done
    [[ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ]] || { tail -20 weston.log; exit 1; }
    VEIN_DISPOSABLE_WESTON=1 WAYLAND_DEBUG=client timeout 30 ./wayland-live 2>wire.log || { tail -15 wire.log; exit 1; }
    grep -E 'create_buffer|set_buffer_scale|fractional_scale|\.attach\(|\.ack_configure\(' wire.log | tail -25
fi
