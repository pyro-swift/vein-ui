# CPU-local input authority (Mac-first prerequisite)

This is a source-only prerequisite to NKTM's opt-in read-only CPU preview.
It does not enable product content input or modify the stock renderer. An additional private Mac native keyboard diagnostic below wires the reducer to the optional CPU host only. The
portable native owner reducer in
[`host_mac/native/cpu_local_authority.h`](../host_mac/native/cpu_local_authority.h)
has no dependency on a window server, UI framework, or GPU. Its result is
permission to attempt **local** input routing against one accepted backing;
it is not a compositor Displayed receipt, an accessibility projection,
a process action permit, or a proof of scanout.

## One owner, one backing, one event sequence

The native UI-thread owner creates the reducer once for a nonzero host
handle and the Scene's process-unique window stamp. The exact route key
contains the existing `ui.authority.Stamp` fields (window/revision), host,
geometry generation, integer render extent, fractional native view extent (exact binary64), pixel extent, exact positive finite
binary64 display/effective scales, submit-attempt serial, successful native
backing serial and application observation. The two serials are distinct:
a refused request consumes its attempt but need not install a backing.
An equal stamp/revision may be repainted only for the same observation.

1. Native size/DPI/focus/visibility callbacks call `cpu_local_surface`
   before subsequent event stamping. The actual host must advance its
   geometry epoch on changed logical size, exact scales or backing extent,
   including a resize that rounds to the same pixel size. Invalid geometry
   retires authority until a strictly newer geometry epoch arrives.
2. `cpu_local_hold` revokes the active route before the actual submission,
   binds the expected serials and immutable Scene packet/observation, and
   blocks input until the successful native paint callback. The host
   must reserve the attempt and expected backing serial before execution;
   it must not associate a later queried paint with an earlier packet.
3. `cpu_local_paint` accepts only the same pending key after an actual
   native successful backing install. A refusal consumes that pending
   identity, not a new receipt; duplicates/foreign callbacks cannot
   promote it. No asynchronous callback may touch another host owner.
4. The trusted native event producer stamps the exact currently active
   key and monotone sequence using `cpu_local_enqueue`. Preserve this
   envelope alongside the existing event payload through every queue
   operation/coalescing, not by reconstructing it at poll.
5. Immediately before routing, `cpu_local_dispatch` consumes the popped
   sequence once, checks the currently accepted key and the Runner's
   exact live Scene/observation identity. Revalidate native owner,
   geometry and actual visibility/focus at the boundary. No event may
   be replayed after a rejected attempt. A later event can follow only a
   fresh accepted backing and a fresh sequence.
6. Blur, hide/minimize, resize, new submit, failed paint, teardown and
   geometry conflicts revoke pending/active authority. Focus or reveal
   never grants the old route again; schedule a single fresh bounded
   paint, not a polling/repaint loop. Cancel any scene capture/focus
   state bound to the revoked route, including gestures whose target
   disappears. If a gesture spans two different keys, refuse rather
   than guess; later interaction work must prove an explicit stable
   capture handoff if required.

This is an O(1), allocation-free, private state machine, not a second
Scene or hit-test implementation. Event-kind values are deliberately
limited to pointer, scroll and ordinary keyboard. The future native
adapter must positively allowlist their exact trusted event origins;
public post-event, global hotkeys, clipboard, IME, UIA/AX actions,
arbitrary injected events and OS process control are not included.
Sequence overflow seals the local owner; no wrapped serials may be
reused. Current owner/thread and real native paint evidence remain
adapter responsibilities, not claims of this pure test.

## Actual integration seam (private Mac key diagnostic; Runner not wired)

Pinned Blood `0d07ddcf89721ce27cff19f8a346029fc0f28937`;
reviewed Vein baseline `2a35232be9c08635c3e165ea626b6a1a4813d402`.
NKTM `a49a1efa292f7608f5f356507c826d91bb947644` deliberately has
no CPU content input path. Mac uses Vein `4d609983` host/paint patches;
Windows uses `41beb314` CPU tracer plus a pinned product status shim.
Do not simply remove their filters or apply an incompatible patch over
an existing build.

**Mac first.** Vend the exact reviewed reducer into the hash-pinned
optional host patch, not the stock build. In
`pkg/ui/mac/shell_mac.m` bind one reducer to the CPU-only `MacShell`,
with exact host handle and Scene stamp; wire `blood_ui_present_frame`
before `ui_cpu_render`, reserve attempt/backing identity, and complete
it in the actual `UiCpuBitmapLayer.display` callback only after installing
the exact immutable bitmap. The existing callback records
`painted_frame == accepted` and `painted_generation == generation`;
it is not Displayed. Tag only trusted native producers before
`inbox_push_locked`; ordinary raw post-event remains blocked.
`dispatch_live_modal_event` must obey the same gate or disable CPU
content modal fast path; leave resize, focus, blur and quit lifecycle
delivery intact. Re-read exact native geometry/visibility/focus,
including `isMiniaturized`. Keep native first-responder/text conversion
limited to the chosen local keyboard slice; leave clipboard and
composed IME/AX disabled.

**Runner and Scene.** At this pin, `pkg/ui/app/runner.blood`
`present_slot` ignores the flush result, `advance_route` consumes
raw batched HostEvents, and `pkg/ui/window/core.blood`
`route_start_step` can rebuild before a pending input dispatch.
`pkg/ui/routing/routes.blood` `Routing.publish` auto-promotes
on encode return; `Scene.confirm_present` uses Displayed for the existing
immutable route/focus table. These paths cannot establish exact CPU
input. Add a separate opt-in local-backing route publication state to
the existing Scene, reusing its immutable prepared/submitted route
table and existing hit order/clip/focus machinery. Never convert local
paint into `.Displayed`. Disable auto-publish and speculative input
pre-step in that opt-in mode. Preserve native envelope plus window
sequence until the exact pre-dispatch check; never derive a queued
event's token from the current paint at message delivery. A single
content event per turn alone is not sufficient if it was queued under
an older projection. A smaller first native test can prove local keyboard
commands without exposing hit testing; pointer/search/scroll still
require the route publication seam. Keep all GPU and ordinary host
behavior unchanged.

**Windows next.** Existing `win-input-authority` has native generation,
sequence and queued MSG-time fence but belongs to a GPU shell patch that
overlaps the pinned CPU tracer. Reuse the compatible token/envelope and
queue concepts, not the D3D12 retirement path. The current CPU tracer
filters `push_locked` and `blood_ui_post_event`, blocks IME and uses a
NULL UIA provider. Its existing `WM_PAINT` / `ui_cpu_paint`
successful StretchDIBits and exact `front_sequence` are the local
backing receipt; the NKTM shim already checks matching client extent,
geometry, visibility and not iconic. Extend that owned callback/key
with the same reducer, only after a reviewed exact pin patch stack.
No CPU/GPU dual surface, fake Displayed, or global enable.

**NKTM last.** Populate `CpuPreviewGate.current/raster_accepted` only
from the exact native/Runner binding, route its existing `.Local`
allowlist through shared `update` with a fresh read-only state, and
revalidate exact current process membership on selection. Keep the
observer-only timer path distinct; a Pause/Resume control changes the
scheduler epoch and must actually stop/start accepted sample progress.
No generic native dispatcher, destructive actions, binding, diagnostics,
sensors, clipboard or hidden observer access. Change labels and
enable controls only on positive capability. This release slice is
read-only content navigation; process actions, IME and accessibility
remain separate explicit qualification gates.

### Implemented private Mac diagnostic

The staged `mac-cpu-local-keyboard` patch adds a separate private C-only
constructor for a hidden standard CPU-only synthetic fixture; it reuses
the existing MacShell constructor path but allocates the local owner
before reveal and makes only that private fixture keyable. Stock CPU
construction always forces non-key status and has no local owner;
there is no API to convert an already created stock host. No Blood
package exports the private constructor. A single explicit local-present call carries the supplied
Scene-shaped stamp and observation with the actual quad/text packet
through the existing renderer. Before rendering, it reserves an
independent attempt and expected native accepted-backing serial.
The actual layer callback checks that backing serial, raster generation,
exact render and backing geometry, successful native bitmap installation
and local owner; its local key is returned only when the synchronous
paint is accepted. Stock presentations revoke the local token and never
promote it. Native close permanently seals the owner, adoption refuses,
resize/scale/focus/occlusion/hide/minimize/refusal revoke immediately.

The existing AppKit event poll loop matches the event's own window,
accepts only the explicit fixture-registered retained synthetic NSEvent
object for unmodified nonrepeat left/right arrow keyDown on the opted-in
key window of the active app. The window must be visible, not minimized,
and report `NSWindowOcclusionStateVisible`. The fixture registers a single
exact event object before posting it and the host consumes its retained
identity once; unregistered real or synthetic keys cannot enter the
private slot. Pointer identity is intentionally strict: if AppKit copies
the object, the event is refused, with no event-number fallback. A
strictly increasing registration timestamp prevents re-registering a
previously consumed object. Revocation releases the retained event and
clears the slot. Only a matched event is stamped with the current exact
local key.
AppKit events already queued before a paint cannot acquire a fresh
identity just because they are dequeued later: the event's system-start
timestamp must be strictly after the successful paint activation's
system uptime and not after the observed current uptime. This is a
conservative timestamp-domain hypothesis to be checked in the native
fixture, not a measured physical-key claim. The private take consumes
the slot once with the caller's retained exact local frame. Raw
WindowHost input still filters all content; no scene hit-test or
general key/IME/clipboard/AX route changes.

The fixture first opens/closes one hidden stock CPU shell without revealing
it or delivering input, verifying refusal of the private path. It then
creates one separate owned visible synthetic window and posts synthetic key events
only to its process-local AppKit queue for its own window number.
It changes a fabricated page/bitmap via the private returned action,
tests unregistered and duplicate exact event objects, old private-slot
and old AppKit-queue events, refusal and hide/
close, and never inspects another window or real process data.
Its supplied stamp/observation are fixture model identity, not a
real Blood Runner Scene receipt. The fixture has not executed;
native keyboard delivery, focus, timestamp alignment and bitmap
transition assertions remain pending independent review and separately
authorized own-window run. The private fixture is not a product
keyboard API or proof of actual human input.

Runner route table, full native event payload bridge and NKTM product
admission are **not implemented or qualified**. The tested state
machine and staged native key slot are prerequisites; NKTM is still
not interactive by this change.

Compile/link only with:
```sh
bash scripts/mac-cpu-local-keyboard-build.sh <Blood-v0.0.22-directory>
```
The build script stages exact upstream Git objects and verifies the
existing patch stack plus the exact new shell preimage and four
after-image hashes. It never executes the output. Native launch
requires independent source review and separate authorization, including
the sequential hidden stock negative control and visible fixture.
The corrected fixture requests visibility explicitly before the first
ordinary paint, verifies the private show-requested flag while the
window is still hidden, and waits at most two seconds for the six
numeric own-window component flags: requested (1), visible (2),
key (4), application active (8), occlusion visible (16), and not
miniaturized (32). A non-ready mask closes the private host and exits
42 without attempting input. No predicate has been weakened.

## Portable verification

```sh
clang -std=c11 -Wall -Wextra -Wshadow -Werror -pedantic \
  -fsanitize=undefined,address fixtures/cpu-local-authority/authority_test.c \
  -o /tmp/cpu-local-authority-test
/tmp/cpu-local-authority-test
```

Red compilation without the reducer failed on absent header; green
after implementation printed `CPU_LOCAL_AUTHORITY_PASS`. Tests exercise
pre-paint/foreign/duplicate receipts, backing mismatch, stale old click
after refresh, model mismatch and consume-on-rejection, resize/scale
conflicts, blur/reveal, hidden state, refusal and recovery, duplicate
or reordered events, same-revision changing observation, overflow,
close, and nonfinite scales. Native AppKit/DPI, actual event injection,
keyboard/text, real UI input, performance and product use were not run.
