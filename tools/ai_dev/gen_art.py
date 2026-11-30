#!/usr/bin/env python3
"""Generate key art (lobby_bg.webp) and quality-gated 4-frame sprite sheets via Flow-Agent + Gemini."""

from __future__ import annotations

import argparse
import json
import shutil
import sys
from pathlib import Path
from typing import Any, Dict, List, Tuple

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

SHEET_SPECS: Dict[str, str] = {
    "hero_survivor_sheet.png": (
        "2D top-down pixel art sprite sheet of 4 horizontal animation frames of a zombie apocalypse survivor "
        "walking right, consistent proportions, dark tactical jacket, crisp dark outline, "
        "isolated on a flat solid #00FF00 bright green background, no shadows, no text, evenly spaced 4 frames"
    ),
    "zombie_walker_sheet.png": (
        "2D top-down pixel art sprite sheet of 4 horizontal animation frames of a shambling zombie walker "
        "walking right, consistent proportions, torn clothes, crisp dark outline, "
        "isolated on a flat solid #00FF00 bright green background, no shadows, no text, evenly spaced 4 frames"
    ),
}


def _save_lobby_webp(raw_img: Path, dest_webp: Path, max_bytes: int = 120 * 1024) -> None:
    if dest_webp.is_file():
        OUT_DIR.mkdir(parents=True, exist_ok=True)
        shutil.copy2(dest_webp, OUT_DIR / f"{dest_webp.name}.bak")
    im = Image.open(raw_img).convert("RGB").resize((960, 540), Image.Resampling.LANCZOS)
    for q in (82, 76, 70, 64):
        im.save(dest_webp, "WEBP", quality=q, method=6)
        if dest_webp.stat().st_size <= max_bytes:
            break


def _remove_chroma_and_halos(im: Image.Image) -> Image.Image:
    rgba = im.convert("RGBA")
    px = rgba.load()
    w, h = rgba.size
    # Sample corners to detect dominant background chroma
    corners = [px[0, 0], px[w - 1, 0], px[0, h - 1], px[w - 1, h - 1]]
    bg_r = sum(c[0] for c in corners) // 4
    bg_g = sum(c[1] for c in corners) // 4
    bg_b = sum(c[2] for c in corners) // 4

    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            dist = abs(r - bg_r) + abs(g - bg_g) + abs(b - bg_b)
            is_green_screen = g > 140 and g > r + 45 and g > b + 45
            is_magenta_screen = r > 150 and b > 150 and g < 110
            if dist < 95 or is_green_screen or is_magenta_screen:
                px[x, y] = (0, 0, 0, 0)
            elif g > r + 25 and g > b + 25:
                # Suppress green spill on edge pixels
                px[x, y] = (r, max(r, b), b, a)
            elif r > g + 35 and b > g + 35:
                # Suppress magenta spill on edge pixels
                px[x, y] = (g, g, g, a)
    return rgba


def _align_4_frame_sheet(clean_im: Image.Image, cell_w: int = 64, cell_h: int = 64) -> Image.Image:
    w, h = clean_im.size
    slice_w = max(1, w // 4)
    sheet = Image.new("RGBA", (cell_w * 4, cell_h), (0, 0, 0, 0))
    for i in range(4):
        cell = clean_im.crop((i * slice_w, 0, (i + 1) * slice_w if i < 3 else w, h))
        bbox = cell.getbbox()
        if not bbox:
            continue
        cropped = cell.crop(bbox)
        cw, ch = cropped.size
        scale = min((cell_w - 8) / max(1, cw), (cell_h - 6) / max(1, ch))
        nw = max(1, int(round(cw * scale)))
        nh = max(1, int(round(ch * scale)))
        resized = cropped.resize((nw, nh), Image.Resampling.NEAREST)
        dest_x = i * cell_w + (cell_w - nw) // 2
        dest_y = cell_h - nh  # Feet grounded at exact bottom pixel row
        sheet.paste(resized, (dest_x, dest_y), resized)
    return sheet


ACTION_SHEET_SPECS: Dict[str, Dict[str, Any]] = {
    "hero_survivor_loot_sheet.png": {
        "ref": TEX_DIR / "hero_survivor.png",
        "poses": [
            "same survivor character crouching down reaching toward ground crate, side-view pixel art, flat #00FF00 green background, no shadow",
            "same survivor character kneeling rummaging through supplies with both hands, side-view pixel art, flat #00FF00 green background, no shadow",
            "same survivor character lifting salvaged item up to chest, side-view pixel art, flat #00FF00 green background, no shadow",
            "same survivor character standing ready holding salvaged item, side-view pixel art, flat #00FF00 green background, no shadow",
        ],
    },
    "hero_survivor_melee_sheet.png": {
        "ref": TEX_DIR / "hero_survivor.png",
        "poses": [
            "same survivor character pulling tactical baton back behind shoulder for windup, pixel art, flat #00FF00 green background, no shadow",
            "same survivor character mid-swing lunging forward with tactical baton, pixel art, flat #00FF00 green background, no shadow",
            "same survivor character follow-through extended melee strike, pixel art, flat #00FF00 green background, no shadow",
            "same survivor character returning to guard stance, pixel art, flat #00FF00 green background, no shadow",
        ],
    },
    "zombie_walker_hit_sheet.png": {
        "ref": TEX_DIR / "zombie_walker.png",
        "poses": [
            "same zombie walker recoiling backward from impact, head snapped back, pixel art, flat #00FF00 green background, no shadow",
            "same zombie walker staggering sideways off-balance, pixel art, flat #00FF00 green background, no shadow",
            "same zombie walker hunched forward clutching torso, pixel art, flat #00FF00 green background, no shadow",
            "same zombie walker lunging forward with arms outstretched, pixel art, flat #00FF00 green background, no shadow",
        ],
    },
}


def _pack_4_poses(pose_paths: List[Path], cell_w: int = 64, cell_h: int = 64) -> Image.Image:
    sheet = Image.new("RGBA", (cell_w * 4, cell_h), (0, 0, 0, 0))
    for i, p in enumerate(pose_paths[:4]):
        clean = _remove_chroma_and_halos(Image.open(p))
        bbox = clean.getbbox()
        if not bbox:
            continue
        cropped = clean.crop(bbox)
        cw, ch = cropped.size
        scale = min((cell_w - 8) / max(1, cw), (cell_h - 6) / max(1, ch))
        nw = max(1, int(round(cw * scale)))
        nh = max(1, int(round(ch * scale)))
        resized = cropped.resize((nw, nh), Image.Resampling.NEAREST)
        dest_x = i * cell_w + (cell_w - nw) // 2
        dest_y = cell_h - nh
        sheet.paste(resized, (dest_x, dest_y), resized)
    return sheet


def _score_sheet_with_gemini(sheet_path: Path) -> Tuple[bool, Dict[str, Any]]:
    prompt = (
        "Inspect this 256x64 4-frame horizontal pixel-art walk sprite sheet. "
        'Return ONLY JSON: {"passed": boolean, "score": int (1-10), "issues": [string]}. '
        "Check: (1) 4 distinct consistent frames, (2) clean silhouette with no green/magenta halo, "
        "(3) feet grounded evenly at the bottom of each cell. Pass if score >= 7."
    )
    raw = tailscale_apis.gemini_chat(prompt, media_path=sheet_path, model="gemini-4-hydrogen")
    start, end = raw.find("{"), raw.rfind("}")
    if start >= 0 and end > start:
        data = json.loads(raw[start : end + 1])
        return bool(data.get("passed")) and int(data.get("score", 0)) >= 7, data
    return False, {"passed": False, "score": 0, "issues": [raw[:160]]}


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate lobby art and sprite sheets via Flow-Agent.")
    parser.add_argument("--target", choices=["lobby", "sheets", "action_sheets", "all"], default="all")
    parser.add_argument("--dry-run", action="store_true", help="Print planned targets without calling Tailscale.")
    args = parser.parse_args()

    if args.dry_run:
        print(
            json.dumps(
                {
                    "dry_run": True,
                    "target": args.target,
                    "lobby_dest": str(TEX_DIR / "lobby_bg.webp"),
                    "sheets": list(SHEET_SPECS.keys()),
                    "action_sheets": list(ACTION_SHEET_SPECS.keys()),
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
        _save_lobby_webp(raw_lobby, dest_webp)
        print(f"[gen_art] Wrote {dest_webp} ({dest_webp.stat().st_size // 1024} KB)")

    if args.target in ("sheets", "all"):
        for filename, prompt in SHEET_SPECS.items():
            accepted = False
            for attempt in range(1, 4):
                raw_sheet = tailscale_apis.generate_image(
                    prompt, OUT_DIR / f"{filename}.attempt{attempt}.png", aspect="landscape", model="NARWHAL"
                )
                clean = _remove_chroma_and_halos(Image.open(raw_sheet))
                aligned = _align_4_frame_sheet(clean)
                cand_path = OUT_DIR / f"{filename}.cand{attempt}.png"
                aligned.save(cand_path, "PNG")
                ok, grade = _score_sheet_with_gemini(cand_path)
                print(f"[gen_art] {filename} attempt {attempt}: {grade}")
                if ok:
                    shutil.copy2(cand_path, TEX_DIR / filename)
                    accepted = True
                    break
            if not accepted:
                print(f"[gen_art] Failed quality gate after 3 attempts for {filename}", file=sys.stderr)
                return 1

    if args.target == "action_sheets":
        for filename, spec in ACTION_SHEET_SPECS.items():
            ref_path: Path = spec["ref"]
            pose_paths: List[Path] = []
            for idx, pose_prompt in enumerate(spec["poses"]):
                raw_pose = tailscale_apis.generate_image(
                    pose_prompt,
                    OUT_DIR / f"{filename}.pose{idx}.png",
                    aspect="square",
                    model="NARWHAL",
                    ref_path=ref_path,
                )
                pose_paths.append(raw_pose)
            sheet = _pack_4_poses(pose_paths)
            cand_path = OUT_DIR / f"{filename}.cand.png"
            sheet.save(cand_path, "PNG")
            ok, grade = _score_sheet_with_gemini(cand_path)
            print(f"[gen_art] {filename} I2I: {grade}")
            if ok:
                shutil.copy2(cand_path, TEX_DIR / filename)
            else:
                print(f"[gen_art] Rejected {filename} by quality gate; kept in {cand_path}", file=sys.stderr)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
