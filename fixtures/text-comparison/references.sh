#!/bin/bash
set -euo pipefail
src=$(cd "$1" && pwd -P)
case "$2" in
    rune) rev=a9c429fe8c2e4815d49437b196edeb5909c634c6; pkg=rune-text; flags=--features=rune-text/default ;;
    gpui) rev=17109f07a5a7f75b484de73404341b40497c957a; pkg=gpui_platform_apple; flags=--features=gpui_platform_apple/font-kit ;;
    *) exit 2 ;;
esac
test "$(git -C "$src" rev-parse HEAD)" = "$rev"
cd "$(dirname "$0")"
checker=$PWD/check-mask.awk
fonts=$(cd ../font-roles26/fonts && pwd -P)
(cd "$fonts"; shasum -a 256 -c SHA256SUMS >&2)
out=$(mktemp -d)
git -C "$src" archive "$rev" | tar -xf - -C "$out"
mkdir -p "$out/crates/$pkg/examples"
cp "$2.rs" "$out/crates/$pkg/examples/probe322.rs"
cd "$out"
cargo +1.100.1 run --locked "$flags" -j2 -p "$pkg" --example probe322 -- "$fonts/InterVariable.ttf" > "$out/$2.tsv"
awk -F '\t' '
$1=="layout" {if ($5<=0 || $6<=0 || $7<=0 || (($2!="A漢") != ($8=="matched")) || seen[$2,$3,$4]++) exit 1; n++}
$1=="caret" {if ($3!=$4 || ($3!=0 && $3!=3 && $3!=4)) exit 1; c++}
END {if (n!=32 || c!=6) exit 1}' "$out/$2.tsv"
if [[ $2 == gpui ]]; then awk -f "$checker" "$out/$2.tsv"; fi
cat "$out/$2.tsv"
