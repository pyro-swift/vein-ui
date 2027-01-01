#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 1 || $# -gt 2 ]]; then
  echo "Usage: $0 <path-to-blood-v0.0.22-pin> [--gauges22|--interaction|--task-table|--short22|--soak22|--input22|--receipts22|--live-resource22|--live-scale22|--live-text22|--rest-routes22]" >&2
  echo "       $0 <list320-build-directory> --list320" >&2
  echo "       $0 <pin> --metal-activity (standalone Metal, no Blood build)" >&2
  echo "       $0 <path-to-blood-v0.0.25-pin> --cpu-invalidation|--cpu-damage" >&2
  echo "       $0 <path-to-blood-v0.0.26-pin> --accepted-frame|--image-retirement|--hierarchy|--active|--outline-posts|--focus-repaint|--navigation|--visibility|--cover" >&2
  echo "       $0 <path-to-blood-v0.0.27-pin> --blood27" >&2
  echo "       $0 <input323-build-directory> --input323" >&2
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

# Standalone Metal and isolated Blood .25 experiments run separately.
if [[ ${2:-} == --metal-activity ]]; then
  GATES=(scripts/mac-metal-activity.sh)
elif [[ ${2:-} == --list320 ]]; then
  GATES=(fixtures/list320/serial.py)
elif [[ ${2:-} == --cpu-invalidation ]]; then
  GATES=(scripts/mac-cpu-invalidation.sh)
elif [[ ${2:-} == --cpu-damage ]]; then
  GATES=(scripts/mac-cpu-damage.sh)
elif [[ ${2:-} == --accepted-frame ]]; then
  GATES=(scripts/mac-accepted-frame.sh)
elif [[ ${2:-} == --image-retirement ]]; then
  GATES=(scripts/mac-image-retirement.sh)
elif [[ ${2:-} == --hierarchy ]]; then
  GATES=(scripts/mac-hierarchy26.sh)
elif [[ ${2:-} == --active ]]; then
  GATES=(scripts/mac-active26.sh)
elif [[ ${2:-} == --outline-posts ]]; then
  GATES=(scripts/mac-outline-posts26.sh)
elif [[ ${2:-} == --focus-repaint ]]; then
  GATES=(scripts/mac-focus-repaint26.sh)
elif [[ ${2:-} == --navigation ]]; then
  GATES=(scripts/mac-navigation26.sh)
elif [[ ${2:-} == --input323 ]]; then
  GATES=(fixtures/input323/serial.py)
elif [[ ${2:-} == --cover ]]; then
  GATES=(scripts/mac-cover26.sh)
elif [[ ${2:-} == --visibility ]]; then
  GATES=(scripts/mac-visibility26.sh)
elif [[ ${2:-} == --blood27 ]]; then
  GATES=(scripts/mac-accepted-frame.sh scripts/mac-image-retirement.sh scripts/mac-outline-posts26.sh scripts/mac-visibility26.sh)
elif [[ ${2:-} == --live-text22 || ${2:-} == --live-resource22 || ${2:-} == --live-scale22 ]]; then
  GATES=(scripts/mac-a11y.sh)
elif [[ ${2:-} == --interaction || ${2:-} == --task-table ]]; then
  GATES=(scripts/mac-inspector.sh)
elif [[ ${2:-} == --gauges22 ]]; then
  GATES=(scripts/mac-resource-gauges.sh)
elif [[ ${2:-} == --input22 ]]; then
  GATES=(scripts/geometry-input.sh scripts/focus-modal.sh scripts/text-ime.sh)
elif [[ ${2:-} == --receipts22 ]]; then
  GATES=(scripts/mac-receipts.sh scripts/resource-lifetime.sh)
elif [[ ${2:-} == --rest-routes22 || ${2:-} == --short22 || ${2:-} == --soak22 ]]; then
  GATES=(scripts/desktop-gate.sh)
elif [[ $# -gt 1 ]]; then
  echo "Unknown gate: $2" >&2
  exit 2
fi

for gate in "${GATES[@]}"; do
  echo "=== [SERIAL MAC ONSCREEN GATE] $gate ==="
  if [[ ${2:-} == --gauges22 ]]; then
    "$gate" "$PIN" --confirm-owned-window
  elif [[ ${2:-} == --live-text22 || ${2:-} == --live-resource22 || ${2:-} == --live-scale22 || ${2:-} == --rest-routes22 || ${2:-} == --soak22 || ${2:-} == --interaction || ${2:-} == --task-table || ${2:-} == --blood27 ]]; then
    "$gate" "$PIN" "$2"
  else
    "$gate" "$PIN"
  fi
done

echo "ALL_MAC_ONSCREEN_GATES_OK"
