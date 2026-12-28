# Native task table: partial

Local Apple Silicon, macOS 26.5.2, Blood 0.0.22, on top of Vein
`09f4619`. The fixture owns its window and generates all data. No
process names, records, or counters from a running task manager are used.

Run `scripts/mac-inspector.sh <blood-0.0.22-pin> --task-table`. It must
return zero and print `TABLE_144_OK` to pass. [Last native
run](native.txt): **exit 52**. Do not close #144.

| Check | Result |
| --- | --- |
| Five columns; posted window wheel; bounded width change; native narrow resize to 520×300 pt; group collapse/expand | Passed before the failing tick |
| Stable PID/birth selection on reorder; stale action rejection; one collection Tab stop; scoped arrow/Home/End/PageUp/PageDown | Passed before the failing tick |
| Confirmed index, sort, expansion; known zero vs unavailable I/O | Passed before the failing tick |
| Three successive dataset replacements at 1 Hz with a displayed receipt per update | Failed on tick 1 |
| Portable dropped-frame replay and zero-based-coordinate rejection | Passed |
| VoiceOver, physical input, Windows and Linux, Aortask resource budgets | Not tested here |

The representative window was 720×300 pt at 2× backing scale. The table
used 700×180 pt, 20 pt rows, 40 pt overscan and the pinned host font.
The declared row cap is 32. The wide sample realized 15 rows (75 cell slots),
102 semantic nodes, 14 quads, 62 text runs and 1,346 bytes of spoken labels.
The bounded realization is not an O(1) claim about source replacement.

The owned fixture's live OS ledger sample was 134,299,648 bytes RSS, not
physical footprint or GPU residency. At the first one-second tick, rebuilding
the 100k source/index took 4.81 ms. A further 13.16 ms elapsed through the
terminal **dropped** receipt. That is not presented frame time. Twelve other
frames in this replay were promoted. An independent foreground rerun produced
the same first-tick failure; the host's terminal status was 2 with flags 0.
The test intentionally does not manufacture a display timestamp or retry a
dropped sampling tick as if it were the original frame.

The broader `scripts/keyed-collection.sh` run executed 283 tests before its
fail-fast stop; 282 passed, including all 22 keyed and all 27 identity tests.
The remaining `ui.Style` size assertion (456 vs 424 bytes) also fails on
unmodified `09f4619`. No size guard was changed. Mac inspector's five
existing fixture tests and repository invariants passed.
