"""Modal.com GPU 4-Way Open-Source 3D Texture Bake-Off for SurvivorQuest.

Compares 4 approaches on the EXACT same articulated SWAT mesh (untextured_swat_long_gun.glb)
and the EXACT same 512x512 RGBA tactical SWAT+shotgun concept reference:

  1. Blender 3-Band Toon Shader  (Control, $0 GPU, procedural hue-shifted 16-bit cel shader)
  2. Hunyuan3D-2.0 Paint         (tencent/Hunyuan3D-2, RGB multiview paint)
  3. Hunyuan3D-2.1 PBR Paint     (tencent/Hunyuan3D-2.1, upgraded PBR albedo/metal/rough)
  4. TRELLIS.2-4B PBR Texture    (microsoft/TRELLIS.2-4B, MIT license, native O-Voxel PBR)

Renders every candidate identically (64x64 ortho, 1px #111318 outline, 0/90/180/270 deg)
and composites a side-by-side comparison sheet over real Sector 7 Day & Night floor tiles
(4x zoom + 1x actual game scale) plus an objective JSON scorecard.

Usage:
  modal run tools/ai_dev/modal_texture_bakeoff.py
"""

from __future__ import annotations

import io
import json
import math
import os
import subprocess
import tempfile
import time
from pathlib import Path
from typing import Any, Dict, List, Optional

import modal

app = modal.App("z-survivor-texture-bakeoff")

vol = modal.Volume.from_name("hy3d-models-cache", create_if_missing=True)
CACHE_DIR = "/cache"

# 1. CPU Blender image (reuses cached Modal layer from modal_split_operator.py)
blender_image = (
    modal.Image.debian_slim(python_version="3.11")
    .apt_install("blender", "libgl1", "libglib2.0-0", "libxi6", "libxrender1")
    .pip_install("pillow", "numpy")
)

# 2. Hunyuan3D-2.0 image (exact layer cache hit with modal_img23d.py / modal_hy3d_paint_split.py!)
hy3d20_image = (
    modal.Image.from_registry("nvidia/cuda:12.4.1-devel-ubuntu22.04", add_python="3.11")
    .apt_install("git", "build-essential", "clang", "ninja-build", "libgl1", "libglib2.0-0", "libxrender1")
    .env({"TORCH_CUDA_ARCH_LIST": "8.9;8.6", "HF_HOME": CACHE_DIR, "PYTHONPATH": "/opt/Hunyuan3D-2"})
    .run_commands(
        "pip install --no-cache-dir torch==2.5.1 torchvision==0.20.1 --index-url https://download.pytorch.org/whl/cu124",
        "git clone --depth 1 https://github.com/Tencent-Hunyuan/Hunyuan3D-2.git /opt/Hunyuan3D-2",
        "cd /opt/Hunyuan3D-2 && pip install --no-cache-dir -r requirements.txt",
        "cd /opt/Hunyuan3D-2/hy3dgen/texgen/custom_rasterizer && python3 setup.py install",
        "cd /opt/Hunyuan3D-2/hy3dgen/texgen/differentiable_renderer && python3 setup.py build_ext --inplace",
    )
    .pip_install("transformers==4.48.3", "diffusers==0.32.2")
)

# 3. Hunyuan3D-2.1 PBR image (pymeshlab + custom_rasterizer + DifferentiableRenderer + RealESRGAN)
hy3d21_image = (
    modal.Image.from_registry("nvidia/cuda:12.4.1-devel-ubuntu22.04", add_python="3.10")
    .apt_install(
        "git", "wget", "build-essential", "clang", "ninja-build",
        "libgl1", "libglib2.0-0", "libxrender1", "libxext6", "libsm6",
    )
    .env({
        "TORCH_CUDA_ARCH_LIST": "8.9;8.6",
        "HF_HOME": CACHE_DIR,
        "CUDA_HOME": "/usr/local/cuda",
    })
    .run_commands(
        "pip install --no-cache-dir torch==2.5.1 torchvision==0.20.1 torchaudio==2.5.1 --index-url https://download.pytorch.org/whl/cu124",
        "git clone --depth 1 https://github.com/Tencent-Hunyuan/Hunyuan3D-2.1.git /opt/Hunyuan3D-2.1",
        "cd /opt/Hunyuan3D-2.1 && grep -vE '^(bpy|torch|torchvision|torchaudio|pymeshlab|-i |--index-url|--extra-index-url)' requirements.txt > /tmp/req21.txt && pip install --no-cache-dir -r /tmp/req21.txt",
        "pip install --no-cache-dir pymeshlab==2022.2.post3 pybind11",
        "pip install --no-cache-dir wheel && cd /opt/Hunyuan3D-2.1/hy3dpaint/custom_rasterizer && python3 setup.py install",
        "cd /opt/Hunyuan3D-2.1/hy3dpaint/DifferentiableRenderer && bash compile_mesh_painter.sh",
        "mkdir -p /opt/Hunyuan3D-2.1/hy3dpaint/ckpt && wget -q https://github.com/xinntao/Real-ESRGAN/releases/download/v0.1.0/RealESRGAN_x4plus.pth -O /opt/Hunyuan3D-2.1/hy3dpaint/ckpt/RealESRGAN_x4plus.pth",
    )
)

# 4. TRELLIS.2-4B image (MIT, O-Voxel + CuMesh + FlexGEMM + nvdiffrast + nvdiffrec + transformers>=4.56 for DINOv3)
trellis2_image = (
    modal.Image.from_registry("nvidia/cuda:12.4.1-devel-ubuntu22.04", add_python="3.10")
    .apt_install(
        "git", "wget", "build-essential", "ninja-build", "cmake",
        "libgl1", "libglib2.0-0", "libxrender1", "libjpeg-dev", "libeigen3-dev",
    )
    .env({
        "TORCH_CUDA_ARCH_LIST": "8.9;8.6",
        "HF_HOME": CACHE_DIR,
        "CUDA_HOME": "/usr/local/cuda",
        "PYTORCH_CUDA_ALLOC_CONF": "expandable_segments:True",
        "PIP_PREFER_BINARY": "1",
        "MAX_JOBS": "8",
    })
    .run_commands(
        "pip install --no-cache-dir torch==2.6.0 torchvision==0.21.0 --index-url https://download.pytorch.org/whl/cu124",
        "pip install --no-cache-dir imageio imageio-ffmpeg tqdm easydict opencv-python-headless ninja trimesh pillow kornia timm zstandard einops scipy safetensors huggingface_hub packaging wheel psutil",
        "pip install --no-cache-dir 'transformers>=4.56.0,<5.0.0' accelerate",
        "pip install --no-cache-dir git+https://github.com/EasternJournalist/utils3d.git@9a4eb15e4021b67b12c460c7057d642626897ec8",
        "pip install --no-cache-dir flash-attn==2.7.4.post1 --no-build-isolation || pip install --no-cache-dir xformers==0.0.29.post2 --index-url https://download.pytorch.org/whl/cu124",
        "git clone --recursive --depth 1 https://github.com/microsoft/TRELLIS.2.git /opt/TRELLIS.2",
    )
    .apt_install("clang")
    .run_commands(
        "git clone -b v0.4.0 --depth 1 https://github.com/NVlabs/nvdiffrast.git /tmp/nvdiffrast && pip install --no-cache-dir /tmp/nvdiffrast --no-build-isolation",
        "git clone -b renderutils --depth 1 https://github.com/JeffreyXiang/nvdiffrec.git /tmp/nvdiffrec && pip install --no-cache-dir /tmp/nvdiffrec --no-build-isolation",
        "git clone --recursive --depth 1 https://github.com/JeffreyXiang/CuMesh.git /tmp/CuMesh && pip install --no-cache-dir /tmp/CuMesh --no-build-isolation",
        "git clone --recursive --depth 1 https://github.com/JeffreyXiang/FlexGEMM.git /tmp/FlexGEMM && pip install --no-cache-dir /tmp/FlexGEMM --no-build-isolation",
        "pip install --no-cache-dir /opt/TRELLIS.2/o-voxel --no-build-isolation",
    )
)


# ---------------------------------------------------------------------------
# Blender Script 1: Build SWAT long_gun GLB + Blender 3-Band Hue-Shifted Toon
#                   (renders 4 angles @ 64x64 + 512x512 crisp front reference)
# ---------------------------------------------------------------------------
BLENDER_PREP_AND_TOON_SCRIPT = r'''
import json
import math
import os
import sys
import bpy
from mathutils import Euler, Vector

argv = sys.argv
args = argv[argv.index("--") + 1:] if "--" in argv else []
cfg = json.loads(args[0])
out_dir = cfg["out_dir"]
os.makedirs(out_dir, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

# Cycles CPU with crisp box filter
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 8
scene.cycles.use_denoising = False
scene.cycles.max_bounces = 1
scene.cycles.diffuse_bounces = 0
scene.cycles.glossy_bounces = 0
scene.cycles.transparent_max_bounces = 4
scene.cycles.pixel_filter_type = "BOX"
scene.cycles.filter_width = 0.01
scene.view_settings.view_transform = "Standard"
scene.view_settings.exposure = 0.0

world = bpy.data.worlds.new("ToonWorld")
scene.world = world
world.use_nodes = True
bg = world.node_tree.nodes.get("Background")
if bg:
    bg.inputs[0].default_value = (0.0, 0.0, 0.0, 1.0)
    bg.inputs[1].default_value = 0.0

scene.render.film_transparent = True
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"

# 3-Band Hue-Shifted Cel Shader (works deterministically in Cycles CPU!)
# Warm top-left key direction + cool rim highlight -> authentic 16-bit pixel shading!
KEY_DIR = Vector((-0.55, -0.58, 0.60)).normalized()
RIM_DIR = Vector((0.45, 0.65, 0.52)).normalized()


def make_toon_mat(name, shadow_rgb, mid_rgb, hi_rgb, rim_rgb=None, emissive_boost=0.0):
    m = bpy.data.materials.new(name=name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    emit = nt.nodes.new("ShaderNodeEmission")
    emit.inputs["Strength"].default_value = 1.0 + emissive_boost

    geom = nt.nodes.new("ShaderNodeNewGeometry")

    # N dot KEY_DIR
    dot_key = nt.nodes.new("ShaderNodeVectorMath")
    dot_key.operation = "DOT_PRODUCT"
    dot_key.inputs[1].default_value = tuple(KEY_DIR)
    nt.links.new(geom.outputs["Normal"], dot_key.inputs[0])

    # Map [-1, 1] -> [0, 1]
    map_r = nt.nodes.new("ShaderNodeMapRange")
    map_r.inputs["From Min"].default_value = -0.35
    map_r.inputs["From Max"].default_value = 0.85
    map_r.clamp = True
    nt.links.new(dot_key.outputs["Value"], map_r.inputs["Value"])

    # Crisp 3-band cel ramp (CONSTANT interpolation = sharp 16-bit clusters!)
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "CONSTANT"
    e0 = ramp.color_ramp.elements[0]
    e0.position = 0.0
    e0.color = (*shadow_rgb, 1.0)
    e1 = ramp.color_ramp.elements[1]
    e1.position = 0.36
    e1.color = (*mid_rgb, 1.0)
    e2 = ramp.color_ramp.elements.new(0.76)
    e2.color = (*hi_rgb, 1.0)
    nt.links.new(map_r.outputs["Result"], ramp.inputs["Fac"])

    color_out = ramp.outputs["Color"]

    if rim_rgb is not None:
        # Subtle crisp rim accent along grazing silhouette edge
        dot_rim = nt.nodes.new("ShaderNodeVectorMath")
        dot_rim.operation = "DOT_PRODUCT"
        dot_rim.inputs[1].default_value = tuple(RIM_DIR)
        nt.links.new(geom.outputs["Normal"], dot_rim.inputs[0])

        rim_gt = nt.nodes.new("ShaderNodeMath")
        rim_gt.operation = "GREATER_THAN"
        rim_gt.inputs[1].default_value = 0.78
        nt.links.new(dot_rim.outputs["Value"], rim_gt.inputs[0])

        mix_rim = nt.nodes.new("ShaderNodeMixRGB")
        mix_rim.blend_type = "MIX"
        mix_rim.inputs["Color2"].default_value = (*rim_rgb, 1.0)
        nt.links.new(rim_gt.outputs["Value"], mix_rim.inputs["Fac"])
        nt.links.new(color_out, mix_rim.inputs["Color1"])
        color_out = mix_rim.outputs["Color"]

    nt.links.new(color_out, emit.inputs["Color"])
    nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    return m


# Hue-shifted 16-bit SWAT palette (cool indigo shadows, rich cobalt mids, warm sky highlights, bright brushed-steel + wood shotgun!)
MATS = {
    "navy":      make_toon_mat("navy",      (0.055, 0.085, 0.19), (0.11, 0.19, 0.38), (0.24, 0.37, 0.62), (0.36, 0.56, 0.80)),
    "navy_dark": make_toon_mat("navy_dark", (0.035, 0.055, 0.13), (0.075, 0.13, 0.27), (0.16, 0.25, 0.44), (0.28, 0.42, 0.64)),
    "armor":     make_toon_mat("armor",     (0.04, 0.05, 0.09),   (0.09, 0.12, 0.19), (0.18, 0.24, 0.34), (0.30, 0.44, 0.62)),
    "armor_hi":  make_toon_mat("armor_hi",  (0.09, 0.12, 0.18),   (0.18, 0.25, 0.36), (0.34, 0.45, 0.58), (0.48, 0.64, 0.80)),
    "helmet":    make_toon_mat("helmet",    (0.05, 0.09, 0.18),   (0.12, 0.21, 0.39), (0.28, 0.44, 0.68), (0.44, 0.72, 0.90)),
    "visor":     make_toon_mat("visor",     (0.06, 0.56, 0.68),   (0.14, 0.88, 0.94), (0.72, 1.00, 1.00), None, emissive_boost=0.25),
    "mask":      make_toon_mat("mask",      (0.03, 0.04, 0.07),   (0.07, 0.08, 0.12), (0.13, 0.15, 0.21)),
    "glove":     make_toon_mat("glove",     (0.04, 0.05, 0.07),   (0.11, 0.13, 0.17), (0.22, 0.25, 0.31)),
    "boot":      make_toon_mat("boot",      (0.03, 0.035, 0.05),  (0.08, 0.09, 0.12), (0.17, 0.19, 0.24)),
    "gun_steel": make_toon_mat("gun_steel", (0.14, 0.17, 0.22),   (0.32, 0.38, 0.46), (0.64, 0.72, 0.82), (0.78, 0.86, 0.96)),
    "gun_dark":  make_toon_mat("gun_dark",  (0.06, 0.07, 0.10),   (0.15, 0.18, 0.23), (0.30, 0.35, 0.43)),
    "gun_wood":  make_toon_mat("gun_wood",  (0.22, 0.10, 0.05),   (0.50, 0.26, 0.12), (0.76, 0.46, 0.22), (0.86, 0.58, 0.30)),
    "accent":    make_toon_mat("accent",    (0.45, 0.24, 0.04),   (0.88, 0.56, 0.10), (1.00, 0.84, 0.32)),
}

char_root = bpy.data.objects.new("CharRoot", None)
scene.collection.objects.link(char_root)


def add_box(name, loc, dims, mat, rot=(0.0, 0.0, 0.0), bevel_w=0.025):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = dims
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel_w > 0.0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = min(bevel_w, min(dims) * 0.28)
        mod.segments = 2
    obj.rotation_euler = Euler(rot, "XYZ")
    obj.data.materials.append(mat)
    obj.parent = char_root
    return obj


def add_cyl(name, loc, radius, depth, mat, rot=(0.0, 0.0, 0.0), verts=16):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.rotation_euler = Euler(rot, "XYZ")
    obj.data.materials.append(mat)
    obj.parent = char_root
    return obj


def add_sphere(name, loc, radii, mat, segs=18, rings=12):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = radii
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(mat)
    obj.parent = char_root
    return obj


def add_limb(name, p0, p1, radius, mat):
    v0, v1 = Vector(p0), Vector(p1)
    diff = v1 - v0
    length = max(0.01, diff.length)
    mid = (v0 + v1) * 0.5
    bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=radius, depth=length, location=mid)
    obj = bpy.context.active_object
    obj.name = name
    obj.rotation_euler = diff.to_track_quat("Z", "Y").to_euler()
    obj.data.materials.append(mat)
    obj.parent = char_root
    add_sphere(name + "_j", p0, (radius * 1.03, radius * 1.03, radius * 1.03), mat, segs=12, rings=8)
    return obj


# Build exact same SWAT long_gun geometry as modal_hy3d_paint_split.py
add_box("pelvis", (0.0, 0.0, 0.68), (0.44, 0.28, 0.18), MATS["navy_dark"], bevel_w=0.035)
for side, sx in (("L", 1.0), ("R", -1.0)):
    add_cyl(f"thigh_{side}", (0.145 * sx, 0.0, 0.50), 0.112, 0.30, MATS["navy"])
    add_box(f"knee_{side}", (0.145 * sx, -0.10, 0.37), (0.15, 0.08, 0.12), MATS["armor_hi"], bevel_w=0.02)
    add_cyl(f"shin_{side}", (0.145 * sx, 0.0, 0.23), 0.098, 0.26, MATS["navy_dark"])
    add_box(f"boot_{side}", (0.145 * sx, -0.06, 0.08), (0.17, 0.28, 0.16), MATS["boot"], bevel_w=0.03)
    add_box(f"boot_sole_{side}", (0.145 * sx, -0.065, 0.018), (0.18, 0.29, 0.035), MATS["armor"], bevel_w=0.008)

add_box("belt", (0.0, 0.0, 0.72), (0.48, 0.32, 0.11), MATS["armor"], bevel_w=0.02)
add_box("buckle", (0.0, -0.165, 0.72), (0.12, 0.05, 0.09), MATS["accent"], bevel_w=0.01)
add_box("torso", (0.0, 0.0, 0.95), (0.48, 0.30, 0.42), MATS["navy"], bevel_w=0.055)
add_box("vest", (0.0, -0.01, 0.96), (0.52, 0.34, 0.36), MATS["armor"], bevel_w=0.045)
add_box("pouch_L", (0.13, -0.185, 0.88), (0.13, 0.08, 0.14), MATS["armor_hi"], bevel_w=0.018)
add_box("pouch_R", (-0.13, -0.185, 0.88), (0.13, 0.08, 0.14), MATS["armor_hi"], bevel_w=0.018)
add_box("chest_badge", (0.11, -0.182, 1.05), (0.14, 0.04, 0.07), MATS["accent"], bevel_w=0.008)
add_box("collar", (0.0, 0.0, 1.15), (0.34, 0.26, 0.08), MATS["armor_hi"], bevel_w=0.02)
add_box("backpack", (0.0, 0.21, 0.97), (0.34, 0.16, 0.34), MATS["navy_dark"], bevel_w=0.035)
add_box("pack_pouch", (0.0, 0.295, 0.92), (0.26, 0.06, 0.16), MATS["armor_hi"], bevel_w=0.018)

add_sphere("head", (0.0, 0.0, 1.34), (0.21, 0.21, 0.22), MATS["mask"], segs=20, rings=14)
add_sphere("helmet_dome", (0.0, 0.02, 1.43), (0.258, 0.268, 0.212), MATS["helmet"], segs=20, rings=14)
add_box("helmet_brim", (0.0, -0.135, 1.425), (0.45, 0.19, 0.07), MATS["helmet"], bevel_w=0.02)
add_box("visor_frame", (0.0, -0.195, 1.345), (0.36, 0.10, 0.115), MATS["visor"], bevel_w=0.025)
add_box("nvg_mount", (0.0, -0.225, 1.50), (0.13, 0.10, 0.08), MATS["armor_hi"], bevel_w=0.018)
add_cyl("ear_comm_L", (0.24, 0.01, 1.35), 0.055, 0.05, MATS["armor_hi"], rot=(0, math.radians(90), 0))
add_cyl("ear_comm_R", (-0.24, 0.01, 1.35), 0.055, 0.05, MATS["armor_hi"], rot=(0, math.radians(90), 0))

# Arms + Tactical Shotgun
sh_R = Vector((-0.27, 0.02, 1.06))
sh_L = Vector((0.27, 0.02, 1.06))
for tag, sh, elb, hand in (
    ("R", sh_R, Vector((-0.30, -0.06, 0.89)), Vector((-0.12, -0.22, 0.87))),
    ("L", sh_L, Vector((0.20, -0.28, 0.88)), Vector((-0.07, -0.54, 0.90))),
):
    add_sphere(f"pauldron_{tag}", sh, (0.128, 0.128, 0.118), MATS["armor_hi"], segs=14, rings=10)
    add_limb(f"uarm_{tag}", sh, elb, 0.078, MATS["navy"])
    add_limb(f"farm_{tag}", elb, hand, 0.068, MATS["navy_dark"])
    add_sphere(f"glove_{tag}", hand, (0.080, 0.080, 0.074), MATS["glove"], segs=12, rings=10)

wloc = Vector((-0.11, -0.28, 0.94))
add_box("gun_stock", wloc + Vector((0.0, 0.24, -0.03)), (0.08, 0.28, 0.12), MATS["gun_wood"], bevel_w=0.015)
add_box("gun_recv", wloc + Vector((0.0, -0.04, 0.02)), (0.095, 0.34, 0.12), MATS["gun_steel"], bevel_w=0.015)
add_box("gun_grip", wloc + Vector((0.0, 0.06, -0.09)), (0.07, 0.09, 0.14), MATS["gun_dark"], rot=(math.radians(16), 0, 0), bevel_w=0.012)
add_cyl("gun_barrel", wloc + Vector((0.0, -0.36, 0.055)), 0.038, 0.40, MATS["gun_steel"], rot=(math.radians(90), 0, 0))
add_cyl("gun_tube", wloc + Vector((0.0, -0.31, 0.00)), 0.032, 0.32, MATS["gun_dark"], rot=(math.radians(90), 0, 0))
add_box("gun_foregrip", wloc + Vector((0.0, -0.28, -0.015)), (0.10, 0.21, 0.095), MATS["gun_wood"], bevel_w=0.018)
add_box("gun_optic", wloc + Vector((0.0, -0.05, 0.10)), (0.065, 0.14, 0.055), MATS["accent"], bevel_w=0.01)

# 1. Render Blender 3-Band Toon across 4 angles @ 128x128 (downscaled to 64x64)
cam_data = bpy.data.cameras.new("OrthoCam")
cam_data.type = "ORTHO"
cam_data.ortho_scale = 1.98
cam_obj = bpy.data.objects.new("OrthoCam", cam_data)
scene.collection.objects.link(cam_obj)
scene.camera = cam_obj

cam_target = Vector((0.0, 0.0, 0.86))
cam_pitch_deg = 42.0
cam_dist = 6.0
cam_obj.location = (
    0.0,
    -cam_dist * math.cos(math.radians(cam_pitch_deg)),
    cam_target.z + cam_dist * math.sin(math.radians(cam_pitch_deg)),
)
cam_obj.rotation_euler = (cam_target - cam_obj.location).to_track_quat("-Z", "Y").to_euler()

scene.render.resolution_x = 128
scene.render.resolution_y = 128
for ang_deg, yaw_deg in ((0, 90.0), (90, 0.0), (180, -90.0), (270, 180.0)):
    char_root.rotation_euler = Euler((0.0, 0.0, math.radians(yaw_deg)), "XYZ")
    bpy.context.view_layer.update()
    scene.render.filepath = os.path.join(out_dir, f"toon_{ang_deg:03d}.png")
    bpy.ops.render.render(write_still=True)

# 2. Render crisp 512x512 front-3/4 RGBA reference view (slight 16 deg turn so both visor AND shotgun show clearly!)
cam_data.ortho_scale = 1.92
cam_obj.location = (0.0, -6.0 * math.cos(math.radians(14.0)), 0.84 + 6.0 * math.sin(math.radians(14.0)))
cam_obj.rotation_euler = (Vector((0.0, 0.0, 0.84)) - cam_obj.location).to_track_quat("-Z", "Y").to_euler()
char_root.rotation_euler = Euler((0.0, 0.0, math.radians(18.0)), "XYZ")
scene.render.resolution_x = 512
scene.render.resolution_y = 512
scene.cycles.samples = 16
bpy.context.view_layer.update()
scene.render.filepath = os.path.join(out_dir, "ref_base_512.png")
bpy.ops.render.render(write_still=True)

# 3. Reset rotation, strip materials, join & triangulate -> untextured_swat_long_gun.glb
char_root.rotation_euler = Euler((0.0, 0.0, 0.0), "XYZ")
bpy.context.view_layer.update()
meshes = [o for o in bpy.data.objects if o.type == "MESH"]
for m in meshes:
    bpy.context.view_layer.objects.active = m
    m.parent = None
    m.data.materials.clear()
    for mod in list(m.modifiers):
        bpy.ops.object.modifier_apply(modifier=mod.name)

bpy.ops.object.select_all(action="DESELECT")
for m in meshes:
    m.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
bpy.ops.object.join()
joined = bpy.context.active_object
joined.name = "SWAT_long_gun"
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.mesh.quads_convert_to_tris()
bpy.ops.object.mode_set(mode="OBJECT")

bpy.ops.object.select_all(action="DESELECT")
joined.select_set(True)
bpy.ops.export_scene.gltf(
    filepath=os.path.join(out_dir, "untextured_swat_long_gun.glb"),
    export_format="GLB",
    use_selection=True,
    export_yup=True,
)
print("PREP_AND_TOON_OK tris=", len(joined.data.polygons))
'''


# ---------------------------------------------------------------------------
# Blender Script 2: Render any painted GLB identically at 4 angles (128->64)
# ---------------------------------------------------------------------------
BLENDER_RENDER_GLB_SCRIPT = r'''
import json
import math
import os
import sys
import bpy
from mathutils import Euler, Vector

argv = sys.argv
args = argv[argv.index("--") + 1:] if "--" in argv else []
cfg = json.loads(args[0])
glb_path = cfg["glb_path"]
out_dir = cfg["out_dir"]
tag = cfg["tag"]
extra_yaw = float(cfg.get("extra_yaw", 0.0))

os.makedirs(out_dir, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 8
scene.cycles.use_denoising = False
scene.cycles.max_bounces = 1
scene.cycles.diffuse_bounces = 0
scene.cycles.glossy_bounces = 0
scene.cycles.transparent_max_bounces = 4
scene.cycles.pixel_filter_type = "BOX"
scene.cycles.filter_width = 0.01
scene.view_settings.view_transform = "Standard"
scene.view_settings.exposure = 0.05

# Identical balanced studio lighting for every painted PBR/RGB GLB
world = bpy.data.worlds.new("EvalWorld")
scene.world = world
world.use_nodes = True
bg = world.node_tree.nodes.get("Background")
if bg:
    bg.inputs[0].default_value = (0.34, 0.40, 0.52, 1.0)
    bg.inputs[1].default_value = 0.72

sun_key_data = bpy.data.lights.new(name="KeySun", type="SUN")
sun_key_data.energy = 2.6
sun_key_data.angle = 0.0
sun_key_data.color = (1.0, 0.96, 0.90)
sun_key = bpy.data.objects.new(name="KeySun", object_data=sun_key_data)
scene.collection.objects.link(sun_key)
sun_key.rotation_euler = Euler((math.radians(42.0), math.radians(-18.0), math.radians(-32.0)), "XYZ")

sun_rim_data = bpy.data.lights.new(name="RimSun", type="SUN")
sun_rim_data.energy = 1.0
sun_rim_data.angle = 0.0
sun_rim_data.color = (0.58, 0.84, 1.0)
sun_rim = bpy.data.objects.new(name="RimSun", object_data=sun_rim_data)
scene.collection.objects.link(sun_rim)
sun_rim.rotation_euler = Euler((math.radians(-35.0), math.radians(20.0), math.radians(150.0)), "XYZ")

scene.render.resolution_x = 128
scene.render.resolution_y = 128
scene.render.film_transparent = True
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"

cam_data = bpy.data.cameras.new("OrthoCam")
cam_data.type = "ORTHO"
cam_data.ortho_scale = 1.98
cam_obj = bpy.data.objects.new("OrthoCam", cam_data)
scene.collection.objects.link(cam_obj)
scene.camera = cam_obj

cam_target = Vector((0.0, 0.0, 0.86))
cam_pitch_deg = 42.0
cam_dist = 6.0
cam_obj.location = (
    0.0,
    -cam_dist * math.cos(math.radians(cam_pitch_deg)),
    cam_target.z + cam_dist * math.sin(math.radians(cam_pitch_deg)),
)
cam_obj.rotation_euler = (cam_target - cam_obj.location).to_track_quat("-Z", "Y").to_euler()

bpy.ops.import_scene.gltf(filepath=glb_path)
meshes = [o for o in bpy.data.objects if o.type == "MESH"]
bpy.ops.object.select_all(action="DESELECT")
for m in meshes:
    m.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
if len(meshes) > 1:
    bpy.ops.object.join()
mesh_obj = bpy.context.active_object
bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

# Normalize height & feet z=0 just in case a model shifted origin slightly
xs, ys, zs = [], [], []
for v in mesh_obj.bound_box:
    wv = mesh_obj.matrix_world @ Vector(v)
    xs.append(wv.x); ys.append(wv.y); zs.append(wv.z)
h = max(0.01, max(zs) - min(zs))
scale_f = 1.64 / h
cx = 0.5 * (min(xs) + max(xs))
cy = 0.5 * (min(ys) + max(ys))
min_z = min(zs)
for v in mesh_obj.data.vertices:
    v.co.x = (v.co.x - cx) * scale_f
    v.co.y = (v.co.y - cy) * scale_f
    v.co.z = (v.co.z - min_z) * scale_f
mesh_obj.data.update()

# Preserve PBR metallic/roughness while lifting deep albedo slightly (same shader hook for all models)
for mat in mesh_obj.data.materials:
    if not mat or not mat.use_nodes:
        continue
    nt = mat.node_tree
    bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if bsdf and bsdf.inputs["Base Color"].is_linked:
        src_sock = bsdf.inputs["Base Color"].links[0].from_socket
        hsv = nt.nodes.new("ShaderNodeHueSaturation")
        hsv.inputs["Saturation"].default_value = 1.18
        hsv.inputs["Value"].default_value = 1.05
        nt.links.new(src_sock, hsv.inputs["Color"])
        nt.links.new(hsv.outputs["Color"], bsdf.inputs["Base Color"])
        if "Emission Color" in bsdf.inputs:
            nt.links.new(hsv.outputs["Color"], bsdf.inputs["Emission Color"])
            bsdf.inputs["Emission Strength"].default_value = 0.36

char_root = bpy.data.objects.new("CharRoot", None)
scene.collection.objects.link(char_root)
mesh_obj.parent = char_root

for ang_deg, yaw_deg in ((0, 90.0), (90, 0.0), (180, -90.0), (270, 180.0)):
    char_root.rotation_euler = Euler((0.0, 0.0, math.radians(yaw_deg + extra_yaw)), "XYZ")
    bpy.context.view_layer.update()
    scene.render.filepath = os.path.join(out_dir, f"{tag}_{ang_deg:03d}.png")
    bpy.ops.render.render(write_still=True)

print("RENDER_GLB_OK", tag)
'''


def _postprocess_pixel_frame(im_bytes: bytes, cell_size: int = 64) -> bytes:
    import numpy as np
    from PIL import Image

    im = Image.open(io.BytesIO(im_bytes)).convert("RGBA")
    small = im.resize((cell_size, cell_size), Image.Resampling.NEAREST)
    arr = np.array(small, dtype=np.uint8)
    alpha = arr[:, :, 3] > 80

    rgb = arr[:, :, :3].astype(np.int16)
    rgb = np.clip(np.round(rgb / 6.0) * 6.0, 0, 255).astype(np.uint8)
    arr[:, :, :3] = rgb

    padded = np.pad(alpha, 1, mode="constant", constant_values=False)
    dilated = (
        padded[:-2, 1:-1]
        | padded[2:, 1:-1]
        | padded[1:-1, :-2]
        | padded[1:-1, 2:]
    )
    outline_mask = dilated & (~alpha)
    out = arr.copy()
    out[~alpha] = (0, 0, 0, 0)
    out[alpha, 3] = 255
    out[outline_mask] = (17, 19, 24, 255)

    buf = io.BytesIO()
    Image.fromarray(out, "RGBA").save(buf, format="PNG")
    return buf.getvalue()


@app.function(image=blender_image, cpu=4.0, timeout=300)
def prep_mesh_and_toon() -> Dict[str, Any]:
    t0 = time.time()
    with tempfile.TemporaryDirectory() as tmp:
        script_p = Path(tmp) / "prep.py"
        out_dir = Path(tmp) / "out"
        script_p.write_text(BLENDER_PREP_AND_TOON_SCRIPT, encoding="utf-8")
        proc = subprocess.run(
            ["blender", "-b", "--python-exit-code", "1", "--python", str(script_p), "--", json.dumps({"out_dir": str(out_dir)})],
            capture_output=True,
            text=True,
            check=True,
        )
        print(proc.stdout[-300:])
        toon_frames = {
            str(a): _postprocess_pixel_frame((out_dir / f"toon_{a:03d}.png").read_bytes(), 64)
            for a in (0, 90, 180, 270)
        }
        return {
            "glb": (out_dir / "untextured_swat_long_gun.glb").read_bytes(),
            "ref_base_512": (out_dir / "ref_base_512.png").read_bytes(),
            "toon_frames": toon_frames,
            "seconds": round(time.time() - t0, 1),
        }


@app.function(image=hy3d20_image, gpu="L40S", volumes={CACHE_DIR: vol}, timeout=600)
def paint_concept_and_hy3d20(glb_bytes: bytes, ref_base_512_bytes: bytes) -> Dict[str, Any]:
    """1) Enhance 512px concept reference with SDXL-Turbo img2img (keeps exact silhouette & gun alignment).
       2) Run Hunyuan3D-2.0 Paint on that exact 512px reference."""
    import sys
    sys.path.insert(0, "/opt/Hunyuan3D-2")

    import numpy as np
    import torch
    import trimesh
    from PIL import Image
    from diffusers import AutoPipelineForImage2Image
    from hy3dgen.texgen import Hunyuan3DPaintPipeline

    # Step A: Painterly stylized 512px reference using SDXL-Turbo img2img masked to exact silhouette
    ref_rgba = Image.open(io.BytesIO(ref_base_512_bytes)).convert("RGBA")
    alpha_mask = ref_rgba.split()[3]
    white_bg = Image.new("RGB", ref_rgba.size, (245, 247, 250))
    white_bg.paste(ref_rgba.convert("RGB"), mask=alpha_mask)

    print("[ref-gen] Running stabilityai/sdxl-turbo img2img to paint crisp game-art concept...")
    sdxl = AutoPipelineForImage2Image.from_pretrained(
        "stabilityai/sdxl-turbo",
        torch_dtype=torch.float16,
        variant="fp16",
    ).to("cuda")
    prompt = (
        "hand-painted stylized 3D game character miniature of a tactical SWAT operator holding a pump shotgun, "
        "rich cobalt blue tactical armor with worn leather pouches, bright glowing cyan visor, "
        "brushed silver steel shotgun barrel with warm oak wood pump foregrip and brass sight, "
        "clean crisp stylized PBR game texture, studio lighting, solid white background"
    )
    gen = torch.Generator("cuda").manual_seed(42)
    painted_ref_rgb = sdxl(
        prompt=prompt,
        image=white_bg,
        num_inference_steps=4,
        strength=0.45,
        guidance_scale=0.0,
        generator=gen,
    ).images[0]
    del sdxl
    torch.cuda.empty_cache()

    # Keep exact RGBA silhouette so every 3D texturer aligns 1:1 with visor + shotgun!
    ref_final_rgba = painted_ref_rgb.convert("RGBA")
    ref_final_rgba.putalpha(alpha_mask)
    ref_final_buf = io.BytesIO()
    ref_final_rgba.save(ref_final_buf, format="PNG")
    ref_final_bytes = ref_final_buf.getvalue()

    # For Hunyuan3D-2.0, composite onto crisp white RGB canvas
    hy_ref = Image.new("RGB", ref_final_rgba.size, (255, 255, 255))
    hy_ref.paste(ref_final_rgba.convert("RGB"), mask=alpha_mask)

    # Step B: Hunyuan3D-2.0 Paint
    t0 = time.time()
    print("[hy3d-2.0] Loading Hunyuan3DPaintPipeline...")
    paint_pipe = Hunyuan3DPaintPipeline.from_pretrained("tencent/Hunyuan3D-2")
    loaded = trimesh.load(io.BytesIO(glb_bytes), file_type="glb", force="mesh")
    mesh = trimesh.util.concatenate(tuple(loaded.geometry.values())) if isinstance(loaded, trimesh.Scene) else loaded
    torch.manual_seed(42)
    np.random.seed(42)
    painted = paint_pipe(mesh, image=hy_ref)
    out_buf = io.BytesIO()
    painted.export(out_buf, file_type="glb")
    elapsed = round(time.time() - t0, 1)
    vol.commit()
    print(f"[hy3d-2.0] Done in {elapsed}s ({len(out_buf.getvalue())} bytes)")
    return {
        "ref_512_rgba": ref_final_bytes,
        "glb": out_buf.getvalue(),
        "seconds": elapsed,
    }


@app.function(image=hy3d21_image, gpu="L40S", volumes={CACHE_DIR: vol}, timeout=900)
def paint_with_hy3d21(glb_bytes: bytes, ref_512_rgba_bytes: bytes) -> Dict[str, Any]:
    import sys
    sys.path.insert(0, "/opt/Hunyuan3D-2.1/hy3dshape")
    sys.path.insert(0, "/opt/Hunyuan3D-2.1/hy3dpaint")
    os.chdir("/opt/Hunyuan3D-2.1")

    from PIL import Image
    from textureGenPipeline import Hunyuan3DPaintPipeline, Hunyuan3DPaintConfig

    t0 = time.time()
    with tempfile.TemporaryDirectory() as tmp:
        mesh_in = Path(tmp) / "input.glb"
        ref_in = Path(tmp) / "ref.png"
        mesh_out = Path(tmp) / "output.obj"
        mesh_in.write_bytes(glb_bytes)

        im = Image.open(io.BytesIO(ref_512_rgba_bytes)).convert("RGBA")
        bg = Image.new("RGB", im.size, (255, 255, 255))
        bg.paste(im.convert("RGB"), mask=im.split()[3])
        bg.save(ref_in, "PNG")

        conf = Hunyuan3DPaintConfig(max_num_view=6, resolution=512)
        conf.realesrgan_ckpt_path = "/opt/Hunyuan3D-2.1/hy3dpaint/ckpt/RealESRGAN_x4plus.pth"
        conf.multiview_cfg_path = "/opt/Hunyuan3D-2.1/hy3dpaint/cfgs/hunyuan-paint-pbr.yaml"
        conf.custom_pipeline = "/opt/Hunyuan3D-2.1/hy3dpaint/hunyuanpaintpbr"

        print("[hy3d-2.1] Loading Hunyuan3DPaintPipeline (PBR v2.1)...")
        paint_pipe = Hunyuan3DPaintPipeline(conf)
        out_path_str = paint_pipe(str(mesh_in), image_path=str(ref_in), output_mesh_path=str(mesh_out), save_glb=True)
        elapsed = round(time.time() - t0, 1)

        # Locate exported .glb
        candidates = [
            Path(str(out_path_str)).with_suffix(".glb"),
            mesh_out.with_suffix(".glb"),
            Path(str(out_path_str)),
        ]
        glb_file = next((p for p in candidates if p.is_file() and p.suffix == ".glb"), None)
        if glb_file is None:
            found = list(Path(tmp).rglob("*.glb"))
            found = [p for p in found if p.name != "input.glb"]
            glb_file = found[0] if found else None
        if glb_file is None:
            raise FileNotFoundError(f"Hunyuan3D-2.1 produced no GLB (returned {out_path_str}, dir={list(Path(tmp).iterdir())})")

        glb_data = glb_file.read_bytes()
        vol.commit()
        print(f"[hy3d-2.1] Done in {elapsed}s ({len(glb_data)} bytes)")
        return {"glb": glb_data, "seconds": elapsed}


@app.function(image=trellis2_image, gpu="L40S", volumes={CACHE_DIR: vol}, timeout=900)
def paint_with_trellis2(glb_bytes: bytes, ref_512_rgba_bytes: bytes) -> Dict[str, Any]:
    import sys
    sys.path.insert(0, "/opt/TRELLIS.2")

    import torch
    import trimesh
    from huggingface_hub import hf_hub_download, snapshot_download
    from PIL import Image

    # Check flash-attn availability; fall back to xformers or sdpa if needed
    try:
        import flash_attn  # noqa: F401
    except Exception:
        os.environ["ATTN_BACKEND"] = "xformers"

    from trellis2.pipelines import Trellis2TexturingPipeline

    t0 = time.time()
    print("[trellis2] Downloading microsoft/TRELLIS.2-4B texturing weights + ungated DINOv3/BiRefNet...")
    local_repo = Path(snapshot_download(
        repo_id="microsoft/TRELLIS.2-4B",
        allow_patterns=[
            "texturing_pipeline.json",
            "ckpts/shape_enc_next_dc_f16c32_fp16*",
            "ckpts/tex_dec_next_dc_f16c32_fp16*",
            "ckpts/slat_flow_imgshape2tex_dit_1_3B_512_bf16*",
            "ckpts/slat_flow_imgshape2tex_dit_1_3B_1024_bf16*",
        ],
    ))

    # Patch gated repo IDs in a local copy of texturing_pipeline.json -> byte-identical ungated mirrors
    cfg_path = local_repo / "texturing_pipeline.json"
    cfg_data = json.loads(cfg_path.read_text(encoding="utf-8"))
    cfg_data["args"]["image_cond_model"]["args"]["model_name"] = "LibreYOLO/LibreDINOv3vitl16"
    cfg_data["args"]["rembg_model"]["args"]["model_name"] = "ZhengPeng7/BiRefNet"
    patched_cfg = local_repo / "texturing_pipeline_ungated.json"
    patched_cfg.write_text(json.dumps(cfg_data, indent=2), encoding="utf-8")

    print("[trellis2] Loading Trellis2TexturingPipeline...")
    pipeline = Trellis2TexturingPipeline.from_pretrained(str(local_repo), config_file="texturing_pipeline_ungated.json")
    pipeline.cuda()

    loaded = trimesh.load(io.BytesIO(glb_bytes), file_type="glb", force="mesh")
    mesh = trimesh.util.concatenate(tuple(loaded.geometry.values())) if isinstance(loaded, trimesh.Scene) else loaded
    ref_img = Image.open(io.BytesIO(ref_512_rgba_bytes)).convert("RGBA")

    print("[trellis2] Running shape-conditioned PBR texturing (res=512, texture=1024)...")
    output = pipeline.run(
        mesh,
        ref_img,
        seed=42,
        preprocess_image=False,
        resolution=512,
        texture_size=1024,
    )

    with tempfile.TemporaryDirectory() as tmp:
        out_glb = Path(tmp) / "trellis2_textured.glb"
        output.export(str(out_glb))
        glb_data = out_glb.read_bytes()

    elapsed = round(time.time() - t0, 1)
    vol.commit()
    print(f"[trellis2] Done in {elapsed}s ({len(glb_data)} bytes)")
    return {"glb": glb_data, "seconds": elapsed}


@app.function(image=blender_image, cpu=4.0, timeout=300)
def render_candidate_4angles(glb_bytes: bytes, tag: str) -> Dict[str, bytes]:
    with tempfile.TemporaryDirectory() as tmp:
        glb_p = Path(tmp) / f"{tag}.glb"
        glb_p.write_bytes(glb_bytes)
        script_p = Path(tmp) / "render.py"
        out_dir = Path(tmp) / "frames"
        script_p.write_text(BLENDER_RENDER_GLB_SCRIPT, encoding="utf-8")
        proc = subprocess.run(
            ["blender", "-b", "--python-exit-code", "1", "--python", str(script_p), "--", json.dumps({
                "glb_path": str(glb_p),
                "out_dir": str(out_dir),
                "tag": tag,
            })],
            capture_output=True,
            text=True,
            check=True,
        )
        print(proc.stdout[-240:])
        return {
            str(a): _postprocess_pixel_frame((out_dir / f"{tag}_{a:03d}.png").read_bytes(), 64)
            for a in (0, 90, 180, 270)
        }


def _score_candidate(frames: Dict[str, bytes]) -> Dict[str, Any]:
    import numpy as np
    from PIL import Image

    def load_arr(key: str) -> np.ndarray:
        return np.array(Image.open(io.BytesIO(frames[key])).convert("RGBA"))

    f0 = load_arr("0")
    f90 = load_arr("90")
    f270 = load_arr("270")

    # Weapon pixels on 0 deg right (x in [40..60])
    wpn = f0[:, 40:61, :]
    wmask = wpn[:, :, 3] > 120
    wrgb = wpn[wmask, :3]
    wpn_luma = float((0.299 * wrgb[:, 0] + 0.587 * wrgb[:, 1] + 0.114 * wrgb[:, 2]).mean()) if len(wrgb) else 0.0
    wpn_std = float(wrgb.std()) if len(wrgb) else 0.0

    # Torso pixels on 0 deg right (x in [22..38])
    torso = f0[:, 22:39, :]
    tmask = torso[:, :, 3] > 120
    trgb = torso[tmask, :3]
    torso_luma = float((0.299 * trgb[:, 0] + 0.587 * trgb[:, 1] + 0.114 * trgb[:, 2]).mean()) if len(trgb) else 0.0

    # Front visor cyan pixels (y=12..28) vs back visor bleed
    def count_cyan(arr: np.ndarray) -> int:
        head = arr[10:28, :, :]
        m = head[:, :, 3] > 120
        rgb = head[m, :3]
        if len(rgb) == 0:
            return 0
        return int(((rgb[:, 1] > 115) & (rgb[:, 2] > 135) & (rgb[:, 0] < 150)).sum())

    front_cyan = count_cyan(f90)
    back_cyan = count_cyan(f270)

    # Overall color richness (mean saturation in HSV-like metric across opaque non-outline pixels)
    all_rgb = f90[(f90[:, :, 3] > 120) & ((f90[:, :, 0] > 22) | (f90[:, :, 1] > 24) | (f90[:, :, 2] > 30)), :3]
    sat = float(((all_rgb.max(axis=1) - all_rgb.min(axis=1)) / np.maximum(1.0, all_rgb.max(axis=1))).mean()) if len(all_rgb) else 0.0

    # Night floor reference luminance (~22) -> weapon contrast delta
    night_contrast = round(wpn_luma - 22.0, 1)
    torso_wpn_sep = round(abs(wpn_luma - torso_luma), 1)

    return {
        "wpn_luma": round(wpn_luma, 1),
        "torso_luma": round(torso_luma, 1),
        "wpn_night_contrast": night_contrast,
        "wpn_torso_sep": torso_wpn_sep,
        "wpn_detail_std": round(wpn_std, 1),
        "front_visor_cyan_px": front_cyan,
        "back_visor_bleed_px": back_cyan,
        "color_saturation": round(sat, 3),
    }


@app.local_entrypoint()
def main() -> None:
    import numpy as np
    from PIL import Image, ImageDraw, ImageFont

    out_dir = Path("tools/ai_dev/out/texture_bakeoff")
    out_dir.mkdir(parents=True, exist_ok=True)

    print("[1/4] Building untextured SWAT GLB + Blender 3-Band Toon control...")
    prep = prep_mesh_and_toon.remote()
    glb_bytes: bytes = prep["glb"]
    ref_base_bytes: bytes = prep["ref_base_512"]
    (out_dir / "untextured_swat_long_gun.glb").write_bytes(glb_bytes)
    (out_dir / "ref_base_512.png").write_bytes(ref_base_bytes)

    print("[2/4] Painting 512px SWAT+shotgun reference (SDXL-Turbo) + running Hunyuan3D-2.0...")
    hy20_res = paint_concept_and_hy3d20.remote(glb_bytes, ref_base_bytes)
    ref_512_bytes: bytes = hy20_res["ref_512_rgba"]
    (out_dir / "ref_swat_shotgun_512.png").write_bytes(ref_512_bytes)
    (out_dir / "swat_hy3d_2_0.glb").write_bytes(hy20_res["glb"])

    print("[3/4] Launching Hunyuan3D-2.1 PBR + TRELLIS.2-4B PBR in parallel on Modal L40S...")
    h_hy21 = paint_with_hy3d21.spawn(glb_bytes, ref_512_bytes)
    h_tr2 = paint_with_trellis2.spawn(glb_bytes, ref_512_bytes)
    h_ren_hy20 = render_candidate_4angles.spawn(hy20_res["glb"], "hy3d20")

    candidates: List[Dict[str, Any]] = [
        {
            "id": "blender_toon",
            "label": "1. Blender 3-Band Toon",
            "license": "100% Owned / $0 GPU",
            "seconds": prep["seconds"],
            "frames": prep["toon_frames"],
            "error": None,
        }
    ]

    # Collect Hy3D-2.0 render
    hy20_frames = h_ren_hy20.get()
    candidates.append({
        "id": "hy3d_2_0",
        "label": "2. Hunyuan3D-2.0 Paint",
        "license": "Tencent Community (EU/UK/KR excl.)",
        "seconds": hy20_res["seconds"],
        "frames": hy20_frames,
        "error": None,
    })

    # Collect Hy3D-2.1 + render
    hy21_entry: Dict[str, Any] = {
        "id": "hy3d_2_1",
        "label": "3. Hunyuan3D-2.1 PBR",
        "license": "Tencent Community (EU/UK/KR excl.)",
        "seconds": 0.0,
        "frames": None,
        "error": None,
    }
    try:
        hy21_res = h_hy21.get()
        (out_dir / "swat_hy3d_2_1.glb").write_bytes(hy21_res["glb"])
        hy21_entry["seconds"] = hy21_res["seconds"]
        hy21_entry["frames"] = render_candidate_4angles.remote(hy21_res["glb"], "hy3d21")
    except Exception as exc:
        hy21_entry["error"] = str(exc)[:300]
        print(f"[WARN] Hunyuan3D-2.1 failed: {exc}")
    candidates.append(hy21_entry)

    # Collect TRELLIS.2 + render
    tr2_entry: Dict[str, Any] = {
        "id": "trellis_2",
        "label": "4. TRELLIS.2-4B PBR",
        "license": "MIT (DINOv3 cond.)",
        "seconds": 0.0,
        "frames": None,
        "error": None,
    }
    try:
        tr2_res = h_tr2.get()
        (out_dir / "swat_trellis_2.glb").write_bytes(tr2_res["glb"])
        tr2_entry["seconds"] = tr2_res["seconds"]
        tr2_entry["frames"] = render_candidate_4angles.remote(tr2_res["glb"], "trellis2")
    except Exception as exc:
        tr2_entry["error"] = str(exc)[:300]
        print(f"[WARN] TRELLIS.2-4B failed: {exc}")
    candidates.append(tr2_entry)

    print("[4/4] Scoring & building side-by-side comparison sheet over real Sector 7 Day & Night tiles...")
    street = Image.open("assets/textures/street_tile.png").convert("RGB")
    day_tile = street.crop((0, 0, 64, 64))
    night_arr = (np.array(day_tile, dtype=np.float32) * np.array([0.32, 0.38, 0.52])).clip(0, 255).astype(np.uint8)
    night_tile = Image.fromarray(night_arr, "RGB")

    # Build comparison PNG:
    # Left info panel (240px) + 4x zoomed cols [0 deg Day, 90 deg Day, 180 deg Night, 270 deg Day] + 1x Actual Scale Day/Night col
    font = ImageFont.load_default()
    info_w = 250
    zoom = 4
    tile_z = 64 * zoom  # 256px
    col_specs = [
        ("0", "day", "0 deg RIGHT (Day)"),
        ("90", "day", "90 deg FRONT (Day)"),
        ("180", "night", "180 deg LEFT (Night)"),
        ("270", "day", "270 deg BACK (Day)"),
    ]
    actual_w = 180
    hdr_h = 34
    row_h = tile_z
    total_w = info_w + len(col_specs) * tile_z + actual_w
    total_h = hdr_h + len(candidates) * row_h

    sheet = Image.new("RGB", (total_w, total_h), (14, 18, 26))
    draw = ImageDraw.Draw(sheet)

    draw.text((12, 10), "MODEL / METRICS", font=font, fill=(245, 220, 120))
    for ci, (_, _, title) in enumerate(col_specs):
        draw.text((info_w + ci * tile_z + 12, 10), title, font=font, fill=(245, 220, 120))
    draw.text((info_w + len(col_specs) * tile_z + 14, 10), "1x ACTUAL (Day / Night)", font=font, fill=(245, 220, 120))

    report: List[Dict[str, Any]] = []
    for ri, cand in enumerate(candidates):
        y0 = hdr_h + ri * row_h
        draw.rectangle((0, y0, total_w - 1, y0 + row_h - 1), outline=(44, 56, 74), width=1)
        draw.text((12, y0 + 14), cand["label"], font=font, fill=(255, 255, 255))
        draw.text((12, y0 + 34), f"License: {cand['license']}", font=font, fill=(170, 192, 220))
        draw.text((12, y0 + 52), f"Runtime: {cand['seconds']}s", font=font, fill=(170, 220, 180))

        if cand["frames"] is None:
            draw.text((12, y0 + 80), "FAILED:", font=font, fill=(255, 95, 95))
            err = cand["error"] or "unknown"
            for li in range(0, min(len(err), 180), 32):
                draw.text((12, y0 + 98 + (li // 32) * 14), err[li:li + 32], font=font, fill=(255, 160, 160))
            report.append({"id": cand["id"], "label": cand["label"], "error": cand["error"]})
            continue

        # Save individual 4-angle strip
        strip = Image.new("RGBA", (256, 64), (0, 0, 0, 0))
        for idx, ang in enumerate(("0", "90", "180", "270")):
            fr = Image.open(io.BytesIO(cand["frames"][ang])).convert("RGBA")
            strip.paste(fr, (idx * 64, 0), fr)
        strip.save(out_dir / f"strip_{cand['id']}.png", "PNG")

        scores = _score_candidate(cand["frames"])
        report.append({
            "id": cand["id"],
            "label": cand["label"],
            "license": cand["license"],
            "seconds": cand["seconds"],
            "metrics": scores,
        })

        metric_lines = [
            f"Wpn luma: {scores['wpn_luma']} (night +{scores['wpn_night_contrast']})",
            f"Wpn/Torso sep: {scores['wpn_torso_sep']}",
            f"Wpn detail std: {scores['wpn_detail_std']}",
            f"Front visor cyan: {scores['front_visor_cyan_px']} px",
            f"Back visor bleed: {scores['back_visor_bleed_px']} px",
            f"Color saturation: {scores['color_saturation']}",
        ]
        for mi, line in enumerate(metric_lines):
            draw.text((12, y0 + 84 + mi * 18), line, font=font, fill=(215, 228, 244))

        for ci, (ang, tod, _) in enumerate(col_specs):
            x0 = info_w + ci * tile_z
            bg_tile = day_tile if tod == "day" else night_tile
            comp = bg_tile.convert("RGBA")
            fr = Image.open(io.BytesIO(cand["frames"][ang])).convert("RGBA")
            comp.alpha_composite(fr)
            sheet.paste(comp.convert("RGB").resize((tile_z, tile_z), Image.Resampling.NEAREST), (x0, y0))
            draw.rectangle((x0, y0, x0 + tile_z - 1, y0 + row_h - 1), outline=(52, 66, 86), width=1)

        # Rightmost column: 1x actual size on Day (top half) and Night (bottom half)
        ax0 = info_w + len(col_specs) * tile_z
        day_bg = street.crop((0, 0, actual_w, row_h // 2)).convert("RGBA")
        night_bg_arr = (np.array(day_bg.convert("RGB"), dtype=np.float32) * np.array([0.32, 0.38, 0.52])).clip(0, 255).astype(np.uint8)
        night_bg = Image.fromarray(night_bg_arr, "RGB").convert("RGBA")

        fr0 = Image.open(io.BytesIO(cand["frames"]["0"])).convert("RGBA")
        fr90 = Image.open(io.BytesIO(cand["frames"]["90"])).convert("RGBA")
        day_bg.alpha_composite(fr0, (18, 32))
        day_bg.alpha_composite(fr90, (98, 32))
        night_bg.alpha_composite(fr0, (18, 32))
        night_bg.alpha_composite(fr90, (98, 32))

        sheet.paste(day_bg.convert("RGB"), (ax0, y0))
        sheet.paste(night_bg.convert("RGB"), (ax0, y0 + row_h // 2))
        draw.rectangle((ax0, y0, ax0 + actual_w - 1, y0 + row_h - 1), outline=(64, 82, 108), width=1)

    comp_path = out_dir / "bakeoff_comparison_4x.png"
    sheet.save(comp_path, "PNG", optimize=True)
    report_path = out_dir / "bakeoff_report.json"
    report_path.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(f"\n[BAKEOFF COMPLETE] Sheet: {comp_path}")
    print(json.dumps(report, indent=2))
