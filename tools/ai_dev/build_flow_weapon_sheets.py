"""Extract, head-align, and assemble baked-weapon SWAT sprite sheets from flow_agent outputs."""

from __future__ import annotations

import sys
from pathlib import Path
from typing import List

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_swat_6f_sheets as seg


def align_body_by_head(
    cell: Image.Image,
    ref_h: float,
    target_h_px: int = 56,
    bottom_y: int = 62,
    head_band_frac: float = 0.28,
) -> Image.Image:
    scale = target_h_px / ref_h
    nw = max(1, int(round(cell.width * scale)))
    nh = max(1, int(round(cell.height * scale)))
    if nw > 62:
        s2 = 62.0 / nw
        nw = 62
        nh = max(1, int(round(nh * s2)))
    resized = cell.resize((nw, nh), Image.Resampling.LANCZOS)
    arr = np.array(resized)
    alpha = arr[:, :, 3] > 110
    arr[~alpha] = [0, 0, 0, 0]
    arr[alpha, 3] = 255

    row_counts = alpha.sum(axis=1)
    head_top = int(np.argmax(row_counts >= 4))
    band_h = max(8, int(round(target_h_px * head_band_frac)))
    band = alpha[head_top : min(nh, head_top + band_h), :]
    xs = np.where(band.any(axis=0))[0]
    head_cx = float(np.median(xs)) if len(xs) else nw * 0.5

    clean = Image.fromarray(arr, "RGBA")
    canvas = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    paste_x = max(0, min(64 - nw, int(round(32.0 - head_cx))))
    paste_y = max(0, bottom_y - nh)
    canvas.paste(clean, (paste_x, paste_y), clean)
    return canvas


def extract_grid(src_path: Path, rows: int, cols: int, use_last_as_ref: bool = False) -> List[Image.Image]:
    im = Image.open(src_path).convert("RGBA")
    w, h = im.size
    cw, ch = w / float(cols), h / float(rows)
    cells: List[Image.Image] = []
    heights: List[int] = []
    for r in range(rows):
        for c in range(cols):
            x0, y0 = int(round(c * cw)), int(round(r * ch))
            x1, y1 = int(round((c + 1) * cw)), int(round((r + 1) * ch))
            arr = seg.remove_white_bg(np.array(im.crop((x0, y0, x1, y1))))
            cell = Image.fromarray(arr, "RGBA")
            bbox = cell.getbbox()
            if bbox:
                cell = cell.crop(bbox)
                heights.append(cell.height)
            cells.append(cell)
    ref_h = float(cells[-1].height) if use_last_as_ref else (float(np.median(heights)) if heights else 1.0)
    return [align_body_by_head(c, ref_h) for c in cells]


def extract_run_right_clean(src_path: Path) -> List[Image.Image]:
    """Extract the 6 non-overlapping running frames from run_right.png (skipping touching middle pair in row 0)."""
    im = Image.open(src_path).convert("RGBA")
    w, h = im.size
    mid_y = h // 2
    crops = [
        (0, 0, int(w * 0.28), mid_y),
        (int(w * 0.72), 0, w, mid_y),
        (0, mid_y, int(w * 0.25), h),
        (int(w * 0.25), mid_y, int(w * 0.50), h),
        (int(w * 0.50), mid_y, int(w * 0.75), h),
        (int(w * 0.75), mid_y, w, h),
    ]
    cells: List[Image.Image] = []
    heights: List[int] = []
    for box in crops:
        arr = seg.remove_white_bg(np.array(im.crop(box)))
        cell = Image.fromarray(arr, "RGBA")
        bbox = cell.getbbox()
        if bbox:
            cell = cell.crop(bbox)
            heights.append(cell.height)
            cells.append(cell)
    ref_h = float(np.median(heights)) if heights else 1.0
    return [align_body_by_head(c, ref_h) for c in cells]


def make_idle_from_pose(base_frame: Image.Image) -> List[Image.Image]:
    """Create a 4-frame subtle breathing idle cycle from a standing shotgun frame."""
    frames: List[Image.Image] = []
    for i in range(4):
        if i in (1, 2):
            c = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
            c.paste(base_frame, (0, 1), base_frame)
            frames.append(c)
        else:
            frames.append(base_frame.copy())
    return frames


def main() -> None:
    in_dir = Path("tools/ai_dev/out/flow_swat_weapons")
    out_dir = Path("tools/ai_dev/out/flow_swat_weapons/final")

    walk_right = extract_grid(in_dir / "walk_right.png", 2, 3)
    walk_left = [im.transpose(Image.Transpose.FLIP_LEFT_RIGHT) for im in walk_right]
    walk_down = extract_grid(in_dir / "walk_down.png", 2, 3)
    walk_up = extract_grid(in_dir / "walk_up.png", 2, 3)

    run_right = extract_run_right_clean(in_dir / "run_right.png")
    run_left = [im.transpose(Image.Transpose.FLIP_LEFT_RIGHT) for im in run_right]
    # Derive 6-frame run_down & run_up with 2px sprint bounce from walk_down / walk_up
    def sprint_from_walk(frames: List[Image.Image]) -> List[Image.Image]:
        res = []
        for idx, im in enumerate(frames):
            c = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
            c.paste(im, (0, -2 if idx in (1, 4) else 0), im)
            res.append(c)
        return res

    run_down = sprint_from_walk(walk_down)
    run_up = sprint_from_walk(walk_up)

    attack_right = extract_grid(in_dir / "attack_right.png", 2, 2, use_last_as_ref=True)
    attack_left = [im.transpose(Image.Transpose.FLIP_LEFT_RIGHT) for im in attack_right]
    attack_down = extract_grid(in_dir / "attack_down.png", 2, 2, use_last_as_ref=True)
    attack_up = extract_grid(in_dir / "attack_up.png", 2, 2, use_last_as_ref=True)

    # Idle shotgun stances from flow_test.png (right) and walk_down[0] / walk_up[0]
    idle_right_base = extract_grid(Path("tools/ai_dev/out/video_raw/flow_test.png"), 1, 1)[0]
    idle_right = make_idle_from_pose(idle_right_base)
    idle_left = [im.transpose(Image.Transpose.FLIP_LEFT_RIGHT) for im in idle_right]
    idle_down = make_idle_from_pose(walk_down[0])
    idle_up = make_idle_from_pose(walk_up[0])

    strips = {
        "walk_down": walk_down,
        "walk_right": walk_right,
        "walk_up": walk_up,
        "walk_left": walk_left,
        "run_down": run_down,
        "run_right": run_right,
        "run_up": run_up,
        "run_left": run_left,
        "idle_down": idle_down,
        "idle_right": idle_right,
        "idle_up": idle_up,
        "idle_left": idle_left,
        "attack_down": attack_down,
        "attack_right": attack_right,
        "attack_up": attack_up,
        "attack_left": attack_left,
    }
    seg.save_strip_and_preview(strips, out_dir)


if __name__ == "__main__":
    main()