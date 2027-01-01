# Independent desktop overlay capability (#60)

**Decision.** Defer shipping desktop HUDs. After #21, consider an owned
display-only panel on AppKit and Win32 if a consumer needs it. Keep
interactive islands and Linux as separate capability probes. In-scene
overlays (#52) already use the same window and focus authority. An
external surface has its own display, lifecycle and presentation state.
No change is needed for #48 or the ordinary desktop gate.

## Platform constraints

| Host | Surface, stacking and focus | Input, display and teardown |
|---|---|---|
| AppKit | Request a borderless [nonactivating panel](https://developer.apple.com/documentation/appkit/nswindow/stylemask-swift.struct/nonactivatingpanel), [nonopaque window](https://developer.apple.com/documentation/appkit/nswindow/isopaque), clear background and a bounded [window level](https://developer.apple.com/documentation/appkit/nswindow/level-swift.property). Do not promise coverage across Spaces, secure surfaces or fullscreen apps. | [Ignoring mouse events](https://developer.apple.com/documentation/appkit/nswindow/ignoresmouseevents) applies to the window. Treat arbitrary regional pass-through as unavailable. Recompute placement in screen points from [visibleFrame](https://developer.apple.com/documentation/appkit/nsscreen/visibleframe) and convert to actual backing pixels on screen or scale changes. Order out, stop callbacks and close on the UI thread. |
| Win32 | Probe a per-pixel [layered window](https://learn.microsoft.com/en-us/windows/win32/winmsg/window-features) with [WS_EX_NOACTIVATE](https://learn.microsoft.com/en-us/windows/win32/winmsg/extended-window-styles). Request topmost with [SetWindowPos and SWP_NOACTIVATE](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-setwindowpos). Topmost ordering does not grant input focus. | On layered windows verify transparent hit behavior independently of visible alpha. Do not infer cross-process routing from HTTRANSPARENT. Rebind per-monitor geometry using the suggested [WM_DPICHANGED](https://learn.microsoft.com/en-us/windows/win32/hidpi/wm-dpichanged) rect. Hide and destroy the HWND on its owner thread. Refuse if the current swap chain cannot preserve alpha. |
| Wayland | Ordinary [xdg-shell](https://wayland.app/protocols/xdg-shell) cannot guarantee absolute placement or topmost. Probe [layer-shell](https://wayland.app/protocols/wlr-layer-shell-unstable-v1) only when advertised and permitted. Use an output anchor, no exclusive reservation and no keyboard interactivity. | Use an alpha-capable buffer and an empty or bounded [surface input region](https://wayland.freedesktop.org/docs/html/apa.html). Null restores the default region. Wait for configure, acknowledge it and map compositor-local coordinates through the viewport and [fractional scale](https://wayland.app/protocols/fractional-scale-v1). On output loss retire the role, then the surface. Honor outstanding buffer releases. |
| X11 | Require a compatible ARGB visual and [compositing manager](https://www.x.org/releases/current/doc/compositeproto/compositeproto.txt). [EWMH above and work area](https://specifications.freedesktop.org/wm-spec/latest-single/) are window-manager policy. Declare no input focus through [ICCCM](https://www.x.org/releases/current/doc/xorg-docs/icccm/icccm.html) and check the result. | Probe [Shape input regions](https://www.x.org/releases/X11R7.7/doc/xextproto/shape.html). Reconcile configured root coordinates and actual output pixels on every topology change. Unmap and destroy on the display connection. Refuse missing compositor or unverified focus behavior. |

Ordinary window ownership needs no observation of another process.
Never request screen recording, global input monitoring, accessibility
control or elevation for this feature. A compositor denial returns
Unavailable. The [native surface evidence](../evidence/native-surface-162/)
demonstrates why omitting a root fill cannot prove host transparency.
No desktop injection, game hook or display capture is in scope.

## Proposed contract and acceptance order

1. Probe once per host generation. Return independent flags for alpha,
   floating level, passive focus, output-relative placement and hit mode
   (none, whole window, bounded regions). Require every requested flag.
   Allow one display token, corner, finite logical inset and extent, and
   at most eight local input rectangles. No native handle crosses the API.
2. Allocate one ordinary Scene per accepted surface, charge its buffers
   against the existing owner resource ledger and reuse native receipts.
   On topology change invalidate the old backing and input generation.
   Clamp to usable bounds or hide on output loss. Enable input only after
   exact display confirmation. A drop leaves the prior confirmed frame
   intact. Closing invalidates offers, drains leases and detaches observers.
3. After a separate GO, run a 240×64 anonymous counter over a patterned
   sibling test window at 1×, fractional and 2×. Check corner alpha,
   partial coverage, underlying sibling clicks and unchanged key window.
   Repeat 100 moves, scale changes and closes. Require zero stale actions,
   zero remaining leases and no hidden redraws. Compare 30 s settled idle
   with 60 one-Hz updates and a no-panel control. Record process CPU,
   wakeups, submissions, p50/p95 display latency, allocation and backing
   bytes. Require zero idle submissions and one terminal receipt per
   submission. Do not infer desktop pass-through from headless readback.
