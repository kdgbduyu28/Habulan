#!/usr/bin/env bash
#
# Install Godot 4.7.2 (macOS) and only the export templates Habulan needs
# (Android + single-threaded Web). Safe to re-run: skips what is already there.
#
#   ./tools/install_godot.sh
#
set -euo pipefail

VERSION=4.7.2
TAG="${VERSION}-stable"
BASE="https://github.com/godotengine/godot/releases/download/${TAG}"
APP=/Applications/Godot.app
TEMPLATES="$HOME/Library/Application Support/Godot/export_templates/${VERSION}.stable"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "Free disk before: $(df -h / | awk 'NR==2{print $4}')"

if [[ -x "$APP/Contents/MacOS/Godot" ]] && "$APP/Contents/MacOS/Godot" --version 2>/dev/null | grep -q "^${VERSION}\.stable"; then
  echo "Godot ${VERSION} already installed at $APP"
else
  echo "Downloading Godot ${VERSION} editor..."
  curl -fL --progress-bar -o "$TMP/godot.zip" "${BASE}/Godot_v${TAG}_macos.universal.zip"
  rm -rf "$APP"
  ditto -x -k "$TMP/godot.zip" /Applications/
  rm -f "$TMP/godot.zip"
  xattr -dr com.apple.quarantine "$APP" 2>/dev/null || true
  echo "Installed $APP"
fi

if [[ -f "$TEMPLATES/version.txt" ]] && ls "$TEMPLATES"/android_release.apk >/dev/null 2>&1 && ls "$TEMPLATES"/web_nothreads_release.zip >/dev/null 2>&1; then
  echo "Export templates already in $TEMPLATES"
else
  echo "Downloading export templates (~1.2 GB; only Android + Web are kept)..."
  curl -fL --progress-bar -o "$TMP/templates.tpz" "${BASE}/Godot_v${TAG}_export_templates.tpz"
  mkdir -p "$TEMPLATES"
  unzip -q -o "$TMP/templates.tpz" 'templates/version.txt' 'templates/android_*' 'templates/web_nothreads_*' -d "$TMP/t"
  rm -f "$TMP/templates.tpz"
  cp "$TMP"/t/templates/* "$TEMPLATES"/
  echo "Templates in $TEMPLATES:"
  ls -1 "$TEMPLATES"
fi

echo "Free disk after: $(df -h / | awk 'NR==2{print $4}')"
