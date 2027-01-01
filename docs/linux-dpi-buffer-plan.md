# Linux backing plan: partial adapter slice (#77)

This optional stage adds an internal buffer planner and calls it in the existing pinned Blood Wayland shell. It binds both advertised `fractional-scale-v1` and `wp_viewporter`, observes per-surface preferences, preserves raw configure extents, and stages buffer scale + viewport destination with the matching target. No second renderer or public scale setter. Existing default build stages are unchanged; this stage is opt-in pending native integration.

**Supported candidate subset.** Ordinary xdg windows use the acknowledged surface axes, compositor density in 120ths and application zoom in thousandths. At non-unit zoom both raw axes must be positive and agree with the current rounded engine dimensions. At unit zoom a zero axis uses the client size. Panels, mismatched configures and unsupported plans retain the diagnosed integer fallback.

Run `scripts/linux-dpi-plan.sh <0.0.22-pin>` for portable arithmetic. On Linux add `--native` for intercepted Wayland requests or `--gpu` for an additional offscreen wgpu test. The latter needs wgpu-native v29, HarfBuzz, FreeType and Fontconfig. Use `VEIN_LINUX_CPPFLAGS` and `VEIN_LINUX_WGPU_LIBS` for private headers and linker flags. These modes do not install dependencies or connect to a desktop. See [measured results and scope](../evidence/linux-zoom-77/README.md).

## The host's narrow obligation

The [fractional-scale protocol](https://gitlab.freedesktop.org/wayland/wayland-protocols/-/blob/main/staging/fractional-scale/fractional-scale-v1.xml) defines a preferred scale in 120ths; the [viewporter protocol](https://gitlab.freedesktop.org/wayland/wayland-protocols/-/blob/main/stable/viewporter/viewporter.xml) defines the surface-local destination and double-buffered commit. Both must be available. Before the first preferred-scale observation the source is explicitly waiting on an integer fallback; absent either global the source is integer-only. Invalid observations or unsupported target dimensions return failure, never a clamped fractional result advertised as exact. The 0.25–8 density and 1–4 integer limits match supported Vein/pinned Blood ranges; change those bounds only as part of actual host capability qualification.

For a 101×103 compositor-configured surface and 1.25x density, the plan is 126×129 backing px, buffer scale 1, destination 101×103. App zoom 1.25 must not first turn 101×103 into rounded 81×82 engine points and then multiply by 1.5625; that yields 127×128. The optional zoom patch passes 1293 × 1318 sixteenths of a point to the logical viewport and 126 × 129 physical pixels directly to the existing wgpu target. The effective text scale is 1.5625. Resize, repaint, pointer and IME mapping use the same quantized endpoints. A mismatched acquired texture is released before drawing. The exact plan enforces the actual dimension limit and a 33,554,432 pixel ceiling. App zoom is a separate mapping from engine coordinates to surface-local extent. The existing Tree owns logical projection and frame lifetime (#76).

The planner returns exact target width/height, requested source, buffer scale and viewport destination (unset -1/-1 for integer fallback). Extent match alone does not authorize presentation: the existing renderer must use the same owner-specific observation and its actual current drawable must have the requested extent. An old buffer that happens to have the same size is not proof of a current frame. A failed plan leaves the previous plan unchanged. No polling or compositor-global changes.

The optional Wayland shell tracks an internal, owner-thread backing generation across logical extent, renderer input extent/effective scale, nominal density, buffer scale and viewport destination. The existing pre-presentation compositor wait now captures this generation and rejects a frame if any of these values changed during the wait, even if callbacks returned the tuple to its previous value (ABA). Identical observations do not advance the generation; saturation fails closed. This strengthens the pre-wait submission guard only. It is not a receipt, a device-recovery guarantee, or a proof of compositor display. See [wait-generation evidence](../evidence/ticket-77-wait-generation/README.md).

## X11 global desktop scale

The optional XCB patch follows the [X11 setting priority](https://doc.qt.io/qt-6/highdpi.html#configuring-x11)
and [XSETTINGS selection and property protocol](https://specifications.freedesktop.org/xsettings/latest/).
It watches the X screen’s settings manager and root properties. The
integer `Xft/DPI` value uses units of 1/1024 dpi. A missing or invalid
setting falls back to literal decimal `Xft.dpi` in RESOURCE_MANAGER,
then to 96 dpi. Reads are limited to 64 KiB each. The supported global
range is 48–384 dpi. Wildcard X resource matching is unsupported.
The adapter does not infer DPI from RandR dimensions or physical size.

At open, logical size and desktop density determine the requested pixel
extent. On a settings change, an ordinary window keeps its actual XCB
drawable and recomputes logical dimensions. Application zoom remains
independent. ConfigureNotify for other windows is ignored. Shader viewport,
repaint and pointer normalization use the same 1/16-point endpoints.
This policy applies across an X screen and cannot guarantee mixed DPI.

Run `scripts/linux-dpi-plan.sh <pin> --x11` to add an isolated Xvfb
session after the GPU gate. It requires xvfb-run, xauth and the XCB RandR
development files. See [X11 results](../evidence/linux-x11-77/README.md).

## Strict submission and resize (#77 and #125)

Run `scripts/linux-dpi-plan.sh <0.0.22-pin>` with one option below.
The script composes the optional DPI patch with the pinned Linux host and
IME adapter, checks both sides of the merge against digests and tests the
receipt reducer before building. Run on Linux with clang-23, wgpu-native
v29 headers and library, and the chosen disposable display server.

| Option | Observed behavior |
|---|---|
| `--strict-x11` | Xvfb rejected the scene armed before zoom changed and returned to its original value. The next scene produced one submission with no display timestamp. |
| `--weston` | A 303 × 205 surface at integer scale 2 used 606 × 410 pixels. Hiding dropped the armed scene and remapping created a new layer. |
| `--sway` | Eight transitions across fractional scales and two virtual outputs dropped eight stale scenes. Idle observations preserved layer identity. Left, right and middle clicks at a stationary point matched the viewport at 100%, 75%, 125%, 160% and back to 100%. Hide and remap also passed. |

The offline amd64 replay staged sources on macOS and ran the compiler
and display steps under Linux with llvmpipe. The Xvfb and Weston image
lacked Sway. The Sway run used a separate offline image. Wayland pointer
tests invoke listener callbacks directly. Frame callbacks establish
readiness for another frame only. Strict submissions carry no display time.

## What remains before #77 can close

- Verify physical monitor transitions, desktop settings changes and window manager size policies. Check text and cache invalidation, the retained Tree's input mapping and presentation evidence separately.
- Exercise removal and re-advertisement of Wayland globals. A removed global may still have a live bound object. The planner's detach test covers availability inputs only.
- Validate layer and HUD geometry, zero configure axes, subsurface rounding and compositor preferences independently of top-level surfaces.

The adapter remains opt-in. The default host and release requirements are unchanged.

## Retained window scale

The Linux session reads scale, pixel dimensions and layer generation from
one renderer identity. At 125% a 303 × 205 logical window has a 379 × 256
backing. Inferring the scale from one rounded axis would yield 379/303
(about 1.250825). Keep 1.25 for layout and use the actual endpoints for
coordinate conversion.

Run `scripts/linux-host.sh <0.0.22-pin> --sway-tree22` for the strict
window case. A private Sway 1.11 output sent preference 150/120 and the
client created 379 × 256 buffers for a 303 × 205 viewport. The Tree saw
1.25. The submission carried no display confirmation and the click was
rejected as unconfirmed. This gate requires both the test's success marker
and the staged source and binary hashes.

The default Linux host tests exercise a separate confirmed headless
frame. Pixel center x=378.5 hit the button and delivered action 77 once
on release. The logical right boundary x=303 acquired no capture.
The offline amd64 replay used Blood 0.0.22, engine d9ca396 and llvmpipe.
One receipt target test and twelve host tests passed. Physical pointer
delivery, glyph quality and compositor presentation time remain unverified.
