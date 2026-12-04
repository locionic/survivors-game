"""Generate flow_agent 6-frame pixel-art sheets for Scout (ranger), Pyro (pyro), and Medic (knight) with per-asset free_gemini QA."""

from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import qa_asset_gate


def main() -> None:
    out_root = Path("tools/ai_dev/out/flow_operators")
    swat_style_ref = Path("tools/ai_dev/out/video_raw/flow_test.png")

    operators = {
        "ranger": {
            "label": "Ghost (Recon Scout)",
            "look": (
                "tactical recon scout in dark olive-charcoal hooded stealth jacket, glowing emerald-green night-vision goggles, "
                "compact chest rig, dark combat pants, and light tactical backpack"
            ),
            "weapon_right": "holding a compact black suppressed 9mm pistol forward in a two-handed recon stance",
            "weapon_down": "holding a compact black suppressed 9mm pistol diagonally in front of his chest",
            "weapon_up": "holding a compact black suppressed 9mm pistol forward in his right hand",
        },
        "pyro": {
            "label": "Blaze (Heavy Pyro)",
            "look": (
                "heavy demolition pyro operator in burnt-orange and charcoal fireproof coat, dark respirator helmet with amber visor, "
                "heavy armored shoulder pads, and red-steel fuel canister backpack"
            ),
            "weapon_right": "holding a short heavy double-barrel sawed-off shotgun / breacher cannon in both hands",
            "weapon_down": "holding a short heavy sawed-off shotgun diagonally across his chest in both hands",
            "weapon_up": "holding a short heavy sawed-off shotgun angled forward at his right side",
        },
        "knight": {
            "label": "Dr. Hayes (Combat Bio-Medic)",
            "look": (
                "combat bio-medic in slate-blue and off-white armored field jacket with a clear red medical cross patch on shoulder/chest, "
                "tactical helmet with cyan visor, and white-trim trauma med-pack on his back"
            ),
            "weapon_right": "holding a compact black 9mm tactical pistol forward in his right hand",
            "weapon_down": "holding a compact black 9mm tactical pistol in front of his chest",
            "weapon_up": "holding a compact black 9mm tactical pistol forward in his right hand",
        },
    }

    for sprite_id, spec in operators.items():
        odir = out_root / sprite_id
        odir.mkdir(parents=True, exist_ok=True)
        idle_ref = odir / "idle_right_ref.png"
        if not idle_ref.is_file():
            print(f"[{sprite_id}] Generating idle_right_ref.png with QA...")
            qa_asset_gate.generate_image_with_qa(
                prompt=(
                    f"2D pixel art top-down 3/4 character sprite matching the exact pixel art style, proportions, and scale of reference: "
                    f"{spec['look']}, standing facing TRUE RIGHT PROFILE {spec['weapon_right']}, "
                    "pure solid white #FFFFFF background, NO shadows, NO text, crisp dark pixel outline."
                ),
                out_path=idle_ref,
                expected_spec=f"Single 2D pixel-art {spec['label']} character facing RIGHT on pure white background, no text, matching SWAT scale",
                aspect="square",
                model="NARWHAL",
                ref_path=swat_style_ref,
                max_attempts=3,
            )

        jobs = [
            (
                "walk_right.png",
                f"3 columns x 2 rows (6 separated frames, top row F1..F3, bottom row F4..F6, clear white gaps between all 6 figures) on PURE SOLID WHITE (#FFFFFF), "
                f"NO grid lines, NO borders, NO text, NO floor shadows. "
                f"2D pixel-art {spec['look']} from reference walking smoothly facing TRUE RIGHT PROFILE while {spec['weapon_right']}: "
                f"distinct alternating left and right legs with bent knees across all 6 frames.",
            ),
            (
                "run_right.png",
                f"3 columns x 2 rows (6 separated frames, clear white gaps between all 6 figures) on PURE SOLID WHITE (#FFFFFF), "
                f"NO grid lines, NO borders, NO text, NO floor shadows. "
                f"2D pixel-art {spec['look']} from reference SPRINTING fast facing TRUE RIGHT PROFILE while {spec['weapon_right']}: "
                f"athletic forward sprint lean, high knee drive, alternating legs across all 6 frames.",
            ),
            (
                "walk_down.png",
                f"3 columns x 2 rows (6 separated frames, clear white gaps between all 6 figures) on PURE SOLID WHITE (#FFFFFF), "
                f"NO grid lines, NO borders, NO text, NO floor shadows. "
                f"2D pixel-art {spec['look']} from reference walking straight DOWN toward the viewer in 3/4 top-down perspective, "
                f"{spec['weapon_down']}: front face/visor visible, alternating foreshortened boots stepping toward viewer.",
            ),
            (
                "walk_up.png",
                f"3 columns x 2 rows (6 separated frames, clear white gaps between all 6 figures) on PURE SOLID WHITE (#FFFFFF), "
                f"NO grid lines, NO borders, NO text, NO floor shadows. "
                f"2D pixel-art {spec['look']} from reference walking straight UP away from the viewer in 3/4 top-down perspective, "
                f"backpack clearly visible on back, {spec['weapon_up']}: alternating boots lifting soles away from camera.",
            ),
        ]

        for fname, prompt in jobs:
            out_p = odir / fname
            if out_p.is_file():
                continue
            ref = idle_ref
            if fname in ("run_right.png", "walk_down.png") and (odir / "walk_right.png").is_file():
                ref = odir / "walk_right.png"
            elif fname == "walk_up.png" and (odir / "walk_down.png").is_file():
                ref = odir / "walk_down.png"
            print(f"[{sprite_id}] Generating {fname} with per-asset free_gemini QA (ref={ref.name})...")
            qa_asset_gate.generate_image_with_qa(
                prompt=prompt,
                out_path=out_p,
                expected_spec=f"3x2 pixel-art sprite sheet (6 well-separated frames, consistent character, clean white background, no text) for {spec['label']} {fname}",
                aspect="landscape",
                model="NARWHAL",
                ref_path=ref,
                max_attempts=3,
            )


if __name__ == "__main__":
    main()
