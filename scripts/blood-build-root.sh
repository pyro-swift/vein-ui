#!/usr/bin/env bash
# Source once in the outer synchronous gate, after allocating its evidence directory.
# The caller owns $out and keeps it for receipts and artifact handoff.
if [[ -n $(trap -p EXIT) ]]; then
    echo "Blood build root requires the outer gate's exit trap" >&2
    exit 2
fi
out=$(cd "$out" && pwd -P)
vein_build_root=$(mktemp -d "$out/.build.XXXXXX")
vein_build_id=$(python3 -c 'import os,sys; s=os.lstat(sys.argv[1]); print(s.st_dev,s.st_ino)' "$vein_build_root")
readonly vein_build_root vein_build_id

vein_release_build() {
    local status=$?
    trap - EXIT
    trap '' INT TERM HUP
    if ! python3 - "$vein_build_root" "$vein_build_id" <<'PY'
import os, shutil, stat, sys
path, identity = sys.argv[1:]
s = os.lstat(path)
if (not stat.S_ISDIR(s.st_mode) or s.st_uid != os.getuid()
        or f"{s.st_dev} {s.st_ino}" != identity or not shutil.rmtree.avoids_symlink_attacks):
    sys.exit("Refusing to release an unverified Blood build root")
shutil.rmtree(path)
PY
    then
        echo "Build cleanup failed: $vein_build_root" >&2
        if [[ $status == 0 ]]; then status=1; fi
    fi
    exit "$status"
}
trap vein_release_build EXIT
# Bash waits for the foreground command or pipeline before running these traps.
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP
