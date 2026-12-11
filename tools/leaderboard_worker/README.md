# Z-Survivor: Outbreak — Cloudflare Worker Daily Leaderboard

Zero-cost global Top-50 Daily Outbreak leaderboard backed by Cloudflare Workers + KV.

## Deploy (One-Command)

```bash
./tools/leaderboard_worker/deploy.sh
```

This logs into Cloudflare (if needed), creates `LEADERBOARD_KV`, patches `wrangler.toml`, deploys the Worker, saves `LEADERBOARD_URL` to `.env`, pushes the updated Web build to itch.io, and repacks `build/z_survivor_outbreak_{web,crazygames,poki}.zip`.

Or manually:

```bash
cd tools/leaderboard_worker
npx wrangler kv namespace create LEADERBOARD_KV
# Paste the returned namespace ID into wrangler.toml
npx wrangler deploy
```

## Wire into Web Builds

Pass `LEADERBOARD_URL` when packing Web builds (no Godot re-export required):

```bash
LEADERBOARD_URL="https://z-survivor-leaderboard.<your-subdomain>.workers.dev" python3 tools/ai_dev/prepare_web_build.py --portal itch
```

Or set `z_survivor/leaderboard_url` in `project.godot`. When unset or offline, the game falls back seamlessly to local Daily Outbreak rankings.
