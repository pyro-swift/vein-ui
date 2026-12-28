# #211 ordinary Runner no-op gate

On macOS arm64 run `scripts/run-mac-onscreen-gates.sh <blood25-pin> --cpu-invalidation`.
The pin contains the tagged source clone in `source/` and the release archive.
This opt-in experiment extends #208 at Vein 5264d06. The default .22 pin is unchanged.
Apply `scripts/stage-blood25-mac-cpu-noop.sh` only after the #208 stage.

The same 420×260 window uses one wake and Runner turn per iteration. In phases
2–5 every send advances the model's sample counter. The fixture checks final
retained RGBA pixel digests outside the loop. The native host and renderer
entry counters are injected only in the two measured builds.

| Phase | Input | Native submits before → after |
|---|---|---|
| 0 | Empty launch and 10 idle turns | 1 → 1 (startup) |
| 1 | Static text and 10 idle turns | 0 → 0 |
| 2 | 1,000 identical declarations | 1,000 → 0 |
| 3 | 10 changed labels | 10 → 10 |
| 4 | 10 decorative semantic toggles | 10 → 10 |
| 5 | 10 deliberately refused glass frames and identical recoveries | 20 → 20 (10 installed) |

See [baseline](baseline.txt) and [candidate](candidate.txt) for actual calls,
accepted context allocations, layer paints and installs. Uninstrumented
authority regression passed 1/1, followed by the owned AppKit test
`CPU_OWNED_CURRENT_PAINT_OK routes=1 presses=1 stale_replacement_rejected=1 fresh_replacement=1 resize_hide_retired=1`.

The shortcut keeps the admitted paint and discards the redundant draft.
It requires an exact command and text comparison (up to 1 MiB per window),
current native generation, installed image, geometry and scale. The renderer
supports built-in fonts only. Failure to retain a comparison packet falls back
to full rendering. Actions, editors, semantic marks, overlays and unknown
bindings also render fully because generic messages have no equality contract.
This measures passive content on the interactive CPU stage. It does not
qualify a complete interactive table, external accessibility, GPU presentation
or compositor memory. Neither sampling nor the logical rebuild is throttled.
