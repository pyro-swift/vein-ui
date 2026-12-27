# Per-node typography (#172) native WSL headless witness

Exact Vein main 5ddd67188f3abc93dd46688112dcf34178c24beb, tree
65221be2508c4738a950fa8985d49ab587cacc66. Pinned Blood source
0d07ddcf89721ce27cff19f8a346029fc0f28937, UI tree
7111e3714d6d4dee768ee731dde412490493e1c9; existing staged WGPU software
Vulkan (lavapipe), isolated headless Linux target. Standard package build,
initial invocation used a file instead of the package entry and failed before
a native executable was produced; corrected package entry built successfully.
Two bounded runs exit 0 and stderr empty. No user display, no native
presentation receipt, no user data.

This is a fixed-box portable Tree-to-native-raster proof, not native Hug
measurement, GPU hardware, paragraph layout, or general font-family parity.
Blood Window actual host advance and ascent are measured independently of the
OutlineText layout used by the fixed boxes. Native readback dimensions and
captured PNG are actual. Pixel parser checks eight actual row bounds against
run geometry and advance-derived horizontal alignment with bearable bearing
tolerance, then checks Latin hierarchy and identical centered/right-aligned
22pt widths. The last row is a deliberate retained failure: four CJK
characters encoded as 12 UTF-8 bytes rendered four missing-glyph boxes.
The system had no fontcfg language match for zh-cn (fc-list empty; fc-match
DejaVu Sans). Do not count that row as successful CJK content or bold
qualification. No fonts installed, no workaround attempted. This does not
disprove shaping on a host with an actual CJK font. Text run face 3 was
transmitted, but its CJK appearance is not qualified.

Actual scenes: 1x backing with font_scale 1.0, and 2x backing with independent
font_scale 1.25. Fractional native backing is not available in the pinned
Headless BackingScale enum (1x/2x only); previous portable matrix is separate.
