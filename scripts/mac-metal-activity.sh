#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../fixtures/metal-activity"
out=$(mktemp -d /tmp/metal-activity.XXXXXX)
echo "$out"
clang -fobjc-arc -Wall -Werror -O2 main.m -framework Cocoa -framework QuartzCore -framework Metal -framework CoreText -o "$out/bench"
"$out/bench" <trace.txt >"$out/results.csv" 2>"$out/native.log" || { tail "$out/native.log"; exit 1; }
if [[ -n ${VEIN_DISPLAY_CHECK:-} ]]; then
  grep -E 'visible|display' "$out/native.log"
else
  python3 report.py "$out"
fi
python3 display.py "$out"
