"""Modal.com GPU + Blender CPU Art & World Cohesion Generator for Z-Survivor: Outbreak (v1.6).

Runs two parallel Modal pipelines:
  1. FLUX.1-schnell (L40S GPU, Apache 2.0 ungated):
     - Tactical rain-soaked quarantine lobby backdrop (`assets/textures/lobby_bg.webp`, 960x540)
     - 8 unified graphic-novel codec portraits (`assets/textures/portraits/portrait_<id>.webp`, 160x160)
       for SWAT, Scout, Pyro, Medic, Dr. Vance, Ash, Kuro, and Vanguard-01
     - Storefront cover key art (`build/storefront/cover_itch_630x500.png` & `cover_16x9_1280x720.png`)
  2. Blender CPU 3-Band Toon + Procedural 16-bit Tiles ($0 GPU):
     - `assets/textures/abandoned_car.png` (96x54 weathered civilian sedan matching cruiser/ambulance)
     - `assets/textures/supply_vending.png` (48x56 glowing weathered supply vending unit)
     - `assets/textures/env/floor_wood_pixel.png` (64x64 seamless weathered floorboards)
     - `assets/textures/env/floor_clinic_tile.png` (64x64 seamless clinical tile)
     - `assets/textures/env/floor_industrial_concrete.png` (64x64 seamless cracked concrete)

Usage:
  modal run tools/ai_dev/modal_v16_art.py
  modal run tools/ai_dev/modal_v16_art.py --only flux
  modal run tools/ai_dev/modal_v16_art.py --only props
"""
from __future__ import annotations

import io
import json
import math
import subprocess
import tempfile
from pathlib import Path
from typing import Any, Dict, List, Tuple

import modal

app = modal.App("z-survivor-v16-art")

vol = modal.Volume.from_name("hy3d-models-cache", create_if_missing=True)
CACHE_DIR = "/cache"

flux_image = (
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
    )
)

blender_image = (
    modal.Image.debian_slim(python_version="3.11")
    .apt_install("blender", "libgl1", "libglib2.0-0", "libxi6", "libxrender1")
    .pip_install("pillow", "numpy")
)


# ---------------------------------------------------------------------------
# 1. FLUX.1-schnell Specs (Key Art + 8 Unified Codec Portraits)
# ---------------------------------------------------------------------------
PORTRAIT_STYLE = (
    "cel-shaded graphic novel ink portrait bust, steel-blue rim light on dark navy radio backdrop, "
    "tactical indie game codec style, high contrast, no text"
)

FLUX_PORTRAITS: List[Dict[str, Any]] = [
    {
        "id": "swat",
        "prompt": (
            f"SWAT breacher in cobalt ballistic helmet, glowing cyan visor goggles, charcoal balaclava, navy kevlar armor, {PORTRAIT_STYLE}"
        ),
        "seed": 6111,
    },
    {
        "id": "scout",
        "prompt": (
            f"Agile recon scout in weathered olive hood and scarf, night-vision goggles on brow, sharp alert eyes, tan leather strap, {PORTRAIT_STYLE}"
        ),
        "seed": 6112,
    },
    {
        "id": "pyro",
        "prompt": (
            f"Demolition pyro specialist in heavy charcoal respirator gas mask, glowing amber lenses, scorched dark crimson fireproof collar, {PORTRAIT_STYLE}"
        ),
        "seed": 6113,
    },
    {
        "id": "medic",
        "prompt": (
            f"Field combat medic in white and teal trauma vest with red cross patch, dark tactical cap, radio earpiece, calm gaze, {PORTRAIT_STYLE}"
        ),
        "seed": 6114,
    },
    {
        "id": "vance",
        "prompt": (
            f"Doctor Vance female triage doctor, tied dark hair, thin glasses, white lab coat over teal scrubs, red cross lapel pin, {PORTRAIT_STYLE}"
        ),
        "seed": 6115,
    },
    {
        "id": "ash",
        "prompt": (
            f"Ash tough female survivor wearing crimson tactical headband, olive plate vest over dark henley, smudged cheek, fierce gaze, {PORTRAIT_STYLE}"
        ),
        "seed": 6116,
    },
    {
        "id": "kuro",
        "prompt": (
            f"Kuro gritty East Asian mechanic engineer, messy dark hair, brass amber welding goggles on forehead, navy jacket with yellow hazard stripes, {PORTRAIT_STYLE}"
        ),
        "seed": 6117,
    },
    {
        "id": "vanguard",
        "prompt": (
            f"Vanguard-01 military radio command dispatcher in dim bunker, boom mic headset, polarized visor reflecting amber radar glow, {PORTRAIT_STYLE}"
        ),
        "seed": 6118,
    },
]

FLUX_KEYART: List[Dict[str, Any]] = [
    {
        "id": "lobby_bg",
        "w": 1024,
        "h": 576,
        "out_w": 960,
        "out_h": 540,
        "prompt": (
            "Rain-soaked quarantined suburban crossroads at twilight, wet asphalt reflecting warm amber streetlight and burning barrel, "
            "barricaded safehouse on left, wrecked police cruiser with faint blue-red strobe, zombie silhouettes in mist, "
            "cel-shaded graphic novel survival game art, dark vignette top and bottom, no text"
        ),
        "seed": 6211,
    },
    {
        "id": "cover_keyart",
        "w": 1280,
        "h": 720,
        "out_w": 1280,
        "out_h": 720,
        "prompt": (
            "Tactical SWAT survivor in cobalt helmet and glowing cyan visor holding pump shotgun, flashlight cutting through pouring night rain, "
            "barricaded street, glowing-eyed zombie horde in blue mist, orange burning barrel rim light, "
            "high-contrast cel-shaded graphic novel game cover art, no text, no title"
        ),
        "seed": 6212,
    },
]


def _style_codec_portrait(im, size: int = 160):
    import numpy as np
    from PIL import Image, ImageEnhance

    im = im.convert("RGB").resize((size, size), Image.Resampling.LANCZOS)
    im = ImageEnhance.Contrast(im).enhance(1.12)
    im = ImageEnhance.Sharpness(im).enhance(1.15)
    arr = np.array(im, dtype=np.float32)

    # Subtle tactical CRT/codec scanlines & dark edge vignette for unified UI polish
    yy, xx = np.mgrid[0:size, 0:size]
    nx = (xx - size * 0.5) / (size * 0.5)
    ny = (yy - size * 0.5) / (size * 0.5)
    rad = np.sqrt(nx * nx + ny * ny)
    vig = np.clip(1.0 - np.maximum(0.0, rad - 0.68) * 0.52, 0.58, 1.0)
    scan = np.where((yy % 3) == 0, 0.94, 1.0).astype(np.float32)
    factor = (vig * scan)[:, :, None]
    arr = np.clip(arr * factor, 0, 255).astype(np.uint8)
    return Image.fromarray(arr, "RGB")


@app.function(image=flux_image, gpu="L40S", volumes={CACHE_DIR: vol}, timeout=600)
def generate_flux_art() -> Dict[str, bytes]:
    import torch
    from diffusers import FluxPipeline
    from PIL import Image

    pipe = FluxPipeline.from_pretrained(
        "shuttleai/shuttle-3-diffusion",
        torch_dtype=torch.bfloat16,
    ).to("cuda")
    vol.commit()

    outputs: Dict[str, bytes] = {}

    # 1. Key art (Lobby BG + Storefront Covers)
    for spec in FLUX_KEYART:
        gen = torch.Generator("cuda").manual_seed(int(spec["seed"]))
        img = pipe(
            prompt=spec["prompt"],
            width=int(spec["w"]),
            height=int(spec["h"]),
            num_inference_steps=4,
            guidance_scale=3.5,
            max_sequence_length=256,
            generator=gen,
        ).images[0]

        if spec["id"] == "lobby_bg":
            resized = img.convert("RGB").resize((spec["out_w"], spec["out_h"]), Image.Resampling.LANCZOS)
            buf = io.BytesIO()
            resized.save(buf, format="WEBP", quality=84, method=6)
            outputs["assets/textures/lobby_bg.webp"] = buf.getvalue()
            print(f"[flux] lobby_bg.webp ({len(buf.getvalue())} B)")
        else:
            full = img.convert("RGB").resize((1280, 720), Image.Resampling.LANCZOS)
            buf16 = io.BytesIO()
            full.save(buf16, format="PNG", optimize=True)
            outputs["build/storefront/cover_16x9_1280x720.png"] = buf16.getvalue()

            # Center-crop 630x500 itch.io cover cleanly
            target_ratio = 630.0 / 500.0
            cur_w, cur_h = full.size
            crop_w = int(round(cur_h * target_ratio))
            x0 = max(0, (cur_w - crop_w) // 2)
            itch_img = full.crop((x0, 0, x0 + crop_w, cur_h)).resize((630, 500), Image.Resampling.LANCZOS)
            buf_itch = io.BytesIO()
            itch_img.save(buf_itch, format="PNG", optimize=True)
            outputs["build/storefront/cover_itch_630x500.png"] = buf_itch.getvalue()
            print(f"[flux] storefront covers ({len(buf16.getvalue())} B / {len(buf_itch.getvalue())} B)")

    # 2. 8 Unified Codec Portraits
    for idx, pspec in enumerate(FLUX_PORTRAITS):
        gen = torch.Generator("cuda").manual_seed(int(pspec["seed"]))
        raw = pipe(
            prompt=pspec["prompt"],
            width=512,
            height=512,
            num_inference_steps=4,
            guidance_scale=3.5,
            max_sequence_length=256,
            generator=gen,
        ).images[0]
        styled = _style_codec_portrait(raw, size=160)
        buf = io.BytesIO()
        styled.save(buf, format="WEBP", quality=86, method=6)
        rel = f"assets/textures/portraits/portrait_{pspec['id']}.webp"
        outputs[rel] = buf.getvalue()
        print(f"[flux portrait {idx + 1}/{len(FLUX_PORTRAITS)}] {rel} ({len(buf.getvalue())} B)")

    return outputs


# ---------------------------------------------------------------------------
# 2. Blender CPU 3-Band Toon Props + Seamless 16-bit Interior Floor Tiles
# ---------------------------------------------------------------------------
BLENDER_V16_PROPS_SCRIPT = r'''
import bpy
import json
import math
import os
import sys
from mathutils import Euler, Vector

argv = sys.argv
args = argv[argv.index("--") + 1:] if "--" in argv else []
cfg = json.loads(args[0])
out_path = cfg["out_path"]
spec = cfg["spec"]
w_px = int(spec["w"])
h_px = int(spec["h"])
kind = spec["kind"]

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 10
scene.cycles.use_denoising = False
scene.cycles.max_bounces = 1
scene.cycles.diffuse_bounces = 0
scene.cycles.glossy_bounces = 0
scene.cycles.transparent_max_bounces = 4
scene.cycles.pixel_filter_type = "BOX"
scene.cycles.filter_width = 0.01
scene.view_settings.view_transform = "Standard"
scene.view_settings.exposure = 0.0

world = bpy.data.worlds.new("PropWorld")
scene.world = world
world.use_nodes = True
bg = world.node_tree.nodes.get("Background")
if bg:
    bg.inputs[0].default_value = (0.0, 0.0, 0.0, 1.0)
    bg.inputs[1].default_value = 0.0

scene.render.resolution_x = w_px * 2
scene.render.resolution_y = h_px * 2
scene.render.resolution_percentage = 100
scene.render.film_transparent = True
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"

cam_data = bpy.data.cameras.new("OrthoCam")
cam_data.type = "ORTHO"
cam_data.ortho_scale = float(spec["ortho"])
cam_obj = bpy.data.objects.new("OrthoCam", cam_data)
scene.collection.objects.link(cam_obj)
scene.camera = cam_obj

cam_target = Vector((0.0, 0.0, float(spec.get("target_z", 0.35))))
pitch_deg = float(spec.get("pitch", 48.0))
dist = 6.0
cam_obj.location = (
    0.0,
    -dist * math.cos(math.radians(pitch_deg)),
    cam_target.z + dist * math.sin(math.radians(pitch_deg)),
)
cam_obj.rotation_euler = (cam_target - cam_obj.location).to_track_quat("-Z", "Y").to_euler()

KEY_DIR = Vector((-0.55, -0.58, 0.60)).normalized()
RIM_DIR = Vector((0.45, 0.65, 0.52)).normalized()


def srgb_to_lin(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_lin(h: str):
    h = h.lstrip("#")
    return (srgb_to_lin(int(h[0:2], 16) / 255.0), srgb_to_lin(int(h[2:4], 16) / 255.0), srgb_to_lin(int(h[4:6], 16) / 255.0))


def make_toon_mat(name, stops, ao_str=0.35, emissive=0.0):
    s0, s1, s2 = hex_lin(stops[0]), hex_lin(stops[1]), hex_lin(stops[2])
    s3 = hex_lin(stops[3]) if len(stops) >= 4 else None
    m = bpy.data.materials.new(name=name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    emit = nt.nodes.new("ShaderNodeEmission")
    emit.inputs["Strength"].default_value = 1.0 + emissive
    geom = nt.nodes.new("ShaderNodeNewGeometry")
    dot_k = nt.nodes.new("ShaderNodeVectorMath")
    dot_k.operation = "DOT_PRODUCT"
    dot_k.inputs[1].default_value = tuple(KEY_DIR)
    nt.links.new(geom.outputs["Normal"], dot_k.inputs[0])

    mr = nt.nodes.new("ShaderNodeMapRange")
    mr.inputs["From Min"].default_value = -0.35
    mr.inputs["From Max"].default_value = 0.85
    mr.clamp = True
    nt.links.new(dot_k.outputs["Value"], mr.inputs["Value"])
    shade = mr.outputs["Result"]

    if ao_str > 0.0:
        ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
        ao.samples = 10
        ao.inputs["Distance"].default_value = 0.25
        ao_inv = nt.nodes.new("ShaderNodeMath")
        ao_inv.operation = "SUBTRACT"
        ao_inv.inputs[0].default_value = 1.0
        nt.links.new(ao.outputs["AO"], ao_inv.inputs[1])
        ao_mul = nt.nodes.new("ShaderNodeMath")
        ao_mul.operation = "MULTIPLY"
        ao_mul.inputs[1].default_value = ao_str
        nt.links.new(ao_inv.outputs["Value"], ao_mul.inputs[0])
        sub = nt.nodes.new("ShaderNodeMath")
        sub.operation = "SUBTRACT"
        sub.use_clamp = True
        nt.links.new(shade, sub.inputs[0])
        nt.links.new(ao_mul.outputs["Value"], sub.inputs[1])
        shade = sub.outputs["Value"]

    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "CONSTANT"
    ramp.color_ramp.elements[0].position = 0.0
    ramp.color_ramp.elements[0].color = (*s0, 1.0)
    ramp.color_ramp.elements[1].position = 0.38
    ramp.color_ramp.elements[1].color = (*s1, 1.0)
    e2 = ramp.color_ramp.elements.new(0.74)
    e2.color = (*s2, 1.0)
    nt.links.new(shade, ramp.inputs["Fac"])
    col = ramp.outputs["Color"]

    if s3 is not None:
        dot_r = nt.nodes.new("ShaderNodeVectorMath")
        dot_r.operation = "DOT_PRODUCT"
        dot_r.inputs[1].default_value = tuple(RIM_DIR)
        nt.links.new(geom.outputs["Normal"], dot_r.inputs[0])
        gt = nt.nodes.new("ShaderNodeMath")
        gt.operation = "GREATER_THAN"
        gt.inputs[1].default_value = 0.78
        nt.links.new(dot_r.outputs["Value"], gt.inputs[0])
        mix = nt.nodes.new("ShaderNodeMixRGB")
        mix.inputs["Color2"].default_value = (*s3, 1.0)
        nt.links.new(gt.outputs["Value"], mix.inputs["Fac"])
        nt.links.new(col, mix.inputs["Color1"])
        col = mix.outputs["Color"]

    nt.links.new(col, emit.inputs["Color"])
    nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    return m


def add_box(name, loc, dims, mat, rot=(0.0, 0.0, 0.0), bevel=0.03):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    o = bpy.context.active_object
    o.name = name
    o.scale = dims
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel > 0.0:
        mod = o.modifiers.new("Bevel", "BEVEL")
        mod.width = min(bevel, min(dims) * 0.25)
        mod.segments = 2
    o.rotation_euler = Euler(rot, "XYZ")
    o.data.materials.append(mat)
    return o


def add_cyl(name, loc, r, d, mat, rot=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=r, depth=d, location=loc)
    o = bpy.context.active_object
    o.name = name
    o.rotation_euler = Euler(rot, "XYZ")
    o.data.materials.append(mat)
    return o


if kind == "abandoned_car":
    m_body  = make_toon_mat("body",  ["#2C3B4E", "#4A627E", "#7390B0", "#9AB6D4"])
    m_rust  = make_toon_mat("rust",  ["#4A2316", "#7E3E26", "#B05B38"])
    m_glass = make_toon_mat("glass", ["#162432", "#28435C", "#527C9E"])
    m_tire  = make_toon_mat("tire",  ["#12141A", "#222630", "#383F50"])
    m_bump  = make_toon_mat("bump",  ["#252A32", "#444D5A", "#727E90"])
    m_head  = make_toon_mat("head",  ["#946A1A", "#EAB308", "#FEF08A"], ao_str=0.0, emissive=0.15)
    m_tail  = make_toon_mat("tail",  ["#7A1818", "#DC2626", "#FCA5A5"], ao_str=0.0, emissive=0.15)

    # Lower chassis & hood/trunk
    add_box("chassis", (0.0, 0.0, 0.26), (2.25, 0.98, 0.34), m_body, bevel=0.05)
    add_box("hood_rust", (0.68, -0.08, 0.43), (0.62, 0.56, 0.04), m_rust, bevel=0.01)
    add_box("trunk_rust", (-0.78, 0.14, 0.43), (0.44, 0.42, 0.04), m_rust, bevel=0.01)
    # Cabin roof & greenhouse
    add_box("cabin", (-0.08, 0.0, 0.58), (1.16, 0.86, 0.36), m_body, bevel=0.06)
    add_box("windshield", (0.48, 0.0, 0.56), (0.12, 0.74, 0.28), m_glass, rot=(0.0, math.radians(-22.0), 0.0), bevel=0.01)
    add_box("rear_glass", (-0.64, 0.0, 0.56), (0.12, 0.72, 0.26), m_glass, rot=(0.0, math.radians(20.0), 0.0), bevel=0.01)
    add_box("side_glass_f", (-0.08, -0.435, 0.56), (0.94, 0.04, 0.22), m_glass, bevel=0.01)
    add_box("side_glass_b", (-0.08, 0.435, 0.56), (0.94, 0.04, 0.22), m_glass, bevel=0.01)
    # Bumpers & lights
    add_box("bumper_f", (1.14, 0.0, 0.19), (0.12, 0.96, 0.16), m_bump, bevel=0.02)
    add_box("bumper_r", (-1.14, 0.0, 0.19), (0.12, 0.96, 0.16), m_bump, bevel=0.02)
    add_box("head_L", (1.13, 0.30, 0.31), (0.06, 0.20, 0.10), m_head, bevel=0.01)
    add_box("head_R", (1.13, -0.30, 0.31), (0.06, 0.20, 0.10), m_head, bevel=0.01)
    add_box("tail_L", (-1.13, 0.32, 0.31), (0.06, 0.18, 0.10), m_tail, bevel=0.01)
    add_box("tail_R", (-1.13, -0.32, 0.31), (0.06, 0.18, 0.10), m_tail, bevel=0.01)
    # Wheels
    for wx in (-0.68, 0.68):
        for wy in (-0.48, 0.48):
            add_cyl(f"wheel_{wx}_{wy}", (wx, wy, 0.16), 0.17, 0.14, m_tire, rot=(math.radians(90.0), 0.0, 0.0))

elif kind == "supply_vending":
    m_shell = make_toon_mat("shell", ["#222938", "#3B4861", "#5C6F91", "#8298BC"])
    m_trim  = make_toon_mat("trim",  ["#6B1B1E", "#B91C1C", "#EF4444"])
    m_glass = make_toon_mat("glass", ["#0E4B5A", "#06B6D4", "#A5F3FC"], ao_str=0.0, emissive=0.28)
    m_amber = make_toon_mat("amber", ["#92400E", "#F59E0B", "#FEF08A"], ao_str=0.0, emissive=0.25)
    m_dark  = make_toon_mat("dark",  ["#111318", "#1F2430", "#353E52"])

    add_box("cabinet", (0.0, 0.0, 0.56), (0.88, 0.56, 1.12), m_shell, bevel=0.04)
    add_box("top_sign", (0.0, -0.27, 1.00), (0.76, 0.08, 0.18), m_trim, bevel=0.02)
    add_box("sign_glow", (0.0, -0.31, 1.00), (0.56, 0.03, 0.08), m_amber, bevel=0.01)
    add_box("glass_panel", (-0.08, -0.28, 0.56), (0.52, 0.06, 0.58), m_glass, bevel=0.015)
    for sy in (0.74, 0.56, 0.38):
        add_box(f"shelf_{sy}", (-0.08, -0.30, sy), (0.48, 0.04, 0.03), m_dark, bevel=0.005)
    add_box("keypad", (0.29, -0.29, 0.62), (0.14, 0.05, 0.24), m_dark, bevel=0.01)
    add_box("keypad_led", (0.29, -0.315, 0.70), (0.08, 0.02, 0.04), m_amber, bevel=0.005)
    add_box("pickup_bin", (0.0, -0.28, 0.14), (0.64, 0.08, 0.18), m_dark, bevel=0.015)

scene.render.filepath = out_path
bpy.ops.render.render(write_still=True)
print("PROP_OK", kind)
'''


def _postprocess_outline(png_bytes: bytes, w: int, h: int) -> bytes:
    import numpy as np
    from PIL import Image

    im = Image.open(io.BytesIO(png_bytes)).convert("RGBA")
    small = im.resize((w, h), Image.Resampling.NEAREST)
    arr = np.array(small, dtype=np.uint8)
    alpha = arr[:, :, 3] > 80
    padded = np.pad(alpha, 1, mode="constant", constant_values=False)
    dilated = padded[:-2, 1:-1] | padded[2:, 1:-1] | padded[1:-1, :-2] | padded[1:-1, 2:]
    outline = dilated & (~alpha)
    out = arr.copy()
    out[~alpha] = (0, 0, 0, 0)
    out[alpha, 3] = 255
    out[outline] = (17, 19, 24, 255)
    buf = io.BytesIO()
    Image.fromarray(out, "RGBA").save(buf, format="PNG")
    return buf.getvalue()


def _make_16bit_floor_tiles() -> Dict[str, bytes]:
    import numpy as np
    from PIL import Image

    rng = np.random.default_rng(1600)
    tiles: Dict[str, bytes] = {}

    # 1. Warm weathered wooden floorboards (64x64 seamless)
    wood = np.zeros((64, 64, 3), dtype=np.uint8)
    plank_pal = [
        (78, 56, 42),
        (90, 66, 49),
        (68, 49, 37),
        (84, 61, 45),
    ]
    seam_col = (34, 24, 18)
    hi_col = (106, 79, 59)
    nail_col = (44, 36, 32)
    plank_h = 16
    for row in range(4):
        y0 = row * plank_h
        base = plank_pal[row % len(plank_pal)]
        wood[y0 : y0 + plank_h, :] = base
        wood[y0, :] = seam_col
        wood[y0 + 1, :] = hi_col
        # Subtle wood grain streaks
        for gy in range(y0 + 3, y0 + plank_h - 1, 3):
            delta = -5 if (gy + row) % 2 == 0 else 4
            wood[gy, :] = np.clip(np.array(base) + delta, 0, 255)
        # Staggered vertical plank joint + nail dots
        jx = (row * 22 + 12) % 64
        wood[y0 : y0 + plank_h, jx] = seam_col
        wood[y0 : y0 + plank_h, (jx + 1) % 64] = hi_col
        for ny in (y0 + 4, y0 + plank_h - 4):
            wood[ny, (jx - 3) % 64] = nail_col
            wood[ny, (jx + 3) % 64] = nail_col
    buf = io.BytesIO()
    Image.fromarray(wood, "RGB").save(buf, format="PNG")
    tiles["assets/textures/env/floor_wood_pixel.png"] = buf.getvalue()

    # 2. Clinical slate-mint ceramic tiles (64x64 seamless)
    clinic = np.zeros((64, 64, 3), dtype=np.uint8)
    t_size = 16
    grout = (38, 48, 56)
    for ty in range(4):
        for tx in range(4):
            y0, x0 = ty * t_size, tx * t_size
            checker = (tx + ty) % 2 == 0
            base = np.array((76, 94, 98) if checker else (64, 80, 86), dtype=np.int16)
            jitter = int(rng.integers(-3, 4))
            col = np.clip(base + jitter, 0, 255).astype(np.uint8)
            clinic[y0 : y0 + t_size, x0 : x0 + t_size] = col
            clinic[y0, x0 : x0 + t_size] = grout
            clinic[y0 : y0 + t_size, x0] = grout
            clinic[y0 + 1, x0 + 1 : x0 + t_size] = np.clip(col.astype(np.int16) + 10, 0, 255).astype(np.uint8)
    # Subtle scuff pixels
    for _ in range(28):
        sx, sy = int(rng.integers(2, 62)), int(rng.integers(2, 62))
        if sx % 16 != 0 and sy % 16 != 0:
            clinic[sy, sx] = np.clip(clinic[sy, sx].astype(np.int16) - 14, 0, 255).astype(np.uint8)
    buf = io.BytesIO()
    Image.fromarray(clinic, "RGB").save(buf, format="PNG")
    tiles["assets/textures/env/floor_clinic_tile.png"] = buf.getvalue()

    # 3. Industrial cracked concrete slabs (64x64 seamless)
    conc = np.full((64, 64, 3), (62, 68, 76), dtype=np.int16)
    noise = rng.integers(-5, 6, size=(64, 64, 1))
    conc = np.clip(conc + noise, 0, 255).astype(np.uint8)
    # Slab expansion joints at 0 and 32
    for pos in (0, 32):
        conc[pos, :] = (36, 40, 46)
        conc[(pos + 1) % 64, :] = (76, 84, 94)
        conc[:, pos] = (36, 40, 46)
        conc[:, (pos + 1) % 64] = (76, 84, 94)
    # Crisp hairline crack
    cx, cy = 12, 10
    for _ in range(16):
        conc[cy % 64, cx % 64] = (34, 38, 44)
        cx += int(rng.choice([0, 1, 1]))
        cy += int(rng.choice([0, 1]))
    buf = io.BytesIO()
    Image.fromarray(conc, "RGB").save(buf, format="PNG")
    tiles["assets/textures/env/floor_industrial_concrete.png"] = buf.getvalue()

    return tiles


@app.function(image=blender_image, cpu=4.0, timeout=240)
def generate_blender_world_assets() -> Dict[str, bytes]:
    outputs: Dict[str, bytes] = {}
    outputs.update(_make_16bit_floor_tiles())

    prop_specs = [
        {"rel": "assets/textures/abandoned_car.png", "kind": "abandoned_car", "w": 96, "h": 54, "ortho": 2.72, "pitch": 46.0, "target_z": 0.36},
        {"rel": "assets/textures/supply_vending.png", "kind": "supply_vending", "w": 48, "h": 56, "ortho": 1.65, "pitch": 36.0, "target_z": 0.56},
    ]

    with tempfile.TemporaryDirectory() as tmp:
        tmp_dir = Path(tmp)
        script_path = tmp_dir / "render_prop.py"
        script_path.write_text(BLENDER_V16_PROPS_SCRIPT, encoding="utf-8")
        for spec in prop_specs:
            raw_out = tmp_dir / f"{spec['kind']}.png"
            cfg = json.dumps({"out_path": str(raw_out), "spec": spec})
            proc = subprocess.run(
                ["blender", "-b", "--python-exit-code", "1", "--python", str(script_path), "--", cfg],
                capture_output=True,
                text=True,
            )
            if proc.returncode != 0:
                raise RuntimeError(f"Blender failed for {spec['kind']}:\n{proc.stderr[-1200:]}")
            outputs[spec["rel"]] = _postprocess_outline(raw_out.read_bytes(), int(spec["w"]), int(spec["h"]))
            print(f"[blender] {spec['rel']} ({len(outputs[spec['rel']])} B)")

    return outputs


@app.local_entrypoint()
def main(only: str = "all") -> None:
    from PIL import Image, ImageDraw, ImageFont

    jobs = {}
    if only in ("all", "flux"):
        jobs["flux"] = generate_flux_art.spawn()
    if only in ("all", "props"):
        jobs["props"] = generate_blender_world_assets.spawn()

    if not jobs:
        raise ValueError(f"Unknown --only value '{only}'. Use all, flux, or props.")

    total_bytes = 0
    total_files = 0
    for name, call in jobs.items():
        res: Dict[str, bytes] = call.get()
        for rel_path, data in res.items():
            dest = Path(rel_path)
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_bytes(data)
            total_bytes += len(data)
            total_files += 1
        print(f"Installed [{name}]: {len(res)} files")

    # Build a local contact sheet of all 8 codec portraits for quick visual inspection
    portrait_dir = Path("assets/textures/portraits")
    if portrait_dir.is_dir():
        order = ["swat", "scout", "pyro", "medic", "vance", "ash", "kuro", "vanguard"]
        existing = [(k, portrait_dir / f"portrait_{k}.webp") for k in order if (portrait_dir / f"portrait_{k}.webp").is_file()]
        if existing:
            cell = 160
            cols = 4
            rows = (len(existing) + cols - 1) // cols
            sheet = Image.new("RGB", (cols * cell, rows * (cell + 22)), (14, 18, 26))
            draw = ImageDraw.Draw(sheet)
            font = ImageFont.load_default()
            for i, (k, p) in enumerate(existing):
                cx, cy = (i % cols) * cell, (i // cols) * (cell + 22)
                im = Image.open(p).convert("RGB").resize((cell, cell), Image.Resampling.NEAREST)
                sheet.paste(im, (cx, cy + 20))
                draw.text((cx + 8, cy + 4), k.upper(), font=font, fill=(240, 210, 120))
            out_preview = Path("tools/ai_dev/out/v16_portraits_sheet.png")
            out_preview.parent.mkdir(parents=True, exist_ok=True)
            sheet.save(out_preview, format="PNG")
            print("Saved contact sheet:", out_preview)

    print(f"DONE: {total_files} files written ({total_bytes / 1024:.1f} KB total)")
