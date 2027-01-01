#!/bin/bash
set -euo pipefail
if [[ $# != 5 ]]; then
    echo 'usage: replay.sh <blood-source> <blood-bin-dir> <rune> <gpui> <fresh-output-dir>' >&2
    exit 2
fi
here=$(cd "$(dirname "$0")" && pwd)
mkdir "$5"
cargo run --manifest-path "$here/Cargo.toml" --locked --offline > "$5/taffy.jsonl"
"$here/rune.sh" "$3" > "$5/rune.jsonl"
"$here/gpui.sh" "$4" > "$5/gpui.jsonl"
"$here/blood.sh" "$1" "$2" > "$5/blood.jsonl" 2> "$5/blood.log"
python3 "$here/check.py" "$5" | tee "$5/comparison.txt"
