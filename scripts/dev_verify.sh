#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
GODOT_BIN="${GODOT:-$(command -v godot || echo "$HOME/.local/bin/godot")}"

mkdir -p build/web
touch build/.gdignore
rm -f build/web/*.import

"$GODOT_BIN" --headless --path . --import --quit
./scripts/ci.sh
if [ -f build/web/index.html ] && [ -f build/web/index.js ] && [ -f build/web/index.wasm ]; then
  "$GODOT_BIN" --headless --path . --export-pack "Web" build/web/index.pck
else
  "$GODOT_BIN" --headless --path . --export-release "Web" build/web/index.html
fi
python3 tools/ai_dev/prepare_web_build.py --portal itch
python3 tools/ai_dev/qa_visual.py --skip-export --skip-qa
