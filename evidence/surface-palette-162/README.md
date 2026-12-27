# #162 — explicit consumer surface background (portable slice)

Exact source `28e02e5000acc5a368fc4a7e46014f91d3dda528`, tree `ab05beae76644ffbc48db0a87245cb3016cf1825`, base
`b139d6b1fc260c88364016af5567ebeed9e0c182`. The previously pinned Blood
v0.0.22 UI workspace was copied into independent temporary staging, and the
compiler/sysroot SHA-256 matched the R4 pins:
`ebe937efe9b4639d2767c8978a81a69ca41f9a3b7ffab14624a953df24d551c4` and
`a3a0b3f0030d78f3f2c8b5f44d7ee8c0202586e443aa8e42e998e649ab2a5d48`.
No native window, compositor or visible surface was opened.

The new test was first refused on the old implementation because the
explicit surface_background field did not exist (exit2). With the narrow
root paint contract, the targeted test passed and all 22 existing/new
portable environment tests freshly executed and passed. The final test
checks the actual headless encoder's root quad at first draw order, exact
logical extent, palette color and nonzero text run ink in normal light/dark
and high contrast, the fractional-scale resize mapping, and no full-root
paint in both initial and restored transparent mode. Translucent HUD and
anchored overlay packets keep alpha and band identity throughout.

The ordinary host opts in through its existing environment interface; the
default remains transparent root paint. No canonical Windows patch,
backend clear, surface mode or presentation authority changes. This is
not actual native ink, corner pixel readback, OS transparency or physical
DPI/scanout qualification. #162 remains open.
