#!/usr/bin/env python3
"""Automated 960x540 Playwright + Gemini visual & animation QA harness."""

from __future__ import annotations

import argparse
import functools
import http.server
import json
import shutil
import subprocess
import sys
import threading
import time
from pathlib import Path
from typing import Any, Dict, List

SCRIPT_DIR = Path(__file__).resolve().parent
REPO_ROOT = SCRIPT_DIR.parents[1]
OUT_DIR = SCRIPT_DIR / "out"
sys.path.insert(0, str(SCRIPT_DIR))

import tailscale_apis  # noqa: E402

QA_SYSTEM_PROMPT = (
    "You are a senior game QA director reviewing a 960x540 Godot 4 WebGL survival game. "
    "Return ONLY valid JSON matching the requested schema."
)

QA_USER_PROMPT = """Evaluate the attached 10-second gameplay video (.mp4) and screenshots (lobby, initial scavenge, post-combat).
Note: The 10-second test clip captures Lobby + Day 1 Scavenge + Combat (nightfall occurs later at 19:00, so do not fail solely for not reaching 19:00 in a 10s clip).
Grade strictly against this JSON rubric:
{
  "passed": boolean,
  "scores": {
    "hud_bounds_960x540": int (1-10),
    "weapon_scale_and_grip": int (1-10),
    "foot_shadow_and_walk_gait": int (1-10),
    "melee_arc_and_death_topple": int (1-10),
    "fog_of_war_integrity": int (1-10)
  },
  "critical_bugs": [string],
  "notes": [string]
}
Check specifically for:
1. HUD bounds & zero text/bar overlaps at 960x540.
2. Grounded weapon scale & hand-grip offset.
3. Foot-shadow alignment & natural walk/lunge animation (no floaty offset or up/down flip flicker).
4. Clean melee swing arc & directional zombie death topple.
5. Fog of War integrity (no leaked DROP markers or broken bars)."""


class _QuietHandler(http.server.SimpleHTTPRequestHandler):
    def log_message(self, format: str, *args: Any) -> None:
        pass


def _start_web_server(web_dir: Path) -> tuple[http.server.ThreadingHTTPServer, int]:
    handler = functools.partial(_QuietHandler, directory=str(web_dir))
    server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler)
    port = int(server.server_address[1])
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    return server, port


def _extract_json(raw: str) -> Dict[str, Any]:
    text = raw.strip()
    if "```" in text:
        for chunk in text.split("```"):
            chunk = chunk.strip()
            if chunk.startswith("json"):
                chunk = chunk[4:].strip()
            if chunk.startswith("{"):
                text = chunk
                break
    start = text.find("{")
    end = text.rfind("}")
    if start >= 0 and end > start:
        return json.loads(text[start : end + 1])
    raise ValueError(f"Model did not return JSON: {raw[:300]}")


def _write_reports(report: Dict[str, Any]) -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    (OUT_DIR / "qa_report.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
    scores = report.get("scores", {})
    lines = [
        "# Z-Survivor Visual QA Report",
        "",
        f"- **Status**: {'PASS' if report.get('passed') else 'FAIL'}",
        f"- **Model**: `{report.get('model', 'unknown')}`",
        "",
        "## Rubric Scores",
    ]
    for k, v in scores.items():
        lines.append(f"- `{k}`: **{v}/10**")
    lines.append("")
    lines.append("## Critical Bugs")
    bugs = report.get("critical_bugs") or []
    lines.extend([f"- {b}" for b in bugs] if bugs else ["- None"])
    lines.append("")
    lines.append("## Notes")
    notes = report.get("notes") or []
    lines.extend([f"- {n}" for n in notes] if notes else ["- None"])
    (OUT_DIR / "qa_report.md").write_text("\n".join(lines) + "\n", encoding="utf-8")


def main() -> int:
    parser = argparse.ArgumentParser(description="Run 960x540 Playwright + Gemini visual QA.")
    parser.add_argument("--skip-export", action="store_true", help="Reuse existing build/web export.")
    parser.add_argument("--skip-qa", action="store_true", help="Capture screenshots and check browser errors without contacting Gemini.")
    parser.add_argument("--deep", action="store_true", help="Use gemini-4-neon-medium instead of gemini-4-hydrogen.")
    parser.add_argument("--dry-run", action="store_true", help="Validate CLI args and environment without running.")
    args = parser.parse_args()

    model = "gemini-4-neon-medium" if args.deep else "gemini-4-hydrogen"
    if args.dry_run:
        print(
            json.dumps(
                {
                    "dry_run": True,
                    "skip_export": args.skip_export,
                    "skip_qa": args.skip_qa,
                    "model": model,
                    "export_script": str(REPO_ROOT / "export_web.sh"),
                    "out_dir": str(OUT_DIR),
                },
                indent=2,
            )
        )
        return 0

    try:
        from playwright.sync_api import sync_playwright
    except ImportError:
        print(
            "[qa_visual] Playwright is not installed. Run: pip install playwright && playwright install chromium",
            file=sys.stderr,
        )
        return 2

    if not args.skip_export:
        web_html = REPO_ROOT / "build" / "web" / "index.html"
        templates_dir = Path.home() / ".local" / "share" / "godot" / "export_templates" / "4.3.stable"
        has_tpl = (templates_dir / "web_nothreads_release.zip").is_file() or (templates_dir / "web_nothreads.zip").is_file()
        if has_tpl:
            subprocess.run(["bash", str(REPO_ROOT / "export_web.sh")], cwd=str(REPO_ROOT), check=True)
        elif web_html.is_file():
            pck_path = REPO_ROOT / "build" / "web" / "index.pck"
            subprocess.run(
                ["godot", "--headless", "--path", str(REPO_ROOT), "--export-pack", "Web", str(pck_path)],
                check=True,
            )
            import re
            html_txt = web_html.read_text(encoding="utf-8")
            html_txt = re.sub(r'"index\.pck":\d+', f'"index.pck":{pck_path.stat().st_size}', html_txt)
            web_html.write_text(html_txt, encoding="utf-8")
        else:
            subprocess.run(["bash", str(REPO_ROOT / "export_web.sh")], cwd=str(REPO_ROOT), check=True)

    web_dir = REPO_ROOT / "build" / "web"
    if not (web_dir / "index.html").is_file():
        print(f"[qa_visual] Missing WebGL export at {web_dir / 'index.html'}", file=sys.stderr)
        return 2

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    raw_video_dir = OUT_DIR / "video_raw"
    shutil.rmtree(raw_video_dir, ignore_errors=True)
    raw_video_dir.mkdir(parents=True, exist_ok=True)

    lobby_png = OUT_DIR / "lobby.png"
    day_png = OUT_DIR / "day_gameplay.png"
    night_png = OUT_DIR / "night_gameplay.png"

    server, port = _start_web_server(web_dir)
    webm_path: Path | None = None
    try:
        with sync_playwright() as p:
            browser = p.chromium.launch(
                headless=True,
                args=[
                    "--enable-webgl",
                    "--ignore-gpu-blocklist",
                    "--enable-unsafe-swiftshader",
                    "--use-gl=angle",
                    "--use-angle=swiftshader",
                ],
            )
            context_options: Dict[str, Any] = {"viewport": {"width": 960, "height": 540}}
            if not args.skip_qa:
                context_options["record_video_dir"] = str(raw_video_dir)
                context_options["record_video_size"] = {"width": 960, "height": 540}
            context = browser.new_context(**context_options)
            page = context.new_page()
            cdp = context.new_cdp_session(page)
            browser_errors: List[str] = []
            page.on(
                "console",
                lambda message: browser_errors.append(f"console.error: {message.text}")
                if message.type == "error"
                else None,
            )
            page.on("pageerror", lambda error: browser_errors.append(f"pageerror: {error}"))

            def snap(out_png: Path) -> None:
                import base64
                result = cdp.send("Page.captureScreenshot", {"format": "png"})
                out_png.write_bytes(base64.b64decode(result["data"]))

            page.goto(f"http://127.0.0.1:{port}/index.html", wait_until="domcontentloaded")
            page.wait_for_selector("canvas", timeout=30000)
            page.wait_for_timeout(4500)
            snap(lobby_png)

            # Click PLAY NOW CTA at bottom-left/center of lobby
            page.mouse.click(340, 504)
            page.wait_for_timeout(2000)
            snap(day_png)

            if args.skip_qa:
                page.goto(f"http://127.0.0.1:{port}/index.html?qa_night=1", wait_until="domcontentloaded")
                page.wait_for_selector("canvas", timeout=30000)
                page.wait_for_timeout(2500)
                page.mouse.click(340, 504)
                page.mouse.move(750, 270)
                page.wait_for_timeout(2000)
            else:
                # Exercise directional movement, melee, firearm, reload, throwable, and dash.
                for key in ("KeyW", "KeyD", "KeyS", "KeyA"):
                    page.keyboard.down(key)
                    page.wait_for_timeout(550)
                    page.keyboard.up(key)
                for aim_y in (110, 430, 110, 430):
                    page.mouse.move(480, aim_y)
                    page.wait_for_timeout(220)
                page.mouse.move(620, 270)
                for aim_pt in ((620, 270), (480, 390), (340, 270)):
                    page.mouse.move(aim_pt[0], aim_pt[1])
                    page.mouse.click(aim_pt[0], aim_pt[1])
                    page.wait_for_timeout(480)
                page.keyboard.press("Digit2")
                page.wait_for_timeout(200)
                for aim_pt in ((640, 270), (640, 270), (480, 400), (320, 270)):
                    page.mouse.move(aim_pt[0], aim_pt[1])
                    page.mouse.click(aim_pt[0], aim_pt[1])
                    page.wait_for_timeout(720)
                page.keyboard.press("KeyR")
                page.wait_for_timeout(300)
                page.keyboard.press("KeyE")
                page.wait_for_timeout(300)
                page.keyboard.press("Space")
                page.wait_for_timeout(10000)
            snap(night_png)

            video = page.video
            context.close()
            browser.close()
            if video:
                webm_path = Path(video.path())
    finally:
        server.shutdown()

    if browser_errors:
        print("[qa_visual] Browser errors detected:", file=sys.stderr)
        for error in browser_errors:
            print(f"  {error}", file=sys.stderr)
        return 1

    if args.skip_qa:
        print(f"[qa_visual] Browser check passed; screenshots saved in {OUT_DIR}")
        return 0

    try:
        health = tailscale_apis.check_health(timeout=5.0)
    except Exception as exc:
        print(f"[qa_visual] Tailscale AI host unavailable: {exc}", file=sys.stderr)
        return 2
    if not health.get("services", {}).get("free_gemini", {}).get("ok"):
        print(f"[qa_visual] Free-Gemini-API (:8001) unreachable: {health}", file=sys.stderr)
        return 2

    mp4_path = OUT_DIR / "qa_gameplay.mp4"
    media_files: List[Path] = [lobby_png, day_png, night_png]
    if webm_path and webm_path.is_file():
        if shutil.which("ffmpeg"):
            subprocess.run(
                [
                    "ffmpeg",
                    "-y",
                    "-i",
                    str(webm_path),
                    "-c:v",
                    "libx264",
                    "-pix_fmt",
                    "yuv420p",
                    "-movflags",
                    "+faststart",
                    str(mp4_path),
                ],
                check=True,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
            media_files.insert(0, mp4_path)
        else:
            print("[qa_visual] ffmpeg not found; sending screenshots only.", file=sys.stderr)

    raw_reply = tailscale_apis.gemini_chat(
        QA_USER_PROMPT,
        media_path=media_files,
        system=QA_SYSTEM_PROMPT,
        model=model,
        reasoning_effort="medium" if args.deep else None,
    )
    report = _extract_json(raw_reply)
    report["model"] = model
    _write_reports(report)
    print(json.dumps(report, indent=2))
    has_critical = bool(report.get("critical_bugs")) or not bool(report.get("passed"))
    return 1 if has_critical else 0


if __name__ == "__main__":
    raise SystemExit(main())
