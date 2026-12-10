#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -gt 1 ]; then
    echo "Usage: $0 [itch|crazygames|poki]" >&2
    exit 2
fi

PORTAL="${1:-itch}"
case "$PORTAL" in
    itch) ZIP_NAME="z_survivor_outbreak_web.zip" ;;
    crazygames|poki) ZIP_NAME="z_survivor_outbreak_${PORTAL}.zip" ;;
    *)
        echo "Unsupported portal: $PORTAL (expected itch, crazygames, or poki)" >&2
        exit 2
        ;;
esac

# Derived from this script's own location, the same way scripts/ci.sh:19 does it.
# It used to be the hardcoded absolute path /home/renovibe79/survivors-game, which
# only ever resolved on the machine that wrote it -- so on any other machine this
# script exported a nonexistent directory and wrote the upload zip into a $HOME
# that did not exist yet.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$SCRIPT_DIR"
BUILD_DIR="$PROJECT_DIR/build/web"
GODOT_BIN="${GODOT:-$(command -v godot || echo "$HOME/.local/bin/godot")}"

rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"
touch "$PROJECT_DIR/build/.gdignore"

echo "=== Exporting Z-Survivor: Outbreak for Web (CrazyGames / Poki / itch.io) ==="
echo "Portal target: $PORTAL"

if [ "${SKIP_CI:-0}" != "1" ]; then
    "$PROJECT_DIR/scripts/ci.sh"
fi

TEMPLATES_DIR="$HOME/.local/share/godot/export_templates/4.3.stable"

if [ ! -f "$TEMPLATES_DIR/web_nothreads_release.zip" ] && [ ! -f "$TEMPLATES_DIR/web_nothreads.zip" ] && [ ! -f "$TEMPLATES_DIR/web_dlink_nothreads.zip" ]; then
    echo ""
    echo "Notice: Godot export templates not yet detected."
    echo "You can install them directly inside Godot editor:"
    echo "  1. Launch: $GODOT_BIN --editor --path $PROJECT_DIR"
    echo "  2. Go to: Editor -> Manage Export Templates -> Download and Install"
    echo ""
    echo "Or to download them via terminal (~800MB):"
    echo "  mkdir -p /tmp/templates && curl -L -o /tmp/templates/templates.tpz https://github.com/godotengine/godot/releases/download/4.3-stable/Godot_v4.3-stable_export_templates.tpz"
    echo "  unzip -q /tmp/templates/templates.tpz -d /tmp/templates/"
    echo "  mkdir -p $TEMPLATES_DIR && cp -r /tmp/templates/templates/* $TEMPLATES_DIR/"
    echo "  rm -rf /tmp/templates"
    echo ""
fi

# Attempt export
echo "Importing latest assets before the Web export..."
"$GODOT_BIN" --headless --path "$PROJECT_DIR" --import
if "$GODOT_BIN" --headless --path "$PROJECT_DIR" --export-release "Web" "$BUILD_DIR/index.html"; then
    echo "Export succeeded! Web files located at: $BUILD_DIR"
    python3 "$PROJECT_DIR/tools/ai_dev/prepare_web_build.py" --portal "$PORTAL"
    # Both paths arrive as argv rather than being baked into the script text. They
    # used to be hardcoded a second and third time inside this heredoc, so fixing
    # the shell variable alone would still have zipped the old VM's build dir.
    python3 -c '
import sys, zipfile, os
build_dir, zip_path = sys.argv[1], sys.argv[2]
with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED) as zf:
    for root, dirs, files in os.walk(build_dir):
        for f in files:
            full_p = os.path.join(root, f)
            zf.write(full_p, os.path.relpath(full_p, build_dir))
' "$BUILD_DIR" "$PROJECT_DIR/build/$ZIP_NAME"
echo "Created upload package: $PROJECT_DIR/build/$ZIP_NAME"
echo "Ready to upload to $PORTAL!"
else
    echo "Export exited. Ensure export templates are installed."
    exit 1
fi
