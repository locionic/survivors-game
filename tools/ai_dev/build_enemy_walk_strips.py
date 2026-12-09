#!/usr/bin/env python3
"""Build on-model 4-frame walk-cycle strips (64x64 and 128x128) and SpriteFrames .tres files."""

from __future__ import annotations

from pathlib import Path
from typing import Dict, List, Tuple

import numpy as np
from PIL import Image

REPO_ROOT = Path(__file__).resolve().parents[2]
TEX_DIR = REPO_ROOT / "assets" / "textures"
CUSTOM_DIR = TEX_DIR / "custom"

OUTLINE_RGBA = (17, 19, 24, 255)  # #111318

# (tdx, tdy, ldx, ldy, rdx, rdy, dim_side) in 64px units (scaled by cell_size // 64)
# Contact -> Passing L -> Contact B -> Passing R (grounded feet + 1px torso bob)
GAIT_PROFILES: Dict[str, List[Tuple[int, int, int, int, int, int, str]]] = {
    "zombie_screamer": [
        (-1, 0, -3, -1, 3, 0, "left"),
        (0, -1, -1, -2, 1, 0, "left"),
        (1, 0, 3, 0, -3, -1, "right"),
        (0, -1, 1, 0, -1, -2, "right"),
    ],
    "zombie_spitter": [
        (-1, 0, -3, 0, 2, -1, "right"),
        (0, -1, -1, -2, 0, 0, "left"),
        (1, 0, 2, -1, -3, 0, "left"),
        (0, -1, 0, 0, -1, -2, "right"),
    ],
    "zombie_runner": [
        (-1, 0, -4, -1, 4, 0, "left"),
        (0, -1, -1, -3, 1, 0, "left"),
        (1, 0, 4, 0, -4, -1, "right"),
        (0, -1, 1, 0, -1, -3, "right"),
    ],
    "night_boss": [
        (-1, 0, -3, -1, 3, 0, "left"),
        (0, -1, -1, -2, 1, 0, "left"),
        (1, 0, 3, 0, -3, -1, "right"),
        (0, -1, 1, 0, -1, -2, "right"),
    ],
    "juggernaut_boss": [
        (-1, 0, -2, -1, 3, 0, "left"),
        (0, -1, -1, -2, 1, 0, "left"),
        (1, 0, 3, 0, -2, -1, "right"),
        (0, -1, 1, 0, -1, -2, "right"),
    ],
}

TARGETS: List[Dict[str, object]] = [
    {
        "id": "zombie_screamer",
        "src": TEX_DIR / "zombie_screamer.png",
        "strip": CUSTOM_DIR / "custom_zombie_screamer_walk_strip.png",
        "tres": CUSTOM_DIR / "zombie_screamer_spriteframes.tres",
        "dirs": ["right", "left", "down", "up"],
        "speed": 10.5,
    },
    {
        "id": "zombie_spitter",
        "src": TEX_DIR / "zombie_spitter.png",
        "strip": CUSTOM_DIR / "custom_zombie_spitter_walk_strip.png",
        "tres": CUSTOM_DIR / "zombie_spitter_spriteframes.tres",
        "dirs": ["right", "left", "down", "up"],
        "speed": 7.5,
    },
    {
        "id": "zombie_runner",
        "src": TEX_DIR / "zombie_runner.png",
        "strip": CUSTOM_DIR / "custom_zombie_runner_walk_strip.png",
        "tres": CUSTOM_DIR / "zombie_runner_spriteframes.tres",
        "dirs": ["right", "left", "down", "up"],
        "speed": 11.0,
    },
    {
        "id": "night_boss",
        "src": TEX_DIR / "night_boss.png",
        "strip": CUSTOM_DIR / "custom_night_boss_walk_strip.png",
        "tres": CUSTOM_DIR / "night_boss_spriteframes.tres",
        "dirs": ["right", "left"],
        "speed": 6.0,
    },
    {
        "id": "juggernaut_boss",
        "src": TEX_DIR / "juggernaut_boss.png",
        "strip": CUSTOM_DIR / "custom_juggernaut_boss_walk_strip.png",
        "tres": CUSTOM_DIR / "juggernaut_boss_spriteframes.tres",
        "dirs": ["right", "left"],
        "speed": 5.5,
    },
]


def _darken_limb(limb: Image.Image, factor: float = 0.85) -> Image.Image:
    arr = np.array(limb, dtype=np.float32)
    mask = arr[:, :, 3] > 20
    # Keep dark outline intact; gently darken lit interior for 3/4 depth
    non_outline = mask & ((arr[:, :, 0] + arr[:, :, 1] + arr[:, :, 2]) > 85.0)
    arr[non_outline, :3] *= factor
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGBA")


def _seal_outline_seam(cell: Image.Image, y_min: int) -> Image.Image:
    """Seal exposed non-outline interior pixels in the leg seam with 1px #111318 outline."""
    arr = np.array(cell)
    h, w, _ = arr.shape
    alpha = arr[:, :, 3] > 20
    out = arr.copy()
    for y in range(max(1, y_min), h - 1):
        for x in range(1, w - 1):
            if alpha[y, x]:
                continue
            # Check 4-neighbors for bright (non-outline) opaque pixels exposed by leg shift
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if alpha[ny, nx]:
                    r, g, b, _ = arr[ny, nx]
                    if int(r) + int(g) + int(b) > 95:
                        out[y, x] = OUTLINE_RGBA
                        break
    return Image.fromarray(out, mode="RGBA")


def build_walk_strip(src_path: Path, dst_path: Path, profile_id: str) -> Tuple[int, int]:
    im = Image.open(src_path).convert("RGBA")
    w, h = im.size
    assert w == h and w in (64, 128), f"Expected 64x64 or 128x128 square sprite, got {im.size}"
    scale = w // 64

    arr = np.array(im)
    mask = arr[:, :, 3] > 20
    ys, xs = np.where(mask)
    bx0, by0, bx1, by1 = int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1
    char_h = by1 - by0

    # Find anatomical leg-split x inside middle 50% of lower 34% band
    leg_band_top = by0 + int(char_h * 0.66)
    col_counts = mask[leg_band_top:by1, bx0:bx1].sum(axis=0)
    q1 = max(1, len(col_counts) // 4)
    q3 = max(q1 + 1, (len(col_counts) * 3) // 4)
    leg_split_x = bx0 + q1 + int(np.argmin(col_counts[q1:q3]))

    overlap = 3 * scale
    upper_end = min(h, leg_band_top + overlap)
    leg_top = max(0, leg_band_top - overlap)

    upper = im.crop((0, 0, w, upper_end))
    left_leg = im.crop((0, leg_top, leg_split_x, h))
    right_leg = im.crop((leg_split_x, leg_top, w, h))

    # Ground line target: keep feet anchored to by1
    frames_spec = GAIT_PROFILES[profile_id]
    sheet = Image.new("RGBA", (w * 4, h), (0, 0, 0, 0))

    for idx, (tdx, tdy, ldx, ldy, rdx, rdy, dim_side) in enumerate(frames_spec):
        cell = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        l_img = _darken_limb(left_leg) if dim_side == "left" else left_leg
        r_img = _darken_limb(right_leg) if dim_side == "right" else right_leg

        lx = ldx * scale
        ly = leg_top + ldy * scale
        rx = leg_split_x + rdx * scale
        ry = leg_top + rdy * scale
        ux = tdx * scale
        uy = tdy * scale

        # Draw trailing (dimmed) leg behind, then leading leg, then upper torso
        if dim_side == "left":
            cell.paste(l_img, (lx, ly), l_img)
            cell.paste(r_img, (rx, ry), r_img)
        else:
            cell.paste(r_img, (rx, ry), r_img)
            cell.paste(l_img, (lx, ly), l_img)
        cell.paste(upper, (ux, uy), upper)
        cell = _seal_outline_seam(cell, leg_top - 2 * scale)
        sheet.paste(cell, (idx * w, 0), cell)

    dst_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(dst_path, "PNG", optimize=True)
    return sheet.size


def write_spriteframes_tres(
    tres_path: Path, strip_res_path: str, cell_size: int, dirs: List[str], speed: float
) -> None:
    lines: List[str] = [
        '[gd_resource type="SpriteFrames" load_steps=6 format=3]',
        "",
        f'[ext_resource type="Texture2D" path="{strip_res_path}" id="1"]',
        "",
    ]
    for i in range(4):
        lines.extend(
            [
                f'[sub_resource type="AtlasTexture" id="frame_{i}"]',
                'atlas = ExtResource("1")',
                f"region = Rect2({i * cell_size}, 0, {cell_size}, {cell_size})",
                "",
            ]
        )
    lines.append("[resource]")
    anim_blocks: List[str] = []
    for d in dirs:
        frames_block = ", ".join(
            f'{{\n"duration": 1.0,\n"texture": SubResource("frame_{i}")\n}}' for i in range(4)
        )
        anim_blocks.append(
            f'{{\n"frames": [{frames_block}],\n"loop": true,\n"name": &"walk_{d}",\n"speed": {speed:.1f}\n}}'
        )
    lines.append("animations = [\n" + ", ".join(anim_blocks) + "]")
    tres_path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def main() -> None:
    for spec in TARGETS:
        tid = str(spec["id"])
        src = Path(spec["src"])  # type: ignore[arg-type]
        strip = Path(spec["strip"])  # type: ignore[arg-type]
        tres = Path(spec["tres"])  # type: ignore[arg-type]
        dirs = list(spec["dirs"])  # type: ignore[arg-type]
        speed = float(spec["speed"])  # type: ignore[arg-type]

        sw, sh = build_walk_strip(src, strip, tid)
        res_path = "res://" + strip.relative_to(REPO_ROOT).as_posix()
        write_spriteframes_tres(tres, res_path, sh, dirs, speed)
        print(f"Built {strip.name} ({sw}x{sh}) + {tres.name} ({len(dirs)} dirs @ {speed:.1f} fps)")


if __name__ == "__main__":
    main()
