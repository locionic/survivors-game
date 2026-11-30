#!/usr/bin/env python3
"""Experimental 1-image 2x2 sprite-sheet generator, OpenCV slicer, and foot-locked repacker."""

from __future__ import annotations

import argparse
import hashlib
import json
import shutil
import sys
import time
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

import cv2
import numpy as np
from PIL import Image, ImageDraw

SCRIPT_DIR = Path(__file__).resolve().parent
REPO_ROOT = SCRIPT_DIR.parents[1]
CUSTOM_TEX_DIR = REPO_ROOT / "assets" / "textures" / "custom"
PACK_CHARS_DIR = REPO_ROOT / "assets" / "textures" / "chars"
OUT_BASE = SCRIPT_DIR / "out" / "sheets_test"
HASH_STORE_PATH = OUT_BASE / ".last_hashes.json"
sys.path.insert(0, str(SCRIPT_DIR))

import tailscale_apis  # noqa: E402

CHARACTER_TARGETS = {"hero", "zombie", "npc", "boss"}

TARGET_PRESETS: Dict[str, Dict[str, str]] = {
    "prop": {
        "name": "burning_barrel",
        "desc": (
            "a rusted post-apocalyptic steel oil barrel with roaring orange-yellow flames and embers "
            "rising from the open top, 3/4 top-down survival pixel art, dark gritty palette"
        ),
    },
    "boss": {
        "name": "night_stalker_boss",
        "pack_ref": "brute_b",
        "desc": (
            "massive hunched wasteland juggernaut brute in heavy tattered dark riot armor, "
            "glowing amber visor, broad armored shoulders, dark boots, crisp 1px dark pixel outline, "
            "3/4 top-down survival pixel art, dark gritty palette"
        ),
    },
    "hero": {
        "name": "swat_hero",
        "pack_ref": "survivor",
        "desc": (
            "masked dark-grey tactical SWAT survivor holding a compact baton/pistol, dark boots, "
            "crisp 1px dark pixel outline, 3/4 top-down survival pixel art"
        ),
    },
    "zombie": {
        "name": "infected_walker",
        "pack_ref": "walker",
        "desc": (
            "decayed pale-olive and grey infected zombie walker in tattered dark jacket with outstretched arms, "
            "crisp 1px dark pixel outline, 3/4 top-down survival pixel art"
        ),
    },
    "npc": {
        "name": "ash_civilian",
        "pack_ref": "survivor",
        "desc": (
            "civilian survivor in high-contrast worn amber hoodie and dark backpack, "
            "crisp 1px dark pixel outline, 3/4 top-down survival pixel art"
        ),
    },
}

ACTION_DESCRIPTIONS: Dict[str, Dict[str, str]] = {
    "hero": {
        "walk": "4-step tactical walk cycle",
        "attack": "4-step compact baton/pistol strike cycle",
        "idle": "4-step subtle combat guard breathing cycle",
    },
    "zombie": {
        "walk": "4-step shambling limp walk cycle",
        "attack": "4-step lunging claw swipe cycle",
        "idle": "4-step swaying infected idle cycle",
    },
    "npc": {
        "walk": "4-step hurried walk cycle",
        "attack": "4-step defensive shove cycle",
        "idle": "4-step alert idle breathing cycle",
    },
    "boss": {
        "walk": "4-step heavy forward shambling stride cycle",
        "attack": "4-step wind-up, heavy cleave lunge, follow-through, and recovery cycle",
        "idle": "4-step menacing hulking idle breathing cycle",
    },
    "prop": {
        "idle": "4-step flame flicker and ember cycle",
        "walk": "4-step flame flicker cycle",
        "attack": "4-step intense flare-up burst cycle",
    },
}


def build_prompt(target: str, action: str, direction: str) -> str:
    preset = TARGET_PRESETS[target]
    act_desc = ACTION_DESCRIPTIONS[target][action]
    dir_hints = {
        "right": "right-facing profile view (facing strictly RIGHT toward the right edge)",
        "down": "front view facing strictly DOWN toward the viewer/camera",
        "up": "back view facing strictly UP away from the viewer (showing the back of head, shoulders, and backpack/armor)",
    }
    if target in CHARACTER_TARGETS:
        dir_clause = (
            f"All 4 frames MUST use the exact same {dir_hints[direction]} in identical 3/4 top-down perspective "
            f"(NEVER a turnaround sheet, NEVER mix front, back, and side views). "
        )
    else:
        dir_clause = ""
    return (
        f"2D pixel art sprite sheet of {preset['desc']}, showing a clear {act_desc}. "
        f"{dir_clause}"
        "Single 2x2 layout (4 frames total): exactly 4 evenly spaced large sprites arranged in 2 rows of 2 columns "
        "on a pure flat solid bright magenta (#FF00FF) background, with wide empty magenta margin between all 4 sprites "
        "and image borders so limbs never touch. Consistent outfit, palette, proportions, and facing direction across all 4 frames. "
        "Strictly NO grid lines, NO borders, NO labels, NO text, NO floor shadows, and NO mini-grids inside quadrants."
    )


def _compute_image_hashes(img_path: Path) -> Tuple[str, str]:
    sha = hashlib.sha256(img_path.read_bytes()).hexdigest()
    gray = np.array(Image.open(img_path).convert("L").resize((16, 16), Image.Resampling.BILINEAR), dtype=np.uint8)
    mean_val = float(np.mean(gray))
    bits = "".join("1" if float(v) >= mean_val else "0" for v in gray.flatten())
    phash = f"{int(bits, 2):064x}"
    return sha, phash


def _hamming_hex(h1: str, h2: str) -> int:
    return (int(h1, 16) ^ int(h2, 16)).bit_count()


def _load_hash_store() -> List[Dict[str, str]]:
    if not HASH_STORE_PATH.is_file():
        return []
    try:
        data = json.loads(HASH_STORE_PATH.read_text(encoding="utf-8"))
        return data if isinstance(data, list) else []
    except Exception:
        return []


def _save_hash_store(entries: List[Dict[str, str]]) -> None:
    HASH_STORE_PATH.parent.mkdir(parents=True, exist_ok=True)
    HASH_STORE_PATH.write_text(json.dumps(entries[-24:], indent=2), encoding="utf-8")


def _check_and_record_hash(img_path: Path, tag: str) -> Optional[str]:
    sha, phash = _compute_image_hashes(img_path)
    entries = _load_hash_store()
    for prev in entries:
        if prev.get("sha256") == sha or _hamming_hex(prev.get("phash", "0" * 64), phash) <= 4:
            return f"matches previous generation ({prev.get('tag', 'unknown')})"
    entries.append({"tag": tag, "sha256": sha, "phash": phash})
    _save_hash_store(entries)
    return None


def _sample_corner_bg_rgb(rgb: np.ndarray) -> np.ndarray:
    h, w = rgb.shape[:2]
    corners = np.array(
        [rgb[0, 0], rgb[0, w - 1], rgb[h - 1, 0], rgb[h - 1, w - 1]],
        dtype=np.float32,
    )
    med = np.median(corners, axis=0)
    if med[0] < 140 or med[2] < 140 or med[1] > 120:
        return np.array([255.0, 0.0, 255.0], dtype=np.float32)
    return med


def chroma_strip_and_slice(raw_path: Path) -> Tuple[np.ndarray, List[Tuple[np.ndarray, Tuple[int, int, int, int]]]]:
    """Remove exterior + enclosed interior #FF00FF magenta pockets, desaturate halos, and extract 4 blobs."""
    pil_rgba = Image.open(raw_path).convert("RGBA")
    rgba = np.array(pil_rgba, dtype=np.uint8)
    rgb = rgba[:, :, :3]
    h, w = rgb.shape[:2]

    bg_rgb = _sample_corner_bg_rgb(rgb)
    bg_patch = np.uint8([[bg_rgb]])
    bg_lab = cv2.cvtColor(bg_patch, cv2.COLOR_RGB2LAB).astype(np.float32)[0, 0]

    lab = cv2.cvtColor(rgb, cv2.COLOR_RGB2LAB).astype(np.float32)
    hsv = cv2.cvtColor(rgb, cv2.COLOR_RGB2HSV)

    lab_dist = np.linalg.norm(lab - bg_lab, axis=2)
    is_hsv_magenta = (hsv[:, :, 0] >= 135) & (hsv[:, :, 0] <= 165) & (hsv[:, :, 1] >= 80) & (hsv[:, :, 2] >= 80)
    bg_cand = ((lab_dist < 44.0) | is_hsv_magenta).astype(np.uint8)

    # 1) Exterior border flood-fill
    ff_mask = np.zeros((h + 2, w + 2), dtype=np.uint8)
    bg_u8 = bg_cand * 255
    seeds = [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)]
    for x in range(0, w, max(1, w // 16)):
        seeds.extend([(x, 0), (x, h - 1)])
    for y in range(0, h, max(1, h // 16)):
        seeds.extend([(0, y), (w - 1, y)])
    for sx, sy in seeds:
        if bg_u8[sy, sx] == 255 and ff_mask[sy + 1, sx + 1] == 0:
            cv2.floodFill(bg_u8, ff_mask, (sx, sy), 128)

    bg_connected = ff_mask[1:-1, 1:-1] > 0

    # 2) Strict interior chroma-key pass for enclosed pure neon magenta pockets (arm/torso/leg gaps)
    strict_hsv_mag = (hsv[:, :, 0] >= 140) & (hsv[:, :, 0] <= 165) & (hsv[:, :, 1] >= 185) & (hsv[:, :, 2] >= 175)
    strict_rgb_mag = (rgb[:, :, 0] >= 210) & (rgb[:, :, 1] <= 65) & (rgb[:, :, 2] >= 210)
    all_bg = bg_connected | strict_hsv_mag | strict_rgb_mag
    fg_mask = (~all_bg).astype(np.uint8)

    # 3) 1px silhouette spill-suppression around both exterior and newly cleared interior holes
    dilated_bg = cv2.dilate(all_bg.astype(np.uint8), np.ones((3, 3), np.uint8), iterations=1) > 0
    edge_mask = (fg_mask > 0) & dilated_bg
    cleaned = rgba.copy()
    cleaned[all_bg, 3] = 0
    cleaned[~all_bg, 3] = 255

    er = cleaned[:, :, 0].astype(np.int16)
    eg = cleaned[:, :, 1].astype(np.int16)
    eb = cleaned[:, :, 2].astype(np.int16)
    magenta_spill = edge_mask & (er > eg + 20) & (eb > eg + 20)
    if np.any(magenta_spill):
        avg_rb = np.clip((er + eb) // 2, 0, 255)
        suppressed = np.minimum(avg_rb, eg + 8)
        cleaned[magenta_spill, 0] = suppressed[magenta_spill].astype(np.uint8)
        cleaned[magenta_spill, 2] = suppressed[magenta_spill].astype(np.uint8)

    close_k = np.ones((7, 7), np.uint8)
    closed = cv2.morphologyEx(fg_mask, cv2.MORPH_CLOSE, close_k)

    num_labels, labels, stats, centroids = cv2.connectedComponentsWithStats(closed, connectivity=8)
    min_area = int(0.015 * w * h)
    valid_ids = [
        idx for idx in range(1, num_labels) if int(stats[idx, cv2.CC_STAT_AREA]) >= min_area
    ]
    if len(valid_ids) != 4:
        raise ValueError(f"Expected 4 sprite blobs (>= {min_area}px), found {len(valid_ids)}")

    valid_ids.sort(key=lambda idx: float(centroids[idx][1]))
    top_row = sorted(valid_ids[:2], key=lambda idx: float(centroids[idx][0]))
    bot_row = sorted(valid_ids[2:], key=lambda idx: float(centroids[idx][0]))
    ordered_ids = top_row + bot_row

    blobs: List[Tuple[np.ndarray, Tuple[int, int, int, int]]] = []
    for idx in ordered_ids:
        comp_fg = (labels == idx) & (cleaned[:, :, 3] > 0)
        ys, xs = np.where(comp_fg)
        if len(xs) == 0 or len(ys) == 0:
            raise ValueError("Empty foreground component after mask intersection")
        x0, x1 = int(xs.min()), int(xs.max()) + 1
        y0, y1 = int(ys.min()), int(ys.max()) + 1
        crop = cleaned[y0:y1, x0:x1].copy()
        crop[~comp_fg[y0:y1, x0:x1], 3] = 0
        blobs.append((crop, (x0, y0, x1, y1)))
    return cleaned, blobs


def _make_gif_frame(cell: Image.Image, cell_size: int) -> Image.Image:
    bg_color = (30, 34, 40, 255)  # #1e2228 dark street-grey
    frame_bg = Image.new("RGBA", (cell_size, cell_size), bg_color)
    frame_bg.paste(cell, (0, 0), cell)
    return frame_bg.resize((cell_size * 4, cell_size * 4), Image.Resampling.NEAREST).convert("RGB")


def repack_foot_locked(
    blobs: List[Tuple[np.ndarray, Tuple[int, int, int, int]]],
    cell_size: int = 64,
    is_character: bool = False,
) -> Tuple[Image.Image, List[Image.Image], List[Image.Image]]:
    """Uniformly scale 4 blobs with NEAREST, foot-lock to cell_size - 2, and build strip + cells."""
    max_w = max(b[0].shape[1] for b in blobs)
    max_h = max(b[0].shape[0] for b in blobs)
    avail_w = max(4, cell_size - 4)
    avail_h = max(4, cell_size - 6)
    scale = min(avail_w / max(1, max_w), avail_h / max(1, max_h))

    strip = Image.new("RGBA", (cell_size * 4, cell_size), (0, 0, 0, 0))
    cells: List[Image.Image] = []
    gif_frames: List[Image.Image] = []

    for i, (crop_arr, _) in enumerate(blobs):
        ch, cw = crop_arr.shape[:2]
        nw = max(1, int(round(cw * scale)))
        nh = max(1, int(round(ch * scale)))
        pil_crop = Image.fromarray(crop_arr, "RGBA")
        resized = pil_crop.resize((nw, nh), Image.Resampling.NEAREST)
        r_arr = np.array(resized, dtype=np.uint8)
        r_arr[:, :, 3] = np.where(r_arr[:, :, 3] >= 128, 255, 0).astype(np.uint8)
        opaque = r_arr[:, :, 3] > 0
        ys, xs = np.where(opaque)
        if len(xs) == 0:
            cell = Image.new("RGBA", (cell_size, cell_size), (0, 0, 0, 0))
            cells.append(cell)
            gif_frames.append(_make_gif_frame(cell, cell_size))
            continue

        lowest_y = int(ys.max())
        if is_character:
            torso_top = int(nh * 0.30)
            torso_bot = max(torso_top + 1, int(nh * 0.70))
            band_xs = xs[(ys >= torso_top) & (ys <= torso_bot)]
            cx_com = float(np.mean(band_xs if len(band_xs) > 0 else xs))
        else:
            foot_band_y = max(0, lowest_y - max(1, int(nh * 0.20)))
            foot_xs = xs[ys >= foot_band_y]
            cx_com = float(np.mean(foot_xs if len(foot_xs) > 0 else xs))

        dest_x = int(round((cell_size // 2) - cx_com))
        dest_x = max(0, min(cell_size - nw, dest_x))
        dest_y = (cell_size - 2) - lowest_y

        cell = Image.new("RGBA", (cell_size, cell_size), (0, 0, 0, 0))
        fg_img = Image.fromarray(r_arr, "RGBA")
        cell.paste(fg_img, (dest_x, dest_y), fg_img)
        strip.paste(cell, (i * cell_size, 0), cell)
        cells.append(cell)
        gif_frames.append(_make_gif_frame(cell, cell_size))

    return strip, gif_frames, cells


def _build_mirrored_outputs(
    cells: List[Image.Image],
    out_dir: Path,
    cell_size: int,
) -> Tuple[Path, Path]:
    strip_left = Image.new("RGBA", (cell_size * 4, cell_size), (0, 0, 0, 0))
    gif_left: List[Image.Image] = []
    for i, cell in enumerate(cells):
        flipped = cell.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        strip_left.paste(flipped, (i * cell_size, 0), flipped)
        gif_left.append(_make_gif_frame(flipped, cell_size))

    strip_left_path = out_dir / "strip_4x1_left.png"
    strip_left.save(strip_left_path, "PNG")
    gif_left_path = out_dir / "preview_4x_left.gif"
    gif_left[0].save(
        gif_left_path,
        save_all=True,
        append_images=gif_left[1:],
        duration=167,
        loop=0,
        disposal=2,
    )
    return strip_left_path, gif_left_path


def _build_qa_contact_sheet(cells: List[Image.Image], out_dir: Path, cell_size: int) -> Path:
    """Create 4x nearest-neighbor labeled F1..F4 contact sheet on #1e2228 for :8001 image QA."""
    scale = 4
    fw = cell_size * scale
    pad = 12
    gap = 12
    label_h = 24
    w = pad * 2 + fw * 4 + gap * 3
    h = pad * 2 + fw + label_h
    sheet = Image.new("RGB", (w, h), (30, 34, 40))
    draw = ImageDraw.Draw(sheet)

    for i, cell in enumerate(cells[:4]):
        x0 = pad + i * (fw + gap)
        up = cell.resize((fw, fw), Image.Resampling.NEAREST)
        sheet.paste(up, (x0, pad), up)
        draw.rectangle([x0 - 1, pad - 1, x0 + fw, pad + fw], outline=(55, 65, 81), width=1)
        draw.text((x0 + fw // 2 - 8, pad + fw + 6), f"F{i + 1}", fill=(229, 231, 235))

    contact_path = out_dir / "qa_contact_sheet.png"
    sheet.save(contact_path, "PNG")
    return contact_path


def _build_compare_vs_pack(
    frame0: Image.Image,
    target: str,
    out_dir: Path,
    cell_size: int,
) -> Optional[Path]:
    pack_ref = TARGET_PRESETS[target].get("pack_ref")
    if not pack_ref:
        return None
    pack_sheet = PACK_CHARS_DIR / pack_ref / "sheet.png"
    if not pack_sheet.is_file():
        return None

    pack_im = Image.open(pack_sheet).convert("RGBA")
    pack_frame0 = pack_im.crop((0, 0, 32, 32))
    disp_h = cell_size * 4
    new_up = frame0.resize((disp_h, disp_h), Image.Resampling.NEAREST)
    pack_up = pack_frame0.resize((disp_h, disp_h), Image.Resampling.NEAREST)

    pad = 16
    gap = 16
    canvas = Image.new("RGBA", (pad * 2 + disp_h * 2 + gap, pad * 2 + disp_h), (30, 34, 40, 255))
    canvas.paste(new_up, (pad, pad), new_up)
    canvas.paste(pack_up, (pad + disp_h + gap, pad), pack_up)
    cmp_path = out_dir / "compare_vs_pack.png"
    canvas.save(cmp_path, "PNG")
    return cmp_path


def save_outputs(
    out_dir: Path,
    raw_path: Path,
    strip: Image.Image,
    gif_frames: List[Image.Image],
    cells: List[Image.Image],
    target: str,
    direction: str,
    cell_size: int,
) -> Dict[str, Optional[Path]]:
    out_dir.mkdir(parents=True, exist_ok=True)
    raw_dst = out_dir / "raw_2x2.png"
    if raw_path.resolve() != raw_dst.resolve():
        shutil.copy2(raw_path, raw_dst)
    strip_path = out_dir / "strip_4x1.png"
    strip.save(strip_path, "PNG")

    gif_path = out_dir / "preview_4x.gif"
    gif_frames[0].save(
        gif_path,
        save_all=True,
        append_images=gif_frames[1:],
        duration=167,
        loop=0,
        disposal=2,
    )

    contact_path = _build_qa_contact_sheet(cells, out_dir, cell_size)
    strip_left_path: Optional[Path] = None
    gif_left_path: Optional[Path] = None
    if target in CHARACTER_TARGETS and direction == "right":
        strip_left_path, gif_left_path = _build_mirrored_outputs(cells, out_dir, cell_size)

    cmp_path = _build_compare_vs_pack(cells[0], target, out_dir, cell_size) if target in CHARACTER_TARGETS else None
    return {
        "strip": strip_path,
        "gif": gif_path,
        "contact": contact_path,
        "strip_left": strip_left_path,
        "gif_left": gif_left_path,
        "compare": cmp_path,
    }


def run_contact_qa(
    contact_path: Path,
    target: str,
    action: str,
    direction: str,
    cell_size: int,
) -> Tuple[bool, Dict[str, Any], bool]:
    """Send labeled F1..F4 contact sheet PNG to :8001. Returns (passed, data, is_api_error)."""
    is_char = target in CHARACTER_TARGETS
    if is_char:
        schema = (
            '{"identity_consistency": int, "animation_fluidity": int, "clean_edges": int, '
            '"single_subject_per_frame": int, "consistent_facing": int, "anatomy_and_readability": int, '
            '"verdict": "PASS"|"FAIL", "reason": string}'
        )
        extra = (
            f"(5) consistent_facing: ALL 4 frames (F1-F4) face strictly {direction} — fail immediately (score 1) if this looks like a turnaround; "
            f"(6) anatomy_and_readability: intact head/torso/two legs with readable silhouette at {cell_size}x{cell_size}. "
            "Set verdict='PASS' only if all 6 scores >= 4."
        )
        keys = (
            "identity_consistency",
            "animation_fluidity",
            "clean_edges",
            "single_subject_per_frame",
            "consistent_facing",
            "anatomy_and_readability",
        )
    else:
        schema = (
            '{"identity_consistency": int, "animation_fluidity": int, "clean_edges": int, '
            '"single_subject_per_frame": int, "verdict": "PASS"|"FAIL", "reason": string}'
        )
        extra = "Set verdict='PASS' only if all 4 scores >= 4."
        keys = ("identity_consistency", "animation_fluidity", "clean_edges", "single_subject_per_frame")

    prompt = (
        f"Inspect this labeled 4-frame contact sheet (F1, F2, F3, F4 left-to-right at 4x scale) for '{TARGET_PRESETS[target]['name']}' ({action}). "
        f"Return ONLY JSON: {schema}. "
        "Score each criterion 1-5: "
        "(1) identity_consistency: same character/prop design, colors, and proportions across F1-F4; "
        "(2) animation_fluidity: distinct leg/arm stride or flame progression across F1->F4 (no frozen duplicates); "
        "(3) clean_edges: zero magenta/pink alpha halos or trapped interior pink pixels inside arm/torso gaps, no cropped limbs, no grid lines; "
        "(4) single_subject_per_frame: strictly 1 sprite per F1-F4 panel, zero mini-grids; "
        f"{extra}"
    )
    try:
        contact_im = Image.open(contact_path).convert("RGB")
        compact_w = max(64, contact_im.width // 2)
        compact_h = max(32, contact_im.height // 2)
        compact_jpg = contact_path.with_name("qa_contact_2x.jpg")
        contact_im.resize((compact_w, compact_h), Image.Resampling.NEAREST).save(
            compact_jpg, "JPEG", quality=85, optimize=True
        )
        raw = tailscale_apis.gemini_chat(prompt, media_path=compact_jpg, model="gemini-4-hydrogen", timeout=60.0)
    except Exception as exc:
        return False, {"verdict": "ERROR", "reason": str(exc)[:180]}, True

    start, end = raw.find("{"), raw.rfind("}")
    if start >= 0 and end > start:
        data = json.loads(raw[start : end + 1])
        passed = str(data.get("verdict", "")).upper() == "PASS" and all(int(data.get(k, 0)) >= 4 for k in keys)
        return passed, data, False
    return False, {"verdict": "ERROR", "reason": raw[:180]}, True


def _install_to_custom(strip_path: Path, name: str, cell_size: int) -> Tuple[Path, Path]:
    CUSTOM_TEX_DIR.mkdir(parents=True, exist_ok=True)
    sheet_dst = CUSTOM_TEX_DIR / f"{name}_sheet.png"
    shutil.copy2(strip_path, sheet_dst)

    tres_dst = CUSTOM_TEX_DIR / f"{name}_spriteframes.tres"
    lines = [
        '[gd_resource type="SpriteFrames" load_steps=6 format=3]',
        "",
        f'[ext_resource type="Texture2D" path="{sheet_dst.name}" id="1"]',
        "",
    ]
    for i in range(4):
        lines.extend([
            f'[sub_resource type="AtlasTexture" id="at_{i}"]',
            'atlas = ExtResource("1")',
            f"region = Rect2({i * cell_size}, 0, {cell_size}, {cell_size})",
            "",
        ])
    frames_block = ", ".join(f'{{"duration": 1.0, "texture": SubResource("at_{i}")}}' for i in range(4))
    lines.extend([
        "[resource]",
        "animations = [{",
        f'"frames": [{frames_block}],',
        '"loop": true,',
        '"name": &"default",',
        '"speed": 6.0',
        "}]",
    ])
    tres_dst.write_text("\n".join(lines) + "\n", encoding="utf-8")
    return sheet_dst, tres_dst


def _synthesize_mock_2x2(path: Path, size: int = 512) -> Path:
    im = Image.new("RGB", (size, size), (255, 0, 255))
    draw = ImageDraw.Draw(im)
    centers = [(128, 128), (384, 128), (128, 384), (384, 384)]
    offsets = [(0, 0), (8, -6), (0, -10), (-8, -4)]
    for (cx, cy), (dx, dy) in zip(centers, offsets):
        x, y = cx + dx, cy + dy
        draw.rectangle([x - 30, y - 50, x + 30, y + 30], fill=(70, 95, 75), outline=(20, 20, 20), width=4)
        draw.ellipse([x - 22, y - 82, x + 22, y - 40], fill=(180, 140, 110), outline=(20, 20, 20), width=4)
        # Bent arm creating an enclosed #FF00FF magenta pocket between arm and torso
        draw.line([(x - 28, y - 40), (x - 58, y - 15), (x - 28, y + 10)], fill=(45, 55, 50), width=10)
        draw.rectangle([x - 28, y + 30, x - 6, y + 70], fill=(50, 45, 40))
        draw.rectangle([x + 6, y + 30, x + 28, y + 70], fill=(50, 45, 40))
    path.parent.mkdir(parents=True, exist_ok=True)
    im.save(path, "PNG")
    return path


def _run_dry_run(target: str, direction: str, cell_size: int) -> int:
    out_dir = OUT_BASE / f"dry_run_{target}"
    mock_raw = _synthesize_mock_2x2(out_dir / "raw_2x2.png")
    _, blobs = chroma_strip_and_slice(mock_raw)
    strip, gif_frames, cells = repack_foot_locked(
        blobs, cell_size=cell_size, is_character=(target in CHARACTER_TARGETS)
    )
    outputs = save_outputs(out_dir, mock_raw, strip, gif_frames, cells, target, direction, cell_size)

    assert strip.size == (cell_size * 4, cell_size), f"Unexpected strip size: {strip.size}"
    assert outputs["contact"] and outputs["contact"].is_file(), "Missing qa_contact_sheet.png"
    arr = np.array(strip, dtype=np.uint8)
    for i in range(4):
        cell = arr[:, i * cell_size : (i + 1) * cell_size, :]
        assert np.any(cell[:, :, 3] > 0), f"Frame {i} is empty"
        magenta = (cell[:, :, 3] > 0) & (cell[:, :, 0] > 180) & (cell[:, :, 2] > 180) & (cell[:, :, 1] < 100)
        assert not np.any(magenta), f"Frame {i} has residual or interior magenta pixels"

    if target in CHARACTER_TARGETS and direction == "right":
        assert outputs["strip_left"] and outputs["strip_left"].is_file(), "Missing strip_4x1_left.png"
        assert outputs["gif_left"] and outputs["gif_left"].is_file(), "Missing preview_4x_left.gif"
        assert outputs["compare"] and outputs["compare"].is_file(), "Missing compare_vs_pack.png"

    print(
        json.dumps(
            {
                "dry_run": True,
                "target": target,
                "dir": direction,
                "size": list(strip.size),
                "frames": 4,
                "outputs": {k: str(v) if v else None for k, v in outputs.items()},
            },
            indent=2,
        )
    )
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="Experimental 1-image 2x2 sprite-sheet generator & OpenCV repacker.")
    parser.add_argument("--target", choices=["hero", "zombie", "npc", "boss", "prop"], default="prop")
    parser.add_argument("--dir", dest="direction", choices=["right", "down", "up"], default="right")
    parser.add_argument("--action", choices=["walk", "attack", "idle"], default="walk")
    parser.add_argument("--cell-size", type=int, choices=[32, 64], default=None)
    parser.add_argument("--max-retries", type=int, default=3)
    parser.add_argument("--skip-qa", action="store_true")
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--install", action="store_true")
    args = parser.parse_args()

    cell_size = args.cell_size if args.cell_size is not None else (64 if args.target in ("boss", "prop") else 32)
    if args.dry_run:
        return _run_dry_run(args.target, args.direction, cell_size)

    try:
        health = tailscale_apis.check_health(timeout=5.0)
    except Exception as exc:
        print(f"[gen_sheet_2x2] Tailscale AI host unavailable: {exc}", file=sys.stderr)
        return 2
    if not health.get("services", {}).get("flow_agent", {}).get("ok"):
        print(f"[gen_sheet_2x2] Flow-Agent (:8080) unreachable: {health}", file=sys.stderr)
        return 2
    if not args.skip_qa and not health.get("services", {}).get("free_gemini", {}).get("ok"):
        print("[gen_sheet_2x2] Free-Gemini-API (:8001) unreachable; pass --skip-qa to bypass.", file=sys.stderr)
        return 2

    preset = TARGET_PRESETS[args.target]
    out_dir = OUT_BASE / f"{args.target}_{args.action}_{args.direction}_{cell_size}"
    out_dir.mkdir(parents=True, exist_ok=True)
    base_prompt = build_prompt(args.target, args.action, args.direction)
    is_char = args.target in CHARACTER_TARGETS
    qa_api_errors = 0

    for attempt in range(1, args.max_retries + 1):
        prompt = base_prompt if attempt == 1 else f"{base_prompt} (Fresh distinct 4-frame pose sequence, pass {attempt}.)"
        raw_attempt = out_dir / f"raw_2x2.attempt{attempt}.png"
        print(
            f"[gen_sheet_2x2] Attempt {attempt}/{args.max_retries}: generating 2x2 "
            f"{args.target}/{args.action} dir={args.direction} ({cell_size}px)...",
            flush=True,
        )
        tailscale_apis.generate_image(prompt, raw_attempt, aspect="square", model="NARWHAL")

        dup_reason = _check_and_record_hash(raw_attempt, f"{args.target}_{args.action}_{args.direction}_a{attempt}")
        if dup_reason:
            print(
                f"[gen_sheet_2x2] Stale/cached image detected ({dup_reason}); cooling down 20s and retrying...",
                file=sys.stderr,
                flush=True,
            )
            time.sleep(20.0)
            continue

        try:
            _, blobs = chroma_strip_and_slice(raw_attempt)
        except ValueError as exc:
            print(f"[gen_sheet_2x2] Rejected attempt {attempt} at slicing: {exc}", file=sys.stderr)
            continue

        strip, gif_frames, cells = repack_foot_locked(blobs, cell_size=cell_size, is_character=is_char)
        outputs = save_outputs(out_dir, raw_attempt, strip, gif_frames, cells, args.target, args.direction, cell_size)

        if args.skip_qa:
            qa = {"verdict": "SKIPPED", "reason": "--skip-qa"}
            (out_dir / "qa_result.json").write_text(json.dumps(qa, indent=2), encoding="utf-8")
            print(f"[gen_sheet_2x2] Saved {outputs['strip']} (QA skipped)")
            if args.install and outputs["strip"]:
                s_dst, t_dst = _install_to_custom(
                    outputs["strip"], f"{preset['name']}_{args.action}_{args.direction}", cell_size
                )
                print(f"[gen_sheet_2x2] Installed {s_dst} and {t_dst}")
            return 0

        passed, qa, is_api_err = run_contact_qa(outputs["contact"], args.target, args.action, args.direction, cell_size)
        (out_dir / "qa_result.json").write_text(json.dumps(qa, indent=2), encoding="utf-8")
        print(f"[gen_sheet_2x2] Attempt {attempt} QA: {qa}", flush=True)
        if passed:
            if args.install and outputs["strip"]:
                s_dst, t_dst = _install_to_custom(
                    outputs["strip"], f"{preset['name']}_{args.action}_{args.direction}", cell_size
                )
                print(f"[gen_sheet_2x2] Installed {s_dst} and {t_dst}")
            return 0
        if is_api_err:
            qa_api_errors += 1
            if qa_api_errors >= 2:
                print("[gen_sheet_2x2] Stopping early after 2 consecutive :8001 QA API errors.", file=sys.stderr)
                return 1

    print(f"[gen_sheet_2x2] Failed after {args.max_retries} attempts", file=sys.stderr)
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
