# Native combined CPU packet and mapping gauge witness (#140 / #165)

Tested source commit 00d36271c42adf05789aa1c8eecd24de32eb388f,
tree 72ddb854e29f71bd1ba24f43a07189f8bfbb8493 (clean); Blood source
checkout 0d07ddcf89721ce27cff19f8a346029fc0f28937, with exact pinned
UI tree and patch-header checks performed by the fixture stager.

Ubuntu 24.04 WSL2 kernel 6.18.58.1-microsoft-standard-WSL2,
Wayland client 1.22.0, Weston 13.0.0 headless Pixman, clang 18.1.3.
The first attempt with the distribution default GCC stopped before
native compilation on four inherited `-Werror=misleading-indentation`
diagnostics in the pinned CPU raster header. A second attempt used an
isolated PATH containing a private cc symlink to installed clang
(no changes to source, system compiler, or installed packages).

Run the existing unchanged fixture into a new output directory:

```sh
PATH="<private-clang-cc-directory>:$PATH" python3 fixtures/linux-presentation/run_fixture.py \
  --out <new-output-directory> --mapping-gauge \
  --cpu-core-source <existing-pinned-blood-git-source>
```

All four native clients exited 0. The two CPU-packet frames accepted
by the scalar pixel oracle and exact content-commit witness both
received DISPLAYED compositor events in negotiated RAW clock domain
4. No-feedback remained UNKNOWN; destroy remained DROPPED. These are
headless compositor protocol events, not physical scanout.

| CPU packet owner 3 (640x480) | Mapping | Scratch |
|---|---:|---:|
| Before disconnect (bytes) | 2457600 | 0 |
| Peak (bytes) | 2457600 | 1228800 |
| After disconnect (bytes) | 0 | 0 |
| Successful acquisitions / releases | 2 / 2 | 2 / 2 |

Both gauges valid and balanced, mapping closed. The runner verified
scratch was released after each accepted packet before native
submission, with a peak equal to one actual buffer, not the sum of
mapped backing. All other modes recorded balanced mapping only.
Weston exited 0; private socket removed, owned process group gone.

[Native numeric receipt](native-report.json) is copied byte-for-byte
from the runner (SHA-256 e8885265f80ee4dba98c355ec29094e8e886aaddd7f1395a2d4715336864ad7c).
[Artifact identity](artifact-identity.json) includes exact source,
protocol, header and binary hashes plus digests of retained private
build/log artifacts. The private logs are not distributed.

Scoped GO for actual native fixture accounting and cleanup; not a
production LinuxShell resource ledger, GPU residency, process RSS,
physical output, cross-platform acceptance or #140 closure.
