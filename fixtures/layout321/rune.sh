#!/bin/bash
set -euo pipefail
rune=$(cd "$1" && pwd)
test "$(git -C "$rune" rev-parse HEAD)" = a9c429fe8c2e4815d49437b196edeb5909c634c6
out=$(mktemp -d)
trap 'rm -rf -- "$out"' EXIT
git -C "$rune" archive HEAD crates/rune-layout | tar -xf - -C "$out"
mkdir "$out/src"
cp "$(dirname "$0")/rune.rs" "$out/src/main.rs"
cat > "$out/Cargo.toml" <<'TOML'
[package]
name="reference"
version="0.1.0"
edition="2024"
[dependencies]
rune-layout={path="crates/rune-layout"}
[workspace]
[workspace.package]
edition="2024"
license="MIT"
[workspace.lints]
[lints]
workspace=true
TOML
cargo run --manifest-path "$out/Cargo.toml" --offline
