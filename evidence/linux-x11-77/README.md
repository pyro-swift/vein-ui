# X11 desktop scale (#77)

The [Linux run](results.txt) used a local offline x86_64 container with
Clang 23, Xvfb at depth 24 and Mesa llvmpipe (CPU), wgpu-native v29.0.1.1.
Run `CC=clang-23 VEIN_LINUX_WGPU_LIBS="-L/usr/local/lib -lwgpu_native" scripts/linux-dpi-plan.sh <0.0.22-pin> --x11`.
The gate starts a private X server with TCP disabled. Only the fixture
writes test properties, on that display. Do not run the fixture directly
on a desktop.

The [live test](../../fixtures/linux-dpi/x11_live.c) uses the staged
shell and wgpu renderer. A second XCB connection changes global resources,
announces an XSettings owner, changes and truncates its property, repairs
it, then destroys the owner. Deleting the remaining resource restores 1×.
Across 15 observations the fixture verified every pixel of alternating
green and red frames using XCB GetImage. Each effective scale or extent
change emitted one resize. Duplicate settings and shadowed resources
emitted none. The test explicitly draws even during idle checks.

At 175% desktop scale the 303 × 205 drawable mapped to 2770 × 1874
sixteenths of a point. A synthetic XCB button press at (299, 201)
produced (2733, 1837) in those units. Direct division by nominal density
would produce (2734, 1838). Adding 125% app zoom kept the drawable
at 303 × 205 and changed the logical extent to 2216 × 1499 sixteenths.
The [parser tests](../../fixtures/linux-dpi/x11_density.c) also cover both
byte orders, truncation at every byte, invalid lengths, types and DPI ranges.

This optional staging sequence exercises a virtual X server and software
Vulkan. Physical displays, window manager policy, retained Tree receipts,
assistive technology, and per-monitor DPI are outside this result.
