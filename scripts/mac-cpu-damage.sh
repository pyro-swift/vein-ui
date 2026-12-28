#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/prepare-mac-cpu-stage.sh"
"$repo/scripts/stage-blood25-mac-cpu-noop.sh" "$ws" >>stage.log
p="$ws/pkg/ui/mac"
f="$repo/fixtures/mac-cpu-damage"
# This experiment is only compiled into the fixture. Never install these
# hooks in a consumer workspace or alter native layer publication.
sed -i '' -e '/^static inline uint64_t ui_cpu_render/i\
#include "experiment.h"
' -e '/^    CGContextClearRect(c,CGRectMake(0,0,w,h));/i\
    begin_damage(s,c,scale,w,h,!qn\&\&!sn\&\&!cn);
' -e 's/a->byte_len\&\&!ui_cpu_text/a->byte_len\&\&replay_cell(a)\&\&!ui_cpu_text/' "$p/native_cpu_raster.h"
grep -q 'replay_cell(a)' "$p/native_cpu_raster.h"
xcrun clang -std=c23 -fobjc-arc -Wall -Wextra -Werror -O2 -I"$p" -I"$f" \
    "$f/probe.m" "$p/shell_mac.m" "$p/metal_mac.m" "$p/a11y_mac.m" \
    -framework Cocoa -framework Metal -framework QuartzCore -framework CoreText \
    -framework CoreGraphics -framework ImageIO -framework UniformTypeIdentifiers \
    -framework Carbon -framework CoreVideo -framework IOSurface -o damage
env -u BLOOD_UI_CPU_INTERACTIVE ./damage | tee damage.txt
python3 "$f/summarize.py" damage.txt
