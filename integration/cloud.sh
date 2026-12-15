#!/usr/bin/env bash
# Unity Build Automation pre-build script for Windows or macOS builders.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
for candidate in "$here" "${WORKSPACE:-/missing}/integration" "$PWD/integration" "$PWD/.."; do
  if [[ -f "$candidate/prepare.sh" && -f "$candidate/../project.godot" ]]; then
    bash "$candidate/prepare.sh"
    exit 0
  fi
done
echo "Check out the entire League Manager repository." >&2
exit 1
