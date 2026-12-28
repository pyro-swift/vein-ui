#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 1 || $# -gt 2 ]]; then
  echo "Usage: $0 <path-to-blood-v0.0.22-pin>" >&2
  echo "       $0 <path-to-blood-v0.0.25-pin> --cpu-invalidation|--cpu-damage" >&2
  exit 2
fi

PIN="$1"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

# Run macOS onscreen AppKit/WindowServer timing gates serially to avoid
# desktop compositor contention and frame-pacing jitter.
GATES=(
  scripts/tracer.sh
  scripts/mac-receipts.sh
  scripts/geometry-input.sh
  scripts/focus-modal.sh
  scripts/text-ime.sh
  scripts/pacing-motion.sh
  scripts/mac-a11y.sh
  scripts/resource-lifetime.sh
  scripts/mac-inspector.sh
  scripts/desktop-gate.sh
  scripts/framework-exam-native.sh
)

# The optional Blood .25 CPU experiment uses a separate disposable stage.
if [[ ${2:-} == --cpu-invalidation ]]; then
  GATES=(scripts/mac-cpu-invalidation.sh)
elif [[ ${2:-} == --cpu-damage ]]; then
  GATES=(scripts/mac-cpu-damage.sh)
elif [[ $# -gt 1 ]]; then
  echo "Unknown gate: $2" >&2
  exit 2
fi

for gate in "${GATES[@]}"; do
  echo "=== [SERIAL MAC ONSCREEN GATE] $gate ==="
  "$gate" "$PIN"
done

echo "ALL_MAC_ONSCREEN_GATES_OK"
