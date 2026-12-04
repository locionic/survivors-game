"""Generate flow_agent baked-weapon SWAT sheets for pistol/smg, rifle, and heavy (rpg/flamer) classes."""

from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import qa_asset_gate
import tailscale_apis


def main() -> None:
    out_root = Path("tools/ai_dev/out/flow_swat_classes")
    ref_turnaround = Path("/home/codespace/.gemini/antigravity-cli/brain/0ece0753-4fbe-4f7f-9439-5932b8904bbb/swat_turnaround_v2_1796291246817.jpg")
    ref_right_gun = Path("tools/ai_dev/out/video_raw/flow_test.png")

    classes = {
        "pistol": {
            "weapon_desc_right": "holding a compact black 9mm tactical pistol / SMG in a two-handed Weaver pistol stance aimed forward",
            "weapon_desc_down": "holding a compact black 9mm tactical pistol / SMG in front of his chest aimed downward/forward",
            "weapon_desc_up": "holding a compact black 9mm tactical pistol forward in his right hand",
        },
        "rifle": {
            "weapon_desc_right": "holding a long tactical hunting rifle / carbine with scope in BOTH HANDS at chest/shoulder ready position",
            "weapon_desc_down": "holding a long tactical rifle with scope diagonally across his chest in BOTH HANDS",
            "weapon_desc_up": "holding a long tactical rifle angled forward in his hands",
        },
        "heavy": {
            "weapon_desc_right": "holding a bulky olive-and-steel heavy shoulder/hip rocket launcher / flamethrower cannon in BOTH HANDS",
            "weapon_desc_down": "holding a bulky heavy launcher / flamethrower tank cannon across his waist in BOTH HANDS",
            "weapon_desc_up": "holding a bulky heavy launcher / flamethrower cannon angled forward at his right side",
        },
        "baton": {
            "weapon_desc_right": "holding a black tactical police baton / nightstick in his right hand at the ready (NO firearm, NO gun)",
            "weapon_desc_down": "holding a black tactical police baton / nightstick in his right hand at his side (NO firearm, NO gun)",
            "weapon_desc_up": "holding a black tactical police baton / nightstick in his right hand angled forward (NO firearm, NO gun)",
        },
    }

    for cls, desc in classes.items():
        cdir = out_root / cls
        cdir.mkdir(parents=True, exist_ok=True)
        idle_ref = cdir / "idle_right_ref.png"
        if not idle_ref.is_file():
            print(f"[{cls}] Generating idle_right_ref.png...")
            tailscale_apis.generate_image(
                prompt=(
                    f"2D pixel art SWAT operator from reference standing facing RIGHT while {desc['weapon_desc_right']}, "
                    "pure solid white #FFFFFF background, NO shadows, NO text, exact same helmet, cyan goggles, vest, backpack, and palette."
                ),
                out_path=idle_ref,
                aspect="square",
                model="NARWHAL",
                ref_path=ref_turnaround if cls == "baton" else ref_right_gun,
                timeout=180.0,
            )

        jobs = [
            (
                "walk_right.png",
                "landscape",
                idle_ref,
                f"3 columns x 2 rows (6 separated frames, top row F1..F3, bottom row F4..F6) on PURE SOLID WHITE (#FFFFFF), "
                f"NO grid lines, NO borders, NO text, NO floor shadows. "
                f"2D pixel-art SWAT operator from reference walking smoothly facing RIGHT while {desc['weapon_desc_right']}: "
                f"alternating left and right legs with bent knees, subtle torso bob, weapon held steadily.",
            ),
            (
                "run_right.png",
                "landscape",
                idle_ref,
                f"3 columns x 2 rows (6 separated frames, well-spaced with clear white gaps between all 6 figures) on PURE SOLID WHITE (#FFFFFF), "
                f"NO grid lines, NO borders, NO text, NO floor shadows. "
                f"2D pixel-art SWAT operator from reference SPRINTING fast facing RIGHT while {desc['weapon_desc_right']}: "
                f"forward athletic sprint lean, high knee drive, alternating left and right legs.",
            ),
            (
                "walk_down.png",
                "landscape",
                ref_turnaround,
                f"3 columns x 2 rows (6 separated frames, top row F1..F3, bottom row F4..F6) on PURE SOLID WHITE (#FFFFFF), "
                f"NO grid lines, NO borders, NO text, NO floor shadows. "
                f"2D pixel-art SWAT operator (leftmost FRONT pose from reference) walking straight DOWN toward the viewer in 3/4 top-down perspective, "
                f"{desc['weapon_desc_down']}: alternating foreshortened boots stepping toward viewer.",
            ),
            (
                "walk_up.png",
                "landscape",
                ref_turnaround,
                f"3 columns x 2 rows (6 separated frames, top row F1..F3, bottom row F4..F6) on PURE SOLID WHITE (#FFFFFF), "
                f"NO grid lines, NO borders, NO text, NO floor shadows. "
                f"2D pixel-art SWAT operator (rightmost BACK pose with tactical backpack from reference) walking straight UP away from the viewer, "
                f"{desc['weapon_desc_up']}: alternating boots lifting soles away from camera.",
            ),
        ]

        for fname, aspect, ref, prompt in jobs:
            out_p = cdir / fname
            if out_p.is_file():
                continue
            print(f"[{cls}] Generating {fname} with per-asset free_gemini QA...")
            qa_asset_gate.generate_image_with_qa(
                prompt=prompt,
                out_path=out_p,
                expected_spec=f"3x2 pixel-art sprite sheet (6 separated frames, no overlapping characters) for SWAT {cls} {fname}",
                aspect=aspect,
                model="NARWHAL",
                ref_path=ref,
                max_attempts=2,
            )


if __name__ == "__main__":
    main()