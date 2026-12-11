# Z-Survivor: Outbreak — Cloudflare Worker Daily Leaderboard

Zero-cost global Top-50 Daily Outbreak leaderboard backed by Cloudflare Workers + KV.

## Deploy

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
