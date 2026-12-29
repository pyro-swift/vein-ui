# Blood 0.0.26 Windows D3D11 compatibility checkpoint

Blood source `5e39bf1df33b6f948a10ad29dc8060682bf0233d`, renderer source
`vertopolkaLF/blood-ui-d3d11@415fa115a1b23ec2ff1b4430134447b8d0c219b1`,
native tree `63c53dcb64cf92cdf9ff66f8253244e5e69895bb`.
The original MIT/Anomaly notices are retained.
The official Windows archive SHA-256 is
`99ce754484151e748bb0a02d67c5e2889c25ba56f1b1a805a28bc4d96d3f3cbb`;
compiler `580804f535ec219689eb722b37f3d7e0c6d2265040b2dc7744290341782568a4`,
sysroot `05e380ea85e8e08d84b704626e422ca90f207af7a0f12d9355c1bbb428621269`.

The exact [previous 1 Hz probe](../win-d3d11-blood25/REPRODUCE.md) ran on
the same AMD hardware, 960x680 physical client pixels, 12 seconds live,
5 seconds paused, with 12/0 UIA-observed ticks and normal exit in each lane.

| Renderer | Live CPU, one core | Paused CPU, one core | Live private WS (MiB) | Live RSS (MiB) |
| --- | ---: | ---: | ---: | ---: |
| Stock .26 D3D12 | 90.235% | 94.577% | 127.73 | 159.50 |
| .26 D3D11 hardware | 0.0% measured | 0.0% measured | 21.80 | 43.05 |

D3D12 hottest thread was AMD's UMD, not the UI thread. D3D11 trace
confirmed AMD hardware and WARP=0. A zero reading means no measurable
CPU-time advance at counter resolution. Both exact artifacts remained
unchanged:
- D3D12 `e0beedcaf7d89ea19df8e68c6742fab3c2ab11d434f40d8a3807923a43c40f6f`
- D3D11 `e6889e1ea97672d4bf651debe3ad2831660d5ff8c88634d3d1ea220e9f8642af`

The only new compatibility surface is theme selection/clear, the .26
capability mask and native package linkage, on top of the existing pinned
renderer overlay. Apply `scripts/stage-win-d3d11.py <workspace> <renderer>
--blood-version 0.0.26` to a pristine source archive before
`scripts/stage-blood26-portable.sh`. Immutable .25/.26 rollback, refusal and
postimage gates passed. The composed .26 selected workspace verifies
51 exact files, replacing the two routes/step digests with the corresponding
portable postimages.

This fixture is not Aortask. The renderer selection remains explicit; no
Vein receipt adapter or unqualified UI capabilities are advertised by this
stage. Full native consumer performance and interaction gates remain separate.
