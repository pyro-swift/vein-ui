# Strict Blood/Windows tree bridge: corrected hidden WARP-selected GO

Exact tested source `175da6582220a15d9a1b3a3737d344f98cb0287d`, tree
`4f5b1549356ee514d45ef8e042c0e9b0d7ed4a5b`; parent
`4cb66bd4453facbf8e970251414199e1e769bdd3` is the separately retained
[original NO-GO](../windows-native-blood-bridge-4cb66bd/README.md).

Same pinned Blood 0.0.22, exact upstream source/tree and verified ten
staged patch pre/post manifests. Same compiler/sysroot/source archive and
diagnostic-only package flags as the first run. Clang 23.1.7 normal and
four-macro strict D3D12/shell objects compile under -Werror; actual
`blood build vein_win_strict_session.main` links, exit 0. Portable
host/fixture check and exact Tree text/image test previously passed.

| Artifact | SHA-256 |
| --- | --- |
| Compiler | `c2126a3dcee206c40d7cc2f692b40ea5d200628b51aa944fc9017a485e36823c` |
| Sysroot | `c7fcd24820b1153a14baca8e3bcf02f985ccaac5381e4766b3aa3bb67ef456dd` |
| Source archive | `7166c62be52e15a7c9b502a6cb9b0260d97fe80fe49fa5472dfe0e89b231569f` |
| Original package | `11909de8ba39a7bd09509fad43313c8a4202e412b213f3eaeb5c573742e92103` |
| Staged diagnostic package | `ef0a5cd8f37ac50733742b06beee08766d88213a720a3af13d35b3e94bb49106` |
| Session source | `7fabbcbe59f7bf581aaa94b81809c97ba83a87154894613925f3ed2aa384e006` |
| Launcher source | `050fb5851230d8e68d0b3a15e88385231019fa7b08c793bea80af0a2a973397f` |
| Actual fixture source | `0ad2cbb720dbc8814bef6c5c90f26707befed98bfbc834d009e0c7b78d0e2196` |
| Linked executable (1,296,896 bytes) | `42867c6b520ec405fe4f28673d7a14124c8e757500be8e03d4850063ce39aa89` |
| Strict D3D12 object | `8401279241323dc51c65196dfd8dd6bdfdbe95187d8d622e050ed75bf74f69cb` |
| Strict shell object | `110e3ca4f40c138662f24cd3528c5baee8144cfdd143ab42aa898364a3dd5f79` |

One separately reviewed and approved owned hidden WARP-selected fixture,
60-second retained-child watchdog. Natural exit 0 in 145 ms; own child
reaped. No repeat. Allowlisted stdout:

```text
BLOOD_STRICT_PHASE=0
BLOOD_STRICT_TREE_NATIVE_RETIREMENT_ACK_OK
```

Stdout two lines SHA-256
`066108f74d62a57dbcf4033eb52e0724ab085a861386d2fc4cf601b84e261ed0`.
Stderr zero bytes SHA-256
`e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855`.

Actual Blood retained Tree/encoder rejects Raster before flight
reservation, commits rect + ordinary text, reserves native serial and
exact logical flight, arms and executes a no-image offscreen D3D12 packet.
Second submission is blocked; close requested with a pending logical
flight returns the same linear owner and seals new work. Bounded exact
same-fence observation settles the logical flight and acknowledges native
terminal evidence; fixture verifies one completed and zero in-flight
logical records. Late commit/submit refuse; typed close retires the
original strict shell and frees the linear logical owner. It succeeds
only after the exact close acknowledgment. This is end-to-end diagnostic,
not pixel/visual fidelity or production UI authority. Actual adapter
identity is not separately emitted here; prior same hidden shell fixture
verified WARP. No physical display/scanout, image uploads, real device
removal, foreground/user window, input, driver/settings modification,
default activation or hosted CI. Root cause of the prior NO-GO is not
independently proven by this one corrective pass.
