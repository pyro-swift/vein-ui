# Strict Blood/tree bridge: first actual native NO-GO

Exact source `4cb66bd4453facbf8e970251414199e1e769bdd3`, tree
`577fb586696f548a83b27bb8383c39dfbbe136a7`, parent main
`2a35232be9c08635c3e165ea626b6a1a4813d402`.

Existing pinned Blood 0.0.22 compiler (source 0d07ddcf89721ce27cff19f8a346029fc0f28937,
UI tree 7111e3714d6d4dee768ee731dde412490493e1c9), verified all ten staged
patch before/after manifests. Clang 23.1.7 x86_64-pc-windows-msvc normal and
strict D3D12/shell objects compiled under strict warnings; actual
`blood build vein_win_strict_session.main` linked successfully.
Only scratch package C flags enabled the four existing diagnostic macros.

| Artifact | SHA-256 |
| --- | --- |
| Blood compiler | `c2126a3dcee206c40d7cc2f692b40ea5d200628b51aa944fc9017a485e36823c` |
| Windows sysroot | `c7fcd24820b1153a14baca8e3bcf02f985ccaac5381e4766b3aa3bb67ef456dd` |
| Source archive | `7166c62be52e15a7c9b502a6cb9b0260d97fe80fe49fa5472dfe0e89b231569f` |
| Original package | `11909de8ba39a7bd09509fad43313c8a4202e412b213f3eaeb5c573742e92103` |
| Staged diagnostic package | `ef0a5cd8f37ac50733742b06beee08766d88213a720a3af13d35b3e94bb49106` |
| Session source | `7fabbcbe59f7bf581aaa94b81809c97ba83a87154894613925f3ed2aa384e006` |
| Launcher source | `7640d4c33ba2c4150e5850e12136d0af10c7558ea17a7f9f7dcc0f575827a0b7` |
| Exact linked executable (1,291,776 bytes) | `d919f3b92710b27fdc05f6815ac77ad0103db767a45baeedc6b5adbdb2a2f38b` |
| Strict D3D12 object | `09350dcc8f59044cc1e85fdf4c66f533ff3623ef27e80e3681b15ea557d86ad1` |
| Strict shell object | `287c34680bf5d47843caa6fe4fac57fa69314c666457e2e20866fc6002254c3d` |

One approved owned hidden process-local WARP-selected fixture, 60-second
retained-child watchdog. Natural exit 101 after 163 ms; actual own child
reaped. No retry. Exact allowlisted stdout:

```text
BLOOD_STRICT_SESSION_CLOSE_UNRESOLVED
```

Stdout one line SHA-256
`722d200aa7074fd8fd78b385fa11c4f60646273e275abddc4b6a9c9084357267`.
Stderr 717 bytes SHA-256
`9fb94ea47d185be8c72133b3ae7f33167e7472396728e634c65ac5b9600bbb08`.
Raw stderr retained locally, not published.

The marker does not identify the failed phase. It proves the first attempted
final close was not confirmed; reaping a failed process is not native GPU
retirement/owner cleanup evidence. A source hypothesis (not an observed cause)
is the fixture exhausted 1024 tight nonblocking polls before the real WARP
text-frame fence, followed by immediate failed close without an exact drain
attempt. The next source revision adds diagnostic-only bounded actual
same-fence wait, phase codes and bounded exact cleanup, without assuming that
the hypothesis is true. No physical display, input, image, production-route
or native cleanup qualification. No user process or system setting action.
