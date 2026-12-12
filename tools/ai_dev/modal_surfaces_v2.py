#!/usr/bin/env python3
"""Modal.com GPU Pipeline #5: FLUX 16-Bit Surfaces, Wet Puddles, Tar Patches & Normal Maps.

Reuses the exact cached Modal L40S container image (`shuttleai/shuttle-3-diffusion`
+ `depth-anything/Depth-Anything-V2-Base-hf` in `hy3d-models-cache`) to generate 5
palette-locked 16-bit surface/decal diffuse + OpenGL (+Y) normal map pairs:
  1. assets/textures/env/floor_wood_pixel.png    (128x128 seamless floorboards)
  2. assets/textures/house_roof_pixel.png        (256x256 seamless tar-shingle roof)
  3. assets/textures/env/decal_wet_puddle.png    (96x64 transparent glossy puddle)
  4. assets/textures/env/decal_tar_patch.png     (96x64 transparent bitumen repair)
  5. assets/textures/env/decal_rubble_pile.png   (64x48 transparent concrete/brick rubble)

Plus matching `assets/textures/normals/..._n.png` and `tools/ai_dev/out/surfaces_v2_preview.png`.

Usage:
  modal run tools/ai_dev/modal_surfaces_v2.py
"""
from __future__ import annotations

import io
from pathlib import Path
from typing import Any, Dict, List, Tuple

import modal

app = modal.App("z-survivor-surfaces-v2")

vol = modal.Volume.from_name("hy3d-models-cache", create_if_missing=True)
CACHE_DIR = "/cache"
FLUX_MODEL_ID = "shuttleai/shuttle-3-diffusion"
DEPTH_MODEL_ID = "depth-anything/Depth-Anything-V2-Base-hf"

# Exact same image definition as modal_street_tile.py for instant cached image reuse.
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

SEAMLESS_SPECS: List[Dict[str, Any]] = [
    {
        "id": "floor_wood_pixel",
        "diff_rel": "assets/textures/env/floor_wood_pixel.png",
        "norm_rel": "assets/textures/normals/env/floor_wood_pixel_n.png",
        "grid_w": 64,
        "grid_h": 64,
        "scale": 2,
        "seed": 9101,
        "target_luma": 78.0,
        "target_std": 10.5,
        "tint": (1.12, 0.97, 0.78),
        "sat_keep": 0.78,
        "n_colors": 24,
        "norm_strength": 2.45,
        "plank_seams": True,
        "prompt": (
            "Macro overhead photograph straight down at worn warm-oak hardwood floorboards, "
            "horizontal wooden planks with dark seam lines, subtle grain knots and faint nail heads, "
            "flat even diffuse indoor lighting, zero perspective, no furniture, no rugs, no borders"
        ),
    },
    {
        "id": "house_roof_pixel",
        "diff_rel": "assets/textures/house_roof_pixel.png",
        "norm_rel": "assets/textures/normals/house_roof_pixel_n.png",
        "grid_w": 128,
        "grid_h": 128,
        "scale": 2,
        "seed": 9155,
        "target_luma": 72.0,
        "target_std": 10.5,
        "tint": (0.94, 0.98, 1.07),
        "sat_keep": 0.65,
        "n_colors": 28,
        "norm_strength": 2.65,
        "plank_seams": False,
        "prompt": (
            "Macro overhead top-down photograph straight down at a flat continuous weathered dark charcoal "
            "tar-felt and fine mineral gravel roofing surface, uniform granular asphalt shingle grit with subtle "
            "horizontal tar seams, completely flat empty roof surface, zero vents, zero drains, zero pipes, "
            "zero circles, zero hatches, zero objects, flat even overcast lighting, zero perspective, no borders"
        ),
    },
]

DECAL_SPECS: List[Dict[str, Any]] = [
    {
        "id": "decal_wet_puddle",
        "diff_rel": "assets/textures/env/decal_wet_puddle.png",
        "norm_rel": "assets/textures/normals/env/decal_wet_puddle_n.png",
        "grid_w": 48,
        "grid_h": 32,
        "scale": 2,
        "gen_w": 1024,
        "gen_h": 704,
        "seed": 9201,
        "n_colors": 22,
        "norm_strength": 1.65,
        "kind": "puddle",
        "prompt": (
            "Overhead top-down 16-bit pixel art single irregular rainwater puddle isolated in the center "
            "on a plain flat uniform light-grey paper background, glossy dark slate-blue water with cool "
            "pale blue sky reflection rim and damp dark edge, wide empty grey margin on all sides, no text"
        ),
    },
    {
        "id": "decal_tar_patch",
        "diff_rel": "assets/textures/env/decal_tar_patch.png",
        "norm_rel": "assets/textures/normals/env/decal_tar_patch_n.png",
        "grid_w": 48,
        "grid_h": 32,
        "scale": 2,
        "gen_w": 1024,
        "gen_h": 704,
        "seed": 9202,
        "n_colors": 20,
        "norm_strength": 2.35,
        "kind": "tar",
        "prompt": (
            "Overhead top-down 16-bit pixel art single irregular dark black bitumen asphalt repair patch "
            "isolated in the center on a plain flat uniform light-grey paper background, weathered charcoal "
            "tar surface with fine cracked edge seam, wide empty grey margin on all sides, no text"
        ),
    },
    {
        "id": "decal_rubble_pile",
        "diff_rel": "assets/textures/env/decal_rubble_pile.png",
        "norm_rel": "assets/textures/normals/env/decal_rubble_pile_n.png",
        "grid_w": 32,
        "grid_h": 24,
        "scale": 2,
        "gen_w": 1024,
        "gen_h": 768,
        "seed": 9215,
        "n_colors": 24,
        "norm_strength": 2.95,
        "kind": "rubble",
        "prompt": (
            "Overhead top-down 16-bit pixel art small jagged scatter of broken grey concrete slabs, crushed "
            "red brick chunks and stone grit isolated in the center on a plain flat uniform light-grey paper background, crisp cel "
            "shading and angular stone facets, wide clean empty margin around all sides, no text"
        ),
    },
]


@app.function(
    image=gpu_image,
    gpu="L40S",
    volumes={CACHE_DIR: vol},
    timeout=900,
)
def generate_surfaces_v2(only: str = "") -> Dict[str, Any]:
    import numpy as np
    import torch
    from diffusers import FluxPipeline
    from PIL import Image, ImageEnhance
    from scipy.ndimage import binary_dilation, binary_erosion, binary_fill_holes, distance_transform_edt, gaussian_filter, label
    from transformers import AutoImageProcessor, AutoModelForDepthEstimation

    device = "cuda" if torch.cuda.is_available() else "cpu"
    print(f"[modal_surfaces_v2] Loading {FLUX_MODEL_ID} on {device}...")
    pipe = FluxPipeline.from_pretrained(FLUX_MODEL_ID, torch_dtype=torch.bfloat16).to(device)
    vol.commit()

    def _seamless_1d(arr: np.ndarray, frac: float = 0.24) -> np.ndarray:
        _, w, _ = arr.shape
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
        h0, w0, _ = arr.shape
        margin = min(h0, w0) // 8
        cropped = arr[margin : h0 - margin, margin : w0 - margin, :]
        low = np.stack([gaussian_filter(cropped[:, :, c], sigma=64.0, mode="reflect") for c in range(3)], axis=-1)
        mean_rgb = cropped.mean(axis=(0, 1), keepdims=True)
        leveled = cropped - low + mean_rgb
        out = _seamless_1d(leveled, frac=0.26)
        out = np.transpose(_seamless_1d(np.transpose(out, (1, 0, 2)), frac=0.26), (1, 0, 2))
        ex = 0.5 * (out[:, 0, :] + out[:, -1, :])
        out[:, 0, :] = ex
        out[:, -1, :] = ex
        ey = 0.5 * (out[0, :, :] + out[-1, :, :])
        out[0, :, :] = ey
        out[-1, :, :] = ey
        return np.clip(out, 0, 255)

    def _apply_plank_seams(arr: np.ndarray) -> np.ndarray:
        # Crisp 16-bit horizontal floorboards + staggered vertical plank end joints wrapped toroidally
        out = arr.copy()
        h, w, _ = out.shape
        row_h = max(8, h // 4)
        half_r = row_h // 2
        for row_idx in range(4):
            plank_shift = 1.0 + 0.05 * ((row_idx % 2) * 2 - 1)
            for dy in range(row_h):
                yy = (row_idx * row_h - half_r + dy) % h
                out[yy, :, :] *= plank_shift
            y_seam = (row_idx * row_h - half_r) % h
            out[y_seam, :, :] *= 0.52
            out[(y_seam + 1) % h, :, :] *= 1.12
            joint_x = (18 + row_idx * 21) % (w - 4) + 2
            for dy in range(row_h):
                yy = (y_seam + dy) % h
                out[yy, joint_x, :] *= 0.58
        return np.clip(out, 24.0, 130.0)

    def _organic_blob_mask(raw_rgb: np.ndarray, kind: str, seed_val: int, gw: int, gh: int) -> np.ndarray:
        # Compute foreground mask against outer border margin + smooth organic boundary envelope
        h, w, _ = raw_rgb.shape
        border = np.concatenate(
            [raw_rgb[: max(8, h // 10), :, :].reshape(-1, 3),
             raw_rgb[-max(8, h // 10) :, :, :].reshape(-1, 3),
             raw_rgb[:, : max(8, w // 10), :].reshape(-1, 3),
             raw_rgb[:, -max(8, w // 10) :, :].reshape(-1, 3)],
            axis=0,
        )
        bg_med = np.median(border, axis=0)
        bg_dist = np.linalg.norm(raw_rgb - bg_med[None, None, :], axis=2)
        bg_luma = 0.299 * bg_med[0] + 0.587 * bg_med[1] + 0.114 * bg_med[2]
        fg_luma = 0.299 * raw_rgb[:, :, 0] + 0.587 * raw_rgb[:, :, 1] + 0.114 * raw_rgb[:, :, 2]

        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
        nx = (xx - (w - 1) * 0.5) / ((w - 1) * 0.36)
        ny = (yy - (h - 1) * 0.5) / ((h - 1) * 0.36)
        ang = np.arctan2(ny, nx)
        r = np.sqrt(nx * nx + ny * ny)
        p1 = (seed_val % 13) * 0.45
        p2 = (seed_val % 7) * 0.72
        wobble = (
            0.90
            + 0.14 * np.cos(2.0 * ang + p1)
            + 0.09 * np.sin(3.0 * ang + p2)
            + 0.06 * np.cos(5.0 * ang - p1 * 0.5)
        )
        envelope = r <= wobble

        if kind == "rubble":
            chroma = raw_rgb.max(axis=2) - raw_rgb.min(axis=2)
            not_paper = ~((fg_luma > 170.0) & (chroma < 22.0))
            fg = ((bg_dist > 34.0) | (chroma > 20.0)) & not_paper & (r <= (wobble * 1.12))
            fg = binary_erosion(fg, iterations=2)
        else:
            fg = ((bg_dist > 22.0) | ((bg_luma - fg_luma) > 20.0)) & envelope
        fg = binary_fill_holes(fg)
        labeled, n_comp = label(fg)
        if n_comp > 0:
            counts = np.bincount(labeled.ravel())
            counts[0] = 0
            best_lbl = int(np.argmax(counts))
            fg = labeled == best_lbl
        cov = float(fg.mean())
        # Fallback to clean organic silhouette if diffusion backdrop varied too little
        if cov < 0.20 or cov > 0.72:
            fg = r <= (wobble * 0.88)

        # Downsample mask strictly to target grid with clean margin >= 2px from edges
        mask_img = Image.fromarray((fg.astype(np.uint8) * 255), mode="L").resize((gw, gh), Image.Resampling.BILINEAR)
        m_arr = np.array(mask_img, dtype=np.float32) > 128.0
        m_arr[:2, :] = False
        m_arr[-2:, :] = False
        m_arr[:, :2] = False
        m_arr[:, -2:] = False
        m_arr = binary_fill_holes(m_arr)
        return m_arr

    active_seamless = [s for s in SEAMLESS_SPECS if not only or s["id"] == only]
    active_decals = [s for s in DECAL_SPECS if not only or s["id"] == only]

    seamless_raw: List[Tuple[Dict[str, Any], Image.Image, Dict[str, Any]]] = []
    for spec in active_seamless:
        best_arr = None
        best_band = 999.0
        for attempt in range(3):
            cur_seed = int(spec["seed"]) + attempt * 17
            gen = torch.Generator(device).manual_seed(cur_seed)
            raw = pipe(
                prompt=spec["prompt"],
                width=1024,
                height=1024,
                num_inference_steps=4,
                guidance_scale=3.5,
                max_sequence_length=256,
                generator=gen,
            ).images[0].convert("RGB")
            cand = _make_seamless_xy(np.array(raw, dtype=np.float32))
            cluma = 0.299 * cand[:, :, 0] + 0.587 * cand[:, :, 1] + 0.114 * cand[:, :, 2]
            rm, cm = cluma.mean(axis=1), cluma.mean(axis=0)
            band = max(float(rm.max() - rm.min()), float(cm.max() - cm.min())) / max(1.0, float(cluma.mean()))
            print(f"[modal_surfaces_v2] {spec['id']} seed={cur_seed} band_variation={band:.3f}")
            if band < best_band:
                best_band = band
                best_arr = cand
            if band < 0.16:
                break

        wrapped = Image.fromarray(best_arr.astype(np.uint8), mode="RGB")
        wrapped = ImageEnhance.Contrast(wrapped).enhance(1.18)
        wrapped = ImageEnhance.Sharpness(wrapped).enhance(1.22)
        small = wrapped.resize((spec["grid_w"], spec["grid_h"]), Image.Resampling.LANCZOS)
        arr = np.array(small, dtype=np.float32)

        luma = 0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2]
        cur_mean = max(12.0, float(luma.mean()))
        cur_std = max(2.0, float(luma.std()))
        l_adj = (luma - cur_mean) * np.clip(float(spec["target_std"]) / cur_std, 0.70, 1.45) + float(spec["target_luma"])
        l_adj = np.clip(l_adj, 32.0, 122.0)
        arr = arr * (l_adj / np.maximum(luma, 1.0))[:, :, None]
        l_now = (0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2])[:, :, None]
        arr = l_now + (arr - l_now) * float(spec["sat_keep"])
        tr, tg, tb = spec["tint"]
        arr[:, :, 0] *= tr
        arr[:, :, 1] *= tg
        arr[:, :, 2] *= tb
        if spec["plank_seams"]:
            arr = _apply_plank_seams(arr)

        ex = 0.5 * (arr[:, 0, :] + arr[:, -1, :])
        arr[:, 0, :], arr[:, -1, :] = ex, ex
        ey = 0.5 * (arr[0, :, :] + arr[-1, :, :])
        arr[0, :, :], arr[-1, :, :] = ey, ey

        q_grid = Image.fromarray(np.clip(arr, 24, 132).astype(np.uint8), mode="RGB").quantize(
            colors=int(spec["n_colors"]),
            method=Image.Quantize.MEDIANCUT,
            dither=Image.Dither.NONE,
        ).convert("RGB")
        seamless_raw.append((spec, q_grid, {"band_variation": round(best_band, 4)}))

    decal_raw: List[Tuple[Dict[str, Any], Image.Image]] = []
    for spec in active_decals:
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
        raw_arr = np.array(raw, dtype=np.float32)
        gw, gh = int(spec["grid_w"]), int(spec["grid_h"])
        fg_mask = _organic_blob_mask(raw_arr, str(spec["kind"]), int(spec["seed"]), gw, gh)

        small_rgb = raw.resize((gw, gh), Image.Resampling.LANCZOS)
        rgb_arr = np.array(small_rgb, dtype=np.float32)
        kind = str(spec["kind"])

        if kind == "puddle":
            # Glossy cool slate-blue rainwater interior + pale sky reflection rim + dark wet halo
            luma = 0.299 * rgb_arr[:, :, 0] + 0.587 * rgb_arr[:, :, 1] + 0.114 * rgb_arr[:, :, 2]
            in_l = luma[fg_mask]
            lo, hi = float(np.percentile(in_l, 8)), float(np.percentile(in_l, 92))
            norm_l = np.clip((luma - lo) / max(8.0, hi - lo), 0.0, 1.0)
            styled = np.zeros_like(rgb_arr)
            styled[:, :, 0] = 28.0 + norm_l * 64.0
            styled[:, :, 1] = 44.0 + norm_l * 84.0
            styled[:, :, 2] = 66.0 + norm_l * 108.0
            inner = binary_erosion(fg_mask, iterations=1)
            rim = fg_mask & (~inner)
            inner_2 = binary_erosion(inner, iterations=1)
            sky_ring = inner & (~inner_2)
            # Top-left sky glint inside rim
            yy_g, xx_g = np.mgrid[0:gh, 0:gw]
            glint_mask = sky_ring & ((yy_g < gh * 0.52) | (norm_l > 0.62))
            styled[glint_mask] = np.array([124.0, 168.0, 206.0], dtype=np.float32)
            styled[rim] = np.array([18.0, 24.0, 34.0], dtype=np.float32)
            rgb_arr = styled
        elif kind == "tar":
            # Deep weathered bitumen patch with subtle aggregate texture + cracked dark border seam
            luma = 0.299 * rgb_arr[:, :, 0] + 0.587 * rgb_arr[:, :, 1] + 0.114 * rgb_arr[:, :, 2]
            in_l = luma[fg_mask]
            lo, hi = float(np.percentile(in_l, 10)), float(np.percentile(in_l, 90))
            norm_l = np.clip((luma - lo) / max(8.0, hi - lo), 0.0, 1.0)
            styled = np.zeros_like(rgb_arr)
            styled[:, :, 0] = 20.0 + norm_l * 24.0
            styled[:, :, 1] = 24.0 + norm_l * 26.0
            styled[:, :, 2] = 31.0 + norm_l * 30.0
            inner = binary_erosion(fg_mask, iterations=1)
            rim = fg_mask & (~inner)
            crack_ring = inner & (~binary_erosion(inner, iterations=1)) & (norm_l < 0.45)
            styled[crack_ring] = np.array([46.0, 52.0, 64.0], dtype=np.float32)
            styled[rim] = np.array([11.0, 14.0, 19.0], dtype=np.float32)
            rgb_arr = styled
        else:
            # Rubble pile: keep crisp weathered concrete & brick tones (clamp bright highlights down from paper white)
            chroma_g = rgb_arr.max(axis=2) - rgb_arr.min(axis=2)
            luma_g = 0.299 * rgb_arr[:, :, 0] + 0.587 * rgb_arr[:, :, 1] + 0.114 * rgb_arr[:, :, 2]
            pale_mask = fg_mask & (luma_g > 165.0) & (chroma_g < 22.0)
            rgb_arr[pale_mask] *= 0.62
            styled = ImageEnhance.Contrast(Image.fromarray(rgb_arr.astype(np.uint8), mode="RGB")).enhance(1.20)
            rgb_arr = np.array(styled, dtype=np.float32)
            inner = binary_erosion(fg_mask, iterations=1)
            rim = fg_mask & (~inner)
            rgb_arr[rim] = np.array([15.0, 23.0, 42.0], dtype=np.float32)

        # Quantize strictly the foreground palette, then composite hard binary RGBA
        fg_rgb = np.where(fg_mask[:, :, None], np.clip(rgb_arr, 0, 255), 0).astype(np.uint8)
        q_fg = Image.fromarray(fg_rgb, mode="RGB").quantize(
            colors=int(spec["n_colors"]),
            method=Image.Quantize.MEDIANCUT,
            dither=Image.Dither.NONE,
        ).convert("RGB")
        q_rgb = np.array(q_fg, dtype=np.uint8)
        if kind == "rubble":
            rim = fg_mask & (~binary_erosion(fg_mask, iterations=1))
            q_rgb[rim] = np.array([15, 23, 42], dtype=np.uint8)
        elif kind == "puddle":
            rim = fg_mask & (~binary_erosion(fg_mask, iterations=1))
            q_rgb[rim] = np.array([18, 24, 34], dtype=np.uint8)
        elif kind == "tar":
            rim = fg_mask & (~binary_erosion(fg_mask, iterations=1))
            q_rgb[rim] = np.array([11, 14, 19], dtype=np.uint8)

        rgba_arr = np.zeros((gh, gw, 4), dtype=np.uint8)
        rgba_arr[:, :, :3] = np.where(fg_mask[:, :, None], q_rgb, 0)
        rgba_arr[:, :, 3] = np.where(fg_mask, 255, 0)
        decal_raw.append((spec, Image.fromarray(rgba_arr, mode="RGBA")))

    del pipe
    torch.cuda.empty_cache()

    # Stage 2: Depth-Anything-V2-Base normal map generation
    print(f"[modal_surfaces_v2] Loading {DEPTH_MODEL_ID} for normal maps...")
    processor = AutoImageProcessor.from_pretrained(DEPTH_MODEL_ID)
    d_model = AutoModelForDepthEstimation.from_pretrained(DEPTH_MODEL_ID).to(device)
    d_model.eval()
    vol.commit()

    def _norm01(a: np.ndarray, mask: np.ndarray | None = None) -> np.ndarray:
        vals = a[mask] if (mask is not None and mask.any()) else a.ravel()
        lo, hi = float(np.percentile(vals, 2.0)), float(np.percentile(vals, 98.0))
        if hi - lo < 1e-5:
            return np.zeros_like(a, dtype=np.float32)
        return np.clip((a - lo) / (hi - lo), 0.0, 1.0).astype(np.float32)

    def _scharr(h_arr: np.ndarray, tileable: bool) -> Tuple[np.ndarray, np.ndarray]:
        if tileable:
            tl = np.roll(np.roll(h_arr, 1, axis=0), 1, axis=1)
            tc = np.roll(h_arr, 1, axis=0)
            tr = np.roll(np.roll(h_arr, 1, axis=0), -1, axis=1)
            ml = np.roll(h_arr, 1, axis=1)
            mr = np.roll(h_arr, -1, axis=1)
            bl = np.roll(np.roll(h_arr, -1, axis=0), 1, axis=1)
            bc = np.roll(h_arr, -1, axis=0)
            br = np.roll(np.roll(h_arr, -1, axis=0), -1, axis=1)
        else:
            p = np.pad(h_arr, 1, mode="edge")
            tl, tc, tr = p[:-2, :-2], p[:-2, 1:-1], p[:-2, 2:]
            ml, mr = p[1:-1, :-2], p[1:-1, 2:]
            bl, bc, br = p[2:, :-2], p[2:, 1:-1], p[2:, 2:]
        gx = ((3.0 * tr + 10.0 * mr + 3.0 * br) - (3.0 * tl + 10.0 * ml + 3.0 * bl)) / 32.0
        gy = ((3.0 * bl + 10.0 * bc + 3.0 * br) - (3.0 * tl + 10.0 * tc + 3.0 * tr)) / 32.0
        return gx.astype(np.float32), gy.astype(np.float32)

    def _predict_depth(img: Image.Image) -> np.ndarray:
        inputs = processor(images=img, return_tensors="pt").to(device)
        with torch.no_grad(), torch.amp.autocast("cuda", dtype=torch.float16, enabled=(device == "cuda")):
            pred = d_model(**inputs).predicted_depth
        return (
            torch.nn.functional.interpolate(
                pred.unsqueeze(1),
                size=(img.height, img.width),
                mode="bicubic",
                align_corners=False,
            )
            .squeeze()
            .float()
            .cpu()
            .numpy()
        )

    def _heights_to_normal(height: np.ndarray, tileable: bool, strength: float, alpha_mask: np.ndarray | None) -> Image.Image:
        gx, gy = _scharr(height, tileable=tileable)
        nx = -gx * strength
        ny = gy * strength
        nz = np.ones_like(nx, dtype=np.float32)
        inv_len = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
        nx *= inv_len
        ny *= inv_len
        nz *= inv_len
        h, w = height.shape
        norm_rgb = np.empty((h, w, 3), dtype=np.uint8)
        norm_rgb[:, :, 0] = np.clip(np.round((nx * 0.5 + 0.5) * 255.0), 0, 255).astype(np.uint8)
        norm_rgb[:, :, 1] = np.clip(np.round((ny * 0.5 + 0.5) * 255.0), 0, 255).astype(np.uint8)
        norm_rgb[:, :, 2] = np.clip(np.round((nz * 0.5 + 0.5) * 255.0), 128, 255).astype(np.uint8)
        if alpha_mask is not None:
            norm_rgb[~alpha_mask] = np.array([128, 128, 255], dtype=np.uint8)
        return Image.fromarray(norm_rgb, mode="RGB")

    outputs: List[Dict[str, Any]] = []

    for spec, q_grid, meta in seamless_raw:
        gw, gh = q_grid.size
        sc = int(spec["scale"])
        tiled = Image.new("RGB", (gw * 3, gh * 3))
        for ty in range(3):
            for tx in range(3):
                tiled.paste(q_grid, (tx * gw, ty * gh))
        infer_sc = max(1, 256 // max(gw, gh))
        tiled_in = tiled.resize((tiled.width * infer_sc, tiled.height * infer_sc), Image.Resampling.NEAREST) if infer_sc > 1 else tiled
        depth_full = _predict_depth(tiled_in)
        cw, ch = gw * infer_sc, gh * infer_sc
        depth_c = Image.fromarray(depth_full[ch : 2 * ch, cw : 2 * cw]).resize((gw, gh), Image.Resampling.BILINEAR)
        neural_h = np.array(depth_c, dtype=np.float32)
        neural_h = neural_h - gaussian_filter(neural_h, sigma=max(8.0, gw * 0.14), mode="reflect")
        neural_h = _norm01(gaussian_filter(neural_h, sigma=1.0, mode="wrap"))

        qf = np.array(q_grid, dtype=np.float32)
        micro_h = _norm01(0.299 * qf[:, :, 0] + 0.587 * qf[:, :, 1] + 0.114 * qf[:, :, 2])
        yy_m, xx_m = np.mgrid[0:gh, 0:gw]
        d_edge = np.minimum(np.minimum(xx_m, gw - 1 - xx_m), np.minimum(yy_m, gh - 1 - yy_m)).astype(np.float32)
        w_neu = 0.5 - 0.5 * np.cos(np.pi * np.clip((d_edge - 3.0) / 8.0, 0.0, 1.0))
        height_grid = _norm01((0.42 * w_neu) * neural_h + (1.0 - 0.42 * w_neu) * micro_h)

        norm_grid = _heights_to_normal(height_grid, tileable=True, strength=float(spec["norm_strength"]), alpha_mask=None)
        diff_out = q_grid.resize((gw * sc, gh * sc), Image.Resampling.NEAREST)
        norm_out = norm_grid.resize((gw * sc, gh * sc), Image.Resampling.NEAREST)

        d_arr = np.array(diff_out, dtype=np.float32)
        dl = 0.299 * d_arr[:, :, 0] + 0.587 * d_arr[:, :, 1] + 0.114 * d_arr[:, :, 2]
        n_arr = np.array(norm_out, dtype=np.float32)

        dbuf, nbuf = io.BytesIO(), io.BytesIO()
        diff_out.save(dbuf, "PNG", optimize=True)
        norm_out.save(nbuf, "PNG", optimize=True)
        outputs.append({
            "id": spec["id"],
            "diff_rel": spec["diff_rel"],
            "norm_rel": spec["norm_rel"],
            "tileable": True,
            "diffuse_bytes": dbuf.getvalue(),
            "normal_bytes": nbuf.getvalue(),
            "metrics": {
                "size": f"{diff_out.width}x{diff_out.height}",
                "luma_mean": round(float(dl.mean()), 2),
                "seam_lr": round(float(np.abs(dl[:, 0] - dl[:, -1]).mean()), 4),
                "seam_tb": round(float(np.abs(dl[0, :] - dl[-1, :]).mean()), 4),
                "norm_seam_lr": round(float(np.abs(n_arr[:, 0] - n_arr[:, -1]).mean()), 4),
                "norm_seam_tb": round(float(np.abs(n_arr[0, :] - n_arr[-1, :]).mean()), 4),
                **meta,
            },
        })

    for spec, rgba_grid in decal_raw:
        gw, gh = rgba_grid.size
        sc = int(spec["scale"])
        arr = np.array(rgba_grid, dtype=np.float32)
        alpha_mask = arr[:, :, 3] > 20.0
        bg = Image.new("RGB", (gw, gh), (52, 58, 68))
        bg.paste(rgba_grid, (0, 0), rgba_grid)
        infer_sc = max(2, 256 // max(gw, gh))
        bg_up = bg.resize((gw * infer_sc, gh * infer_sc), Image.Resampling.NEAREST)
        depth_up = _predict_depth(bg_up)
        depth_g = Image.fromarray(depth_up).resize((gw, gh), Image.Resampling.BILINEAR)
        neural_h = _norm01(gaussian_filter(np.array(depth_g, dtype=np.float32), sigma=0.75, mode="nearest"), alpha_mask)
        luma = (0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2]) / 255.0
        micro_h = _norm01(luma, alpha_mask)
        dist = distance_transform_edt(alpha_mask).astype(np.float32)
        bevel_r = 2.4 if spec["kind"] == "puddle" else 5.5
        bevel_h = np.sqrt(np.clip(2.0 * np.clip(dist / bevel_r, 0.0, 1.0) - np.clip(dist / bevel_r, 0.0, 1.0) ** 2, 0.0, 1.0))

        if spec["kind"] == "puddle":
            # Glossy flat water basin with crisp meniscus rim bevel
            height_grid = _norm01((0.15 * micro_h + 0.85 * bevel_h).astype(np.float32), alpha_mask)
        elif spec["kind"] == "tar":
            height_grid = _norm01((0.30 * neural_h + 0.40 * micro_h + 0.30 * bevel_h).astype(np.float32), alpha_mask)
        else:
            height_grid = _norm01((0.44 * neural_h + 0.32 * micro_h + 0.24 * bevel_h).astype(np.float32), alpha_mask)

        norm_grid = _heights_to_normal(height_grid, tileable=False, strength=float(spec["norm_strength"]), alpha_mask=alpha_mask)
        diff_out = rgba_grid.resize((gw * sc, gh * sc), Image.Resampling.NEAREST)
        norm_out = norm_grid.resize((gw * sc, gh * sc), Image.Resampling.NEAREST)
        # Ensure outside-alpha normal pixels stay strictly flat (128, 128, 255)
        d_rgba = np.array(diff_out)
        n_rgb = np.array(norm_out)
        n_rgb[d_rgba[:, :, 3] <= 20] = np.array([128, 128, 255], dtype=np.uint8)
        norm_out = Image.fromarray(n_rgb, mode="RGB")

        dbuf, nbuf = io.BytesIO(), io.BytesIO()
        diff_out.save(dbuf, "PNG", optimize=True)
        norm_out.save(nbuf, "PNG", optimize=True)
        outputs.append({
            "id": spec["id"],
            "diff_rel": spec["diff_rel"],
            "norm_rel": spec["norm_rel"],
            "tileable": False,
            "diffuse_bytes": dbuf.getvalue(),
            "normal_bytes": nbuf.getvalue(),
            "metrics": {
                "size": f"{diff_out.width}x{diff_out.height}",
                "alpha_coverage": round(float((d_rgba[:, :, 3] > 20).mean()), 3),
                "outside_neutral_ok": bool(np.all(n_rgb[d_rgba[:, :, 3] <= 20] == np.array([128, 128, 255]))),
            },
        })

    return {"outputs": outputs}


def _build_preview(repo_root: Path, outputs: List[Dict[str, Any]]) -> Path:
    import numpy as np
    from PIL import Image, ImageDraw, ImageFont

    cell_w, cell_h = 220, 160
    cols = 3
    rows = len(SEAMLESS_SPECS) + len(DECAL_SPECS)
    sheet = Image.new("RGB", (cols * cell_w + (cols + 1) * 10, rows * (cell_h + 24) + 12), (16, 20, 28))
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.load_default()

    def _checker(w: int, h: int) -> Image.Image:
        yy, xx = np.mgrid[0:h, 0:w]
        chk = ((xx // 12 + yy // 12) % 2) == 0
        arr = np.where(chk[:, :, None], np.array([40, 46, 56], dtype=np.uint8), np.array([28, 33, 42], dtype=np.uint8))
        return Image.fromarray(arr, mode="RGB")

    def _lit_sim(diff_rgba: Image.Image, norm_rgb: Image.Image) -> Image.Image:
        bg = _checker(diff_rgba.width, diff_rgba.height)
        bg.paste(diff_rgba, (0, 0), diff_rgba)
        da = np.array(bg, dtype=np.float32)
        na = (np.array(norm_rgb, dtype=np.float32) / 255.0) * 2.0 - 1.0
        h, w = diff_rgba.height, diff_rgba.width
        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
        dx = (w * 0.35 - xx) / max(32.0, w * 0.5)
        dy = (yy - h * 0.35) / max(32.0, h * 0.5)
        dz = np.full_like(dx, 0.58)
        inv = 1.0 / np.sqrt(dx * dx + dy * dy + dz * dz + 1e-6)
        ndotl = np.clip(na[:, :, 0] * dx * inv + na[:, :, 1] * dy * inv + na[:, :, 2] * dz * inv, 0.0, 1.0)
        lit = da * (0.45 + 0.95 * ndotl[:, :, None])
        return Image.fromarray(np.clip(lit, 0, 255).astype(np.uint8), mode="RGB")

    for r_idx, spec in enumerate(SEAMLESS_SPECS + DECAL_SPECS):
        diff = Image.open(repo_root / spec["diff_rel"]).convert("RGBA")
        norm = Image.open(repo_root / spec["norm_rel"]).convert("RGB")
        is_tile = spec in SEAMLESS_SPECS
        if is_tile:
            d_view = Image.new("RGBA", (diff.width * 2, diff.height * 2))
            n_view = Image.new("RGB", (norm.width * 2, norm.height * 2))
            for ty in range(2):
                for tx in range(2):
                    d_view.paste(diff, (tx * diff.width, ty * diff.height))
                    n_view.paste(norm, (tx * norm.width, ty * norm.height))
            lit_view = _lit_sim(d_view, n_view)
        else:
            d_view = _checker(diff.width, diff.height)
            d_view.paste(diff, (0, 0), diff)
            n_view = norm
            lit_view = _lit_sim(diff, norm)

        y0 = 10 + r_idx * (cell_h + 24)
        for c_idx, (tag, panel_img) in enumerate([
            (f"{spec['id']} ({diff.width}x{diff.height})", d_view.convert("RGB")),
            ("Normal (+Y)", n_view),
            ("Sim PointLight2D", lit_view),
        ]):
            x0 = 10 + c_idx * (cell_w + 10)
            draw.text((x0 + 2, y0), tag, font=font, fill=(226, 232, 240))
            fit = panel_img.copy()
            fit.thumbnail((cell_w, cell_h), Image.Resampling.NEAREST)
            px = x0 + (cell_w - fit.width) // 2
            py = y0 + 16 + (cell_h - fit.height) // 2
            sheet.paste(fit, (px, py))

    out_path = repo_root / "tools/ai_dev/out/surfaces_v2_preview.png"
    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path, "PNG", optimize=True)
    return out_path


@app.local_entrypoint()
def main(only: str = "") -> None:
    repo_root = Path(__file__).resolve().parents[2]
    print(f"Dispatching Modal Pipeline #5 ({only or 'all 5 surfaces/decals'} + normal maps) to Modal L40S...")
    res = generate_surfaces_v2.remote(only=only)
    outputs = res["outputs"]
    for item in outputs:
        dp = repo_root / item["diff_rel"]
        np_path = repo_root / item["norm_rel"]
        dp.parent.mkdir(parents=True, exist_ok=True)
        np_path.parent.mkdir(parents=True, exist_ok=True)
        dp.write_bytes(item["diffuse_bytes"])
        np_path.write_bytes(item["normal_bytes"])
        print(f"  [OK] {item['id']}: {item['metrics']}")
    preview = _build_preview(repo_root, outputs)
    print(f"Saved preview contact sheet: {preview.relative_to(repo_root)}")
