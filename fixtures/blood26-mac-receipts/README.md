# Blood 0.0.26 Mac Metal receipt candidate

Apply the exact portable stage, then the optional `scripts/stage-blood26-mac-host.sh`
to a disposable verified source archive. The stage retains the upstream direct
glyph/icon upload implementation. It neither enables the CPU renderer nor
grants input from an unconfirmed drawable.

Source is Blood `5e39bf1df33b6f948a10ad29dc8060682bf0233d`. The receipt
patch SHA-256 is `ddf8474999d4451a989283962782d8b598c591f254b5949ae83e8c3f37005eb0`.
All six native/Runner preimages, postimages and the thirteen portable postimages
are checked by the helper.

Use the verified official macOS arm64 compiler and std-store in
`scripts/prepare-blood26-portable.sh`. Include the normal package dependencies
and `pkg/ui/app` in the disposable workspace, then copy
`receipt_tests.blood` into `pkg/ui/app/` and `headless_identity_tests.blood`
into `pkg/ui/`. Run the two files with a fresh native verdict cache and an
owned, logged-in window only when foreground testing is permitted.

Pure exact receipt validation, offscreen device/layer-zero identity, and
synthetic windowless admission tests passed. The existing ordinary visible
100 ms timer fixture returned RED once and GREEN once under diagnostic
instrumentation. A separate controlled fixture verified quiescent click,
split click across an actual accepted paint with unchanged target, binding
and geometry, distinct receipt stamp, stale-event refusal, fresh release,
resize and hide. Diagnostic instrumentation is not part of the patch.

The optional stage is a qualification candidate, not a selected native
product profile. Uncontrolled live input still requires a matched ordinary
consumer regression, and physical/native product release is not implied.

## Accepted-frame trace

For the bounded synthetic window, run:

```sh
scripts/run-mac-onscreen-gates.sh /path/to/blood-v0.0.26-pin --accepted-frame
```

The gate adds a checksum-locked diagnostic overlay to the optional Mac stage.
Normal staging has no trace service or output. In an instrumented binary,
only `VEIN_TRACE_ACCEPTED_FRAME=1` enables numeric stderr records. No
application code, Kit API, or display policy changes. Remove this overlay
once stock Blood provides an equivalent confirmed-window observation with
actual backing scale and the same gate passes unpatched. See the
[receipt analysis](../../docs/accepted-frame-observation-research.md).
