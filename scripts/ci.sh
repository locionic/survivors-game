#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

echo "[1/3] Importing assets and checking scripts..."
godot --headless --path . --import --quit

echo "[2/3] Running Z-Survivor verification scene..."
OUT=$(godot --headless --path . res://tests/verify_game.tscn 2>&1)
echo "$OUT"
! echo "$OUT" | grep -q "SCRIPT ERROR"
echo "$OUT" | grep -q "ALL Z-SURVIVOR CHECKS PASSED"

echo "[3/3] Checking portal packaging..."
python3 tools/ai_dev/test_prepare_web_build.py
