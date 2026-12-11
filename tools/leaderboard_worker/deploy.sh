#!/usr/bin/env bash
set -euo pipefail

# One-command deploy for Z-Survivor Cloudflare Worker + KV Daily Leaderboard,
# then re-stamp & push itch.io + portal zips with LEADERBOARD_URL wired in.
export PATH="$HOME/.nvm/versions/node/$(ls -1 "$HOME/.nvm/versions/node" 2>/dev/null | tail -1)/bin:$PATH"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
WORKER_DIR="$REPO_ROOT/tools/leaderboard_worker"
ENV_FILE="$REPO_ROOT/.env"

if [ -f "$ENV_FILE" ]; then
  set -a
  # shellcheck disable=SC1090
  . "$ENV_FILE"
  set +a
fi

cd "$WORKER_DIR"

if [ ! -x "./node_modules/.bin/wrangler" ]; then
  npm install --no-audit --no-fund
fi

if ! ./node_modules/.bin/wrangler whoami >/dev/null 2>&1; then
  echo "Not authenticated with Cloudflare. Launching wrangler login..."
  ./node_modules/.bin/wrangler login
fi

if grep -q "REPLACE_WITH_KV_NAMESPACE_ID" "$WORKER_DIR/wrangler.toml"; then
  echo "Creating Cloudflare KV namespace LEADERBOARD_KV..."
  KV_OUT="$(./node_modules/.bin/wrangler kv namespace create LEADERBOARD_KV 2>&1)"
  echo "$KV_OUT"
  KV_ID="$(printf '%s\n' "$KV_OUT" | sed -n 's/.*id = "\([^"]*\)".*/\1/p' | head -n 1)"
  if [ -z "$KV_ID" ]; then
    echo "Failed to parse KV namespace id from wrangler output."
    exit 1
  fi
  python3 -c "
from pathlib import Path
p = Path('$WORKER_DIR/wrangler.toml')
p.write_text(p.read_text().replace('REPLACE_WITH_KV_NAMESPACE_ID', '$KV_ID'))
"
  echo "Updated wrangler.toml with KV id: $KV_ID"
fi

echo "Deploying Cloudflare Worker..."
DEPLOY_OUT="$(./node_modules/.bin/wrangler deploy 2>&1)"
echo "$DEPLOY_OUT"
WORKER_URL="$(printf '%s\n' "$DEPLOY_OUT" | grep -Eo 'https://[a-zA-Z0-9._-]+\.workers\.dev' | head -n 1)"

if [ -z "$WORKER_URL" ]; then
  echo "Could not detect deployed workers.dev URL from wrangler output."
  exit 1
fi

echo "Verifying live worker health: $WORKER_URL/api/health"
curl -fsSL "$WORKER_URL/api/health" && echo ""

python3 -c "
from pathlib import Path
env_path = Path('$ENV_FILE')
lines = env_path.read_text().splitlines() if env_path.is_file() else []
lines = [ln for ln in lines if not ln.startswith('LEADERBOARD_URL=')]
lines.append('LEADERBOARD_URL=$WORKER_URL')
env_path.write_text('\n'.join(lines) + '\n')
"
echo "Saved LEADERBOARD_URL=$WORKER_URL to .env"

cd "$REPO_ROOT"
export LEADERBOARD_URL="$WORKER_URL"
python3 tools/ai_dev/prepare_web_build.py --portal itch
BUTLER_BIN="${BUTLER_BIN:-$(command -v butler || echo "$HOME/.local/bin/butler")}"
if [ -n "${BUTLER_API_KEY:-}" ] && { command -v "$BUTLER_BIN" >/dev/null 2>&1 || [ -x "$BUTLER_BIN" ]; }; then
  GIT_REV="$(git rev-parse --short HEAD 2>/dev/null || echo 'live')"
  "$BUTLER_BIN" push --userversion "z-survivor-outbreak-${GIT_REV}" "$REPO_ROOT/build/web" "${ITCH_TARGET:-locionic/survivorquest:html5}"
fi

python3 -c '
import subprocess, zipfile, os
for portal, zname in [("crazygames", "z_survivor_outbreak_crazygames.zip"), ("poki", "z_survivor_outbreak_poki.zip"), ("itch", "z_survivor_outbreak_web.zip")]:
    subprocess.run(["python3", "tools/ai_dev/prepare_web_build.py", "--portal", portal], check=True)
    out = "build/" + zname
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as zf:
        for root, _, files in os.walk("build/web"):
            for f in files:
                p = os.path.join(root, f)
                zf.write(p, os.path.relpath(p, "build/web"))
    print(f"Packed {out}: {os.path.getsize(out)/1048576:.2f} MiB")
'

echo "DONE! Global Top-50 Leaderboard is live at $WORKER_URL"
