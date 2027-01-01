#!/bin/bash
set -euo pipefail
src=$(cd "$1" && pwd -P)
cd "$(dirname "$0")"
out=$(mktemp -d)
./run.sh "$src" > "$out/results.tsv"
awk -F '\t' '
$1=="binding" {if ($2==$3 || $2!=$4 || $3!=$5) exit 1; binding++}
$1=="sample" {if ($7<=0 || $8<=0 || $10<1 || $12<1 || $13!~/^Inter-Regular_Thin/ || ($2=="A漢" && $13!~/,/) || seen[$2,$4,$5,$6]++) exit 1; n++}
$1=="field" {if ($4!=$5) exit 1; hits++}
END {if (hits!=12 || n!=64 || binding!=2) exit 1}' "$out/results.tsv"
cat "$out/results.tsv"
