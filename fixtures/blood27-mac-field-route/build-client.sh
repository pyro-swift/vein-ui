#!/usr/bin/env bash
# Compile the headless NSTextInputClient witness against the current staged workspace.
set -euo pipefail
fixture=$(cd "$(dirname "$0")" && pwd -P)
xcrun clang -std=c23 -fobjc-arc -DUI_METAL_TEST -Wall -Wextra -Werror -Ipkg/ui/mac -Ipkg/ui \
    "$fixture/unmark-tests.m" pkg/ui/mac/{shell_mac,metal_mac,a11y_mac}.m \
    -framework Cocoa -framework Metal -framework QuartzCore -framework CoreText \
    -framework ImageIO -framework UniformTypeIdentifiers -framework Carbon \
    -framework CoreVideo -framework IOSurface "$@"
