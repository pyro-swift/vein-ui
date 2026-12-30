#!/usr/bin/env bash
# Source with the gate's .27 profile, pin and optional --blood27 flag.
# Keep the .26 staging and negative controls in each original gate.
[[ $(uname -sm) == 'Darwin arm64' && ( $# == 2 || ( $# == 3 && $3 == --blood27 ) ) ]] || exit 2
if [[ ${3:-} == --blood27 ]]; then
    source "$repo/scripts/prepare-blood27.sh" "$2"
    blood27_workspace "$out/ws" "$1"
else
    source "$repo/scripts/prepare-blood26-portable.sh" "$2"
fi
