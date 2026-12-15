#!/usr/bin/env bash
# Start from a clean checkout on Linux, macOS or the Windows Unity builder.
set -euo pipefail
cd "$(dirname "$0")/.."
case "$(uname -s)" in
  CYGWIN*|MINGW*|MSYS*)
    script="$(cygpath -aw "$PWD/integration/prepare-windows.ps1")"
    exec powershell.exe -NoProfile -NonInteractive -File "$script"
    ;;
esac
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
if [ -n "${GODOT_BIN:-}" ]; then
  engine="$GODOT_BIN"
elif command -v godot >/dev/null && godot --version | grep -q '^4\.5\.1\.'; then
  engine=godot
else
  base=https://github.com/godotengine/godot/releases/download/4.5.1-stable
  if [[ "$(uname -s)" == Darwin ]]; then
    root=Godot_v4.5.1-stable_macos.universal
    engine="$STAGE/Godot.app/Contents/MacOS/Godot"
  else
    root=Godot_v4.5.1-stable_linux.x86_64
    engine="$STAGE/$root"
  fi
  curl -fsSL --retry 3 "$base/$root.zip" -o "$STAGE/godot.zip"
  unzip -q "$STAGE/godot.zip" -d "$STAGE"
  chmod +x "$engine"
fi
mkdir "$STAGE/game"
# Stage only runtime files. Do not copy Unity, CI fixtures or player saves into the APK.
cp -R *.gd *.tscn *.godot export_presets.cfg "$STAGE/game/"
"$engine" --headless --path "$STAGE/game" --editor --import > "$STAGE/import.log" 2>&1 || { tail -100 "$STAGE/import.log"; exit 1; }
"$engine" --headless --path "$STAGE/game" --export-pack Android "$STAGE/game.zip" > "$STAGE/export.log" 2>&1 || { tail -100 "$STAGE/export.log"; exit 1; }
if grep -E 'Parse Error|Failed to load script|SCRIPT ERROR' "$STAGE/"*.log; then exit 1; fi
unzip -tq "$STAGE/game.zip"
for asset in project.binary .godot/uid_cache.bin table_port.gdc main.gdc real_roster.gdc; do
  unzip -p "$STAGE/game.zip" "$asset" > "$STAGE/item"
  test -s "$STAGE/item"
done
cp "$STAGE/game.zip" integration/Unity/Host/game.zip
echo "Prepared the Android management assets."
