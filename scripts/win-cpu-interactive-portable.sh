#!/usr/bin/env bash
# Portable verification for M5 (win-cpu-interactive):
#   1) Verifies clean patch stacking + SHA-256 manifests over pinned Blood v0.0.22 source
#   2) Builds fixtures/runner-cpu-interactive (native.c C23 + Blood build + stock check)
#   3) Runs Blood runner unit tests + ui_host_abi_gen parity check
#   4) Compiles and runs C11 wraparound/classification unit tests extracted from shell_win.c
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
pin_dir="${1:-${BLOOD_PIN_DIR:-}}"
if [[ -z "$pin_dir" ]]; then
  echo "usage: $0 <blood-pin-dir> (or set BLOOD_PIN_DIR)" >&2
  exit 2
fi

pin_src="$pin_dir/source"
if [[ -x "$pin_dir/bin/blood" ]]; then
  blood_bin="$pin_dir/bin/blood"
  std_store="$pin_dir/bin/std-store"
else
  blood_bin="$pin_dir/blood"
  std_store="$pin_dir/std-store"
fi

if [[ "$(git -C "$pin_src" rev-parse HEAD)" != "0d07ddcf89721ce27cff19f8a346029fc0f28937" ]]; then
  echo "unexpected Blood pin commit in $pin_src" >&2
  exit 1
fi

work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT

ws="$work/ws"
mkdir -p "$ws"
cp -R "$pin_src/pkg" "$ws/pkg"
cat > "$ws/workspace.blood" <<'EOF'
Workspace {
    members: ["pkg/**"]
}
EOF
cp "$pin_src/package.blood" "$ws/package.blood"

(
  cd "$ws"
  shasum -a 256 -c "$repo_root/patches/blood-v0.0.22-win-cpu-tracer.before.sha256"
  git apply --check "$repo_root/patches/blood-v0.0.22-win-cpu-tracer.patch"
  git apply "$repo_root/patches/blood-v0.0.22-win-cpu-tracer.patch"
  shasum -a 256 -c "$repo_root/patches/blood-v0.0.22-win-cpu-tracer.after.sha256"
)
"$repo_root/scripts/stage-live-resize.sh" "$ws"
"$repo_root/scripts/stage-win-cpu-interactive.sh" "$ws"

# Check C23 compilation of fixtures/runner-cpu-interactive/native.c and C11 timestamp/lifecycle logic from shell_win.c.
"${CC:-cc}" -std=c23 -O1 -Wall -Wextra -Werror -c "$repo_root/fixtures/runner-cpu-interactive/native.c" -o "$work/native.o"

python3 - "$ws/pkg/ui/win/shell_win.c" "$work/fencing_probe.c" <<'PY'
import pathlib, sys

src = pathlib.Path(sys.argv[1]).read_text()

def extract_fn(sig: str) -> str:
    start = src.index(sig)
    open_b = src.index("{", start)
    depth = 1
    i = open_b + 1
    while depth:
        depth += (src[i] == "{") - (src[i] == "}")
        i += 1
    return src[start:i]

probe = "\n".join([
    "#include <assert.h>",
    "#include <stdbool.h>",
    "#include <stdint.h>",
    "#include <string.h>",
    """
typedef struct { unsigned tail; } UiImeCommitQueue;
typedef struct {
    bool cpu_interactive, cpu_ime_composition_live;
    uint64_t cpu_input_gen, cpu_last_paint_seq, cpu_last_paint_geo, cpu_last_paint_w,
             cpu_last_paint_h, cpu_last_paint_scale_milli, cpu_last_paint_hwnd,
             cpu_last_paint_tid, cpu_ime_preedit_gen, cpu_ime_preedit_seq, cpu_ime_commit_seq[1];
    unsigned ime_preedit_len, pending_high_surrogate, last_mods;
    char ime_preedit[2];
    UiImeCommitQueue ime_commits;
} WinShell;
""",
    extract_fn("static void cpu_input_fence_locked("),
    extract_fn("static void cpu_input_revoke_locked("),
    "#define EV_TICK 1u",
    "#define EV_RESIZE 2u",
    "#define EV_QUIT 10u",
    "#define EV_MOVE 3u",
    "#define EV_DOWN 4u",
    "#define EV_UP 5u",
    "#define EV_KEY 7u",
    "#define EV_TEXT 8u",
    "#define EV_FOCUS 13u",
    "#define EV_BLUR 12u",
    "#define UI_EV_FOCUS EV_FOCUS",
    "#define UI_EV_BLUR EV_BLUR",
    "#define EV_PREEDIT 15u",
    "#define EV_COMMIT 16u",
    extract_fn("static inline bool cpu_input_after_ms("),
    extract_fn("static bool cpu_lifecycle_event("),
    extract_fn("static bool cpu_interactive_lifecycle_event("),
    """
int main(void) {
    WinShell s = { .cpu_interactive=true, .cpu_input_gen=9, .cpu_ime_composition_live=true,
                   .ime_preedit_len=1, .cpu_ime_commit_seq={42}, .ime_commits={1} };
    cpu_input_fence_locked(&s);
    assert(!s.cpu_input_gen && !s.cpu_ime_commit_seq[0] && !s.ime_commits.tail);
    assert(s.cpu_ime_composition_live && s.ime_preedit_len == 1);
    cpu_input_revoke_locked(&s);
    assert(!s.cpu_ime_composition_live && !s.ime_preedit_len);
    assert(!cpu_input_after_ms(100u, 100u));
    assert(cpu_input_after_ms(101u, 100u));
    assert(!cpu_input_after_ms(99u, 100u));
    // 32-bit GetTickCount wraparound checks
    assert(cpu_input_after_ms(5u, 0xFFFFFFF0u));
    assert(!cpu_input_after_ms(0xFFFFFFF0u, 5u));
    // Read-only lifecycle vs interactive lifecycle vs blocked events
    assert(cpu_lifecycle_event(EV_TICK));
    assert(cpu_lifecycle_event(EV_RESIZE));
    assert(cpu_lifecycle_event(EV_QUIT));
    assert(!cpu_lifecycle_event(EV_MOVE));
    assert(!cpu_lifecycle_event(EV_DOWN));
    assert(cpu_interactive_lifecycle_event(EV_TICK));
    assert(cpu_interactive_lifecycle_event(EV_RESIZE));
    assert(cpu_interactive_lifecycle_event(EV_QUIT));
    assert(!cpu_interactive_lifecycle_event(EV_MOVE));
    assert(cpu_interactive_lifecycle_event(UI_EV_FOCUS));
    assert(cpu_interactive_lifecycle_event(UI_EV_BLUR));
    assert(!cpu_interactive_lifecycle_event(EV_TEXT));
    assert(!cpu_interactive_lifecycle_event(EV_PREEDIT));
    assert(!cpu_interactive_lifecycle_event(EV_COMMIT));
    return 0;
}
""",
])
pathlib.Path(sys.argv[2]).write_text(probe)
PY
"${CC:-cc}" -std=c11 -O1 -Wall -Wextra -Werror "$work/fencing_probe.c" -o "$work/fencing_probe"
"$work/fencing_probe"

# Build fixture and run Blood tests with isolated caches.
cp -R "$repo_root/fixtures/runner-cpu-interactive" "$ws/pkg/runner_cpu_interactive"
cp -R "$repo_root/fixtures/runner-cpu-live-resize" "$ws/pkg/runner_cpu_live_resize"
export BLOOD_STD_STORE="$std_store"
export BLOOD_NO_VERDICT_CACHE=1
export BLOOD_OBJ_CACHE="$work/obj-cache"
export BLOOD_PKG_CACHE="$work/pkg-cache"

(
  cd "$ws/pkg/runner_cpu_interactive"
  "$blood_bin" build -o "$work/runner_cpu_interactive"
)
CPU_INTERACTIVE_PHASE=stock "$work/runner_cpu_interactive"

(
  cd "$ws"
  "$blood_bin" test pkg/runner_cpu_live_resize/portable_tests.blood
  "$blood_bin" test pkg/ui/app/runner_tests.blood pkg/ui/app/runner_internal_tests.blood
  "$blood_bin" test 'ui.window_host_tests.ui_host_abi_gen.h matches @derive(abi.C) byte-for-byte and all 59 WindowHost symbols pass C23 ABI and export checks'
)

echo "Portable interactive CPU verification PASSED."
