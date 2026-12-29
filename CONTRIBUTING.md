# Contributing

Use the [repository map](docs/README.md) to locate engine contracts, tests and evidence. The [local verification index](scripts/README.md) identifies the gate and its supported toolchain.

## Checks before opening a PR

Run the static invariants script locally:

```sh
./scripts/check-invariants.sh
```

CI runs this script on every pull request and push to `main`.

For changes in `engine/`, `host_*` or `patches/`, choose the relevant [verification gate](scripts/README.md) and matching [toolchain](docs/toolchains.md). The portable gate uses Blood 0.0.26; older native gates require their exact frozen pin. On macOS, run onscreen AppKit/WindowServer timing gates serially via `scripts/run-mac-onscreen-gates.sh <pin>`.

## Pull request guidelines

- Keep each PR focused on one logical change. Split multi-ticket work into stacked PRs rather than one large diff.
- Keep `engine/*.blood` free of platform host references.
- Do not hardcode local user paths or private hostnames in scripts or docs.
- Report unverified hardware, accessibility daemon, or soak lanes honestly as `BLOCKED` or `PARTIAL`. See [CODING_STANDARDS.md](CODING_STANDARDS.md) for review expectations.
