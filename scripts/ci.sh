#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
REPO_ROOT="$(pwd)"
GODOT_BIN="${GODOT:-$(command -v godot || echo "$HOME/.local/bin/godot")}"

# Keep headless CI saves isolated from the developer's real user:// directory.
export XDG_DATA_HOME="$REPO_ROOT/.ci_userdata"
mkdir -p "$XDG_DATA_HOME"

echo "[1/3] Importing assets and checking scripts..."
"$GODOT_BIN" --headless --path . --import --quit

echo "[2/3] Running Z-Survivor verification scene..."
OUT=$("$GODOT_BIN" --headless --path . res://tests/verify_game.tscn 2>&1) || { echo "$OUT"; exit 1; }
echo "$OUT"
! echo "$OUT" | grep -q "SCRIPT ERROR"
echo "$OUT" | grep -q "ALL Z-SURVIVOR CHECKS PASSED"

echo "[3/3] Checking portal packaging..."
python3 tools/ai_dev/test_prepare_web_build.py
