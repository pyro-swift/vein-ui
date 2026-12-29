# Vein UI

A retained UI engine for Blood. Vein provides portable primitives for keyed identity, layout, input, rendering and resources, with native host adapters.

For application components and themes, see [Vein UI Kit](https://github.com/pyro-swift/vein-ui-kit).

## Toolchain pin

The portable engine uses [Blood 0.0.26](https://github.com/anomalyco/blood/releases/tag/v0.0.26).

Quickstart on Apple Silicon macOS or x86-64 Linux (with Git, GitHub CLI and Clang):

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

The gate checks the release archive, source revision and patch hashes before running identity and ownership tests. Linux requires Clang 20 by default.

## Platform status

Blood 0.0.26 portable checks pass. Mac Metal and Windows D3D11 have optional native qualification profiles. Desktop release acceptance and other host migration work remain open.

See [toolchains and platform evidence](docs/toolchains.md) for native stages and historical reproduction.

## Explore

- [Repository map and engine contracts](docs/README.md)
- [Local verification](scripts/README.md)
- [Roadmap](ROADMAP.md)
- [Contributing](CONTRIBUTING.md)

[MIT License](LICENSE)
