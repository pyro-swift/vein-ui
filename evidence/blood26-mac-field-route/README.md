# E01 field replay · #285

The [original readings](measurements.txt) used uninstrumented release binaries. The [live excerpts](live.txt) come from separate, instrumented development builds of the same two profiles. See the [decision and limits](../../docs/mac-field-route26.md). No shipping stage uses these probes.

## Captured input

The original external8.swift SHA-256 in the release record also matches the producer used for both development logs. With paths abbreviated, the release command was `/usr/bin/swift -module-cache-path "$work/swift-modules" ../external8.swift "$outline/kit-consumer" "$ordinary/kit-consumer" 2>../external8.stderr`. The development runs passed one executable at a time, outline first. Each trial launched a fresh child. VoiceOver was off.

After 1.3 s the producer checked the Process monitor exam window. Five Tab pairs (key code 48, 230 ms after each) reached Search jobs. For each initial delay (0 then 145 ms), the waits were 320, 120 and 550 ms. For each wait it tried the supplied profiles in order. Before every character it checked the child's focused AXTextField and description. Each character of `Worker 0` had one CGEvent down/up pair with its UTF-16 payload, virtual codes 13, 31, 15, 40, 14, 15, 49, 29 and Shift only for W. It waited after **every** pair, then another 750 ms before reading the focused AXValue. Offsets are elapsed ms at send start, rounded down.

## Repeat on an authorized Mac

Use a dedicated interactive session with existing accessibility and event posting access. Run serially without other input. The [replay producer](replay.swift) preserves the sequence above but replaces the original AX tree walk and profile detection with a staged source check. It sleeps between posts and limits printed values to known fixture strings. These timing differences and the logging itself can shift overlap. A complete run can miss the failure. Treat a failed setup or lost focus as an incomplete trial.

From a clean [Kit 988963f checkout](https://github.com/pyro-swift/vein-ui-kit/tree/988963fca5bcb37c344c8054b242c60fccb51373), use Bash and [local inputs](https://github.com/pyro-swift/vein-ui-kit/blob/988963fca5bcb37c344c8054b242c60fccb51373/docs/source-release.md#local-inputs). Set `VEIN` to the absolute checkout containing this evidence and the locked commit 8723690. Set `BLOOD_PIN` to the verified Blood 0.0.26 directory. Keep TMPDIR outside Git.

```bash
set -eu
proof="$VEIN/evidence/blood26-mac-field-route"
work=$(mktemp -d)
unset BLOOD_UI_MAC_CPU_RASTER BLOOD_UI_CPU_INTERACTIVE VEIN_TRACE_ACCEPTED_FRAME
stage_e01() {
  packages/vein/verify.sh "$VEIN" "$BLOOD_PIN" "$1" examples/window-process-exam kit_window_process_exam > "$work/$2.log" || return 1
  sed -n 's/^Evidence directory: //p' "$work/$2.log"
}
outline=$(stage_e01 --kit-window-mac-outline outline)
ordinary=$(stage_e01 --kit-window-mac ordinary)
test -n "$outline" && test -n "$ordinary" || exit 1
/usr/bin/swift -module-cache-path "$work/swift-cache" "$proof/replay.swift" "$outline" "$ordinary" > "$work/release.log"
```

For the development comparison, use new copies only. The recorded workspaces included the [Kit replay's test files and manifest edits](https://github.com/pyro-swift/vein-ui-kit/blob/988963fca5bcb37c344c8054b242c60fccb51373/tests/window-process-ax-mac/run.sh#L42-L56). The entry below runs the live 1 Hz consumer. It does not call the tick-zero test. The [logging diff](trace.patch) reproduces the three changed files. Release builds strip Blood `dbg` calls.

```bash
trace_e01() (
  out="$work/$2"
  mkdir "$out"
  cp -R "$1/ws" "$1/toolchain" "$out/"
  root="$out/ws/kit_window_root"
  cp tests/window-process-ax-mac/{probe.blood,observer.m,posts.h} "$root/"
  sed -i '' -e 's/symbols:\[/symbols:["kit_ax_process",/' \
    -e 's/c_sources:\["chrome.m"\]/c_sources:["chrome.m","observer.m"]/' "$root/package.blood"
  export BLOOD_STD_STORE="$out/toolchain/std-store" BLOOD_NO_VERDICT_CACHE=1
  export BLOOD_OBJ_CACHE="$out/obj-cache" BLOOD_PKG_CACHE="$out/pkg-cache"
  export XDG_CACHE_HOME="$out/cache" TMPDIR="$out/tmp/" CLANG_MODULE_CACHE_PATH="$out/cc-cache"
  mkdir -p "$TMPDIR"
  cd "$out/ws"
  shasum -a 256 -c "$VEIN/patches/blood-v0.0.26-mac-receipts.after.sha256"
  git apply "$proof/trace.patch"
  "$out/toolchain/blood" --db "$out/db" build --dev kit_window_root.main -o "$out/kit-consumer"
)
trace_e01 "$outline" outline
trace_e01 "$ordinary" ordinary
for profile in outline ordinary; do
  /usr/bin/swift -module-cache-path "$work/swift-cache" "$proof/replay.swift" "$work/$profile" > "$work/$profile/run.log" 2>&1
done
```

Expect six result lines per profile. For each child, compare the seven non-composed, accepted one-byte INSERT timestamps to the ordered kind 16 ROUTE or DENY timestamps. Compare each FIFO POP's length and r flag in order. Check the six routed kind 7 events (Tabs and Space), EDIT count, final QUERY and AX read. A denial with a POP and no corresponding edit is a loss even if presentation subsequently succeeds. Discard the temporary copies after review.
