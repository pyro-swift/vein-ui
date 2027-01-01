# Public-window list replay (#320 and #324)

Run from the Vein root with Python 3.9 or newer. No dependency on the component library, the release host lanes, or Rust for the Blood build.

```sh
cd fixtures/list320
python3 -m unittest
python3 trace.py export > /tmp/list320.json
python3 trace.py expected > /tmp/list320-reference.json
python3 trace.py check < observed.json
cd ../..
```

The SHA-256 digest covers the sorted compact ASCII JSON before adding the digest field. Version 1 is `6ad33d6c00ba4aeecebf3d1103fab82efccfac6762a56ca25551393b57d05dcc`. Use LF-independent canonical bytes without a terminal newline. The reference describes the schema. Feeding it back checks parser behavior only. Collect independent observations before comparing performance.

Rows use one-based keys 1 through 10,000, height 24 logical points, no overscan, Arial regular 14, black on white. The marker is `>` for the selected key and `-` otherwise. Labels use two spaces before Value. The viewport starts at 720×480. Trace times are scheduled milliseconds relative to a settled open window. Preserve actual timestamps separately. Select row 3 initially. Idle from 2 to 7 seconds, update all visible values at seconds 8 through 12, then advance through six offsets, two resizes and one final offset. Select key 9999 before hiding and restoring the same window. Hidden checkpoints have null visible bounds and empty labels. The selected key persists offscreen. A visible marker alone cannot prove offscreen ownership.

The Windows harness can consume the exported JSON without importing any Mac code. The generated stage tuples in `build.steps()` represent (rows skipped, visible count, selected key, value). `write_blood_steps(sample, steps())` writes the corresponding Blood constants. Check all scheduled points in order. Dropping the third update or repeating stale labels fails even when the terminal selection agrees.

## macOS

Use clean Git checkouts at the revisions in [the report](../../evidence/list320/README.md). Build outside the repository. The compiler needs its adjacent sealed standard store. Each Rust binary has its own Cargo directory seeded with the corresponding upstream lockfile. The upstream manifests are unmodified.

```sh
out=$(mktemp -d)
python3 fixtures/list320/build.py blood "$blood_source" "$out" --compiler "$head_bin/blood"
python3 fixtures/list320/build.py rune "$rune_source" "$out"
python3 fixtures/list320/build.py gpui "$gpui_source" "$out"
scripts/run-mac-onscreen-gates.sh "$out" --list320
```

The serial gate needs Screen Recording access, ImageMagick 7, an unobstructed 2× display and foreground access throughout. It prints a fresh output directory. The observer captures only the launched window. No global clicks or refresh settings change. The linked test driver accepts pipe commands only when launched by the gate. It posts native row clicks at x=160 and y=60 or y=444 for the final selection. All clients inset rows by 96 points horizontally. GPUI requests a 512-point outer height on this Mac to get 480 points of content. Verify the recorded content size on other machines.

These are stepped, click-driven viewport changes, not trackpad momentum or a throughput test. The clients generate only the visible labels from the same key range. No 10k backing allocation is assumed. Each application owns its state and advances on release. The final advance requires the correct clicked key. Hide and restore use AppKit window ordering. The observer verifies presence, dimensions and process activation, samples resource counters, and captures pixels after settling. Report failures even if other trials succeed.

The gate rejects incomplete rounds, absent metadata, unmatched client sizes or backends, deviations over 100 ms from the schedule, and missing or unchanged client images for required changes. It also rejects within-program hash differences across rounds pending investigation. Review every distinct list image against the exported checkpoints before interpreting costs. Image differences alone cannot validate text. Compare within-program hashes across rounds and inspect every mismatch. Re-run `python3 fixtures/list320/report.py "$trial_directory"` to recompute the raw record. An observer success alone never qualifies displayed identity or physical timing.
