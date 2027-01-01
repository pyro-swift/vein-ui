# Wayland zoom and wgpu readback (#77)

The [run log](results.txt) records a local offline Linux amd64 container,
Clang 23, wgpu-native v29.0.1.1 and Mesa llvmpipe (CPU). The command was
`CC=clang-23 VEIN_LINUX_WGPU_LIBS="-L/usr/local/lib -lwgpu_native" scripts/linux-dpi-plan.sh <pin> --gpu`.
The pin is Blood 0.0.22 at 0d07ddcf89721ce27cff19f8a346029fc0f28937.

- The portable planner checked 5,957 density and zoom pairs on odd axes,
  bounds, missing capabilities, repeated observations and generation changes.
- The native fixture called the staged shell and configure callbacks with
  intercepted protocol requests and a recording GPU resize function. At
  125% zoom and 150/120 density the callback sent 1293 × 1318 logical
  sixteenths and 126 × 129 physical pixels to that function.
- A separate test called the actual wgpu implementation on an offscreen
  texture, checked every pixel of a solid quad at six densities and on
  return to 1×, then checked integer resize after leaving exact mode.

No display server, physical GPU, input device or compositor receipt was
involved. The optional patch applies to the pinned DPI staging sequence.
Integration with the strict host, real surface acquisition, glyph quality,
monitor switches, X11 and panels remain separate work.

The isolated fd57f59 replay first lacked the library, then compiled the
stub when only the shared library was mounted. The GPU gate now checks
for both WebGPU headers before linking. With the matching v29 headers
and the shared library digest above, all seven readbacks and the return
to integer resizing passed on llvmpipe.

### Stationary pointer regression

The original log predates the pointer correction. In the native callback
test, motion at (99.75, 101.25) precedes a change to 125% zoom and a
101 × 103 destination. No subsequent motion is sent. On cbe863d the press
still used the old horizontal coordinate of 1596 sixteenths. The corrected
adapter stores surface coordinates and projects on delivery. Both left
button transitions now match the new 1293 × 1318 logical endpoints.
The offline clang-23 replay also passed all seven llvmpipe readbacks.
This exercises protocol callbacks directly, without physical mouse input.

### Text cache across scale changes

The offscreen test in `scripts/linux-dpi-plan.sh <pin> --strict-x11`
draws “Wi 42” at 13 pt. Each of ten transitions compares visible ink
and every RGBA byte across an existing renderer, a repeat draw and a new
renderer. Three changes hold the backing at 126 × 129 pixels and vary
only application zoom. Ink counts at zoom 75%, 160% and 125% were 94,
443 and 242. Returning to the original density restored 170 ink pixels.

On the merged Linux adapter the offline llvmpipe replay passed all ten
comparisons. Removing only `ui_text_set_scale(g->text, next_sc);` from
a disposable staged wgpu_linux.c made the fresh-renderer assertion in
`compare_text` fail. This covers cache reuse for this short Latin sample.
Font fallback, registration and physical display profiles remain separate.
