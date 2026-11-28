#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

echo "[1/2] Importing assets and checking scripts..."
godot --headless --path . --import --quit

echo "[2/2] Running Z-Survivor verification scene..."
OUT=$(godot --headless --path . res://tests/verify_game.tscn --quit-after 10 2>&1)
echo "$OUT"
! echo "$OUT" | grep -q "SCRIPT ERROR"
echo "$OUT" | grep -q "ALL Z-SURVIVOR CHECKS PASSED"
