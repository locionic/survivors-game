"""Extract, defringe, align, and downscale artist-posed multi-frame SWAT sprite sheets to 64x64."""

from __future__ import annotations

from collections import deque
from pathlib import Path
from typing import List, Tuple

import numpy as np
from PIL import Image, ImageDraw


def remove_white_bg(arr: np.ndarray) -> np.ndarray:
    """Flood-fill white background from borders and defringe JPEG white edges."""
    h, w, _ = arr.shape
    is_white = (arr[:, :, 0] > 225) & (arr[:, :, 1] > 225) & (arr[:, :, 2] > 225)
    bg = np.zeros((h, w), dtype=bool)
    q: deque[tuple[int, int]] = deque()
    for x in range(w):
        if is_white[0, x]:
            bg[0, x] = True
            q.append((0, x))
        if is_white[h - 1, x]:
            bg[h - 1, x] = True
            q.append((h - 1, x))
    for y in range(h):
        if is_white[y, 0]:
            bg[y, 0] = True
            q.append((y, 0))
        if is_white[y, w - 1]:
            bg[y, w - 1] = True
            q.append((y, w - 1))
    while q:
        cy, cx = q.popleft()
        for dy, dx in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
            ny, nx = cy + dy, cx + dx
            if 0 <= ny < h and 0 <= nx < w and not bg[ny, nx] and is_white[ny, nx]:
                bg[ny, nx] = True
                q.append((ny, nx))

    out = arr.copy()
    out[bg] = [0, 0, 0, 0]
    for _ in range(2):
        alpha = out[:, :, 3] > 0
        bright = (out[:, :, 0].astype(int) + out[:, :, 1].astype(int) + out[:, :, 2].astype(int)) > 520
        adj_bg = np.zeros((h, w), dtype=bool)
        for dy, dx in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
            shifted = np.ones((h, w), dtype=bool)
            y0, y1 = max(0, dy), h + min(0, dy)
            x0, x1 = max(0, dx), w + min(0, dx)
            shifted[y0:y1, x0:x1] = ~alpha[y0 - dy : y1 - dy, x0 - dx : x1 - dx]
            adj_bg |= shifted
        out[alpha & bright & adj_bg] = [0, 0, 0, 0]

    # Clean enclosed white pockets between arms/legs below head (y > 35% of height)
    white_gap = (out[:, :, 3] > 0) & (out[:, :, 0] > 230) & (out[:, :, 1] > 230) & (out[:, :, 2] > 230)
    white_gap[: int(h * 0.35), :] = False
    out[white_gap] = [0, 0, 0, 0]
    return out


def extract_grid_cells(
    src_path: Path,
    rows: int,
    cols: int,
    keep_indices: List[int] | None = None,
    target_h_px: int = 56,
    bottom_y: int = 62,
) -> List[Image.Image]:
    im = Image.open(src_path).convert("RGBA")
    w, h = im.size
    cw, ch = w / float(cols), h / float(rows)

    raw_cells: List[Image.Image] = []
    heights: List[int] = []
    for r in range(rows):
        for c in range(cols):
            idx = r * cols + c
            if keep_indices is not None and idx not in keep_indices:
                continue
            x0, y0 = int(round(c * cw)), int(round(r * ch))
            x1, y1 = int(round((c + 1) * cw)), int(round((r + 1) * ch))
            cell_arr = remove_white_bg(np.array(im.crop((x0, y0, x1, y1))))
            cell = Image.fromarray(cell_arr, "RGBA")
            bbox = cell.getbbox()
            if bbox:
                cell = cell.crop(bbox)
                heights.append(cell.height)
            raw_cells.append(cell)

    # Use median height so relative vertical bob is preserved across frames!
    ref_h = float(np.median(heights)) if heights else 1.0
    scale = target_h_px / ref_h

    out_frames: List[Image.Image] = []
    for cell in raw_cells:
        nw = max(1, int(round(cell.width * scale)))
        nh = max(1, int(round(cell.height * scale)))
        # Clamp if wider than 60px
        if nw > 60:
            s2 = 60.0 / nw
            nw = 60
            nh = max(1, int(round(nh * s2)))
        resized = cell.resize((nw, nh), Image.Resampling.LANCZOS)
        arr = np.array(resized)
        alpha = arr[:, :, 3] > 110
        arr[~alpha] = [0, 0, 0, 0]
        arr[alpha, 3] = 255
        clean = Image.fromarray(arr, "RGBA")
        canvas = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
        paste_x = (64 - nw) // 2
        paste_y = max(0, bottom_y - nh)
        canvas.paste(clean, (paste_x, paste_y), clean)
        out_frames.append(canvas)
    return out_frames


def save_strip_and_preview(strips: dict[str, List[Image.Image]], out_dir: Path) -> None:
    out_dir.mkdir(parents=True, exist_ok=True)
    max_f = max(len(v) for v in strips.values())
    scale = 2
    cw, ch = 64 * scale, 64 * scale
    label_w = 150
    sheet = Image.new("RGBA", (label_w + cw * max_f, 36 + ch * len(strips)), (24, 27, 34, 255))
    draw = ImageDraw.Draw(sheet)
    for f in range(max_f):
        draw.text((label_w + f * cw + 52, 10), f"F{f}", fill=(200, 210, 225, 255))

    for r_idx, (name, frames) in enumerate(strips.items()):
        strip = Image.new("RGBA", (64 * len(frames), 64), (0, 0, 0, 0))
        y = 36 + r_idx * ch
        draw.text((12, y + ch // 2 - 6), name.upper(), fill=(210, 220, 235, 255))
        for f_idx, im in enumerate(frames):
            strip.paste(im, (f_idx * 64, 0))
            zoomed = im.resize((cw, ch), Image.Resampling.NEAREST)
            sheet.paste(zoomed, (label_w + f_idx * cw, y), zoomed)
        strip.save(out_dir / f"custom_hero_{name}.png")
    sheet.save(out_dir / "preview_6f.png")
    print(f"Saved {len(strips)} strips + preview_6f.png to {out_dir}")


def build_all() -> None:
    brain = Path("/home/codespace/.gemini/antigravity-cli/brain/0ece0753-4fbe-4f7f-9439-5932b8904bbb")
    out_dir = Path("tools/ai_dev/out/modal_swat_6f")
    existing_2d = Path("tools/ai_dev/out/modal_swat_2d_tex")

    walk_right = extract_grid_cells(brain / "swat_walk_right_sheet_v3_1796313732749.jpg", 2, 3)
    walk_left = [im.transpose(Image.Resampling.FLIP_LEFT_RIGHT if hasattr(Image.Resampling, "FLIP_LEFT_RIGHT") else Image.Transpose.FLIP_LEFT_RIGHT) for im in walk_right]
    # Skip index 5 (row 1 col 1 = idx 5) in walk_down_v2 where the character turned slightly sideways
    walk_down = extract_grid_cells(brain / "swat_walk_down_sheet_v2_1796313698647.jpg", 2, 4, keep_indices=[0, 1, 2, 4, 6, 7])
    walk_up = extract_grid_cells(brain / "swat_walk_up_sheet_1796313681872.jpg", 2, 4)

    run_right = extract_grid_cells(brain / "swat_sprint_down_6frame_1796313703625.jpg", 2, 3)
    run_left = [im.transpose(Image.Transpose.FLIP_LEFT_RIGHT) for im in run_right]
    # Derive high-energy 6-frame run_down & run_up from walk_down / walk_up with subtle sprint squash/lean
    def make_sprint_from_walk(frames: List[Image.Image]) -> List[Image.Image]:
        res = []
        for idx, im in enumerate(frames[:6]):
            # Slight vertical bounce on passing frames (1, 4)
            shift_y = -2 if idx in (1, 4) else 0
            c = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
            c.paste(im, (0, shift_y), im)
            res.append(c)
        return res

    run_down = make_sprint_from_walk(walk_down)
    run_up = make_sprint_from_walk([walk_up[i] for i in [0, 1, 2, 4, 5, 6]])

    strips = {
        "walk_down": walk_down,
        "walk_right": walk_right,
        "walk_up": walk_up,
        "walk_left": walk_left,
        "run_down": run_down,
        "run_right": run_right,
        "run_up": run_up,
        "run_left": run_left,
    }
    # Keep clean idle & attack strips from modal_swat_2d_tex
    for act in ("idle", "attack"):
        for d in ("down", "right", "up", "left"):
            p = existing_2d / f"custom_hero_{act}_{d}.png"
            if p.is_file():
                im = Image.open(p).convert("RGBA")
                n = max(1, im.width // 64)
                strips[f"{act}_{d}"] = [im.crop((i * 64, 0, (i + 1) * 64, 64)) for i in range(n)]

    save_strip_and_preview(strips, out_dir)


if __name__ == "__main__":
    build_all()
