# Resource gauge ledger (#140)

## Current coverage

| #140 acceptance | Evidence and remaining boundary |
| --- | --- |
| Bounded ownership and lifecycle | Portable ledger tests cover stale, duplicate, overflow and multiple owners. Mac CPU window tracks acquire/retire through five phases; Linux mapping and scratch have native owner counts. |
| Size by resource | Mac headless Metal reads actual atlas, staging, instance buffers, uploaded image and target allocations; text-key capacity and retained references are counted. An [owned chart fixture](../evidence/chart-owner-gauge-140/README.md) measures selected retained vectors and CPU encoded frame capacity. Complete retained-scene and opaque text-cache bytes remain unmeasured. |
| In-flight ownership | The [Mac offscreen probe](../evidence/resource-gauges-mac-140/flights22/README.md) counts submissions and Metal completions before slot release. Peak in-flight count is independent of GPU residency. |
| Reproducibility and cost | Three portable enabled/disabled pairs and three Mac Metal pairs. Exact fixture timing, own-process RSS/footprint, backing dimensions and scale are recorded. The chart fixture also compares three enabled/disabled pairs with matching cumulative heap allocations. This does not benchmark a paced Aortask session. |
| Other backends | [Linux maps and scratch](../evidence/resource-gauges-native-140/README.md) and [Windows fixture results](../evidence/m1-124-142/README.md) are narrower than a cross-platform production attribution claim. GPU residency and physical presentation are not inferred on any backend. |

[Mac owner measurements and raw records](../evidence/resource-gauges-mac-140/README.md)
cover the v0.0.22 fixture, not the v0.0.25 application. Chart-consumer attribution is now usable for a matched fixed-geometry comparison; this is not a native upload or whole-platform residency proof. For a product workload,
measure the retained scene and submission buffers beside CPU/layout timing on
the same revision and backend; do not estimate a missing category from RSS.
#140 remains open.

## Per-window residency scheduling (#141)

Feed the scheduler monotonic dispatch times from a single window lifetime.
An older tick cannot authorize a reclaim after a newer busy observation.
The untimed host suspend and resume wrappers use zero for visibility changes
and the synchronous hidden tick. These calls preserve the last observed
time. Never treat zero as a delayed timer callback. Repeated notifications
for an unchanged visibility state advance the clock without rearming a trim. A delayed restore older
than the most recent hidden observation cannot reopen the window.

The [portable tests](../fixtures/resource-gauges/gauge_tests.blood) exercise
100 two-window cycles with scaled timestamps, resize and GPU deferral,
stale activity and duplicate notifications. The counters describe policy
decisions. Only the native owner can verify release or measure footprint.
Visible-idle trim stays disabled by default pending matched measurements.

## Portable ledger

The first slice is an opt-in, allocation-free observation of the existing
bounded `ResourcePool` and `SurfaceLifecycle`. It does not create, retire, or
release resources, change the default render path, or confer a displayed
receipt. Each ledger pins one pool ID and the supplied operational window ID
and native host handle. Conflicting pool binding, host handle, generations
and regressed surface epoch are refused. A record
has fixed fields and no history allocation or global registry.

Use `ResourceGaugeLedger.open(pool, surface)` with an operational surface.
Observe through `ledger.observe(pool, surface, .Live)` at named checkpoints;
`.Idle` is a caller's workload label (not measured frame cadence), `.Hidden`
requires Hidden/Suspended lifecycle state, `.Restored` follows a hidden
checkpoint exactly once and requires Ready, and `.Closed` requires Closed
with cleared native handle and generations. A close with
residual resources is recorded with `closed_balanced=false`; no reset or
unconditional device release is performed. Opening before the first
admitted submission is permitted for a startup diagnostic, but the supplied
window label is provisional: `pool_window_bound=false`. Multiple callers
can label an unbound pool, and those labels are not native identity proof.
Only after the existing pool binds its first logical submitted stamp does
`pool_window_bound=true` attest that the pool's logical window matches the
observer; an observer with a conflicting window is then refused. This is
not display authority, and cannot detect spoofed lifecycle copies or reuse
of identical external tokens. A replaced host handle needs a new observer.
Every accepted record has a
monotonic sequence. Rejects do not advance it. Use the pool and lifecycle
already owned by native resource bridges, not copies of device objects from
unrelated windows.

## Accounting boundary

| Gauge | Meaning |
| --- | --- |
| Image, external texture, canvas surface | Bounded logical RGBA8 byte estimates split by active and retired-pending leases |
| In-flight count | Number of logical resource flights, *not* additional bytes |
| Allocated/reclaimed total | Existing ownership counts, not OS allocator calls or newly overflow-checked cumulative counters |
| Closed balance | No active/pending/flight entries and equal reported cumulative counters |
| Scene/text/glyph/atlas/backing/software allocations | Uninstrumented: unavailable in this slice |
| GPU allocated/resident, UMA, RSS/private/physical footprint | Separate measurement domains; never infer or add to logical estimates |

No additional GPU release is introduced. A logical completion/drop and
logical zero balance are **not** proof of driver allocation release; including
exceptional submission failure, existing resource/presentation authority
must be handled independently. Host-cache and driver-owned categories need
separate allocation/retirement receipts before full #140 qualification.

## Reproduce the bounded baseline

`scripts/resource-gauges.sh <Blood-v0.0.26-pin>` verifies release checksums,
stages exact source, runs portable tests, and builds a synthetic lease/surface
fixture. No window, GPU context, UI interaction, scanout, process census or
unrelated-process sampling. The fixture uses three small logical leases,
a synthetic confirmed receipt, and five lifecycle checkpoints. The native
compiled tests check actual pool ownership boundaries, pending submission
and stale owners. The fixture runs 100,000 cycles per arm and alternates
three enabled/disabled pairs. It checks zero additional observer heap
allocations; disclose elapsed times as noisy diagnostic data rather than
claiming a production performance budget. The separate Python helper
observes only its single child via process CPU and peak RSS, not native phase
memory or physical footprint. A numerical result is retained for failed
trials without copying unvalidated child output. The source manifest and
binary hash pin each trial.

The first slice is a portable proof only. Renderer/scene/text/OS-resident
category instrumentation, per-phase native attribution, actual dimensions/DPI
and frame cadence still require separate owned native fixtures. Physical #20
and full #140 qualification remain BLOCKED. No trim policy or renderer
change belongs in this slice.

## Wayland client backing mappings (second, native-boundary slice)

The internal `WcOwner` in `host_linux/native/wayland_content_commit.h`
can now opt into a caller-owned `WcMappingGauge` before its first successful
mapping. It binds the exact host/window/device/layer identity and two
existing backing slots; the owner thread remains the only mutator. Each
successful client `mmap` receives a monotonic nonzero allocation token,
including temporary mappings whose subsequent shm buffer setup fails.
Release updates the ledger only after successful `munmap`, at the actual
failure/cancel/reclaim/after-disconnect boundaries. A duplicate, stale
owner/token, wrong size, or overflow is refused by the accounting reducer;
an accounting failure marks the gauge unavailable rather than changing
mapping or presentation authority. If unmap fails, retain the last known
bytes and mark unavailable; do not claim zero or a balanced close. No
native owner teardown/proxy semantics change. The caller's external ledger
survives the owner reset and records whether close was balanced.

The numeric fields are requested client mapping lengths, peak overlapping
mapping lengths, and acquired/released mapping counts. They are bounded by
two 16 MiB slots; these are not page-rounded virtual size, unique physical
pages, RSS, private memory, compositor retention or GPU residency. They
must not be added to the logical ResourcePool estimates, since memory
could overlap. No global registry, sampling timer or additional heap
allocation is introduced. Disabled mode uses the same actual map/unmap
calls without ledger mutation. The allocation tokens are diagnostics, not
permission to unmap any other process, window or backing.

`scripts/wayland-mapping-gauge.sh` runs a portable C witness using actual
private file-backed `mmap`/`munmap`, exact same mapping helpers, and two
independent owner identities. The deterministic reducer cases cover stale
owner/slot tokens, duplicate/wrong-size release, overflow, bound slots,
failed mapping/unmap and close with residual unavailable accounting.
On an already-authorized Linux fixture host, the existing private Weston
runner accepts `--mapping-gauge` to record the exact mapped bytes before
and after final display disconnect, with bound counts and failed receipts
preserved. The portable test alone does not qualify Wayland. The later native
Linux report linked above covers maps and scratch on headless Weston. Scene/text/glyph/atlas and other
host allocations, native GPU leases/residency, hide/restore, process memory,
phase cadence and full #140/#20 qualification remain outstanding. This is
an opt-in private fixture-owner seam, not a production Linux shell.
