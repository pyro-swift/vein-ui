# Local verification

Follow [ADR-0006](../docs/adr/0006-prefer-upstream-releases.md). Daily work, CI and releases use Stable Blood 0.0.26 for the portable engine and each qualified native pin. [Blood v0.0.30](../evidence/blood30/README.md) is Candidate only.

Run `scripts/check-blood30-stock.sh "$pin"` for the isolated Candidate layout check.
The [frozen dev experiment](../evidence/blood-head/pin.txt) used commit 2843736. Its version string does not identify the official release.

Run `scripts/local-grid27.sh "$pin27"` for [direct and retained local reflow on the opt-in 0.0.27 focus profile](../fixtures/blood27-local-grid/README.md).

Run `scripts/line-geometry27.sh "$pin27" "$font_directory"` for [ordinary Metal and DOM line baselines and ink](../fixtures/line-geometry27/README.md).

Run `scripts/panel27.sh "$pin27"` for [measured content height and the historical direct orphan-focus counterexample](../fixtures/panel27/README.md).

Run `scripts/anchor-flow27.sh "$pin27"` for [explicit anchored out-of-flow sizing and native controls](../fixtures/anchor-flow27/README.md).
Run `scripts/autofit-preferred27.sh "$pin27"` for [preferred fractional auto-fit](../fixtures/autofit-preferred27/README.md), and `--parent` for its independent hard-minimum negative replay.

Run `scripts/web-anchor-flow27.sh "$pin27"` for [the measured Web anchor-flow and cap qualification](../fixtures/web-anchor-flow27/README.md). Use `--hover` for the [delayed hover and real sibling pointer crossing](../fixtures/web-hover-flow27/README.md). Use `--range-slider-candidate` for [declared range slider semantics and accepted keyboard routes](../fixtures/range-slider27/README.md). Use `--field-keys-candidate` for [masked field direction grants and live composition protection](../fixtures/field-keys27/README.md). Use `--select-field-meta-candidate` for [select-only required state and current independent hints](../fixtures/select-field-meta27/README.md). Use `--button-group-keys-candidate` for [explicit base Button directions](../fixtures/button-group-keys27/README.md). Use `--roving-tab` for [an explicit single Tab entry for ordinary Button groups](../fixtures/roving-tab27/README.md). Use `--radio-group-candidate` for [explicit horizontal Radio groups](../fixtures/radio-group27/README.md). Use `--focusable-inactive` for [the predecessor inactive-button focus boundary](../fixtures/focusable-inactive27/README.md). Use `--custom-radio-baseline` for [the custom and vertical Radio boundary](../fixtures/custom-radio27/README.md), `--custom-radio-horizontal` for the staged horizontal custom Radio opt-in, and `--vertical-radio` for both qualified Radio orientations.

Run `scripts/native-roving-tab27.sh "$pin27" "$renderer" "$new_evidence"` for the [same native declaration and Scene routing](../fixtures/native-roving-tab27/README.md).

Run `scripts/measured-lines26.sh "$pin26" --portable` for [measured labels](../docs/measured-lines26.md) and [paragraphs](../docs/paragraph26.md). Omit the flag for offscreen Metal on Apple silicon or use `--linux` for the Linux x86_64 fixture.

Run gates from the repository root. Most scripts are tied to a specific Blood release. Read the script's usage and pin before running it; historical gates are not a test suite for current main.

For the [Blood 0.0.27 historical profile](../docs/blood27.md), start with [qualify-blood27.sh](qualify-blood27.sh). Select the [verified profile stage](stage-blood27.py), [local Web build](web-blood27.sh) or the serial Mac runner with `--blood27` as needed.

Run `scripts/web-blood27.sh "$pin27" --passive-leaves` for [ordinary passive Web AX projection](../fixtures/web-passive-leaves27/README.md).

Run `scripts/web-blood27.sh "$pin27" --field-presentation` for the [opt-in single-line editor presentation gate](../fixtures/web-field-presentation27/README.md).

Run `scripts/web-blood27.sh "$pin27" --disabled-field-presentation` for [disabled field presentation](../fixtures/web-disabled-field-presentation27/README.md).

Run `scripts/web-blood27.sh "$pin27" --field-focus-area` for the [existing public focus-area counterexamples](../fixtures/field-focus-area27/README.md).

Run `scripts/web-blood27.sh "$pin27" --wrapped-runs` for [ordinary measured Web text wrapping](../fixtures/web-wrapped-runs27/README.md), or `--anchored-runs` for the [anchored panel](../fixtures/web-wrapped-runs27/README.md#anchored-panel-331).

Run `scripts/web-blood27.sh "$pin27" --inline-measure` for [inline anchored Hug, draw-time measurement and Tab exit on ordinary Web](../fixtures/web-inline-measure27/README.md).

Run `scripts/web-full-reveal27.sh "$pin27"` for [whole-field focus reveal on the exact editable Web profiles](../fixtures/web-full-reveal27/README.md).

Run `scripts/action-reveal27.sh "$pin27"` (arm64 Mac) and `scripts/web-full-reveal27.sh "$pin27" --actions` for [partially clipped admitted action reveal](../fixtures/action-reveal27/README.md).

Run `scripts/hidden-action-reveal27.sh "$pin27"` (arm64 Mac) and `scripts/web-full-reveal27.sh "$pin27" --hidden-actions` for [opt-in wholly clipped ordinary action traversal](../fixtures/hidden-action-reveal27/README.md).

Run `scripts/dialog-policy27.sh "$pin27"` for [accepted dialog modality on the grouped Web profiles](../fixtures/dialog-projection27/README.md).
Run `scripts/dialog-trigger27.sh "$pin27" "$evidence"` for [the independent dialog-name and popup-trigger diagnostic](../fixtures/dialog-trigger27/README.md).

Run `scripts/modal-authority27.sh "$pin27"` for [native-only accepted modal scope authority](../fixtures/modal-authority27/README.md). `--baseline` replays the strict negative on the previous profile.
Run `scripts/web-modal-authority27.sh "$pin27" "$evidence"` for [paired browser modal and presentation authority, nested action reveal, lifecycle recovery, and preferred fit](../fixtures/modal-authority-web27/README.md).

| Entry point | Scope |
|---|---|
| [check-invariants.sh](check-invariants.sh) | Repository checks, no Blood toolchain |
| [Web startup probe](../fixtures/blood27-web-start/README.md) | Historical 0.0.27 browser startup, deferred mount, font failure, draw refusal and restart |
| [linux-ime-atspi.sh](linux-ime-atspi.sh) `<0.0.22-pin> --headless22` | Native build, input tests and private D-Bus reconnect with at-spi2-registryd. Omit the flag for live Fcitx5, IBus and Orca gates. |
| [linux-host.sh](linux-host.sh) `<0.0.22-pin> --sway-tree22` | [Retained scale and unconfirmed input](../docs/linux-dpi-buffer-plan.md#retained-window-scale) under private Sway |
| [Linux text](../evidence/linux-text-161/README.md) | `scripts/linux-host.sh <0.0.22-pin> --headless-text22` checks ink and strict submission |
| [Linux backing scale](../docs/linux-dpi-buffer-plan.md) | `scripts/linux-dpi-plan.sh <0.0.22-pin> --x11` runs [isolated X11 scale changes](../evidence/linux-x11-77/README.md). Use `--strict-x11`, `--weston` or `--sway` for [strict submission and resize](../docs/linux-dpi-buffer-plan.md#strict-submission-and-resize-77-and-125). |
| [win-inbox.sh](win-inbox.sh) | [Windows queue metadata](../evidence/win-input-authority/inbox.md) on the native 0.0.22 pin. Add `--adapter` for retained resize and text tests. No desktop required |
| [win-host-portable.sh](win-host-portable.sh) `<0.0.22-pin>` | [Strict retirement and texture custody](../docs/windows-signal-retirement-design.md#texture-lifetime-regression) without Win32. Use `win-retirement-native.ps1` on Windows for hidden WARP diagnostics. |
| [Windows text](../evidence/win-text-161/README.md) | `scripts/win-host.ps1 -Pin <pin> -HeadlessText22` runs native text readback with the default adapter and forced WARP |
| [identity.sh](identity.sh) | Blood 0.0.26 portable identity and ownership |
| [keyed-collection.sh](keyed-collection.sh) | Blood 0.0.26 portable layout, collections, environment, semantics and resource gauges |
| [prepare-blood26-portable.sh](prepare-blood26-portable.sh), [stage-blood26-portable.sh](stage-blood26-portable.sh) | Verified toolchain setup and portable compatibility stage |
| [stage-blood26-mac-host.sh](stage-blood26-mac-host.sh), [mac-accepted-frame.sh](mac-accepted-frame.sh) | Optional Metal receipt stage and native tracer |
| [stage-blood26-mac-image-retirement.sh](stage-blood26-mac-image-retirement.sh), [mac-image-retirement.sh](mac-image-retirement.sh) | Optional ordinary Mac accepted image retirement stage and native gate |
| [Mac text](../evidence/mac-text-161/README.md) | `mac-a11y.sh <pin> --headless-text22` and `run-mac-onscreen-gates.sh <pin> --live-text22` on 0.0.22 |
| [Portable ownership](../docs/resource-gauges.md) | `scripts/resource-gauges.sh "$pin26"` runs the logical lifecycle and compares observer costs |
| [Mac ownership](../evidence/resource-gauges-mac-140/flights22/README.md) | `scripts/run-mac-onscreen-gates.sh "$pin22" --gauges22` includes six Metal trials and the owned CPU window |
| [Task table](../docs/mac-inspector.md#independent-task-table-144) | `scripts/run-mac-onscreen-gates.sh "$pin22" --task-table` verifies bounded rows, stale actions and dropped submissions |
| [Hover and focus](../docs/nested-declarations.md#appkit-interaction-receipt-replay) | `scripts/run-mac-onscreen-gates.sh "$pin22" --interaction` matches submitted paint to five displayed frames |
| [Mac hide and restore](../evidence/mac-rest-141/README.md) | `scripts/run-mac-onscreen-gates.sh <0.0.22-pin> --rest-routes22` checks input and resource ownership |
| [run-mac-onscreen-gates.sh](run-mac-onscreen-gates.sh) `<pin> --live-scale22` | [Window zoom and input recovery](../evidence/mac-scale-76/README.md) on Blood 0.0.22 |
| [run-mac-onscreen-gates.sh](run-mac-onscreen-gates.sh) `<pin> --visibility` | [Ordinary window visibility](../docs/mac-visibility26.md) and [one-shot restore wake](../docs/mac-restore26.md) by lifetime on Blood 0.0.26 |
| [run-mac-onscreen-gates.sh](run-mac-onscreen-gates.sh) `<pin> --cover` | [Covered windows](../docs/mac-cover26.md) on stock, receipts and a test-only probe for Blood 0.0.26 |
| [run-mac-onscreen-gates.sh](run-mac-onscreen-gates.sh) `<pin> --hierarchy` | [Ordinary Runner virtual rows](../docs/mac-hierarchy26.md) and native AX actions on Blood 0.0.26 |
| [run-mac-onscreen-gates.sh](run-mac-onscreen-gates.sh) `<pin> --active` | [Active row and keyboard owner](../docs/mac-active26.md) on Blood 0.0.26 |
| [run-mac-onscreen-gates.sh](run-mac-onscreen-gates.sh) `<pin> --outline-posts` | [Mac outline posts](../docs/mac-outline-posts26.md) and paired AppKit queries on Blood 0.0.26 |
| [run-mac-onscreen-gates.sh](run-mac-onscreen-gates.sh) `<pin> --focus-repaint` | [One Down across a focus repaint](../docs/mac-focus-repaint26.md) on stock and staged Blood 0.0.26 |
| [run-mac-onscreen-gates.sh](run-mac-onscreen-gates.sh) `<pin> --navigation` | [Down during paint and rebuild](../docs/mac-navigation26.md) on stock, receipts and a rejected Mac probe |
| [mac-key-queue26.sh](mac-key-queue26.sh) | [Keyboard delivery](../docs/key-queue26.md) on stock and staged Blood 0.0.26, headless Mac |
| [mac-field-route27.sh](mac-field-route27.sh) | [Blood 0.0.27 native field tests](../docs/mac-field-route27.md) offscreen. Use `--baseline` to require the recorded failures or `--ordered` to isolate ordered delivery |
| [mac-field-candidate27.sh](mac-field-candidate27.sh) | Use `--profiles` for both [locked field stages](../docs/mac-field-route27.md#opt-in-field-profiles). Omit it to replay the combined patches on `mac`, `mac-outline` and `mac-kit`. The separate [unmark](mac-unmark27.sh) and [replacement](../fixtures/blood27-mac-field-route/check-range.sh) probes isolate client behavior |
| [mac-field-space27.sh](mac-field-space27.sh) `<pin>` | Independent [Space ordering and refusal tests](../fixtures/blood27-mac-navigation/field-space.md) in a headless Mac Runner |
| [mac-field-route26.sh](mac-field-route26.sh) | [Mac text admission across a display update](../docs/mac-field-route26.md) in a windowless Blood 0.0.26 Scene |
| [mac-ordinary-text.sh](mac-ordinary-text.sh) | Headless Mac ordinary Runner text geometry and readback (0.0.26) |
| [line-stops26.sh](line-stops26.sh) `<pin> [--portable]` | [Immutable line diagnostics](../docs/line-stops26.md) on stock and staged Blood 0.0.26, headless Mac or hostless only |
| [line-route26.sh](line-route26.sh) `<pin> [--portable]` | [Opt-in immutable line trial](../docs/line-route26.md) with deferred confirmations, refusal tests and rollback |
| [mac-native-scale26.sh](mac-native-scale26.sh) | Fractional Metal document backing, hidden-window comparison and owner-only preview build ([scope](../docs/mac-exact-viewport26.md)) |
| [mac-canvas-faces26.sh](mac-canvas-faces26.sh) | [Projected canvas faces](../docs/canvas-faces26.md), admission and offscreen Metal pixels on Blood 0.0.26 |
| [mac-view-paint26.sh](mac-view-paint26.sh), [web-triangles26.sh](web-triangles26.sh) `--view-paint` | [Ordinary view experiment](../docs/ordinary-view-paint26.md) on Blood 0.0.26, with separate Mac and Web checks |
| [mac-image-alpha26.sh](mac-image-alpha26.sh) | [Metal image filtering](../docs/image-alpha26.md) on stock and staged Blood 0.0.26, headless. Use `--baseline` to reproduce the known failures. |
| [mac-ordinary-resize.sh](mac-ordinary-resize.sh) | Headless Mac ordinary Runner programmatic resize and wrapped text on stock Metal (0.0.26) |
| [win-uia-incarnation.ps1](win-uia-incarnation.ps1) | Optional Blood 0.0.26 UIA stale-provider regression (native, no window) |
| [stage-win-d3d11.py](stage-win-d3d11.py) | Optional Windows D3D11 renderer stage with an explicit version and source |
| [run-mac-onscreen-gates.sh](run-mac-onscreen-gates.sh) | Serial native Mac gates; select the matching pin and mode |
| [stage-blood26-web-composition.sh](stage-blood26-web-composition.sh) | Optional Blood .26 Web canvas alpha/composition correction after backing scale; [evidence](../docs/web-composition26.md) |
| [stage-blood26-web-pointer-modifiers.sh](stage-blood26-web-pointer-modifiers.sh) | Exact Web primary pointer modifier bridge after composite keys; [evidence](../docs/web-pointer-modifiers26.md) |
| [web-triangles26.sh](web-triangles26.sh) | Optional Blood 0.0.26 WebGPU / Canvas 2D solid triangle repair and browser fixture |

Use [fixtures](../fixtures/README.md) to find the input to a gate, [patches](../patches/README.md) to inspect its dependencies, and [evidence](../evidence/README.md) for recorded results.

The older rendering, desktop, CPU experimental and Web gates remain available for reproducing their historical results. See the [pin and rollback guide](../docs/release-pin-rollback.md) and the frozen revision named in each evidence record. Run native onscreen tests serially on an owned window.

## Downstream integration

Engine builds and tests do not require a Vein UI Kit checkout, package or
executable. The Blood distribution's own ui.kit and the mac-kit staging
profile are part of the pinned toolchain. Keep them distinct from the
external component library.

The E01 process example and its live field and navigation checks belong
to Kit under `tools/e01`. For the historical commands in archived evidence,
use the [frozen runner revision](https://github.com/pyro-swift/vein-ui/tree/c7d3144578cfc082a7abc2a6a0ce459be35faae2/scripts).
Offline checks on the recorded traces still work without a consumer checkout.

```sh
python3 fixtures/blood27-mac-field-route/test_overlap.py
python3 fixtures/blood27-mac-navigation/test_navigation.py
```

These validate the trace checkers. They do not qualify a live E01 run or
prove keyboard traversal during refresh.

Use `scripts/run-mac-onscreen-gates.sh "$pin22" --short22` for the
[Mac desktop short run](../evidence/desktop-short-20/mac/short22/README.md).
With `--soak22` the same executable must first pass the short run before
one continuous two-hour phase. Verify the [historical run](../evidence/desktop-short-20/mac/492b7a5/README.md)
offline with `python3 -B evidence/desktop-short-20/mac/492b7a5/verify.py`.
A changed executable needs its own endurance result.

Run `scripts/run-mac-onscreen-gates.sh "$pin22" --input22` for
[Mac input, modal focus and IME](../evidence/mac-input22/run.txt).
The three gates use the frozen native engine. The text fixture substitutes
a unique Cocoa pasteboard in its disposable shell before compilation.
It checks Unicode round trips without reading or writing the general
pasteboard. The AppKit client receives scripted marked text and commits.
These checks leave physical keyboard input, system IME selection and
cross-application clipboard behavior unqualified.

Run `scripts/run-mac-onscreen-gates.sh "$pin22" --receipts22` to verify
presentation order, resize, hide, recreation and teardown serially.
Both gates archive the qualified engine identified in `engine.txt`.
Check `engine.sha256` inside the staged workspace and `sources.sha256`
against the checkout for current host and fixture files.
The unmodified frozen engine failed the reserved-index test and the old
Mac binding failed device loss after headless recreation (12/14).
The resource gate alone applies `patches/engine22-native-capacity.patch`
before hashing the staged engine. Its 14/14 result covers that backport
and the corrected Mac binding. The default engine pin remains unchanged.
Do not count this run as qualification of the unpatched pool.

Run `scripts/run-mac-onscreen-gates.sh "$pin22" --live-resource22` alone
on an active Apple silicon desktop. The first cold-window trial failed to
confirm a frame. Sampling AppKit visibility alone also failed. The cold
case permits one explicit retry of a dropped initial submission and reports
`COLD_DROPS`. The separate warm case still requires both 125% and 100%
transitions to display on their first submission with positive timestamps.
The test uses `MacResourceBridge.step_and_present_measured_with` and
checks duplicate uses, rejection before encoding and release after settlement.
It does not qualify cold-start latency.

Run `scripts/text-ellipsis27.sh "$pin27"` (arm64 Mac) and `scripts/web-modal-authority27.sh "$pin27" "$evidence" ellipsis` for [declared one-line end ellipsis](../fixtures/text-ellipsis27/README.md).
