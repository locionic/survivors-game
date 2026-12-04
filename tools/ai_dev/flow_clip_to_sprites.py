"""Generate a short locked-camera walk/run clip via flow_agent and extract head-aligned 64x64 frames."""

from __future__ import annotations

import sys
from pathlib import Path
from typing import List

import cv2
import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_swat_6f_sheets as seg
import qa_asset_gate
import tailscale_apis


def make_locked_ref_frame(part_png: Path, out_png: Path, canvas_size=(1280, 720), char_h=460) -> Path:
    im = Image.open(part_png).convert("RGBA")
    scale = char_h / float(im.height)
    nw, nh = int(round(im.width * scale)), char_h
    resized = im.resize((nw, nh), Image.Resampling.NEAREST)
    bg = Image.new("RGB", canvas_size, (255, 255, 255))
    px = (canvas_size[0] - nw) // 2
    py = (canvas_size[1] - nh) // 2
    bg.paste(resized, (px, py), resized)
    out_png.parent.mkdir(parents=True, exist_ok=True)
    bg.save(out_png, "PNG")
    return out_png


def align_frame_by_head(cell: Image.Image, ref_h: float, target_h_px: int = 56, bottom_y: int = 62) -> Image.Image:
    """Scale by shared ref_h and anchor horizontally by helmet/head center (top 28%) to eliminate head jitter."""
    scale = target_h_px / ref_h
    nw = max(1, int(round(cell.width * scale)))
    nh = max(1, int(round(cell.height * scale)))
    resized = cell.resize((nw, nh), Image.Resampling.LANCZOS)
    arr = np.array(resized)
    alpha = arr[:, :, 3] > 110
    arr[~alpha] = [0, 0, 0, 0]
    arr[alpha, 3] = 255

    # Measure horizontal center of top 28% (helmet/head)
    head_band = alpha[: max(1, int(nh * 0.28)), :]
    xs = np.where(head_band.any(axis=0))[0]
    head_cx = float(xs.mean()) if len(xs) else nw * 0.5

    clean = Image.fromarray(arr, "RGBA")
    canvas = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    paste_x = int(round(32.0 - head_cx))
    paste_y = max(0, bottom_y - nh)
    canvas.paste(clean, (paste_x, paste_y), clean)
    return canvas


def extract_video_contact_sheet(mp4_path: Path, out_dir: Path, sample_count: int = 16) -> None:
    out_dir.mkdir(parents=True, exist_ok=True)
    cap = cv2.VideoCapture(str(mp4_path))
    total = int(cap.get(cv2.CAP_PROP_FRAME_COUNT))
    fps = cap.get(cv2.CAP_PROP_FPS) or 24.0
    print(f"Video {mp4_path.name}: {total} frames @ {fps:.1f} fps")

    indices = np.linspace(0, max(0, total - 1), sample_count, dtype=int)
    raw_cells: List[Image.Image] = []
    heights: List[int] = []
    for idx in indices:
        cap.set(cv2.CAP_PROP_POS_FRAMES, int(idx))
        ok, frame_bgr = cap.read()
        if not ok:
            continue
        frame_rgb = cv2.cvtColor(frame_bgr, cv2.COLOR_BGR2RGBA)
        clean_arr = seg.remove_white_bg(frame_rgb)
        cell = Image.fromarray(clean_arr, "RGBA")
        bbox = cell.getbbox()
        if bbox:
            cell = cell.crop(bbox)
            heights.append(cell.height)
            raw_cells.append(cell)
    cap.release()

    ref_h = float(np.median(heights)) if heights else 1.0
    aligned = [align_frame_by_head(c, ref_h) for c in raw_cells]

    # Save 2x contact sheet of all sampled frames
    scale = 2
    cw, ch = 64 * scale, 64 * scale
    cols = 8
    rows = (len(aligned) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * cw, rows * (ch + 20)), (24, 27, 34, 255))
    draw = ImageDraw.Draw(sheet)
    for i, im in enumerate(aligned):
        r, c = divmod(i, cols)
        x, y = c * cw, r * (ch + 20)
        zoomed = im.resize((cw, ch), Image.Resampling.NEAREST)
        sheet.paste(zoomed, (x, y), zoomed)
        draw.text((x + 48, y + ch + 2), f"F{i} (#{indices[i]})", fill=(210, 220, 235, 255))
    sheet.save(out_dir / f"{mp4_path.stem}_contact.png")
    print(f"Saved {out_dir / f'{mp4_path.stem}_contact.png'}")
    qa_asset_gate.check_generated_asset(
        out_dir / f"{mp4_path.stem}_contact.png",
        expected_spec=f"Extracted video frames for {mp4_path.stem}: consistent character, correct facing direction, smooth alternating stride, pure background",
    )


def find_best_loop_frames(mp4_path: Path, n_out: int = 8, min_start: int = 36, min_len: int = 20, max_len: int = 52) -> List[Image.Image]:
    cap = cv2.VideoCapture(str(mp4_path))
    raw_cells: List[Image.Image] = []
    heights: List[int] = []
    while True:
        ok, frame_bgr = cap.read()
        if not ok:
            break
        frame_rgb = cv2.cvtColor(frame_bgr, cv2.COLOR_BGR2RGBA)
        clean_arr = seg.remove_white_bg(frame_rgb)
        cell = Image.fromarray(clean_arr, "RGBA")
        bbox = cell.getbbox()
        if bbox:
            cell = cell.crop(bbox)
            heights.append(cell.height)
            raw_cells.append(cell)
    cap.release()

    ref_h = float(np.median(heights)) if heights else 1.0
    aligned_imgs = [align_frame_by_head(c, ref_h) for c in raw_cells]
    aligned_arrs = [np.array(im, dtype=np.float32) for im in aligned_imgs]

    best = None
    max_start = max(min_start + 1, len(aligned_arrs) - min_len - 1)
    for start in range(min_start, min(max_start, 140), 2):
        for L in range(min_len, max_len + 1, 2):
            if start + L >= len(aligned_arrs):
                continue
            err_loop = float(np.mean(np.abs(aligned_arrs[start] - aligned_arrs[start + L])))
            diff_mid = float(np.mean(np.abs(aligned_arrs[start] - aligned_arrs[start + L // 2])))
            if diff_mid < 6.0:
                continue
            score = err_loop - 0.15 * diff_mid
            if best is None or score < best[0]:
                best = (score, start, L, err_loop, diff_mid)

    if best is None:
        start, L = min(min_start, max(0, len(aligned_imgs) - min_len - 1)), min(28, len(aligned_imgs) - 1)
    else:
        _, start, L, err_loop, diff_mid = best
        print(f"{mp4_path.name}: best loop start={start}, L={L}, err_loop={err_loop:.2f}, diff_mid={diff_mid:.2f}")

    idxs = [int(round(start + (i * L) / float(n_out))) for i in range(n_out)]
    return [aligned_imgs[min(idx, len(aligned_imgs) - 1)] for idx in idxs]


def main() -> None:
    out_raw = Path("tools/ai_dev/out/video_raw")
    out_final = Path("tools/ai_dev/out/modal_swat_video")
    out_final.mkdir(parents=True, exist_ok=True)

    specs = [
        (
            "run_right",
            "tools/ai_dev/out/modal_swat_2d/parts/full_right.png",
            "Locked static orthographic 2D camera, zero camera movement, zero zoom, pure solid white #FFFFFF background, "
            "no floor, no shadows. The 2D pixel-art SWAT operator sprints aggressively in place facing right as if on an "
            "invisible treadmill: slight forward sprint lean, high knee drive, pumping bent elbows, alternating left and right legs. "
            "Keep exact pixel-art style, slate-blue uniform, charcoal vest, cyan goggles, tan pouches, empty gloved hands.",
        ),
        (
            "run_up",
            "tools/ai_dev/out/modal_swat_2d/parts/full_up.png",
            "Locked static orthographic 2D camera, zero camera movement, zero zoom, pure solid white #FFFFFF background, "
            "no floor, no shadows. The 2D pixel-art SWAT operator runs in place facing straight away from the camera: "
            "alternating left and right boots kicking back showing soles, bent pumping empty gloved arms, subtle backpack bounce. "
            "Keep exact pixel-art style, slate-blue uniform, tactical backpack, helmet.",
        ),
    ]

    strips: dict[str, List[Image.Image]] = {}
    # Extract walk_right / walk_left from already-generated swat_walk_right.mp4
    walk_right_frames = find_best_loop_frames(out_raw / "swat_walk_right.mp4", n_out=8)
    strips["walk_right"] = walk_right_frames
    strips["walk_left"] = [im.transpose(Image.Transpose.FLIP_LEFT_RIGHT) for im in walk_right_frames]

    for key, part_path, prompt in specs:
        mp4_path = out_raw / f"swat_{key}.mp4"
        if not mp4_path.is_file():
            ref_png = make_locked_ref_frame(Path(part_path), out_raw / f"swat_{key}_start.png")
            tailscale_apis.generate_video(
                prompt=prompt,
                out_path=mp4_path,
                aspect="landscape",
                duration=10,
                start_path=ref_png,
                timeout=360.0,
            )
        frames = find_best_loop_frames(mp4_path, n_out=8)
        strips[key] = frames
        if key == "run_right":
            strips["run_left"] = [im.transpose(Image.Transpose.FLIP_LEFT_RIGHT) for im in frames]

    # Head-center-align walk_down, walk_up, idle, attack (and front-facing run_down) so ZERO head jitter anywhere
    prev_dir = Path("tools/ai_dev/out/modal_swat_6f")
    for p in sorted(prev_dir.glob("custom_hero_*.png")):
        name = p.stem.replace("custom_hero_", "")
        if name not in strips:
            im = Image.open(p).convert("RGBA")
            n = max(1, im.width // 64)
            raw_list = []
            heights = []
            for i in range(n):
                cell = im.crop((i * 64, 0, (i + 1) * 64, 64))
                bbox = cell.getbbox()
                if bbox:
                    cell = cell.crop(bbox)
                    heights.append(cell.height)
                raw_list.append(cell)
            ref_h = float(np.median(heights)) if heights else 56.0
            strips[name] = [align_frame_by_head(c, ref_h) for c in raw_list]

    seg.save_strip_and_preview(strips, out_final)


if __name__ == "__main__":
    main()