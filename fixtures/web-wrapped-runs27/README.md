# Ordinary measured Web line expansion (#331, #175)

The original measured Web surface supplies font metrics and advances for
layout, then projects the full ordinary TextRun to the browser. The shared
Canvas text painter clips and paints that run once, even when layout has
reserved several lines. An explicit LF or a long word therefore need not
survive to paint. Both Canvas 2D and WebGPU use this label painter.

The optional `web-font-radio-group-wrapped-runs` profile extends
`web-font-radio-group`. After the existing suppression of text painted by
HTML inputs, expand only runs classified as wrapped by Blood. Reuse the
same HostText cursor, shaping probe, byte and cluster boundaries, pitch,
clip and scale machinery already used by the native expansion helper.
The expanded run count is in the returned header; the text plane and
semantic source remain unchanged. Reuse the surface's scratch run vector.
Drawable nonwrapped runs retain their original geometry, bytes and paint policy.
Expansion uses 8192 logical units per chunk. The run plane has the existing
u32 count limit; a 64-byte TextRun times that limit cannot be allocated
in Wasm32 memory. There is no smaller arbitrary run count or trap.
The legacy unmeasured entry and every existing profile remain unchanged.
Rollback selects the parent profile.

## Replay

From the repository root, use the [historical pin and toolchain](../../docs/blood27.md).
Set CHROME, PLAYWRIGHT_MODULE, WASM_CLANG and WASM_LD to installed local
executables/modules as needed.

```sh
scripts/web-blood27.sh "$pin27" --wrapped-runs
node fixtures/web-wrapped-runs27/browser.cjs "$out"
```

The two builds use the same declaration and registered Figtree 400
[font bytes](../font-roles26/fonts/SHA256SUMS). The gate compares the
browser modules, shader and page byte for byte and checks that both Wasm
modules have precisely the two existing measurement imports. A fixed
20pt untrimmed pitch is used for ordinary `text_box(.Fill,.Hug)`.
Resize 800 → 320 → 180 → 800 on each host. Each of three paragraphs has
a following ordinary control. Their accepted positions and stable ID
sequence must match between the parent and candidate and on restoration.
The test observes the renderer's actual Canvas calls and independent
screenshot pixel coverage for each uniquely colored paragraph. It checks
complete ordered text spans, per-line and bounding-box ink, plus actual
coverage near the final line's trailing edge. It is not OCR.

## Result

macOS arm64 26.5.2, Blood 0.0.27, Chrome 159.0.8154.113, DPR 1.
Both backends agreed. The parent Wasm SHA-256 was
`829f95a3f3313eaa591e10552aca5af4e19e123c0c394ad61c9664aaadd1ccc2`
and candidate was
`fc54c70e7af8eb342e3c5cf0901be0458254a98a29cfb78132ed9015e8f6ecae`.
Pristine controls: 49/49; repository invariants: 7/7.
A focused native expansion fixture with a scripted probe supplies 65,536
input runs (including a wrapped paragraph just before a sentinel suffix).
It verifies all 65,537 output runs in order, including both line spans
and the final sentinel, then exercises no-expansion reuse. Passed 1/1.
This is an expansion-helper test, not a stress test of a browser surface.
The candidate-only correction used the unchanged, hash-verified parent
site; all 48 browser observations reproduced byte for byte. All 24 parent and 24 candidate observations passed
their separate negative and positive expectations. At 180 logical units:

| Specimen | Accepted height (both) | Parent paint calls / ink height | Candidate paint calls / ink height |
|---|---:|---:|---:|
| Soft wrap | 80 | 1 / 10 | 4 / 73 |
| Hard break | 40 | 1 / 10 | 2 / 30 |
| Long word | 60 | 1 / 10 | 3 / 50 |

At 180 the available horizontal ink edge is 172. The parent attempted
565.516 for the soft line and 371.034 for the unbroken word. The candidate
uses at most 170.971 and 169.092 respectively and preserves OMEGA and
TAIL, with observed ink for their final lines. Both parent controls
already allocated the needed height. This is a paint projection defect,
not evidence of a width-allocation error. At 800 the single-line controls
retain their original ink heights and widths. See [observations](results.txt).

The test covers the bounded ordinary measured ASCII case. It does not
qualify rich styles, bidi/fallback metrics, multiline editable fields,
animated/zoomed or clipped text, multi-device density, native parity,
exhaustion of Wasm address space, or screen-reader announcements. Clipping of genuinely fixed
single-line text remains the existing policy. The engine's existing
height-to-size wrap classification is retained; this is not a new text
layout subsystem or completion of #175.

## Anchored panel (#331)

Use the same prerequisites as above. Set `out` to the printed evidence directory.
The browser rejects a build whose mode does not match.

```sh
scripts/web-blood27.sh "$pin27" --anchored-runs
node fixtures/web-wrapped-runs27/browser.cjs "$out" --anchored-runs
```

Clicking Go opens a 240 × 120 panel below an 80 × 24 trigger in a 320 × 420
surface. The only child is one unsplit Figtree 400 text box at 14 pt with
natural leading. A second click replaces `First\nSecond` with 25 W characters.
The fixture checks the accepted rectangles, actual paint spans and both
lines’ rightmost screenshot pixels, and saves each screenshot alongside
the sites.

Chrome 159 on arm64 macOS, DPR 1, reduced motion: Canvas 2D and WebGPU
agreed. The body was 224 × 34 throughout. The parent
`web-font-radio-group` painted the hard break on one line and clipped the
long word at x=232 instead of reaching x=343.75. Both opt-ins
(`web-font-radio-group-wrapped-runs` and its `-passive-leaves` descendant)
painted First and Second separately. The 16 + 9 W split had visible right
edges at x=223 and x=129, matching the expected bounds within one pixel.
No default profile changed.

A separate local offscreen Metal check (not part of this Web gate) used
the same declaration and font with `mac-font` at 1×. The measured and
accepted height was 33.60 pt. Both screenshots showed two ink bands and
the same right edges as Web. This does not establish physical display
or general cross-host font parity.
