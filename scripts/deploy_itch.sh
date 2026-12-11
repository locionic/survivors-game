#!/usr/bin/env bash
set -euo pipefail

# Deploy Z-Survivor: Outbreak to itch.io (locionic/survivorquest:html5)
TARGET="${ITCH_TARGET:-locionic/survivorquest:html5}"
BUTLER_BIN="${BUTLER_BIN:-$(command -v butler || echo "$HOME/.local/bin/butler")}"
GODOT_BIN="${GODOT:-$(command -v godot || echo "$HOME/.local/bin/godot")}"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="$REPO_ROOT/build/web"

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
    echo "Usage: BUTLER_API_KEY=xxx ./scripts/deploy_itch.sh [or ./scripts/deploy_itch.sh <key>]"
    exit 1
  fi
fi

if ! command -v "$BUTLER_BIN" &>/dev/null && [ ! -f "$BUTLER_BIN" ]; then
  echo "Installing butler..."
  curl -sL https://github.com/itchio/butler/releases/download/v15.32.0/butler-linux-amd64.zip -o /tmp/butler.zip
  unzip -qo /tmp/butler.zip -d /tmp/butler_unzip
  mkdir -p "$(dirname "$BUTLER_BIN")"
  mv /tmp/butler_unzip/linux-amd64/* "$(dirname "$BUTLER_BIN")/"
  chmod +x "$BUTLER_BIN"
fi

if [ "${SKIP_CI:-0}" != "1" ]; then
  "$REPO_ROOT/scripts/ci.sh"
fi

rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"
touch "$REPO_ROOT/build/.gdignore"
echo "Importing latest assets before packing Web resources..."
"$GODOT_BIN" --headless --path "$REPO_ROOT" --import --quit
echo "Rebuilding the complete Web export and fresh index.pck..."
"$GODOT_BIN" --headless --path "$REPO_ROOT" --export-release "Web" "$BUILD_DIR/index.html"
test -s "$BUILD_DIR/index.pck"
python3 "$REPO_ROOT/tools/ai_dev/prepare_web_build.py" --portal itch

GIT_REV="$(git rev-parse --short HEAD 2>/dev/null || echo 'live')"
VERSION="z-survivor-outbreak-${GIT_REV}"

echo "Pushing $BUILD_DIR to $TARGET (version: $VERSION)..."
"$BUTLER_BIN" push --userversion "$VERSION" "$BUILD_DIR" "$TARGET"
"$BUTLER_BIN" status "$TARGET"
echo "Successfully deployed to itch.io!"
