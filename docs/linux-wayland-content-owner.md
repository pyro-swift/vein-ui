# Wayland CPU content owner and product integration

This is an internal extraction of the #125 native fixture, not a new
renderer or public window backend. Existing GPU/X11/headless and strict
WSI behavior remain unchanged. The last successful CPU packet trace is
immutable at its recorded source/binary hash under
`evidence/linux-cpu-packet-125`; this extraction must earn a fresh
native trace before being called qualified.

## Responsibility

The owner holds a borrowed display, surface, shm/presentation globals
and exact host/window/device/layer/geometry identity. The existing
shell remains the sole role, display dispatch and native lifetime
owner. Caller binds only after configure, advertised XRGB8888, and
surface protocol v4+ have been confirmed. The owner retains the admitted physical width/height and integer buffer scale.
Prepare returns a bounded
private XRGB backing for an already admitted CPU encoder; it does not
dispatch, attach, request feedback or commit. On the binding thread
only, submit verifies exact key and monotonic serial, then requests
frame and feedback, applies integer buffer scale, attaches and damages
the buffer and commits without an intervening dispatch; mprotect makes the local mapping
read-only before any submission requests. No external
callback may run inside that transaction. An error after queuing a
next-commit request poisons the role; it cannot be reused for a
state-only or content commit. The caller must destroy that surface.

One outstanding content receipt, at most two backing slots: the
currently attached buffer may be retained by the compositor until a
replacement commits. Requiring a single backing to return before
submitting its successor can deadlock. Neither presentation, frame
callback, timeout nor discard is native buffer release. Receipt
settlement permits the other unused slot; reclaim of an old slot
requires exact release, removal of callback/feedback proxies and no
active submission. A timeout remains UNKNOWN. The caller may not hold
a mutable backing pointer after submission. Backpressure refuses;
there is no unbounded buffer allocation.

A state-only commit (minimum size etc.) cannot consume a content
feedback because the latter is requested and committed atomically in
one owner-thread call. An already queued receipt remains attached to
its earlier commit. Configure/scale/remap advances geometry and
cancels an unattached old backing; active stale receipt is invalidated.
A newer generation with invalid backing dimensions consumes that generation
and returns false. Preparation stays suspended until a strictly newer valid
generation arrives. Pass resolved backing dimensions here, since a zero
xdg configure hint alone lets the client choose its size.
For close, invalidate before role destruction, forbid subsequent content
on the closed owner, retain feedback for real discard if available, then
destroy owned proxies. The native fixture exercises destroy, not hide.
A product hide/null-buffer commit needs a separate one-shot terminal
unmap operation on a non-poisoned owner after role invalidation; the
current closed-owner state guard intentionally refuses arbitrary commits.
Mappings never become reusable without release; on final teardown only
discard them after the owning display has disconnected. Do not
interpret retirement as compositor display.

The fixture now consumes this exact native header rather than
duplicating callback/proxy/memfd handling. It verifies wrong-key
refusal before native emission, one active receipt, a non-content
minimum-size commit between the two positive frames, same CPU backing
oracle and existing missing/discarded controls. The portable
admission predicates are used by the actual owner and tested directly.
No new native trace yet.

## Production seam map and ordered follow-up

Pinned upstream Blood `0d07ddcf89721ce27cff19f8a346029fc0f28937`,
UI tree `7111e3714d6d4dee768ee731dde412490493e1c9`. Line references
below refer to pinned files before downstream patch application.

1. **Renderer ownership and explicit opt-in.** `pkg/ui/linux/shell_linux.h`
   (LinuxShell around 101, gpu member 103 and Wayland state 133–181)
   currently has only UiGpu. `wayland_linux.c:1084–1140` creates role,
   empty commit/configure and UiGpu unconditionally;
   `shell_linux.c:843–867` chooses Wayland then X11/headless and calls
   GPU transparency. Add a tagged renderer choice with an explicit
   opt-in, fail closed for unavailable CPU capability or unsupported
   scenes rather than silently falling back, no default flag change.
   Bind shm/presentation globals at `wayland_linux.c:891–967` and
   their protocol compilation in `protocols_linux.c`; gate the
   optional presentation protocol without making it a default
   dependency. The production owner has independent, nonzero device
   and layer generations; no fake Vk adapter/device identity.
2. **Surface ownership and native dispatch.** Existing `wayland_linux.c:390–403`
   min-size state-only commit and `1120` initial empty commit;
   configure/scale path at `shell_linux.c:451–468` sets pending
   buffer-scale and resizes GPU; `wayland_linux.c:1240–1275` hides by
   null attach+commit and GPU retirement, then remaps with empty
   commit/configure. On opt-in CPU path, initial commit before owner
   bind, update geometry generation on actual configure/DPI/scale
   plan, state-only commit guarded by owner (still defer if pending scale
   conflicts with current buffer), close old owner before unmapping,
   implement the explicit non-poisoned terminal null commit, create
   fresh layer generation after remap. Never close
   or mutate the native role from a foreign thread: existing
   BORROW_SHELL only protects handle lifetime, not a universal
   Wayland transaction lock; cross-thread close/adopt needs the
   owner-thread dispatch barrier (or explicitly refuse it for
   experimental CPU mode). Existing `wayland_frame_ready` and
   frame-done skip heuristic (1189–1237) schedules repaint only; do
   not retain its legacy 'shown' interpretation as receipt authority.
   Native buffer release and receipt terminal status remain separate.
3. **CPU scene parity.** `shell_linux.c:1619–1715` present_scene,
   `1406` icon lowering, `2188–2207` measure/font metrics,
   `1760–1798` fonts/images/readback and `1846` destroy all assume
   UiGpu. Extract renderer-neutral text owner from existing Linux
   FreeType/Fontconfig/HarfBuzz `text_linux.c` and its UiText
   API in `ui_linux.h:148–180`, reusing glyph atlas/shaping/clip
   semantics. Actual CPU scene admission must handle all required
   ordered quad/tri/text/stroke/image bands and per-resource caps
   atomically, or refuse the entire frame. The #148 shared CPU
   primitive core and #153 scratch reuse matter, but the opaque
   #125 packet (16 flat quads/clips, 2048px cap, little-endian
   XRGB) cannot render everyday NKTM and must not be exposed as
   a product mode. No second UI engine or copied Windows
   DirectWrite adapter.
4. **Bridge authoritative receipts.** The staged Linux host patch's
   `blood_linux_host_identity`, `linux_receipt_arm` and
   `linux_finish_armed_receipt` assume UiGpu and downgrade strict
   DISPLAYED, which is correct for WGPU. Introduce an explicit CPU
   witness discriminator and exact owner-bound identity/serial/
   geometry/native-clock fields; native callback alone may issue
   DISPLAYED, never injected flags or frame-done/release. Preserve
   strict_wsi_receipt_admissible for GPU path. In
   `host_linux/session.blood`, `query_identity`, `open_strict`,
   `arm_pending_submission`, `step_and_present_with`,
   `validate_record`, `poll_receipts`, adoption and resource
   bridge must distinguish asynchronous CPU receipts from
   synchronous WGPU completion. Avoid a blind 250ms deadline
   shared across the different paths; bound missing feedback and
   consume exact key once, suppress stale/duplicate/foreign and
   injected receipts, preserve typed unknown and retirement fence.
   Hold Tree input/A11y authority until the *exact* current
   compositor receipt, not the API return, UI frame callback or
   native buffer release.
5. **Native exam.** Extend existing private fixture trace with actual
   owner and two buffers, role min-size/non-content, configure
   invalidation, stale/foreign rejection, expected missing/real
   discard, no overwrite until release, and final teardown. Then
   integrate shell in explicit experimental build, test actual
   Blood Tree packets and layout/text/clip/DPI/close/adopt gates,
   compare render parity to baseline; physical compositor and
   real AT remain independent RC blockers.

## Patch staging

Do not apply the whole Windows CPU tracer patch in a Linux shell
lane. Current strict Linux host scripts stage constraint flow,
overlay anchors, planned grid, composite, environment, linux-host,
linux-ime-atspi, each checked by manifests. Linux DPI native is a
separate pristine-source lane targeting overlapping shell files;
reconcile it before product adoption. Extract the shared CPU-only
header and verify its exact hash as #125 currently does, with a
new Linux-specific patch against the actual staged lane, original
before/after hashes preserved. Do not silently layer conflicting
Windows/GPU/Linux patch lanes. This internal owner source is a
prerequisite consumed by the private fixture, not yet a staged
product-shell patch or replacement WGPU path.

### Invalid backing regression

Run `python3 fixtures/linux-presentation/run_fixture.py --out <new-directory> --mapping-gauge`
on Linux. The owner test supplies a 641 × 480 replacement at scale 2.
The previous generation loses authority immediately. Late feedback cannot
promote it or release its buffer. A corrected extent at the same generation
is refused and the next generation succeeds. This check required no display
and returned failure with the previous owner header. The same build passed
the 64 slot cases and the private Weston presentation, missing-feedback
and destruction checks. This covers the opt-in content owner only.
