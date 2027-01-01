# Paint Submission, Frame Pacing, and Retained Animation (`#16`)

## Overview

Ticket `#16` builds on `#6` (`engine/geometry.blood`) and `#27` (`engine/presented.blood`, `host_mac/receipt.blood`) to formalize Vein UI's frame-pacing contract, retained animation clock stepping, idle/hidden disarming, and reduced-motion policy without inventing a second RHI or retained tree.

## Portability Invariant

`engine/pacing.blood` (`vein_ui_engine`) is 100% WASM-portable (`wasm32-unknown-unknown`, `BLOOD_STD_STORE=0`), referencing only `ui.Scene`, `ui.MotionPref`, `ui.FrameWork`, `ui.authority`, and `PresentedSnapshot`, with zero `ui.Window`, `ui.WindowHost`, `ui.MacReceiptHost`, or macOS symbols.

---

## 1. Frame Pacing & Scheduling Contract (`engine/pacing.blood`)

- **`MotionPolicy`**:
  - `.Full` (`MotionPref.Full`): position/geometry, fade/color, and scroll transitions animate smoothly on Blood's closed-form spring tracks.
  - `.ReducedSnapGeometry` (`MotionPref.Reduced`): geometry transitions (`X`/`Y`/size/`Radius`/`Border`) snap in one step while fade (`Alpha`/`Red`/`Green`/`Blue`/`FillAlpha`) and scroll remain smoothly animated.
  - `.InstantSnapAll` (`MotionPref.Instant`): all transitions snap in a single step.
- **`PacingDecision` & `Tree.frame_schedule()`**:
  - `.Idle`: no pending frame work, no active animation tracks, and no pending timer (`should_disarm() == true`). Host must disarm its display link and submit zero redraws.
  - `.Hidden`: `Environment.visible == false` (`should_disarm() == true`). Motion is paused/snapped, `wants_frame_now()` is `false`, `next_deadline_ns()` is `.None`, and zero redraws or `MTLCommandBuffer` submissions are permitted.
  - `.BlockedOnBacking`: a resize `BackingRequest` is awaiting `Tree.observe_backing(...)` (`should_disarm() == true`). Zero presents are submitted until the backing geometry is observed.
  - `.RenderNow { kind: FrameScheduleKind, active_motion, reduced_motion }`: immediate render needed (`Rebuild`, `Relayout`, or `Paint`).
  - `.WaitDeadline { due_ns }`: no immediate render work; only a future `Cmds.after` deadline is pending.
- **Animation Ticks vs. Layout/Commit Revisions**:
  - `FrameSchedule.commit_rev` (`Tree.revision()`) increments **only** on logical commits (`commit_nodes`, `accept`, `set_plain_enabled`, or `.Text` edits).
  - Pure animation ticks via `Tree.step_at_clock(now_ns, mut shell, text)` keep `commit_rev_before == commit_rev_after`, advance `prepared_stamp` / `presented_stamp` via normal presentation receipts, and execute `Paint`-only frames (`work.builds == 0 && work.layouts == 0 && work.paints > 0`, `is_animation_tick() == true`).
  - Backing/viewport resizes execute `Relayout` (`work.builds == 0 && work.layouts > 0`, `is_layout_relayout() == true`) without changing `commit_rev`.
  - Non-monotonic backward timestamps (`now_ns < scene.now_ns`) are ignored rather than rewinding animation state.
- **Coherent Presented Snapshot**:
  - Every confirmed animation frame promotes a `PresentedSnapshot` via `confirm_with_receipt(...)` / `confirm_present(..., .Displayed)` so `presented_geometry(id)`, `control(id)` owner identity, `presented_label(id)`, `displayed_composite(id)`, and `route_input(stamp, ...)` remain coherent on the exact displayed stamp.

---

## 2. Native Mac Verification (`fixtures/pacing-motion/native_main.blood`)

`vein_pacing_motion.main` drives an owned `SurfaceMode.Standard` `ui.Window` with `ui.MacReceiptHost` (`MTLDrawable.addPresentedHandler:`) and macOS `CADisplayLink`:

1. **Full-Motion Pacing**: Animates a keyed `Button` (`NodePaint { animate: true }`) across real `CADisplayLink` `EV_TICK`s, verifying strictly increasing `MTLDrawable` `presentedTime` deltas, mid-flight `presented_geometry` progression, constant `Tree.revision()`, and coherent `control` owner + `presented_label`.
2. **Settled Idle Disarm**: Once `frame_schedule().decision == .Idle` and `!wants_frame_now()`, verifies `CADisplayLink` disarms and 160 ms of polls + explicit ticks produce **zero** `EV_TICK`s and **zero** new `MTLCommandBuffer` / present submissions.
3. **Hidden Disarm**: Hides an active mid-flight animation (`window.set_visible(false)` + `Environment.visible = false`), verifying `decision == .Hidden` and **zero** `EV_TICK`s or `MTLCommandBuffer` / present submissions while hidden, followed by clean restoration on show.
4. **Reduced-Motion Policy**: Switches to `MotionPref.Reduced` and commits a position + radius + color change, verifying geometry snaps to target on the very first promoted `MTLDrawable` frame while color fade settles smoothly and disarms back to idle with zero subsequent redraws.

---

## 3. Verification Gates

Run on an `arm64` macOS host against Blood `v0.0.22`:

```bash
bash scripts/pacing-motion.sh <Blood-v0.0.22-directory>
bash scripts/geometry-input.sh <Blood-v0.0.22-directory>
bash scripts/identity.sh <Blood-v0.0.22-directory>
WEB_PREVIEW_BUILD_ONLY=1 bash scripts/web-preview.sh <Blood-v0.0.22-directory> --vein-tree
```

## Prepared text ownership (#161)

The retained Tree's prepared stamp and the exact frame buffers encoded for it
must travel together to a host submission. The encoder's text slab may be
empty for static-only text; this is not a textless frame. The
`Tree.resolve_prepared_frame_text` adapter checks the current prepared stamp,
validates the declaration prefix of a spliced field/ghost slab, and checks
each nonempty run against the selected byte span before native arm/submit.
The caller must pass the actual frame buffers for that stamp, not an unrelated
copy. The output vector retains capacity for reuse; malformed or stale input
does not overwrite the prior bytes. Valid textless frames yield an empty span.

macOS OutlineText/CoreText and Linux OutlineText/FreeType/A11y session
submission paths use this adapter with per-session storage. The Windows
compatibility and snapshot paths still need migration (including snapshots
after a receipt has consumed the prepared stamp). The strict Windows
submission and canonical renderer patches are unchanged. Native image-ink
and transparent/opaque palette qualification remain separate tests; no
native presentation claim follows from the portable contract checks.

## Consumer surface background (#162)

The retained Tree does not infer surface opacity from the renderer or window
flags. An ordinary opaque-window consumer explicitly opts into a palette-owned
full-viewport background through the existing environment API before its first
commit (or as an ordinary environment transition):

```blood
let env = vein_ui_engine.Environment { surface_background: .Opaque, ..tree.environment() }
assert tree.set_environment(env)
```

The same `environment()` / `set_environment()` methods are available on the
Mac, Linux and Windows sessions. Use the current environment as the base when
changing theme, contrast, scale or visibility so the surface choice stays intact.
The opaque mode paints the existing keyed root as a single full-viewport quad
before content, using `Environment.color(.Background)`; palette-aware text uses
`NodePaint { ink_role: .Some(.Text) }`. Theme and contrast changes use the existing
paint-only palette rebind. Mode changes rebuild the same keyed root (the palette
rebind cannot remove a previously painted background); no new wrapper identity,
layout constraint, hit target or rendering backend is introduced.

The compatibility default is `.Transparent`: no root-owned fill. Keep that mode
for transparent HUDs, popovers and offscreen targets that need uncovered alpha.
An opaque window may still contain translucent overlays; its root background does
not override their paint. This is consumer paint policy, not a guarantee of native
compositor transparency or a change to platform clear colors. Existing default
renderer and Windows canonical patch are unchanged.

The portable environment replay inspects the actual encoded quad/run packet at
normal light/dark, high contrast light/dark, resize and fractional backing scale,
and when returning to a transparent root. It checks the opaque quad's full-viewport
extent and first draw order, palette ink, and unchanged translucent HUD/overlay
quads. For the [native comparison](../evidence/native-surface-162/), run
`scripts/surface26.sh <pin26>` on Mac or append `--linux` on x86_64
Linux with wgpu-native and Vulkan. The original headless runs checked all four
corners in 24 frames at 1× and 2× across two viewport sizes. The
[fixture](../fixtures/environment/surface_tests.blood) requires
palette BGRA within two channel levels and a minimum count of strong
text pixels confined to the label area. Removing the fill restores the
original host clear byte for byte. Metal returned zero alpha. Software
Vulkan returned opaque dark gray. Neither result establishes compositor
transparency or a live monitor transition.

The same 0.0.26 gate runs [responsive Tree replay](../fixtures/responsive-grid/palette-root.inc)
at widths 319, 500, 499 and 640. Alternating light and dark palettes and
1.25× and 2× scale preserves primary focus, selection and portal ownership.
Actions from the previous compact control are rejected after reflow.
Use `--portable` for this check without GPU readback.

The replay on d744509 with these fixtures passed 44 portable cases per host
and 24 headless frames each on Apple Silicon and local Linux amd64 Docker
with software Vulkan. The first sandboxed Mac run failed to open the headless
window at line 13. The same fixture passed outside the sandbox. The pixel
tests in that gate use integer backing scales.

### Fractional Metal readback

The updated [0.0.26 Metal replay](../evidence/native-surface-162/zoom/metal.log)
keeps each 1× window and Tree alive through 100% → 125% → 100% zoom.
The 161 × 81 and 239 × 81 point surfaces become 201 × 101 and 299 × 101
pixels. The Tree receives the requested scale, independent of rounding
in the pixel dimensions. The original 2× control stays at 100% zoom.
All 48 readbacks passed, including 12 at 125%. Every group of six
compares the last transparent frame with the first byte for byte.
This exercises the staged Metal renderer without an AppKit display claim.
The [Linux 0.0.26 control](../evidence/native-surface-162/zoom/linux.log)
passed 24 integer-scale frames with the same byte comparison.

### Fractional Linux readback

The [Linux host fixture](../fixtures/linux-host/host_tests.blood) uses the
qualified 0.0.22 host lane and engine d9ca396. In one strict offscreen
session it changes zoom from 125% to 100% and back. The 303 × 205 logical
window alternates between 379 × 256 and 303 × 205 pixels. At each size it
checks the initial clear, light and dark palettes at normal and high
contrast, then the original transparent mode. Every pixel outside the label
box and every outer edge must match the expected background. The final
frame at each zoom must equal its initial frame byte for byte.

With the workspace staged by `scripts/linux-host.sh "$pin22"`, run from
its ws directory with DISPLAY and WAYLAND_DISPLAY unset and a private
XDG_RUNTIME_DIR.

```sh
"$blood" --db "$db" test fixtures/linux-host/host_tests.blood fixtures/linux-host/target_tests.blood --engine native --timeout 120
```

All 16 cases passed in local Linux amd64 Docker with software Vulkan,
including 18 readbacks in this case. All 18 receipts remained Submitted
with unknown display status. This verifies backing pixels only.
