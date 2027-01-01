#!/usr/bin/env bash
set -euo pipefail
ui=${1:?staged pkg/ui directory}
out=${2:?test output directory}
src=$(cd "$(dirname "$0")" && pwd)
shell="$ui/win/shell_win.c"
grep -E '^#define (EV_[A-Z_]+|INBOX_CAP) ' "$shell" > "$out/inbox_constants.inc"
sed -n '/^static void input_revoke_locked(/,/^}/p; /^static uint64_t input_generation_locked(/,/^}/p; /^static bool input_evict_locked(/,/^}/p; /^static bool push_core_locked(/,/^}/p; /^static void inbox_drop_resize_locked(/,/^}/p' "$shell" > "$out/inbox_locked.inc"
for name in authority inbox; do
    "${CC:-clang}" -std=c11 -Wall -Wextra -Werror -I "$ui" -I "$ui/win" -I "$out" \
        "$src/${name}_test.c" -o "$out/$name"
    "$out/$name"
done
