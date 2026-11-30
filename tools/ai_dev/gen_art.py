#!/usr/bin/env python3
"""Generate high-value full-frame key art (lobby_bg.webp) and dialogue portraits via Flow-Agent + Gemini."""

from __future__ import annotations

import argparse
import json
import shutil
import sys
from pathlib import Path
from typing import Any, Dict, Tuple

from PIL import Image

SCRIPT_DIR = Path(__file__).resolve().parent
REPO_ROOT = SCRIPT_DIR.parents[1]
TEX_DIR = REPO_ROOT / "assets" / "textures"
OUT_DIR = SCRIPT_DIR / "out" / "art_raw"
sys.path.insert(0, str(SCRIPT_DIR))

import tailscale_apis  # noqa: E402

LOBBY_PROMPT = (
    "Gritty dark post-apocalyptic quarantine street at dusk, abandoned rusted cars, "
    "chain-link perimeter fence, warm amber safehouse window glow in fog, moody rain reflections, "
    "atmospheric survival game key art, no text, no watermark"
)

PORTRAIT_SPECS: Dict[str, str] = {
    "portrait_ash.webp": (
        "Gritty post-apocalyptic survivor portrait of Ash, weathered scout in hooded tactical poncho "
        "and respirator scarf, warm amber bunker rim light, dark moody background, painterly realism, "
        "centered head and shoulders, no text, no watermark"
    ),
    "portrait_vance.webp": (
        "Gritty post-apocalyptic portrait of Dr. Vance, exhausted field medic in blood-smudged lab coat "
        "over tactical vest, cracked glasses, cold fluorescent and amber emergency lighting, dark moody background, "
        "centered head and shoulders, no text, no watermark"
    ),
    "portrait_kuro.webp": (
        "Gritty post-apocalyptic portrait of Kuro, hardened engineer in dark welding goggles pushed up on forehead, "
        "grease-streaked jacket, warm sparks and amber safehouse glow, dark moody background, "
        "centered head and shoulders, no text, no watermark"
    ),
}


def _save_webp(raw_img: Path, dest_webp: Path, size: Tuple[int, int], max_bytes: int) -> None:
    if dest_webp.is_file():
        OUT_DIR.mkdir(parents=True, exist_ok=True)
        shutil.copy2(dest_webp, OUT_DIR / f"{dest_webp.name}.bak")
    im = Image.open(raw_img).convert("RGB").resize(size, Image.Resampling.LANCZOS)
    for q in (82, 76, 70, 64, 56):
        im.save(dest_webp, "WEBP", quality=q, method=6)
        if dest_webp.stat().st_size <= max_bytes:
            break


def _score_portrait_with_gemini(img_path: Path, character_name: str) -> Tuple[bool, Dict[str, Any]]:
    prompt = (
        f"Inspect this square dialogue portrait for survivor '{character_name}'. "
        'Return ONLY JSON: {"passed": boolean, "score": int (1-10), "issues": [string]}. '
        "Check: (1) single centered head-and-shoulders character portrait, (2) gritty post-apocalyptic tone, "
        "(3) no text, watermarks, or split multi-panel grids. Pass if score >= 7."
    )
    raw = tailscale_apis.gemini_chat(prompt, media_path=img_path, model="gemini-4-hydrogen")
    start, end = raw.find("{"), raw.rfind("}")
    if start >= 0 and end > start:
        data = json.loads(raw[start : end + 1])
        return bool(data.get("passed")) and int(data.get("score", 0)) >= 7, data
    return False, {"passed": False, "score": 0, "issues": [raw[:160]]}


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Generate full-frame lobby art and survivor portraits via Flow-Agent (:8080). "
        "Pixel sprite sheets are deterministically synthesized by build_walk_sheets.py."
    )
    parser.add_argument("--target", choices=["lobby", "portraits", "all"], default="all")
    parser.add_argument("--dry-run", action="store_true", help="Print planned targets without calling Tailscale.")
    args = parser.parse_args()

    if args.dry_run:
        print(
            json.dumps(
                {
                    "dry_run": True,
                    "target": args.target,
                    "lobby_dest": str(TEX_DIR / "lobby_bg.webp"),
                    "portraits": list(PORTRAIT_SPECS.keys()),
                },
                indent=2,
            )
        )
        return 0

    try:
        health = tailscale_apis.check_health(timeout=5.0)
    except Exception as exc:
        print(f"[gen_art] Tailscale AI host unavailable: {exc}", file=sys.stderr)
        return 2
    if not health.get("services", {}).get("flow_agent", {}).get("ok"):
        print(f"[gen_art] Flow-Agent (:8080) unreachable: {health}", file=sys.stderr)
        return 2

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    if args.target in ("lobby", "all"):
        raw_lobby = tailscale_apis.generate_image(LOBBY_PROMPT, OUT_DIR / "lobby_raw.png", aspect="landscape", model="NARWHAL")
        dest_webp = TEX_DIR / "lobby_bg.webp"
        _save_webp(raw_lobby, dest_webp, size=(960, 540), max_bytes=120 * 1024)
        print(f"[gen_art] Wrote {dest_webp} ({dest_webp.stat().st_size // 1024} KB)")

    if args.target in ("portraits", "all"):
        for filename, prompt in PORTRAIT_SPECS.items():
            accepted = False
            char_label = filename.replace("portrait_", "").replace(".webp", "").title()
            for attempt in range(1, 4):
                raw_portrait = tailscale_apis.generate_image(
                    prompt, OUT_DIR / f"{filename}.attempt{attempt}.png", aspect="square", model="NARWHAL"
                )
                cand_webp = OUT_DIR / f"{filename}.cand{attempt}.webp"
                _save_webp(raw_portrait, cand_webp, size=(256, 256), max_bytes=40 * 1024)
                ok, grade = _score_portrait_with_gemini(cand_webp, char_label)
                print(f"[gen_art] {filename} attempt {attempt}: {grade}")
                if ok:
                    shutil.copy2(cand_webp, TEX_DIR / filename)
                    accepted = True
                    break
            if not accepted:
                print(f"[gen_art] Failed quality gate after 3 attempts for {filename}", file=sys.stderr)
                return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
