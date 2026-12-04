"""Generate short attack clips via flow_agent and extract head-aligned 64x64 attack contact sheets."""

from __future__ import annotations

import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_swat_6f_sheets as seg
import flow_clip_to_sprites as fc
import tailscale_apis


def main() -> None:
    out_raw = Path("tools/ai_dev/out/video_raw")
    out_raw.mkdir(parents=True, exist_ok=True)

    specs = [
        (
            "attack_right",
            "tools/ai_dev/out/modal_swat_2d/parts/full_right.png",
            "Locked static orthographic 2D camera, zero camera movement, zero zoom, pure solid white #FFFFFF background, "
            "no floor, no shadows. The 2D pixel-art character performs a crisp martial-arts form / athletic forward arm-reach "
            "lunge facing right: brief shoulder coil back, fast energetic right arm extension forward with torso twist and "
            "front knee step, then smooth return to standing ready stance. "
            "Keep exact pixel-art style, slate-blue uniform, charcoal vest, cyan goggles, tan pouches, empty gloved hands.",
        ),
        (
            "attack_down",
            "tools/ai_dev/out/modal_swat_2d/parts/full_down.png",
            "Locked static orthographic 2D camera, zero camera movement, zero zoom, pure solid white #FFFFFF background, "
            "no floor, no shadows. Facing STRAIGHT TOWARD the viewer, the 2D pixel-art character performs a crisp "
            "martial-arts form / athletic forward arm extension toward the viewer: brief shoulder coil, fast forward right-arm "
            "reach with torso twist and front step, then smooth return to ready stance. Keep symmetrical front-facing camera.",
        ),
        (
            "attack_up",
            "tools/ai_dev/out/modal_swat_2d/parts/full_up.png",
            "Locked static orthographic 2D camera, zero camera movement, zero zoom, pure solid white #FFFFFF background, "
            "no floor, no shadows. Facing STRAIGHT AWAY from the viewer showing his tactical backpack, the 2D pixel-art "
            "character performs a crisp martial-arts form / athletic forward arm extension away from camera: brief shoulder "
            "coil, fast right-arm reach with torso twist, then smooth return to ready stance.",
        ),
    ]

    for key, part_path, prompt in specs:
        mp4_path = out_raw / f"swat_{key}.mp4"
        if not mp4_path.is_file():
            ref_png = fc.make_locked_ref_frame(Path(part_path), out_raw / f"swat_{key}_start.png")
            tailscale_apis.generate_video(
                prompt=prompt,
                out_path=mp4_path,
                aspect="landscape",
                duration=10,
                start_path=ref_png,
                timeout=360.0,
            )
        fc.extract_video_contact_sheet(mp4_path, out_raw, sample_count=24)


if __name__ == "__main__":
    main()