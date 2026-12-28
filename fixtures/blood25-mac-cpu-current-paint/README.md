# Blood 0.0.25 Mac CPU current-paint checkpoint

Optional diagnostic for #201, #124 and #189. Reuses the Mac CoreGraphics
CPU painter and ordinary Runner from the earlier CPU lane; the stock pin
and default renderer are unchanged. Apply exact #205 atlas workarounds
and the [#207 ordinary authority stage](../blood25-mac-ordinary-authority/)
first. Then apply `scripts/stage-blood25-mac-cpu-current-paint.sh`
to that disposable workspace. Discard it on any failed stage check.

CPU route admission follows the current installed bitmap's actual layer-paint
witness, window identity, generation and geometry. It is not a compositor
`Displayed` receipt, and CPU events do not grant Metal receipt authority.
Resize, hide, close and blur revoke admission; fabricated raw host input
is refused. Unsupported split overlays retire CPU routes. External
accessibility, IME, clipboard, modal/menu parity and physical input remain
unqualified. The full .25 engine/Kit migration and release gates remain open.

## Reproduce the two owned native fixtures

Use the exact source tag and verified compiler/std-store specified by #207.
Add `pkg/color`, `pkg/gpu`, `pkg/motion` and `pkg/ui/app` to the workspace
members as needed; retain all upstream package dependencies. Run native
windows serially and only if an owned-window test is authorized.

With `repo` pointing to this Vein checkout and `ws` to the staged Blood
workspace:

```sh
p="$ws/pkg/ui/mac"
xcrun clang -std=c23 -fobjc-arc -Wall -Wextra -Werror -O1 -I"$p" \
    "$repo/fixtures/mac-native-cpu-paint/probe.m" \
    "$p/shell_mac.m" "$p/metal_mac.m" "$p/a11y_mac.m" \
    -framework Cocoa -framework Metal -framework QuartzCore \
    -framework CoreText -framework CoreGraphics -framework ImageIO \
    -framework UniformTypeIdentifiers -framework Carbon -framework CoreVideo \
    -framework IOSurface -o "$ws/cpu-host"
env -u BLOOD_UI_CPU_INTERACTIVE "$ws/cpu-host"

mkdir "$ws/cpu_runner_probe"
cp "$repo/fixtures/blood25-mac-cpu-current-paint/"{package.blood,main.blood,owned_input.m} \
    "$ws/cpu_runner_probe/"
# Add "cpu_runner_probe" to the workspace members.
cd "$ws"
BLOOD_NO_VERDICT_CACHE=1 blood --all-errors build cpu_runner_probe.main -o cpu-runner-probe
BLOOD_UI_MAC_CPU_RASTER=1 BLOOD_UI_CPU_INTERACTIVE=1 ./cpu-runner-probe
```

Fresh native C fixture: 11 accepted frames, 11 actual layer paints, 11 bitmap
installs, 2 refused frames; resize, hide/restore, no Metal device and native
close. Exit 0: `MAC_CPU_HOST_OK accepted_bitmap_not_receipt read_only no_metal native_close`.

Fresh ordinary Runner fixture: the test queues an AppKit event to its own
window only. It accepts one exact control press after current-paint admission,
rejects raw host injection and verifies resize/hide retirement. Exit 0:
`CPU_OWNED_CURRENT_PAINT_OK routes=1 presses=1 resize_hide_retired=1`.

## Preliminary stock-shaped Aortask native diagnostic (NO-GO)

Prior Aortask/Kit #207 consumer stage (Aortask
`7383291453a7787466ce0979f6bb8720cc718283`, Kit
`2aad63cf6feaa81db5c164bc6e6e7c1dbb4f79fd`), with exact #259 collector
from Aortask `8e313f80f09b2ea83b2f4132726abb27e8c59586`. The test-only
fixture exclusions disclosed in the #207 diagnostic remain unchanged;
they are not an acceptable production packaging path. Binary SHA256
`db52c713c7e871df3459b68286cb48778acadcf0961a5ab8b67166cbca70ea19`,
2,477,600 bytes, visible owned native window, exit 0. Same 12.0056s
concurrent live interval, 13 readings each. Existing Activity Monitor
view/cadence were not independently verified, so this is not a matched
release gate.

| Metric | Aortask diagnostic | Activity Monitor |
|---|---:|---:|
| CPU, % one core | 3.79 | 1.10 |
| RSS p95 MiB | 116.97 | 66.52 |
| Physical footprint p95 MiB | 51.11 | 89.16 |

RSS still fails the existing budget. Stock Pause/minimized measurements are
BLOCKED without AX trust. No release qualification or default change.
