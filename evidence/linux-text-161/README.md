# Linux text readback (#161)

Run `scripts/linux-host.sh <0.0.22-pin> --headless-text22`. The native test
and standalone executable each run eight cases. Light and dark themes
exercise OutlineText and FreeType, with and without accessibility staging.
Both parts of “活动 Activity”, the input value and placeholder must differ
from aligned empty rows while their trailing regions stay empty.
The strict session must never promote an offscreen submission to displayed.

On e379b8c with these fixtures, sources were staged on macOS. An offline
Linux amd64 container ran the test and standalone executable using Clang 23,
wgpu-native v29 and llvmpipe. Engine d9ca396 and Blood 0.0.22 were fixed.
Both passed. These pixels cannot certify fallback font or glyph identity.

```text
ok listed=0 picked=1 executed=1 passed=1 failed=0 skipped=0 refused=0
LINUX_TEXT_PROBE_OK
a98f932f3395fedc563d48d711a6911ee6ac4eb416cd6b93948ba156d15fd39a  ws/fixtures/linux-host/text_probe.blood
1e5f6dd9a817331102bc5dad1084d11b407deefa0d8632df3280f38bb3b9b062  text-probe
```
