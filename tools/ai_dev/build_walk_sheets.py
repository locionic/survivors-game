#!/usr/bin/env python3
"""Build clean 4-frame 256x64 walk sprite sheets from existing 64x64 character/zombie PNGs."""

from __future__ import annotations

from pathlib import Path
from PIL import Image

REPO_ROOT = Path(__file__).resolve().parents[2]
TEX_DIR = REPO_ROOT / "assets" / "textures"

TARGETS = [
    "hero_survivor",
    "hero_ranger",
    "hero_pyro",
    "hero_knight",
    "zombie_walker",
    "zombie_runner",
    "zombie_bloater",
    "zombie_spitter",
]


def make_walk_sheet(src_path: Path, dst_path: Path) -> None:
    im = Image.open(src_path).convert("RGBA")
    w, h = im.size
    bbox = im.getbbox()
    if not bbox:
        return
    bx0, by0, bx1, by1 = bbox
    char_h = by1 - by0
    split_y = by0 + int(char_h * 0.72)  # Lower ~28% is legs/boots
    mid_x = (bx0 + bx1) // 2

    upper = im.crop((0, 0, w, min(h, split_y + 2)))
    leg_top = max(0, split_y - 2)
    left_leg = im.crop((0, leg_top, mid_x, h))
    right_leg = im.crop((mid_x, leg_top, w, h))

    # 4-frame cycle: (torso_dy, left_leg_dx, left_leg_dy, right_leg_dx, right_leg_dy)
    frames = [
        (0, -2, -1, 2, 0),   # Frame 0: left stride back, right stride forward
        (-1, 0, -2, 0, -1),  # Frame 1: passing (left foot lifted)
        (0, 2, 0, -2, -1),   # Frame 2: left stride forward, right stride back
        (-1, 0, -1, 0, -2),  # Frame 3: passing (right foot lifted)
    ]

    sheet = Image.new("RGBA", (w * 4, h), (0, 0, 0, 0))
    for i, (tdy, ldx, ldy, rdx, rdy) in enumerate(frames):
        cell = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        cell.paste(left_leg, (ldx, leg_top + ldy), left_leg)
        cell.paste(right_leg, (mid_x + rdx, leg_top + rdy), right_leg)
        cell.paste(upper, (0, tdy), upper)
        sheet.paste(cell, (i * w, 0), cell)

    sheet.save(dst_path, "PNG")


def main() -> None:
    for name in TARGETS:
        src = TEX_DIR / f"{name}.png"
        dst = TEX_DIR / f"{name}_sheet.png"
        if src.is_file():
            make_walk_sheet(src, dst)
            print(f"Built {dst.name} ({dst.stat().st_size // 1024} KB)")


if __name__ == "__main__":
    main()
