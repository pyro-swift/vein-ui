#!/usr/bin/env bash
# Opt-in software Vulkan profile for a single diagnostic process tree.
set -euo pipefail
if (( $# < 1 )); then
    echo "usage: $0 command [args...]" >&2
    exit 2
fi
shopt -s nullglob
drivers=(/usr/share/vulkan/icd.d/lvp_icd*.json)
if (( ${#drivers[@]} != 1 )) || [[ ! -r ${drivers[0]} ]]; then
    echo "Expected one readable Mesa lavapipe manifest" >&2
    exit 2
fi
unset VK_ICD_FILENAMES VK_ADD_DRIVER_FILES
export VK_DRIVER_FILES="${drivers[0]}" LP_NUM_THREADS=1 MALLOC_ARENA_MAX=1
echo "Software only: VK_DRIVER_FILES=$VK_DRIVER_FILES LP_NUM_THREADS=$LP_NUM_THREADS MALLOC_ARENA_MAX=$MALLOC_ARENA_MAX"
sha256sum "$VK_DRIVER_FILES"
exec "$@"
