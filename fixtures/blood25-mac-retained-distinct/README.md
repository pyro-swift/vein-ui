# Retained distinct updates (#211)

Experimental opt-in after the exact Blood 0.0.25 #208 CPU current-paint
stage. The stock pin, renderer and existing call sites are unchanged.
No native renderer changes. Uses the existing Runner and memory gauge.

`Runner.send_distinct` and `Runner.next_distinct` require an exact
`Copy + Eq` value model whose equality covers all logical, visual and
shell dependencies. All relevant model mutations must occur through
Runner dispatch or be followed by explicit invalidation. External or
ambient draw dependencies are not covered by model equality; use
ordinary `send` and `next` for such applications. This is not a general
optimization for large mutable models.

An unchanged dispatch with no effects returns the existing command sink
before preparing a new declaration. A changed model or queued effect
follows the ordinary path. The timer shortcut is limited to shell
Every/At, not input or lifecycle messages. Already pending engine work
is not cancelled. A changed logical model still needs its own accepted
native paint, even if its intended visual appearance is unchanged.
No old-paint promotion.

## Reproduction

Prepare two disposable workspaces using the exact #208 CPU stage and
official Blood release compiler/std-store, as documented in the
[#208 fixture](../blood25-mac-cpu-current-paint/). Include the fixture
workspace member `cpu_runner_probe`. Set `repo` to this checkout and
`ws` to the candidate workspace; `base` is the otherwise identical
unmodified #208 workspace.

```sh
"$repo/scripts/stage-blood25-mac-retained-distinct.sh" "$ws"
for stage in "$ws" "$base"; do
    cp "$repo/fixtures/blood25-mac-retained-distinct/"{package.blood,main.blood,owned_input.m} \
        "$stage/cpu_runner_probe/"
done

# For RED use ordinary dispatch; retain the direct counters, but continue to
# the timer assertion so a single run witnesses both kinds of churn.
python3 - "$base/cpu_runner_probe/main.blood" <<'PY'
from pathlib import Path
import sys
p = Path(sys.argv[1])
s = p.read_text().replace(".send_distinct(", ".send(").replace(".next_distinct(", ".next(")
needle = "    if after[0]!=before[0] || after[2]!=before[2] || after[8]!=before[8] || after[12]!=before[12] {return 34u8}"
assert s.count(needle) == 1
p.write_text(s.replace(needle, "    // baseline deliberately continues to timer"))
PY

# In separate native owned-window runs, using the verified compiler/std-store:
cd "$base"
BLOOD_NO_VERDICT_CACHE=1 blood --all-errors build cpu_runner_probe.main -o noop-red
BLOOD_UI_MAC_CPU_RASTER=1 BLOOD_UI_CPU_INTERACTIVE=1 ./noop-red
# Expected exit 53, after printing both baseline counters.

cd "$ws"
BLOOD_NO_VERDICT_CACHE=1 blood --all-errors build cpu_runner_probe.main -o noop-green
BLOOD_UI_MAC_CPU_RASTER=1 BLOOD_UI_CPU_INTERACTIVE=1 ./noop-green
# Expected exit 0.
```

Run native windows serially and only with owned-window authorization.
Stage failures require discarding the disposable workspace. Timer paint
counts in the baseline can vary with ordinary coalescing; the accepted
callback count and zero candidate churn are the invariant.

## Native evidence

Fresh exact #208/overlay comparison, 420×260pt Retina 2× (840×520
backing), 1,000 direct callbacks and 1,000 independently counted shell
timer callbacks:

| Additional native counters | #208 ordinary | Distinct |
| --- | ---: | ---: |
| Direct accepted/painted/installed/context allocations | 1000 each | 0 each |
| Timer accepted/painted/installed/context allocations | 963 each | 0 each |

Direct context retirements 1000 vs 0. Nominal per-context backing
1,747,200 bytes; no claim about independent physical/compositor copies.

Exact final fixtures verify delivery of the changed Every update and the
At callback’s queued effect, with a combined positive accepted-paint delta.
The semantic binding toggle pair advances paint; the first toggle is not
independently isolated from the preceding timer arm. Visual changes and
an unchanged direct update with a queued effect also advance paint. Ordinary next_distinct input/lifecycle
checks reject same-paint stale replacement, accept a fresh click and
retire authority on resize/hide. Baseline exits 53; candidate exits 0.
Existing #208 native stale-paint regression 1/1 and #207 stock Metal
receipt regressions 2/2 passed with the identical overlay bytes.

SHA256 (final comparison artifacts):

- Overlay patch: `af83bb798a970587b891576e649c5d71cffc693b68b3f1ed464858283849a058`
- RED transformed main: `21eae9579c25addb625987f771445f19d221ef142a39e621bfb9686a8ddf5990`
- RED binary: `3332caa88d428f9c77de0b5d100210ad71c0b5454833599357edfc6921226ada`
- GREEN main: `8a0aec12be1ef2d187864d6354295e4bc0d7cfeb766aedfee9328ca979826f91`
- GREEN binary: `0dc9928ae724a55afc43deb10f8570fccaa8c55d9b3c2e44f4579c23856ceae5`

Scope: synthetic value model and CPU opt-in. An unchanged no-effect
At callback, broader lifecycle cases, independent pixel comparisons,
damage raster (#212), physical display and product qualification are
still open. The real mutable/scoped Aortask model is not migrated.
