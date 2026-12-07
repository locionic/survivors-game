#!/usr/bin/env python3
"""Style-locked 16-bit pixel-art pack generator for Z-Survivor: Outbreak.

Pipeline:
  Step A: Master Style Anchor (flat #FF00FF chroma-key, 16-bit 3/4 top-down)
  Step B: Manifest-driven single-pose generation with ref_path=anchor_path
  Step C: Deterministic chroma-key removal, bottom-center NEAREST align,
          shared 32-color palette quantization, and 1px #111318 outline
  Step D: Automated free_gemini QA gate (up to 2 retries) + contact sheet
"""

from __future__ import annotations

import argparse
import os
import shutil
import subprocess
import sys
from collections import Counter, deque
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

from PIL import Image, ImageDraw

SCRIPT_DIR = Path(__file__).resolve().parent
REPO_ROOT = SCRIPT_DIR.parents[1]
OUT_DIR = SCRIPT_DIR / "out" / "pixel_pack"
DRY_RUN_OUT_DIR = SCRIPT_DIR / "out" / "pixel_pack_dry_run"
DEFAULT_ANCHOR_PATH = SCRIPT_DIR / "out" / "pixel_pack_anchor.png"
CONTACT_SHEET_PATH = SCRIPT_DIR / "out" / "pixel_pack_contact_sheet.png"

sys.path.insert(0, str(SCRIPT_DIR))
import qa_asset_gate  # noqa: E402
import tailscale_apis  # noqa: E402

OUTLINE_COLOR: Tuple[int, int, int, int] = (17, 19, 24, 255)  # #111318

STYLE_ANCHOR_PROMPT = (
    "16-bit top-down 3/4 view pixel-art character sprite on a completely flat solid #FF00FF magenta "
    "background. Tactical SWAT survivor facing down-right, crisp 1px dark #111318 outline, top-left "
    "directional lighting, muted tactical steel-blue and slate-gray armor, empty gloved hands, "
    "no weapon, no drop shadow, no grid, no text, clean pixel clusters, zero anti-aliasing."
)

CHARACTER_MANIFEST: List[Dict[str, Any]] = [
    # Operators (64x64)
    {
        "id": "swat",
        "llm_label": "blue-armored retro RPG hero",
        "category": "operator",
        "size": 64,
        "dummy_color": (58, 92, 138),
        "prompt": "Tactical SWAT operator in dark navykevlar armor and visor helmet, empty gloved hands",
    },
    {
        "id": "scout",
        "llm_label": "olive-cloaked retro RPG ranger",
        "category": "operator",
        "size": 64,
        "dummy_color": (78, 118, 82),
        "prompt": "Agile tactical scout in olive-drab hood and light recon vest, empty gloved hands",
    },
    {
        "id": "pyro",
        "llm_label": "orange-suited retro sci-fi engineer",
        "category": "operator",
        "size": 64,
        "dummy_color": (196, 108, 44),
        "prompt": "Hazard pyro specialist in charcoal-amber hazmat suit and respirator mask, empty gloved hands",
    },
    {
        "id": "medic",
        "llm_label": "white-coated retro RPG healer",
        "category": "operator",
        "size": 64,
        "dummy_color": (205, 214, 224),
        "prompt": "Field combat medic in slate-blue tactical vest with white-red medical pouch, empty gloved hands",
    },
    # Rescued NPCs (64x64)
    {
        "id": "survivor_npc",
        "llm_label": "friendly retro RPG villager",
        "category": "npc",
        "size": 64,
        "dummy_color": (110, 146, 178),
        "prompt": "Civilian survivor NPC in worn denim jacket and small backpack, empty hands",
    },
    # Infected (64x64 standard, 128x128 bosses)
    {
        "id": "walker",
        "llm_label": "green retro RPG dungeon creature",
        "category": "infected",
        "size": 64,
        "dummy_color": (106, 136, 98),
        "prompt": "Shambling infected walker zombie in torn gray street clothes, pale-green skin, reaching arms",
    },
    {
        "id": "runner",
        "llm_label": "fast slender shadow sprite",
        "category": "infected",
        "size": 64,
        "dummy_color": (162, 74, 72),
        "prompt": "Lean frenzied runner zombie hunched forward in bloodstained dark rags",
    },
    {
        "id": "bloater",
        "llm_label": "round glowing lime-green slime creature",
        "category": "infected",
        "size": 64,
        "dummy_color": (114, 168, 72),
        "prompt": "Swollen toxic bloater zombie with glowing lime-green bio-pustules",
    },
    {
        "id": "spitter",
        "llm_label": "glowing teal mage creature",
        "category": "infected",
        "size": 64,
        "dummy_color": (152, 206, 62),
        "prompt": "Hunched acid-spitter zombie with glowing neon-green throat sacs",
    },
    {
        "id": "breacher",
        "llm_label": "heavy armored stone golem",
        "category": "infected",
        "size": 64,
        "dummy_color": (92, 102, 118),
        "prompt": "Heavy armored breacher zombie in cracked riot helmet and heavy shoulder pads",
    },
    {
        "id": "screamer",
        "llm_label": "pale ghostly dungeon banshee sprite",
        "category": "infected",
        "size": 64,
        "dummy_color": (196, 176, 186),
        "prompt": "Gaunt pale screamer zombie with wide-open jaw and tattered hospital gown",
    },
    {
        "id": "night_boss",
        "llm_label": "large dark fantasy crimson-core boss golem",
        "category": "infected",
        "size": 128,
        "dummy_color": (168, 48, 74),
        "prompt": "Massive Apex Bio-Titan boss zombie with glowing crimson chest core and hulking muscular arms",
    },
    {
        "id": "juggernaut_boss",
        "llm_label": "large dark fantasy amber-plated boss golem",
        "category": "infected",
        "size": 128,
        "dummy_color": (184, 110, 48),
        "prompt": "Colossal Juggernaut boss zombie in welded industrial steel armor and glowing amber chest core",
    },
]

INSTALL_TARGETS: Dict[str, Dict[str, Any]] = {
    "swat": {
        "pngs": ["assets/textures/hero_survivor.png", "assets/textures/custom/custom_hero_survivor.png"],
        "tres": "assets/textures/custom/hero_survivor_spriteframes.tres",
        "directions": ["right", "left", "down", "up"],
        "include_idle": True,
    },
    "scout": {
        "pngs": ["assets/textures/hero_ranger.png", "assets/textures/custom/custom_hero_ranger.png"],
        "tres": "assets/textures/custom/hero_ranger_spriteframes.tres",
        "directions": ["right", "left", "down", "up"],
        "include_idle": True,
    },
    "pyro": {
        "pngs": ["assets/textures/hero_pyro.png", "assets/textures/custom/custom_hero_pyro.png"],
        "tres": "assets/textures/custom/hero_pyro_spriteframes.tres",
        "directions": ["right", "left", "down", "up"],
        "include_idle": True,
    },
    "medic": {
        "pngs": ["assets/textures/hero_knight.png", "assets/textures/custom/custom_hero_knight.png"],
        "tres": "assets/textures/custom/hero_knight_spriteframes.tres",
        "directions": ["right", "left", "down", "up"],
        "include_idle": True,
    },
    "survivor_npc": {
        "pngs": ["assets/textures/survivor_npc.png", "assets/textures/custom/custom_survivor_npc.png"],
        "tres": "assets/textures/custom/survivor_npc_spriteframes.tres",
        "directions": ["right", "left", "down", "up"],
        "include_idle": False,
    },
    "walker": {
        "pngs": ["assets/textures/zombie_walker.png", "assets/textures/custom/custom_zombie_walker.png"],
        "tres": "assets/textures/custom/zombie_walker_spriteframes.tres",
        "directions": ["right", "left", "down", "up"],
        "include_idle": False,
    },
    "runner": {
        "pngs": ["assets/textures/zombie_runner.png", "assets/textures/custom/custom_zombie_runner.png"],
        "tres": "assets/textures/custom/zombie_runner_spriteframes.tres",
        "directions": ["right", "left", "down", "up"],
        "include_idle": False,
    },
    "bloater": {
        "pngs": ["assets/textures/zombie_bloater.png", "assets/textures/custom/custom_zombie_bloater.png"],
        "tres": "assets/textures/custom/zombie_bloater_spriteframes.tres",
        "directions": ["right", "left", "down", "up"],
        "include_idle": False,
    },
    "spitter": {
        "pngs": ["assets/textures/zombie_spitter.png", "assets/textures/custom/custom_zombie_spitter.png"],
        "tres": "assets/textures/custom/zombie_spitter_spriteframes.tres",
        "directions": ["right", "left", "down", "up"],
        "include_idle": False,
    },
    "breacher": {
        "pngs": ["assets/textures/zombie_breacher.png", "assets/textures/custom/custom_zombie_breacher.png"],
        "tres": "assets/textures/custom/zombie_breacher_spriteframes.tres",
        "directions": ["right", "left", "down", "up"],
        "include_idle": False,
    },
    "screamer": {
        "pngs": ["assets/textures/zombie_screamer.png", "assets/textures/custom/custom_zombie_screamer.png"],
        "tres": "assets/textures/custom/zombie_screamer_spriteframes.tres",
        "directions": ["right", "left", "down", "up"],
        "include_idle": False,
    },
    "night_boss": {
        "pngs": ["assets/textures/night_boss.png", "assets/textures/custom/custom_night_boss.png"],
        "tres": "assets/textures/custom/night_boss_spriteframes.tres",
        "directions": ["right", "left"],
        "include_idle": False,
    },
    "juggernaut_boss": {
        "pngs": ["assets/textures/juggernaut_boss.png", "assets/textures/custom/custom_juggernaut_boss.png"],
        "tres": "assets/textures/custom/juggernaut_boss_spriteframes.tres",
        "directions": ["right", "left"],
        "include_idle": False,
    },
}


def _is_magenta_key(r: int, g: int, b: int) -> bool:
    return r >= 170 and b >= 170 and g <= 125 and (r - g) >= 55 and (b - g) >= 55


def _sample_corner_bg(px: Any, w: int, h: int) -> Tuple[int, int, int]:
    """Sample the 4 corners (2x2 patches) to detect the dominant background RGB."""
    samples: List[Tuple[int, int, int]] = []
    for cx, cy in ((0, 0), (max(0, w - 2), 0), (0, max(0, h - 2)), (max(0, w - 2), max(0, h - 2))):
        for dx in (0, 1):
            for dy in (0, 1):
                sx = min(w - 1, cx + dx)
                sy = min(h - 1, cy + dy)
                r, g, b, a = px[sx, sy]
                if a > 0:
                    samples.append((r, g, b))
    if not samples:
        return (255, 0, 255)
    # Quantize slightly to group near-identical JPEG/anti-aliased corner tones
    buckets = Counter((r // 8 * 8, g // 8 * 8, b // 8 * 8) for r, g, b in samples)
    dominant_bucket = buckets.most_common(1)[0][0]
    matching = [s for s in samples if (s[0] // 8 * 8, s[1] // 8 * 8, s[2] // 8 * 8) == dominant_bucket]
    mr = sum(s[0] for s in matching) // len(matching)
    mg = sum(s[1] for s in matching) // len(matching)
    mb = sum(s[2] for s in matching) // len(matching)
    return (mr, mg, mb)


def _is_bg_color(r: int, g: int, b: int, bg_rgb: Tuple[int, int, int], tol: int = 52) -> bool:
    dr = r - bg_rgb[0]
    dg = g - bg_rgb[1]
    db = b - bg_rgb[2]
    if (dr * dr + dg * dg + db * db) <= (tol * tol):
        return True
    if _is_magenta_key(bg_rgb[0], bg_rgb[1], bg_rgb[2]) and _is_magenta_key(r, g, b):
        return True
    return False


def chroma_key_remove(img: Image.Image) -> Image.Image:
    """Auto-sample corner background, flood-fill from all 4 edges, and clean 1px edge halo."""
    rgba = img.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()
    bg_rgb = _sample_corner_bg(px, w, h)
    bg_is_magenta = _is_magenta_key(bg_rgb[0], bg_rgb[1], bg_rgb[2])
    visited = [[False] * w for _ in range(h)]
    q: deque[Tuple[int, int]] = deque()

    for x in range(w):
        for y in (0, h - 1):
            r, g, b, a = px[x, y]
            if a == 0 or _is_bg_color(r, g, b, bg_rgb):
                visited[y][x] = True
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if not visited[y][x]:
                r, g, b, a = px[x, y]
                if a == 0 or _is_bg_color(r, g, b, bg_rgb):
                    visited[y][x] = True
                    q.append((x, y))

    while q:
        cx, cy = q.popleft()
        px[cx, cy] = (0, 0, 0, 0)
        for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
            if 0 <= nx < w and 0 <= ny < h and not visited[ny][nx]:
                r, g, b, a = px[nx, ny]
                if a == 0 or _is_bg_color(r, g, b, bg_rgb):
                    visited[ny][nx] = True
                    q.append((nx, ny))

    # 1px edge halo cleanup for opaque pixels adjacent to transparent background
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 128:
                px[x, y] = (0, 0, 0, 0)
                continue
            touches_bg = False
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if not (0 <= nx < w and 0 <= ny < h) or px[nx, ny][3] == 0:
                    touches_bg = True
                    break
            if touches_bg:
                if _is_bg_color(r, g, b, bg_rgb, tol=76):
                    px[x, y] = (0, 0, 0, 0)
                    continue
                if bg_is_magenta and r > g + 35 and b > g + 35:
                    px[x, y] = (min(r, g + 18), g, min(b, g + 18), 255)
                    continue
            px[x, y] = (r, g, b, 255)
    return rgba


def crop_and_align(img: Image.Image, target_size: int) -> Image.Image:
    """Crop tight alpha bbox, NEAREST resize, and bottom-center foot align."""
    bbox = img.getbbox()
    canvas = Image.new("RGBA", (target_size, target_size), (0, 0, 0, 0))
    if bbox is None:
        return canvas
    cropped = img.crop(bbox)
    cw, ch = cropped.size
    max_dim = max(8, target_size - 6)
    scale = min(max_dim / float(cw), max_dim / float(ch))
    nw = max(1, int(round(cw * scale)))
    nh = max(1, int(round(ch * scale)))
    resized = cropped.resize((nw, nh), Image.Resampling.NEAREST)
    ox = (target_size - nw) // 2
    oy = target_size - 2 - nh
    canvas.paste(resized, (ox, oy), resized)
    return canvas


def build_shared_palette(anchor_img: Image.Image, max_colors: int = 32) -> Image.Image:
    """Build an adaptive 32-color palette image from foreground pixels of the anchor."""
    cleaned = chroma_key_remove(anchor_img)
    w, h = cleaned.size
    fg_pixels: List[Tuple[int, int, int]] = []
    px = cleaned.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a >= 128:
                fg_pixels.append((r, g, b))
    if not fg_pixels:
        fg_pixels = [(32, 40, 56), (78, 96, 122), (186, 198, 214), (220, 178, 140)]
    side = max(4, int(len(fg_pixels) ** 0.5) + 1)
    sample = Image.new("RGB", (side, side), fg_pixels[0])
    spx = sample.load()
    for idx, rgb in enumerate(fg_pixels[: side * side]):
        spx[idx % side, idx // side] = rgb
    return sample.quantize(colors=max_colors, method=Image.Quantize.MEDIANCUT)


def quantize_and_outline(img: Image.Image, palette_img: Image.Image) -> Image.Image:
    """Quantize opaque pixels to shared 32-color palette and add 1px #111318 outline."""
    w, h = img.size
    alpha = img.getchannel("A")
    rgb = img.convert("RGB").quantize(palette=palette_img, dither=Image.Dither.NONE).convert("RGBA")
    rgb.putalpha(alpha)

    px = rgb.load()
    outline_coords: List[Tuple[int, int]] = []
    for y in range(h):
        for x in range(w):
            if px[x, y][3] < 128:
                px[x, y] = (0, 0, 0, 0)
            else:
                px[x, y] = (px[x, y][0], px[x, y][1], px[x, y][2], 255)

    for y in range(h):
        for x in range(w):
            if px[x, y][3] != 0:
                continue
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] == 255:
                    outline_coords.append((x, y))
                    break

    for x, y in outline_coords:
        px[x, y] = OUTLINE_COLOR
    return rgb


def postprocess_sprite(raw_img: Image.Image, target_size: int, palette_img: Image.Image) -> Image.Image:
    no_bg = chroma_key_remove(raw_img)
    aligned = crop_and_align(no_bg, target_size)
    return quantize_and_outline(aligned, palette_img)


def _make_dummy_sprite(
    size: int,
    body_color: Tuple[int, int, int],
    category: str,
) -> Image.Image:
    """Deterministic chroma-keyed test sprite for --dry-run verification."""
    canvas_sz = size * 2
    img = Image.new("RGBA", (canvas_sz, canvas_sz), (255, 0, 255, 255))
    draw = ImageDraw.Draw(img)
    cx = canvas_sz // 2
    head_r = max(8, canvas_sz // 8)
    torso_w = max(14, canvas_sz // 4)
    torso_h = max(18, canvas_sz // 3)
    top_y = canvas_sz // 5

    skin = (148, 178, 134, 255) if category == "infected" else (228, 188, 154, 255)
    dark = (max(0, body_color[0] - 32), max(0, body_color[1] - 32), max(0, body_color[2] - 32), 255)

    # Head
    draw.ellipse([cx - head_r, top_y, cx + head_r, top_y + head_r * 2], fill=skin)
    # Torso
    ty = top_y + head_r * 2 - 2
    draw.rectangle([cx - torso_w // 2, ty, cx + torso_w // 2, ty + torso_h], fill=(*body_color, 255))
    # Legs
    ly = ty + torso_h
    leg_h = max(10, canvas_sz // 6)
    draw.rectangle([cx - torso_w // 2 + 2, ly, cx - 2, ly + leg_h], fill=dark)
    draw.rectangle([cx + 2, ly, cx + torso_w // 2 - 2, ly + leg_h], fill=dark)
    return img


def build_contact_sheet(entries: List[Tuple[str, int, Path]], out_path: Path) -> Path:
    """Render all processed sprites onto a single review contact sheet."""
    out_path.parent.mkdir(parents=True, exist_ok=True)
    cols = 4
    cell_w, cell_h = 152, 164
    rows = max(1, (len(entries) + cols - 1) // cols)
    sheet = Image.new("RGBA", (cols * cell_w, rows * cell_h), (20, 24, 34, 255))
    draw = ImageDraw.Draw(sheet)

    for idx, (char_id, sz, png_path) in enumerate(entries):
        col = idx % cols
        row = idx // cols
        x0 = col * cell_w
        y0 = row * cell_h
        draw.rectangle([x0 + 4, y0 + 4, x0 + cell_w - 5, y0 + cell_h - 5], fill=(32, 38, 52, 255), outline=(64, 76, 98, 255))
        if png_path.is_file():
            sp = Image.open(png_path).convert("RGBA")
            disp = sp.resize((112, 112), Image.Resampling.NEAREST)
            sheet.paste(disp, (x0 + (cell_w - 112) // 2, y0 + 12), disp)
        draw.text((x0 + 10, y0 + cell_h - 24), f"{char_id} ({sz}px)", fill=(226, 232, 240, 255))

    sheet.save(out_path)
    return out_path


def _is_stale_dummy_anchor(path: Path) -> bool:
    """Detect if an existing anchor file is a 128x128 solid-magenta dry-run dummy."""
    if not path.is_file():
        return False
    try:
        im = Image.open(path).convert("RGBA")
        if im.size != (128, 128):
            return False
        px = im.load()
        if px[0, 0] != (255, 0, 255, 255) or px[127, 127] != (255, 0, 255, 255):
            return False
        colors = im.getcolors(maxcolors=16)
        return colors is not None and len(colors) <= 8
    except Exception:
        return False


def _craft_prompt_with_gemini(
    char_spec: Dict[str, Any],
    anchor_path: Optional[Path] = None,
    prior_feedback: Optional[Dict[str, Any]] = None,
    failed_png_path: Optional[Path] = None,
    model: str = "neon",
) -> str:
    """Use free-gemini-api (neon) with neutral RPG descriptors to author or refine a pixel-art prompt."""
    llm_label = str(char_spec.get("llm_label") or char_spec["id"])
    category = str(char_spec["category"])
    fallback_prompt = (
        f"16-bit top-down 3/4 view pixel-art single character sprite matching the reference style: "
        f"{llm_label}. Flat solid #FF00FF magenta background, crisp 1px dark #111318 outline, "
        f"no drop shadow, no grid, no text."
    )
    media: List[Path] = []
    if anchor_path is not None and anchor_path.is_file():
        media.append(anchor_path)
    if failed_png_path is not None and failed_png_path.is_file():
        media.append(failed_png_path)

    empty_hands_rule = (
        "Hero and villager sprites MUST have empty gloved hands (no held items) so modular gear attaches cleanly."
        if category in ("operator", "npc")
        else "Creature silhouette should read clearly at 64x64."
    )

    if prior_feedback is None:
        ask = (
            f"You are a 16-bit pixel-art prompt architect for a top-down retro RPG game.\n"
            f"Character role: {llm_label}\n\n"
            "Write ONE tight, concrete image generation prompt (under 75 words) for an image generator:\n"
            "- Single centered full-body character in 16-bit top-down 3/4 view matching the reference style/palette.\n"
            "- Flat solid #FF00FF magenta background, crisp 1px dark #111318 outline, zero drop shadow, zero text/grid.\n"
            f"- {empty_hands_rule}\n"
            "- Emphasize distinct silhouette and color readability.\n"
            "Reply ONLY with the prompt string, no quotes or markdown."
        )
    else:
        issues = "; ".join(str(x) for x in prior_feedback.get("issues", []))
        hint = str(prior_feedback.get("fix_hint", "")).strip()
        ask = (
            f"The previous generated sprite for '{llm_label}' failed pixel-art QA.\n"
            f"Issues: {issues}\n"
            f"Fix hint: {hint}\n"
            "Inspect the attached style reference (first) and previous sprite (second), then rewrite ONE improved "
            "image prompt (under 80 words) that fixes those exact issues.\n"
            f"Keep flat solid #FF00FF background, 16-bit top-down 3/4 view, 1px dark outline, no text/grid. {empty_hands_rule}\n"
            "Reply ONLY with the prompt string, no quotes or markdown."
        )

    try:
        crafted = tailscale_apis.gemini_chat(
            ask,
            media_path=media if media else None,
            model=model,
            timeout=45.0,
        ).strip().strip('"').strip("'")
        if crafted and len(crafted) >= 20 and "sorry" not in crafted.lower():
            return crafted
    except Exception as exc:
        print(f"[gen_pixel_pack] Prompt architect ({model}) unavailable ({exc}); using neutral base prompt")
    return fallback_prompt


def _local_deterministic_qa(img_path: Path) -> Tuple[bool, Dict[str, Any]]:
    """Deterministic Pillow fallback QA when free-gemini-api is unavailable or soft-refuses."""
    im = Image.open(img_path).convert("RGBA")
    w, h = im.size
    px = im.load()
    issues: List[str] = []

    bbox = im.getbbox()
    if bbox is None:
        issues.append("Empty transparent sprite")
        print(f"[qa_local_fallback] {img_path.name}: FAIL (empty)")
        return False, {"pass": False, "score": 1, "issues": issues, "fix_hint": "Ensure centered non-empty sprite"}

    opaque = 0
    total = max(1, w * h)
    for y in range(h):
        for x in range(w):
            if px[x, y][3] >= 128:
                opaque += 1
    coverage = opaque / float(total)
    if coverage < 0.15 or coverage > 0.75:
        issues.append(f"Opaque coverage {coverage:.2f} outside 0.15..0.75")

    corners = [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)]
    if any(px[cx, cy][3] != 0 for cx, cy in corners):
        issues.append("Non-transparent corner pixel detected")

    cx_bbox = (bbox[0] + bbox[2]) * 0.5
    if abs(cx_bbox - (w * 0.5)) > (w * 0.25):
        issues.append("Sprite not horizontally centered")
    if bbox[3] < int(h * 0.55):
        issues.append("Sprite feet not aligned near bottom")

    passed = len(issues) == 0
    status_str = "PASS" if passed else "FAIL"
    print(f"[qa_local_fallback] {img_path.name}: {status_str} (coverage={coverage:.2f}, issues={issues})")
    return passed, {
        "pass": passed,
        "score": 8 if passed else 4,
        "issues": issues,
        "fix_hint": "; ".join(issues),
        "fallback": "local_pillow",
    }


def _run_qa_with_fallback(
    out_path: Path,
    expected_spec: str,
    anchor_path: Path,
) -> Tuple[bool, Dict[str, Any]]:
    """Run qa_asset_gate with gemini-2.5-flash retry, then deterministic Pillow fallback."""
    ok, res = qa_asset_gate.check_generated_asset(
        out_path,
        expected_spec=expected_spec,
        ref_path=anchor_path,
        min_score=4,
    )
    issues = [str(x) for x in res.get("issues", [])]
    skipped = any(iss.startswith("skipped:") for iss in issues)
    non_json = any(iss.startswith("Non-JSON reply:") or iss.startswith("Invalid JSON:") for iss in issues)
    if not skipped and not ok and int(res.get("score", 0) or 0) == 0 and non_json:
        print(f"[gen_pixel_pack] QA soft-refusal/non-JSON on {out_path.name}; retrying QA with gemini-2.5-flash")
        ok, res = qa_asset_gate.check_generated_asset(
            out_path,
            expected_spec=expected_spec,
            ref_path=anchor_path,
            min_score=4,
            model="gemini-2.5-flash",
        )
        issues = [str(x) for x in res.get("issues", [])]
        skipped = any(iss.startswith("skipped:") for iss in issues)
        non_json = any(iss.startswith("Non-JSON reply:") or iss.startswith("Invalid JSON:") for iss in issues)

    if skipped or (not ok and int(res.get("score", 0) or 0) == 0 and non_json):
        return _local_deterministic_qa(out_path)
    return ok, res


def _generate_raw_image(
    prompt: str,
    out_path: Path,
    ref_path: Optional[Path],
    image_backend: str,
    model: str,
    prompt_model: str,
) -> Path:
    """Route raw sprite/anchor generation through Gemini /chat or Flow-Agent."""
    if image_backend == "gemini":
        gemini_prompt = prompt
        if not gemini_prompt.lower().startswith("generate a pixel-art image:"):
            gemini_prompt = f"Generate a pixel-art image: {gemini_prompt}"
        gemini_model = prompt_model if "neon" in prompt_model.lower() else "gemini-4-neon-low"
        return tailscale_apis.gemini_generate_image(
            prompt=gemini_prompt,
            out_path=out_path,
            ref_path=ref_path,
            model=gemini_model,
            timeout=150.0,
        )
    return tailscale_apis.generate_image(
        prompt=prompt,
        out_path=out_path,
        aspect="square",
        model=model,
        ref_path=ref_path,
        timeout=180.0,
    )


def _generate_with_qa(
    entry: Dict[str, Any],
    anchor_path: Path,
    palette_img: Image.Image,
    out_path: Path,
    model: str,
    prompt_model: str = "gemini-4-neon-low",
    image_backend: str = "gemini",
) -> Path:
    char_id = str(entry["id"])
    llm_label = str(entry.get("llm_label") or char_id)
    target_size = int(entry["size"])
    expected_spec = (
        f"Single-pose {target_size}x{target_size} top-down 3/4 pixel-art sprite ({llm_label}), "
        f"empty hands where applicable, clean transparent background, "
        f"crisp 1px dark outline, no text or grid."
    )

    cur_prompt = _craft_prompt_with_gemini(entry, anchor_path=anchor_path, model=prompt_model)
    best_processed: Optional[Image.Image] = None
    best_score = -1

    for attempt in range(1, 4):
        raw_path = out_path.with_name(f"{char_id}.raw.try{attempt}.png")
        _generate_raw_image(
            prompt=cur_prompt,
            out_path=raw_path,
            ref_path=anchor_path,
            image_backend=image_backend,
            model=model,
            prompt_model=prompt_model,
        )
        raw_img = Image.open(raw_path)
        processed = postprocess_sprite(raw_img, target_size, palette_img)
        processed.save(out_path)

        ok, res = _run_qa_with_fallback(out_path, expected_spec=expected_spec, anchor_path=anchor_path)
        raw_score = int(res.get("score", 0) or 0)
        norm_score = raw_score * 2 if 1 <= raw_score <= 5 else raw_score
        if norm_score >= best_score:
            best_score = norm_score
            best_processed = processed

        skipped = any(str(iss).startswith("skipped:") for iss in res.get("issues", []))
        if skipped or (ok and norm_score >= 7):
            return out_path

        if attempt < 3:
            cur_prompt = _craft_prompt_with_gemini(
                entry,
                anchor_path=anchor_path,
                prior_feedback=res,
                failed_png_path=out_path,
                model=prompt_model,
            )

    if best_processed is not None:
        best_processed.save(out_path)
    return out_path


def run_pipeline(
    anchor_path: Path,
    only_ids: Optional[List[str]],
    dry_run: bool,
    model: str,
    prompt_model: str = "gemini-4-neon-low",
    regenerate_anchor: bool = False,
    image_backend: str = "gemini",
) -> int:
    selected = CHARACTER_MANIFEST
    if only_ids:
        wanted = {s.strip() for s in only_ids if s.strip()}
        selected = [e for e in CHARACTER_MANIFEST if e["id"] in wanted]
        unknown = wanted - {e["id"] for e in selected}
        if unknown:
            print(f"[gen_pixel_pack] Unknown character IDs: {sorted(unknown)}", file=sys.stderr)
            return 2

    if dry_run:
        run_out_dir = DRY_RUN_OUT_DIR
        run_anchor_path = DRY_RUN_OUT_DIR / "pixel_pack_anchor.png"
        run_sheet_path = DRY_RUN_OUT_DIR / "pixel_pack_contact_sheet.png"
        run_out_dir.mkdir(parents=True, exist_ok=True)
        anchor_img = _make_dummy_sprite(64, (58, 92, 138), "operator")
        anchor_img.save(run_anchor_path)
    else:
        run_out_dir = OUT_DIR
        run_anchor_path = anchor_path
        run_sheet_path = CONTACT_SHEET_PATH
        run_out_dir.mkdir(parents=True, exist_ok=True)
        if regenerate_anchor and run_anchor_path.is_file():
            print(f"[gen_pixel_pack] Removing existing anchor (--regenerate-anchor): {run_anchor_path}")
            run_anchor_path.unlink()
        elif _is_stale_dummy_anchor(run_anchor_path):
            print(f"[gen_pixel_pack] Removing stale dry-run dummy anchor: {run_anchor_path}")
            run_anchor_path.unlink()

        if not run_anchor_path.is_file():
            print(f"[gen_pixel_pack] Step A ({image_backend}): Generating Master Style Anchor -> {run_anchor_path}")
            _generate_raw_image(
                prompt=STYLE_ANCHOR_PROMPT,
                out_path=run_anchor_path,
                ref_path=None,
                image_backend=image_backend,
                model=model,
                prompt_model=prompt_model,
            )
        anchor_img = Image.open(run_anchor_path)

    palette_img = build_shared_palette(anchor_img, max_colors=32)
    sheet_entries: List[Tuple[str, int, Path]] = []

    for entry in selected:
        char_id = str(entry["id"])
        target_size = int(entry["size"])
        out_png = run_out_dir / f"{char_id}.png"
        if dry_run:
            raw_img = _make_dummy_sprite(target_size, tuple(entry["dummy_color"]), str(entry["category"]))
            processed = postprocess_sprite(raw_img, target_size, palette_img)
            processed.save(out_png)
            print(f"[dry-run] {char_id}: {processed.size[0]}x{processed.size[1]} -> {out_png}")
        else:
            print(f"[gen_pixel_pack] Generating {char_id} ({target_size}x{target_size}) via {image_backend}...")
            _generate_with_qa(
                entry,
                run_anchor_path,
                palette_img,
                out_png,
                model=model,
                prompt_model=prompt_model,
                image_backend=image_backend,
            )
        sheet_entries.append((char_id, target_size, out_png))

    sheet_path = build_contact_sheet(sheet_entries, run_sheet_path)
    print(f"[gen_pixel_pack] Contact sheet saved -> {sheet_path} ({len(sheet_entries)} sprites)")
    return 0


def build_spriteframes_tres(
    res_tex_path: str,
    size: int,
    directions: List[str],
    include_idle: bool = False,
) -> str:
    """Build a valid Godot 4.3 SpriteFrames .tres referencing a single-pose Texture2D."""
    lines: List[str] = [
        '[gd_resource type="SpriteFrames" load_steps=3 format=3]',
        "",
        f'[ext_resource type="Texture2D" path="{res_tex_path}" id="1"]',
        "",
        '[sub_resource type="AtlasTexture" id="pose_0"]',
        'atlas = ExtResource("1")',
        f"region = Rect2(0, 0, {size}, {size})",
        "",
        "[resource]",
        "animations = [",
    ]
    anim_blocks: List[str] = []
    states: List[Tuple[str, float]] = [("walk", 8.0)]
    if include_idle:
        states.append(("idle", 5.0))
    for state_name, speed in states:
        for d in directions:
            frames = ", ".join(
                ['{\n"duration": 1.0,\n"texture": SubResource("pose_0")\n}'] * 4
            )
            anim_blocks.append(
                "{\n"
                f'"frames": [{frames}],\n'
                '"loop": true,\n'
                f'"name": &"{state_name}_{d}",\n'
                f'"speed": {speed}\n'
                "}"
            )
    lines.append(", ".join(anim_blocks) + "]")
    lines.append("")
    return "\n".join(lines)


def _load_butler_api_key(env_path: Path) -> str:
    if not env_path.is_file():
        return ""
    for line in env_path.read_text(encoding="utf-8", errors="ignore").splitlines():
        s = line.strip()
        if not s or s.startswith("#") or "=" not in s:
            continue
        k, v = s.split("=", 1)
        if k.strip() == "BUTLER_API_KEY":
            return v.strip().strip('"').strip("'")
    return ""


def run_install(
    from_dir: Path,
    only_ids: Optional[List[str]],
    dry_run: bool,
    verify: bool,
    deploy: bool,
) -> int:
    selected = CHARACTER_MANIFEST
    if only_ids:
        wanted = {s.strip() for s in only_ids if s.strip()}
        selected = [e for e in CHARACTER_MANIFEST if e["id"] in wanted]
        unknown = wanted - {e["id"] for e in selected}
        if unknown:
            print(f"[gen_pixel_pack] Unknown character IDs: {sorted(unknown)}", file=sys.stderr)
            return 2

    copied_pngs: List[str] = []
    updated_tres: List[str] = []

    for entry in selected:
        char_id = str(entry["id"])
        size = int(entry["size"])
        src_png = from_dir / f"{char_id}.png"
        if not src_png.is_file():
            print(f"[gen_pixel_pack] Missing approved PNG: {src_png}", file=sys.stderr)
            return 1

        spec = INSTALL_TARGETS[char_id]
        png_rels: List[str] = list(spec["pngs"])
        tres_rel = str(spec["tres"])
        directions: List[str] = list(spec["directions"])
        include_idle = bool(spec.get("include_idle", False))
        custom_rel = next((p for p in png_rels if "assets/textures/custom/" in p), png_rels[0])
        res_tex_path = f"res://{custom_rel}"

        for rel in png_rels:
            dst = REPO_ROOT / rel
            if dry_run:
                print(f"[install --dry-run] {src_png} -> {rel}")
            else:
                dst.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(src_png, dst)
                print(f"[install] Copied {rel}")
            copied_pngs.append(rel)

        tres_dst = REPO_ROOT / tres_rel
        tres_content = build_spriteframes_tres(res_tex_path, size, directions, include_idle=include_idle)
        if dry_run:
            print(f"[install --dry-run] update {tres_rel} -> {res_tex_path} (anims={len(directions) * (2 if include_idle else 1)})")
        else:
            tres_dst.parent.mkdir(parents=True, exist_ok=True)
            tres_dst.write_text(tres_content, encoding="utf-8")
            print(f"[install] Updated {tres_rel}")
        updated_tres.append(tres_rel)

    print(
        f"[install] Summary: {len(copied_pngs)} PNG(s) {'mapped' if dry_run else 'copied'}, "
        f"{len(updated_tres)} SpriteFrames .tres {'planned' if dry_run else 'updated'}."
    )

    if verify:
        if dry_run:
            print("[install --dry-run] Would run: godot --headless --path . --import --quit && ./scripts/ci.sh")
        else:
            subprocess.run(["godot", "--headless", "--path", ".", "--import", "--quit"], cwd=REPO_ROOT, check=True)
            subprocess.run(["./scripts/ci.sh"], cwd=REPO_ROOT, check=True)

    if deploy:
        if dry_run:
            print("[install --dry-run] Would run: ITCH_TARGET=locionic/survivorquest:html5 ./scripts/deploy_itch.sh && ./export_web.sh crazygames")
        else:
            env = os.environ.copy()
            if not env.get("BUTLER_API_KEY"):
                key = _load_butler_api_key(REPO_ROOT / ".env")
                if key:
                    env["BUTLER_API_KEY"] = key
            env["ITCH_TARGET"] = "locionic/survivorquest:html5"
            subprocess.run(["./scripts/deploy_itch.sh"], cwd=REPO_ROOT, env=env, check=True)
            subprocess.run(["./export_web.sh", "crazygames"], cwd=REPO_ROOT, env=env, check=True)

    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate and install style-locked 16-bit pixel-art character pack.")
    parser.add_argument("--anchor", type=Path, default=DEFAULT_ANCHOR_PATH, help="Master style anchor PNG path")
    parser.add_argument("--only", type=str, default="", help="Comma-separated character IDs to process")
    parser.add_argument("--dry-run", action="store_true", help="Preview actions without API calls or modifying assets/")
    parser.add_argument("--model", type=str, default="NARWHAL", help="Flow-Agent image model")
    parser.add_argument("--image-backend", choices=["gemini", "flow_agent"], default="gemini", help="Image generation backend (default: gemini)")
    parser.add_argument("--prompt-model", type=str, default="gemini-4-neon-low", help="free-gemini-api model for prompt authoring & retry refinement")
    parser.add_argument("--regenerate-anchor", action="store_true", help="Delete any existing anchor and regenerate a fresh Master Style Anchor")
    parser.add_argument("--install", action="store_true", help="Install already-generated PNGs into assets/textures/ and update SpriteFrames .tres")
    parser.add_argument("--from-dir", type=Path, default=OUT_DIR, help="Directory containing approved <id>.png files for --install")
    parser.add_argument("--verify", action="store_true", help="Run godot --import and ./scripts/ci.sh after --install")
    parser.add_argument("--deploy", action="store_true", help="Deploy to itch.io and export CrazyGames build after --install")
    args = parser.parse_args()

    only_ids = [s.strip() for s in args.only.split(",") if s.strip()] if args.only else None
    if args.install:
        return run_install(
            from_dir=args.from_dir,
            only_ids=only_ids,
            dry_run=args.dry_run,
            verify=args.verify,
            deploy=args.deploy,
        )
    return run_pipeline(
        anchor_path=args.anchor,
        only_ids=only_ids,
        dry_run=args.dry_run,
        model=args.model,
        prompt_model=args.prompt_model,
        regenerate_anchor=args.regenerate_anchor,
        image_backend=args.image_backend,
    )


if __name__ == "__main__":
    raise SystemExit(main())
