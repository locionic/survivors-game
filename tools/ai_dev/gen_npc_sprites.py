#!/usr/bin/env python3
"""Generate 3 distinct 16-bit 3/4 top-down 4-frame walk-cycle NPC sprites & SpriteFrames.

Characters:
- Dr. Vance (vance): White lab coat, teal scrubs, red cross badge, glasses, med satchel
- Ash (ash): Olive tactical vest, crimson headband/bandana, tan cargo pants, ammo rig
- Kuro (kuro): Dark engineer jacket, amber welding goggles, yellow/steel tool pack & stripes

Each sprite uses 64x64 cells (256x64 4-frame strip) matching hero_survivor proportions
(head y=8..25, torso y=26..46, legs y=46..61, 1px #111318 outline).
"""

from __future__ import annotations

from pathlib import Path
from typing import Dict, List, Tuple

from PIL import Image, ImageDraw

REPO_ROOT = Path(__file__).resolve().parents[2]
CUSTOM_DIR = REPO_ROOT / "assets" / "textures" / "custom"

OUTLINE = (17, 19, 24, 255)  # #111318
CLEAR = (0, 0, 0, 0)


def rgba(hex_str: str, alpha: int = 255) -> Tuple[int, int, int, int]:
    h = hex_str.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), alpha)


def clamp_u8(v: float) -> int:
    return max(0, min(255, int(round(v))))


def shade(col: Tuple[int, int, int, int], delta: int) -> Tuple[int, int, int, int]:
    return (clamp_u8(col[0] + delta), clamp_u8(col[1] + delta), clamp_u8(col[2] + delta), col[3])


def apply_outline(img: Image.Image, color: Tuple[int, int, int, int] = OUTLINE) -> Image.Image:
    w, h = img.size
    src = img.load()
    out = img.copy()
    dst = out.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3] > 20:
                continue
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] > 120:
                    dst[x, y] = color
                    break
    return out


def rect_shaded(
    img: Image.Image,
    x0: int,
    y0: int,
    x1: int,
    y1: int,
    base: Tuple[int, int, int, int],
    hi: int = 16,
    lo: int = -18,
) -> None:
    px = img.load()
    w, h = img.size
    for y in range(max(0, y0), min(h, y1)):
        for x in range(max(0, x0), min(w, x1)):
            c = base
            if y == y0:
                c = shade(c, hi)
            elif y == y1 - 1:
                c = shade(c, lo)
            if x == x0:
                c = shade(c, hi // 2)
            elif x == x1 - 1:
                c = shade(c, lo // 2)
            px[x, y] = c


def _draw_npc_frame(spec: Dict[str, object], frame_idx: int) -> Image.Image:
    """Render one 64x64 cell for a 4-frame walk cycle (frame 1 = neutral idle/passing)."""
    # Gait offsets: (bob_y, left_leg_dx, left_leg_dy, right_leg_dx, right_leg_dy, arm_swing)
    gaits = [
        (0, -3, -1, 3, 0, 2),   # Frame 0: Stride A
        (-1, -1, 0, 1, 0, 0),   # Frame 1: Neutral passing (used for idle pause)
        (0, 3, 0, -3, -1, -2),  # Frame 2: Stride B
        (-1, 1, 0, -1, 0, 0),   # Frame 3: Passing B
    ]
    bob_y, ldx, ldy, rdx, rdy, arm_sw = gaits[frame_idx]

    img = Image.new("RGBA", (64, 64), CLEAR)
    draw = ImageDraw.Draw(img)

    skin = rgba(str(spec["skin"]))
    skin_shadow = shade(skin, -24)
    hair = rgba(str(spec["hair"]))
    hair_hi = shade(hair, 24)
    shirt = rgba(str(spec["shirt"]))
    coat = rgba(str(spec["coat"]))
    pants = rgba(str(spec["pants"]))
    boot = rgba(str(spec["boot"]))
    accent = rgba(str(spec["accent"]))
    pack = rgba(str(spec["pack"]))
    role = str(spec["role"])

    cy = bob_y

    # 1. Rear backpack / med-bag / tool-pack peeking behind left torso
    if role == "vance":
        # Brown/red first-aid satchel on hip/back
        rect_shaded(img, 14, 34 + cy, 22, 47 + cy, pack, 12, -16)
        rect_shaded(img, 16, 38 + cy, 20, 40 + cy, rgba("#e2e8f0"), 0, 0)
        rect_shaded(img, 17, 37 + cy, 19, 41 + cy, rgba("#e2e8f0"), 0, 0)
    elif role == "ash":
        # Compact olive ammo rucksack
        rect_shaded(img, 15, 28 + cy, 22, 42 + cy, pack, 12, -18)
        rect_shaded(img, 16, 32 + cy, 21, 34 + cy, rgba("#c29b4a"), 8, -8)
    else:
        # Kuro heavy steel/amber engineer pack + wrench tip
        rect_shaded(img, 14, 25 + cy, 22, 43 + cy, pack, 16, -18)
        rect_shaded(img, 15, 29 + cy, 21, 32 + cy, accent, 10, -10)
        rect_shaded(img, 16, 18 + cy, 19, 25 + cy, rgba("#94a3b8"), 14, -12)  # wrench handle

    # 2. Legs & boots (y=46..61)
    # Left leg
    lx0 = 24 + ldx
    ly0 = 46 + ldy
    rect_shaded(img, lx0, ly0, lx0 + 7, 56 + ldy, shade(pants, -10), 8, -14)
    rect_shaded(img, lx0 - 1, 56 + ldy, lx0 + 7, 61 + ldy, boot, 10, -14)
    # Right leg
    rx0 = 33 + rdx
    ry0 = 46 + rdy
    rect_shaded(img, rx0, ry0, rx0 + 7, 56 + rdy, pants, 12, -14)
    rect_shaded(img, rx0, 56 + rdy, rx0 + 8, 61 + rdy, boot, 14, -14)

    # 3. Torso & outfit (y=26..47)
    # Base shirt/vest
    rect_shaded(img, 22, 26 + cy, 42, 46 + cy, shirt, 16, -18)

    if role == "vance":
        # Open white lab coat panels framing teal scrubs + long coat hem
        rect_shaded(img, 20, 26 + cy, 29, 50 + cy, coat, 14, -18)
        rect_shaded(img, 35, 26 + cy, 44, 50 + cy, coat, 14, -18)
        # Collar lapels
        rect_shaded(img, 26, 26 + cy, 29, 32 + cy, shade(coat, 16), 8, -8)
        rect_shaded(img, 35, 26 + cy, 38, 32 + cy, shade(coat, 16), 8, -8)
        # Bright red cross badge on right chest
        rect_shaded(img, 37, 31 + cy, 42, 33 + cy, accent, 8, -8)
        rect_shaded(img, 39, 29 + cy, 41, 35 + cy, accent, 8, -8)
        # Belt line on scrubs
        rect_shaded(img, 29, 41 + cy, 35, 44 + cy, rgba("#1e293b"), 6, -6)
    elif role == "ash":
        # Olive tactical plate vest with diagonal ammo pouches
        rect_shaded(img, 21, 26 + cy, 43, 45 + cy, coat, 16, -20)
        # Shoulder armor pads
        rect_shaded(img, 19, 26 + cy, 24, 32 + cy, shade(coat, -14), 10, -12)
        rect_shaded(img, 40, 26 + cy, 45, 32 + cy, shade(coat, -14), 10, -12)
        # Chest ammo pouches (3 tan mag pouches)
        for px0 in (24, 30, 36):
            rect_shaded(img, px0, 35 + cy, px0 + 4, 42 + cy, rgba("#a6906a"), 12, -14)
        # Crimson tactical scarf/neckerchief accent
        rect_shaded(img, 26, 26 + cy, 38, 29 + cy, accent, 14, -14)
    else:
        # Kuro dark engineer jacket with amber safety stripes + tool belt
        rect_shaded(img, 20, 26 + cy, 44, 46 + cy, coat, 14, -18)
        # Center zipper seam
        draw.line((32, 27 + cy, 32, 45 + cy), fill=rgba("#64748b"), width=1)
        # High-vis amber chest & waist stripes
        rect_shaded(img, 21, 31 + cy, 43, 34 + cy, accent, 14, -14)
        rect_shaded(img, 21, 41 + cy, 43, 45 + cy, rgba("#475569"), 10, -12)
        rect_shaded(img, 29, 41 + cy, 35, 45 + cy, accent, 12, -12)  # yellow buckle

    # 4. Arms swinging naturally at sides
    # Left arm (back/left)
    rect_shaded(img, 18, 28 + cy - arm_sw, 22, 41 + cy - arm_sw, shade(coat, -12), 10, -14)
    rect_shaded(img, 18, 41 + cy - arm_sw, 22, 45 + cy - arm_sw, skin_shadow, 6, -10)
    # Right arm (front/right)
    rect_shaded(img, 42, 28 + cy + arm_sw, 46, 41 + cy + arm_sw, coat, 14, -14)
    rect_shaded(img, 42, 41 + cy + arm_sw, 46, 45 + cy + arm_sw, skin, 10, -10)

    # 5. Head, hair, face, and signature headgear (y=8..26)
    # Neck
    rect_shaded(img, 29, 24 + cy, 35, 27 + cy, skin_shadow, 0, -10)
    # Face oval/rect
    rect_shaded(img, 24, 12 + cy, 40, 25 + cy, skin, 14, -16)
    # Hair cap
    rect_shaded(img, 23, 8 + cy, 41, 15 + cy, hair, 14, -14)
    rect_shaded(img, 23, 12 + cy, 26, 20 + cy, hair, 8, -10)
    rect_shaded(img, 38, 12 + cy, 41, 18 + cy, hair, 8, -10)
    draw.line((26, 10 + cy, 37, 10 + cy), fill=hair_hi, width=1)

    # Eyes
    img.putpixel((29, 19 + cy), OUTLINE)
    img.putpixel((30, 19 + cy), OUTLINE)
    img.putpixel((36, 19 + cy), OUTLINE)
    img.putpixel((37, 19 + cy), OUTLINE)

    if role == "vance":
        # Distinct bright cyan-tinted doctor glasses
        draw.rectangle((27, 17 + cy, 32, 21 + cy), fill=rgba("#7dd3fc"), outline=rgba("#1e293b"))
        draw.rectangle((34, 17 + cy, 39, 21 + cy), fill=rgba("#7dd3fc"), outline=rgba("#1e293b"))
        draw.line((32, 19 + cy, 34, 19 + cy), fill=rgba("#1e293b"))
        img.putpixel((28, 18 + cy), rgba("#f8fafc"))
        img.putpixel((35, 18 + cy), rgba("#f8fafc"))
    elif role == "ash":
        # Vivid crimson headband + trailing bandana tails on left
        rect_shaded(img, 23, 13 + cy, 41, 16 + cy, accent, 16, -16)
        rect_shaded(img, 18, 15 + cy, 23, 18 + cy, shade(accent, -10), 8, -10)
        rect_shaded(img, 16, 18 + cy, 20, 21 + cy, shade(accent, -18), 8, -10)
    else:
        # Kuro amber welding/salvage goggles resting on forehead
        rect_shaded(img, 23, 12 + cy, 41, 16 + cy, rgba("#1e293b"), 10, -10)
        rect_shaded(img, 25, 11 + cy, 31, 16 + cy, accent, 24, -14)
        rect_shaded(img, 33, 11 + cy, 39, 16 + cy, accent, 24, -14)
        img.putpixel((27, 12 + cy), rgba("#fef9c3"))
        img.putpixel((35, 12 + cy), rgba("#fef9c3"))

    return apply_outline(img)


def _write_spriteframes_tres(strip_filename: str, tres_path: Path) -> None:
    lines: List[str] = [
        '[gd_resource type="SpriteFrames" load_steps=6 format=3]',
        "",
        f'[ext_resource type="Texture2D" path="res://assets/textures/custom/{strip_filename}" id="1"]',
        "",
    ]
    for i in range(4):
        lines.extend([
            f'[sub_resource type="AtlasTexture" id="frame_{i}"]',
            'atlas = ExtResource("1")',
            f"region = Rect2({i * 64}, 0, 64, 64)",
            "",
        ])
    lines.append("[resource]")
    lines.append("animations = [")
    anims = []
    for d in ("right", "left", "down", "up"):
        frame_block = ", ".join(
            f'{{\n"duration": 1.0,\n"texture": SubResource("frame_{i}")\n}}' for i in range(4)
        )
        anims.append(
            f'{{\n"frames": [{frame_block}],\n"loop": true,\n"name": &"walk_{d}",\n"speed": 8.5\n}}'
        )
    lines.append(", ".join(anims) + "]")
    tres_path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def main() -> None:
    CUSTOM_DIR.mkdir(parents=True, exist_ok=True)
    specs: List[Dict[str, object]] = [
        {
            "id": "vance",
            "role": "vance",
            "skin": "#ecc2a0",
            "hair": "#475569",
            "shirt": "#2c8a86",
            "coat": "#dce5ef",
            "pants": "#2b6f6c",
            "boot": "#27303c",
            "accent": "#dc2626",
            "pack": "#8f4a2e",
        },
        {
            "id": "ash",
            "role": "ash",
            "skin": "#d9a57d",
            "hair": "#251c19",
            "shirt": "#334155",
            "coat": "#4d6442",
            "pants": "#8e7d5d",
            "boot": "#2b2520",
            "accent": "#dc2626",
            "pack": "#3c4d35",
        },
        {
            "id": "kuro",
            "role": "kuro",
            "skin": "#e5b892",
            "hair": "#1b2029",
            "shirt": "#1f2937",
            "coat": "#2e3847",
            "pants": "#374151",
            "boot": "#1f242c",
            "accent": "#f59e0b",
            "pack": "#526072",
        },
    ]

    for spec in specs:
        sid = str(spec["id"])
        strip = Image.new("RGBA", (256, 64), CLEAR)
        for fi in range(4):
            cell = _draw_npc_frame(spec, fi)
            strip.paste(cell, (fi * 64, 0))
        strip_name = f"custom_survivor_{sid}_walk_strip.png"
        strip_path = CUSTOM_DIR / strip_name
        strip.save(strip_path, "PNG")
        tres_path = CUSTOM_DIR / f"survivor_{sid}_spriteframes.tres"
        _write_spriteframes_tres(strip_name, tres_path)
        print(f"Generated {strip_path.relative_to(REPO_ROOT)} & {tres_path.relative_to(REPO_ROOT)}")


if __name__ == "__main__":
    main()
