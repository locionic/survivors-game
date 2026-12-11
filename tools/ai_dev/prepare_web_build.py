#!/usr/bin/env python3
"""Synchronize the Godot Web pack metadata and install a per-build cache key."""

from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
WEB_DIR = ROOT / "build" / "web"
HTML_PATH = WEB_DIR / "index.html"
PCK_PATH = WEB_DIR / "index.pck"
PORTAL_SDK_MARKERS = ("<!-- PORTAL_SDK_START -->", "<!-- PORTAL_SDK_END -->")


def _inject_portal_sdk(html: str, portal: str) -> str:
    sdk_blocks = {
        "itch": "",
        "crazygames": """<script src="https://sdk.crazygames.com/crazygames-sdk-v3.js"></script>
<script>
(function () {
  try {
    if (!window.CrazyGames || !window.CrazyGames.SDK) return;
    window.__cgInitPromise = Promise.resolve(window.CrazyGames.SDK.init())
      .then(function () {
        return Promise.resolve(window.CrazyGames.SDK.game.loadingStart());
      })
      .catch(function () {});
  } catch (e) {}
})();
</script>""",
        "poki": """<script src="https://game-cdn.poki.com/scripts/v2/poki-sdk.js"></script>
<script>
(function () {
  try {
    if (!window.PokiSDK) return;
    Promise.resolve(window.PokiSDK.init()).catch(function () {});
  } catch (e) {}
})();
</script>""",
    }
    if portal not in sdk_blocks:
        raise ValueError(f"Unsupported portal: {portal}")

    html = re.sub(
        r"\s*" + re.escape(PORTAL_SDK_MARKERS[0]) + r".*?" + re.escape(PORTAL_SDK_MARKERS[1]) + r"\s*",
        "",
        html,
        flags=re.DOTALL,
    )
    block = f"{PORTAL_SDK_MARKERS[0]}\n{sdk_blocks[portal]}\n{PORTAL_SDK_MARKERS[1]}"
    head_match = re.search(r"<head\b[^>]*>", html, flags=re.IGNORECASE)
    if not head_match:
        raise SystemExit("Could not locate <head> in build/web/index.html")
    return html[: head_match.end()] + "\n" + block + "\n" + html[head_match.end() :]


def _short_sha() -> str:
    try:
        return subprocess.check_output(
            ["git", "rev-parse", "--short", "HEAD"], cwd=ROOT, text=True, stderr=subprocess.DEVNULL
        ).strip()
    except (OSError, subprocess.CalledProcessError):
        return "local"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--portal", choices=("itch", "crazygames", "poki"), default="itch")
    args = parser.parse_args()

    if not HTML_PATH.is_file() or not PCK_PATH.is_file():
        raise SystemExit(f"Missing Web export input: {HTML_PATH} or {PCK_PATH}")

    short_sha = _short_sha()
    now = datetime.now(timezone.utc)
    built_at = now.strftime("%Y-%m-%d %H:%MZ")
    cache_key = f"{short_sha}-{now.strftime('%Y%m%d%H%M%S')}"
    stamp = f"{short_sha} · {built_at}"
    html = HTML_PATH.read_text(encoding="utf-8")
    config_pattern = re.compile(r"const GODOT_CONFIG\s*=\s*")
    match = config_pattern.search(html)
    if not match:
        raise SystemExit("Could not locate GODOT_CONFIG in build/web/index.html")
    config_start = match.end()
    config, config_end = json.JSONDecoder().raw_decode(html, config_start)
    pck_size = PCK_PATH.stat().st_size
    # Keep mainPack as plain "index.pck" so Emscripten's virtual FS path matches
    # Godot's --main-pack lookup on itch.zone; window.fetch appends ?build=... for HTTP cache-busting.
    config["mainPack"] = "index.pck"
    file_sizes = config.setdefault("fileSizes", {})
    file_sizes["index.pck"] = pck_size
    wasm_path = WEB_DIR / "index.wasm"
    if wasm_path.is_file():
        file_sizes["index.wasm"] = wasm_path.stat().st_size
    config_text = json.dumps(config, separators=(",", ":"))
    html = html[:config_start] + config_text + html[config_end:]

    html = re.sub(
        r"<!-- SURVIVOR_BUILD_BOOTSTRAP_START -->.*?<!-- SURVIVOR_BUILD_BOOTSTRAP_END -->\s*",
        "",
        html,
        flags=re.DOTALL,
    )
    script_pattern = re.compile(r'<script src="index\.js(?:\?[^"]*)?"></script>')
    script_match = script_pattern.search(html)
    if not script_match:
        raise SystemExit("Could not locate index.js script tag in build/web/index.html")
    html = html[: script_match.start()] + f'<script src="index.js?v={cache_key}"></script>' + html[script_match.end() :]

    stamp_json = json.dumps(stamp)
    cache_key_json = json.dumps(cache_key)
    lb_url_json = json.dumps(os.environ.get("LEADERBOARD_URL", "").strip())
    cache_bootstrap = f"""<!-- SURVIVOR_BUILD_BOOTSTRAP_START -->
<script>
window.SURVIVOR_BUILD_STAMP = {stamp_json};
(function () {{
  const buildKey = {cache_key_json};
  const originalFetch = window.fetch.bind(window);
  window.Z_SURVIVOR_PORTAL_READY = true;
  window.Z_SURVIVOR_LEADERBOARD_URL = window.Z_SURVIVOR_LEADERBOARD_URL || {lb_url_json};
  window.__zSurvivorBlurRequested = false;
  document.addEventListener("visibilitychange", function () {{
    if (document.hidden) window.__zSurvivorBlurRequested = true;
  }});
  window.addEventListener("blur", function () {{
    window.__zSurvivorBlurRequested = true;
  }});
  try {{
    window.localStorage.setItem("z_survivor_portal_check", "ok");
  }} catch (e) {{
    // Sandbox portals may disable storage; Godot user:// remains the desktop fallback.
  }}
  window.fetch = function (input, init) {{
    try {{
      const requestUrl = input instanceof Request ? input.url : String(input);
      const url = new URL(requestUrl, window.location.href);
      if (url.origin === window.location.origin && /\\.(pck|wasm)$/.test(url.pathname)) {{
        url.searchParams.set("build", buildKey);
        const request = input instanceof Request ? new Request(url.href, input) : url.href;
        return originalFetch(request, Object.assign({{}}, init || {{}}, {{ cache: "no-store" }}));
      }}
      return originalFetch(input, init);
    }} catch (e) {{
      return originalFetch(input, init);
    }}
  }};
}})();
</script>
<!-- SURVIVOR_BUILD_BOOTSTRAP_END -->"""
    html = html.replace(
        f'<script src="index.js?v={cache_key}"></script>',
        f'<script src="index.js?v={cache_key}"></script>\n{cache_bootstrap}',
        1,
    )
    html = _inject_portal_sdk(html, args.portal)
    HTML_PATH.write_text(html, encoding="utf-8")
    print(f"Web build stamp: {stamp}")
    print(f"Synced build/web/index.html fileSizes.index.pck = {PCK_PATH.stat().st_size}")
    print(f"Portal SDK configuration: {args.portal}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
