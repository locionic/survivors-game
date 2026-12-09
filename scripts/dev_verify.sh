#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
mkdir -p build/web
touch build/.gdignore
rm -f build/web/*.import

godot --headless --path . --import
./scripts/ci.sh
godot --headless --path . --export-pack "Web" build/web/index.pck
python3 tools/ai_dev/prepare_web_build.py
python3 tools/ai_dev/qa_visual.py --skip-export --skip-qa
