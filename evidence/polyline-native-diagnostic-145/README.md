# Direct WGPU headless polyline receiving witness (#145)

Separate diagnostic from the Vein portable planner. No Tree commit,
production host adapter, native ABI or default renderer change. The
retained direct upstream ui.Scene draws 21 synthetic 60-position series,
omitting two samples per series (positions 17,47). Every adjacent known
pair is one opaque line; 1,155 strokes, 84 deliberate missing intervals.
No metrics or data from the user or OS processes are sampled.

Actual Ubuntu 24.04 WSL2 kernel 6.18.58.1, Linux x86_64 pinned Blood
v0.0.22 source 0d07ddcf89721ce27cff19f8a346029fc0f28937, pkg/ui tree
7111e3714d6d4dee768ee731dde412490493e1c9, using the private staged
Blood/Vein inputs from the independently qualified TM3 WGPU lane
(Vein reference 2a35232be9c08635c3e165ea626b6a1a4813d402). Use the
matching pinned staged packages and compiler, isolated caches/runtime,
explicit lavapipe Vulkan ICD and no DISPLAY/WAYLAND_DISPLAY. Create
a scratch workspace containing pkg/ui, pkg/ui/authority, pkg/ui/doc,
pkg/ui/handoff, pkg/ui/render_plan, pkg/ui/tokens, pkg/abi, pkg/verify,
and this diagnostic package. Build vein_polyline_native_witness.main
and invoke its binary with one fresh PNG output path.

The first scratch build refused a missing Env service declaration
before any executable existed. It was corrected, compiled, and run
once under a 20-second timeout. No visible window or physical display.

| Witness | Result |
|---|---|
| Actual encoded StrokeInst count | 1155 |
| Canvas dropped commands | 0 |
| Stroke payload | 73920 bytes |
| Native readback | 960x192 RGBA, 737280 bytes |
| Independent bright midpoint marks | 1155/1155 |
| Missing-interval dark midpoint checks | 84/84 |
| Native exit | 0 |
| Native stderr | 0 bytes |

Exact native readback confirms every expected segment midpoint and no
false connecting midpoint at any gap. It is not an antialiasing or
full visual comparison. The existing WGPU initial stroke capacity is
4096 (262144 bytes at 64 bytes per instance); it can grow but may
truncate if storage is short. This one run is safely within the
existing allocation, exact packet + pixels, not a general receiving
capability or performance decision. No physical scanout, presented
Tree authority, Windows CPU, Mac, Web or 16-core product parity claim.
The generic Tree 512-stroke cap remains unchanged.

Compiler SHA-256 00ef5d447d5caaf6ee633e00cf645aeb4904c7fd9f0e381145721d99067bfc88;
sysroot index 60311d420d7c5e1d833e429e320a613d3bebb85a00a87cb1d710b74d419211af;
actual staged wgpu_linux.c b991772f20eb395faabf2c9c563e428da3a5cee573c100771afe31de883f119e;
ui_types.h 653f6a698ece2b21ea0c631c396ff56f465affcc02e362297194cc9c2af26426;
lavapipe ICD manifest 70d49f7fd41a7593a4e283543ed4855c139c700e5c1b31792f56e9576ede2398;
native binary 37a1f63bd37134ac669a9a9a10a68e8f99b24f19bbddbbde61458b54d77a1dd4 (1170288 bytes);
initial compile refusal log c746bc59e7a38e56157db1a10a53134341d37c4b788b4a1780db2015858b52cd;
successful compile log 07babd11bbb7232afedaf7f027fa4a2cb90b9c1bf61677dd22ef3e0ce48f1bb8;
empty native stderr e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855.
Raw build logs retained privately.

Independent review downloaded the exact synthetic archive (SHA-256
`97d56006e4c344a7431e991178a7e9703ea64ef60133132cfc33f0cab90441c4`),
verified every manifest digest, and decoded the retained PNG independently:
1,155/1,155 expected bright midpoints and 84/84 expected dark gap midpoints.
This verifies the recorded diagnostic only; the source was not rerun.
