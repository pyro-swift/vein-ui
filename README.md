<h1>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/brand/vein-dark.svg">
    <img src="docs/brand/vein-light.svg" width="244" alt="Vein UI">
  </picture>
</h1>

A native retained UI engine for Blood.

## Toolchain pin

The portable engine uses [Blood 0.0.26](https://github.com/anomalyco/blood/releases/tag/v0.0.26).

On macOS arm64 or Linux x86-64 (Git, GitHub CLI and Clang; Linux requires Clang 20):

```sh
case "$(uname -s)/$(uname -m)" in
  Darwin/arm64) platform=macos-arm64 ;;
  Linux/x86_64) platform=linux-x86_64 ;;
  *) echo "Unsupported host"; exit 1 ;;
esac

pin="$(mktemp -d)"
gh release download v0.0.26 -R anomalyco/blood -D "$pin" \
  -p "blood-0.0.26-$platform.tar.gz" -p SHA256SUMS.txt
git clone --depth 1 --branch v0.0.26 \
  https://github.com/anomalyco/blood.git "$pin/source"

./scripts/identity.sh "$pin"
```

[Engine docs](docs/README.md) | [Examples and tests](fixtures/README.md) | [Vein UI Kit](https://github.com/pyro-swift/vein-ui-kit) | [Roadmap](ROADMAP.md) | [MIT License](LICENSE)
