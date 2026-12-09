#!/usr/bin/env python3
"""Deterministic 16-bit 3/4 top-down pixel-art environment & prop pack for Z-Survivor: Outbreak.

Generates matching crisp nearest-neighbor PNGs into assets/textures/env/ with:
- 1px #111318 dark outlines on all props
- Top-left directional lighting & 3/4 front-drop faces
- Muted gritty quarantine palette matching street_tile.png & custom hero/zombie sprites
- Seamless edge-wrapped tiles where applicable
"""

from __future__ import annotations

import math
from pathlib import Path
from typing import Dict, Iterable, List, Tuple

from PIL import Image, ImageDraw

REPO_ROOT = Path(__file__).resolve().parents[2]
ENV_DIR = REPO_ROOT / "assets" / "textures" / "env"

OUTLINE = (17, 19, 24, 255)  # #111318
CLEAR = (0, 0, 0, 0)


def rgba(hex_str: str, alpha: int = 255) -> Tuple[int, int, int, int]:
    h = hex_str.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), alpha)


def hash_noise(x: int, y: int, seed: int = 0) -> float:
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = (n ^ (n >> 13)) * 1274126177 & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def clamp_u8(v: float) -> int:
    return max(0, min(255, int(round(v))))


def shade(col: Tuple[int, int, int, int], delta: int) -> Tuple[int, int, int, int]:
    return (
        clamp_u8(col[0] + delta),
        clamp_u8(col[1] + delta),
        clamp_u8(col[2] + delta),
        col[3],
    )


def blend(a: Tuple[int, int, int, int], b: Tuple[int, int, int, int], t: float) -> Tuple[int, int, int, int]:
    return (
        clamp_u8(a[0] * (1.0 - t) + b[0] * t),
        clamp_u8(a[1] * (1.0 - t) + b[1] * t),
        clamp_u8(a[2] * (1.0 - t) + b[2] * t),
        clamp_u8(a[3] * (1.0 - t) + b[3] * t),
    )


def apply_outline(img: Image.Image, color: Tuple[int, int, int, int] = OUTLINE) -> Image.Image:
    w, h = img.size
    src = img.load()
    out = img.copy()
    dst = out.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3] > 20:
                continue
            has_neighbor = False
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] > 120:
                    has_neighbor = True
                    break
            if has_neighbor:
                dst[x, y] = color
    return out


def fill_textured_rect(
    img: Image.Image,
    x0: int,
    y0: int,
    x1: int,
    y1: int,
    base: Tuple[int, int, int, int],
    jitter: int = 8,
    seed: int = 1,
    bevel_top: int = 12,
    bevel_bot: int = -14,
) -> None:
    px = img.load()
    w, h = img.size
    for y in range(max(0, y0), min(h, y1)):
        for x in range(max(0, x0), min(w, x1)):
            n = (hash_noise(x, y, seed) - 0.5) * 2.0 * jitter
            c = shade(base, int(n))
            if y == y0 and bevel_top != 0:
                c = shade(c, bevel_top)
            elif y == y1 - 1 and bevel_bot != 0:
                c = shade(c, bevel_bot)
            elif x == x0 and bevel_top != 0:
                c = shade(c, bevel_top // 2)
            elif x == x1 - 1 and bevel_bot != 0:
                c = shade(c, bevel_bot // 2)
            px[x, y] = c


def add_rust_speckles(
    img: Image.Image,
    x0: int,
    y0: int,
    x1: int,
    y1: int,
    density: float = 0.08,
    seed: int = 11,
    rust_col: Tuple[int, int, int, int] = (122, 62, 38, 255),
) -> None:
    px = img.load()
    w, h = img.size
    for y in range(max(0, y0), min(h, y1)):
        for x in range(max(0, x0), min(w, x1)):
            if px[x, y][3] < 120:
                continue
            r = hash_noise(x, y, seed)
            if r < density:
                t = 0.45 + 0.45 * hash_noise(x, y, seed + 7)
                px[x, y] = blend(px[x, y], rust_col, t)


def draw_pixel_line(
    img: Image.Image,
    x0: int,
    y0: int,
    x1: int,
    y1: int,
    col: Tuple[int, int, int, int],
) -> None:
    d = ImageDraw.Draw(img)
    d.line([(x0, y0), (x1, y1)], fill=col, width=1)


# ---------------------------------------------------------------------------
# A. MODULAR STREET & SIDEWALK TILES / DECALS
# ---------------------------------------------------------------------------

def make_sidewalk_tile() -> Image.Image:
    """64x64 seamless weathered concrete sidewalk slabs."""
    img = Image.new("RGBA", (64, 64), rgba("#454c54"))
    px = img.load()
    base = rgba("#474f57")
    for y in range(64):
        for x in range(64):
            # Periodic noise so left/right and top/bottom wrap cleanly
            n1 = (hash_noise(x % 64, y % 64, 101) - 0.5) * 14
            n2 = (hash_noise((x // 2) % 32, (y // 2) % 32, 102) - 0.5) * 10
            c = shade(base, int(n1 + n2))
            px[x, y] = c
    # 2x2 concrete slab seams at x=0,32 and y=0,32
    seam_dark = rgba("#262b31")
    seam_hi = rgba("#5e6770")
    for y in range(64):
        for sx in (0, 32):
            px[sx, y] = seam_dark
            px[(sx + 1) % 64, y] = blend(px[(sx + 1) % 64, y], seam_hi, 0.55)
            px[(sx - 1) % 64, y] = blend(px[(sx - 1) % 64, y], seam_dark, 0.35)
    for x in range(64):
        for sy in (0, 32):
            px[x, sy] = seam_dark
            px[x, (sy + 1) % 64] = blend(px[x, (sy + 1) % 64], seam_hi, 0.55)
            px[x, (sy - 1) % 64] = blend(px[x, (sy - 1) % 64], seam_dark, 0.35)
    # Subtle hairline cracks + mossy crevice speckles inside slabs
    for pts in [
        [(9, 8), (13, 12), (12, 17), (16, 21)],
        [(44, 39), (48, 43), (53, 44)],
        [(18, 45), (22, 49), (21, 55)],
    ]:
        for (ax, ay), (bx, by) in zip(pts, pts[1:]):
            draw_pixel_line(img, ax, ay, bx, by, rgba("#2c3239"))
    for mx, my in [(1, 14), (2, 15), (33, 47), (34, 48), (19, 33), (50, 1)]:
        px[mx, my] = rgba("#3c503e")
    return img


def make_road_crosswalk() -> Image.Image:
    """128x48 faded weathered zebra crosswalk decal (transparent asphalt gaps)."""
    img = Image.new("RGBA", (128, 48), CLEAR)
    px = img.load()
    paint = rgba("#c8bfa4", 195)
    paint_worn = rgba("#9c957e", 130)
    for idx in range(5):
        sx = 6 + idx * 24
        for y in range(4, 44):
            for x in range(sx, sx + 14):
                edge = min(x - sx, sx + 13 - x, y - 4, 43 - y)
                n = hash_noise(x, y, 200 + idx)
                # Tire track wear bands along y=15..22 and y=29..35
                tire_wear = 0.0
                if 15 <= y <= 21 or 29 <= y <= 35:
                    tire_wear = 0.42
                if n < 0.14 + tire_wear * 0.55:
                    continue
                if edge == 0 and n < 0.55:
                    continue
                col = paint_worn if (n < 0.42 + tire_wear or edge == 0) else paint
                col = shade(col, int((hash_noise(x, y, 299) - 0.5) * 18))
                px[x, y] = col
    return img


def make_asphalt_crack() -> Image.Image:
    """64x64 transparent branching cracked asphalt + loose gravel decal."""
    img = Image.new("RGBA", (64, 64), CLEAR)
    px = img.load()
    branches = [
        [(8, 30), (18, 28), (27, 33), (37, 30), (49, 35), (57, 33)],
        [(27, 33), (24, 42), (28, 51), (25, 57)],
        [(37, 30), (41, 20), (47, 13)],
        [(18, 28), (15, 19), (19, 12)],
        [(37, 30), (43, 41), (51, 46)],
    ]
    dark = rgba("#0d1015", 220)
    rim = rgba("#3c444f", 140)
    for path in branches:
        for (ax, ay), (bx, by) in zip(path, path[1:]):
            draw_pixel_line(img, ax, ay + 1, bx, by + 1, rim)
            draw_pixel_line(img, ax, ay, bx, by, dark)
    # Small rubble pebbles & weed tufts near fracture hub
    for gx, gy, col in [
        (26, 31, rgba("#535b66", 190)),
        (29, 35, rgba("#48505a", 180)),
        (36, 28, rgba("#535b66", 190)),
        (23, 40, rgba("#3f593b", 185)),
        (24, 41, rgba("#516d47", 170)),
        (40, 21, rgba("#3f593b", 175)),
    ]:
        px[gx, gy] = col
    return img


def make_manhole_cover() -> Image.Image:
    """32x32 cast-iron ribbed street manhole cover."""
    img = Image.new("RGBA", (32, 32), CLEAR)
    px = img.load()
    cx, cy = 15.5, 15.5
    for y in range(32):
        for x in range(32):
            d = math.hypot(x - cx, y - cy)
            if d > 13.5:
                continue
            if d > 12.2:
                px[x, y] = rgba("#15181e", 230)
            elif d > 10.6:
                px[x, y] = rgba("#4e555e") if (x + y < 30) else rgba("#2d3239")
            else:
                base = rgba("#3a4048")
                # Concentric iron ring + waffle hatch
                if 6.8 <= d <= 7.8:
                    c = rgba("#262b32")
                elif (x % 3 == 0) ^ (y % 3 == 0):
                    c = shade(base, 12 if x + y < 30 else -6)
                else:
                    c = shade(base, int((hash_noise(x, y, 305) - 0.5) * 10))
                px[x, y] = c
    # Lift notches
    for nx, ny in [(15, 7), (16, 7), (15, 24), (16, 24)]:
        px[nx, ny] = rgba("#111318")
    add_rust_speckles(img, 4, 4, 28, 28, density=0.07, seed=306)
    return img


def make_helipad_lz() -> Image.Image:
    """192x192 weathered quarantine evacuation helipad LZ decal."""
    img = Image.new("RGBA", (192, 192), CLEAR)
    px = img.load()
    cx, cy = 95.5, 95.5
    amber = rgba("#d9a938", 165)
    amber_dim = rgba("#9c7828", 120)
    slate = rgba("#252b34", 95)
    for y in range(192):
        for x in range(192):
            d = math.hypot(x - cx, y - cy)
            n = hash_noise(x, y, 401)
            if d <= 86.0:
                if d >= 78.0:
                    ang = math.atan2(y - cy, x - cx)
                    seg = int((ang + math.pi) / (math.pi / 8.0))
                    if seg % 2 == 0 and n > 0.20:
                        px[x, y] = amber if n > 0.45 else amber_dim
                elif d >= 74.0:
                    if n > 0.28:
                        px[x, y] = rgba("#111318", 130)
                elif d >= 70.0:
                    if n > 0.22:
                        px[x, y] = amber_dim
                else:
                    # Faint dark concrete pad wash
                    if n > 0.35:
                        px[x, y] = shade(slate, int((n - 0.5) * 14))
    # Big weathered "H" in center
    h_rects = [
        (66, 56, 78, 136),
        (114, 56, 126, 136),
        (78, 90, 114, 102),
    ]
    for x0, y0, x1, y1 in h_rects:
        for y in range(y0, y1):
            for x in range(x0, x1):
                n = hash_noise(x, y, 409)
                if n < 0.16:
                    continue
                px[x, y] = amber if n > 0.42 else amber_dim
    # Corner chevron ticks
    for sx in (-1, 1):
        for sy in (-1, 1):
            for i in range(14):
                tx = int(cx + sx * (54 + i * 0.5))
                ty = int(cy + sy * (54 - i * 0.5))
                if 0 <= tx < 192 and 0 <= ty < 192:
                    px[tx, ty] = amber_dim
    return img


# ---------------------------------------------------------------------------
# B. STREET & QUARANTINE PROPS
# ---------------------------------------------------------------------------

def make_jersey_barrier() -> Image.Image:
    """64x32 3/4 top-down concrete Jersey barrier with black/amber hazard stripes."""
    img = Image.new("RGBA", (64, 32), CLEAR)
    # Flared concrete foot skirt (bottom)
    fill_textured_rect(img, 3, 21, 61, 28, rgba("#555d66"), jitter=9, seed=501, bevel_top=6, bevel_bot=-18)
    # Sloped front face
    fill_textured_rect(img, 5, 11, 59, 22, rgba("#707982"), jitter=10, seed=502, bevel_top=14, bevel_bot=-14)
    # Narrow flat top crest
    fill_textured_rect(img, 6, 6, 58, 11, rgba("#919aa4"), jitter=7, seed=503, bevel_top=18, bevel_bot=-8)
    # Diagonal yellow/black hazard band on front upper face
    px = img.load()
    for y in range(12, 18):
        for x in range(8, 56):
            stripe = ((x + y) // 6) % 2 == 0
            n = hash_noise(x, y, 504)
            if n < 0.12:
                continue  # chipped paint
            if stripe:
                px[x, y] = shade(rgba("#e2a829"), int((n - 0.5) * 20))
            else:
                px[x, y] = shade(rgba("#20242a"), int((n - 0.5) * 10))
    # Forklift slots at base
    for slot_x in (15, 41):
        fill_textured_rect(img, slot_x, 24, slot_x + 8, 28, rgba("#1b1f25"), jitter=3, seed=505, bevel_top=-6, bevel_bot=0)
    # Concrete chips on crest
    for cx, cy in [(14, 7), (15, 8), (47, 7), (31, 9)]:
        px[cx, cy] = rgba("#495058")
    return apply_outline(img)


def make_sandbag_wall() -> Image.Image:
    """64x32 stacked tactical burlap sandbag barricade."""
    img = Image.new("RGBA", (64, 32), CLEAR)
    px = img.load()
    # Two rows of staggered plump bags
    bags = [
        # Bottom row (slightly darker)
        (4, 15, 22, 26, rgba("#7c6d52")),
        (21, 16, 42, 27, rgba("#857558")),
        (41, 15, 60, 26, rgba("#796a50")),
        # Top row (warmer top-left lit)
        (8, 7, 29, 18, rgba("#9c8b6a")),
        (28, 8, 52, 19, rgba("#948363")),
        (48, 7, 59, 17, rgba("#8c7c5d")),
    ]
    for idx, (x0, y0, x1, y1, col) in enumerate(bags):
        cx = (x0 + x1) * 0.5
        cy = (y0 + y1) * 0.5
        rx = (x1 - x0) * 0.5
        ry = (y1 - y0) * 0.5
        for y in range(y0, y1):
            for x in range(x0, x1):
                dx = (x - cx) / max(1.0, rx)
                dy = (y - cy) / max(1.0, ry)
                # Rounded pill superellipse
                if (abs(dx) ** 2.6 + abs(dy) ** 2.4) > 1.0:
                    continue
                # Burlap weave + top-left lighting
                weave = 6 if ((x + y) % 2 == 0) else -4
                lit = int((-dy * 18.0) + (-dx * 8.0))
                n = int((hash_noise(x, y, 520 + idx) - 0.5) * 14)
                c = shade(col, weave + lit + n)
                if dy > 0.65:
                    c = shade(c, -22)
                px[x, y] = c
        # Stitched seam crease near bag ends
        for sy in range(y0 + 2, y1 - 2):
            if 0 <= x0 + 2 < 64 and px[x0 + 2, sy][3] > 100:
                px[x0 + 2, sy] = shade(col, -32)
            if 0 <= x1 - 3 < 64 and px[x1 - 3, sy][3] > 100:
                px[x1 - 3, sy] = shade(col, -32)
    return apply_outline(img)


def make_dumpster() -> Image.Image:
    """64x48 weathered industrial green dumpster with ribbed sides & ajar lid."""
    img = Image.new("RGBA", (64, 48), CLEAR)
    # Wheels/skids
    fill_textured_rect(img, 10, 40, 18, 44, rgba("#1e2228"), jitter=4, seed=600)
    fill_textured_rect(img, 46, 40, 54, 44, rgba("#1e2228"), jitter=4, seed=601)
    # Main front body (dark industrial green)
    fill_textured_rect(img, 6, 22, 58, 41, rgba("#2c4a3d"), jitter=8, seed=602, bevel_top=10, bevel_bot=-16)
    # Vertical steel reinforcement ribs on front
    for rx in (14, 24, 34, 44, 52):
        fill_textured_rect(img, rx, 24, rx + 3, 39, rgba("#223a30"), jitter=4, seed=603 + rx, bevel_top=14, bevel_bot=-8)
    # Side lift sleeves
    fill_textured_rect(img, 3, 27, 7, 34, rgba("#20352c"), jitter=4, seed=610)
    fill_textured_rect(img, 57, 27, 61, 34, rgba("#20352c"), jitter=4, seed=611)
    # Upper rim lip
    fill_textured_rect(img, 5, 19, 59, 23, rgba("#3b6150"), jitter=6, seed=612, bevel_top=16, bevel_bot=-12)
    # Dark interior trash cavity visible on right (ajar lid)
    fill_textured_rect(img, 8, 8, 56, 20, rgba("#191d22"), jitter=6, seed=613)
    # Trash bag peeking out right side
    fill_textured_rect(img, 38, 10, 52, 19, rgba("#2c333d"), jitter=10, seed=614, bevel_top=14, bevel_bot=-12)
    fill_textured_rect(img, 42, 9, 47, 13, rgba("#7c6a4b"), jitter=8, seed=615)  # cardboard box scrap
    # Left closed black plastic lid
    fill_textured_rect(img, 7, 7, 33, 21, rgba("#252a32"), jitter=6, seed=616, bevel_top=16, bevel_bot=-10)
    for ry in (10, 14, 18):
        draw_pixel_line(img, 10, ry, 30, ry, rgba("#363d48"))
    # Right half-open skewed lid flap
    fill_textured_rect(img, 35, 5, 56, 13, rgba("#2b313a"), jitter=6, seed=617, bevel_top=18, bevel_bot=-12)
    # Caution stencil badge & rust weathering
    fill_textured_rect(img, 26, 29, 36, 34, rgba("#b5892e"), jitter=8, seed=618, bevel_top=0, bevel_bot=0)
    add_rust_speckles(img, 6, 20, 58, 41, density=0.12, seed=619)
    return apply_outline(img)


def make_wrecked_police_cruiser() -> Image.Image:
    """96x56 3/4 top-down wrecked black-and-white police cruiser."""
    img = Image.new("RGBA", (96, 56), CLEAR)
    # Tires protruding top & bottom
    for tx in (14, 68):
        fill_textured_rect(img, tx, 8, tx + 14, 14, rgba("#181b20"), jitter=4, seed=700 + tx)
        fill_textured_rect(img, tx, 42, tx + 14, 49, rgba("#181b20"), jitter=4, seed=710 + tx)
    # Lower body drop side (south-facing 3/4 face)
    fill_textured_rect(img, 6, 36, 90, 44, rgba("#1e232c"), jitter=6, seed=701, bevel_top=6, bevel_bot=-14)
    # White center doors on lower side
    fill_textured_rect(img, 30, 36, 66, 43, rgba("#8d96a0"), jitter=6, seed=702, bevel_top=6, bevel_bot=-14)
    # Main body top deck — black hood & trunk, white center doors/roof
    fill_textured_rect(img, 6, 13, 90, 37, rgba("#252b36"), jitter=6, seed=703, bevel_top=14, bevel_bot=-10)
    fill_textured_rect(img, 30, 13, 66, 37, rgba("#bfc7cf"), jitter=6, seed=704, bevel_top=16, bevel_bot=-10)
    # Chrome bumpers & front push-bar
    fill_textured_rect(img, 3, 16, 7, 36, rgba("#66707c"), jitter=5, seed=705)
    fill_textured_rect(img, 89, 16, 93, 36, rgba("#5b646f"), jitter=5, seed=706)
    # Headlights (front left = x=6) and taillights (right = x=88)
    fill_textured_rect(img, 6, 15, 9, 20, rgba("#e6d899"), jitter=5, seed=707)
    fill_textured_rect(img, 6, 30, 9, 35, rgba("#998c66"), jitter=5, seed=708)  # smashed headlight
    fill_textured_rect(img, 87, 15, 90, 20, rgba("#b83333"), jitter=5, seed=709)
    fill_textured_rect(img, 87, 30, 90, 35, rgba("#b83333"), jitter=5, seed=710)
    # Hood crease / dented dark soot patch
    fill_textured_rect(img, 10, 17, 27, 33, rgba("#2b323f"), jitter=8, seed=711, bevel_top=8, bevel_bot=-8)
    draw_pixel_line(img, 11, 20, 22, 29, rgba("#15181e"))
    # Windshield (shattered dark blue-slate glass)
    fill_textured_rect(img, 26, 15, 36, 35, rgba("#1f3344"), jitter=7, seed=712, bevel_top=10, bevel_bot=-10)
    draw_pixel_line(img, 28, 18, 34, 24, rgba("#8db8cc"))
    draw_pixel_line(img, 32, 23, 29, 31, rgba("#7ea7ba"))
    # Roof panel + red/blue lightbar
    fill_textured_rect(img, 36, 16, 62, 34, rgba("#cfd6de"), jitter=5, seed=713, bevel_top=14, bevel_bot=-10)
    # Lightbar housing
    fill_textured_rect(img, 45, 17, 51, 33, rgba("#1f242c"), jitter=2, seed=714)
    fill_textured_rect(img, 46, 18, 50, 24, rgba("#2563eb"), jitter=8, seed=715, bevel_top=24, bevel_bot=0)
    fill_textured_rect(img, 46, 26, 50, 32, rgba("#dc2626"), jitter=8, seed=716, bevel_top=24, bevel_bot=0)
    # Rear window
    fill_textured_rect(img, 62, 16, 70, 34, rgba("#1b2c3a"), jitter=6, seed=717)
    # Gold badge dot on roof/door
    fill_textured_rect(img, 46, 38, 50, 41, rgba("#d9a938"), jitter=4, seed=718)
    add_rust_speckles(img, 6, 13, 90, 44, density=0.07, seed=719)
    return apply_outline(img)


def make_wrecked_ambulance() -> Image.Image:
    """104x58 3/4 top-down abandoned rescue ambulance with red cross roof."""
    img = Image.new("RGBA", (104, 58), CLEAR)
    # Tires
    for tx in (14, 74):
        fill_textured_rect(img, tx, 8, tx + 15, 14, rgba("#181b20"), jitter=4, seed=740 + tx)
        fill_textured_rect(img, tx, 44, tx + 15, 51, rgba("#181b20"), jitter=4, seed=750 + tx)
    # Front cab (left side x=6..34)
    fill_textured_rect(img, 6, 15, 35, 45, rgba("#b8c0c8"), jitter=6, seed=741, bevel_top=14, bevel_bot=-14)
    fill_textured_rect(img, 6, 37, 35, 45, rgba("#8b949e"), jitter=6, seed=742, bevel_top=4, bevel_bot=-16)
    # Cab windshield
    fill_textured_rect(img, 20, 17, 31, 37, rgba("#1f3545"), jitter=6, seed=743)
    draw_pixel_line(img, 22, 20, 29, 27, rgba("#8db8cc"))
    # Headlights & front bumper
    fill_textured_rect(img, 3, 18, 7, 38, rgba("#535b66"), jitter=4, seed=744)
    fill_textured_rect(img, 6, 17, 9, 22, rgba("#e6d899"), jitter=4, seed=745)
    fill_textured_rect(img, 6, 32, 9, 37, rgba("#e6d899"), jitter=4, seed=746)
    # Rear medical box (x=34..98)
    fill_textured_rect(img, 34, 12, 98, 46, rgba("#cfd6dc"), jitter=6, seed=747, bevel_top=16, bevel_bot=-12)
    fill_textured_rect(img, 34, 37, 98, 46, rgba("#969fa8"), jitter=6, seed=748, bevel_top=4, bevel_bot=-16)
    # Red emergency side stripe
    fill_textured_rect(img, 34, 39, 98, 42, rgba("#b92b2b"), jitter=7, seed=749, bevel_top=8, bevel_bot=-8)
    fill_textured_rect(img, 8, 39, 34, 42, rgba("#b92b2b"), jitter=7, seed=750, bevel_top=8, bevel_bot=-8)
    # Red roof cross & emergency lightbar
    fill_textured_rect(img, 62, 16, 70, 34, rgba("#c82c2c"), jitter=6, seed=751, bevel_top=8, bevel_bot=-8)
    fill_textured_rect(img, 57, 21, 75, 29, rgba("#c82c2c"), jitter=6, seed=752, bevel_top=8, bevel_bot=-8)
    # Roof AC unit & red/white strobe bar
    fill_textured_rect(img, 40, 19, 50, 31, rgba("#8d96a0"), jitter=5, seed=753, bevel_top=12, bevel_bot=-10)
    fill_textured_rect(img, 34, 15, 38, 35, rgba("#dc2626"), jitter=6, seed=754, bevel_top=20, bevel_bot=-6)
    # Rear step bumper & taillights
    fill_textured_rect(img, 98, 16, 101, 38, rgba("#535b66"), jitter=4, seed=755)
    fill_textured_rect(img, 95, 14, 98, 20, rgba("#dc2626"), jitter=4, seed=756)
    fill_textured_rect(img, 95, 32, 98, 38, rgba("#dc2626"), jitter=4, seed=757)
    add_rust_speckles(img, 6, 12, 98, 46, density=0.09, seed=758)
    return apply_outline(img)


def make_streetlamp() -> Image.Image:
    """32x80 tall dark-iron gooseneck streetlamp post."""
    img = Image.new("RGBA", (32, 80), CLEAR)
    # Base pedestal
    fill_textured_rect(img, 9, 70, 21, 77, rgba("#363d46"), jitter=5, seed=770, bevel_top=14, bevel_bot=-14)
    fill_textured_rect(img, 11, 64, 19, 71, rgba("#444c57"), jitter=5, seed=771, bevel_top=12, bevel_bot=-10)
    # Vertical iron pole
    fill_textured_rect(img, 13, 14, 17, 65, rgba("#3e4650"), jitter=5, seed=772, bevel_top=8, bevel_bot=-8)
    # Highlight left edge of pole
    draw_pixel_line(img, 13, 15, 13, 64, rgba("#667280"))
    # Curved gooseneck arm extending right
    fill_textured_rect(img, 14, 10, 25, 14, rgba("#464f5a"), jitter=4, seed=773, bevel_top=14, bevel_bot=-10)
    fill_textured_rect(img, 22, 13, 26, 16, rgba("#3b424c"), jitter=4, seed=774)
    # Lamp hood & warm glowing glass bulb
    fill_textured_rect(img, 19, 15, 29, 19, rgba("#2d343d"), jitter=4, seed=775, bevel_top=14, bevel_bot=-8)
    fill_textured_rect(img, 20, 19, 28, 24, rgba("#f5d07a"), jitter=8, seed=776, bevel_top=18, bevel_bot=-12)
    fill_textured_rect(img, 22, 20, 26, 22, rgba("#fff7d6"), jitter=0, seed=777, bevel_top=0, bevel_bot=0)
    return apply_outline(img)


# ---------------------------------------------------------------------------
# C. INTERIOR PROPS (HOUSE BUILDING FURNITURE)
# ---------------------------------------------------------------------------

def make_prop_workbench() -> Image.Image:
    """64x40 survivor timber & steel workbench with vice, ammo tin, blueprint, lantern."""
    img = Image.new("RGBA", (64, 40), CLEAR)
    # Steel legs
    fill_textured_rect(img, 6, 28, 11, 36, rgba("#333b44"), jitter=4, seed=800)
    fill_textured_rect(img, 53, 28, 58, 36, rgba("#333b44"), jitter=4, seed=801)
    # Lower storage shelf
    fill_textured_rect(img, 11, 29, 53, 34, rgba("#3d3024"), jitter=6, seed=802, bevel_top=6, bevel_bot=-10)
    # Front timber apron
    fill_textured_rect(img, 4, 21, 60, 29, rgba("#533b28"), jitter=7, seed=803, bevel_top=4, bevel_bot=-14)
    # Workbench top planks
    fill_textured_rect(img, 3, 8, 61, 22, rgba("#7a583b"), jitter=8, seed=804, bevel_top=16, bevel_bot=-12)
    for py in (12, 17):
        draw_pixel_line(img, 4, py, 60, py, rgba("#573e29"))
    # Blueprint sheet (left-center)
    fill_textured_rect(img, 10, 10, 25, 19, rgba("#2563a8"), jitter=5, seed=805, bevel_top=8, bevel_bot=-6)
    draw_pixel_line(img, 12, 13, 22, 13, rgba("#bfdbfe"))
    draw_pixel_line(img, 12, 16, 19, 16, rgba("#93c5fd"))
    # Bench vice (front-left)
    fill_textured_rect(img, 5, 18, 12, 24, rgba("#52606d"), jitter=4, seed=806, bevel_top=14, bevel_bot=-10)
    # Olive ammo/toolbox (right side)
    fill_textured_rect(img, 44, 10, 57, 19, rgba("#3d5a45"), jitter=6, seed=807, bevel_top=14, bevel_bot=-12)
    fill_textured_rect(img, 48, 13, 53, 15, rgba("#d4a437"), jitter=0, seed=808)
    # Wrench & screwdriver
    draw_pixel_line(img, 28, 12, 36, 17, rgba("#a7b3bf"))
    draw_pixel_line(img, 28, 13, 35, 18, rgba("#6e7985"))
    # Warm brass lantern on back edge
    fill_textured_rect(img, 36, 5, 42, 13, rgba("#b57c2a"), jitter=5, seed=809)
    fill_textured_rect(img, 37, 7, 41, 11, rgba("#fde68a"), jitter=4, seed=810)
    return apply_outline(img)


def make_prop_cot_bed() -> Image.Image:
    """64x36 military folding cot with olive blanket & pillow."""
    img = Image.new("RGBA", (64, 36), CLEAR)
    # Frame legs
    for lx in (6, 30, 54):
        fill_textured_rect(img, lx, 27, lx + 4, 33, rgba("#37404a"), jitter=3, seed=820 + lx)
    # Canvas cot frame
    fill_textured_rect(img, 4, 7, 60, 28, rgba("#47515c"), jitter=5, seed=821, bevel_top=12, bevel_bot=-12)
    # Mattress canvas
    fill_textured_rect(img, 7, 9, 57, 25, rgba("#9aa095"), jitter=6, seed=822, bevel_top=10, bevel_bot=-10)
    # Pillow (left)
    fill_textured_rect(img, 8, 11, 19, 23, rgba("#cfd5cc"), jitter=6, seed=823, bevel_top=16, bevel_bot=-12)
    # Folded olive tactical blanket (right 2/3)
    fill_textured_rect(img, 21, 9, 57, 26, rgba("#4a5d47"), jitter=8, seed=824, bevel_top=14, bevel_bot=-14)
    # Blanket fold highlight & crease
    fill_textured_rect(img, 21, 9, 26, 26, rgba("#5e735a"), jitter=6, seed=825, bevel_top=10, bevel_bot=-10)
    draw_pixel_line(img, 26, 10, 26, 25, rgba("#324030"))
    draw_pixel_line(img, 34, 15, 50, 17, rgba("#3b4b38"))
    return apply_outline(img)


def make_prop_table() -> Image.Image:
    """64x36 weathered wooden interior table with scattered papers & mug."""
    img = Image.new("RGBA", (64, 36), CLEAR)
    # Legs
    fill_textured_rect(img, 7, 25, 12, 33, rgba("#3b291c"), jitter=4, seed=830)
    fill_textured_rect(img, 52, 25, 57, 33, rgba("#3b291c"), jitter=4, seed=831)
    # Front drop apron
    fill_textured_rect(img, 5, 22, 59, 27, rgba("#4e3625"), jitter=6, seed=832, bevel_top=4, bevel_bot=-12)
    # Tabletop planks
    fill_textured_rect(img, 4, 6, 60, 23, rgba("#704e34"), jitter=7, seed=833, bevel_top=16, bevel_bot=-12)
    for py in (11, 17):
        draw_pixel_line(img, 5, py, 59, py, rgba("#513724"))
    # Scattered paper + tin mug
    fill_textured_rect(img, 14, 9, 25, 17, rgba("#c8c2b0"), jitter=6, seed=834)
    draw_pixel_line(img, 16, 12, 23, 12, rgba("#6b665c"))
    draw_pixel_line(img, 16, 14, 21, 14, rgba("#6b665c"))
    fill_textured_rect(img, 44, 11, 49, 16, rgba("#8fa3b0"), jitter=4, seed=835, bevel_top=14, bevel_bot=-10)
    return apply_outline(img)


def make_prop_clinic_gurney() -> Image.Image:
    """72x36 stainless-steel clinic gurney with sheet, pillow, and side rails."""
    img = Image.new("RGBA", (72, 36), CLEAR)
    # Caster wheels & lower steel undercarriage
    for wx in (10, 56):
        fill_textured_rect(img, wx, 28, wx + 6, 33, rgba("#252a32"), jitter=3, seed=840 + wx)
    fill_textured_rect(img, 14, 25, 58, 29, rgba("#5d6a76"), jitter=5, seed=841)
    # Chrome side rail & bed frame
    fill_textured_rect(img, 4, 7, 68, 26, rgba("#7e8d9a"), jitter=5, seed=842, bevel_top=16, bevel_bot=-12)
    # White/mint hospital sheet
    fill_textured_rect(img, 7, 9, 65, 23, rgba("#cfd9dc"), jitter=5, seed=843, bevel_top=14, bevel_bot=-10)
    # Pillow
    fill_textured_rect(img, 8, 11, 19, 21, rgba("#edf3f5"), jitter=4, seed=844, bevel_top=12, bevel_bot=-8)
    # Folded teal clinic sheet across foot end
    fill_textured_rect(img, 42, 9, 65, 23, rgba("#5f9a8f"), jitter=7, seed=845, bevel_top=12, bevel_bot=-12)
    # Subtle crimson triage stain near center
    fill_textured_rect(img, 29, 14, 35, 19, rgba("#9e3838"), jitter=12, seed=846, bevel_top=0, bevel_bot=0)
    # Metallic front safety rail
    fill_textured_rect(img, 14, 23, 56, 25, rgba("#a7b6c4"), jitter=3, seed=847)
    return apply_outline(img)


def make_prop_med_cabinet() -> Image.Image:
    """40x48 stainless glass-front clinic medical supply cabinet."""
    img = Image.new("RGBA", (40, 48), CLEAR)
    # Top bevelled roof of cabinet
    fill_textured_rect(img, 4, 4, 36, 12, rgba("#a9b6c2"), jitter=5, seed=850, bevel_top=18, bevel_bot=-8)
    # Cabinet front metal body
    fill_textured_rect(img, 4, 12, 36, 44, rgba("#7e8c99"), jitter=5, seed=851, bevel_top=8, bevel_bot=-14)
    # Upper glass display door
    fill_textured_rect(img, 7, 15, 33, 31, rgba("#1e3640"), jitter=5, seed=852)
    # Shelves with glowing green vials & white medkit boxes
    fill_textured_rect(img, 8, 22, 32, 24, rgba("#556672"), jitter=3, seed=853)
    for vx, col in [(10, "#4ade80"), (14, "#4ade80"), (19, "#f8fafc"), (25, "#ef4444"), (28, "#38bdf8")]:
        fill_textured_rect(img, vx, 17, vx + 3, 22, rgba(col), jitter=6, seed=854 + vx)
    for vx, col in [(10, "#f8fafc"), (16, "#f8fafc"), (23, "#4ade80"), (28, "#f59e0b")]:
        fill_textured_rect(img, vx, 25, vx + 4, 30, rgba(col), jitter=6, seed=860 + vx)
    # Glass diagonal reflection
    draw_pixel_line(img, 9, 16, 15, 22, rgba("#9ad7e6", 150))
    # Lower steel drawer with green medical cross
    fill_textured_rect(img, 7, 33, 33, 42, rgba("#96a4b0"), jitter=5, seed=865, bevel_top=12, bevel_bot=-10)
    fill_textured_rect(img, 18, 35, 22, 41, rgba("#22c55e"), jitter=3, seed=866)
    fill_textured_rect(img, 16, 37, 24, 39, rgba("#22c55e"), jitter=3, seed=867)
    return apply_outline(img)


def make_prop_diner_booth() -> Image.Image:
    """64x44 retro red-vinyl diner booth with chrome-rimmed Formica table."""
    img = Image.new("RGBA", (64, 44), CLEAR)
    # Left & right red vinyl bench seats
    for bx0, bx1 in ((4, 17), (47, 60)):
        fill_textured_rect(img, bx0, 7, bx1, 36, rgba("#8c2a2a"), jitter=7, seed=870 + bx0, bevel_top=16, bevel_bot=-14)
        # Ribbed vinyl cushion tufting
        for ry in (14, 21, 28):
            draw_pixel_line(img, bx0 + 2, ry, bx1 - 2, ry, rgba("#5e1919"))
    # Center chrome-edged Formica table
    fill_textured_rect(img, 18, 10, 46, 35, rgba("#9aa6b2"), jitter=4, seed=875, bevel_top=14, bevel_bot=-12)
    fill_textured_rect(img, 20, 12, 44, 31, rgba("#d2d6d8"), jitter=5, seed=876, bevel_top=10, bevel_bot=-8)
    # Diner condiments (ketchup, mustard, plate, mug)
    fill_textured_rect(img, 23, 15, 26, 19, rgba("#dc2626"), jitter=4, seed=877)
    fill_textured_rect(img, 27, 15, 30, 19, rgba("#eab308"), jitter=4, seed=878)
    fill_textured_rect(img, 34, 21, 41, 27, rgba("#eef2f6"), jitter=3, seed=879)
    fill_textured_rect(img, 36, 23, 39, 25, rgba("#7c4a2d"), jitter=4, seed=880)
    return apply_outline(img)


def make_prop_diner_counter() -> Image.Image:
    """80x32 chrome-trimmed diner service counter with 3 red bar stools."""
    img = Image.new("RGBA", (80, 32), CLEAR)
    # Counter front face with teal/cream diner stripe
    fill_textured_rect(img, 4, 14, 76, 22, rgba("#3c5e63"), jitter=5, seed=885, bevel_top=6, bevel_bot=-12)
    fill_textured_rect(img, 4, 17, 76, 19, rgba("#cfd8dc"), jitter=3, seed=886)
    # Countertop surface
    fill_textured_rect(img, 3, 5, 77, 15, rgba("#c8ced4"), jitter=5, seed=887, bevel_top=16, bevel_bot=-10)
    # Coffee pot + napkin dispenser + pie dome
    fill_textured_rect(img, 12, 7, 19, 13, rgba("#252b34"), jitter=4, seed=888)
    fill_textured_rect(img, 14, 9, 17, 12, rgba("#5a321c"), jitter=4, seed=889)
    fill_textured_rect(img, 36, 7, 45, 13, rgba("#96b4c4"), jitter=5, seed=890)
    fill_textured_rect(img, 61, 7, 67, 12, rgba("#d9d2be"), jitter=4, seed=891)
    # 3 red vinyl bar stools along front
    for sx in (16, 40, 64):
        fill_textured_rect(img, sx - 5, 22, sx + 5, 29, rgba("#9e2b2b"), jitter=6, seed=892 + sx, bevel_top=18, bevel_bot=-14)
        fill_textured_rect(img, sx - 3, 24, sx + 3, 27, rgba("#c94343"), jitter=4, seed=895 + sx, bevel_top=8, bevel_bot=-6)
    return apply_outline(img)


def make_prop_metal_shelf() -> Image.Image:
    """64x36 industrial steel storage rack stocked with toolboxes & hazard trim."""
    img = Image.new("RGBA", (64, 36), CLEAR)
    # Steel rack back & frame
    fill_textured_rect(img, 4, 5, 60, 32, rgba("#2c3844"), jitter=6, seed=900, bevel_top=14, bevel_bot=-14)
    # Top steel shelf ledge
    fill_textured_rect(img, 4, 5, 60, 10, rgba("#556674"), jitter=5, seed=901, bevel_top=16, bevel_bot=-8)
    # Stocked boxes/cans/tools on shelf
    items = [
        (7, 10, 18, 20, "#a8382c"),   # red toolbox
        (20, 11, 29, 20, "#6d7d8a"),  # paint can
        (31, 10, 44, 20, "#8f6b40"),  # cardboard supply box
        (46, 12, 57, 20, "#3b6e56"),  # ammo / parts bin
    ]
    for idx, (x0, y0, x1, y1, hex_c) in enumerate(items):
        fill_textured_rect(img, x0, y0, x1, y1, rgba(hex_c), jitter=7, seed=910 + idx, bevel_top=14, bevel_bot=-12)
    # Mid shelf rail
    fill_textured_rect(img, 5, 20, 59, 24, rgba("#5a6c7a"), jitter=4, seed=920, bevel_top=12, bevel_bot=-10)
    # Lower hazard-striped kickplate
    px = img.load()
    for y in range(25, 31):
        for x in range(6, 58):
            stripe = ((x + y) // 5) % 2 == 0
            px[x, y] = rgba("#d4a02c") if stripe else rgba("#222830")
    add_rust_speckles(img, 4, 5, 60, 32, density=0.07, seed=921)
    return apply_outline(img)


def make_prop_generator() -> Image.Image:
    """56x44 industrial diesel backup generator with copper coils & gauge panel."""
    img = Image.new("RGBA", (56, 44), CLEAR)
    # Heavy rubber skid base
    fill_textured_rect(img, 4, 34, 52, 40, rgba("#1e232a"), jitter=4, seed=930)
    # Main yellow-amber industrial housing
    fill_textured_rect(img, 6, 10, 50, 35, rgba("#b88628"), jitter=7, seed=931, bevel_top=18, bevel_bot=-16)
    # Steel cage roll-bar top & sides
    fill_textured_rect(img, 5, 8, 51, 12, rgba("#48535e"), jitter=4, seed=932, bevel_top=14, bevel_bot=-8)
    fill_textured_rect(img, 5, 8, 9, 36, rgba("#48535e"), jitter=4, seed=933)
    fill_textured_rect(img, 47, 8, 51, 36, rgba("#48535e"), jitter=4, seed=934)
    # Engine cooling vents (left)
    fill_textured_rect(img, 11, 16, 26, 30, rgba("#252c34"), jitter=4, seed=935)
    for vy in (18, 21, 24, 27):
        draw_pixel_line(img, 12, vy, 25, vy, rgba("#525e6b"))
    # Copper dynamo coils (top-right)
    fill_textured_rect(img, 29, 13, 44, 20, rgba("#a65a2e"), jitter=7, seed=936, bevel_top=14, bevel_bot=-10)
    for cx in (32, 36, 40):
        draw_pixel_line(img, cx, 14, cx, 19, rgba("#d98b4e"))
    # Control gauge panel (bottom-right)
    fill_textured_rect(img, 29, 22, 44, 32, rgba("#242b33"), jitter=4, seed=937)
    fill_textured_rect(img, 31, 24, 36, 28, rgba("#4ade80"), jitter=6, seed=938)  # live green status meter
    fill_textured_rect(img, 38, 24, 42, 27, rgba("#ef4444"), jitter=4, seed=939)  # emergency stop
    # Exhaust pipe sticking out top-left
    fill_textured_rect(img, 12, 3, 17, 10, rgba("#3c444e"), jitter=5, seed=940, bevel_top=14, bevel_bot=-8)
    add_rust_speckles(img, 6, 10, 50, 36, density=0.09, seed=941)
    return apply_outline(img)


def _make_container_sprite(
    body_hex: str,
    lid_hex: str,
    accent_hex: str,
    seed: int,
    opened: bool = False,
    style: str = "crate",
) -> Image.Image:
    """36x28 3/4 top-down searchable container (closed or looted/open)."""
    img = Image.new("RGBA", (36, 28), CLEAR)
    body = rgba(body_hex)
    lid = rgba(lid_hex)
    accent = rgba(accent_hex)
    dark_interior = rgba("#11161f")
    # Front face + base body
    fill_textured_rect(img, 4, 11, 32, 24, shade(body, -14), jitter=6, seed=seed, bevel_top=6, bevel_bot=-14)
    if opened:
        # Tilted open lid behind top rim + dark empty cavity
        fill_textured_rect(img, 3, 2, 33, 8, shade(lid, -6), jitter=5, seed=seed + 1, bevel_top=12, bevel_bot=-10)
        fill_textured_rect(img, 6, 8, 30, 14, dark_interior, jitter=3, seed=seed + 2, bevel_top=-6, bevel_bot=4)
        # Rim edges
        draw_pixel_line(img, 4, 8, 31, 8, shade(lid, 12))
        draw_pixel_line(img, 4, 14, 31, 14, shade(body, 10))
    else:
        # Closed top lid with crisp overhang
        fill_textured_rect(img, 3, 5, 33, 13, lid, jitter=6, seed=seed + 3, bevel_top=16, bevel_bot=-12)
        draw_pixel_line(img, 4, 12, 31, 12, rgba("#161b22"))
        # Center metal clasp/latch
        fill_textured_rect(img, 16, 11, 20, 17, rgba("#cbd5e1"), jitter=4, seed=seed + 4, bevel_top=14, bevel_bot=-14)
        fill_textured_rect(img, 17, 13, 19, 15, rgba("#334155"), jitter=2, seed=seed + 5)

    # Corner iron brackets
    for bx in (4, 29):
        fill_textured_rect(img, bx, 14, bx + 3, 23, rgba("#3b4452"), jitter=4, seed=seed + 6)

    # Theme detailing
    if style == "clinic":
        # Red medical cross on lid (closed) or front face (open)
        cy = 8 if not opened else 18
        fill_textured_rect(img, 15, cy - 1, 21, cy + 2, accent, jitter=3, seed=seed + 7, bevel_top=0, bevel_bot=0)
        fill_textured_rect(img, 17, cy - 3, 19, cy + 4, accent, jitter=3, seed=seed + 8, bevel_top=0, bevel_bot=0)
    elif style == "police":
        # Tactical blue ID band + corner stencils
        fill_textured_rect(img, 6, 16, 30, 19, accent, jitter=4, seed=seed + 9, bevel_top=6, bevel_bot=-6)
    elif style == "diner":
        # Red/cream diner supply band & slat lines
        fill_textured_rect(img, 6, 16, 30, 19, accent, jitter=5, seed=seed + 10)
        draw_pixel_line(img, 6, 21, 29, 21, shade(body, -24))
    elif style == "hardware":
        # Top carry handle + amber hazard stripe
        if not opened:
            fill_textured_rect(img, 13, 3, 23, 5, rgba("#cbd5e1"), jitter=4, seed=seed + 11)
        fill_textured_rect(img, 7, 17, 29, 20, accent, jitter=5, seed=seed + 12)
    else:
        # Weathered wooden slats
        for sy in (16, 20):
            draw_pixel_line(img, 5, sy, 30, sy, shade(body, -26))
        draw_pixel_line(img, 10, 13, 25, 22, shade(body, -18))

    add_rust_speckles(img, 4, 6, 32, 24, density=0.06, seed=seed + 20)
    return apply_outline(img)


def make_barricade_stage(stage: int) -> Image.Image:
    """72x22 3-stage nailed timber door barricade (3=intact, 2=damaged, 1=critical)."""
    img = Image.new("RGBA", (72, 22), CLEAR)
    wood_a = rgba("#9c6638")
    wood_b = rgba("#b47a45")
    wood_c = rgba("#87552d")
    nail = rgba("#cbd5e1")
    bracket = rgba("#3d4652")

    # Side anchor posts
    for px0 in (2, 65):
        fill_textured_rect(img, px0, 2, px0 + 5, 20, bracket, jitter=5, seed=950 + px0, bevel_top=12, bevel_bot=-12)

    # Bottom plank (present in all stages 1..3)
    if stage >= 1:
        fill_textured_rect(img, 4, 14, 68, 19, wood_c, jitter=8, seed=951, bevel_top=14, bevel_bot=-16)
        if stage == 1:
            # Deep splinter gap in center
            px = img.load()
            for y in range(14, 18):
                for x in range(32, 39):
                    if (x + y) % 2 == 0 or y < 16:
                        px[x, y] = CLEAR

    # Middle plank (present in stages 2..3)
    if stage >= 2:
        fill_textured_rect(img, 3, 8, 69, 14, wood_b, jitter=8, seed=952, bevel_top=14, bevel_bot=-14)
        if stage == 2:
            # Jagged crack right of center
            draw_pixel_line(img, 44, 8, 41, 13, OUTLINE)
            draw_pixel_line(img, 45, 8, 42, 13, rgba("#3b2210"))

    # Top plank (present in stage 3 only)
    if stage >= 3:
        fill_textured_rect(img, 4, 3, 68, 8, wood_a, jitter=8, seed=953, bevel_top=16, bevel_bot=-14)
        # Diagonal reinforcement brace
        for t in range(18):
            bx = 16 + t * 2
            by = 4 + int(t * 0.72)
            fill_textured_rect(img, bx, by, bx + 4, by + 3, shade(wood_b, -8), jitter=4, seed=954 + t, bevel_top=0, bevel_bot=0)

    # Nails along left/right ends of active planks
    nail_ys = [16]
    if stage >= 2:
        nail_ys.append(10)
    if stage >= 3:
        nail_ys.append(5)
    for ny in nail_ys:
        for nx in (7, 10, 61, 64):
            img.putpixel((nx, ny), nail)
            img.putpixel((nx, ny + 1), rgba("#1e293b"))

    return apply_outline(img)


def make_door_leaf() -> Image.Image:
    """68x14 reinforced timber/steel doorway leaf with hinges & brass handle."""
    img = Image.new("RGBA", (68, 14), CLEAR)
    fill_textured_rect(img, 2, 2, 66, 12, rgba("#7c4622"), jitter=7, seed=960, bevel_top=16, bevel_bot=-16)
    # Recessed horizontal panel trim
    draw_pixel_line(img, 6, 5, 61, 5, rgba("#4a2914"))
    draw_pixel_line(img, 6, 8, 61, 8, rgba("#9b5d33"))
    # Steel kick/hinge plates on left pivot
    fill_textured_rect(img, 2, 3, 8, 11, rgba("#475569"), jitter=4, seed=961, bevel_top=12, bevel_bot=-10)
    # Brass handle & lock plate near right latch edge
    fill_textured_rect(img, 55, 4, 62, 10, rgba("#334155"), jitter=3, seed=962)
    fill_textured_rect(img, 57, 6, 61, 8, rgba("#e5b84b"), jitter=4, seed=963, bevel_top=14, bevel_bot=-10)
    return apply_outline(img)


def make_roof_hvac() -> Image.Image:
    """44x32 weathered rooftop HVAC unit with recessed fan grille & slats."""
    img = Image.new("RGBA", (44, 32), CLEAR)
    # Shadow skirt
    fill_textured_rect(img, 3, 26, 42, 30, rgba("#0c1016", 150), jitter=0, seed=970, bevel_top=0, bevel_bot=0)
    # Main steel housing
    fill_textured_rect(img, 3, 4, 41, 27, rgba("#5a6778"), jitter=6, seed=971, bevel_top=18, bevel_bot=-16)
    # Top recessed deck
    fill_textured_rect(img, 5, 6, 39, 23, rgba("#465261"), jitter=5, seed=972, bevel_top=-8, bevel_bot=10)
    # Circular fan housing (left)
    draw = ImageDraw.Draw(img)
    draw.ellipse((8, 8, 22, 22), fill=rgba("#1b232e"), outline=rgba("#2b3544"))
    draw.line((10, 15, 20, 15), fill=rgba("#3b4757"), width=2)
    draw.line((15, 10, 15, 20), fill=rgba("#3b4757"), width=2)
    draw.ellipse((13, 13, 17, 17), fill=rgba("#64748b"))
    # Louvered side vents (right)
    fill_textured_rect(img, 25, 8, 37, 21, rgba("#252f3d"), jitter=3, seed=973)
    for vy in (10, 13, 16, 19):
        draw_pixel_line(img, 26, vy, 36, vy, rgba("#6b798b"))
    add_rust_speckles(img, 4, 5, 40, 26, density=0.08, seed=974)
    return apply_outline(img)


def make_roof_skylight() -> Image.Image:
    """44x30 steel-framed rooftop skylight with wet cyan reflection & crack."""
    img = Image.new("RGBA", (44, 30), CLEAR)
    fill_textured_rect(img, 3, 3, 41, 27, rgba("#2c3644"), jitter=5, seed=975, bevel_top=16, bevel_bot=-16)
    # Dual glass panes
    fill_textured_rect(img, 6, 6, 21, 24, rgba("#133348"), jitter=5, seed=976, bevel_top=-8, bevel_bot=8)
    fill_textured_rect(img, 23, 6, 38, 24, rgba("#163a52"), jitter=5, seed=977, bevel_top=-8, bevel_bot=8)
    # Diagonal sky glints
    draw_pixel_line(img, 8, 9, 14, 15, rgba("#67c8f5", 170))
    draw_pixel_line(img, 9, 8, 16, 15, rgba("#bae6fd", 130))
    draw_pixel_line(img, 26, 9, 32, 15, rgba("#67c8f5", 160))
    # Hairline glass crack on right pane
    draw_pixel_line(img, 35, 10, 30, 17, rgba("#08131d"))
    draw_pixel_line(img, 30, 17, 33, 22, rgba("#08131d"))
    return apply_outline(img)


def make_roof_vent() -> Image.Image:
    """20x20 square industrial rooftop exhaust vent stack."""
    img = Image.new("RGBA", (20, 20), CLEAR)
    fill_textured_rect(img, 2, 2, 18, 18, rgba("#475569"), jitter=5, seed=978, bevel_top=16, bevel_bot=-16)
    fill_textured_rect(img, 5, 5, 15, 15, rgba("#141b26"), jitter=3, seed=979, bevel_top=-10, bevel_bot=8)
    for sy in (7, 10, 13):
        draw_pixel_line(img, 6, sy, 13, sy, rgba("#334155"))
    add_rust_speckles(img, 3, 3, 17, 17, density=0.07, seed=980)
    return apply_outline(img)


def make_door_awning() -> Image.Image:
    """84x14 neutral corrugated storefront awning (tinted via Sprite2D.modulate)."""
    img = Image.new("RGBA", (84, 14), CLEAR)
    fill_textured_rect(img, 2, 2, 82, 12, rgba("#c8d0da"), jitter=5, seed=981, bevel_top=18, bevel_bot=-22)
    # Alternating awning ribs
    for x in range(4, 80, 8):
        fill_textured_rect(img, x, 3, x + 4, 11, rgba("#98a4b2"), jitter=4, seed=982 + x, bevel_top=10, bevel_bot=-16)
    # Scalloped shadow trim along front edge
    draw_pixel_line(img, 2, 11, 81, 11, rgba("#475569"))
    return apply_outline(img)


def main() -> None:
    ENV_DIR.mkdir(parents=True, exist_ok=True)
    builders: Dict[str, Image.Image] = {
        "sidewalk_tile.png": make_sidewalk_tile(),
        "road_crosswalk.png": make_road_crosswalk(),
        "asphalt_crack.png": make_asphalt_crack(),
        "manhole_cover.png": make_manhole_cover(),
        "helipad_lz.png": make_helipad_lz(),
        "jersey_barrier.png": make_jersey_barrier(),
        "sandbag_wall.png": make_sandbag_wall(),
        "dumpster.png": make_dumpster(),
        "wrecked_police_cruiser.png": make_wrecked_police_cruiser(),
        "wrecked_ambulance.png": make_wrecked_ambulance(),
        "streetlamp.png": make_streetlamp(),
        "prop_workbench.png": make_prop_workbench(),
        "prop_cot_bed.png": make_prop_cot_bed(),
        "prop_table.png": make_prop_table(),
        "prop_clinic_gurney.png": make_prop_clinic_gurney(),
        "prop_med_cabinet.png": make_prop_med_cabinet(),
        "prop_diner_booth.png": make_prop_diner_booth(),
        "prop_diner_counter.png": make_prop_diner_counter(),
        "prop_metal_shelf.png": make_prop_metal_shelf(),
        "prop_generator.png": make_prop_generator(),
        "container_police_closed.png": _make_container_sprite("#465569", "#64748b", "#38bdf8", 1001, False, "police"),
        "container_police_open.png": _make_container_sprite("#465569", "#64748b", "#38bdf8", 1001, True, "police"),
        "container_clinic_closed.png": _make_container_sprite("#cbd5e1", "#e2e8f0", "#dc2626", 1011, False, "clinic"),
        "container_clinic_open.png": _make_container_sprite("#cbd5e1", "#e2e8f0", "#dc2626", 1011, True, "clinic"),
        "container_diner_closed.png": _make_container_sprite("#8a533c", "#a86b4c", "#c84b38", 1021, False, "diner"),
        "container_diner_open.png": _make_container_sprite("#8a533c", "#a86b4c", "#c84b38", 1021, True, "diner"),
        "container_hardware_closed.png": _make_container_sprite("#55606e", "#707e8f", "#d99b26", 1031, False, "hardware"),
        "container_hardware_open.png": _make_container_sprite("#55606e", "#707e8f", "#d99b26", 1031, True, "hardware"),
        "container_street_closed.png": _make_container_sprite("#8a6844", "#a88154", "#64748b", 1041, False, "crate"),
        "container_street_open.png": _make_container_sprite("#8a6844", "#a88154", "#64748b", 1041, True, "crate"),
        "barricade_stage_3.png": make_barricade_stage(3),
        "barricade_stage_2.png": make_barricade_stage(2),
        "barricade_stage_1.png": make_barricade_stage(1),
        "door_leaf.png": make_door_leaf(),
        "roof_hvac.png": make_roof_hvac(),
        "roof_skylight.png": make_roof_skylight(),
        "roof_vent.png": make_roof_vent(),
        "door_awning.png": make_door_awning(),
    }
    for fname, img in builders.items():
        out_path = ENV_DIR / fname
        img.save(out_path, "PNG")
        print(f"Generated {out_path.relative_to(REPO_ROOT)} ({img.size[0]}x{img.size[1]})")


if __name__ == "__main__":
    main()
