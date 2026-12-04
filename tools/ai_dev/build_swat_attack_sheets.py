"""Extract and head-center-align 4-frame artist-posed SWAT attack strips (2x2 -> 64x64 strips)."""

from __future__ import annotations

import sys
from pathlib import Path
from typing import List

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_swat_6f_sheets as seg
import flow_clip_to_sprites as fc


def extract_attack_2x2(src_path: Path, target_h_px: int = 56, bottom_y: int = 62) -> List[Image.Image]:
    im = Image.open(src_path).convert("RGBA")
    w, h = im.size
    cw, ch = w / 2.0, h / 2.0
    raw_cells: List[Image.Image] = []
    for r in range(2):
        for c in range(2):
            x0, y0 = int(round(c * cw)), int(round(r * ch))
            x1, y1 = int(round((c + 1) * cw)), int(round((r + 1) * ch))
            arr = seg.remove_white_bg(np.array(im.crop((x0, y0, x1, y1))))
            cell = Image.fromarray(arr, "RGBA")
            bbox = cell.getbbox()
            if bbox:
                cell = cell.crop(bbox)
            raw_cells.append(cell)

    # Anchor scale to F3 (Recover upright pose) so raised arms in F1/F2 never shrink the character!
    ref_h = float(raw_cells[-1].height)
    scale = target_h_px / ref_h

    out_frames: List[Image.Image] = []
    for cell in raw_cells:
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

        # Anchor horizontally by helmet/head center (top 28% of body, or y in [0..int(56*0.28)] from top of head)
        # Find top of helmet (first row with >=3 opaque pixels) so raised arm doesn't skew head band!
        row_counts = alpha.sum(axis=1)
        head_top = int(np.argmax(row_counts >= 4))
        band = alpha[head_top : min(nh, head_top + 15), :]
        xs = np.where(band.any(axis=0))[0]
        head_cx = float(np.median(xs)) if len(xs) else nw * 0.5

        clean = Image.fromarray(arr, "RGBA")
        canvas = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
        paste_x = max(0, min(64 - nw, int(round(32.0 - head_cx))))
        paste_y = max(0, bottom_y - nh)
        canvas.paste(clean, (paste_x, paste_y), clean)
        out_frames.append(canvas)
    return out_frames


def main() -> None:
    brain = Path("/home/codespace/.gemini/antigravity-cli/brain/0ece0753-4fbe-4f7f-9439-5932b8904bbb")
    out_dir = Path("tools/ai_dev/out/modal_swat_attack")
    out_dir.mkdir(parents=True, exist_ok=True)

    attack_right = extract_attack_2x2(brain / "swat_attack_right_sheet_1796349251068.jpg")
    attack_left = [im.transpose(Image.Transpose.FLIP_LEFT_RIGHT) for im in attack_right]
    attack_down = extract_attack_2x2(brain / "swat_attack_down_sheet_v2_1796349312221.jpg")
    attack_up = extract_attack_2x2(brain / "swat_attack_up_2x2_v3_1796349336373.jpg")

    strips = {
        "attack_down": attack_down,
        "attack_right": attack_right,
        "attack_up": attack_up,
        "attack_left": attack_left,
    }

    scale = 2
    cw, ch = 64 * scale, 64 * scale
    label_w = 150
    sheet = Image.new("RGBA", (label_w + cw * 4, 36 + ch * 4), (24, 27, 34, 255))
    draw = ImageDraw.Draw(sheet)
    for f in range(4):
        draw.text((label_w + f * cw + 52, 10), f"F{f}", fill=(200, 210, 225, 255))
    for r_idx, (name, frames) in enumerate(strips.items()):
        strip = Image.new("RGBA", (64 * 4, 64), (0, 0, 0, 0))
        y = 36 + r_idx * ch
        draw.text((12, y + ch // 2 - 6), name.upper(), fill=(210, 220, 235, 255))
        for f_idx, im in enumerate(frames):
            strip.paste(im, (f_idx * 64, 0))
            zoomed = im.resize((cw, ch), Image.Resampling.NEAREST)
            sheet.paste(zoomed, (label_w + f_idx * cw, y), zoomed)
        strip.save(out_dir / f"custom_hero_{name}.png")
    sheet.save(out_dir / "preview_attack.png")
    print(f"Saved 4 attack strips + preview_attack.png to {out_dir}")


if __name__ == "__main__":
    main()