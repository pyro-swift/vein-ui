# Windows enqueue metadata (#126)

Run `scripts/win-inbox.sh <Blood-0.0.22-pin>`. The gate checks the
pinned patch manifests and compiles the [inbox fixture](../../fixtures/win-input-authority/inbox_test.c)
against the actual staged locked producer functions, with a reduced shell
and no Win32 dispatcher. It also runs the authority header tests.

Two adjacent resize records previously returned the second extent and
timestamp with sequence 1. The assertion requiring sequence 2 failed.
Resize and tick replacement now copy the new sequence and generation.
A move cannot merge across an input hold. The test crosses the ring end,
forces eviction and compaction, and checks surviving event metadata. It
also covers timestamp wrap, invalidating preedit on resize, rejecting
an old composition's commit after promotion, and a second independent shell.

On arm64 macOS the unmodified fd57f59 producer failed at inbox_test.c
line 37. The patched producer returned the following result.

```text
WIN_INBOX_COALESCE_HOLD_EVICT_OK
```

D3D11 renderer and Runner staging tests passed with the pinned renderer
415fa115a1b23ec2ff1b4430134447b8d0c219b1. The residency overlay also
passed before and after hash checks. This is single-threaded producer
coverage. Dispatcher scheduling, physical input and UIA require Windows.
