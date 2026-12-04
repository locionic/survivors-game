"""Generate baked-weapon SWAT sprite sheets via flow_agent (/generate/image, NARWHAL)."""

from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import tailscale_apis


def main() -> None:
    out_dir = Path("tools/ai_dev/out/flow_swat_weapons")
    out_dir.mkdir(parents=True, exist_ok=True)

    ref_right_gun = Path("tools/ai_dev/out/video_raw/flow_test.png")
    ref_turnaround = Path("/home/codespace/.gemini/antigravity-cli/brain/0ece0753-4fbe-4f7f-9439-5932b8904bbb/swat_turnaround_v2_1796291246817.jpg")

    jobs = [
        (
            "walk_right.png",
            "landscape",
            ref_right_gun,
            "3 columns x 2 rows (6 separated frames, top row left-to-right F1..F3, bottom row F4..F6) on PURE SOLID WHITE (#FFFFFF), "
            "NO grid lines, NO borders, NO text, NO floor shadows. "
            "2D pixel-art SWAT operator from reference walking smoothly facing RIGHT while holding the pump shotgun in BOTH HANDS at waist/chest ready position: "
            "alternating left and right legs with bent knees and natural stride, subtle torso bob, shotgun held steadily in two hands across all 6 frames.",
        ),
        (
            "run_right.png",
            "landscape",
            ref_right_gun,
            "3 columns x 2 rows (6 separated frames, top row left-to-right F1..F3, bottom row F4..F6) on PURE SOLID WHITE (#FFFFFF), "
            "NO grid lines, NO borders, NO text, NO floor shadows. "
            "2D pixel-art SWAT operator from reference SPRINTING / RUNNING fast facing RIGHT while gripping the pump shotgun in BOTH HANDS across his chest: "
            "forward athletic sprint lean, high knee drive, alternating left and right legs, dynamic running stride.",
        ),
        (
            "attack_right.png",
            "square",
            ref_right_gun,
            "2 columns x 2 rows (4 separated frames: Top-left Windup, Top-right Strike, Bottom-left Follow-through, Bottom-right Recover) on PURE SOLID WHITE (#FFFFFF), "
            "NO grid lines, NO borders, NO text, NO floor shadows. "
            "2D pixel-art SWAT operator from reference swinging a black TACTICAL BATON in his right hand facing RIGHT (no shotgun): "
            "F1 windup baton raised back, F2 explosive forward lunge swinging baton horizontally forward with faint motion arc, F3 follow-through swing down, F4 recover ready stance.",
        ),
        (
            "walk_down.png",
            "landscape",
            ref_turnaround,
            "3 columns x 2 rows (6 separated frames, top row F1..F3, bottom row F4..F6) on PURE SOLID WHITE (#FFFFFF), "
            "NO grid lines, NO borders, NO text, NO floor shadows. "
            "2D pixel-art SWAT operator (leftmost FRONT pose from reference) walking straight DOWN toward the viewer in 3/4 top-down perspective, "
            "holding a dark pump shotgun in BOTH HANDS diagonally across his chest/waist: alternating foreshortened boots stepping toward viewer, subtle torso sway.",
        ),
        (
            "attack_down.png",
            "square",
            ref_turnaround,
            "2 columns x 2 rows (4 separated frames: Top-left Windup, Top-right Strike, Bottom-left Follow-through, Bottom-right Recover) on PURE SOLID WHITE (#FFFFFF), "
            "NO grid lines, NO borders, NO text, NO floor shadows. "
            "2D pixel-art SWAT operator (leftmost FRONT pose from reference) facing straight DOWN toward the viewer swinging a black TACTICAL BATON: "
            "F1 windup baton raised at shoulder, F2 forward lunge swinging baton across toward viewer, F3 follow-through sweep, F4 upright ready stance.",
        ),
        (
            "walk_up.png",
            "landscape",
            ref_turnaround,
            "3 columns x 2 rows (6 separated frames, top row F1..F3, bottom row F4..F6) on PURE SOLID WHITE (#FFFFFF), "
            "NO grid lines, NO borders, NO text, NO floor shadows. "
            "2D pixel-art SWAT operator (rightmost BACK pose with tactical backpack from reference) walking straight UP away from the viewer, "
            "holding a pump shotgun angled slightly forward in his hands: alternating boots lifting soles away from camera, backpack bobbing slightly.",
        ),
        (
            "attack_up.png",
            "square",
            ref_turnaround,
            "2 columns x 2 rows (4 separated frames: Top-left Windup, Top-right Strike, Bottom-left Follow-through, Bottom-right Recover) on PURE SOLID WHITE (#FFFFFF), "
            "NO grid lines, NO borders, NO text, NO floor shadows. "
            "2D pixel-art SWAT operator (rightmost BACK pose with tactical backpack from reference) facing straight UP away from the viewer swinging a black TACTICAL BATON: "
            "F1 windup baton raised back, F2 lunge swinging baton forward/away from camera, F3 follow-through sweep, F4 upright back stance.",
        ),
    ]

    for fname, aspect, ref, prompt in jobs:
        out_p = out_dir / fname
        if out_p.is_file():
            print(f"Skipping existing {fname}")
            continue
        print(f"Generating {fname} via flow_agent...")
        tailscale_apis.generate_image(
            prompt=prompt,
            out_path=out_p,
            aspect=aspect,
            model="NARWHAL",
            ref_path=ref,
            timeout=180.0,
        )
        print(f"Saved {out_p}")


if __name__ == "__main__":
    main()