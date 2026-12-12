#!/usr/bin/env python3
"""Modal.com GPU 2D Normal Map Generator for Z-Survivor: Outbreak.

Uses Depth-Anything-V2-Base on a Modal L4 GPU (weights cached in `hy3d-models-cache`)
fused with pixel-aligned luminance micro-relief and alpha silhouette beveling to
synthesize crisp OpenGL (+Y) tangent-space normal maps for Godot 4 CanvasTexture
2D PointLight2D lighting.

Outputs mirror `assets/textures/` under `assets/textures/normals/<rel_stem>_n.png`:
  - Tileable ground/roof/floor tiles use 3x3 toroidal inference + toroidal Scharr
    derivatives so normal maps wrap with 0.00 border seam.
  - Non-tileable props/vehicles/barricades/crates use clamped Scharr derivatives
    with flat neutral (128, 128, 255) outside the sprite's opaque silhouette.

Usage:
  modal run tools/ai_dev/modal_normal_maps.py
  modal run tools/ai_dev/modal_normal_maps.py --only tiles
  modal run tools/ai_dev/modal_normal_maps.py --only props
"""
from __future__ import annotations

import io
import math
from pathlib import Path
from typing import Any, Dict, List, Tuple

import modal

app = modal.App("z-survivor-normal-maps")

vol = modal.Volume.from_name("hy3d-models-cache", create_if_missing=True)
CACHE_DIR = "/cache"
MODEL_ID = "depth-anything/Depth-Anything-V2-Base-hf"

gpu_image = (
    modal.Image.debian_slim(python_version="3.11")
    .env({"HF_HOME": CACHE_DIR, "TOKENIZERS_PARALLELISM": "false"})
    .pip_install(
        "torch==2.5.1",
        "torchvision==0.20.1",
        index_url="https://download.pytorch.org/whl/cu124",
    )
    .pip_install(
        "transformers==4.48.3",
        "accelerate==1.2.1",
        "safetensors",
        "pillow",
        "numpy<2.0",
        "scipy",
    )
)

# (relative path under assets/textures/, tileable, strength, neural_weight, micro_weight, bevel_weight)
TARGET_SPECS: List[Tuple[str, bool, float, float, float, float]] = [
    # Seamless tiled surfaces (ground, roofs, sidewalks, interior floors, rails)
    ("street_tile.png", True, 2.35, 0.45, 0.55, 0.0),
    ("house_roof_pixel.png", True, 2.80, 0.45, 0.55, 0.0),
    ("env/sidewalk_tile.png", True, 2.45, 0.45, 0.55, 0.0),
    ("env/floor_wood_pixel.png", True, 2.40, 0.40, 0.60, 0.0),
    ("env/floor_clinic_tile.png", True, 2.15, 0.35, 0.65, 0.0),
    ("env/floor_industrial_concrete.png", True, 2.45, 0.45, 0.55, 0.0),
    ("env/rail_track_tile.png", True, 2.85, 0.45, 0.55, 0.0),
    # World vehicles, crates, barrels & street landmarks
    ("abandoned_car.png", False, 3.10, 0.50, 0.25, 0.25),
    ("airdrop_crate.png", False, 2.85, 0.45, 0.30, 0.25),
    ("explosive_barrel.png", False, 2.95, 0.45, 0.25, 0.30),
    ("loot_crate.png", False, 2.85, 0.45, 0.30, 0.25),
    ("supply_vending.png", False, 2.90, 0.45, 0.30, 0.25),
    ("env/wrecked_police_cruiser.png", False, 3.20, 0.52, 0.24, 0.24),
    ("env/wrecked_ambulance.png", False, 3.20, 0.52, 0.24, 0.24),
    ("env/dumpster.png", False, 3.00, 0.48, 0.28, 0.24),
    ("env/extraction_chopper_hull.png", False, 3.15, 0.54, 0.22, 0.24),
    ("env/extraction_chopper_rotor.png", False, 2.20, 0.35, 0.40, 0.25),
    ("env/helipad_lz.png", False, 1.90, 0.30, 0.70, 0.0),
    ("env/jersey_barrier.png", False, 2.95, 0.45, 0.30, 0.25),
    ("env/sandbag_wall.png", False, 3.15, 0.48, 0.28, 0.24),
    ("env/manhole_cover.png", False, 2.50, 0.35, 0.45, 0.20),
    ("env/road_crosswalk.png", False, 1.40, 0.25, 0.75, 0.0),
    ("env/streetlamp.png", False, 2.55, 0.40, 0.30, 0.30),
    ("env/transit_gate_pillar.png", False, 2.95, 0.45, 0.30, 0.25),
    ("env/rail_boxcar.png", False, 3.15, 0.50, 0.28, 0.22),
    ("env/rail_buffer_stop.png", False, 2.85, 0.45, 0.30, 0.25),
    # Building architecture, roofs, doors, windows & barricades
    ("env/barricade_stage_1.png", False, 2.80, 0.42, 0.34, 0.24),
    ("env/barricade_stage_2.png", False, 2.90, 0.42, 0.34, 0.24),
    ("env/barricade_stage_3.png", False, 3.00, 0.42, 0.34, 0.24),
    ("env/door_awning.png", False, 2.70, 0.42, 0.34, 0.24),
    ("env/door_leaf.png", False, 2.75, 0.42, 0.34, 0.24),
    ("env/roof_hvac.png", False, 2.95, 0.48, 0.30, 0.22),
    ("env/roof_skylight.png", False, 2.65, 0.45, 0.35, 0.20),
    ("env/roof_vent.png", False, 2.75, 0.45, 0.30, 0.25),
    ("env/win_closed.png", False, 2.50, 0.40, 0.38, 0.22),
    ("env/win_open.png", False, 2.50, 0.40, 0.38, 0.22),
    ("env/win_broken.png", False, 2.60, 0.40, 0.38, 0.22),
    ("env/win_cleared.png", False, 2.40, 0.40, 0.38, 0.22),
    # Interior props & searchable containers
    ("env/prop_workbench.png", False, 2.95, 0.46, 0.32, 0.22),
    ("env/prop_generator.png", False, 3.05, 0.48, 0.30, 0.22),
    ("env/prop_clinic_gurney.png", False, 2.75, 0.45, 0.30, 0.25),
    ("env/prop_cot_bed.png", False, 2.80, 0.46, 0.30, 0.24),
    ("env/prop_diner_booth.png", False, 2.85, 0.46, 0.30, 0.24),
    ("env/prop_diner_counter.png", False, 2.80, 0.45, 0.32, 0.23),
    ("env/prop_med_cabinet.png", False, 2.80, 0.45, 0.32, 0.23),
    ("env/prop_metal_shelf.png", False, 2.90, 0.45, 0.33, 0.22),
    ("env/prop_table.png", False, 2.75, 0.45, 0.32, 0.23),
    ("env/container_clinic_closed.png", False, 2.80, 0.42, 0.32, 0.26),
    ("env/container_clinic_open.png", False, 2.80, 0.42, 0.32, 0.26),
    ("env/container_diner_closed.png", False, 2.80, 0.42, 0.32, 0.26),
    ("env/container_diner_open.png", False, 2.80, 0.42, 0.32, 0.26),
    ("env/container_hardware_closed.png", False, 2.80, 0.42, 0.32, 0.26),
    ("env/container_hardware_open.png", False, 2.80, 0.42, 0.32, 0.26),
    ("env/container_police_closed.png", False, 2.80, 0.42, 0.32, 0.26),
    ("env/container_police_open.png", False, 2.80, 0.42, 0.32, 0.26),
    ("env/container_street_closed.png", False, 2.80, 0.42, 0.32, 0.26),
    ("env/container_street_open.png", False, 2.80, 0.42, 0.32, 0.26),
    # Street pads & raised decals
    ("env/pad_safehouse.png", False, 1.85, 0.30, 0.60, 0.10),
    ("env/pad_clinic_triage.png", False, 1.85, 0.30, 0.60, 0.10),
    ("env/pad_hardware_caution.png", False, 1.95, 0.30, 0.60, 0.10),
    ("env/pad_police_beacon.png", False, 2.45, 0.40, 0.35, 0.25),
    ("env/decal_rubble_pile.png", False, 2.85, 0.42, 0.34, 0.24),
    ("env/decal_street_foliage.png", False, 2.25, 0.35, 0.45, 0.20),
    ("env/asphalt_crack.png", False, 2.30, 0.25, 0.75, 0.0),
]

PREVIEW_KEYS = [
    "street_tile.png",
    "house_roof_pixel.png",
    "env/sidewalk_tile.png",
    "env/floor_wood_pixel.png",
    "env/wrecked_police_cruiser.png",
    "env/wrecked_ambulance.png",
    "env/dumpster.png",
    "env/prop_workbench.png",
    "env/barricade_stage_3.png",
    "loot_crate.png",
    "env/pad_clinic_triage.png",
    "env/extraction_chopper_hull.png",
]


@app.function(
    image=gpu_image,
    gpu="L4",
    volumes={CACHE_DIR: vol},
    timeout=600,
)
def synthesize_normal_maps_batch(items: List[Dict[str, Any]]) -> List[Dict[str, Any]]:
    import numpy as np
    import torch
    from PIL import Image
    from scipy.ndimage import distance_transform_edt, gaussian_filter
    from transformers import AutoImageProcessor, AutoModelForDepthEstimation

    device = "cuda" if torch.cuda.is_available() else "cpu"
    print(f"[modal_normal_maps] Loading {MODEL_ID} on {device} for {len(items)} assets...")
    processor = AutoImageProcessor.from_pretrained(MODEL_ID)
    model = AutoModelForDepthEstimation.from_pretrained(MODEL_ID).to(device)
    model.eval()
    vol.commit()

    def _norm01(arr: np.ndarray, mask: np.ndarray | None = None) -> np.ndarray:
        vals = arr[mask] if (mask is not None and mask.any()) else arr.ravel()
        lo = float(np.percentile(vals, 2.0))
        hi = float(np.percentile(vals, 98.0))
        if hi - lo < 1e-5:
            return np.zeros_like(arr, dtype=np.float32)
        return np.clip((arr - lo) / (hi - lo), 0.0, 1.0).astype(np.float32)

    def _scharr_gradients(h: np.ndarray, tileable: bool) -> Tuple[np.ndarray, np.ndarray]:
        if tileable:
            # Exact toroidal wrapping for 0.00 border seam
            tl = np.roll(np.roll(h, 1, axis=0), 1, axis=1)
            tc = np.roll(h, 1, axis=0)
            tr = np.roll(np.roll(h, 1, axis=0), -1, axis=1)
            ml = np.roll(h, 1, axis=1)
            mr = np.roll(h, -1, axis=1)
            bl = np.roll(np.roll(h, -1, axis=0), 1, axis=1)
            bc = np.roll(h, -1, axis=0)
            br = np.roll(np.roll(h, -1, axis=0), -1, axis=1)
        else:
            p = np.pad(h, 1, mode="edge")
            tl, tc, tr = p[:-2, :-2], p[:-2, 1:-1], p[:-2, 2:]
            ml, mr = p[1:-1, :-2], p[1:-1, 2:]
            bl, bc, br = p[2:, :-2], p[2:, 1:-1], p[2:, 2:]
        gx = ((3.0 * tr + 10.0 * mr + 3.0 * br) - (3.0 * tl + 10.0 * ml + 3.0 * bl)) / 32.0
        gy = ((3.0 * bl + 10.0 * bc + 3.0 * br) - (3.0 * tl + 10.0 * tc + 3.0 * tr)) / 32.0
        return gx.astype(np.float32), gy.astype(np.float32)

    def _predict_depth(rgb_img: Image.Image) -> np.ndarray:
        inputs = processor(images=rgb_img, return_tensors="pt").to(device)
        with torch.no_grad(), torch.amp.autocast("cuda", dtype=torch.float16, enabled=(device == "cuda")):
            outputs = model(**inputs)
            pred = outputs.predicted_depth
        pred_up = torch.nn.functional.interpolate(
            pred.unsqueeze(1),
            size=(rgb_img.height, rgb_img.width),
            mode="bicubic",
            align_corners=False,
        ).squeeze().float().cpu().numpy()
        return pred_up

    results: List[Dict[str, Any]] = []
    for item in items:
        rel_path: str = item["rel_path"]
        tileable: bool = bool(item["tileable"])
        strength: float = float(item["strength"])
        w_neural: float = float(item["w_neural"])
        w_micro: float = float(item["w_micro"])
        w_bevel: float = float(item["w_bevel"])

        rgba = Image.open(io.BytesIO(item["png_bytes"])).convert("RGBA")
        w, h = rgba.size
        arr = np.array(rgba, dtype=np.float32)
        alpha_mask = arr[:, :, 3] > 20.0

        # Upscale small pixel art cleanly before Depth-Anything-V2 so neural encoder sees crisp structure
        infer_scale = max(1, min(4, math.ceil(256.0 / max(w, h))))

        if tileable:
            rgb_base = rgba.convert("RGB")
            tiled = Image.new("RGB", (w * 3, h * 3))
            for ty in range(3):
                for tx in range(3):
                    tiled.paste(rgb_base, (tx * w, ty * h))
            if infer_scale > 1:
                tiled_up = tiled.resize((tiled.width * infer_scale, tiled.height * infer_scale), Image.Resampling.NEAREST)
            else:
                tiled_up = tiled
            depth_full = _predict_depth(tiled_up)
            # Crop center tile and downsample smoothly to native resolution
            cw, ch = w * infer_scale, h * infer_scale
            depth_center = depth_full[ch : 2 * ch, cw : 2 * cw]
            depth_img = Image.fromarray(depth_center).resize((w, h), Image.Resampling.BILINEAR)
            neural_h = _norm01(np.array(depth_img, dtype=np.float32))
            # Mild periodic smoothing to suppress neural crop wobble while preserving macro relief
            neural_h = gaussian_filter(neural_h, sigma=1.1, mode="wrap")
            neural_h = _norm01(neural_h)
        else:
            # Composite onto neutral mid-slate backdrop so transparent void does not skew depth scale
            bg = Image.new("RGB", (w, h), (52, 58, 68))
            bg.paste(rgba, (0, 0), rgba)
            if infer_scale > 1:
                bg_up = bg.resize((w * infer_scale, h * infer_scale), Image.Resampling.NEAREST)
            else:
                bg_up = bg
            depth_up = _predict_depth(bg_up)
            depth_img = Image.fromarray(depth_up).resize((w, h), Image.Resampling.BILINEAR)
            neural_h = _norm01(np.array(depth_img, dtype=np.float32), alpha_mask)
            neural_h = gaussian_filter(neural_h, sigma=0.75, mode="nearest")
            neural_h = _norm01(neural_h, alpha_mask)

        # Crisp pixel luminance micro-relief (bright highlights = raised, dark cracks/seams = recessed)
        luma = (0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2]) / 255.0
        micro_h = _norm01(luma, alpha_mask if not tileable else None)

        # Alpha-mask rounded silhouette pillow bevel for non-tileable props
        if not tileable and w_bevel > 0.0 and alpha_mask.any():
            dist = distance_transform_edt(alpha_mask).astype(np.float32)
            bevel_radius = max(3.0, min(10.0, min(w, h) * 0.18))
            bevel_h = np.clip(dist / bevel_radius, 0.0, 1.0)
            # Smooth quarter-circle dome profile
            bevel_h = np.sqrt(np.clip(2.0 * bevel_h - bevel_h * bevel_h, 0.0, 1.0)).astype(np.float32)
        else:
            bevel_h = np.zeros((h, w), dtype=np.float32)

        height = (w_neural * neural_h + w_micro * micro_h + w_bevel * bevel_h).astype(np.float32)
        height = _norm01(height, alpha_mask if not tileable else None)

        gx, gy = _scharr_gradients(height, tileable=tileable)
        # OpenGL (+Y up) convention for Godot 4 CanvasTexture:
        #   nx = -dz/dx * strength (right-sloping -> R > 128)
        #   ny = +dz/dy * strength (top-facing slope has dz/dy > 0 -> G > 128)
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

        if not tileable:
            # Neutral flat normal outside opaque sprite mask so transparent margins never bleed
            norm_rgb[~alpha_mask] = np.array([128, 128, 255], dtype=np.uint8)

        out_buf = io.BytesIO()
        Image.fromarray(norm_rgb, mode="RGB").save(out_buf, "PNG", optimize=True)

        seam_lr = float(np.abs(norm_rgb[:, 0].astype(float) - norm_rgb[:, -1].astype(float)).mean())
        seam_tb = float(np.abs(norm_rgb[0, :].astype(float) - norm_rgb[-1, :].astype(float)).mean())
        xy_std = float(np.sqrt(nx[alpha_mask].var() + ny[alpha_mask].var())) if alpha_mask.any() else 0.0

        results.append({
            "rel_path": rel_path,
            "normal_bytes": out_buf.getvalue(),
            "seam_lr": seam_lr,
            "seam_tb": seam_tb,
            "xy_std": xy_std,
        })

    print(f"[modal_normal_maps] Synthesized {len(results)} normal maps on {device}.")
    return results


def _build_preview_sheet(repo_root: Path) -> Path:
    import numpy as np
    from PIL import Image, ImageDraw, ImageFont

    tex_root = repo_root / "assets" / "textures"
    norm_root = tex_root / "normals"
    rows = []
    for rel in PREVIEW_KEYS:
        dpath = tex_root / rel
        npath = norm_root / (rel[:-4] + "_n.png")
        if dpath.is_file() and npath.is_file():
            rows.append((rel, dpath, npath))

    cell = 128
    pad = 8
    header = 22
    cols = 3  # Diffuse | Normal Map | Simulated Warm 2D PointLight
    w = cols * (cell + pad) + pad
    h = len(rows) * (cell + header + pad) + pad
    sheet = Image.new("RGB", (w, h), (16, 20, 28))
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.load_default()

    # Simulated 2D warm top-left flashlight (L = normalize(-0.55, 0.55, 0.62) in OpenGL +Y up)
    lx, ly, lz = -0.55, 0.55, 0.62
    llen = math.sqrt(lx * lx + ly * ly + lz * lz)
    lx, ly, lz = lx / llen, ly / llen, lz / llen

    for ri, (rel, dpath, npath) in enumerate(rows):
        y0 = pad + ri * (cell + header + pad)
        draw.text((pad, y0 + 4), f"{rel}  [Diffuse | Normal (+Y) | Sim PointLight2D]", font=font, fill=(224, 232, 240))
        diff = Image.open(dpath).convert("RGBA")
        norm = Image.open(npath).convert("RGB")
        # Fit preserving aspect ratio into cell x cell
        scale = min(cell / diff.width, cell / diff.height)
        nw, nh = max(1, int(round(diff.width * scale))), max(1, int(round(diff.height * scale)))
        diff_r = diff.resize((nw, nh), Image.Resampling.NEAREST)
        norm_r = norm.resize((nw, nh), Image.Resampling.NEAREST)

        # Compute simulated 2D lit image
        da = np.array(diff_r, dtype=np.float32)
        na = (np.array(norm_r, dtype=np.float32) / 255.0) * 2.0 - 1.0
        ndotl = np.clip(na[:, :, 0] * lx + na[:, :, 1] * ly + na[:, :, 2] * lz, 0.0, 1.0)
        # Ambient indigo (0.34, 0.40, 0.52) + warm flashlight directional term
        lit = np.empty_like(da[:, :, :3])
        lit[:, :, 0] = da[:, :, 0] * (0.36 + 1.05 * ndotl)
        lit[:, :, 1] = da[:, :, 1] * (0.40 + 0.96 * ndotl)
        lit[:, :, 2] = da[:, :, 2] * (0.52 + 0.78 * ndotl)
        lit_rgba = np.dstack([np.clip(lit, 0, 255).astype(np.uint8), da[:, :, 3].astype(np.uint8)])
        lit_im = Image.fromarray(lit_rgba, mode="RGBA")

        ox = (cell - nw) // 2
        oy = (cell - nh) // 2
        panels = [diff_r, norm_r.convert("RGBA"), lit_im]
        for ci, pim in enumerate(panels):
            x0 = pad + ci * (cell + pad)
            draw.rectangle((x0, y0 + header, x0 + cell - 1, y0 + header + cell - 1), fill=(26, 32, 42), outline=(52, 64, 82))
            sheet.paste(pim, (x0 + ox, y0 + header + oy), pim)

    out_path = repo_root / "tools" / "ai_dev" / "out" / "normal_maps_preview.png"
    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path, "PNG", optimize=True)
    return out_path


@app.local_entrypoint()
def main(only: str = "all") -> None:
    repo_root = Path(__file__).resolve().parents[2]
    tex_root = repo_root / "assets" / "textures"
    norm_root = tex_root / "normals"

    payload: List[Dict[str, Any]] = []
    for rel_path, tileable, strength, w_neural, w_micro, w_bevel in TARGET_SPECS:
        if only == "tiles" and not tileable:
            continue
        if only == "props" and tileable:
            continue
        src = tex_root / rel_path
        if not src.is_file():
            print(f"[skip] Missing source texture: {src}")
            continue
        payload.append({
            "rel_path": rel_path,
            "tileable": tileable,
            "strength": strength,
            "w_neural": w_neural,
            "w_micro": w_micro,
            "w_bevel": w_bevel,
            "png_bytes": src.read_bytes(),
        })

    if not payload:
        raise SystemExit("No matching textures found to process.")

    print(f"Dispatching {len(payload)} textures to Modal L4 GPU ({MODEL_ID})...")
    outputs = synthesize_normal_maps_batch.remote(payload)

    total_bytes = 0
    for item in outputs:
        rel_path = item["rel_path"]
        out_path = norm_root / (rel_path[:-4] + "_n.png")
        out_path.parent.mkdir(parents=True, exist_ok=True)
        out_path.write_bytes(item["normal_bytes"])
        total_bytes += len(item["normal_bytes"])
        print(
            f"  wrote {out_path.relative_to(repo_root)} "
            f"({len(item['normal_bytes'])/1024:.1f} KiB | xy_std={item['xy_std']:.3f} | seam=({item['seam_lr']:.1f},{item['seam_tb']:.1f}))"
        )

    preview = _build_preview_sheet(repo_root)
    print(f"Generated {len(outputs)} normal maps ({total_bytes/1024:.1f} KiB total) + preview {preview.relative_to(repo_root)}")
