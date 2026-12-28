# Blood v0.0.25 Mac atlas upload workaround

Tracks [Vein #201](https://github.com/pyro-swift/vein-ui/issues/201) and [#204](https://github.com/pyro-swift/vein-ui/issues/204); reference upstream [Blood #5989](https://github.com/anomalyco/blood/issues/5989). The two patch files are independently reviewable against official Blood `v0.0.25` (`427981f4d5a53da52eaa1f70b75170bd23c2de46`). This is an explicit separate source stage, not a new Vein/Kit/Aortask engine pin, and does not change the existing v0.0.22 default. Delete each workaround when its upstream equivalent is released and the corresponding native regression passes against that release; #204 remains open until then. The icon overlay’s preimage is the glyph overlay’s postimage. If upstream ships only the glyph fix, rebase and retest the remaining icon overlay against that release before deleting the glyph overlay.

## What and why

Small glyph atlas uploads use a blit encoder even when no previous GPU submission can still sample the atlas. The first patch selects Shared atlas storage on unified-memory macOS and acquires every remaining existing inflight permit without waiting. It clears a new/reset atlas before CPU writes and leaves the ordered GPU path unchanged upon contention. No runtime flag, public API, or background worker. Discrete memory and iOS keep their original path.

The second patch reuses that same permit gate for existing Shared icon atlases only when no growth copy is pending. A pending previous atlas or unavailable permit uses the same ordered GPU copy/upload path. It changes neither atlas budgets nor growth policy.

## Measured impact

The exact v0.0.25 synthetic native workload was 320×160 pt at 2× scale, six seconds idle and 12 live updates at 1 Hz, fresh retained children. The measurement-only selector compared the same binary before and after each change; the production patches have no selector. This is a renderer experiment, not an application release or physical screen qualification.

| Metric | Glyph before | Glyph after | Icon before (glyph fixed) | Icon after |
|---|---:|---:|---:|---:|
| Physical footprint p95 (MiB) | 273.329 | 165.751 | 274.829 | 170.032 |
| RSS p95 (MiB) | 27.688 | 31.375 | 45.453 | 45.094 |
| CPU (% one logical core) | 0.106 | 0.106 | 0.278 | 0.245 |
| Upload blit encoders | 10 | 0 | 13 | 0 |
| Rendered frames / drops | 14 / 0 | 14 / 0 | 13 / 0 | 13 / 0 |

The rectangle-only control remains ~160 MiB. The follow-up icon-churn comparison isolated ~112 MiB additional footprint with the glyph fix already active. The measured glyph and icon staging rings each hold at most 768 KiB with 7,436 and 20,736 bytes used at peak respectively; no new speculative staging or atlas sizing policy is justified. The 4 MiB Shared monochrome atlas mapping is consistent with the ~3.7 MiB RSS tradeoff in the glyph test. See `measurements.json` and the two synthetic scene sources.

## Verification and reproduction

In a disposable exact Blood v0.0.25 source checkout, using its official compiler and a private database:

```sh
/path/to/vein-ui/scripts/stage-blood25-mac-shared-glyphs.sh "$PWD"
blood test pkg/ui/mac_smoke_tests.blood
# 9/9 passed; exact Private/Shared RGBA, contention, reset, color, large glyphs.
/path/to/vein-ui/scripts/stage-blood25-mac-shared-icons.sh "$PWD"
blood test pkg/ui/mac_smoke_tests.blood
# 9/9 passed; additionally exact icon pixels, busy permit, actual growth and recovery.
blood check pkg/ui/
blood lint pkg/ui/mac_smoke_tests.blood
BASE_REF=427981f4d5a53da52eaa1f70b75170bd23c2de46 tools/kaizen-check --strict
```

Both patch stages reject wrong preimages/reapplication; the icon patch refuses an unpatched glyph baseline. The focused native smoke tests passed on Apple Silicon; checks and touched-owner lint passed; broad `pkg/ui/` lint reported warnings/advice in unchanged files. No discrete hardware or upstream CI claim. To reproduce the synthetic comparison, use `scene/` as an isolated Blood consumer for text and `icon_probe.m` with the native `pkg/ui/mac` sources and standard Mac smoke framework list for text/icon churn. Fresh binaries from the respective unpatched/patched source trees can compare physical footprint and RSS separately; the recorded pair used scratch-only instrumentation for exact encoder counts.

The upstream repository requests issue submissions rather than outside pull requests. This AI-assisted patch and native evidence are available for their review; the human submitter should review every line before external submission.
