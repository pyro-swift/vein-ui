#!/bin/bash
set -euo pipefail
source=$(cd "$1" && pwd)
test "$(git -C "$source" rev-parse HEAD)" = 17109f07a5a7f75b484de73404341b40497c957a
out=$(mktemp -d)
trap 'rm -rf -- "$out"' EXIT
git -C "$source" archive HEAD | tar -xf - -C "$out"
cp "$(dirname "$0")/gpui.rs" "$out/crates/gpui/tests/layout321.rs"
cd "$out"
cargo +stable test --locked -p gpui --features test-support,gpui_platform/runtime_shaders --test layout321 -- --nocapture | sed -n 's/^.*LAYOUT321 //p'
