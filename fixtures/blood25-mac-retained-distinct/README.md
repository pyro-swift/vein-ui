# Retained distinct updates (#211)

Experimental opt-in after the exact Blood 0.0.25 #208 CPU current-paint stage. The stock pin, renderer and existing call sites are unchanged. No native renderer changes. Use the existing Runner and memory gauge.

`Runner.send_distinct` and `Runner.next_distinct` require an exact value model (`Copy + Eq`) whose equality covers all logical, visual and shell dependencies. Do not use them for stateful/ambient draw dependencies. The ordinary `send` and `next` retain their previous behavior. No-op dispatch returns the existing command sink before preparing a new declaration; changed model or queued effects follow the ordinary path. The timer shortcut is limited to shell Every/At, not input or lifecycle messages. Already pending engine work is not cancelled. A new logical model gets its own accepted native paint even when the pixel result would be the same. No old-paint promotion.

Apply `scripts/stage-blood25-mac-retained-distinct.sh "$ws"` to the verified #208 workspace. Copy the three fixture files into `cpu_runner_probe` (replace the existing fixture, do not duplicate its namespace), build `blood --all-errors build cpu_runner_probe.main -o noop-probe`, run `BLOOD_UI_MAC_CPU_RASTER=1 BLOOD_UI_CPU_INTERACTIVE=1 ./noop-probe` on an authorized owned window. For baseline use exact #208 without this overlay, replace both distinct calls with their ordinary versions and allow the direct RED assertion to continue to timer RED.

Fresh exact #208/overlay comparison, 420x260pt Retina 2x (840x520 backing), 1,000 direct callbacks and 1,000 independently counted shell timer callbacks:

| Actual host counters, additional | #208 ordinary | Distinct |
| --- | ---: | ---: |
| Direct accepted/painted/installed/context allocations | 1000 each | 0 each |
| Timer accepted/painted/installed/context allocations | 964 each | 0 each |

Direct context retirements 1000 vs 0. Nominal per-context backing 1,747,200 bytes; no claim about actual compositor copies. Fixture also verifies semantic-only binding replacement requires new paint, actual visual change and queued effect each require new paint, and existing same-paint stale replacement/fresh click/resize/hide checks. Native #208 stale-paint regression 1/1 and #207 stock Metal receipt regressions 2/2. Exact owned fixture exits 0; baseline deliberately exits 53 on timer churn. Scope: synthetic value model and CPU opt-in. The real mutable/scoped Aortask model is not migrated. Damage raster (#212), physical display and product qualification remain separate.
