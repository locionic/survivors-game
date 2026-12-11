#!/usr/bin/env bash
set -euo pipefail

# Export and push Linux & Windows Desktop builds of Z-Survivor: Outbreak to itch.io
REPO_SLUG="${ITCH_REPO:-locionic/survivorquest}"
BUTLER_BIN="${BUTLER_BIN:-$(command -v butler || echo "$HOME/.local/bin/butler")}"
GODOT_BIN="${GODOT:-$(command -v godot || echo "$HOME/.local/bin/godot")}"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if [ -f "$REPO_ROOT/.env" ]; then
  set -a
  # shellcheck disable=SC1091
  . "$REPO_ROOT/.env"
  set +a
fi

if [ -z "${BUTLER_API_KEY:-}" ]; then
  if [ -n "${1:-}" ]; then
    export BUTLER_API_KEY="$1"
  else
    echo "Error: BUTLER_API_KEY environment variable or argument required."
    exit 1
  fi
fi

if [ "${SKIP_CI:-0}" != "1" ]; then
  "$REPO_ROOT/scripts/ci.sh"
fi

LINUX_DIR="$REPO_ROOT/build/linux"
WIN_DIR="$REPO_ROOT/build/windows"
rm -rf "$LINUX_DIR" "$WIN_DIR"
mkdir -p "$LINUX_DIR" "$WIN_DIR"
touch "$REPO_ROOT/build/.gdignore"

echo "Importing latest assets before desktop export..."
"$GODOT_BIN" --headless --path "$REPO_ROOT" --import --quit

echo "Exporting Linux x86_64 release..."
"$GODOT_BIN" --headless --path "$REPO_ROOT" --export-release "Linux" "$LINUX_DIR/Z-Survivor-Outbreak.x86_64"
chmod +x "$LINUX_DIR/Z-Survivor-Outbreak.x86_64"
test -s "$LINUX_DIR/Z-Survivor-Outbreak.x86_64"

echo "Exporting Windows Desktop x86_64 release..."
"$GODOT_BIN" --headless --path "$REPO_ROOT" --export-release "Windows Desktop" "$WIN_DIR/Z-Survivor-Outbreak.exe"
test -s "$WIN_DIR/Z-Survivor-Outbreak.exe"

GIT_REV="$(git rev-parse --short HEAD 2>/dev/null || echo 'live')"
VERSION="z-survivor-outbreak-${GIT_REV}"

echo "Pushing Linux build to ${REPO_SLUG}:linux (version: $VERSION)..."
"$BUTLER_BIN" push --userversion "$VERSION" "$LINUX_DIR" "${REPO_SLUG}:linux"
"$BUTLER_BIN" status "${REPO_SLUG}:linux"

echo "Pushing Windows build to ${REPO_SLUG}:windows (version: $VERSION)..."
"$BUTLER_BIN" push --userversion "$VERSION" "$WIN_DIR" "${REPO_SLUG}:windows"
"$BUTLER_BIN" status "${REPO_SLUG}:windows"

echo "Successfully deployed Linux & Windows desktop builds to itch.io!"
