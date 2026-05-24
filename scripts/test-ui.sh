#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
QT_QPA_PLATFORM=offscreen qmltestrunner -input "$ROOT/tests/tst_pet_picker.qml" -import "$ROOT/cut-pet-ui/qml" "$@"

smoke_output="$(timeout 5s quickshell --no-color --path "$ROOT/cut-pet-ui/pet_picker_smoke.qml" 2>&1)"
printf '%s\n' "$smoke_output"
if ! grep -q "PET_PICKER_SMOKE=pass" <<<"$smoke_output"; then
  exit 1
fi
