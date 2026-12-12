#!/usr/bin/env python3
"""Modal.com GPU Pipeline #2: Seamless 16-Bit Building Facades + Normal Maps.

Runs on a single Modal L40S GPU (reusing cached weights in `hy3d-models-cache`):
  1. FLUX (`shuttleai/shuttle-3-diffusion`, 4 steps, Apache 2.0):
     Generates high-detail orthographic exterior front-elevation wall strips for all 6
     Z-Survivor building themes + a concrete perimeter wall top cap:
       - assets/textures/env/facade_safehouse.png    (128x20, horizontally seamless)
       - assets/textures/env/facade_clinic.png       (128x20, horizontally seamless)
       - assets/textures/env/facade_diner.png        (128x20, horizontally seamless)
       - assets/textures/env/facade_hardware.png     (128x20, horizontally seamless)
       - assets/textures/env/facade_police.png       (128x20, horizontally seamless)
       - assets/textures/env/facade_industrial.png   (128x20, horizontally seamless)
       - assets/textures/env/facade_wall_cap.png     (64x16, fully seamless concrete top cap)
     Each strip is horizontally wrapped for zero seam, downscaled cleanly to crisp 16-bit
     pixel art (24-color palette, zero muddy dither), and finished with top eaves shadow
     and foundation plinth trim so it integrates directly with Godot's 3/4 top-down roofs.
  2. Pixel-Exact Architectural Trim Sprites:
       - assets/textures/env/facade_window_boarded.png (36x14 boarded storefront window)
       - assets/textures/env/facade_step_concrete.png  (76x10 beveled concrete entry step)
       - assets/textures/env/facade_jamb.png           (6x20 reinforced doorway jamb)
  3. Depth-Anything-V2-Base Normal Maps (OpenGL +Y up for Godot 4 CanvasTexture):
     Generates matching `assets/textures/normals/env/<name>_n.png` for all 10 assets
     using toroidal horizontal Scharr derivatives on seamless strips.

Usage:
  modal run tools/ai_dev/modal_facades.py
"""
from __future__ import annotations

import io
import math
from pathlib import Path
from typing import Any, Dict, List, Tuple

import modal

app = modal.App("z-survivor-modal-facades")

vol = modal.Volume.from_name("hy3d-models-cache", create_if_missing=True)
CACHE_DIR = "/cache"
FLUX_MODEL_ID = "shuttleai/shuttle-3-diffusion"
DEPTH_MODEL_ID = "depth-anything/Depth-Anything-V2-Base-hf"

gpu_image = (
    modal.Image.debian_slim(python_version="3.11")
    .env({"HF_HOME": CACHE_DIR, "TOKENIZERS_PARALLELISM": "false"})
    .pip_install(
        "torch==2.5.1",
        "torchvision==0.20.1",
        index_url="https://download.pytorch.org/whl/cu124",
    )
    .pip_install(
        "diffusers==0.32.2",
        "transformers==4.48.3",
        "accelerate==1.2.1",
        "sentencepiece",
        "protobuf",
        "safetensors",
        "pillow",
        "numpy<2.0",
        "scipy",
    )
)

STYLE_TAIL = (
    "flat orthographic front elevation texture strip, straight head-on architectural wall surface, "
    "zero perspective distortion, weathered post-apocalyptic 16-bit pixel art game wall texture, "
    "crisp cel-shaded masonry detail, subtle grime streaks, no windows, no doors, no text, no people"
)

FACADE_SPECS: List[Dict[str, Any]] = [
    {
        "id": "facade_safehouse",
        "out_w": 128,
        "out_h": 20,
        "gen_w": 1024,
        "gen_h": 256,
        "seed": 7201,
        "tile_mode": "horiz",
        "target_luma": 84.0,
        "tint": (1.06, 0.96, 0.90),
        "n_colors": 24,
        "prompt": (
            f"Weathered warm terracotta red brick and patched mortar exterior wall with dark timber reinforcement trim and rain patina, {STYLE_TAIL}"
        ),
    },
    {
        "id": "facade_clinic",
        "out_w": 128,
        "out_h": 20,
        "gen_w": 1024,
        "gen_h": 256,
        "seed": 7202,
        "tile_mode": "horiz",
        "target_luma": 96.0,
        "tint": (0.94, 1.04, 1.03),
        "n_colors": 24,
        "prompt": (
            f"Weathered pale sage-white clinical stucco and small mint-grey exterior ceramic wall tiles with subtle rain stains and steel trim, {STYLE_TAIL}"
        ),
    },
    {
        "id": "facade_diner",
        "out_w": 128,
        "out_h": 20,
        "gen_w": 1024,
        "gen_h": 256,
        "seed": 7203,
        "tile_mode": "horiz",
        "target_luma": 92.0,
        "tint": (1.08, 0.95, 0.93),
        "n_colors": 24,
        "prompt": (
            f"Retro 1980s roadside diner exterior wall with weathered dusty crimson brick, cream enamel panels, and horizontal chrome molding stripe, {STYLE_TAIL}"
        ),
    },
    {
        "id": "facade_hardware",
        "out_w": 128,
        "out_h": 20,
        "gen_w": 1024,
        "gen_h": 256,
        "seed": 7204,
        "tile_mode": "horiz",
        "target_luma": 82.0,
        "tint": (1.04, 0.99, 0.91),
        "n_colors": 24,
        "prompt": (
            f"Weathered grey concrete cinderblock masonry wall with rusted corrugated steel kickplate and faded yellow-ochre paint stripe, {STYLE_TAIL}"
        ),
    },
    {
        "id": "facade_police",
        "out_w": 128,
        "out_h": 20,
        "gen_w": 1024,
        "gen_h": 256,
        "seed": 7205,
        "tile_mode": "horiz",
        "target_luma": 80.0,
        "tint": (0.92, 0.97, 1.08),
        "n_colors": 24,
        "prompt": (
            f"Fortified urban police precinct exterior wall made of heavy dark slate-blue concrete slabs, beveled stone blocks, and gunmetal steel band, {STYLE_TAIL}"
        ),
    },
    {
        "id": "facade_industrial",
        "out_w": 128,
        "out_h": 20,
        "gen_w": 1024,
        "gen_h": 256,
        "seed": 7206,
        "tile_mode": "horiz",
        "target_luma": 78.0,
        "tint": (1.02, 0.98, 0.95),
        "n_colors": 24,
        "prompt": (
            f"Industrial warehouse exterior wall with riveted charcoal steel cladding, weathered poured concrete panels, and warm rust streaks, {STYLE_TAIL}"
        ),
    },
    {
        "id": "facade_wall_cap",
        "out_w": 64,
        "out_h": 16,
        "gen_w": 512,
        "gen_h": 256,
        "seed": 7207,
        "tile_mode": "both",
        "target_luma": 76.0,
        "tint": (0.95, 0.98, 1.04),
        "n_colors": 18,
        "prompt": (
            "Top-down architectural concrete parapet wall cap texture, dark weathered slate concrete blocks with crisp mortar joints and subtle edge wear, flat orthographic overhead view, 16-bit pixel art style, no text"
        ),
    },
]


def _make_trim_sprites() -> Dict[str, Tuple[bytes, bool, float]]:
    """Build crisp pixel-exact facade trim sprites (window, concrete step, doorway jamb)."""
    import numpy as np
    from PIL import Image

    out: Dict[str, Tuple[bytes, bool, float]] = {}

    def _to_png(arr: np.ndarray) -> bytes:
        buf = io.BytesIO()
        Image.fromarray(arr, mode="RGBA").save(buf, "PNG", optimize=True)
        return buf.getvalue()

    def _fill(arr: np.ndarray, x: int, y: int, w: int, h: int, col: Tuple[int, int, int, int]) -> None:
        arr[max(0, y) : min(arr.shape[0], y + h), max(0, x) : min(arr.shape[1], x + w)] = col

    # 1. facade_window_boarded.png (36x14): recessed storefront window + wood planks + concrete sill
    win = np.zeros((14, 36, 4), dtype=np.uint8)
    _fill(win, 0, 0, 36, 12, (22, 27, 36, 255))       # dark steel outer frame
    _fill(win, 1, 1, 34, 10, (36, 44, 58, 255))       # inner frame bevel
    _fill(win, 2, 2, 32, 8, (24, 46, 74, 255))        # deep glass recess
    _fill(win, 3, 2, 30, 7, (38, 72, 112, 255))       # glass pane midtone
    # Diagonal specular glass glints & mullion bar
    _fill(win, 17, 2, 2, 8, (24, 30, 42, 255))
    for gx, gy in [(5, 3), (6, 3), (7, 4), (21, 3), (22, 3), (23, 4), (24, 5)]:
        win[gy, gx] = (118, 168, 212, 255)
    # Two weathered timber barricade planks nailed across window
    _fill(win, 1, 4, 34, 3, (148, 102, 58, 255))
    _fill(win, 1, 4, 34, 1, (186, 134, 78, 255))
    _fill(win, 1, 6, 34, 1, (92, 60, 34, 255))
    # Slight angled second plank accent on right half
    _fill(win, 3, 8, 30, 2, (132, 88, 48, 255))
    _fill(win, 3, 8, 30, 1, (164, 114, 64, 255))
    # Nail heads
    for nx, ny in [(3, 5), (32, 5), (5, 8), (30, 8)]:
        win[ny, nx] = (206, 214, 224, 255)
    # Concrete window sill protruding at bottom
    _fill(win, 0, 11, 36, 3, (112, 122, 136, 255))
    _fill(win, 0, 11, 36, 1, (168, 178, 192, 255))
    _fill(win, 0, 13, 36, 1, (48, 56, 68, 255))
    out["facade_window_boarded"] = (_to_png(win), False, 2.95)

    # 2. facade_step_concrete.png (76x10): weathered concrete doorway step with top lip & cracks
    rng = np.random.default_rng(7301)
    step = np.zeros((10, 76, 4), dtype=np.uint8)
    _fill(step, 0, 0, 76, 10, (24, 28, 36, 255))      # crisp 1px outer border
    _fill(step, 1, 1, 74, 8, (116, 126, 140, 255))    # concrete body
    _fill(step, 1, 1, 74, 2, (162, 172, 186, 255))    # lit top concrete tread bevel
    _fill(step, 1, 7, 74, 2, (74, 82, 96, 255))       # front riser shadow
    # Concrete slab joints & subtle pebble texture
    for jx in [25, 51]:
        _fill(step, jx, 1, 1, 8, (64, 72, 84, 255))
        _fill(step, jx + 1, 1, 1, 6, (148, 158, 172, 255))
    for y in range(2, 8):
        for x in range(2, 74):
            r = rng.random()
            if r < 0.08:
                step[y, x, :3] = np.clip(step[y, x, :3].astype(int) - 18, 30, 255)
            elif r > 0.93:
                step[y, x, :3] = np.clip(step[y, x, :3].astype(int) + 16, 0, 255)
    # Small worn crack on right side
    for cx, cy in [(60, 2), (61, 3), (62, 4), (62, 5), (63, 6)]:
        step[cy, cx] = (46, 52, 64, 255)
    out["facade_step_concrete"] = (_to_png(step), False, 2.55)

    # 3. facade_jamb.png (6x20): reinforced timber/steel doorway jamb post
    jamb = np.zeros((20, 6, 4), dtype=np.uint8)
    _fill(jamb, 0, 0, 6, 20, (24, 26, 32, 255))       # outer dark edge
    _fill(jamb, 1, 0, 4, 20, (96, 68, 46, 255))       # dark timber body
    _fill(jamb, 1, 1, 1, 18, (138, 100, 68, 255))     # left highlight
    _fill(jamb, 4, 1, 1, 18, (62, 42, 28, 255))       # right shadow
    # Steel bracket plates top, mid, bottom
    for by in [2, 10, 17]:
        _fill(jamb, 1, by, 4, 2, (84, 94, 108, 255))
        jamb[by, 2] = (158, 170, 186, 255)
    out["facade_jamb"] = (_to_png(jamb), False, 2.75)

    return out


@app.function(
    image=gpu_image,
    gpu="L40S",
    volumes={CACHE_DIR: vol},
    timeout=600,
)
def generate_facades_and_normals() -> Dict[str, Any]:
    import numpy as np
    import torch
    from diffusers import FluxPipeline
    from PIL import Image, ImageEnhance
    from scipy.ndimage import distance_transform_edt, gaussian_filter
    from transformers import AutoImageProcessor, AutoModelForDepthEstimation

    device = "cuda" if torch.cuda.is_available() else "cpu"
    print(f"[modal_facades] Loading {FLUX_MODEL_ID} on {device}...")
    pipe = FluxPipeline.from_pretrained(
        FLUX_MODEL_ID,
        torch_dtype=torch.bfloat16,
    ).to(device)
    vol.commit()

    def _make_seamless_x(arr: np.ndarray, frac: float = 0.16) -> np.ndarray:
        """Blend horizontally wrapped edge strip with cosine feathering for seamless x tiling."""
        h, w, c = arr.shape
        # Roll half-width so the original cut sits in the center, then blend original center over seam
        half = w // 2
        rolled = np.roll(arr, half, axis=1)
        blend_w = max(8, int(w * frac))
        t = np.linspace(0.0, 1.0, blend_w, dtype=np.float32)
        mask_1d = 0.5 - 0.5 * np.cos(np.pi * t)  # 0 -> 1 smoothly
        out = rolled.copy()
        # Crossfade original middle strip across the rolled seam at x = half
        start = half - blend_w // 2
        end = start + blend_w
        # Smooth bell weight peaking at 1.0 at the seam center
        bell = np.sin(np.pi * np.linspace(0.0, 1.0, blend_w, dtype=np.float32))[None, :, None]
        # Sample clean patch from left quarter of original image
        src = arr[:, w // 4 : w // 4 + blend_w, :]
        out[:, start:end, :] = rolled[:, start:end, :] * (1.0 - bell) + src * bell
        # Guarantee exact left/right pixel border continuity
        edge_avg = 0.5 * (out[:, 0, :] + out[:, -1, :])
        out[:, 0, :] = edge_avg
        out[:, -1, :] = edge_avg
        return out

    def _make_seamless_xy(arr: np.ndarray) -> np.ndarray:
        out = _make_seamless_x(arr, frac=0.18)
        out = np.transpose(_make_seamless_x(np.transpose(out, (1, 0, 2)), frac=0.20), (1, 0, 2))
        return out

    diffuse_pngs: Dict[str, Tuple[bytes, str, float]] = {}

    for spec in FACADE_SPECS:
        fid = spec["id"]
        gen = torch.Generator(device).manual_seed(int(spec["seed"]))
        raw = pipe(
            prompt=spec["prompt"],
            width=int(spec["gen_w"]),
            height=int(spec["gen_h"]),
            num_inference_steps=4,
            guidance_scale=3.5,
            max_sequence_length=256,
            generator=gen,
        ).images[0].convert("RGB")

        # High-res seamless wrap before pixel-art downscale
        raw_arr = np.array(raw, dtype=np.float32)
        if spec["tile_mode"] == "both":
            raw_arr = _make_seamless_xy(raw_arr)
        else:
            raw_arr = _make_seamless_x(raw_arr, frac=0.18)

        # Mild contrast & sharpness boost before crisp downscale
        wrapped = Image.fromarray(np.clip(raw_arr, 0, 255).astype(np.uint8), mode="RGB")
        wrapped = ImageEnhance.Contrast(wrapped).enhance(1.16)
        wrapped = ImageEnhance.Sharpness(wrapped).enhance(1.25)

        out_w, out_h = int(spec["out_w"]), int(spec["out_h"])
        small = wrapped.resize((out_w, out_h), Image.Resampling.LANCZOS)
        arr = np.array(small, dtype=np.float32)

        # Normalize average luminance to cohesive target + subtle theme tint
        luma = 0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2]
        cur_luma = max(12.0, float(luma.mean()))
        gain = float(spec["target_luma"]) / cur_luma
        arr *= np.clip(gain, 0.55, 1.95)
        tr, tg, tb = spec["tint"]
        arr[:, :, 0] *= tr
        arr[:, :, 1] *= tg
        arr[:, :, 2] *= tb

        if spec["tile_mode"] == "horiz":
            # Crisp architectural framing baked into top/bottom rows:
            # Top 2 rows: dark overhang eaves cast shadow
            arr[0, :, :] *= 0.44
            arr[1, :, :] *= 0.68
            # Row 2: crisp subtle top drip-edge highlight
            arr[2, :, :] = np.clip(arr[2, :, :] * 1.12 + 4.0, 0, 255)
            # Bottom 3 rows: concrete foundation plinth + dark ground contact edge
            arr[out_h - 3, :, :] = arr[out_h - 3, :, :] * 0.45 + np.array([48.0, 54.0, 62.0]) * 0.55
            arr[out_h - 2, :, :] = arr[out_h - 2, :, :] * 0.35 + np.array([34.0, 39.0, 46.0]) * 0.65
            arr[out_h - 1, :, :] = np.array([22.0, 26.0, 34.0])
            # Re-verify exact left-right border match
            e = 0.5 * (arr[:, 0, :] + arr[:, -1, :])
            arr[:, 0, :] = e
            arr[:, -1, :] = e
        else:
            # Wall cap: crisp subtle outer dark rim on top & bottom edges for readability inside buildings
            arr[0, :, :] *= 0.52
            arr[1, :, :] = np.clip(arr[1, :, :] * 1.14 + 5.0, 0, 255)
            arr[out_h - 2, :, :] *= 0.78
            arr[out_h - 1, :, :] *= 0.48

        # Crisp 16-bit palette quantization (zero muddy dithering)
        q_img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGB").quantize(
            colors=int(spec["n_colors"]),
            method=Image.Quantize.MEDIANCUT,
            dither=Image.Dither.NONE,
        ).convert("RGB")
        buf = io.BytesIO()
        q_img.save(buf, "PNG", optimize=True)
        q_arr = np.array(q_img, dtype=np.float32)
        seam_lr = float(np.abs(q_arr[:, 0] - q_arr[:, -1]).mean())
        mean_l = float((0.299 * q_arr[:, :, 0] + 0.587 * q_arr[:, :, 1] + 0.114 * q_arr[:, :, 2]).mean())
        print(f"[flux_facade] {fid}.png {out_w}x{out_h} luma={mean_l:.1f} seam_lr={seam_lr:.2f} ({len(buf.getvalue())} B)")
        diffuse_pngs[fid] = (buf.getvalue(), spec["tile_mode"], 2.90)

    # Free FLUX VRAM before loading Depth-Anything-V2 on the same L40S
    del pipe
    torch.cuda.empty_cache()

    # Add pixel-exact trim sprites
    for tid, (png_b, is_tile, strength) in _make_trim_sprites().items():
        diffuse_pngs[tid] = (png_b, "none", strength)

    # Stage 2: Depth-Anything-V2-Base normal map synthesis
    print(f"[modal_facades] Loading {DEPTH_MODEL_ID} for {len(diffuse_pngs)} normal maps...")
    processor = AutoImageProcessor.from_pretrained(DEPTH_MODEL_ID)
    d_model = AutoModelForDepthEstimation.from_pretrained(DEPTH_MODEL_ID).to(device)
    d_model.eval()
    vol.commit()

    def _norm01(a: np.ndarray, mask: np.ndarray | None = None) -> np.ndarray:
        vals = a[mask] if (mask is not None and mask.any()) else a.ravel()
        lo = float(np.percentile(vals, 2.0))
        hi = float(np.percentile(vals, 98.0))
        if hi - lo < 1e-5:
            return np.zeros_like(a, dtype=np.float32)
        return np.clip((a - lo) / (hi - lo), 0.0, 1.0).astype(np.float32)

    def _scharr_grad(h_arr: np.ndarray, wrap_x: bool, wrap_y: bool) -> Tuple[np.ndarray, np.ndarray]:
        p = np.pad(h_arr, ((1, 1), (0, 0)), mode="wrap" if wrap_y else "edge")
        p = np.pad(p, ((0, 0), (1, 1)), mode="wrap" if wrap_x else "edge")
        tl, tc, tr = p[:-2, :-2], p[:-2, 1:-1], p[:-2, 2:]
        ml, mr = p[1:-1, :-2], p[1:-1, 2:]
        bl, bc, br = p[2:, :-2], p[2:, 1:-1], p[2:, 2:]
        gx = ((3.0 * tr + 10.0 * mr + 3.0 * br) - (3.0 * tl + 10.0 * ml + 3.0 * bl)) / 32.0
        gy = ((3.0 * bl + 10.0 * bc + 3.0 * br) - (3.0 * tl + 10.0 * tc + 3.0 * tr)) / 32.0
        return gx.astype(np.float32), gy.astype(np.float32)

    def _predict_depth(rgb_img: Image.Image) -> np.ndarray:
        inputs = processor(images=rgb_img, return_tensors="pt").to(device)
        with torch.no_grad(), torch.amp.autocast("cuda", dtype=torch.float16, enabled=(device == "cuda")):
            pred = d_model(**inputs).predicted_depth
        return torch.nn.functional.interpolate(
            pred.unsqueeze(1),
            size=(rgb_img.height, rgb_img.width),
            mode="bicubic",
            align_corners=False,
        ).squeeze().float().cpu().numpy()

    out_files: Dict[str, bytes] = {}
    metrics: List[Dict[str, Any]] = []

    for fid, (png_bytes, tile_mode, strength) in diffuse_pngs.items():
        out_files[f"assets/textures/env/{fid}.png"] = png_bytes
        rgba = Image.open(io.BytesIO(png_bytes)).convert("RGBA")
        w, h = rgba.size
        arr = np.array(rgba, dtype=np.float32)
        alpha_mask = arr[:, :, 3] > 20.0
        wrap_x = tile_mode in ("horiz", "both")
        wrap_y = tile_mode == "both"

        infer_scale = max(2, min(6, math.ceil(256.0 / max(w, h))))
        if wrap_x:
            rgb_base = rgba.convert("RGB")
            tx_cnt = 3
            ty_cnt = 3 if wrap_y else 1
            tiled = Image.new("RGB", (w * tx_cnt, h * ty_cnt))
            for ty in range(ty_cnt):
                for tx in range(tx_cnt):
                    tiled.paste(rgb_base, (tx * w, ty * h))
            tiled_up = tiled.resize((tiled.width * infer_scale, tiled.height * infer_scale), Image.Resampling.NEAREST)
            d_full = _predict_depth(tiled_up)
            cw, ch = w * infer_scale, h * infer_scale
            y_off = ch if wrap_y else 0
            d_center = d_full[y_off : y_off + ch, cw : 2 * cw]
            neural_h = _norm01(np.array(Image.fromarray(d_center).resize((w, h), Image.Resampling.BILINEAR), dtype=np.float32))
            neural_h = gaussian_filter(neural_h, sigma=0.8, mode="wrap" if wrap_y else "nearest")
            neural_h = _norm01(neural_h)
        else:
            bg = Image.new("RGB", (w, h), (52, 58, 68))
            bg.paste(rgba, (0, 0), rgba)
            bg_up = bg.resize((w * infer_scale, h * infer_scale), Image.Resampling.NEAREST)
            d_up = _predict_depth(bg_up)
            neural_h = _norm01(np.array(Image.fromarray(d_up).resize((w, h), Image.Resampling.BILINEAR), dtype=np.float32), alpha_mask)

        luma = (0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2]) / 255.0
        micro_h = _norm01(luma, alpha_mask if not wrap_x else None)

        if not wrap_x and alpha_mask.any():
            dist = distance_transform_edt(alpha_mask).astype(np.float32)
            rad = max(2.0, min(6.0, min(w, h) * 0.25))
            bevel_h = np.sqrt(np.clip(2.0 * np.clip(dist / rad, 0, 1) - np.clip(dist / rad, 0, 1) ** 2, 0, 1)).astype(np.float32)
            height = _norm01(0.40 * neural_h + 0.40 * micro_h + 0.20 * bevel_h, alpha_mask)
        else:
            height = _norm01(0.42 * neural_h + 0.58 * micro_h)

        gx, gy = _scharr_grad(height, wrap_x=wrap_x, wrap_y=wrap_y)
        nx = -gx * strength
        ny = gy * strength
        nz = np.ones_like(nx, dtype=np.float32)
        inv_len = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
        nx *= inv_len
        ny *= inv_len
        nz *= inv_len

        norm_rgb = np.empty((h, w, 3), dtype=np.uint8)
        norm_rgb[:, :, 0] = np.clip(np.round((nx * 0.5 + 0.5) * 255.0), 0, 255).astype(np.uint8)
        norm_rgb[:, :, 1] = np.clip(np.round((ny * 0.5 + 0.5) * 255.0), 0, 255).astype(np.uint8)
        norm_rgb[:, :, 2] = np.clip(np.round((nz * 0.5 + 0.5) * 255.0), 128, 255).astype(np.uint8)
        if not wrap_x:
            norm_rgb[~alpha_mask] = np.array([128, 128, 255], dtype=np.uint8)

        nbuf = io.BytesIO()
        Image.fromarray(norm_rgb, mode="RGB").save(nbuf, "PNG", optimize=True)
        out_files[f"assets/textures/normals/env/{fid}_n.png"] = nbuf.getvalue()

        seam_lr = float(np.abs(norm_rgb[:, 0].astype(float) - norm_rgb[:, -1].astype(float)).mean())
        metrics.append({"id": fid, "size": f"{w}x{h}", "tile_mode": tile_mode, "norm_seam_lr": round(seam_lr, 2)})

    return {"files": out_files, "metrics": metrics}


def _build_preview(repo_root: Path) -> Path:
    import numpy as np
    from PIL import Image, ImageDraw, ImageFont

    env_dir = repo_root / "assets" / "textures" / "env"
    norm_dir = repo_root / "assets" / "textures" / "normals" / "env"
    ids = [s["id"] for s in FACADE_SPECS] + ["facade_window_boarded", "facade_step_concrete", "facade_jamb"]

    scale = 3
    row_h = 84
    w = 840
    h = len(ids) * row_h + 16
    sheet = Image.new("RGB", (w, h), (16, 20, 28))
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.load_default()

    lx, ly, lz = -0.5, 0.55, 0.66
    ll = math.sqrt(lx * lx + ly * ly + lz * lz)
    lx, ly, lz = lx / ll, ly / ll, lz / ll

    for idx, fid in enumerate(ids):
        dp = env_dir / f"{fid}.png"
        np_p = norm_dir / f"{fid}_n.png"
        if not dp.is_file() or not np_p.is_file():
            continue
        y0 = 8 + idx * row_h
        diff = Image.open(dp).convert("RGBA")
        norm = Image.open(np_p).convert("RGB")
        draw.text((12, y0), f"{fid}.png ({diff.width}x{diff.height})  [Diffuse 3x | Normal 3x | Sim Lit]", font=font, fill=(224, 232, 240))

        # Tile horizontally 2x for 128px facade strips so seamlessness is visible
        dw, dh = diff.width * scale, diff.height * scale
        diff_s = diff.resize((min(256, dw), min(60, dh)), Image.Resampling.NEAREST)
        norm_s = norm.resize(diff_s.size, Image.Resampling.NEAREST)
        da = np.array(diff_s, dtype=np.float32)
        na = (np.array(norm_s, dtype=np.float32) / 255.0) * 2.0 - 1.0
        ndotl = np.clip(na[:, :, 0] * lx + na[:, :, 1] * ly + na[:, :, 2] * lz, 0.0, 1.0)
        lit = np.empty_like(da[:, :, :3])
        lit[:, :, 0] = da[:, :, 0] * (0.36 + 1.05 * ndotl)
        lit[:, :, 1] = da[:, :, 1] * (0.40 + 0.96 * ndotl)
        lit[:, :, 2] = da[:, :, 2] * (0.52 + 0.78 * ndotl)
        lit_im = Image.fromarray(np.dstack([np.clip(lit, 0, 255).astype(np.uint8), da[:, :, 3].astype(np.uint8)]), mode="RGBA")

        for ci, pim in enumerate([diff_s, norm_s.convert("RGBA"), lit_im]):
            x0 = 12 + ci * 272
            sheet.paste(pim, (x0, y0 + 18), pim)

    out_path = repo_root / "tools" / "ai_dev" / "out" / "facades_preview.png"
    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path, "PNG", optimize=True)
    return out_path


@app.local_entrypoint()
def main() -> None:
    repo_root = Path(__file__).resolve().parents[2]
    print("Dispatching Pipeline #2 (FLUX Facades + Depth-Anything-V2 Normal Maps) to Modal L40S...")
    res = generate_facades_and_normals.remote()
    files: Dict[str, bytes] = res["files"]
    total_b = 0
    for rel, data in sorted(files.items()):
        out_path = repo_root / rel
        out_path.parent.mkdir(parents=True, exist_ok=True)
        out_path.write_bytes(data)
        total_b += len(data)
    for m in res["metrics"]:
        print(f"  {m['id']:24s} {m['size']:8s} tile={m['tile_mode']:5s} norm_seam_lr={m['norm_seam_lr']:.2f}")
    preview = _build_preview(repo_root)
    print(f"Wrote {len(files)} files ({total_b/1024:.1f} KiB) + preview {preview.relative_to(repo_root)}")
