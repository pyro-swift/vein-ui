# Native Linux Host Qualification (`#4`, `#12` Linux, `#17` Linux)

## Overview

Milestone **F1** wires Vein's portable UI engine (`vein_ui_engine`) to Blood's native Linux host (`pkg/ui/linux/`: `wgpu-native` `v29.0.1.1` Vulkan renderer + Wayland `xdg-shell` + X11 `xcb`/`RandR` + offscreen Headless backend) behind a dedicated `host_linux/` package (`vein_host_linux`) and an additive Blood `v0.0.22` patch (`patches/blood-v0.0.22-linux-host.patch`), leaving `engine/*.blood`, `host_mac/`, `web/`, and `host_win/` completely untouched.

## Portability & Qualification Boundaries

- **Portable Engine Unchanged**: `engine/*.blood` remains 100% platform-neutral (`ui.Window`, `ui.WindowHost`, `ui.LinuxHost`, `vein_host_linux`, Wayland/X11/Vulkan symbols are completely absent from `engine/`).
- **Additive Patch (`patches/blood-v0.0.22-linux-host.patch`)**: Applied on top of the 5 portable base patches (`flow`, `anchors`, `planned-grid`, `composite`, `environment`) and `wheel-residual` via `scripts/stage-linux-host.sh` into a disposable staged build directory without mutating `~/vein-pin/source` or mixing Mac/Windows patches.
- **Explicit Software Vulkan vs Physical GPU Boundary**:
  - **Software Vulkan (`LinuxVulkanClassification.SoftwareLavapipe`) — QUALIFIED**: Verified on `Ubuntu 24.04` WSL2 against Mesa `25.2.8` `llvmpipe` (`WGPUAdapterType_CPU = 3`, Vulkan `PHYSICAL_DEVICE_TYPE_CPU`, `vendorID = 0x10005`) across all three Linux surface lanes:
    1. **Headless offscreen** (`SurfaceMode.Headless {}`, unset `WAYLAND_DISPLAY`/`DISPLAY`, isolated `XDG_RUNTIME_DIR`).
    2. **Isolated Wayland** (`weston --backend=headless-backend.so` `13.0.0`, isolated `WAYLAND_DISPLAY`, unset `DISPLAY`).
    3. **Isolated X11** (`Xvfb`, unset `WAYLAND_DISPLAY`, isolated `DISPLAY=127.0.0.1:<N>` TCP fallback when `/tmp/.X11-unix` is a WSLg mount without `1777`).
  - **Bare-metal physical Linux Vulkan GPU (`HardwareGpu`) — BLOCKED**: No bare-metal discrete or integrated Linux Vulkan GPU (`DISCRETE_GPU` / `INTEGRATED_GPU`) is present in this environment. `llvmpipe` is never reported as physical hardware (`HardwareGpu`).
  - **WSLg Hang Avoidance**: Live `wayland-0` / `:0` sockets under WSLg when Windows Session 1 is disconnected block inside `wl_display_prepare_read`/`poll`. All qualification runs use isolated `XDG_RUNTIME_DIR` (`0700`), bounded timeouts, and explicit software-compositor isolation (`weston --backend=headless-backend.so`, `Xvfb`).

---

## 1. Blood Linux Host ABI & Patch (`patches/blood-v0.0.22-linux-host.patch`)

- **`pkg/ui/ui_host_abi.h` & `pkg/ui/host/abi.blood`**:
  - Adds `UI_BUTTON_LEFT`, `UI_BUTTON_RIGHT`, `UI_BUTTON_MIDDLE`, `UI_BUTTON_SHIFT` / `UI_BUTTON_MASK`, and `UI_WHEEL_PRECISE` bitmasks alongside portable `HostEvent` constants.
  - Adds 64-byte `UiLinuxReceipt` / `ui.LinuxReceiptRecord` (`host_handle`, `device_gen`, `layer_gen`, `window_id`, `stamp_rev`, `submit_serial`, `presented_ns`, `status`, `flags`) and 64-byte `UiLinuxHostIdentity` / `ui.LinuxHostIdentity`.
  - Adds `pub extern service LinuxHost` (`blood_linux_host_identity`, `blood_linux_host_adapter_name`, `blood_linux_receipt_arm`, `blood_linux_receipt_poll`, `blood_linux_receipt_test_inject`, `blood_linux_test_lose_device`) without altering `WindowHost`'s 59-symbol contract.
- **`pkg/ui/linux/{ui_linux.h,shell_linux.h,shell_linux.c}`**:
  - Weak-guards (`UI_LINUX_GPU_WEAK`, overridden strongly in `wgpu_linux.c` via `UI_LINUX_GPU_IMPL`) keep standalone single-TU `shell_linux.c` C probes in `pkg/ui/linux_shell_tests.blood` linking cleanly without `wgpu_linux.c`.
  - Bounded 64-entry `receipt_queue` mailbox guarded by `s->mu`, armed before `present_scene` submits and finalized with `UI_LINUX_RECEIPT_DISPLAYED`, `UI_LINUX_RECEIPT_DROPPED`, or `UI_LINUX_RECEIPT_UNKNOWN`.
  - `blood_linux_host_identity` reports `layer_gen = 0` while a windowed surface is hidden (`!ui_shell_core_is_visible(&s->core) && s->kind != UI_SURFACE_HEADLESS`).
- **`pkg/ui/linux/wgpu_linux.c`**:
  - Tracks monotonic `device_gen` / `layer_gen`, adapter type/vendor/device ID/name (`wgpuAdapterGetInfo`), target/swapchain reconfiguration (`layer_gen` bumps on resize/retire/`ui_gpu_post_next(g, NULL, NULL)` for `adopt`), and `ui_gpu_test_lose_device` for genuine Vulkan device-loss simulation.
- **`pkg/ui/linux/{wayland_linux.c,x11_linux.c}`**:
  - `#12` wire parity: Wayland `ptr_button` / `ptr_axis` and X11 `XCB_BUTTON_PRESS` / `XCB_BUTTON_RELEASE` (`detail 1..7`) emit `UI_BUTTON_LEFT` / `RIGHT` / `MIDDLE` bits in `mods` bits `16..17`, bidirectional horizontal + vertical `EV_SCROLL` (`dx`/`dy`) with `UI_WHEEL_PRECISE`, and multi-button capture mask tracking across `pointer_left` / `EV_BLUR`.

---

## 2. Linux Host Package (`host_linux/`)

- **`host_linux/package.blood` (`vein_host_linux`)**: Exports `LinuxSession`, `LinuxBackendKind`, `LinuxVulkanClassification`, `LinuxAdapterInfo`, `PendingReceipt`, `ReceiptOutcome`, `LinuxReceiptStats`, `LinuxResourceBridge`, and `LinuxResourceStats`.
- **`host_linux/session.blood`**:
  - `LinuxSession` (`linear struct`) owns `ui.Window` and `vein_ui_engine.Tree`, classifies Mesa `llvmpipe` (`adapter_type == 3`, `vendor_id == 0x10005`, or name containing `llvmpipe`/`lavapipe`) strictly as `.SoftwareLavapipe`, arms `LinuxHost.receipt_arm` before flushing, validates receipts against `(host_handle, device_gen, layer_gen, window_id, stamp_rev, submit_serial)`, rejects zero-timestamp / stale / duplicate / foreign / closed settlements, and promotes `PresentedSnapshot` only on `.Displayed` with `presented_ns > 0`.
- **`host_linux/input_bridge.blood`**:
  - `host_event_to_normalized` + `LinuxSession.route_host_event_displayed` translate Linux `HostEvent` (`EV_MOVE`, `EV_DOWN`, `EV_UP`, `EV_SCROLL` `dx`/`dy`, `EV_KEY`, `EV_TEXT`, `EV_HOTKEY`, `EV_BLUR` -> `.Cancel`) against `Tree.presented_stamp()` with `InputCapabilities { linux_host_supported: true, .. }`.
  - `LinuxSession.sync_backing` synchronizes `Tree`'s `Environment.backing_scale` and `BackingGeometry` from `window_display`, `ui_scale`, `pixel_size`, and `LinuxHost.identity`.
- **`host_linux/resource_bridge.blood`**:
  - `LinuxResourceBridge` coordinates `LinuxSession` with `vein_ui_engine.ResourcePool` and `SurfaceLifecycle` (`#17`): bounded lease acquisition (`upload_image`), retire-after-in-flight texture replacement (`replace_image` / `reclaim_retired`), resize (`begin_resize` -> `.BlockedOnResize` -> `finish_resize`), suspend/resume (`Hidden` zero encodes), live `Window.detach` + `adopt` (`adopt_surface`), full `recreate_window`, `step_and_present_with` (including `layer_gen` sync across DPI scale updates), real `LinuxHost.test_lose_device` + `recover_from_device_loss`, and zero-leak `teardown`.

---

## 3. Verification (`scripts/linux-host.sh`)

Run on `Ubuntu 24.04` WSL2 (`clang-23` / `Ubuntu clang 20.1.2`, `Blood v0.0.22` `#22a8a91f`, `wgpu-native v29.0.1.1`, `weston 13.0.0`, `Mesa 25.2.8 llvmpipe`) via:

```bash
BLOOD_CC=/usr/local/bin/clang-23 bash scripts/linux-host.sh ~/vein-pin
```

Verified evidence (clean pass):
- `patches/blood-v0.0.22-linux-host.patch` SHA256: `b5b59a5075d15dfd3ebb583a8707fcbd58305cc5a7e31028a345ad4256829161`.
- `pkg/ui/window_host_tests.blood`: `27/27 PASS` (`failed=0`).
- `pkg/ui/linux_shell_tests.blood`: `47/47 PASS` (`failed=0`).
- `fixtures/linux-host/host_tests.blood`: `5/5 PASS` (`failed=0`) covering receipt validation/injection/overflow, software Vulkan vs hardware classification, `#12` input routing, `#17` bounded lease & device-loss recovery, and strict engine portability (`0` Linux/host strings in `engine/*.blood`).
- `fixtures/linux-host/linux_probe.py`:
  - `C_INPUT_WIRE_PROBE_OK`: direct Wayland + X11 button bitmask (`L`/`R`/`M`) and H/V scroll wire probe.
  - `headless`: `backend=Headless cls=SoftwareLavapipe adapter='llvmpipe (LLVM 20.1.2, 256 bits)' pixel_w=(720, 1040, 1560) leases=(4, 4) gpu=(4, 4) errs=4`.
  - `wayland`: `backend=Wayland cls=SoftwareLavapipe adapter='llvmpipe (LLVM 20.1.2, 256 bits)' pixel_w=(360, 520, 780) leases=(4, 4) gpu=(4, 4) errs=4`.
  - `x11`: `backend=X11 cls=SoftwareLavapipe adapter='llvmpipe (LLVM 20.1.2, 256 bits)' pixel_w=(360, 520, 780) leases=(4, 4) gpu=(4, 4) errs=4`.
  - `BLOCKED`: bare-metal physical Linux Vulkan GPU hardware (`Mesa llvmpipe type=4 software Vulkan only`).


## Exact-display capability (Linux #125)

For the current adapter candidate, `scripts/linux-host.sh` stages the
qualified engine from `d9ca396dce89a8abe72f283d24856e9f27085314` with
the working tree's Linux host and fixtures. That commit must be available
locally. The evidence directory records the engine revision and hashes
separately from the adapter. This gate does not qualify the newer portable
engine against Blood 0.0.22.

The default Linux host remains legacy submit-based interaction compatibility;
its positive local timestamps are not compositor observations. It is not
qualified for exact displayed-frame input authority. Explicitly use
`LinuxSession.open_strict` to keep strict input authority closed on current WGPU
Wayland/X11/headless paths. Successful native rendering emits `Submitted` with a
zero presentation timestamp and settles the API-flight lease without promoting
the displayed snapshot. An absent mailbox receipt expires fail-closed; foreign,
duplicate, injected and contradictory records cannot create display authority.
Each arm records the requested target, including implicit headless rendering.
A tagged receipt for another target leaves the arm pending. Untagged failures
may settle an arm when rendering failed before target selection.
`presentation_witness()` reports `Unsupported` even on a physical Vulkan adapter.
The native completion path starts with submission for both targets. Only
the legacy arm samples local time for compatibility promotion. Run
`bash fixtures/linux-presentation/check-staged-receipt.sh <staged-root>`
after staging linux-host or linux-ime-atspi to check the actual C reducer
with a counting clock. This portable test excludes the compositor and GPU.
Other legacy sessions remain independent. Strict mode is opt-in, not a replacement
for current interactive compatibility. The standalone #128 wl_shm fixture
proves exact protocol feedback only for its own direct surface commits, not
Vulkan's internally managed commit. X11 Present association and compositor clock
conversion remain open. No production #125 or physical presentation GO.

## Measured single-line reflow on Blood 0.0.22

For bounded ASCII labels with built-in faces, use
`accept_prepared_measured` for the declaration. After changing font scale,
call `step_and_present_measured` or `step_and_present_measured_offscreen`.
Both remeasure the committed label, face and effective point size against
the live window. Poll the pending receipt before another submission.
An unsupported declaration or unstable backing prevents this step.
The general FreeType entry points retain their original default-size
capture and can produce different widths for explicit font sizes.

The measured regression in [host_tests.blood](../fixtures/linux-host/host_tests.blood)
uses a strict headless window and 18 pt labels. At 125% the legacy step
missed the measured width of `WWWW` by 40.54 logical points on software
Vulkan. The measured step checks both 125% and restored 100% within
0.1 point, rejects overlapping submissions and leaves offscreen receipts
unconfirmed. This test does not establish physical display timing.

When a frame also uses textures, call
`LinuxResourceBridge.step_and_present_measured_with` with its leases.
A pending receipt or unsettled flight returns `InFlightBusy`. Exceeding
the configured number of distinct textures per submission returns
`CapacityExhausted` before encoding. Repeated uses of one texture share
a slot. Settle through `poll_and_settle` before another submission.
In strict mode a submission alone cannot advance the accessibility
snapshot. Call `sync_confirmed_a11y` only after confirmed presentation.

## Accessibility bus recovery (#143)

The staged 0.0.22 adapter drops disconnected D-Bus references and clears
the old desktop identity. The pump, tree update and announcement paths
share a 500 ms retry interval. When DISPLAY is set and both
DBUS_SESSION_BUS_ADDRESS and AT_SPI_BUS_ADDRESS are absent or empty,
a failed retry slows subsequent implicit discovery to once every two
seconds. This bounds repeated dbus-launch attempts. Supplying an explicit
address restores the 500 ms interval immediately. A successful connection
clears the backoff. Offline writes return failure. Callers must
resubmit current state after recovery. No announcement queue is replayed.
Closing a window removes only its own registered paths on a shared bus.

The isolated C probes in `scripts/linux-ime-atspi.sh` run under separate
private session buses. Before this change, closing the established test
connection left status at 1. The regression requires status 0, no new open
across 20 immediate pump/update/announcement cycles, then one reconnect
and reception of the expected announcement from the new unique sender.
The fallback probe keeps another connection reference alive and verifies
path ownership across two window lifetimes. The registry test starts a separate
`at-spi2-registryd` in a private D-Bus session without a desktop.
Set `VEIN_REGISTRYD` to override the default /usr/libexec path.
An independent client calls GetChildren on the registry root and the
application frame before and after closing the adapter connection.
The registry must contain exactly one application under the current
unique bus name. The retained child must survive reconnection and
disappear after removal. A separate listener checks the announcement.

The Linux x86_64 replay used Ubuntu at-spi2-core 2.60.4-0ubuntu0.1
(package SHA256 `8de8d211ef7f517bb2182cf50bd25d36bfce546030f30519ebdfd230612cb209`).
The daemon remained alive throughout. Restart of the broker itself,
Orca speech and physical X11 idle CPU remain open.

## Visibility with an unsettled image (#143)

A pending session receipt or resource flight prevents both suspend and
resume. The caller receives `InFlightBusy` without changing visibility
or reclaiming the replaced texture. Settle through `poll_and_settle` and
retry the desired visibility. A strict API submission can settle the
lease without establishing that a frame reached the display.

Run `scripts/with-lavapipe.sh scripts/linux-host.sh "$pin22"`. The new
strict test failed on the original suspend path, then passed alongside
the compatibility path. [Headless](../evidence/linux-visibility-143/lane_headless.txt),
[Weston](../evidence/linux-visibility-143/lane_wayland.txt) and
[Xvfb](../evidence/linux-visibility-143/lane_x11.txt) observed one deferred
lease before settlement and one reclamation afterwards. Four leases and
four GPU uploads balanced at close in each lane. The
[first X11 run](../evidence/linux-visibility-143/x11-before-noreset.txt)
exited 74 opening a window during device recovery. The private Xvfb
now uses `-noreset` across last-client disconnect. All three probes
were run again with the same executable. These compatibility timestamps
measure local submission on llvmpipe. They cannot qualify scanout.

### Application zoom while a frame is pending

`LinuxSession.set_ui_scale` returns false while a submission awaits its
receipt. Keep the requested zoom, settle the receipt through the submitting
bridge, retry and call `sync_backing`. System resize notifications still
follow their existing generation change path.

In the strict image lease test, requesting 125% zoom previously cleared
the pending submission before its retired texture could settle. The 0.0.22
Linux native host and target replay went from 15/16 to 16/16 in headless
software Vulkan. It checks the same serial and layer survive refusal,
one texture is reclaimed, and zoom then succeeds and returns to 100%.

### IME cursor on hide and restore

After the in-flight checks, suspend clears the host cursor before hiding
the window. Candidate geometry and selection shortcuts require a confirmed,
enabled field with a current route and no outstanding backing request.
Synchronize the cursor again after the restored frame is confirmed.

The 0.0.22 headless compatibility fixture originally read an active native
cursor just after suspend. The corrected host, target and IME/AT-SPI suites
passed 20/20 in an isolated Linux container. The fixture reads the native
cursor while hidden and after resubmission, rejects copy, cut and paste
shortcuts during both intervals, then checks focus, text and reactivation.
No live input method, system clipboard or physical scanout was exercised.
