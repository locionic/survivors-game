"""Extract, head-align, and package SpriteFrames for pistol, rifle, and heavy SWAT weapon classes."""

from __future__ import annotations

import shutil
import sys
from pathlib import Path
from typing import Dict, List

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_flow_weapon_sheets as bw
import build_swat_6f_sheets as seg
import gen_sheet_2x2


def package_variant(cls: str, strips: Dict[str, List[Image.Image]], cell_size: int = 64) -> None:
    custom_dir = gen_sheet_2x2.CUSTOM_TEX_DIR
    custom_dir.mkdir(parents=True, exist_ok=True)
    target = f"hero_survivor_{cls}"

    # Write strips using custom_hero_<cls>_<act>_<dir>.png naming, then build .tres
    action_configs = [
        ("walk", 8.5, "true"),
        ("run", 11.0, "true"),
        ("idle", 5.0, "true"),
        ("attack", 12.0, "false"),
    ]
    included_sheets = []
    included_actions = []
    sheet_frame_counts = {}

    for act, fps, loop_flag in action_configs:
        for d in ("right", "left", "down", "up"):
            key = f"{act}_{d}"
            frames = strips[key]
            p = custom_dir / f"custom_hero_{cls}_{act}_{d}.png"
            strip = Image.new("RGBA", (cell_size * len(frames), cell_size), (0, 0, 0, 0))
            for i, im in enumerate(frames):
                strip.paste(im, (i * cell_size, 0))
            strip.save(p, "PNG")
            included_sheets.append((act, d, p))
            sheet_frame_counts[(act, d)] = len(frames)
        included_actions.append((act, fps, loop_flag))

    ext_ids = {}
    ext_lines = []
    for idx, (act, d, path) in enumerate(included_sheets, start=1):
        ext_id = str(idx)
        ext_ids[(act, d)] = ext_id
        ext_lines.append(f'[ext_resource type="Texture2D" path="res://assets/textures/custom/{path.name}" id="{ext_id}"]')

    sub_lines = []
    frame_ids = {}
    for act, d, _path in included_sheets:
        n_frames = sheet_frame_counts[(act, d)]
        for frame in range(n_frames):
            sub_id = f"roster_{act}_{d}_{frame}"
            frame_ids[(act, d, frame)] = sub_id
            sub_lines.extend([
                f'[sub_resource type="AtlasTexture" id="{sub_id}"]',
                f'atlas = ExtResource("{ext_ids[(act, d)]}")',
                f"region = Rect2({frame * cell_size}, 0, {cell_size}, {cell_size})",
                "",
            ])

    load_steps = 1 + len(ext_ids) + len(frame_ids)
    lines = [f'[gd_resource type="SpriteFrames" load_steps={load_steps} format=3]', ""]
    lines.extend(ext_lines)
    lines.append("")
    lines.extend(sub_lines)
    lines.append("[resource]")
    lines.append("animations = [")
    animations = []
    for act, fps, loop_flag in included_actions:
        for d in ("right", "left", "down", "up"):
            n_frames = sheet_frame_counts[(act, d)]
            frames_str = ", ".join(
                f'{{"duration": 1.0, "texture": SubResource("{frame_ids[(act, d, frame)]}")}}'
                for frame in range(n_frames)
            )
            animations.append(
                "{\n"
                f'"frames": [{frames_str}],\n'
                f'"loop": {loop_flag},\n'
                f'"name": &"{act}_{d}",\n'
                f'"speed": {fps:.1f}\n'
                "}"
            )
    lines.append(",\n".join(animations))
    lines.append("]")
    tres_path = custom_dir / f"{target}_spriteframes.tres"
    tres_path.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"Packaged {tres_path}")


def extract_row_components(src_path: Path, expected_rows: int = 2, max_per_row: int = 3) -> List[Image.Image]:
    """Slice a multi-row sheet by foreground X-projection so wide rifles/barrels never get clipped."""
    import numpy as np
    im = Image.open(src_path).convert("RGBA")
    arr = seg.remove_white_bg(np.array(im))
    h, w, _ = arr.shape
    row_h = h // expected_rows
    cells: List[Image.Image] = []
    heights: List[int] = []

    for r in range(expected_rows):
        y0 = r * row_h
        y1 = h if r == expected_rows - 1 else (r + 1) * row_h
        sub = arr[y0:y1, :]
        col_has = (sub[:, :, 3] > 0).any(axis=0)
        # Merge tiny gaps <= 10px (e.g. detached muzzle/strap pixel)
        merged = col_has.copy()
        gap = 0
        for x in range(w):
            if not col_has[x]:
                gap += 1
            else:
                if 0 < gap <= 10 and x - gap > 0:
                    merged[x - gap : x] = True
                gap = 0
        segs_x = []
        in_s = False
        sx = 0
        for x in range(w):
            if merged[x] and not in_s:
                in_s = True
                sx = x
            elif not merged[x] and in_s:
                in_s = False
                if x - sx >= 40:
                    segs_x.append((sx, x))
        if in_s and w - sx >= 40:
            segs_x.append((sx, w))
        for sx, ex in segs_x[:max_per_row]:
            cell = Image.fromarray(sub[:, sx:ex], "RGBA")
            bbox = cell.getbbox()
            if bbox:
                cell = cell.crop(bbox)
                heights.append(cell.height)
                cells.append(cell)

    # Normalize each frame individually to 56px tall if heights vary >15%, otherwise use median
    if heights:
        med = float(np.median(heights))
        use_per_frame = (max(heights) - min(heights)) > med * 0.15
        return [bw.align_body_by_head(c, float(c.height) if use_per_frame else med) for c in cells]
    return []


def main() -> None:
    in_root = Path("tools/ai_dev/out/flow_swat_classes")
    custom_dir = Path("assets/textures/custom")

    # Load shared Tactical Baton attack frames
    attack_strips: Dict[str, List[Image.Image]] = {}
    for d in ("down", "right", "up", "left"):
        p = custom_dir / f"custom_hero_attack_{d}.png"
        im = Image.open(p).convert("RGBA")
        n = max(1, im.width // 64)
        attack_strips[f"attack_{d}"] = [im.crop((i * 64, 0, (i + 1) * 64, 64)) for i in range(n)]

    for cls in ("pistol", "rifle", "heavy", "baton"):
        cdir = in_root / cls
        walk_right = extract_row_components(cdir / "walk_right.png", 2, 3)
        walk_left = [im.transpose(Image.Transpose.FLIP_LEFT_RIGHT) for im in walk_right]
        walk_down = extract_row_components(cdir / "walk_down.png", 2, 3)
        walk_up = extract_row_components(cdir / "walk_up.png", 2, 3)

        run_right = extract_row_components(cdir / "run_right.png", 2, 3)
        run_left = [im.transpose(Image.Transpose.FLIP_LEFT_RIGHT) for im in run_right]

        def sprint_from_walk(frames: List[Image.Image]) -> List[Image.Image]:
            res = []
            for idx, im in enumerate(frames):
                c = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
                c.paste(im, (0, -2 if idx in (1, 4) else 0), im)
                res.append(c)
            return res

        run_down = sprint_from_walk(walk_down)
        run_up = sprint_from_walk(walk_up)

        idle_right = bw.make_idle_from_pose(walk_right[0])
        idle_left = [im.transpose(Image.Transpose.FLIP_LEFT_RIGHT) for im in idle_right]
        idle_down = bw.make_idle_from_pose(walk_down[0])
        idle_up = bw.make_idle_from_pose(walk_up[0])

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
            **attack_strips,
        }
        seg.save_strip_and_preview(strips, cdir / "final")
        package_variant(cls, strips, cell_size=64)


if __name__ == "__main__":
    main()