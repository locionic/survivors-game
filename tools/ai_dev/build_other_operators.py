"""Package 6-frame flow_agent SpriteFrames and lobby portraits for Scout (ranger), Pyro (pyro), and Medic (knight)."""

from __future__ import annotations

import sys
from pathlib import Path
from typing import Dict, List

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_flow_weapon_sheets as bw
import build_swat_6f_sheets as seg
import build_swat_weapon_classes as bwc
import gen_sheet_2x2


def make_attack_from_walk(frames: List[Image.Image], dx: int, dy: int) -> List[Image.Image]:
    """Build a crisp 4-frame lunge/recoil attack strip from directional walk frames."""
    offsets = [(0, 0), (dx, dy), (dx * 2, dy * 2), (0, 0)]
    picks = [0, 1, 2, 0]
    out: List[Image.Image] = []
    for i in range(4):
        src = frames[picks[i] % len(frames)]
        ox, oy = offsets[i]
        canvas = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
        canvas.paste(src, (ox, oy), src)
        out.append(canvas)
    return out


def package_operator(sprite_id: str, strips: Dict[str, List[Image.Image]], cell_size: int = 64) -> None:
    custom_dir = gen_sheet_2x2.CUSTOM_TEX_DIR
    custom_dir.mkdir(parents=True, exist_ok=True)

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
            p = custom_dir / f"custom_hero_{sprite_id}_{act}_{d}.png"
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
            sub_id = f"{sprite_id}_{act}_{d}_{frame}"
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
    tres_path = custom_dir / f"hero_{sprite_id}_spriteframes.tres"
    tres_path.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"Packaged {tres_path}")

    # Update lobby portrait icon (assets/textures/hero_<sprite_id>.png) from idle_down[0]
    portrait_path = Path("assets/textures") / f"hero_{sprite_id}.png"
    strips["idle_down"][0].save(portrait_path, "PNG")
    print(f"Updated lobby portrait {portrait_path}")


def main() -> None:
    in_root = Path("tools/ai_dev/out/flow_operators")
    for sprite_id in ("ranger", "pyro", "knight"):
        odir = in_root / sprite_id
        if not (odir / "walk_right.png").is_file():
            print(f"[{sprite_id}] Missing generated sheets, skipping.")
            continue
        walk_right = bwc.extract_row_components(odir / "walk_right.png", 2, 3)
        walk_left = [im.transpose(Image.Transpose.FLIP_LEFT_RIGHT) for im in walk_right]
        walk_down = bwc.extract_row_components(odir / "walk_down.png", 2, 3)
        walk_up = bwc.extract_row_components(odir / "walk_up.png", 2, 3)

        run_right = bwc.extract_row_components(odir / "run_right.png", 2, 3)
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
            "attack_down": make_attack_from_walk(walk_down, 0, 2),
            "attack_right": make_attack_from_walk(walk_right, 2, 0),
            "attack_up": make_attack_from_walk(walk_up, 0, -2),
            "attack_left": make_attack_from_walk(walk_left, -2, 0),
        }
        seg.save_strip_and_preview(strips, odir / "final")
        package_operator(sprite_id, strips, cell_size=64)


if __name__ == "__main__":
    main()
