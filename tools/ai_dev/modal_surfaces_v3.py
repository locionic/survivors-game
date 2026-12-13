#!/usr/bin/env python3
"""Modal.com GPU Pipeline #6: Final 5 Procedural Decals & Clinic Floor FLUX Overhaul.

Reuses the exact cached Modal L40S container image (`shuttleai/shuttle-3-diffusion`
+ `depth-anything/Depth-Anything-V2-Base-hf` in `hy3d-models-cache`) to replace the
remaining <1 KB procedural floor/decal sprites with crisp 16-bit FLUX diffuse +
OpenGL (+Y) normal map pairs:
  1. assets/textures/env/floor_clinic_tile.png    (128x128 seamless pale-mint clinic tile)
  2. assets/textures/env/decal_oil_stain.png      (80x56 transparent iridescent oil slick)
  3. assets/textures/env/decal_trash_scatter.png  (64x48 transparent urban paper/can/box debris)
  4. assets/textures/env/decal_street_foliage.png (64x48 transparent weed tufts & moss)
  5. assets/textures/env/asphalt_crack.png        (80x56 transparent branching asphalt fissure)

Plus matching `assets/textures/normals/env/<name>_n.png` and `tools/ai_dev/out/surfaces_v3_preview.png`.

Usage:
  modal run tools/ai_dev/modal_surfaces_v3.py
  modal run tools/ai_dev/modal_surfaces_v3.py --only decal_oil_stain
"""
from __future__ import annotations

import io
from pathlib import Path
from typing import Any, Dict, List, Tuple

import modal

app = modal.App("z-survivor-surfaces-v3")

vol = modal.Volume.from_name("hy3d-models-cache", create_if_missing=True)
CACHE_DIR = "/cache"
FLUX_MODEL_ID = "shuttleai/shuttle-3-diffusion"
DEPTH_MODEL_ID = "depth-anything/Depth-Anything-V2-Base-hf"

# Exact same image definition as modal_street_tile.py / modal_surfaces_v2.py for cached reuse.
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

CLINIC_SPEC: Dict[str, Any] = {
    "id": "floor_clinic_tile",
    "pack": "v3",
    "diff_rel": "assets/textures/env/floor_clinic_tile.png",
    "norm_rel": "assets/textures/normals/env/floor_clinic_tile_n.png",
    "grid_w": 64,
    "grid_h": 64,
    "scale": 2,
    "seed": 9301,
    "target_luma": 86.0,
    "target_std": 9.5,
    "tint": (0.90, 1.05, 1.03),
    "sat_keep": 0.75,
    "n_colors": 24,
    "norm_strength": 2.35,
    "prompt": (
        "Macro overhead photograph straight down at worn pale-mint hospital ceramic floor tiles, "
        "subtle dust scuffs and matte clinical porcelain surface texture, flat even diffuse indoor "
        "lighting, zero perspective, no furniture, no blood, no borders"
    ),
}

LAB_TILE_SPEC: Dict[str, Any] = {
    "id": "floor_lab_tile",
    "pack": "sector12",
    "diff_rel": "assets/textures/env/floor_lab_tile.png",
    "norm_rel": "assets/textures/normals/env/floor_lab_tile_n.png",
    "grid_w": 64,
    "grid_h": 64,
    "scale": 2,
    "seed": 9501,
    "target_luma": 74.0,
    "target_std": 10.5,
    "tint": (0.86, 0.98, 1.12),
    "sat_keep": 0.78,
    "n_colors": 24,
    "norm_strength": 2.45,
    "prompt": (
        "Macro overhead photograph straight down at cold industrial steel and frost-dusted teal containment "
        "laboratory floor plates with fine diamond grip wear, flat even diffuse overhead lighting, "
        "zero perspective, no pipes, no border"
    ),
}

TILE_SPECS: List[Dict[str, Any]] = [CLINIC_SPEC, LAB_TILE_SPEC]

DECAL_SPECS: List[Dict[str, Any]] = [
    {
        "id": "decal_oil_stain",
        "diff_rel": "assets/textures/env/decal_oil_stain.png",
        "norm_rel": "assets/textures/normals/env/decal_oil_stain_n.png",
        "grid_w": 40,
        "grid_h": 28,
        "scale": 2,
        "gen_w": 1024,
        "gen_h": 720,
        "seed": 9401,
        "n_colors": 22,
        "norm_strength": 1.85,
        "kind": "oil",
        "prompt": (
            "Overhead top-down 16-bit pixel art single irregular leaked black motor oil puddle slick "
            "isolated in the center on a plain flat uniform light-grey paper background, glossy dark "
            "charcoal oil with subtle iridescent teal and violet sheen, wide clean margin on all sides, no text"
        ),
    },
    {
        "id": "decal_trash_scatter",
        "diff_rel": "assets/textures/env/decal_trash_scatter.png",
        "norm_rel": "assets/textures/normals/env/decal_trash_scatter_n.png",
        "grid_w": 32,
        "grid_h": 24,
        "scale": 2,
        "gen_w": 1024,
        "gen_h": 768,
        "seed": 9405,
        "n_colors": 24,
        "norm_strength": 2.75,
        "kind": "trash",
        "prompt": (
            "Overhead top-down 16-bit pixel art scattered urban street litter pieces isolated on a plain flat "
            "uniform pure white background, three separate crushed red soda cans, crumpled beige newspaper sheets "
            "and torn brown cardboard scraps spread loosely apart, crisp pixel art, no ground shadow, no round mat, no text"
        ),
    },
    {
        "id": "decal_street_foliage",
        "diff_rel": "assets/textures/env/decal_street_foliage.png",
        "norm_rel": "assets/textures/normals/env/decal_street_foliage_n.png",
        "grid_w": 32,
        "grid_h": 24,
        "scale": 2,
        "gen_w": 1024,
        "gen_h": 768,
        "seed": 9406,
        "n_colors": 22,
        "norm_strength": 2.65,
        "kind": "foliage",
        "prompt": (
            "Overhead top-down 16-bit pixel art wild overgrown jagged pavement weed tufts and leafy green sprouts "
            "fanning outward isolated on a plain flat uniform pure white background, distinct spiky emerald and olive "
            "grass blades with moss sprigs, crisp cel shading, no dirt circle, no drop shadow, no text"
        ),
    },
    {
        "id": "asphalt_crack",
        "diff_rel": "assets/textures/env/asphalt_crack.png",
        "norm_rel": "assets/textures/normals/env/asphalt_crack_n.png",
        "grid_w": 40,
        "grid_h": 28,
        "scale": 2,
        "gen_w": 1024,
        "gen_h": 720,
        "seed": 9404,
        "n_colors": 18,
        "norm_strength": 2.85,
        "kind": "crack",
        "prompt": (
            "Overhead top-down 16-bit pixel art branching jagged dark fracture crack fissure in concrete "
            "isolated in the center on a plain flat uniform light-grey paper background, sharp dark forked "
            "fissure veins tapering cleanly toward tips, wide clean empty margin around all sides, no text"
        ),
    },
    {
        "id": "decal_bio_sludge",
        "pack": "sector12",
        "diff_rel": "assets/textures/env/decal_bio_sludge.png",
        "norm_rel": "assets/textures/normals/env/decal_bio_sludge_n.png",
        "grid_w": 48,
        "grid_h": 32,
        "scale": 2,
        "gen_w": 1024,
        "gen_h": 704,
        "seed": 9502,
        "n_colors": 22,
        "norm_strength": 2.05,
        "kind": "sludge",
        "prompt": (
            "Overhead top-down 16-bit pixel art single irregular leaked glowing cyan-emerald biohazard chemical "
            "puddle spill isolated in the center on a plain flat uniform pure white background, crisp bubbly "
            "mutagenic liquid rim with bright cyan highlights, wide empty white margin, no text"
        ),
    },
    {
        "id": "decal_cryo_frost",
        "pack": "sector12",
        "diff_rel": "assets/textures/env/decal_cryo_frost.png",
        "norm_rel": "assets/textures/normals/env/decal_cryo_frost_n.png",
        "grid_w": 40,
        "grid_h": 28,
        "scale": 2,
        "gen_w": 1024,
        "gen_h": 720,
        "seed": 9503,
        "n_colors": 22,
        "norm_strength": 2.70,
        "kind": "frost",
        "prompt": (
            "Overhead top-down 16-bit pixel art jagged crystalline blue-cyan frozen cryo ice patch and frozen "
            "frost shards fanning outward isolated on a plain flat uniform dark-navy background, sharp crystal "
            "facets with bright pale-cyan highlights, wide clean margin, no circle, no text"
        ),
    },
]


@app.function(
    image=gpu_image,
    gpu="L40S",
    volumes={CACHE_DIR: vol},
    timeout=900,
)
def generate_surfaces_v3(only: str = "", pack: str = "v3") -> Dict[str, Any]:
    import numpy as np
    import torch
    from diffusers import FluxPipeline
    from PIL import Image, ImageEnhance
    from scipy.ndimage import (
        binary_dilation,
        binary_erosion,
        binary_fill_holes,
        distance_transform_edt,
        gaussian_filter,
        label,
    )
    from transformers import AutoImageProcessor, AutoModelForDepthEstimation

    device = "cuda" if torch.cuda.is_available() else "cpu"
    print(f"[modal_surfaces_v3] Loading {FLUX_MODEL_ID} on {device}...")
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
        out[:, 0, :], out[:, -1, :] = ex, ex
        ey = 0.5 * (out[0, :, :] + out[-1, :, :])
        out[0, :, :], out[-1, :, :] = ey, ey
        return np.clip(out, 0, 255)

    def _apply_clinic_grout(arr: np.ndarray) -> np.ndarray:
        # 16x16 ceramic clinic tiles offset by 8px so border row/col 0 & 63 sit mid-tile
        out = arr.copy()
        h, w, _ = out.shape
        step = max(8, h // 4)
        half_s = step // 2
        for ry in range(4):
            for rx in range(4):
                shift = 1.0 + 0.03 * (((rx + ry) % 2) * 2 - 1)
                for dy in range(step):
                    yy = (ry * step - half_s + dy) % h
                    for dx in range(step):
                        xx = (rx * step - half_s + dx) % w
                        out[yy, xx, :] *= shift
        for idx in range(4):
            g_pos = (idx * step - half_s) % h
            out[g_pos, :, :] *= 0.68
            out[(g_pos + 1) % h, :, :] *= 1.07
            out[:, g_pos, :] *= 0.68
            out[:, (g_pos + 1) % w, :] *= 1.07
        return np.clip(out, 46.0, 128.0)

    def _extract_decal_mask(raw_rgb: np.ndarray, kind: str, seed_val: int, gw: int, gh: int) -> np.ndarray:
        h, w, _ = raw_rgb.shape
        border = np.concatenate(
            [
                raw_rgb[: max(8, h // 10), :, :].reshape(-1, 3),
                raw_rgb[-max(8, h // 10) :, :, :].reshape(-1, 3),
                raw_rgb[:, : max(8, w // 10), :].reshape(-1, 3),
                raw_rgb[:, -max(8, w // 10) :, :].reshape(-1, 3),
            ],
            axis=0,
        )
        bg_med = np.median(border, axis=0)
        bg_dist = np.linalg.norm(raw_rgb - bg_med[None, None, :], axis=2)
        bg_luma = 0.299 * bg_med[0] + 0.587 * bg_med[1] + 0.114 * bg_med[2]
        fg_luma = 0.299 * raw_rgb[:, :, 0] + 0.587 * raw_rgb[:, :, 1] + 0.114 * raw_rgb[:, :, 2]

        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
        nx = (xx - (w - 1) * 0.5) / ((w - 1) * 0.37)
        ny = (yy - (h - 1) * 0.5) / ((h - 1) * 0.37)
        ang = np.arctan2(ny, nx)
        r = np.sqrt(nx * nx + ny * ny)
        p1 = (seed_val % 11) * 0.55
        p2 = (seed_val % 7) * 0.80
        wobble = (
            0.90
            + 0.14 * np.cos(2.0 * ang + p1)
            + 0.09 * np.sin(3.0 * ang + p2)
            + 0.06 * np.cos(5.0 * ang - p1 * 0.4)
        )

        if kind == "crack":
            # Keep genuine branching dark fissure veins rather than filling into a solid polygon
            vein = ((bg_luma - fg_luma) > 32.0) & (bg_dist > 28.0) & (r <= 1.12)
            vein = binary_dilation(vein, iterations=2)
            vein_img = Image.fromarray((vein.astype(np.uint8) * 255), mode="L").resize((gw, gh), Image.Resampling.BILINEAR)
            m_arr = np.array(vein_img, dtype=np.float32) > 96.0
            labeled, n_comp = label(m_arr)
            if n_comp > 0:
                counts = np.bincount(labeled.ravel())
                counts[0] = 0
                keep = counts >= 6
                keep[0] = False
                m_arr = keep[labeled]
            # Guarantee non-empty organic crack fallback if FLUX drew ultra-thin hairlines
            if float(m_arr.mean()) < 0.05:
                m_arr = np.zeros((gh, gw), dtype=bool)
                cy, cx = gh // 2, gw // 2
                for dx in range(-gw // 3, gw // 3 + 1):
                    py = cy + int(round(2.0 * np.sin(dx * 0.25)))
                    px = cx + dx
                    if 2 <= px < gw - 2 and 2 <= py < gh - 2:
                        m_arr[py, px] = True
                        if dx % 5 == 0 and py + 3 < gh - 2:
                            m_arr[py + 1 : py + 4, px] = True
            m_arr[:2, :] = False
            m_arr[-2:, :] = False
            m_arr[:, :2] = False
            m_arr[:, -2:] = False
            return m_arr

        if kind == "oil":
            fg = ((bg_luma - fg_luma) > 46.0) & (fg_luma < 145.0) & (r <= (wobble * 1.05))
            fg = binary_fill_holes(fg)
            labeled, n_comp = label(fg)
            if n_comp > 0:
                counts = np.bincount(labeled.ravel())
                counts[0] = 0
                best_lbl = int(np.argmax(counts))
                fg = labeled == best_lbl
            cov = float(fg.mean())
            if cov < 0.08 or cov > 0.72:
                fg = r <= (wobble * 0.80)
        elif kind == "sludge":
            chroma = raw_rgb.max(axis=2) - raw_rgb.min(axis=2)
            fg = ((bg_dist > 34.0) | (chroma > 26.0)) & (fg_luma < 232.0) & (r <= (wobble * 1.08))
            fg = binary_fill_holes(fg)
            labeled, n_comp = label(fg)
            if n_comp > 0:
                counts = np.bincount(labeled.ravel())
                counts[0] = 0
                best_lbl = int(np.argmax(counts))
                fg = labeled == best_lbl
            cov = float(fg.mean())
            if cov < 0.10 or cov > 0.72:
                fg = r <= (wobble * 0.82)
        elif kind == "frost":
            fg = ((bg_dist > 38.0) | ((fg_luma - bg_luma) > 36.0)) & (r <= (wobble * 1.15))
            fg = binary_fill_holes(fg)
            mask_img = Image.fromarray((fg.astype(np.uint8) * 255), mode="L").resize((gw, gh), Image.Resampling.BILINEAR)
            m_arr = np.array(mask_img, dtype=np.float32) > 120.0
            labeled, n_comp = label(m_arr)
            if n_comp > 0:
                counts = np.bincount(labeled.ravel())
                counts[0] = 0
                keep = counts >= 4
                keep[0] = False
                m_arr = keep[labeled]
            m_arr[:2, :] = False
            m_arr[-2:, :] = False
            m_arr[:, :2] = False
            m_arr[:, -2:] = False
            return binary_fill_holes(m_arr)
        else:
            # White/light-grey paper backdrop -> keep colored/shaded litter or jagged foliage clusters without halos
            chroma = raw_rgb.max(axis=2) - raw_rgb.min(axis=2)
            not_paper = (fg_luma < 224.0) | (chroma > 20.0)
            fg = ((bg_dist > 30.0) | (chroma > 22.0)) & not_paper & (r <= (wobble * 1.18))
            fg = binary_fill_holes(fg)
            mask_img = Image.fromarray((fg.astype(np.uint8) * 255), mode="L").resize((gw, gh), Image.Resampling.BILINEAR)
            m_arr = np.array(mask_img, dtype=np.float32) > 118.0
            labeled, n_comp = label(m_arr)
            if n_comp > 0:
                counts = np.bincount(labeled.ravel())
                counts[0] = 0
                keep = counts >= 4
                keep[0] = False
                m_arr = keep[labeled]
            m_arr[:2, :] = False
            m_arr[-2:, :] = False
            m_arr[:, :2] = False
            m_arr[:, -2:] = False
            return binary_fill_holes(m_arr)

        mask_img = Image.fromarray((fg.astype(np.uint8) * 255), mode="L").resize((gw, gh), Image.Resampling.BILINEAR)
        m_arr = np.array(mask_img, dtype=np.float32) > 128.0
        m_arr[:2, :] = False
        m_arr[-2:, :] = False
        m_arr[:, :2] = False
        m_arr[:, -2:] = False
        return binary_fill_holes(m_arr)

    only_ids = {part.strip() for part in only.split(",") if part.strip()}
    active_tiles = [
        s for s in TILE_SPECS
        if (s["id"] in only_ids if only_ids else s.get("pack", "v3") == pack)
    ]
    tile_grids: List[Tuple[Dict[str, Any], Image.Image, Dict[str, Any]]] = []

    for tile_spec in active_tiles:
        best_arr = None
        best_band = 999.0
        for attempt in range(3):
            cur_seed = int(tile_spec["seed"]) + attempt * 17
            gen = torch.Generator(device).manual_seed(cur_seed)
            raw = pipe(
                prompt=tile_spec["prompt"],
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
            print(f"[modal_surfaces_v3] {tile_spec['id']} seed={cur_seed} band_variation={band:.3f}")
            if band < best_band:
                best_band = band
                best_arr = cand
            if band < 0.14:
                break

        wrapped = Image.fromarray(best_arr.astype(np.uint8), mode="RGB")
        wrapped = ImageEnhance.Contrast(wrapped).enhance(1.16)
        wrapped = ImageEnhance.Sharpness(wrapped).enhance(1.20)
        small = wrapped.resize((tile_spec["grid_w"], tile_spec["grid_h"]), Image.Resampling.LANCZOS)
        arr = np.array(small, dtype=np.float32)

        luma = 0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2]
        cur_mean = max(12.0, float(luma.mean()))
        cur_std = max(2.0, float(luma.std()))
        l_adj = (luma - cur_mean) * np.clip(float(tile_spec["target_std"]) / cur_std, 0.70, 1.45) + float(
            tile_spec["target_luma"]
        )
        l_adj = np.clip(l_adj, 44.0, 132.0)
        arr = arr * (l_adj / np.maximum(luma, 1.0))[:, :, None]
        l_now = (0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2])[:, :, None]
        arr = l_now + (arr - l_now) * float(tile_spec["sat_keep"])
        tr, tg, tb = tile_spec["tint"]
        arr[:, :, 0] *= tr
        arr[:, :, 1] *= tg
        arr[:, :, 2] *= tb
        arr = _apply_clinic_grout(arr)

        ex = 0.5 * (arr[:, 0, :] + arr[:, -1, :])
        arr[:, 0, :], arr[:, -1, :] = ex, ex
        ey = 0.5 * (arr[0, :, :] + arr[-1, :, :])
        arr[0, :, :], arr[-1, :, :] = ey, ey

        t_grid = Image.fromarray(np.clip(arr, 42, 134).astype(np.uint8), mode="RGB").quantize(
            colors=int(tile_spec["n_colors"]),
            method=Image.Quantize.MEDIANCUT,
            dither=Image.Dither.NONE,
        ).convert("RGB")
        tile_grids.append((tile_spec, t_grid, {"band_variation": round(best_band, 4)}))

    active_decals = [
        s for s in DECAL_SPECS
        if (s["id"] in only_ids if only_ids else s.get("pack", "v3") == pack)
    ]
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
        kind = str(spec["kind"])
        fg_mask = _extract_decal_mask(raw_arr, kind, int(spec["seed"]), gw, gh)

        small_rgb = raw.resize((gw, gh), Image.Resampling.LANCZOS)
        rgb_arr = np.array(small_rgb, dtype=np.float32)

        if kind == "oil":
            luma = 0.299 * rgb_arr[:, :, 0] + 0.587 * rgb_arr[:, :, 1] + 0.114 * rgb_arr[:, :, 2]
            in_l = luma[fg_mask]
            lo, hi = float(np.percentile(in_l, 8)), float(np.percentile(in_l, 92))
            norm_l = np.clip((luma - lo) / max(8.0, hi - lo), 0.0, 1.0)
            styled = np.zeros_like(rgb_arr)
            # Dark motor-oil core with iridescent teal/violet shimmer bands
            irid = 0.5 + 0.5 * np.sin(norm_l * 7.5)
            styled[:, :, 0] = 16.0 + norm_l * 24.0 + irid * 22.0
            styled[:, :, 1] = 20.0 + norm_l * 34.0 + (1.0 - irid) * 26.0
            styled[:, :, 2] = 28.0 + norm_l * 46.0 + irid * 28.0
            rim = fg_mask & (~binary_erosion(fg_mask, iterations=1))
            styled[rim] = np.array([12.0, 15.0, 22.0], dtype=np.float32)
            rgb_arr = styled
        elif kind == "crack":
            # Expand 1px chipped light-slate aggregate rim outside dark crack core
            core_mask = fg_mask.copy()
            chipped_rim = binary_dilation(core_mask, iterations=1) & (~core_mask)
            fg_mask = core_mask | chipped_rim
            styled = np.zeros_like(rgb_arr)
            styled[core_mask] = np.array([16.0, 20.0, 27.0], dtype=np.float32)
            styled[chipped_rim] = np.array([76.0, 86.0, 102.0], dtype=np.float32)
            rgb_arr = styled
        elif kind == "foliage":
            styled = ImageEnhance.Contrast(Image.fromarray(rgb_arr.astype(np.uint8), mode="RGB")).enhance(1.22)
            rgb_arr = np.array(styled, dtype=np.float32)
            # Keep natural moss/olive green dominance
            rgb_arr[:, :, 0] *= 0.88
            rgb_arr[:, :, 1] *= 1.08
            rgb_arr[:, :, 2] *= 0.82
        elif kind == "sludge":
            luma = 0.299 * rgb_arr[:, :, 0] + 0.587 * rgb_arr[:, :, 1] + 0.114 * rgb_arr[:, :, 2]
            in_l = luma[fg_mask] if fg_mask.any() else luma.ravel()
            lo, hi = float(np.percentile(in_l, 8)), float(np.percentile(in_l, 92))
            norm_l = np.clip((luma - lo) / max(8.0, hi - lo), 0.0, 1.0)
            styled = np.zeros_like(rgb_arr)
            styled[:, :, 0] = 10.0 + norm_l * 24.0
            styled[:, :, 1] = 85.0 + norm_l * 135.0
            styled[:, :, 2] = 95.0 + norm_l * 125.0
            rgb_arr = styled
        elif kind == "frost":
            styled = ImageEnhance.Contrast(Image.fromarray(rgb_arr.astype(np.uint8), mode="RGB")).enhance(1.24)
            rgb_arr = np.array(styled, dtype=np.float32)
            rgb_arr[:, :, 0] *= 0.80
            rgb_arr[:, :, 1] *= 1.04
            rgb_arr[:, :, 2] *= 1.18
        else:
            styled = ImageEnhance.Contrast(Image.fromarray(rgb_arr.astype(np.uint8), mode="RGB")).enhance(1.20)
            rgb_arr = np.array(styled, dtype=np.float32)

        fg_rgb = np.where(fg_mask[:, :, None], np.clip(rgb_arr, 0, 255), 0).astype(np.uint8)
        q_fg = Image.fromarray(fg_rgb, mode="RGB").quantize(
            colors=int(spec["n_colors"]),
            method=Image.Quantize.MEDIANCUT,
            dither=Image.Dither.NONE,
        ).convert("RGB")
        q_rgb = np.array(q_fg, dtype=np.uint8)
        if kind in ("trash", "foliage", "frost"):
            rim = fg_mask & (~binary_erosion(fg_mask, iterations=1))
            q_rgb[rim] = np.clip(q_rgb[rim].astype(np.float32) * 0.55, 14, 175).astype(np.uint8)
        elif kind in ("oil", "sludge"):
            rim = fg_mask & (~binary_erosion(fg_mask, iterations=1))
            q_rgb[rim] = np.array([10, 42, 48] if kind == "sludge" else [12, 15, 22], dtype=np.uint8)

        rgba_arr = np.zeros((gh, gw, 4), dtype=np.uint8)
        rgba_arr[:, :, :3] = np.where(fg_mask[:, :, None], q_rgb, 0)
        rgba_arr[:, :, 3] = np.where(fg_mask, 255, 0)
        decal_raw.append((spec, Image.fromarray(rgba_arr, mode="RGBA")))

    del pipe
    torch.cuda.empty_cache()

    print(f"[modal_surfaces_v3] Loading {DEPTH_MODEL_ID} for normal maps...")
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

    for tile_spec, tile_grid, tile_meta in tile_grids:
        gw, gh = tile_grid.size
        sc = int(tile_spec["scale"])
        tiled = Image.new("RGB", (gw * 3, gh * 3))
        for ty in range(3):
            for tx in range(3):
                tiled.paste(tile_grid, (tx * gw, ty * gh))
        infer_sc = max(1, 256 // max(gw, gh))
        tiled_in = tiled.resize((tiled.width * infer_sc, tiled.height * infer_sc), Image.Resampling.NEAREST) if infer_sc > 1 else tiled
        depth_full = _predict_depth(tiled_in)
        cw, ch = gw * infer_sc, gh * infer_sc
        depth_c = Image.fromarray(depth_full[ch : 2 * ch, cw : 2 * cw]).resize((gw, gh), Image.Resampling.BILINEAR)
        neural_h = np.array(depth_c, dtype=np.float32)
        neural_h = neural_h - gaussian_filter(neural_h, sigma=max(8.0, gw * 0.14), mode="reflect")
        neural_h = _norm01(gaussian_filter(neural_h, sigma=1.0, mode="wrap"))

        qf = np.array(tile_grid, dtype=np.float32)
        micro_h = _norm01(0.299 * qf[:, :, 0] + 0.587 * qf[:, :, 1] + 0.114 * qf[:, :, 2])
        yy_m, xx_m = np.mgrid[0:gh, 0:gw]
        d_edge = np.minimum(np.minimum(xx_m, gw - 1 - xx_m), np.minimum(yy_m, gh - 1 - yy_m)).astype(np.float32)
        w_neu = 0.5 - 0.5 * np.cos(np.pi * np.clip((d_edge - 3.0) / 8.0, 0.0, 1.0))
        height_grid = _norm01((0.35 * w_neu) * neural_h + (1.0 - 0.35 * w_neu) * micro_h)

        norm_grid = _heights_to_normal(height_grid, tileable=True, strength=float(tile_spec["norm_strength"]), alpha_mask=None)
        diff_out = tile_grid.resize((gw * sc, gh * sc), Image.Resampling.NEAREST)
        norm_out = norm_grid.resize((gw * sc, gh * sc), Image.Resampling.NEAREST)

        d_arr = np.array(diff_out, dtype=np.float32)
        dl = 0.299 * d_arr[:, :, 0] + 0.587 * d_arr[:, :, 1] + 0.114 * d_arr[:, :, 2]
        dbuf, nbuf = io.BytesIO(), io.BytesIO()
        diff_out.save(dbuf, "PNG", optimize=True)
        norm_out.save(nbuf, "PNG", optimize=True)
        outputs.append({
            "id": tile_spec["id"],
            "diff_rel": tile_spec["diff_rel"],
            "norm_rel": tile_spec["norm_rel"],
            "diffuse_bytes": dbuf.getvalue(),
            "normal_bytes": nbuf.getvalue(),
            "metrics": {
                "size": f"{diff_out.width}x{diff_out.height}",
                "luma_mean": round(float(dl.mean()), 2),
                "seam_lr": round(float(np.abs(dl[:, 0] - dl[:, -1]).mean()), 4),
                "seam_tb": round(float(np.abs(dl[0, :] - dl[-1, :]).mean()), 4),
                **tile_meta,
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
        bevel_r = 2.2 if spec["kind"] in ("oil", "crack") else 5.0
        bevel_h = np.sqrt(np.clip(2.0 * np.clip(dist / bevel_r, 0.0, 1.0) - np.clip(dist / bevel_r, 0.0, 1.0) ** 2, 0.0, 1.0))

        if spec["kind"] == "oil":
            height_grid = _norm01((0.20 * micro_h + 0.80 * bevel_h).astype(np.float32), alpha_mask)
        elif spec["kind"] == "crack":
            # Recessed dark crack core (0.0), raised chipped aggregate rim (1.0)
            height_grid = _norm01((0.85 * micro_h + 0.15 * bevel_h).astype(np.float32), alpha_mask)
        else:
            height_grid = _norm01((0.44 * neural_h + 0.34 * micro_h + 0.22 * bevel_h).astype(np.float32), alpha_mask)

        norm_grid = _heights_to_normal(height_grid, tileable=False, strength=float(spec["norm_strength"]), alpha_mask=alpha_mask)
        diff_out = rgba_grid.resize((gw * sc, gh * sc), Image.Resampling.NEAREST)
        norm_out = norm_grid.resize((gw * sc, gh * sc), Image.Resampling.NEAREST)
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
            "diffuse_bytes": dbuf.getvalue(),
            "normal_bytes": nbuf.getvalue(),
            "metrics": {
                "size": f"{diff_out.width}x{diff_out.height}",
                "alpha_coverage": round(float((d_rgba[:, :, 3] > 20).mean()), 3),
                "outside_neutral_ok": bool(np.all(n_rgb[d_rgba[:, :, 3] <= 20] == np.array([128, 128, 255]))),
            },
        })

    return {"outputs": outputs}


def _build_preview(repo_root: Path, pack: str = "v3") -> Path:
    import numpy as np
    from PIL import Image, ImageDraw, ImageFont

    tile_ids = {s["id"] for s in TILE_SPECS}
    all_specs = [s for s in (TILE_SPECS + DECAL_SPECS) if s.get("pack", "v3") == pack]
    cell_w, cell_h = 220, 160
    cols = 3
    rows = len(all_specs)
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

    for r_idx, spec in enumerate(all_specs):
        diff = Image.open(repo_root / spec["diff_rel"]).convert("RGBA")
        norm = Image.open(repo_root / spec["norm_rel"]).convert("RGB")
        if spec["id"] in tile_ids:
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

    preview_name = "sector12_art_preview.png" if pack == "sector12" else "surfaces_v3_preview.png"
    out_path = repo_root / "tools/ai_dev/out" / preview_name
    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path, "PNG", optimize=True)
    return out_path


@app.local_entrypoint()
def main(only: str = "", pack: str = "v3") -> None:
    repo_root = Path(__file__).resolve().parents[2]
    print(f"Dispatching Modal Surfaces Generator (pack={pack}, {only or 'all matching'} + normal maps) to Modal L40S...")
    res = generate_surfaces_v3.remote(only=only, pack=pack)
    for item in res["outputs"]:
        dp = repo_root / item["diff_rel"]
        np_path = repo_root / item["norm_rel"]
        dp.parent.mkdir(parents=True, exist_ok=True)
        np_path.parent.mkdir(parents=True, exist_ok=True)
        dp.write_bytes(item["diffuse_bytes"])
        np_path.write_bytes(item["normal_bytes"])
        print(f"  [OK] {item['id']}: {item['metrics']}")
    preview = _build_preview(repo_root, pack=pack)
    print(f"Saved preview contact sheet: {preview.relative_to(repo_root)}")
