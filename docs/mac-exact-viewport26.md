# Fractional document viewports on macOS

On a 2× backing store a 241 × 183 point ordinary window has a 482 × 366
pixel target. At 125% application zoom its logical width becomes 192.8
points. Stock Blood 0.0.26 rounds the logical extent before computing its
readback size, reporting 483 × 365. This is not evidence that Metal stretches
the entire window bitmap. The same rounded extent also feeds frame uniforms.

The optional stage measures the document view's backing extent with AppKit,
uses the same 1/16-point logical viewport as the resize event, and rejects a
drawable of the wrong size. It reuses the existing Metal renderer and receipt
identity. Logical size constraints are preserved. Exact receipt arming refuses
unsupported document targets (over 16,384 pixels per axis or 33,554,432 pixels
in area); panels retain their existing path. Querying geometry does **not** certify that the compositor displayed
it. The retained Vein Tree and its input policy are unchanged.

Run `scripts/mac-native-scale26.sh <official-0.0.26-pin>` on an arm64 Mac.
The gate compares the same hidden ordinary window with and without the patch;
it also checks native Metal offscreen output separately. The composed patch
is applied only to the disposable test workspace, after the ordinary receipt
and image retirement stages. No foreground window is opened.

**Optional, owner-run preview.** Run `vein-dpi-owner` from the printed evidence
directory. Click **Tap** at 100%, 125%, 175%, 200%, then again at 100%.
Each click should add exactly one; check that the text and button edges stay
sharp and that the hit target follows the drawing. If you have two displays
with different native densities, drag the open window to the other display
and back; tap once on each. Click **Quit** to close. The synthetic fixture
prints prepared geometry and tap counts only. Record the display transition
separately from a zoom on the same screen.

This gate does not qualify the retained Tree's cross-generation input,
physical display presentation, Windows PMv2, or the whole of #76.
