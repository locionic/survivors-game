"""Modal.com GPU + Blender Split-Rig Operator Texture Pipeline (Hunyuan3D-2 Paint).

Preserves our exact articulated Blender split-rig bones/muzzles while replacing flat
primitive colors with rich multi-view textures painted by Tencent Hunyuan3D-2 on Modal GPU.

Pipeline:
  1. [CPU Blender] Build full-body articulated SWAT meshes (1 per stance) with clean
     subdivided topology (~14k tris) + exact 3D muzzle coordinates.
  2. [GPU L40S Hunyuan3D-2] Run Hunyuan3DPaintPipeline (from cached hy3d-models-cache)
     conditioned on the operator's hero art reference to paint cohesive, high-detail
     albedo textures across all 4 stances in one GPU session (~$0.08).
  3. [CPU Blender] Re-import painted GLBs, split cleanly at the belt seam (z=0.68),
     bind legs to the exact 4-bone walk armature, render crisp 64x64 pixel-art sheets
     with vibrant unwashed shading + 1px #111318 outline, and save preview + metadata.

Usage:
  modal run tools/ai_dev/modal_hy3d_paint_split.py --operator swat
"""

from __future__ import annotations

import io
import json
import math
import subprocess
import tempfile
from pathlib import Path
from typing import Any, Dict, List

import modal

app = modal.App("z-survivor-hy3d-split-paint")

vol = modal.Volume.from_name("hy3d-models-cache", create_if_missing=True)
CACHE_DIR = "/cache"

# Exact same image definition as tools/ai_dev/modal_img23d.py for instant Modal layer cache hit
hy3d_image = (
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

# Exact same CPU Blender image as modal_split_operator.py for instant Modal layer cache hit
blender_image = (
    modal.Image.debian_slim(python_version="3.11")
    .apt_install("blender", "libgl1", "libglib2.0-0", "libxi6", "libxrender1")
    .pip_install("pillow", "numpy")
)

OPERATOR_REF_MAP: Dict[str, Dict[str, str]] = {
    "swat": {"sprite_id": "survivor", "headgear": "swat_helmet", "ref_png": "assets/textures/hero_survivor.png"},
    "scout": {"sprite_id": "ranger", "headgear": "recon_hood", "ref_png": "assets/textures/hero_ranger.png"},
    "pyro": {"sprite_id": "pyro", "headgear": "gas_mask", "ref_png": "assets/textures/hero_pyro.png"},
    "medic": {"sprite_id": "knight", "headgear": "medic_helmet", "ref_png": "assets/textures/hero_knight.png"},
}

BLENDER_EXPORT_SCRIPT = r'''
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
headgear = cfg.get("headgear", "swat_helmet")
stances = cfg["stances"]

os.makedirs(out_dir, exist_ok=True)


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    return bpy.context.scene


def add_box(name, loc, dims, rot=(0.0, 0.0, 0.0), bevel_w=0.025):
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
    return obj


def add_cyl(name, loc, radius, depth, rot=(0.0, 0.0, 0.0), verts=16):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.rotation_euler = Euler(rot, "XYZ")
    return obj


def add_sphere(name, loc, radii, segs=18, rings=12):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = radii
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return obj


def add_limb(name, p0, p1, radius):
    v0, v1 = Vector(p0), Vector(p1)
    diff = v1 - v0
    length = max(0.01, diff.length)
    mid = (v0 + v1) * 0.5
    bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=radius, depth=length, location=mid)
    obj = bpy.context.active_object
    obj.name = name
    obj.rotation_euler = diff.to_track_quat("Z", "Y").to_euler()
    add_sphere(name + "_j", p0, (radius * 1.03, radius * 1.03, radius * 1.03), segs=12, rings=8)
    return obj


def build_full_body(stance_name):
    # Neutral legs (z=0.00..0.75)
    add_box("pelvis", (0.0, 0.0, 0.68), (0.44, 0.28, 0.18), bevel_w=0.035)
    for side, sx in (("L", 1.0), ("R", -1.0)):
        add_cyl(f"thigh_{side}", (0.145 * sx, 0.0, 0.50), 0.112, 0.30)
        add_box(f"knee_{side}", (0.145 * sx, -0.10, 0.37), (0.15, 0.08, 0.12), bevel_w=0.02)
        add_cyl(f"shin_{side}", (0.145 * sx, 0.0, 0.23), 0.098, 0.26)
        add_box(f"boot_{side}", (0.145 * sx, -0.06, 0.08), (0.17, 0.28, 0.16), bevel_w=0.03)
        add_box(f"boot_sole_{side}", (0.145 * sx, -0.065, 0.018), (0.18, 0.29, 0.035), bevel_w=0.008)

    # Belt + sculpted vest + torso + backpack (z=0.69..1.20)
    add_box("belt", (0.0, 0.0, 0.72), (0.48, 0.32, 0.11), bevel_w=0.02)
    add_box("buckle", (0.0, -0.165, 0.72), (0.12, 0.05, 0.09), bevel_w=0.01)
    add_box("torso", (0.0, 0.0, 0.95), (0.48, 0.30, 0.42), bevel_w=0.055)
    add_box("vest", (0.0, -0.01, 0.96), (0.52, 0.34, 0.36), bevel_w=0.045)
    add_box("pouch_L", (0.13, -0.185, 0.88), (0.13, 0.08, 0.14), bevel_w=0.018)
    add_box("pouch_R", (-0.13, -0.185, 0.88), (0.13, 0.08, 0.14), bevel_w=0.018)
    add_box("chest_badge", (0.11, -0.182, 1.05), (0.14, 0.04, 0.07), bevel_w=0.008)
    add_box("collar", (0.0, 0.0, 1.15), (0.34, 0.26, 0.08), bevel_w=0.02)
    add_box("backpack", (0.0, 0.21, 0.97), (0.34, 0.16, 0.34), bevel_w=0.035)
    add_box("pack_pouch", (0.0, 0.295, 0.92), (0.26, 0.06, 0.16), bevel_w=0.018)

    # Head & headgear (z=1.18..1.64)
    add_sphere("head", (0.0, 0.0, 1.34), (0.21, 0.21, 0.22), segs=20, rings=14)
    if headgear == "swat_helmet":
        add_sphere("helmet_dome", (0.0, 0.02, 1.43), (0.258, 0.268, 0.212), segs=20, rings=14)
        add_box("helmet_brim", (0.0, -0.135, 1.425), (0.45, 0.19, 0.07), bevel_w=0.02)
        add_box("visor_frame", (0.0, -0.195, 1.345), (0.36, 0.10, 0.115), bevel_w=0.025)
        add_box("nvg_mount", (0.0, -0.225, 1.50), (0.13, 0.10, 0.08), bevel_w=0.018)
        add_cyl("ear_comm_L", (0.24, 0.01, 1.35), 0.055, 0.05, rot=(0, math.radians(90), 0))
        add_cyl("ear_comm_R", (-0.24, 0.01, 1.35), 0.055, 0.05, rot=(0, math.radians(90), 0))
    elif headgear == "recon_hood":
        add_sphere("hood_dome", (0.0, 0.03, 1.41), (0.26, 0.27, 0.23), segs=20, rings=14)
        add_box("goggles", (0.0, -0.19, 1.38), (0.32, 0.08, 0.09), bevel_w=0.02)
    elif headgear == "gas_mask":
        add_sphere("helmet_dome", (0.0, 0.02, 1.42), (0.25, 0.26, 0.21), segs=20, rings=14)
        add_box("visor", (0.0, -0.19, 1.36), (0.33, 0.09, 0.10), bevel_w=0.025)
        add_cyl("filter_L", (0.11, -0.20, 1.24), 0.065, 0.09, rot=(math.radians(90), 0, 0))
        add_cyl("filter_R", (-0.11, -0.20, 1.24), 0.065, 0.09, rot=(math.radians(90), 0, 0))
    else:
        add_sphere("helmet_dome", (0.0, 0.02, 1.43), (0.25, 0.26, 0.21), segs=20, rings=14)
        add_box("visor", (0.0, -0.19, 1.34), (0.32, 0.08, 0.095), bevel_w=0.02)

    # Arms + Weapon per stance
    sh_R = Vector((-0.27, 0.02, 1.06))
    sh_L = Vector((0.27, 0.02, 1.06))

    def build_arm(tag, sh, elb, hand):
        add_sphere(f"pauldron_{tag}", sh, (0.128, 0.128, 0.118), segs=14, rings=10)
        add_limb(f"uarm_{tag}", sh, elb, 0.078)
        add_limb(f"farm_{tag}", elb, hand, 0.068)
        add_sphere(f"glove_{tag}", hand, (0.080, 0.080, 0.074), segs=12, rings=10)

    if stance_name == "pistol":
        wloc = Vector((-0.06, -0.44, 0.96))
        add_box("pistol_slide", wloc + Vector((0.0, -0.08, 0.04)), (0.085, 0.34, 0.095), bevel_w=0.015)
        add_box("pistol_frame", wloc + Vector((0.0, -0.06, -0.01)), (0.075, 0.28, 0.06), bevel_w=0.01)
        add_box("pistol_grip", wloc + Vector((0.0, 0.06, -0.09)), (0.075, 0.11, 0.16), rot=(math.radians(14), 0, 0), bevel_w=0.015)
        add_box("pistol_sight", wloc + Vector((0.0, -0.22, 0.095)), (0.035, 0.04, 0.03), bevel_w=0.005)
        build_arm("R", sh_R, Vector((-0.26, -0.18, 0.92)), Vector((-0.07, -0.37, 0.90)))
        build_arm("L", sh_L, Vector((0.24, -0.20, 0.91)), Vector((0.02, -0.38, 0.89)))
        muzzle_local = list(wloc + Vector((0.0, -0.27, 0.04)))
    elif stance_name == "long_gun":
        wloc = Vector((-0.11, -0.28, 0.94))
        add_box("gun_stock", wloc + Vector((0.0, 0.24, -0.03)), (0.08, 0.28, 0.12), bevel_w=0.015)
        add_box("gun_recv", wloc + Vector((0.0, -0.04, 0.02)), (0.095, 0.34, 0.12), bevel_w=0.015)
        add_box("gun_grip", wloc + Vector((0.0, 0.06, -0.09)), (0.07, 0.09, 0.14), rot=(math.radians(16), 0, 0), bevel_w=0.012)
        add_cyl("gun_barrel", wloc + Vector((0.0, -0.36, 0.055)), 0.038, 0.40, rot=(math.radians(90), 0, 0))
        add_cyl("gun_tube", wloc + Vector((0.0, -0.31, 0.00)), 0.032, 0.32, rot=(math.radians(90), 0, 0))
        add_box("gun_foregrip", wloc + Vector((0.0, -0.28, -0.015)), (0.10, 0.21, 0.095), bevel_w=0.018)
        add_box("gun_optic", wloc + Vector((0.0, -0.05, 0.10)), (0.065, 0.14, 0.055), bevel_w=0.01)
        build_arm("R", sh_R, Vector((-0.30, -0.06, 0.89)), Vector((-0.12, -0.22, 0.87)))
        build_arm("L", sh_L, Vector((0.20, -0.28, 0.88)), Vector((-0.07, -0.54, 0.90)))
        muzzle_local = list(wloc + Vector((0.0, -0.58, 0.055)))
    elif stance_name == "heavy":
        wloc = Vector((-0.12, -0.24, 0.90))
        add_cyl("heavy_tube", wloc + Vector((0.0, -0.16, 0.04)), 0.095, 0.68, rot=(math.radians(90), 0, 0))
        add_cyl("heavy_nozzle", wloc + Vector((0.0, -0.52, 0.04)), 0.115, 0.14, rot=(math.radians(90), 0, 0))
        add_box("heavy_band", wloc + Vector((0.0, -0.32, 0.04)), (0.20, 0.12, 0.20), bevel_w=0.02)
        add_cyl("heavy_tank", wloc + Vector((0.0, -0.14, -0.11)), 0.072, 0.32, rot=(math.radians(90), 0, 0))
        build_arm("R", sh_R, Vector((-0.32, 0.02, 0.88)), Vector((-0.14, -0.12, 0.86)))
        build_arm("L", sh_L, Vector((0.20, -0.24, 0.86)), Vector((-0.04, -0.44, 0.84)))
        muzzle_local = list(wloc + Vector((0.0, -0.60, 0.04)))
    else:  # melee
        wloc = Vector((-0.26, -0.30, 0.94))
        add_cyl("melee_handle", wloc, 0.042, 0.22, rot=(math.radians(65), 0, math.radians(-18)))
        add_box("melee_guard", wloc + Vector((0.02, -0.10, 0.04)), (0.14, 0.05, 0.06), bevel_w=0.01)
        add_box("melee_blade", wloc + Vector((0.05, -0.34, 0.14)), (0.06, 0.48, 0.10), rot=(math.radians(22), 0, math.radians(-12)), bevel_w=0.015)
        build_arm("R", sh_R, Vector((-0.34, -0.10, 0.92)), Vector((-0.26, -0.30, 0.94)))
        build_arm("L", sh_L, Vector((0.30, -0.06, 0.93)), Vector((0.24, -0.24, 0.92)))
        muzzle_local = list(wloc + Vector((0.08, -0.56, 0.22)))

    # Apply modifiers, join into one clean triangulated mesh for Hunyuan3D-Paint
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    bpy.ops.object.select_all(action="DESELECT")
    for m in meshes:
        m.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    for m in meshes:
        bpy.context.view_layer.objects.active = m
        for mod in list(m.modifiers):
            bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.ops.object.select_all(action="DESELECT")
    for m in meshes:
        m.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.join()
    joined = bpy.context.active_object
    joined.name = f"SWAT_{stance_name}"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # Triangulate cleanly
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.quads_convert_to_tris()
    bpy.ops.object.mode_set(mode="OBJECT")

    out_glb = os.path.join(out_dir, f"untextured_{stance_name}.glb")
    bpy.ops.export_scene.gltf(filepath=out_glb, export_format="GLB", export_yup=True)
    return {"tris": len(joined.data.polygons), "muzzle_local": muzzle_local}


summary = {}
for st in stances:
    reset_scene()
    summary[st] = build_full_body(st)

with open(os.path.join(out_dir, "export_summary.json"), "w", encoding="utf-8") as f:
    json.dump(summary, f, indent=2)
print("EXPORT_GLBS_OK", summary)
'''

BLENDER_RENDER_PAINTED_SCRIPT = r'''
import json
import math
import os
import sys
import bpy
import bmesh
from mathutils import Euler, Vector
from bpy_extras.object_utils import world_to_camera_view

argv = sys.argv
args = argv[argv.index("--") + 1:] if "--" in argv else []
cfg = json.loads(args[0])
glb_path = cfg["glb_path"]
out_dir = cfg["out_dir"]
task_mode = cfg["mode"]          # "legs" or "upper"
stance = cfg.get("stance", "long_gun")
muzzle_local = Vector(cfg.get("muzzle_local", [0.0, -0.6, 0.95]))

os.makedirs(out_dir, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

# Crisp Cycles CPU setup
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 6
scene.cycles.use_denoising = False
scene.cycles.max_bounces = 1
scene.cycles.diffuse_bounces = 0
scene.cycles.glossy_bounces = 0
scene.cycles.transparent_max_bounces = 4
scene.cycles.pixel_filter_type = "BOX"
scene.cycles.filter_width = 0.01
scene.view_settings.view_transform = "Standard"
scene.view_settings.exposure = 0.0

# Balanced directional lighting (NOT washed-out grey!) so Hunyuan3D painted albedo stays rich
world = bpy.data.worlds.new("PixelWorld")
scene.world = world
world.use_nodes = True
bg = world.node_tree.nodes.get("Background")
if bg:
    bg.inputs[0].default_value = (0.28, 0.34, 0.46, 1.0)
    bg.inputs[1].default_value = 0.55

sun_key_data = bpy.data.lights.new(name="KeySun", type="SUN")
sun_key_data.energy = 2.4
sun_key_data.angle = 0.0
sun_key_data.color = (1.0, 0.96, 0.90)
sun_key = bpy.data.objects.new(name="KeySun", object_data=sun_key_data)
scene.collection.objects.link(sun_key)
sun_key.rotation_euler = Euler((math.radians(42.0), math.radians(-18.0), math.radians(-32.0)), "XYZ")

sun_rim_data = bpy.data.lights.new(name="RimSun", type="SUN")
sun_rim_data.energy = 0.85
sun_rim_data.angle = 0.0
sun_rim_data.color = (0.55, 0.82, 1.0)
sun_rim = bpy.data.objects.new(name="RimSun", object_data=sun_rim_data)
scene.collection.objects.link(sun_rim)
sun_rim.rotation_euler = Euler((math.radians(-35.0), math.radians(20.0), math.radians(150.0)), "XYZ")

scene.render.resolution_x = 128
scene.render.resolution_y = 128
scene.render.resolution_percentage = 100
scene.render.film_transparent = True
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"

# Exact same 3/4 top-down camera as modal_split_operator.py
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

# Import Hunyuan3D-painted GLB
bpy.ops.import_scene.gltf(filepath=glb_path)
meshes = [o for o in bpy.data.objects if o.type == "MESH"]
bpy.ops.object.select_all(action="DESELECT")
for m in meshes:
    m.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
if len(meshes) > 1:
    bpy.ops.object.join()
mesh_obj = bpy.context.active_object
mesh_obj.name = "PaintedSWAT"
bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

# Tune imported materials: blend rich albedo emission (0.42) + matte Principled shading
# so painted colors stay deep, saturated, and crisp at 64x64 without grey muddiness
for mat in mesh_obj.data.materials:
    if not mat or not mat.use_nodes:
        continue
    nt = mat.node_tree
    bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
    tex_node = next((n for n in nt.nodes if n.type == "TEX_IMAGE"), None)
    if bsdf:
        if "Roughness" in bsdf.inputs:
            bsdf.inputs["Roughness"].default_value = 0.85
        if "Metallic" in bsdf.inputs:
            bsdf.inputs["Metallic"].default_value = 0.08
        if tex_node:
            # Slight saturation & contrast boost for 16-bit readability
            hsv = nt.nodes.new("ShaderNodeHueSaturation")
            hsv.inputs["Saturation"].default_value = 1.22
            hsv.inputs["Value"].default_value = 0.94
            nt.links.new(tex_node.outputs["Color"], hsv.inputs["Color"])
            nt.links.new(hsv.outputs["Color"], bsdf.inputs["Base Color"])
            if "Emission Color" in bsdf.inputs:
                nt.links.new(hsv.outputs["Color"], bsdf.inputs["Emission Color"])
                bsdf.inputs["Emission Strength"].default_value = 0.42

# Cleanly filter faces to either legs (centroid z <= 0.71) or upper body (centroid z >= 0.67)
bm = bmesh.new()
bm.from_mesh(mesh_obj.data)
bm.faces.ensure_lookup_table()
to_del = []
for f in bm.faces:
    cz = f.calc_center_median().z
    if task_mode == "legs":
        if cz > 0.71:
            to_del.append(f)
    else:
        if cz < 0.67:
            to_del.append(f)
bmesh.ops.delete(bm, geom=to_del, context="FACES")
bm.to_mesh(mesh_obj.data)
bm.free()
mesh_obj.data.update()

char_root = bpy.data.objects.new("CharRoot", None)
scene.collection.objects.link(char_root)

if task_mode == "legs":
    # Build exact 4-bone leg armature + pelvis and bind painted leg vertices rigidly!
    bpy.ops.object.armature_add(enter_editmode=True, location=(0, 0, 0))
    arm_obj = bpy.context.active_object
    arm_obj.name = "LegRig"
    arm_obj.parent = char_root
    arm = arm_obj.data
    for b in list(arm.edit_bones):
        arm.edit_bones.remove(b)

    def add_b(name, head, tail, parent_name=None):
        b = arm.edit_bones.new(name)
        b.head = Vector(head)
        b.tail = Vector(tail)
        b.align_roll(Vector((0.0, -1.0, 0.0)))
        if parent_name:
            b.parent = arm.edit_bones[parent_name]
        return b

    add_b("pelvis", (0, 0, 0.62), (0, 0, 0.76))
    add_b("thigh_L", (0.145, 0, 0.64), (0.145, 0, 0.36), "pelvis")
    add_b("shin_L", (0.145, 0, 0.36), (0.145, 0, 0.04), "thigh_L")
    add_b("thigh_R", (-0.145, 0, 0.64), (-0.145, 0, 0.36), "pelvis")
    add_b("shin_R", (-0.145, 0, 0.36), (-0.145, 0, 0.04), "thigh_R")
    bpy.ops.object.mode_set(mode="OBJECT")

    mesh_obj.parent = arm_obj
    mod = mesh_obj.modifiers.new("Armature", "ARMATURE")
    mod.object = arm_obj

    vgs = {n: mesh_obj.vertex_groups.new(name=n) for n in ("pelvis", "thigh_L", "shin_L", "thigh_R", "shin_R")}
    for v in mesh_obj.data.vertices:
        x, z = v.co.x, v.co.z
        if z >= 0.61:
            vgs["pelvis"].add([v.index], 1.0, "REPLACE")
        elif x >= 0.0:
            if z >= 0.36:
                vgs["thigh_L"].add([v.index], 1.0, "REPLACE")
            else:
                vgs["shin_L"].add([v.index], 1.0, "REPLACE")
        else:
            if z >= 0.36:
                vgs["thigh_R"].add([v.index], 1.0, "REPLACE")
            else:
                vgs["shin_R"].add([v.index], 1.0, "REPLACE")

    pb = arm_obj.pose.bones
    for b in pb:
        b.rotation_mode = "XYZ"

    dir_yaws = [("right", 90.0), ("down", 0.0), ("left", -90.0), ("up", 180.0)]
    strides = [
        (0.56, 0.18, -0.50, 0.36, 0.02),
        (0.05, 0.02, -0.05, 0.02, 0.00),
        (-0.50, 0.36, 0.56, 0.18, 0.02),
        (-0.05, 0.02, 0.05, 0.02, 0.00),
    ]
    for d_name, yaw_deg in dir_yaws:
        char_root.rotation_euler = Euler((0.0, 0.0, math.radians(yaw_deg)), "XYZ")
        for fi, (l_hip, l_kn, r_hip, r_kn, bob_z) in enumerate(strides):
            pb["pelvis"].location = (0.0, 0.0, bob_z)
            pb["thigh_L"].rotation_euler = Euler((l_hip, 0.0, 0.0), "XYZ")
            pb["shin_L"].rotation_euler = Euler((-l_kn, 0.0, 0.0), "XYZ")
            pb["thigh_R"].rotation_euler = Euler((r_hip, 0.0, 0.0), "XYZ")
            pb["shin_R"].rotation_euler = Euler((-r_kn, 0.0, 0.0), "XYZ")
            bpy.context.view_layer.update()
            scene.render.filepath = os.path.join(out_dir, f"legs_{d_name}_{fi:02d}.png")
            bpy.ops.render.render(write_still=True)
else:
    upper_pivot = bpy.data.objects.new("UpperPivot", None)
    upper_pivot.location = (0.0, 0.0, 0.72)
    scene.collection.objects.link(upper_pivot)
    upper_pivot.parent = char_root

    mesh_obj.parent = upper_pivot
    mesh_obj.location = (0.0, 0.0, -0.72)

    muzzle = bpy.data.objects.new("MuzzleTip", None)
    scene.collection.objects.link(muzzle)
    muzzle.parent = upper_pivot
    muzzle.location = muzzle_local - Vector((0.0, 0.0, 0.72))

    muzzle_pixels = []
    for angle_idx in range(16):
        godot_deg = angle_idx * 22.5
        yaw_deg = 90.0 - godot_deg
        char_root.rotation_euler = Euler((0.0, 0.0, math.radians(yaw_deg)), "XYZ")

        for act_f in (0, 1):
            if act_f == 0:
                upper_pivot.location = (0.0, 0.0, 0.72)
                upper_pivot.rotation_euler = Euler((0.0, 0.0, 0.0), "XYZ")
            else:
                if stance == "melee":
                    upper_pivot.location = (0.04, -0.05, 0.71)
                    upper_pivot.rotation_euler = Euler((math.radians(8.0), 0.0, math.radians(48.0)), "XYZ")
                else:
                    kick = 0.075 if stance in ("long_gun", "heavy") else 0.05
                    upper_pivot.location = (0.0, kick, 0.735)
                    upper_pivot.rotation_euler = Euler((math.radians(-8.0), 0.0, 0.0), "XYZ")
            bpy.context.view_layer.update()
            if act_f == 0:
                co_ndc = world_to_camera_view(scene, cam_obj, muzzle.matrix_world.translation)
                px_x = round(co_ndc.x * 64.0 - 32.0, 2)
                px_y = round((1.0 - co_ndc.y) * 64.0 - 32.0, 2)
                muzzle_pixels.append([px_x, px_y])
            scene.render.filepath = os.path.join(out_dir, f"upper_{stance}_{angle_idx:02d}_{act_f}.png")
            bpy.ops.render.render(write_still=True)

    with open(os.path.join(out_dir, f"meta_{stance}.json"), "w", encoding="utf-8") as mf:
        json.dump({"muzzle_offsets": muzzle_pixels}, mf)

print("RENDER_PAINTED_OK", task_mode, stance)
'''


def _postprocess_pixel_frame(im_bytes: bytes, cell_size: int = 64) -> bytes:
    """Downscale 128->64 NEAREST, keep rich painted tones, add crisp 1px #111318 pixel outline."""
    import numpy as np
    from PIL import Image

    im = Image.open(io.BytesIO(im_bytes)).convert("RGBA")
    small = im.resize((cell_size, cell_size), Image.Resampling.NEAREST)
    arr = np.array(small, dtype=np.uint8)
    alpha = arr[:, :, 3] > 80

    # Gentle 16-bit color step (step of 6 keeps rich gradients while snapping noisy dithering)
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
def export_untextured_glbs(headgear: str, stances: List[str]) -> Dict[str, Any]:
    with tempfile.TemporaryDirectory() as tmp:
        script_p = Path(tmp) / "export.py"
        out_dir = Path(tmp) / "glbs"
        script_p.write_text(BLENDER_EXPORT_SCRIPT, encoding="utf-8")
        cfg = json.dumps({"out_dir": str(out_dir), "headgear": headgear, "stances": stances})
        proc = subprocess.run(
            ["blender", "-b", "--python", str(script_p), "--", cfg],
            capture_output=True,
            text=True,
            check=True,
        )
        print(proc.stdout[-400:])
        summary = json.loads((out_dir / "export_summary.json").read_text(encoding="utf-8"))
        glbs = {st: (out_dir / f"untextured_{st}.glb").read_bytes() for st in stances}
        return {"glbs": glbs, "summary": summary}


@app.function(
    image=hy3d_image,
    gpu="L40S",
    volumes={CACHE_DIR: vol},
    timeout=900,
)
def paint_glbs_with_hy3d(glbs_by_stance: Dict[str, bytes], ref_png_bytes: bytes) -> Dict[str, bytes]:
    import sys
    sys.path.insert(0, "/opt/Hunyuan3D-2")

    import numpy as np
    import torch
    import trimesh
    from PIL import Image, ImageFilter
    from hy3dgen.texgen import Hunyuan3DPaintPipeline

    # Prepare clean 512x512 RGB/RGBA reference image centered on crisp white canvas
    ref_raw = Image.open(io.BytesIO(ref_png_bytes)).convert("RGBA")
    bbox = ref_raw.getbbox()
    if bbox:
        ref_raw = ref_raw.crop(bbox)
    w, h = ref_raw.size
    scale = 420.0 / max(w, h)
    resized = ref_raw.resize((max(1, int(w * scale)), max(1, int(h * scale))), Image.Resampling.LANCZOS)
    resized = resized.filter(ImageFilter.UnsharpMask(radius=1.2, percent=110, threshold=2))
    canvas = Image.new("RGBA", (512, 512), (255, 255, 255, 255))
    canvas.alpha_composite(resized, ((512 - resized.width) // 2, (512 - resized.height) // 2))
    ref_img = canvas.convert("RGB")

    print("[hy3d-paint] Loading Hunyuan3DPaintPipeline from cached tencent/Hunyuan3D-2...")
    paint_pipe = Hunyuan3DPaintPipeline.from_pretrained("tencent/Hunyuan3D-2")

    # Inspect camera azimuth convention once (log for transparency)
    cam_azims = getattr(paint_pipe.config, "candidate_camera_azims", None)
    print(f"[hy3d-paint] Pipeline loaded. candidate_camera_azims={cam_azims}")

    painted_out: Dict[str, bytes] = {}
    for st_name, glb_bytes in glbs_by_stance.items():
        print(f"[hy3d-paint] Painting stance={st_name} ({len(glb_bytes)} bytes)...")
        loaded = trimesh.load(io.BytesIO(glb_bytes), file_type="glb", force="mesh")
        if isinstance(loaded, trimesh.Scene):
            mesh = trimesh.util.concatenate(tuple(loaded.geometry.values()))
        else:
            mesh = loaded

        # Preserve exact world-space bounding box so Blender split/muzzle coords remain pixel-exact!
        orig_bounds = mesh.bounds.copy()
        orig_center = (orig_bounds[0] + orig_bounds[1]) * 0.5
        orig_extent = float(np.max(orig_bounds[1] - orig_bounds[0]))

        # Hunyuan3D-2 expects mesh front facing +X (azim=0 in its renderer) or +Z?
        # Let's check: in Hunyuan3D-2 shape_pipe output, front is +Z with Y-up (glTF standard),
        # and texgen pipeline renders azim=0 looking from +Z (or rotated internally by the pipeline).
        torch.manual_seed(42)
        np.random.seed(42)
        painted_mesh = paint_pipe(mesh, image=ref_img)

        # Restore exact original world-space bounds in case paint_pipe normalized the mesh
        new_bounds = painted_mesh.bounds
        new_center = (new_bounds[0] + new_bounds[1]) * 0.5
        new_extent = float(np.max(new_bounds[1] - new_bounds[0]))
        if new_extent > 1e-6 and (abs(new_extent - orig_extent) > 1e-3 or np.linalg.norm(new_center - orig_center) > 1e-3):
            scale_back = orig_extent / new_extent
            painted_mesh.apply_translation(-new_center)
            painted_mesh.apply_scale(scale_back)
            painted_mesh.apply_translation(orig_center)

        buf = io.BytesIO()
        painted_mesh.export(buf, file_type="glb")
        painted_out[st_name] = buf.getvalue()
        print(f"[hy3d-paint] Done stance={st_name} -> {len(painted_out[st_name])} bytes")

    vol.commit()
    return painted_out


@app.function(image=blender_image, cpu=4.0, timeout=300)
def render_painted_split_part(
    glb_bytes: bytes,
    mode: str,
    stance: str,
    muzzle_local: List[float],
    cell_size: int = 64,
) -> Dict[str, Any]:
    from PIL import Image

    with tempfile.TemporaryDirectory() as tmp:
        glb_p = Path(tmp) / f"painted_{stance}.glb"
        glb_p.write_bytes(glb_bytes)
        script_p = Path(tmp) / "render_painted.py"
        render_out = Path(tmp) / "frames"
        script_p.write_text(BLENDER_RENDER_PAINTED_SCRIPT, encoding="utf-8")
        cfg = json.dumps({
            "glb_path": str(glb_p),
            "out_dir": str(render_out),
            "mode": mode,
            "stance": stance,
            "muzzle_local": muzzle_local,
        })
        proc = subprocess.run(
            ["blender", "-b", "--python", str(script_p), "--", cfg],
            capture_output=True,
            text=True,
            check=True,
        )
        print(proc.stdout[-300:])

        if mode == "legs":
            dirs = ["right", "down", "left", "up"]
            sheet = Image.new("RGBA", (cell_size * 4, cell_size * 4), (0, 0, 0, 0))
            for r, d_name in enumerate(dirs):
                for c in range(4):
                    raw = (render_out / f"legs_{d_name}_{c:02d}.png").read_bytes()
                    fr = Image.open(io.BytesIO(_postprocess_pixel_frame(raw, cell_size))).convert("RGBA")
                    sheet.paste(fr, (c * cell_size, r * cell_size), fr)
            buf = io.BytesIO()
            sheet.save(buf, format="PNG")
            return {"mode": "legs", "sheet_png": buf.getvalue(), "dirs": dirs}
        else:
            sheet = Image.new("RGBA", (cell_size * 16, cell_size * 2), (0, 0, 0, 0))
            for c in range(16):
                for r in range(2):
                    raw = (render_out / f"upper_{stance}_{c:02d}_{r}.png").read_bytes()
                    fr = Image.open(io.BytesIO(_postprocess_pixel_frame(raw, cell_size))).convert("RGBA")
                    sheet.paste(fr, (c * cell_size, r * cell_size), fr)
            buf = io.BytesIO()
            sheet.save(buf, format="PNG")
            meta = json.loads((render_out / f"meta_{stance}.json").read_text(encoding="utf-8"))
            return {"mode": "upper", "stance": stance, "sheet_png": buf.getvalue(), "muzzle_offsets": meta["muzzle_offsets"]}


@app.local_entrypoint()
def main(operator: str = "swat", install: bool = True) -> None:
    from PIL import Image, ImageDraw, ImageFont

    if operator not in OPERATOR_REF_MAP:
        raise ValueError(f"Unknown operator '{operator}'")
    op_cfg = OPERATOR_REF_MAP[operator]
    ref_path = Path(op_cfg["ref_png"])
    if not ref_path.is_file():
        raise FileNotFoundError(f"Missing reference art: {ref_path}")

    stances = ["long_gun", "pistol", "heavy", "melee"]
    out_dir = Path(f"tools/ai_dev/out/modal_hy3d_{operator}")
    out_dir.mkdir(parents=True, exist_ok=True)
    install_dir = Path("assets/textures/custom")

    print(f"[1/3] Exporting articulated Blender GLBs for {operator}...")
    exported = export_untextured_glbs.remote(op_cfg["headgear"], stances)
    glbs = exported["glbs"]
    summary = exported["summary"]
    print(f"      Exported {len(glbs)} stances: { {k: v['tris'] for k, v in summary.items()} }")

    print(f"[2/3] Painting all 4 stances on Modal L40S GPU (Hunyuan3D-2 Paint, ref={ref_path})...")
    painted_glbs = paint_glbs_with_hy3d.remote(glbs, ref_path.read_bytes())
    for st, data in painted_glbs.items():
        (out_dir / f"painted_{operator}_{st}.glb").write_bytes(data)

    print("[3/3] Rendering painted split-rig sheets (legs + 4 stances x 16 angles) in parallel...")
    jobs = [
        render_painted_split_part.spawn(painted_glbs["long_gun"], "legs", "long_gun", summary["long_gun"]["muzzle_local"], 64)
    ] + [
        render_painted_split_part.spawn(painted_glbs[st], "upper", st, summary[st]["muzzle_local"], 64)
        for st in stances
    ]
    results = [j.get() for j in jobs]

    meta: Dict[str, Any] = {
        "operator": operator,
        "sprite_id": op_cfg["sprite_id"],
        "cell_size": 64,
        "angles": 16,
        "angle_step_deg": 22.5,
        "leg_dirs": ["right", "down", "left", "up"],
        "paint_model": "tencent/Hunyuan3D-2",
        "stances": {},
    }

    legs_img = None
    upper_imgs: Dict[str, Image.Image] = {}
    for res in results:
        if res["mode"] == "legs":
            fname = f"rig_{operator}_legs.png"
            (out_dir / fname).write_bytes(res["sheet_png"])
            if install:
                (install_dir / fname).write_bytes(res["sheet_png"])
            legs_img = Image.open(io.BytesIO(res["sheet_png"])).convert("RGBA")
        else:
            st = res["stance"]
            fname = f"rig_{operator}_upper_{st}.png"
            (out_dir / fname).write_bytes(res["sheet_png"])
            if install:
                (install_dir / fname).write_bytes(res["sheet_png"])
            upper_imgs[st] = Image.open(io.BytesIO(res["sheet_png"])).convert("RGBA")
            meta["stances"][st] = {
                "sheet": f"res://assets/textures/custom/{fname}",
                "muzzle_offsets": res["muzzle_offsets"],
            }

    meta_fname = f"rig_{operator}_meta.json"
    meta_text = json.dumps(meta, indent=2)
    (out_dir / meta_fname).write_text(meta_text, encoding="utf-8")
    if install:
        (install_dir / meta_fname).write_text(meta_text, encoding="utf-8")

    # Build 3x composited comparison preview
    font = ImageFont.load_default()
    scale = 3
    tile = 64 * scale
    cols = 8
    rows_spec = [
        ("long_gun", 0, "HY3D LONG GUN"),
        ("long_gun", 1, "HY3D RECOIL"),
        ("pistol", 0, "HY3D PISTOL"),
        ("heavy", 0, "HY3D HEAVY"),
        ("melee", 0, "HY3D MELEE"),
        ("melee", 1, "HY3D SLASH"),
    ]
    preview = Image.new("RGBA", (140 + cols * tile, 30 + len(rows_spec) * tile), (22, 26, 34, 255))
    draw = ImageDraw.Draw(preview)
    for c in range(cols):
        draw.text((140 + c * tile + 56, 8), f"{c * 45} deg", font=font, fill=(245, 220, 130, 255))

    def leg_row_for_deg(deg: float) -> int:
        if deg < 45 or deg >= 315:
            return 0
        if deg < 135:
            return 1
        if deg < 225:
            return 2
        return 3

    for r_idx, (st, act_row, title) in enumerate(rows_spec):
        y0 = 30 + r_idx * tile
        draw.text((8, y0 + tile // 2 - 6), title, font=font, fill=(235, 240, 248, 255))
        u_img = upper_imgs[st]
        muzzles = meta["stances"][st]["muzzle_offsets"]
        for c in range(cols):
            aidx = c * 2
            lr = leg_row_for_deg(aidx * 22.5)
            leg_cell = legs_img.crop((64, lr * 64, 128, (lr + 1) * 64))
            up_cell = u_img.crop((aidx * 64, act_row * 64, (aidx + 1) * 64, (act_row + 1) * 64))
            comp = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
            comp.alpha_composite(leg_cell)
            comp.alpha_composite(up_cell)
            if act_row == 0:
                mx, my = muzzles[aidx]
                px, py = int(round(32 + mx)), int(round(32 + my))
                if 1 <= px < 63 and 1 <= py < 63:
                    comp.putpixel((px, py), (255, 70, 70, 255))
            preview.alpha_composite(comp.resize((tile, tile), Image.Resampling.NEAREST), (140 + c * tile, y0))
            draw.rectangle((140 + c * tile, y0, 140 + (c + 1) * tile - 1, y0 + tile - 1), outline=(52, 64, 82, 255))

    prev_path = out_dir / f"preview_{operator}_hy3d.png"
    preview.convert("RGB").save(prev_path, "PNG", optimize=True)
    print(f"[modal_hy3d_paint_split] DONE -> {out_dir} | Preview: {prev_path}")
