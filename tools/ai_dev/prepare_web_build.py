#!/usr/bin/env python3
"""Synchronize the Godot Web pack metadata and install a per-build cache key."""

from __future__ import annotations

import json
import re
import subprocess
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
WEB_DIR = ROOT / "build" / "web"
HTML_PATH = WEB_DIR / "index.html"
PCK_PATH = WEB_DIR / "index.pck"


def _short_sha() -> str:
    try:
        return subprocess.check_output(
            ["git", "rev-parse", "--short", "HEAD"], cwd=ROOT, text=True, stderr=subprocess.DEVNULL
        ).strip()
    except (OSError, subprocess.CalledProcessError):
        return "local"


def main() -> int:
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
    pck_versioned = f"index.pck?v={short_sha}"
    config["mainPack"] = pck_versioned
    file_sizes = config.setdefault("fileSizes", {})
    file_sizes["index.pck"] = pck_size
    file_sizes[pck_versioned] = pck_size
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
    cache_bootstrap = f"""<!-- SURVIVOR_BUILD_BOOTSTRAP_START -->
<script>
window.SURVIVOR_BUILD_STAMP = {stamp_json};
(function () {{
  const buildKey = {cache_key_json};
  const originalFetch = window.fetch.bind(window);
  window.Z_SURVIVOR_PORTAL_READY = true;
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
    HTML_PATH.write_text(html, encoding="utf-8")
    print(f"Web build stamp: {stamp}")
    print(f"Synced build/web/index.html fileSizes.index.pck = {PCK_PATH.stat().st_size}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
