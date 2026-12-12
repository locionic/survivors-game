#!/usr/bin/env python3
"""Modal.com GPU Generator: 512x512 Seamless FLUX Weathered Asphalt Tile + Normal Map.

Reuses the cached Modal L40S container image and `hy3d-models-cache` weights
(`shuttleai/shuttle-3-diffusion` + `depth-anything/Depth-Anything-V2-Base-hf`) to
generate a rich, non-repetitive 512x512 16-bit weathered urban asphalt tile:
  - assets/textures/street_tile.png          (512x512, 256x256 pixel grid upscaled 2x NEAREST)
  - assets/textures/normals/street_tile_n.png (512x512, seamless OpenGL +Y normal map)
  - tools/ai_dev/out/street_tile_512_preview.png (2x2 tiled seamless + simulated PointLight2D check)

Usage:
  modal run tools/ai_dev/modal_street_tile.py
"""
from __future__ import annotations

import io
import math
from pathlib import Path
from typing import Any, Dict, Tuple

import modal

app = modal.App("z-survivor-street-tile-512")

vol = modal.Volume.from_name("hy3d-models-cache", create_if_missing=True)
CACHE_DIR = "/cache"
FLUX_MODEL_ID = "shuttleai/shuttle-3-diffusion"
DEPTH_MODEL_ID = "depth-anything/Depth-Anything-V2-Base-hf"

# Exact same image definition as modal_facades.py for instant cached image reuse.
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

PROMPT = (
    "Macro overhead photograph straight down at a continuous poured blacktop asphalt road surface, "
    "unbroken granular dark tarmac aggregate, tiny scattered stone flecks, subtle irregular weathered "
    "surface grain and faint damp sheen, flat even diffuse overcast lighting, zero perspective, "
    "no tiles, no grid lines, no seams, no concrete slabs, no painted stripes, no borders"
)


@app.function(
    image=gpu_image,
    gpu="L40S",
    volumes={CACHE_DIR: vol},
    timeout=600,
)
def generate_street_tile_512(seed: int = 8421) -> Dict[str, Any]:
    import numpy as np
    import torch
    from diffusers import FluxPipeline
    from PIL import Image, ImageEnhance
    from scipy.ndimage import gaussian_filter
    from transformers import AutoImageProcessor, AutoModelForDepthEstimation

    device = "cuda" if torch.cuda.is_available() else "cpu"
    print(f"[modal_street_tile] Loading {FLUX_MODEL_ID} on {device}...")
    pipe = FluxPipeline.from_pretrained(
        FLUX_MODEL_ID,
        torch_dtype=torch.bfloat16,
    ).to(device)
    vol.commit()

    best_raw_arr = None
    best_band_err = 999.0
    used_seed = seed

    def _seamless_1d(arr: np.ndarray, frac: float = 0.24) -> np.ndarray:
        """Roll half-width and crossfade clean interior patch over the center seam."""
        h, w, _ = arr.shape
        half = w // 2
        rolled = np.roll(arr, half, axis=1)
        bw = max(16, int(w * frac))
        start = half - bw // 2
        end = start + bw
        bell = np.sin(np.pi * np.linspace(0.0, 1.0, bw, dtype=np.float32))[None, :, None]
        src = arr[:, w // 4 : w // 4 + bw, :]
        out = rolled.copy()
        out[:, start:end, :] = rolled[:, start:end, :] * (1.0 - bell) + src * bell
        return out

    def _make_seamless_xy(arr: np.ndarray) -> np.ndarray:
        # Crop center 768x768 to discard any diffusion outer border vignette
        h0, w0, _ = arr.shape
        margin = min(h0, w0) // 8
        cropped = arr[margin : h0 - margin, margin : w0 - margin, :]
        # Remove low-frequency illumination gradient first so tiling has zero brightness checkerboard
        low = np.stack([gaussian_filter(cropped[:, :, c], sigma=64.0, mode="reflect") for c in range(3)], axis=-1)
        mean_rgb = cropped.mean(axis=(0, 1), keepdims=True)
        leveled = cropped - low + mean_rgb
        out = _seamless_1d(leveled, frac=0.26)
        out = np.transpose(_seamless_1d(np.transpose(out, (1, 0, 2)), frac=0.26), (1, 0, 2))
        edge_x = 0.5 * (out[:, 0, :] + out[:, -1, :])
        out[:, 0, :] = edge_x
        out[:, -1, :] = edge_x
        edge_y = 0.5 * (out[0, :, :] + out[-1, :, :])
        out[0, :, :] = edge_y
        out[-1, :, :] = edge_y
        return np.clip(out, 0, 255)

    for attempt in range(3):
        cur_seed = seed + attempt * 17
        gen = torch.Generator(device).manual_seed(cur_seed)
        raw = pipe(
            prompt=PROMPT,
            width=1024,
            height=1024,
            num_inference_steps=4,
            guidance_scale=3.5,
            max_sequence_length=256,
            generator=gen,
        ).images[0].convert("RGB")
        cand = _make_seamless_xy(np.array(raw, dtype=np.float32))
        cluma = 0.299 * cand[:, :, 0] + 0.587 * cand[:, :, 1] + 0.114 * cand[:, :, 2]
        rm = cluma.mean(axis=1)
        cm = cluma.mean(axis=0)
        # Measure max row/col brightness dip (detects unwanted tile/grid lines)
        band_err = max(float(rm.max() - rm.min()), float(cm.max() - cm.min())) / max(1.0, float(cluma.mean()))
        print(f"[modal_street_tile] seed={cur_seed} band_variation={band_err:.3f}")
        if band_err < best_band_err:
            best_band_err = band_err
            best_raw_arr = cand
            used_seed = cur_seed
        if band_err < 0.16:
            break

    del pipe
    torch.cuda.empty_cache()

    raw_arr = best_raw_arr
    wrapped = Image.fromarray(raw_arr.astype(np.uint8), mode="RGB")
    wrapped = ImageEnhance.Contrast(wrapped).enhance(1.18)
    wrapped = ImageEnhance.Sharpness(wrapped).enhance(1.22)

    # Downscale to 256x256 pixel-art grid (2px native texels when upscaled to 512x512)
    small = wrapped.resize((256, 256), Image.Resampling.LANCZOS)
    arr = np.array(small, dtype=np.float32)

    # Normalize luminance into readable cool-slate weathered asphalt band (target mean ~67, std ~11-13)
    luma = 0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2]
    cur_mean = max(12.0, float(luma.mean()))
    cur_std = max(2.0, float(luma.std()))
    target_mean = 67.0
    target_std = 12.2
    # Scale contrast around mean while preserving subtle hue variation
    l_adj = (luma - cur_mean) * np.clip(target_std / cur_std, 0.70, 1.45) + target_mean
    l_adj = np.clip(l_adj, 36.0, 108.0)
    ratio = l_adj / np.maximum(luma, 1.0)
    arr = arr * ratio[:, :, None]
    # Gentle cool urban tarmac balance (keep subtle ochre/warm grit specks, cool slate base)
    l_now = (0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2])[:, :, None]
    arr = l_now + (arr - l_now) * 0.65
    arr[:, :, 0] *= 0.94
    arr[:, :, 1] *= 0.99
    arr[:, :, 2] *= 1.08

    # Re-lock border equality before quantization
    ex = 0.5 * (arr[:, 0, :] + arr[:, -1, :])
    arr[:, 0, :] = ex
    arr[:, -1, :] = ex
    ey = 0.5 * (arr[0, :, :] + arr[-1, :, :])
    arr[0, :, :] = ey
    arr[-1, :, :] = ey

    # Crisp 32-color 16-bit palette quantization (zero muddy dithering)
    q256 = Image.fromarray(np.clip(arr, 32, 118).astype(np.uint8), mode="RGB").quantize(
        colors=32,
        method=Image.Quantize.MEDIANCUT,
        dither=Image.Dither.NONE,
    ).convert("RGB")
    q_arr = np.array(q256, dtype=np.uint8)
    # Final 1px border parity guarantee after quantization
    q_arr[:, -1, :] = q_arr[:, 0, :]
    q_arr[-1, :, :] = q_arr[0, :, :]
    q256 = Image.fromarray(q_arr, mode="RGB")

    tile512 = q256.resize((512, 512), Image.Resampling.NEAREST)
    t_arr = np.array(tile512, dtype=np.float32)
    t_luma = 0.299 * t_arr[:, :, 0] + 0.587 * t_arr[:, :, 1] + 0.114 * t_arr[:, :, 2]
    diff_seam_lr = float(np.abs(t_luma[:, 0] - t_luma[:, -1]).mean() / 255.0)
    diff_seam_tb = float(np.abs(t_luma[0, :] - t_luma[-1, :]).mean() / 255.0)

    # Stage 2: Seamless 512x512 OpenGL (+Y) Normal Map via 3x3 tiled Depth-Anything-V2 + micro-relief
    print(f"[modal_street_tile] Loading {DEPTH_MODEL_ID} for 512x512 seamless normal map...")
    processor = AutoImageProcessor.from_pretrained(DEPTH_MODEL_ID)
    d_model = AutoModelForDepthEstimation.from_pretrained(DEPTH_MODEL_ID).to(device)
    d_model.eval()
    vol.commit()

    def _norm01(a: np.ndarray) -> np.ndarray:
        lo = float(np.percentile(a, 2.0))
        hi = float(np.percentile(a, 98.0))
        if hi - lo < 1e-5:
            return np.zeros_like(a, dtype=np.float32)
        return np.clip((a - lo) / (hi - lo), 0.0, 1.0).astype(np.float32)

    def _scharr_toroidal(h_arr: np.ndarray) -> Tuple[np.ndarray, np.ndarray]:
        tl = np.roll(np.roll(h_arr, 1, axis=0), 1, axis=1)
        tc = np.roll(h_arr, 1, axis=0)
        tr = np.roll(np.roll(h_arr, 1, axis=0), -1, axis=1)
        ml = np.roll(h_arr, 1, axis=1)
        mr = np.roll(h_arr, -1, axis=1)
        bl = np.roll(np.roll(h_arr, -1, axis=0), 1, axis=1)
        bc = np.roll(h_arr, -1, axis=0)
        br = np.roll(np.roll(h_arr, -1, axis=0), -1, axis=1)
        gx = ((3.0 * tr + 10.0 * mr + 3.0 * br) - (3.0 * tl + 10.0 * ml + 3.0 * bl)) / 32.0
        gy = ((3.0 * bl + 10.0 * bc + 3.0 * br) - (3.0 * tl + 10.0 * tc + 3.0 * tr)) / 32.0
        return gx.astype(np.float32), gy.astype(np.float32)

    # Run 3x3 tiled depth inference on 256x256 pixel grid (768x768), crop center 256x256, then upscale 2x NEAREST
    tiled_3x3 = Image.new("RGB", (256 * 3, 256 * 3))
    for ty in range(3):
        for tx in range(3):
            tiled_3x3.paste(q256, (tx * 256, ty * 256))
    inputs = processor(images=tiled_3x3, return_tensors="pt").to(device)
    with torch.no_grad(), torch.amp.autocast("cuda", dtype=torch.float16, enabled=(device == "cuda")):
        pred = d_model(**inputs).predicted_depth
    depth_full = torch.nn.functional.interpolate(
        pred.unsqueeze(1),
        size=(768, 768),
        mode="bicubic",
        align_corners=False,
    ).squeeze().float().cpu().numpy()
    neural_256 = _norm01(depth_full[256:512, 256:512])
    # Detrend low-frequency perspective ramp so neural depth wraps toroidally with zero border cliff
    neural_256 = neural_256 - gaussian_filter(neural_256, sigma=24.0, mode="reflect")
    neural_256 = _norm01(gaussian_filter(neural_256, sigma=1.1, mode="wrap"))

    q_f = np.array(q256, dtype=np.float32)
    micro_256 = _norm01(0.299 * q_f[:, :, 0] + 0.587 * q_f[:, :, 1] + 0.114 * q_f[:, :, 2])
    # Feather neural contribution smoothly to zero near edges where depth crop borders meet
    yy_m, xx_m = np.mgrid[0:256, 0:256]
    d_edge = np.minimum(np.minimum(xx_m, 255 - xx_m), np.minimum(yy_m, 255 - yy_m)).astype(np.float32)
    w_neu = 0.5 - 0.5 * np.cos(np.pi * np.clip((d_edge - 4.0) / 10.0, 0.0, 1.0))
    height_256 = _norm01((0.45 * w_neu) * neural_256 + (1.0 - 0.45 * w_neu) * micro_256)

    gx, gy = _scharr_toroidal(height_256)
    strength = 2.45
    nx = -gx * strength
    ny = gy * strength
    nz = np.ones_like(nx, dtype=np.float32)
    inv_len = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    nx *= inv_len
    ny *= inv_len
    nz *= inv_len

    norm_256 = np.empty((256, 256, 3), dtype=np.uint8)
    norm_256[:, :, 0] = np.clip(np.round((nx * 0.5 + 0.5) * 255.0), 0, 255).astype(np.uint8)
    norm_256[:, :, 1] = np.clip(np.round((ny * 0.5 + 0.5) * 255.0), 0, 255).astype(np.uint8)
    norm_256[:, :, 2] = np.clip(np.round((nz * 0.5 + 0.5) * 255.0), 128, 255).astype(np.uint8)
    norm512 = Image.fromarray(norm_256, mode="RGB").resize((512, 512), Image.Resampling.NEAREST)

    n_arr = np.array(norm512, dtype=np.float32)
    norm_seam_lr = float(np.abs(n_arr[:, 0] - n_arr[:, -1]).mean())
    norm_seam_tb = float(np.abs(n_arr[0, :] - n_arr[-1, :]).mean())

    diff_buf = io.BytesIO()
    tile512.save(diff_buf, "PNG", optimize=True)
    norm_buf = io.BytesIO()
    norm512.save(norm_buf, "PNG", optimize=True)

    return {
        "diffuse_bytes": diff_buf.getvalue(),
        "normal_bytes": norm_buf.getvalue(),
        "metrics": {
            "size": "512x512",
            "luma_mean": round(float(t_luma.mean()), 2),
            "luma_std": round(float(t_luma.std()), 2),
            "diff_seam_lr_norm": round(diff_seam_lr, 4),
            "diff_seam_tb_norm": round(diff_seam_tb, 4),
            "norm_seam_lr": round(norm_seam_lr, 2),
            "norm_seam_tb": round(norm_seam_tb, 2),
            "diffuse_bytes": len(diff_buf.getvalue()),
            "normal_bytes": len(norm_buf.getvalue()),
        },
    }


def _build_preview(repo_root: Path) -> Path:
    import numpy as np
    from PIL import Image, ImageDraw, ImageFont

    diff = Image.open(repo_root / "assets/textures/street_tile.png").convert("RGB")
    norm = Image.open(repo_root / "assets/textures/normals/street_tile_n.png").convert("RGB")

    # Build 2x2 tiled check (512x512 scaled down from 1024x1024) for Diffuse | Normal | Sim PointLight2D
    def tile2x2(im: Image.Image) -> Image.Image:
        out = Image.new("RGB", (im.width * 2, im.height * 2))
        for y in range(2):
            for x in range(2):
                out.paste(im, (x * im.width, y * im.height))
        return out.resize((384, 384), Image.Resampling.NEAREST)

    d2 = tile2x2(diff)
    n2 = tile2x2(norm)
    da = np.array(d2, dtype=np.float32)
    na = (np.array(n2, dtype=np.float32) / 255.0) * 2.0 - 1.0
    # Warm radial flashlight pool centered in the 2x2 tile
    yy, xx = np.mgrid[0:384, 0:384].astype(np.float32)
    dx = (192.0 - xx) / 140.0
    dy = (yy - 192.0) / 140.0  # OpenGL +Y up
    dz = np.full_like(dx, 0.55)
    dist = np.sqrt(dx * dx + dy * dy + dz * dz) + 1e-6
    lx, ly, lz = dx / dist, dy / dist, dz / dist
    atten = np.clip(1.0 - np.sqrt((xx - 192.0) ** 2 + (yy - 192.0) ** 2) / 210.0, 0.0, 1.0) ** 1.4
    ndotl = np.clip(na[:, :, 0] * lx + na[:, :, 1] * ly + na[:, :, 2] * lz, 0.0, 1.0)
    lit = np.empty_like(da)
    lit[:, :, 0] = da[:, :, 0] * (0.44 + 1.25 * ndotl * atten)
    lit[:, :, 1] = da[:, :, 1] * (0.50 + 1.10 * ndotl * atten)
    lit[:, :, 2] = da[:, :, 2] * (0.64 + 0.85 * ndotl * atten)
    l2 = Image.fromarray(np.clip(lit, 0, 255).astype(np.uint8), mode="RGB")

    sheet = Image.new("RGB", (384 * 3 + 32, 384 + 34), (16, 20, 28))
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.load_default()
    for idx, (label, im) in enumerate([
        ("512x512 FLUX Asphalt (2x2 Seamless)", d2),
        ("512x512 Normal Map (+Y)", n2),
        ("Simulated PointLight2D Relief", l2),
    ]):
        x0 = 8 + idx * (384 + 8)
        draw.text((x0 + 4, 8), label, font=font, fill=(226, 232, 240))
        sheet.paste(im, (x0, 26))

    out_path = repo_root / "tools/ai_dev/out/street_tile_512_preview.png"
    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path, "PNG", optimize=True)
    return out_path


@app.local_entrypoint()
def main(seed: int = 8421) -> None:
    repo_root = Path(__file__).resolve().parents[2]
    print(f"Dispatching 512x512 seamless FLUX asphalt + normal map (seed={seed}) to Modal L40S...")
    res = generate_street_tile_512.remote(seed=seed)

    diff_path = repo_root / "assets/textures/street_tile.png"
    norm_path = repo_root / "assets/textures/normals/street_tile_n.png"
    diff_path.write_bytes(res["diffuse_bytes"])
    norm_path.parent.mkdir(parents=True, exist_ok=True)
    norm_path.write_bytes(res["normal_bytes"])

    preview = _build_preview(repo_root)
    m = res["metrics"]
    print(
        f"Wrote street_tile.png ({m['diffuse_bytes']/1024:.1f} KiB, luma={m['luma_mean']} std={m['luma_std']}, "
        f"seam={m['diff_seam_lr_norm']}/{m['diff_seam_tb_norm']}) + street_tile_n.png ({m['normal_bytes']/1024:.1f} KiB, "
        f"seam={m['norm_seam_lr']}/{m['norm_seam_tb']}) + {preview.relative_to(repo_root)}"
    )
