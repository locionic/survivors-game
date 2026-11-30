#!/usr/bin/env python3
"""Build deterministic, on-model 4-frame 256x64 walk and action sprite sheets from base PNGs."""

from __future__ import annotations

from pathlib import Path
from typing import Tuple
from PIL import Image

REPO_ROOT = Path(__file__).resolve().parents[2]
TEX_DIR = REPO_ROOT / "assets" / "textures"
PREVIEW_DIR = REPO_ROOT / "tools" / "ai_dev" / "out"

HERO_TARGETS = {
    "hero_survivor": 1,
    "hero_ranger": 1,
    "hero_pyro": 1,
    "hero_knight": 1,
}

ZOMBIE_TARGETS = {
    "zombie_walker": -1,
    "zombie_runner": 1,
    "zombie_bloater": -1,
    "zombie_spitter": -1,
}

TARGETS = list(HERO_TARGETS.keys()) + list(ZOMBIE_TARGETS.keys())


def _split_3_bands(im: Image.Image) -> Tuple[Tuple[Image.Image, int], Tuple[Image.Image, int], Tuple[Image.Image, int], Tuple[int, int, int, int]]:
    """Split a 64x64 sprite into head (~32%), torso (~36%), and legs (~32%) bands."""
    w, h = im.size
    bbox = im.getbbox() or (0, 0, w, h)
    bx0, by0, bx1, by1 = bbox
    char_h = max(3, by1 - by0)
    head_end = by0 + max(1, int(round(char_h * 0.32)))
    torso_end = head_end + max(1, int(round(char_h * 0.36)))

    head = im.crop((0, 0, w, head_end))
    torso = im.crop((0, head_end, w, torso_end))
    legs = im.crop((0, torso_end, w, h))
    return (head, 0), (torso, head_end), (legs, torso_end), bbox


def _compose_bands(
    size: Tuple[int, int],
    head_band: Tuple[Image.Image, int],
    head_off: Tuple[int, int],
    torso_band: Tuple[Image.Image, int],
    torso_off: Tuple[int, int],
    legs_band: Tuple[Image.Image, int],
    legs_off: Tuple[int, int],
) -> Image.Image:
    """Paste legs, torso, and head onto a transparent cell using pixel-exact coordinates."""
    cell = Image.new("RGBA", size, (0, 0, 0, 0))
    for (band, base_y), (dx, dy) in ((legs_band, legs_off), (torso_band, torso_off), (head_band, head_off)):
        cell.paste(band, (dx, base_y + dy), band)
    return cell


def _draw_crescent_smear(
    cell: Image.Image,
    bbox: Tuple[int, int, int, int],
    facing: int,
    short: bool = False,
    alpha: int = 235,
) -> None:
    """Draw a crisp 2px pixel-art crescent smear along the front strike edge."""
    w, h = cell.size
    bx0, by0, bx1, by1 = bbox
    char_h = max(8, by1 - by0)
    cx = (bx1 - 2) if facing >= 0 else (bx0 + 1)
    cy = by0 + int(char_h * 0.44)
    rx = 7 if not short else 5
    ry = max(8, int(char_h * (0.30 if not short else 0.21)))

    px = cell.load()
    core_col = (255, 248, 220, alpha)
    rim_col = (186, 230, 253, max(40, int(alpha * 0.72)))

    steps = 16 if not short else 11
    start_i = 0 if not short else 2
    end_i = steps - (0 if not short else 2)
    for i in range(start_i, end_i + 1):
        t = (i / float(steps)) * 2.0 - 1.0  # -1..1 top to bottom
        y = int(round(cy + t * ry))
        curve = 1.0 - (t * t)
        x_front = int(round(cx + facing * (2 + curve * rx)))
        for thickness, col in ((0, core_col), (-facing, rim_col)):
            xx = x_front + thickness
            if 0 <= xx < w and 0 <= y < h:
                px[xx, y] = col
            if not short and 0 <= xx < w and 0 <= y + 1 < h:
                px[xx, y + 1] = rim_col


def _tint_crimson_white(cell: Image.Image, blend: float = 0.68) -> Image.Image:
    """Tint non-transparent pixels toward high-contrast pale crimson-white."""
    out = cell.copy()
    px = out.load()
    w, h = out.size
    tr, tg, tb = 255, 214, 218
    inv = 1.0 - blend
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a > 0:
                px[x, y] = (
                    int(r * inv + tr * blend),
                    int(g * inv + tg * blend),
                    int(b * inv + tb * blend),
                    a,
                )
    return out


def _draw_impact_flecks(cell: Image.Image, bbox: Tuple[int, int, int, int], back_dir: int) -> None:
    """Draw 4 crisp dark-red impact pixel flecks off the trailing shoulder."""
    w, h = cell.size
    bx0, by0, bx1, by1 = bbox
    char_h = max(8, by1 - by0)
    sx = (bx1 - 2) if back_dir >= 0 else (bx0 + 1)
    sy = by0 + int(char_h * 0.34)
    flecks = [
        (sx + back_dir * 3, sy - 3, (185, 24, 30, 255)),
        (sx + back_dir * 5, sy - 1, (220, 45, 45, 240)),
        (sx + back_dir * 4, sy + 2, (150, 18, 24, 255)),
        (sx + back_dir * 6, sy + 4, (205, 36, 40, 220)),
    ]
    px = cell.load()
    for x, y, col in flecks:
        if 0 <= x < w and 0 <= y < h:
            px[x, y] = col


def _save_sheet(sheet: Image.Image, dst_path: Path) -> None:
    assert sheet.size == (256, 64), f"Expected 256x64, got {sheet.size}"
    PREVIEW_DIR.mkdir(parents=True, exist_ok=True)
    sheet.save(PREVIEW_DIR / dst_path.name, "PNG")
    sheet.save(dst_path, "PNG")


def make_walk_sheet(src_path: Path, dst_path: Path) -> None:
    im = Image.open(src_path).convert("RGBA")
    w, h = im.size
    bbox = im.getbbox()
    if not bbox:
        return
    bx0, by0, bx1, by1 = bbox
    char_h = by1 - by0
    split_y = by0 + int(char_h * 0.68)  # Lower ~32% is legs/boots
    mid_x = (bx0 + bx1) // 2

    upper = im.crop((0, 0, w, min(h, split_y + 4)))
    leg_top = max(0, split_y - 4)
    left_leg = im.crop((0, leg_top, mid_x, h))
    right_leg = im.crop((mid_x, leg_top, w, h))

    # 4-frame cycle with clear, readable stride: (torso_dx, torso_dy, left_leg_dx, left_leg_dy, right_leg_dx, right_leg_dy)
    frames = [
        (-1, 0, -5, -1, 5, 0),   # Frame 0: wide stride A
        (0, -2, -1, -4, 1, 0),   # Frame 1: passing left foot lifted
        (1, 0, 5, 0, -5, -1),    # Frame 2: wide stride B
        (0, -2, 1, 0, -1, -4),   # Frame 3: passing right foot lifted
    ]

    sheet = Image.new("RGBA", (w * 4, h), (0, 0, 0, 0))
    for i, (tdx, tdy, ldx, ldy, rdx, rdy) in enumerate(frames):
        cell = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        cell.paste(left_leg, (ldx, leg_top + ldy), left_leg)
        cell.paste(right_leg, (mid_x + rdx, leg_top + rdy), right_leg)
        cell.paste(upper, (tdx, tdy), upper)
        sheet.paste(cell, (i * w, 0), cell)

    _save_sheet(sheet, dst_path)


def make_melee_sheet(src_path: Path, dst_path: Path, facing: int = 1) -> None:
    im = Image.open(src_path).convert("RGBA")
    w, h = im.size
    head, torso, legs, bbox = _split_3_bands(im)

    # (head_dx, head_dy, torso_dx, torso_dy, smear_mode)
    poses = [
        (-3 * facing, 1, -2 * facing, 1, "none"),     # Frame 0: Wind-up
        (4 * facing, 0, 3 * facing, 0, "peak"),       # Frame 1: Cleave Peak
        (2 * facing, 0, 2 * facing, 0, "follow"),     # Frame 2: Follow-Through
        (1 * facing, 0, 1 * facing, 0, "none"),       # Frame 3: Recovery
    ]

    sheet = Image.new("RGBA", (w * 4, h), (0, 0, 0, 0))
    for i, (hdx, hdy, tdx, tdy, smear) in enumerate(poses):
        cell = _compose_bands((w, h), head, (hdx, hdy), torso, (tdx, tdy), legs, (0, 0))
        if smear == "peak":
            _draw_crescent_smear(cell, bbox, facing, short=False, alpha=235)
        elif smear == "follow":
            _draw_crescent_smear(cell, bbox, facing, short=True, alpha=135)
        sheet.paste(cell, (i * w, 0), cell)

    _save_sheet(sheet, dst_path)


def make_loot_sheet(src_path: Path, dst_path: Path, facing: int = 1) -> None:
    im = Image.open(src_path).convert("RGBA")
    w, h = im.size
    head, torso, legs, _ = _split_3_bands(im)

    # Crouched rummaging cycle: knees compressed 3-4px down, alternating 1px shoulder shift on 1 & 3
    poses = [
        (0, 3, 0, 3, 0, 1),                # Frame 0: crouched
        (1 * facing, 4, 1 * facing, 4, 0, 1),   # Frame 1: reach forward
        (0, 3, 0, 3, 0, 1),                # Frame 2: crouched
        (-1 * facing, 4, -1 * facing, 3, 0, 1), # Frame 3: pull back
    ]

    sheet = Image.new("RGBA", (w * 4, h), (0, 0, 0, 0))
    for i, (hdx, hdy, tdx, tdy, ldx, ldy) in enumerate(poses):
        cell = _compose_bands((w, h), head, (hdx, hdy), torso, (tdx, tdy), legs, (ldx, ldy))
        sheet.paste(cell, (i * w, 0), cell)

    _save_sheet(sheet, dst_path)


def make_hit_sheet(src_path: Path, dst_path: Path, facing: int = -1) -> None:
    im = Image.open(src_path).convert("RGBA")
    w, h = im.size
    head, torso, legs, bbox = _split_3_bands(im)
    back = -facing

    # (head_dx, head_dy, torso_dx, torso_dy, flash, flecks)
    poses = [
        (3 * back, 0, 2 * back, 0, True, False),    # Frame 0: Impact Flash
        (4 * back, 1, 3 * back, 1, False, True),    # Frame 1: Snap-Back
        (2 * back, 1, 1 * back, 0, False, False),   # Frame 2: Stagger
        (1 * facing, 0, 1 * facing, 0, False, False),  # Frame 3: Recover
    ]

    sheet = Image.new("RGBA", (w * 4, h), (0, 0, 0, 0))
    for i, (hdx, hdy, tdx, tdy, flash, flecks) in enumerate(poses):
        cell = _compose_bands((w, h), head, (hdx, hdy), torso, (tdx, tdy), legs, (0, 0))
        if flash:
            cell = _tint_crimson_white(cell)
        if flecks:
            _draw_impact_flecks(cell, bbox, back)
        sheet.paste(cell, (i * w, 0), cell)

    _save_sheet(sheet, dst_path)


def main() -> None:
    for name in TARGETS:
        src = TEX_DIR / f"{name}.png"
        if not src.is_file():
            continue
        dst = TEX_DIR / f"{name}_sheet.png"
        make_walk_sheet(src, dst)
        print(f"Built {dst.name} ({dst.stat().st_size // 1024} KB)")

    for name, facing in HERO_TARGETS.items():
        src = TEX_DIR / f"{name}.png"
        if not src.is_file():
            continue
        melee_dst = TEX_DIR / f"{name}_melee_sheet.png"
        make_melee_sheet(src, melee_dst, facing=facing)
        print(f"Built {melee_dst.name} ({melee_dst.stat().st_size // 1024} KB)")
        loot_dst = TEX_DIR / f"{name}_loot_sheet.png"
        make_loot_sheet(src, loot_dst, facing=facing)
        print(f"Built {loot_dst.name} ({loot_dst.stat().st_size // 1024} KB)")

    for name, facing in ZOMBIE_TARGETS.items():
        src = TEX_DIR / f"{name}.png"
        if not src.is_file():
            continue
        hit_dst = TEX_DIR / f"{name}_hit_sheet.png"
        make_hit_sheet(src, hit_dst, facing=facing)
        print(f"Built {hit_dst.name} ({hit_dst.stat().st_size // 1024} KB)")


if __name__ == "__main__":
    main()
