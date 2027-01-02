#!/usr/bin/env bash
# Measured Web anchor-flow qualification; both exact host profiles share one Wasm.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
hover=false
hover_native=false
text_group=false
ordinary_groups=false
named_row_lists=false
ordinary_lists=false
live_status=false
number_editor=false
notice_event=false
number_candidate=false
mixed_group=false
mixed_candidate=false
range_slider=false
range_candidate=false
field_keys=false
field_keys_candidate=false
focusable_inactive=false
custom_radio_candidate=false
vertical_radio=false
custom_radio=false
radio_group_candidate=false
radio_group=false
roving_tab=false
button_group_keys_candidate=false
button_group_keys=false
select_field_meta=false
select_field_candidate=false
text_group_native=true
if [[ ${1:-} == --hover ]]; then hover=true; hover_native=true; shift;
elif [[ ${1:-} == --hover-web ]]; then hover=true; shift;
elif [[ ${1:-} == --text-group ]]; then text_group=true; shift;
elif [[ ${1:-} == --ordinary-groups ]]; then text_group=true; ordinary_groups=true; shift;
elif [[ ${1:-} == --ordinary-groups-web ]]; then text_group=true; ordinary_groups=true; text_group_native=false; shift;
elif [[ ${1:-} == --named-row-lists ]]; then named_row_lists=true; shift;
elif [[ ${1:-} == --ordinary-lists ]]; then named_row_lists=true; ordinary_lists=true; shift;
elif [[ ${1:-} == --live-status ]]; then live_status=true; shift;
elif [[ ${1:-} == --number-editor ]]; then number_editor=true; shift;
elif [[ ${1:-} == --number-editor-candidate ]]; then number_editor=true; number_candidate=true; shift;
elif [[ ${1:-} == --polite-notice ]]; then notice_event=true; shift;
elif [[ ${1:-} == --mixed-group ]]; then mixed_group=true; shift;
elif [[ ${1:-} == --mixed-group-candidate ]]; then mixed_group=true; mixed_candidate=true; shift;
elif [[ ${1:-} == --range-slider ]]; then range_slider=true; shift;
elif [[ ${1:-} == --range-slider-candidate ]]; then range_slider=true; range_candidate=true; shift;
elif [[ ${1:-} == --field-keys ]]; then field_keys=true; shift;
elif [[ ${1:-} == --field-keys-candidate ]]; then field_keys=true; field_keys_candidate=true; shift;
elif [[ ${1:-} == --focusable-inactive ]]; then focusable_inactive=true; radio_group=true; roving_tab=true; button_group_keys=true; select_field_meta=true; shift;
elif [[ ${1:-} == --vertical-radio ]]; then vertical_radio=true; custom_radio_candidate=true; custom_radio=true; radio_group=true; roving_tab=true; button_group_keys=true; select_field_meta=true; shift;
elif [[ ${1:-} == --custom-radio-horizontal ]]; then custom_radio_candidate=true; custom_radio=true; radio_group=true; roving_tab=true; button_group_keys=true; select_field_meta=true; shift;
elif [[ ${1:-} == --custom-radio-baseline ]]; then custom_radio=true; radio_group=true; roving_tab=true; button_group_keys=true; select_field_meta=true; shift;
elif [[ ${1:-} == --radio-group-candidate ]]; then radio_group=true; radio_group_candidate=true; roving_tab=true; button_group_keys=true; select_field_meta=true; shift;
elif [[ ${1:-} == --radio-group ]]; then radio_group=true; roving_tab=true; button_group_keys=true; select_field_meta=true; shift;
elif [[ ${1:-} == --roving-tab ]]; then roving_tab=true; button_group_keys=true; select_field_meta=true; shift;
elif [[ ${1:-} == --button-group-keys-candidate ]]; then button_group_keys=true; button_group_keys_candidate=true; select_field_meta=true; shift;
elif [[ ${1:-} == --button-group-keys ]]; then button_group_keys=true; select_field_meta=true; shift;
elif [[ ${1:-} == --select-field-meta ]]; then select_field_meta=true; shift;
elif [[ ${1:-} == --select-field-meta-candidate ]]; then select_field_meta=true; select_field_candidate=true; shift; fi
[[ $# == 1 || $# == 2 ]] || { echo "usage: $0 [--hover|--hover-web|--text-group|--ordinary-groups|--ordinary-groups-web|--named-row-lists|--ordinary-lists|--live-status|--number-editor|--number-editor-candidate|--polite-notice|--mixed-group|--mixed-group-candidate|--range-slider|--range-slider-candidate|--field-keys|--field-keys-candidate|--focusable-inactive|--custom-radio-baseline|--custom-radio-horizontal|--vertical-radio|--radio-group|--radio-group-candidate|--roving-tab|--button-group-keys|--button-group-keys-candidate|--select-field-meta|--select-field-meta-candidate] <Blood-0.0.27-pin> [new evidence directory]" >&2; exit 2; }
artifacts=
if [[ $# == 2 ]]; then
    artifacts="$(cd "$(dirname "$2")" && pwd -P)/$(basename "$2")"
    mkdir "$artifacts"
fi
scratch_parent=$(cd "${TMPDIR:-/tmp}" && pwd -P)
scratch=$(mktemp -d "$scratch_parent/vein-web-anchor-flow.XXXXXX")
trap 'rm -rf "$scratch"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
export TMPDIR="$scratch" PYTHONDONTWRITEBYTECODE=1
source "$repo/scripts/prepare-blood27.sh" "$1"
clang=${WASM_CLANG:-$(command -v "$BLOOD_CC")}
ld=${WASM_LD:-$(command -v wasm-ld || true)}
if [[ ! -x "$ld" ]] && command -v rustc >/dev/null; then
    ld="$(rustc --print sysroot)/lib/rustlib/$(rustc -vV | awk '/^host:/ {print $2}')/bin/gcc-ld/wasm-ld"
fi
[[ -x "$clang" && -x "$ld" ]] || { echo 'Set WASM_CLANG and WASM_LD to installed executables' >&2; exit 2; }
node --version
"$ld" --version
shasum -a 256 "$clang" "$ld"
git --no-replace-objects -C "$pin/source" archive "$source" std tools/ui-preview | tar -xf - -C "$out/stock"
fixture="$repo/fixtures/web-anchor-flow27"
if $hover; then fixture="$repo/fixtures/web-hover-flow27"; fi
if $text_group; then fixture="$repo/fixtures/web-text-group27"; fi
if $named_row_lists; then fixture="$repo/fixtures/named-row-lists27"; fi
if $live_status; then fixture="$repo/fixtures/live-politeness27"; fi
if $number_editor; then fixture="$repo/fixtures/number-editor27"; fi
if $notice_event; then fixture="$repo/fixtures/polite-event-notice27"; fi
if $mixed_group; then fixture="$repo/fixtures/mixed-group27"; fi
if $range_slider; then fixture="$repo/fixtures/range-slider27"; fi
if $field_keys; then fixture="$repo/fixtures/field-keys27"; fi
if $select_field_meta; then fixture="$repo/fixtures/select-field-meta27"; fi
if $button_group_keys; then fixture="$repo/fixtures/button-group-keys27"; fi
if $roving_tab; then fixture="$repo/fixtures/roving-tab27"; fi
if $radio_group; then fixture="$repo/fixtures/radio-group27"; fi
if $custom_radio; then fixture="$repo/fixtures/custom-radio27"; fi
if $focusable_inactive; then fixture="$repo/fixtures/focusable-inactive27"; fi
owners="$repo/fixtures/option-groups27"
if $custom_radio_candidate; then
    native_profiles=(portable-custom-radio-content mac-field-custom-radio-content)
    if $vertical_radio; then native_profiles=(portable-vertical-radio mac-field-vertical-radio); fi
    for native_profile in "${native_profiles[@]}"; do
        native="$out/$native_profile"
        blood27_workspace "$native" "$native_profile"
        (
            cd "$native"
            mkdir probe
            cp "$fixture/model.blood" probe/
            cp "$fixture/candidate_direct.blood" probe/direct.blood
            if $vertical_radio; then cp "$fixture/vertical_expect.blood" probe/expect.blood; else cp "$fixture/expect.blood" probe/expect.blood; fi
            printf '%s\n' 'Package { name:"preview",deps:[Dep{name:"ui",allow_ffi:true}] }' >probe/package.blood
            native_members=$(echo "$members" | sed 's|,"pkg/ui/app"||')
            echo "Workspace { members:[$native_members,\"probe\"] }" >workspace.blood
            "$blood" --db "$out/$native_profile-db" test probe/direct.blood --engine native --show-output --timeout 60
        ) 2>&1 | tee "$out/$native_profile.log"
        grep -Fq 'executed=2 passed=2 failed=0 skipped=0 refused=0' "$out/$native_profile.log"
        if [[ -n $artifacts ]]; then cp "$out/$native_profile.log" "$artifacts/"; fi
        rm -rf "$native" "$out/$native_profile-db"
    done
fi

if { $hover_native || { $named_row_lists && ! $ordinary_lists; } || { $text_group && $text_group_native; }; } && [[ $(uname -sm) == "Darwin arm64" ]]; then
    native_name=hover-native
    native_profile=mac-field-focus-roles-input-anchor-flow
    if $text_group; then native_name=text-group-native; native_profile=mac-field-focus-roles-input-anchor-flow-action-reveal-groups; fi
    if $ordinary_groups; then native_profile="$native_profile-hidden-action-reveal-preferred-fit-declared-text-ellipsis"; fi
    if $named_row_lists; then native_name=named-row-lists-native; native_profile=mac-field-focus-roles-input-anchor-flow-action-reveal-groups-hidden-action-reveal-preferred-fit-declared-text-ellipsis-direct-outside-composed-action-reveal; fi
    native="$out/$native_name"
    blood27_workspace "$native" "$native_profile"
    (
        cd "$native"
        mkdir probe
        cp "$fixture/"{view,native_tests}.blood probe/
        printf '%s\n' 'Package { name:"preview",deps:[Dep{name:"ui",allow_ffi:true}] }' >probe/package.blood
        echo "Workspace { members:[$members,\"probe\"] }" >workspace.blood
        "$blood" --db "$out/$native_name-db" test probe/native_tests.blood --engine native --show-output --timeout 60
    ) 2>&1 | tee "$out/$native_name.log"
    grep -Fq 'executed=1 passed=1 failed=0 skipped=0 refused=0' "$out/$native_name.log"
    if [[ -n $artifacts ]]; then cp "$out/$native_name.log" "$artifacts/"; fi
    rm -rf "$native" "$out/$native_name-db"
fi
if $field_keys_candidate; then
    native="$out/field-keys-portable"
    blood27_workspace "$native" portable-field-direction-grant
    (
        cd "$native"
        mkdir probe
        cp "$fixture/"{model,direct,candidate_direct}.blood probe/
        cp "$fixture/candidate_grant.blood" probe/grant.blood
        printf '%s\n' 'Package {name:"preview",deps:[Dep{name:"ui",allow_ffi:true}]}' >probe/package.blood
        echo "Workspace { members:[$members,\"probe\"] }" >workspace.blood
        "$blood" --db "$out/field-keys-portable-db" test probe/ --engine native --show-output --timeout 60
    ) 2>&1 | tee "$out/field-keys-direct.log"
    grep -Fq 'executed=5 passed=5 failed=0 skipped=0 refused=0' "$out/field-keys-direct.log"
    if [[ -n $artifacts ]]; then cp "$out/field-keys-direct.log" "$artifacts/"; fi
    rm -rf "$native" "$out/field-keys-portable-db"
fi
for kind in ordinary font; do
    profile=web-common-roles-groups-anchor-flow
    [[ $kind != font ]] || profile=web-font-common-roles-groups-anchor-flow
    if $text_group; then profile="$profile-action-reveal"; fi
    if $named_row_lists; then profile="$profile-action-reveal-hidden-action-reveal-modal-authority-preferred-fit-declared-text-ellipsis-ordinary-groups-direct-outside-composed-action-reveal"; fi
    if $live_status; then profile="$profile-action-reveal-hidden-action-reveal-modal-authority-preferred-fit-declared-text-ellipsis-ordinary-groups-direct-outside-composed-action-reveal-dialog-trigger-ordinary-lists-web-ime-pointer-order"; fi
    if $number_editor; then profile="$profile-action-reveal-hidden-action-reveal-modal-authority-preferred-fit-declared-text-ellipsis-ordinary-groups-direct-outside-composed-action-reveal-dialog-trigger-ordinary-lists-web-ime-pointer-order-live-status"; fi
    if $notice_event; then profile="$profile-action-reveal-hidden-action-reveal-modal-authority-preferred-fit-declared-text-ellipsis-ordinary-groups-direct-outside-composed-action-reveal-dialog-trigger-ordinary-lists-web-ime-pointer-order-live-status-number-editor"; fi
    if $mixed_group; then profile="$profile-action-reveal-hidden-action-reveal-modal-authority-preferred-fit-declared-text-ellipsis-ordinary-groups-direct-outside-composed-action-reveal-dialog-trigger-ordinary-lists-web-ime-pointer-order-live-status-number-editor"; fi
    build="$out/$kind-build"
    site="$out/$kind"
    if $ordinary_groups; then
        parent="$profile-hidden-action-reveal-modal-authority-preferred-fit-declared-text-ellipsis"
        blood27_workspace "$build" "$parent"
        if [[ $kind == ordinary ]]; then
            mkdir "$out/legacy"
            cp "$build/pkg/ui/web/js/"{abi,editor,host,render,trap,window}.js "$out/legacy/"
            cp "$build/pkg/ui/linux/shaders.wgsl.inc" "$out/legacy/ui.wgsl"
            cp "$fixture/index.html" "$out/legacy/"
            # Isolate the legitimate cross-layer control ancestry on the
            # exact parent before adding ordinary membership.
            cp -R "$out/stock/std" "$build/"
            (
                cd "$build"
                mkdir pkg/preview
                cp "$fixture/mixed_group_tests.blood" pkg/preview/
                printf '%s\n' 'Package { name:"preview", deps:[Dep{name:"ui",source:.Path{path:"../ui"},allow_ffi:true},Dep{name:"ui.web",source:.Path{path:"../ui/web"},allow_ffi:true}] }' >pkg/preview/package.blood
                echo "Workspace { members:[$members,\"std\",\"pkg/ui/web\",\"pkg/preview\"] }" >workspace.blood
                BLOOD_STD_STORE=0 "$blood" --db "$out/mixed-group-parent-db" test pkg/preview/mixed_group_tests.blood --engine native --show-output --timeout 60
                rm -rf pkg/preview
            ) 2>&1 | tee "$out/mixed-group-parent.log"
            grep -Fq 'executed=1 passed=1 failed=0 skipped=0 refused=0' "$out/mixed-group-parent.log"
            if [[ -n $artifacts ]]; then cp "$out/mixed-group-parent.log" "$artifacts/"; fi
        fi
        profile="$parent-ordinary-groups"
        python3 -B "$repo/scripts/stage-blood27.py" "$build" "$profile" --from "$parent"
    elif $ordinary_lists; then
        profile="$profile-dialog-trigger"
        blood27_workspace "$build" "$profile"
        mkdir -p "$out/previous-host"
        cp "$build/pkg/ui/web/js/host.js" "$out/previous-host/$kind.js"
        next="$profile-ordinary-lists"
        python3 -B "$repo/scripts/stage-blood27.py" "$build" "$next" --from "$profile"
        profile="$next"
    elif $select_field_meta; then
        profile=web-masked-field-directions
        [[ "$kind" != font ]] || profile=web-font-masked-field-directions
        if $button_group_keys; then
            profile=web-select-field-meta
            [[ "$kind" != font ]] || profile=web-font-select-field-meta
        fi
        blood27_workspace "$build" "$profile"
        if $button_group_keys_candidate; then
            mkdir -p "$out/previous-host/$kind"
            cp "$build/pkg/ui/web/js/host.js" "$out/previous-host/$kind/host.js"
            next=web-button-directions
            [[ "$kind" != font ]] || next=web-font-button-directions
            python3 -B "$repo/scripts/stage-blood27.py" "$build" "$next" --from "$profile"
            profile="$next"
        fi
        if $roving_tab; then
            profile=web-button-directions
            [[ "$kind" != font ]] || profile=web-font-button-directions
            python3 -B "$repo/scripts/stage-blood27.py" "$build" "$profile" --from "$(if [[ "$kind" == font ]]; then echo web-font-select-field-meta; else echo web-select-field-meta; fi)"
            mkdir -p "$out/previous-host/$kind"
            cp "$build/pkg/ui/web/js/host.js" "$out/previous-host/$kind/host.js"
            next=web-roving-tab
            [[ "$kind" != font ]] || next=web-font-roving-tab
            python3 -B "$repo/scripts/stage-blood27.py" "$build" "$next" --from "$profile"
            profile="$next"
        fi
        if $radio_group_candidate || $custom_radio; then
            cp "$build/pkg/ui/web/js/host.js" "$out/previous-host/$kind/host.js"
            next=web-radio-group
            [[ "$kind" != font ]] || next=web-font-radio-group
            python3 -B "$repo/scripts/stage-blood27.py" "$build" "$next" --from "$profile"
            profile="$next"
            if $custom_radio_candidate; then
                next=web-custom-radio-content
                [[ "$kind" != font ]] || next=web-font-custom-radio-content
                python3 -B "$repo/scripts/stage-blood27.py" "$build" "$next" --from "$profile"
                profile="$next"
                if $vertical_radio; then
                    cp "$build/pkg/ui/web/js/host.js" "$out/previous-host/$kind/host.js"
                    next=web-vertical-radio
                    [[ "$kind" != font ]] || next=web-font-vertical-radio
                    python3 -B "$repo/scripts/stage-blood27.py" "$build" "$next" --from "$profile"
                    profile="$next"
                fi
            fi
        fi
        if $focusable_inactive; then
            next=web-radio-group
            [[ "$kind" != font ]] || next=web-font-radio-group
            python3 -B "$repo/scripts/stage-blood27.py" "$build" "$next" --from "$profile"
            profile="$next"
        fi
        if $select_field_candidate; then
            mkdir -p "$out/previous-host/$kind"
            cp "$build/pkg/ui/web/js/"{host,window}.js "$out/previous-host/$kind/"
            next=web-select-field-meta
            [[ "$kind" != font ]] || next=web-font-select-field-meta
            python3 -B "$repo/scripts/stage-blood27.py" "$build" "$next" --from "$profile"
            profile="$next"
        fi
    elif $field_keys; then
        profile=web-range-sliders
        [[ "$kind" != font ]] || profile=web-font-range-sliders
        blood27_workspace "$build" "$profile"
        if $field_keys_candidate; then
            next=web-masked-field-directions
            [[ "$kind" != font ]] || next=web-font-masked-field-directions
            python3 -B "$repo/scripts/stage-blood27.py" "$build" "$next" --from "$profile"
            profile="$next"
        fi
    elif $range_slider; then
        profile=web-mixed-ordinary-groups
        [[ "$kind" != font ]] || profile=web-font-mixed-ordinary-groups
        blood27_workspace "$build" "$profile"
        if $range_candidate; then
            mkdir -p "$out/previous-host/$kind"
            cp "$build/pkg/ui/web/js/"{host,window}.js "$out/previous-host/$kind/"
            next=web-range-sliders
            [[ "$kind" != font ]] || next=web-font-range-sliders
            python3 -B "$repo/scripts/stage-blood27.py" "$build" "$next" --from "$profile"
            profile="$next"
        fi
    elif $mixed_group; then
        if $mixed_candidate; then
            profile=web-polite-event-notice
            [[ "$kind" != font ]] || profile=web-font-polite-event-notice
        fi
        blood27_workspace "$build" "$profile"
        if $mixed_candidate; then
            mkdir -p "$out/previous-host"
            cp "$build/pkg/ui/web/js/host.js" "$out/previous-host/$kind.js"
            next=web-mixed-ordinary-groups
            [[ "$kind" != font ]] || next=web-font-mixed-ordinary-groups
            python3 -B "$repo/scripts/stage-blood27.py" "$build" "$next" --from "$profile"
            profile="$next"
        fi
    elif $notice_event; then
        blood27_workspace "$build" "$profile"
        mkdir -p "$out/previous-host"
        cp "$build/pkg/ui/web/js/host.js" "$out/previous-host/$kind.js"
        next=web-polite-event-notice
        [[ "$kind" != font ]] || next=web-font-polite-event-notice
        python3 -B "$repo/scripts/stage-blood27.py" "$build" "$next" --from "$profile"
        profile="$next"
    elif $number_editor; then
        blood27_workspace "$build" "$profile"
        if $number_candidate; then
            mkdir -p "$out/previous-host"
            cp "$build/pkg/ui/web/js/host.js" "$out/previous-host/$kind.js"
            next="$profile-number-editor"
            python3 -B "$repo/scripts/stage-blood27.py" "$build" "$next" --from "$profile"
            profile="$next"
        fi
    elif $live_status; then
        blood27_workspace "$build" "$profile"
        mkdir -p "$out/previous-host"
        cp "$build/pkg/ui/web/js/host.js" "$out/previous-host/$kind.js"
        next="$profile-live-status"
        python3 -B "$repo/scripts/stage-blood27.py" "$build" "$next" --from "$profile"
        profile="$next"
    else
        blood27_workspace "$build" "$profile"
    fi
    mkdir "$site" "$build/pkg/preview"
    if [[ ! -d "$build/std" ]]; then cp -R "$out/stock/std" "$build/"; fi
    cp -R "$out/stock/tools" "$build/"
    cp "$build/tools/ui-preview/"{frame,package}.blood "$fixture/view.blood" "$build/pkg/preview/"
    if ! $live_status && ! $number_editor && ! $notice_event && ! $mixed_group && ! $range_slider && ! $field_keys && ! $select_field_meta; then
        cp "$owners/export.blood" "$owners/candidate/group_export.blood" "$build/pkg/preview/"
        # The field owner export is not specific to this fixture.
        cp "$repo/fixtures/web-anchor-flow27/field_export.blood" "$build/pkg/preview/"
    fi
    if $hover || $text_group || $named_row_lists; then cp "$fixture/state_export.blood" "$build/pkg/preview/"; fi
    if $field_keys; then
        cp "$fixture/model.blood" "$build/pkg/preview/"
        if $field_keys_candidate; then grant=candidate_grant; else grant=grant; fi
        cp "$fixture/$grant.blood" "$build/pkg/preview/grant.blood"
    fi
    if $select_field_meta; then
        cp "$fixture/model.blood" "$build/pkg/preview/"
        if $select_field_candidate || $radio_group_candidate; then expectation=candidate_expect; else expectation=expect; fi
        if $vertical_radio; then expectation=vertical_expect; fi
        cp "$fixture/$expectation.blood" "$build/pkg/preview/expect.blood"
    fi
    cp "$fixture/index.html" "$site/"
    (
        cd "$build"
        echo "Workspace { members:[$members,\"std\",\"pkg/ui/web\",\"pkg/preview\"] }" >workspace.blood
        if $select_field_meta && [[ $kind == ordinary ]]; then
            if $custom_radio_candidate; then
                cp "$fixture/candidate_direct.blood" pkg/preview/direct.blood
            else
                cp "$fixture/direct.blood" pkg/preview/
            fi
            BLOOD_STD_STORE=0 "$blood" --db "$out/select-field-direct-db" test pkg/preview/direct.blood --engine native --show-output --timeout 60 2>&1 | tee "$out/select-field-direct.log"
            if $custom_radio_candidate; then
                grep -Fq 'executed=2 passed=2 failed=0 skipped=0 refused=0' "$out/select-field-direct.log"
            else
                grep -Fq 'executed=1 passed=1 failed=0 skipped=0 refused=0' "$out/select-field-direct.log"
            fi
            rm pkg/preview/direct.blood
            if [[ -n $artifacts ]]; then cp "$out/select-field-direct.log" "$artifacts/"; fi
        fi
        if $field_keys && ! $field_keys_candidate && [[ $kind == ordinary ]]; then
            cp "$fixture/direct.blood" pkg/preview/
            BLOOD_STD_STORE=0 "$blood" --db "$out/field-keys-direct-db" test pkg/preview/direct.blood --engine native --show-output --timeout 60 2>&1 | tee "$out/field-keys-direct.log"
            grep -Fq 'executed=4 passed=4 failed=0 skipped=0 refused=0' "$out/field-keys-direct.log"
            rm pkg/preview/direct.blood
            if [[ -n $artifacts ]]; then cp "$out/field-keys-direct.log" "$artifacts/"; fi
        fi
        if $ordinary_groups && [[ $kind == ordinary ]]; then
            cp "$fixture/"{ordinary_group_tests,mixed_group_tests}.blood pkg/preview/
            cp "$fixture/ordinary_group_cap_tests.blood" pkg/ui/
            BLOOD_STD_STORE=0 "$blood" --db "$out/ordinary-group-direct-db" test pkg/preview/ordinary_group_tests.blood pkg/preview/mixed_group_tests.blood pkg/ui/ordinary_group_cap_tests.blood --engine native --show-output --timeout 60 2>&1 | tee "$out/ordinary-group-direct.log"
            grep -Fq 'executed=3 passed=3 failed=0 skipped=0 refused=0' "$out/ordinary-group-direct.log"
            rm -f pkg/preview/{ordinary_group_tests,mixed_group_tests}.blood pkg/ui/ordinary_group_cap_tests.blood
            if [[ -n $artifacts ]]; then cp "$out/ordinary-group-direct.log" "$artifacts/"; fi
        fi
        python3 -B - <<'PY'
from pathlib import Path
for name,old,new in [
    ('package','path: "../ui/web" } }','path: "../ui/web" }, allow_ffi: true }'),
    ('frame','s.surface.step_with(mut s.model, now_ns, kind, mods, a, b, draw, on)',
     'provide { ui.web.BrowserTextHost, ui.web.BrowserTextProbe } { s.surface.step_measured_with(mut s.model, now_ns, kind, mods, a, b, draw, on) }'),
]:
    path=Path(f'pkg/preview/{name}.blood')
    data=path.read_text()
    if data.count(old)!=1: raise SystemExit(f'Unexpected preview template {path}')
    path.write_text(data.replace(old,new))
PY
        node --input-type=module - "$build" <<'JS'
import {pathToFileURL} from 'node:url'
import path from 'node:path'
const root=process.argv[2],m=await import(pathToFileURL(path.join(root,'pkg/ui/web/js/abi_check.js')))
await m.assertAbiSync(root);console.log('ABI sync: ok')
JS
    )
    cp "$build/pkg/ui/web/js/"{abi,editor,host,render,trap,window}.js "$site/"
    cp "$build/pkg/ui/linux/shaders.wgsl.inc" "$site/ui.wgsl"
done
python3 -B - "$out/ordinary-build" "$out/font-build" <<'PY'
import hashlib,sys
from pathlib import Path
def inputs(root):
    files = [p for prefix in ('pkg','std','tools') for p in (root/prefix).rglob('*') if p.is_file()]
    files.append(root/'workspace.blood')
    return {p.relative_to(root).as_posix():hashlib.sha256(p.read_bytes()).hexdigest() for p in files}
a,b=map(lambda p:inputs(Path(p)),sys.argv[1:])
different={k for k in a.keys()|b.keys() if a.get(k)!=b.get(k)}
expected={'pkg/ui/web/js/'+name for name in ('host.js','render.js','window.js')}
if different!=expected: raise SystemExit(f'unexpected compiler or host dependency difference: {different}')
print('Verified identical compilation inputs; only the three qualified host JS files differ')
PY
(
    cd "$out/ordinary-build"
    mkdir bc
    export BLOOD_STD_STORE=0
    if $number_editor || $notice_event || $mixed_group || $range_slider || $field_keys || $select_field_meta; then shasum -a 256 workspace.blood pkg/preview/*.blood >"$out/number-binder.sha256"; fi
    "$blood" --db db load .
    "$blood" --db db build preview --cdylib --target wasm32-unknown-unknown --emit-ir -o ir
    grep -Fxq 'target: wasm32-unknown-unknown' ir/MANIFEST.txt
    shasum -a 256 ir/*.ll >ir.sha256
    for file in ir/*.ll; do
        "$clang" --target=wasm32-unknown-unknown -x ir -emit-llvm -c -O0 "$file" -o "bc/$(basename "$file" .ll).bc"
    done
    shasum -a 256 -c ir.sha256 >ir-check.log
    printf '%s\n' blood_web_font_metrics_v1 blood_web_measure_text_v1 >imports.txt
    "$ld" --gc-sections --stack-first -z stack-size=1048576 --no-entry --export-if-defined=__wasm_call_ctors \
        --export-memory --lto-O3 -O3 --strip-all --allow-undefined-file=imports.txt bc/*.bc -o "$out/ordinary/surface.wasm"
)
node - "$out/ordinary/surface.wasm" "$hover" "$text_group" "$named_row_lists" "$live_status" "$number_editor" "$notice_event" "$mixed_group" "$range_slider" "$field_keys" "$select_field_meta" <<'JS'
const fs=require('node:fs'),assert=require('node:assert/strict')
const m=new WebAssembly.Module(fs.readFileSync(process.argv[2]))
assert.deepEqual(WebAssembly.Module.imports(m).map(i=>[i.module,i.kind,i.name]).sort(),[
 ['env','function','blood_web_font_metrics_v1'],['env','function','blood_web_measure_text_v1']])
const required=['read_surface_semantic_owners','read_surface_field_owners']
required.push('read_surface_group_owners')
if(process.argv[3]==='true'||process.argv[4]==='true'||process.argv[5]==='true'||process.argv[6]==='true'||process.argv[7]==='true'||process.argv[8]==='true'||process.argv[9]==='true'||process.argv[10]==='true'||process.argv[11]==='true'||process.argv[12]==='true')required.push('read_surface_initialize','read_surface_state')
for(const name of required)
 assert(WebAssembly.Module.exports(m).some(e=>e.name===name&&e.kind==='function'),name)
console.log('Verified two original imports and owner exports')
JS
cp "$out/ordinary/surface.wasm" "$out/font/"
cmp "$out/ordinary/surface.wasm" "$out/font/surface.wasm"
fonts="$repo/fixtures/font-roles26/fonts"
(cd "$fonts" && awk '$2=="Figtree.ttf"' SHA256SUMS | shasum -a 256 -c -)
cp "$fonts/Figtree.ttf" "$out/font/"
for kind in ordinary font; do
    (cd "$out/$kind" && shasum -a 256 *) | tee "$out/$kind.sha256"
done
if $ordinary_groups; then
    cp "$out/ordinary/surface.wasm" "$out/legacy/"
    (cd "$out/legacy" && shasum -a 256 *) | tee "$out/legacy.sha256"
fi
if [[ -n $artifacts ]]; then
    cp "$out/"{ordinary,font}.sha256 "$out/"{pin.txt,pristine.log} "$artifacts/"
    cp -R "$out/ordinary" "$out/font" "$artifacts/"
    if $ordinary_groups; then cp -R "$out/legacy" "$out/legacy.sha256" "$artifacts/"; fi
    if $ordinary_lists || $live_status || $number_candidate || $notice_event || $mixed_candidate || $range_candidate || $select_field_candidate || $button_group_keys_candidate || $roving_tab; then cp -R "$out/previous-host" "$artifacts/"; fi
    if $number_editor || $range_slider || $field_keys || $select_field_meta; then
        cp "$out/number-binder.sha256" "$out/ordinary-build/"{ir.sha256,ir-check.log} "$artifacts/"
    fi
fi
log="$out/browser.log"
if [[ -n $artifacts ]]; then log="$artifacts/browser.log"; fi
if $ordinary_groups; then
    node "$fixture/browser.cjs" "$out" --ordinary-groups 2>&1 | tee "$log"
elif $ordinary_lists; then
    node "$fixture/browser.cjs" "$out" --ordinary-lists 2>&1 | tee "$log"
    node "$fixture/compat.cjs" "$out" "${LEGACY_NAMED_ROW_LISTS_PROOF:-}" 2>&1 | tee -a "$log"
elif $select_field_meta; then
    flags=()
    if $select_field_candidate || $button_group_keys_candidate || $radio_group_candidate; then flags=(--strict); fi
    if $custom_radio_candidate; then flags=(--require-horizontal); fi
    if $vertical_radio; then flags=(--require-vertical); fi
    node "$fixture/browser.cjs" "$out/ordinary" ${flags[@]+"${flags[@]}"} 2>&1 | tee "$log"
    node "$fixture/browser.cjs" "$out/font" --font ${flags[@]+"${flags[@]}"} 2>&1 | tee -a "$log"
    if $vertical_radio; then
        node "$fixture/browser.cjs" "$out/ordinary" --old-host "$out/previous-host/ordinary" 2>&1 | tee -a "$log"
        node "$fixture/browser.cjs" "$out/font" --font --old-host "$out/previous-host/font" 2>&1 | tee -a "$log"
        if [[ -n ${HORIZONTAL_RADIO_PROOF:-} ]]; then
            node "$fixture/browser.cjs" "$HORIZONTAL_RADIO_PROOF/ordinary" --require-horizontal --host-override "$out/ordinary/host.js" 2>&1 | tee -a "$log"
            node "$fixture/browser.cjs" "$HORIZONTAL_RADIO_PROOF/font" --font --require-horizontal --host-override "$out/font/host.js" 2>&1 | tee -a "$log"
        fi
    fi
    if { $select_field_candidate || $button_group_keys_candidate || $roving_tab; } && { ! $radio_group || $radio_group_candidate; }; then
        node "$fixture/browser.cjs" "$out/ordinary" --old-host "$out/previous-host/ordinary" 2>&1 | tee -a "$log"
        node "$fixture/browser.cjs" "$out/font" --font --old-host "$out/previous-host/font" 2>&1 | tee -a "$log"
    fi
elif $field_keys; then
    flags=()
    if $field_keys_candidate; then flags=(--strict); fi
    node "$fixture/browser.cjs" "$out/ordinary" ${flags[@]+"${flags[@]}"} 2>&1 | tee "$log"
    node "$fixture/browser.cjs" "$out/font" --font ${flags[@]+"${flags[@]}"} 2>&1 | tee -a "$log"
elif $range_slider; then
    flags=()
    if $range_candidate; then flags=(--strict); fi
    node "$fixture/browser.cjs" "$out/ordinary" ${flags[@]+"${flags[@]}"} 2>&1 | tee "$log"
    node "$fixture/browser.cjs" "$out/font" --font ${flags[@]+"${flags[@]}"} 2>&1 | tee -a "$log"
    if $range_candidate; then
        node "$fixture/browser.cjs" "$out/ordinary" --old-host "$out/previous-host/ordinary" 2>&1 | tee -a "$log"
        node "$fixture/browser.cjs" "$out/font" --font --old-host "$out/previous-host/font" 2>&1 | tee -a "$log"
    fi
elif $mixed_group; then
    flags=()
    if $mixed_candidate; then flags=(--strict); fi
    node "$fixture/browser.cjs" "$out/ordinary" ${flags[@]+"${flags[@]}"} 2>&1 | tee "$log"
    node "$fixture/browser.cjs" "$out/font" --font ${flags[@]+"${flags[@]}"} 2>&1 | tee -a "$log"
    if $mixed_candidate; then
        node "$fixture/browser.cjs" "$out/ordinary" --old-host "$out/previous-host/ordinary.js" 2>&1 | tee -a "$log"
        node "$fixture/browser.cjs" "$out/font" --font --old-host "$out/previous-host/font.js" 2>&1 | tee -a "$log"
    fi
elif $number_editor; then
    flags=()
    if $number_candidate; then flags=(--strict); fi
    node "$fixture/browser.cjs" "$out/ordinary" ${flags[@]+"${flags[@]}"} 2>&1 | tee "$log"
    node "$fixture/browser.cjs" "$out/font" --font ${flags[@]+"${flags[@]}"} 2>&1 | tee -a "$log"
    if $number_candidate; then
        node "$fixture/browser.cjs" "$out/ordinary" --old-host "$out/previous-host/ordinary.js" 2>&1 | tee -a "$log"
        node "$fixture/browser.cjs" "$out/font" --font --old-host "$out/previous-host/font.js" 2>&1 | tee -a "$log"
    fi
elif $notice_event; then
    node "$fixture/browser.cjs" "$out/ordinary" 2>&1 | tee "$log"
    node "$fixture/browser.cjs" "$out/font" --font 2>&1 | tee -a "$log"
    node "$fixture/browser.cjs" "$out/ordinary" --old-host "$out/previous-host/ordinary.js" 2>&1 | tee -a "$log"
    node "$fixture/browser.cjs" "$out/font" --font --old-host "$out/previous-host/font.js" 2>&1 | tee -a "$log"
elif $live_status; then
    node "$fixture/browser.cjs" "$out/ordinary" --strict 2>&1 | tee "$log"
    node "$fixture/browser.cjs" "$out/font" --strict --font 2>&1 | tee -a "$log"
    node "$fixture/browser.cjs" "$out/ordinary" --old-host "$out/previous-host/ordinary.js" 2>&1 | tee -a "$log"
else
    node "$fixture/browser.cjs" "$out" 2>&1 | tee "$log"
fi

if $hover && [[ -n $artifacts ]]; then cp "$out"/hover-*.png "$artifacts/"; fi
