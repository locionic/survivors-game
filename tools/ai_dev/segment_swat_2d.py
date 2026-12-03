"""Segment the painted 3-view SWAT turnaround into clean 2D cutout body parts + rig_layout.json."""

from __future__ import annotations

import json
from collections import deque
from pathlib import Path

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
    # Clean 1px semi-white JPEG fringe touching background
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
        fringe = alpha & bright & adj_bg
        out[fringe] = [0, 0, 0, 0]
    # Clean any enclosed pure-white gap between boots in lower 35% of image
    white_gap = (out[:, :, 3] > 0) & (out[:, :, 0] > 235) & (out[:, :, 1] > 235) & (out[:, :, 2] > 235)
    white_gap[: int(h * 0.65), :] = False
    out[white_gap] = [0, 0, 0, 0]
    return out


def segment_turnaround(src_path: Path, out_dir: Path) -> None:
    out_dir.mkdir(parents=True, exist_ok=True)
    im = Image.open(src_path).convert("RGBA")
    arr = remove_white_bg(np.array(im))
    h, w, _ = arr.shape
    fg = arr[:, :, 3] > 0

    col_has = fg.any(axis=0)
    segs = []
    in_seg = False
    start = 0
    for x in range(w):
        if col_has[x] and not in_seg:
            in_seg = True
            start = x
        elif not col_has[x] and in_seg:
            in_seg = False
            segs.append((start, x))
    if in_seg:
        segs.append((start, w))
    assert len(segs) == 3, f"Expected 3 views, got {segs}"

    view_names = ["down", "right", "up"]
    # Normalized cut fractions (fx0, fy0, fx1, fy1, pivot_fx, pivot_fy, y_depth, parent_part)
    # 2-joint arms (uarm + farm) and 2-joint legs (thigh + shin) with joint overlap so bending never gaps!
    cuts_spec = {
        "down": {
            "head":   (0.24, 0.00, 0.76, 0.29, 0.50, 0.27, -0.03, "torso"),
            "torso":  (0.20, 0.25, 0.80, 0.69, 0.50, 0.62,  0.00, "pelvis"),
            "uarm_L": (0.00, 0.26, 0.23, 0.52, 0.19, 0.33, -0.02, "torso"),
            "farm_L": (0.00, 0.47, 0.23, 0.73, 0.12, 0.50, -0.025, "uarm_L"),
            "uarm_R": (0.77, 0.26, 1.00, 0.52, 0.81, 0.33, -0.02, "torso"),
            "farm_R": (0.77, 0.47, 1.00, 0.73, 0.88, 0.50, -0.025, "uarm_R"),
            "thigh_L":(0.14, 0.66, 0.50, 0.83, 0.35, 0.67,  0.03, "pelvis"),
            "shin_L": (0.14, 0.78, 0.50, 1.00, 0.33, 0.81,  0.025, "thigh_L"),
            "thigh_R":(0.50, 0.66, 0.86, 0.83, 0.65, 0.67,  0.03, "pelvis"),
            "shin_R": (0.50, 0.78, 0.86, 1.00, 0.67, 0.81,  0.025, "thigh_R"),
        },
        "up": {
            "head":   (0.24, 0.00, 0.76, 0.29, 0.50, 0.27, -0.03, "torso"),
            "torso":  (0.20, 0.25, 0.80, 0.69, 0.50, 0.62,  0.00, "pelvis"),
            "uarm_L": (0.00, 0.26, 0.23, 0.52, 0.19, 0.33, -0.02, "torso"),
            "farm_L": (0.00, 0.47, 0.23, 0.73, 0.12, 0.50, -0.025, "uarm_L"),
            "uarm_R": (0.77, 0.26, 1.00, 0.52, 0.81, 0.33, -0.02, "torso"),
            "farm_R": (0.77, 0.47, 1.00, 0.73, 0.88, 0.50, -0.025, "uarm_R"),
            "thigh_L":(0.14, 0.66, 0.50, 0.83, 0.35, 0.67,  0.03, "pelvis"),
            "shin_L": (0.14, 0.78, 0.50, 1.00, 0.33, 0.81,  0.025, "thigh_L"),
            "thigh_R":(0.50, 0.66, 0.86, 0.83, 0.65, 0.67,  0.03, "pelvis"),
            "shin_R": (0.50, 0.78, 0.86, 1.00, 0.67, 0.81,  0.025, "thigh_R"),
        },
        "right": {
            "head":   (0.24, 0.00, 0.80, 0.29, 0.50, 0.26, -0.03, "torso"),
            "torso":  (0.00, 0.23, 0.84, 0.68, 0.48, 0.62,  0.01, "pelvis"),
            "uarm_L": (0.79, 0.31, 1.00, 0.52, 0.81, 0.35,  0.04, "torso"),
            "farm_L": (0.79, 0.48, 1.00, 0.70, 0.86, 0.51,  0.035, "uarm_L"),
            "uarm_R": (0.19, 0.26, 0.49, 0.53, 0.36, 0.34, -0.04, "torso"),
            "farm_R": (0.19, 0.48, 0.49, 0.73, 0.34, 0.51, -0.045, "uarm_R"),
            "thigh_L":(0.49, 0.65, 0.88, 0.84, 0.60, 0.66,  0.03, "pelvis"),
            "shin_L": (0.49, 0.79, 0.88, 1.00, 0.63, 0.82,  0.025, "thigh_L"),
            "thigh_R":(0.18, 0.65, 0.54, 0.84, 0.40, 0.66, -0.02, "pelvis"),
            "shin_R": (0.18, 0.79, 0.54, 1.00, 0.37, 0.82, -0.025, "thigh_R"),
        },
    }

    target_h_bu = 1.38  # matches ~55px tall in 1.60 BU ortho cam
    layout: dict = {"target_h_bu": target_h_bu, "views": {}}
    debug_panels = []

    for vname, (vx0, vx1) in zip(view_names, segs):
        sub_fg = fg[:, vx0:vx1]
        ys = np.where(sub_fg.any(axis=1))[0]
        vy0, vy1 = int(ys[0]), int(ys[-1]) + 1
        vw, vh = vx1 - vx0, vy1 - vy0
        view_rgba = arr[vy0:vy1, vx0:vx1]
        Image.fromarray(view_rgba, "RGBA").save(out_dir / f"full_{vname}.png")

        bu_per_px = target_h_bu / float(vh)
        view_info = {"vw": vw, "vh": vh, "bu_per_px": bu_per_px, "parts": {}}

        dbg = Image.fromarray(view_rgba, "RGBA").copy()
        draw = ImageDraw.Draw(dbg)
        colors = {
            "head": (255, 80, 80, 255),
            "torso": (80, 255, 80, 255),
            "uarm_L": (80, 180, 255, 255),
            "farm_L": (140, 210, 255, 255),
            "uarm_R": (255, 220, 80, 255),
            "farm_R": (255, 240, 150, 255),
            "thigh_L": (255, 80, 255, 255),
            "shin_L": (255, 160, 255, 255),
            "thigh_R": (80, 255, 255, 255),
            "shin_R": (160, 255, 255, 255),
        }

        for pname, (fx0, fy0, fx1, fy1, pfx, pfy, y_depth, parent_part) in cuts_spec[vname].items():
            px0 = max(0, int(round(fx0 * vw)))
            py0 = max(0, int(round(fy0 * vh)))
            px1 = min(vw, int(round(fx1 * vw)))
            py1 = min(vh, int(round(fy1 * vh)))
            part_img = Image.fromarray(view_rgba[py0:py1, px0:px1], "RGBA")
            part_file = f"{vname}_{pname}.png"
            part_img.save(out_dir / part_file)

            piv_x_px = pfx * vw
            piv_y_px = pfy * vh
            # World coordinates in Blender X-Z plane (character center X=0, bottom Z=0.05)
            piv_x_bu = (piv_x_px - vw * 0.5) * bu_per_px
            piv_z_bu = (vh - piv_y_px) * bu_per_px + 0.05
            # Part quad bounds relative to pivot
            q_x0 = (px0 - piv_x_px) * bu_per_px
            q_x1 = (px1 - piv_x_px) * bu_per_px
            q_z0 = (piv_y_px - py1) * bu_per_px
            q_z1 = (piv_y_px - py0) * bu_per_px

            view_info["parts"][pname] = {
                "file": part_file,
                "parent": parent_part,
                "pivot_xz": [piv_x_bu, piv_z_bu],
                "quad_xz": [q_x0, q_z0, q_x1, q_z1],
                "y_depth": y_depth,
            }
            c = colors[pname]
            draw.rectangle([px0, py0, px1 - 1, py1 - 1], outline=c, width=3)
            draw.ellipse([piv_x_px - 6, piv_y_px - 6, piv_x_px + 6, piv_y_px + 6], fill=c)

        debug_panels.append(dbg)
        layout["views"][vname] = view_info

    (out_dir / "rig_layout.json").write_text(json.dumps(layout, indent=2), encoding="utf-8")
    max_h = max(p.height for p in debug_panels)
    total_w = sum(p.width for p in debug_panels) + 40
    canvas = Image.new("RGBA", (total_w, max_h), (30, 34, 42, 255))
    x_cur = 0
    for p in debug_panels:
        canvas.paste(p, (x_cur, 0), p)
        x_cur += p.width + 20
    canvas.save(out_dir / "parts_debug.png")
    print(f"Segmented 3 views into {out_dir}")


if __name__ == "__main__":
    segment_turnaround(
        Path("/home/codespace/.gemini/antigravity-cli/brain/0ece0753-4fbe-4f7f-9439-5932b8904bbb/swat_turnaround_v2_1796291246817.jpg"),
        Path("tools/ai_dev/out/modal_swat_2d/parts"),
    )
