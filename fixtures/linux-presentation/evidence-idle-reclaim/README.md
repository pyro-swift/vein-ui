# Visible-idle client mapping reclaim (WSL headless)

Source commit `45726a69804eaf1ce0f8a876807b1c8b803dbae7`, tree `5ad9172163876780b885c220f0c4ebe1bc6285c5`.
One matched control/reclaim pair on an isolated Weston headless Pixman compositor in Ubuntu WSL2, 640×480 XRGB8888.
Run `CC=clang python3 fixtures/linux-presentation/run_fixture.py --out NEW_DIR --mapping-gauge --cpu-core-source PINNED_BLOOD_GIT --idle-reclaim`.

| 2-second idle | Before | After | Fresh full redraw |
| --- | ---: | ---: | --- |
| Control | 2,457,600 B | 2,457,600 B | serial 3 displayed |
| Reclaim | 2,457,600 B | 1,228,800 B | serial 3 displayed |

The first buffer received an actual release before the deadline; the second remained compositor-held. The control reclaims the first at wake, while the trim lane reclaims it at the idle deadline. Both restore by a fresh mapping/token and full checked CPU packet, same surface and current geometry, and reach zero mapping/scratch bytes after disconnect. The immutable initial receipts are harvested before reclaim resets the slot. The portable 8,192-case predicate rejects everything except a submitted, released, occupied exact-owner slot with no active work, preparation, or pending callbacks. All six native fixture modes exited zero; the owned Weston process group and socket were removed.

These bytes are client mapping ledger values, not RSS, compositor residency or physical-display proof. This is a one-pair fixture witness, not a product timeout policy. No hidden/unmap, X11, GPU, default host, wall-clock CPU or production #143 gate is qualified. No release is a valid retained state; Unknown/Dropped receipt status does not authorize reclaim.
