#!/bin/bash
# Run from the staged directory, never connect to a user's compositor.
set -euo pipefail
unset DISPLAY WAYLAND_SOCKET WAYLAND_DISPLAY SWAYSOCK I3SOCK
XDG_RUNTIME_DIR=$(mktemp -d /tmp/vein-sway.XXXXXX)
export XDG_RUNTIME_DIR
sway --version
printf '%s\n' 'xwayland disable' 'output HEADLESS-1 mode 1920x1080 scale 1.25' \
    'default_border none' 'for_window [title="^DPI$"] floating enable, border none' >sway.conf
WLR_BACKENDS=headless WLR_HEADLESS_OUTPUTS=1 WLR_RENDERER=pixman sway -c "$PWD/sway.conf" >sway.log 2>&1 &
server=$!
trap 'kill "$server" 2>/dev/null || true; wait "$server" || true; rmdir "$XDG_RUNTIME_DIR" || true' EXIT
for i in {1..100}; do
    for socket in "$XDG_RUNTIME_DIR"/sway-ipc.*.sock; do
        [[ -S $socket ]] && export SWAYSOCK="$socket"
    done
    for display in "$XDG_RUNTIME_DIR"/wayland-*; do
        [[ -S $display ]] && export WAYLAND_DISPLAY="${display##*/}"
    done
    [[ -n ${SWAYSOCK:-} && -n ${WAYLAND_DISPLAY:-} ]] && break
    sleep .05
done
[[ -n ${SWAYSOCK:-} && -n ${WAYLAND_DISPLAY:-} ]] || { tail -20 sway.log; exit 1; }
VEIN_DISPOSABLE_SWAY=1 WAYLAND_DEBUG=client timeout 45 ./wayland-live 2>wire.log || { grep -E "fractional_scale|preferred_scale|target=|set_destination|Assertion|TREE|assert failed" wire.log | tail -18; tail -4 wire.log; exit 1; }
grep "^TREE" wire.log || true
grep -E 'preferred_scale|\.enter[(]|\.leave[(]|create_buffer|set_destination|\.ack_configure\(' wire.log | tail -90
