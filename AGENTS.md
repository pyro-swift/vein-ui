# Vein UI Agent Navigation

Start with the [repository map](docs/README.md) and [verification index](scripts/README.md).

- **Engine contracts & specs**: Read `docs/native-tracer-contract.md`, `docs/identity-contract.md`, and `docs/framework-exam-budgets.md` before changing `engine/`, `host_*`, or `patches/`.
- **Blood pin**: Use v0.0.26 for the portable engine. Native consumers must remain on their qualified pinned host lanes until integration gates pass. See [toolchains and platform evidence](docs/toolchains.md) for the remaining host gates and rollback revision.
- **Deterministic invariants**: Run `scripts/check-invariants.sh` before committing or opening a PR.
- **Cross-platform verification**: Before marking any Windows or Linux lane `BLOCKED`, check any configured remote build/test hosts (e.g., `~/.ssh/config`).
- **macOS onscreen timing gates**: Run AppKit/WindowServer foreground gates serially via `scripts/run-mac-onscreen-gates.sh <pin>` (keep offscreen and portable gates parallel).
- **Code review**: Consult `CODING_STANDARDS.md` during review.
