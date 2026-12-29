# Ordinary Mac image retirement (#242)

An optional Blood 0.0.26 stage qualifies the existing ordinary Metal Runner for window-local image retirement. Apply it after the hash-checked Mac receipt stage, not the separate diagnostic stderr overlay. Other host profiles, and the portable engine, are unchanged.

`Runner.upload_image_binding` calls `Window.upload_image` and records the returned slot's existing `ShellCore` mutation stamp in an opaque `MacImageBinding` bound to the runner's window sequence, native device generation and latest armed submission serial at upload. A new generation cannot observe any older submission, even if the native slot number is reused. `binding.image()` is the existing `View.image` value: the owner must not draw it after withdrawing demand. No image storage, decoder, worker or extra clock is introduced. Kit must independently cap input bytes, visible demand, retiring entries and content generations.

The previously admitted Mac receipt owns the image proof. Only opted-in windows collect a fixed 256-slot bitset from the exact encoded submission at arm time (including ghosts). Only a matching native displayed receipt promotes that bitset. Dropped/unknown/hidden/offscreen submissions, resize, blur, device changes and close never supply replacement authority. `image_accepted` reports the current accepted serial and presence or absence, not a hardware completion or a pixel readback.

The owner calls `begin_image_retirement` before unbinding, invalidates the ordinary view, then calls `finish_image_retirement` between ordinary turns. The latter refuses a stale owner or mutation stamp, a pending submit, any current or staged logical or encoded reference, and any accepted serial at or before the retirement request. It releases the existing slot only after a newer actual displayed, binding-free frame. Hidden windows retain deferred ownership until restoration and a fresh accepted clear frame, or until window close. Unrelated applications and headless/unsupported hosts cannot mint this binding. Release remains separate from physical GPU-residency accounting; the stock Metal path retains in-flight command resources and invalidates cached replay descriptors on slot release.

Run the owned fixture serially:

```sh
scripts/run-mac-onscreen-gates.sh PIN --image-retirement
```

It uses ordinary `Runner.next`, the existing native receipt and stock image upload/readback. An explicit after-unbind acknowledgment precedes release; only then does an unrelated synthetic green generation reuse the numeric slot. The new binding observes nothing until its own newer display receipt. The previous token cannot release the decoy. Resize, hide/restore, close, foreign runner and headless refusal are tested. The synthetic readback distinguishes transparent, half-alpha and opaque pixels and is not itself display authority. No physical user input or platform parity is claimed. Kit #104/#166 and Windows/Linux/Web transport remain separate.
