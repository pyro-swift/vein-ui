# Blood v0.0.30 Candidate · macOS arm64

On 2027-01-01 the official [latest release](https://github.com/anomalyco/blood/releases/tag/v0.0.30)
was public and final. Its tag and release target resolved to
`c28f09053cb2fdabfd3bd6ee6aa8222ad3614309`. The [batch lock](../../scripts/blood30.lock.json)
records published asset digests. Only the macOS arm64 asset was downloaded
and verified here. The source commit pins the workspace packages.
[Inputs and executable hashes](pin.txt) identify the run.

**Do not promote.** The [full #321 fixture](stock.log) was refused before
execution because the release lacks View.flex. With only that call and
case removed in disposable staging, [four other cases](nonflex.log)
produced [16 observations](nonflex.jsonl) matching the corresponding
[historical geometry](../layout321/blood.jsonl) byte for byte. No new
Rune or GPUI run is implied. The dev portable patch also fails a dry
application check against this release. Neither the patch nor any host
was installed. Stable pins are unchanged. Migration and rollback remain open.

```sh
set -eu
pin=$(mktemp -d)
rev=c28f09053cb2fdabfd3bd6ee6aa8222ad3614309
git init -q "$pin/source"
git -C "$pin/source" fetch --depth=1 https://github.com/anomalyco/blood.git "$rev"
git -C "$pin/source" checkout --detach "$rev"
gh release download v0.0.30 -R anomalyco/blood -D "$pin" -p blood-0.0.30-macos-arm64.tar.gz
scripts/check-blood30-stock.sh "$pin"  # expected exit 2 after non-Flex comparison
```

Once staged, the script runs offline. See [ADR-0006](../../docs/adr/0006-prefer-upstream-releases.md).
