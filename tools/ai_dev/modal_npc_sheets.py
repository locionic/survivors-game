"""Modal.com serverless headless Blender 3D-to-16-bit Rescue NPC Sprite Sheet Generator.

Generates cohesive 4-direction 3-Band Toon + Cavity AO sprite sheets matching the
4 playable operators (`modal_split_operator.py`) and 8 zombies (`modal_zombie_sheets.py`):
  - vance (Dr. Vance): White lab coat, teal scrubs, red cross badge, glasses, med satchel
  - ash   (Ash):       Olive tactical vest, crimson headband, tan cargo pants, ammo pack
  - kuro  (Kuro):      Dark engineer jacket, amber welding goggles, hazard trim & tool pack
  - npc   (Fallback):  Civilian survival jacket, denim pants, field backpack

Atlas Layout (64x64 cell, 256x256 = 4 cols x 4 rows):
  Row 0: walk_right (4 frames, frame 1 = neutral)
  Row 1: walk_down  (4 frames)
  Row 2: walk_left  (4 frames)
  Row 3: walk_up    (4 frames)

Usage:
  modal run tools/ai_dev/modal_npc_sheets.py
  modal run tools/ai_dev/modal_npc_sheets.py --who vance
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

app = modal.App("z-survivor-npc-sheets")

blender_image = (
    modal.Image.debian_slim(python_version="3.11")
    .apt_install("blender", "libgl1", "libglib2.0-0", "libxi6", "libxrender1")
    .pip_install("pillow", "numpy")
)

NPC_SPECS: Dict[str, Dict[str, Any]] = {
    "vance": {
        "id": "vance",
        "tres_name": "survivor_vance_spriteframes.tres",
        "sheet_name": "custom_survivor_vance_sheet.png",
        "cell_size": 64,
        "ortho_scale": 1.98,
        "walk_fps": 8.5,
        "variant": "vance",
        "palette": {
            "skin":    ["#9C6A4E", "#D69C7A", "#F4C2A2", "#FFE0C8"],
            "hair":    ["#1A1E28", "#323A4A", "#566278"],
            "coat":    ["#7F8FA4", "#C8D5E6", "#EDF3FA", "#FFFFFF"],
            "shirt":   ["#11424A", "#1E7480", "#38A8B6", "#64D2DE"],
            "pants":   ["#1A2230", "#2E3B52", "#4B5D7A"],
            "accent":  ["#88161C", "#DC2626", "#FF6B6B"],
            "pack":    ["#4A2A1A", "#7C462A", "#B26B44"],
            "boot":    ["#141720", "#262C3B", "#40495E"],
            "visor":   ["#164E63", "#22D3EE", "#CFFAFE"],
        },
    },
    "ash": {
        "id": "ash",
        "tres_name": "survivor_ash_spriteframes.tres",
        "sheet_name": "custom_survivor_ash_sheet.png",
        "cell_size": 64,
        "ortho_scale": 1.98,
        "walk_fps": 8.5,
        "variant": "ash",
        "palette": {
            "skin":    ["#8C583D", "#C48362", "#E6AC8A", "#F8CBB0"],
            "hair":    ["#1A1412", "#352620", "#584036"],
            "coat":    ["#24331E", "#425E36", "#668A54", "#8CB378"],
            "shirt":   ["#2C2E2B", "#4C504A", "#70766E"],
            "pants":   ["#4A3B26", "#7E6644", "#AE9266", "#D0B488"],
            "accent":  ["#7C161C", "#C8222C", "#F85A64", "#FFA0A6"],
            "pack":    ["#2B3420", "#4A5A38", "#6E8256"],
            "boot":    ["#181512", "#302822", "#4E4136"],
            "visor":   ["#1C2028", "#343B48", "#586274"],
        },
    },
    "kuro": {
        "id": "kuro",
        "tres_name": "survivor_kuro_spriteframes.tres",
        "sheet_name": "custom_survivor_kuro_sheet.png",
        "cell_size": 64,
        "ortho_scale": 1.98,
        "walk_fps": 8.5,
        "variant": "kuro",
        "palette": {
            "skin":    ["#96664B", "#CE9675", "#EEBA98", "#FFD8BE"],
            "hair":    ["#12151C", "#242A38", "#3D465C"],
            "coat":    ["#1B2330", "#303F56", "#4E6382", "#728AA8"],
            "shirt":   ["#242934", "#3E4758", "#5E6B82"],
            "pants":   ["#161A24", "#272F40", "#3E4A62"],
            "accent":  ["#924E08", "#EAB308", "#FEF08A"],
            "pack":    ["#2B323E", "#4C586C", "#7888A0", "#A6B6CC"],
            "boot":    ["#14161D", "#272B36", "#424858"],
            "visor":   ["#9A3412", "#F59E0B", "#FEF3C7"],
        },
    },
    "npc": {
        "id": "npc",
        "tres_name": "survivor_npc_spriteframes.tres",
        "sheet_name": "custom_survivor_npc_sheet.png",
        "cell_size": 64,
        "ortho_scale": 1.98,
        "walk_fps": 8.5,
        "variant": "npc",
        "palette": {
            "skin":    ["#946348", "#CC9271", "#ECB896", "#FFD7BC"],
            "hair":    ["#221A14", "#443428", "#6E5542"],
            "coat":    ["#223246", "#3B5878", "#5E84AC", "#86AED4"],
            "shirt":   ["#3A3D44", "#646A76", "#949CAA"],
            "pants":   ["#1D283A", "#324564", "#4E6892"],
            "accent":  ["#884214", "#D97706", "#FCD34D"],
            "pack":    ["#3B2A1E", "#664834", "#946C50"],
            "boot":    ["#161414", "#2C2828", "#484242"],
            "visor":   ["#1C2028", "#343B48", "#586274"],
        },
    },
}


BLENDER_NPC_SCRIPT = r'''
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
spec = cfg["spec"]
variant = spec["variant"]
pal = spec["palette"]
os.makedirs(out_dir, exist_ok=True)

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

world = bpy.data.worlds.new("NPCWorld")
scene.world = world
world.use_nodes = True
bg = world.node_tree.nodes.get("Background")
if bg:
    bg.inputs[0].default_value = (0.0, 0.0, 0.0, 1.0)
    bg.inputs[1].default_value = 0.0

cell_size = int(spec["cell_size"])
render_res = cell_size * 2
scene.render.resolution_x = render_res
scene.render.resolution_y = render_res
scene.render.resolution_percentage = 100
scene.render.film_transparent = True
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"

cam_data = bpy.data.cameras.new("OrthoCam")
cam_data.type = "ORTHO"
cam_data.ortho_scale = float(spec["ortho_scale"])
cam_obj = bpy.data.objects.new("OrthoCam", cam_data)
scene.collection.objects.link(cam_obj)
scene.camera = cam_obj

cam_target = Vector((0.0, 0.0, 0.88))
cam_pitch_deg = 42.0
cam_dist = 6.0
cam_obj.location = (
    0.0,
    -cam_dist * math.cos(math.radians(cam_pitch_deg)),
    cam_target.z + cam_dist * math.sin(math.radians(cam_pitch_deg)),
)
cam_obj.rotation_euler = (cam_target - cam_obj.location).to_track_quat("-Z", "Y").to_euler()

KEY_DIR = Vector((-0.55, -0.58, 0.60)).normalized()
RIM_DIR = Vector((0.45, 0.65, 0.52)).normalized()


def srgb_ch_to_linear(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_to_linear_rgb(h: str):
    h = h.lstrip("#")
    return (
        srgb_ch_to_linear(int(h[0:2], 16) / 255.0),
        srgb_ch_to_linear(int(h[2:4], 16) / 255.0),
        srgb_ch_to_linear(int(h[4:6], 16) / 255.0),
    )


def make_toon_mat(name, hex_stops, ao_strength=0.36, emissive_boost=0.0, hi_pos=0.74, rim_thresh=0.78):
    shadow_lin = hex_to_linear_rgb(hex_stops[0])
    mid_lin = hex_to_linear_rgb(hex_stops[1])
    hi_lin = hex_to_linear_rgb(hex_stops[2])
    rim_lin = hex_to_linear_rgb(hex_stops[3]) if len(hex_stops) >= 4 else None
    crease_lin = (shadow_lin[0] * 0.52, shadow_lin[1] * 0.55, shadow_lin[2] * 0.65)

    m = bpy.data.materials.new(name=name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    emit = nt.nodes.new("ShaderNodeEmission")
    emit.inputs["Strength"].default_value = 1.0 + emissive_boost

    geom = nt.nodes.new("ShaderNodeNewGeometry")
    dot_key = nt.nodes.new("ShaderNodeVectorMath")
    dot_key.operation = "DOT_PRODUCT"
    dot_key.inputs[1].default_value = tuple(KEY_DIR)
    nt.links.new(geom.outputs["Normal"], dot_key.inputs[0])

    map_r = nt.nodes.new("ShaderNodeMapRange")
    map_r.inputs["From Min"].default_value = -0.35
    map_r.inputs["From Max"].default_value = 0.85
    map_r.clamp = True
    nt.links.new(dot_key.outputs["Value"], map_r.inputs["Value"])

    shade_sock = map_r.outputs["Result"]
    ao_remap_sock = None
    if ao_strength > 0.0:
        ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
        ao.samples = 12
        ao.only_local = False
        ao.inputs["Distance"].default_value = 0.24
        ao_remap = nt.nodes.new("ShaderNodeMapRange")
        ao_remap.inputs["From Min"].default_value = 0.32
        ao_remap.inputs["From Max"].default_value = 0.90
        ao_remap.clamp = True
        nt.links.new(ao.outputs["AO"], ao_remap.inputs["Value"])
        ao_remap_sock = ao_remap.outputs["Result"]

        ao_inv = nt.nodes.new("ShaderNodeMath")
        ao_inv.operation = "SUBTRACT"
        ao_inv.inputs[0].default_value = 1.0
        nt.links.new(ao_remap_sock, ao_inv.inputs[1])

        ao_push = nt.nodes.new("ShaderNodeMath")
        ao_push.operation = "MULTIPLY"
        ao_push.inputs[1].default_value = ao_strength
        nt.links.new(ao_inv.outputs["Value"], ao_push.inputs[0])

        sub_ao = nt.nodes.new("ShaderNodeMath")
        sub_ao.operation = "SUBTRACT"
        sub_ao.use_clamp = True
        nt.links.new(shade_sock, sub_ao.inputs[0])
        nt.links.new(ao_push.outputs["Value"], sub_ao.inputs[1])
        shade_sock = sub_ao.outputs["Value"]

    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "CONSTANT"
    e0 = ramp.color_ramp.elements[0]
    e0.position = 0.0
    e0.color = (*(crease_lin if ao_strength > 0.0 else shadow_lin), 1.0)
    e1 = ramp.color_ramp.elements[1]
    e1.position = 0.14 if ao_strength > 0.0 else 0.01
    e1.color = (*shadow_lin, 1.0)
    e2 = ramp.color_ramp.elements.new(0.40)
    e2.color = (*mid_lin, 1.0)
    e3 = ramp.color_ramp.elements.new(hi_pos)
    e3.color = (*hi_lin, 1.0)
    nt.links.new(shade_sock, ramp.inputs["Fac"])

    color_out = ramp.outputs["Color"]
    if rim_lin is not None:
        dot_rim = nt.nodes.new("ShaderNodeVectorMath")
        dot_rim.operation = "DOT_PRODUCT"
        dot_rim.inputs[1].default_value = tuple(RIM_DIR)
        nt.links.new(geom.outputs["Normal"], dot_rim.inputs[0])

        rim_gt = nt.nodes.new("ShaderNodeMath")
        rim_gt.operation = "GREATER_THAN"
        rim_gt.inputs[1].default_value = rim_thresh
        nt.links.new(dot_rim.outputs["Value"], rim_gt.inputs[0])
        rim_mask_sock = rim_gt.outputs["Value"]

        if ao_remap_sock is not None:
            ao_open = nt.nodes.new("ShaderNodeMath")
            ao_open.operation = "GREATER_THAN"
            ao_open.inputs[1].default_value = 0.55
            nt.links.new(ao_remap_sock, ao_open.inputs[0])
            rim_mul = nt.nodes.new("ShaderNodeMath")
            rim_mul.operation = "MULTIPLY"
            nt.links.new(rim_mask_sock, rim_mul.inputs[0])
            nt.links.new(ao_open.outputs["Value"], rim_mul.inputs[1])
            rim_mask_sock = rim_mul.outputs["Value"]

        mix_rim = nt.nodes.new("ShaderNodeMixRGB")
        mix_rim.blend_type = "MIX"
        mix_rim.inputs["Color2"].default_value = (*rim_lin, 1.0)
        nt.links.new(rim_mask_sock, mix_rim.inputs["Fac"])
        nt.links.new(color_out, mix_rim.inputs["Color1"])
        color_out = mix_rim.outputs["Color"]

    nt.links.new(color_out, emit.inputs["Color"])
    nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    return m


MATS = {
    "skin":   make_toon_mat("skin",   pal["skin"],   ao_strength=0.30),
    "hair":   make_toon_mat("hair",   pal["hair"],   ao_strength=0.32),
    "coat":   make_toon_mat("coat",   pal["coat"],   ao_strength=0.38),
    "shirt":  make_toon_mat("shirt",  pal["shirt"],  ao_strength=0.36),
    "pants":  make_toon_mat("pants",  pal["pants"],  ao_strength=0.36),
    "accent": make_toon_mat("accent", pal["accent"], ao_strength=0.18, emissive_boost=0.06),
    "pack":   make_toon_mat("pack",   pal["pack"],   ao_strength=0.36),
    "boot":   make_toon_mat("boot",   pal["boot"],   ao_strength=0.34),
    "visor":  make_toon_mat("visor",  pal["visor"],  ao_strength=0.0, emissive_boost=0.22 if variant in ("kuro", "vance") else 0.0, hi_pos=0.66),
}


def add_rounded_box(name, parent, loc, dims, mat, rot=(0.0, 0.0, 0.0), bevel_w=0.03):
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
    if parent:
        obj.parent = parent
    return obj


def add_cyl(name, parent, loc, radius, depth, mat, rot=(0.0, 0.0, 0.0), verts=12):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.rotation_euler = Euler(rot, "XYZ")
    obj.data.materials.append(mat)
    if parent:
        obj.parent = parent
    return obj


def add_sphere(name, parent, loc, radii, mat, segs=14, rings=10):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = radii
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(mat)
    if parent:
        obj.parent = parent
    return obj


char_root = bpy.data.objects.new("CharRoot", None)
scene.collection.objects.link(char_root)

body_pivot = bpy.data.objects.new("BodyPivot", None)
scene.collection.objects.link(body_pivot)
body_pivot.parent = char_root

# Pelvis & legs (exact same height & proportions as operators/zombies)
add_rounded_box("pelvis", body_pivot, (0.0, 0.0, 0.68), (0.44, 0.28, 0.18), MATS["pants"], bevel_w=0.04)
leg_pivots = {}
for side, sx in (("L", 1.0), ("R", -1.0)):
    hip = bpy.data.objects.new(f"hip_{side}", None)
    hip.location = (0.145 * sx, 0.0, 0.64)
    scene.collection.objects.link(hip)
    hip.parent = body_pivot

    add_cyl(f"thigh_{side}", hip, (0.0, 0.0, -0.14), 0.105, 0.30, MATS["pants"])
    knee = bpy.data.objects.new(f"knee_{side}", None)
    knee.location = (0.0, 0.0, -0.28)
    scene.collection.objects.link(knee)
    knee.parent = hip

    add_cyl(f"shin_{side}", knee, (0.0, 0.0, -0.13), 0.09, 0.26, MATS["pants"])
    add_rounded_box(f"boot_{side}", knee, (0.0, -0.05, -0.28), (0.16, 0.26, 0.14), MATS["boot"], bevel_w=0.025)
    leg_pivots[side] = (hip, knee)

upper_root = bpy.data.objects.new("UpperRoot", None)
upper_root.location = (0.0, 0.0, 0.72)
scene.collection.objects.link(upper_root)
upper_root.parent = body_pivot

# Torso
add_rounded_box("torso_core", upper_root, (0.0, 0.0, 0.24), (0.48, 0.29, 0.44), MATS["coat"], bevel_w=0.05)

if variant == "vance":
    # Teal scrubs V-front + white lab coat skirt + red cross chest patch + med satchel on back
    add_rounded_box("scrubs_front", upper_root, (0.0, -0.125, 0.27), (0.18, 0.08, 0.34), MATS["shirt"], bevel_w=0.02)
    add_rounded_box("coat_skirt", upper_root, (0.0, 0.02, -0.04), (0.46, 0.29, 0.22), MATS["coat"], bevel_w=0.03)
    add_rounded_box("cross_h", upper_root, (0.14, -0.155, 0.31), (0.11, 0.04, 0.04), MATS["accent"], bevel_w=0.008)
    add_rounded_box("cross_v", upper_root, (0.14, -0.155, 0.31), (0.04, 0.04, 0.11), MATS["accent"], bevel_w=0.008)
    # Med satchel on back
    add_rounded_box("med_pack", upper_root, (0.0, 0.21, 0.22), (0.34, 0.18, 0.30), MATS["pack"], bevel_w=0.03)
    add_rounded_box("pack_cross_h", upper_root, (0.0, 0.305, 0.22), (0.12, 0.03, 0.04), MATS["coat"], bevel_w=0.006)
    add_rounded_box("pack_cross_v", upper_root, (0.0, 0.305, 0.22), (0.04, 0.03, 0.12), MATS["coat"], bevel_w=0.006)
elif variant == "ash":
    # Olive tactical plate vest + chest ammo pouches + red scarf/collar + ammo rucksack
    add_rounded_box("tac_vest", upper_root, (0.0, -0.01, 0.25), (0.52, 0.34, 0.38), MATS["coat"], bevel_w=0.04)
    add_rounded_box("pouch_L", upper_root, (0.13, -0.18, 0.18), (0.12, 0.08, 0.14), MATS["pants"], bevel_w=0.015)
    add_rounded_box("pouch_R", upper_root, (-0.13, -0.18, 0.18), (0.12, 0.08, 0.14), MATS["pants"], bevel_w=0.015)
    add_rounded_box("bandana_collar", upper_root, (0.0, -0.06, 0.44), (0.32, 0.24, 0.09), MATS["accent"], bevel_w=0.02)
    add_rounded_box("ammo_pack", upper_root, (0.0, 0.22, 0.24), (0.36, 0.20, 0.34), MATS["pack"], bevel_w=0.035)
    add_rounded_box("pack_strap", upper_root, (0.0, 0.32, 0.26), (0.30, 0.04, 0.06), MATS["pants"], bevel_w=0.01)
elif variant == "kuro":
    # Engineer jacket + hazard-yellow shoulder stripes + utility belt + steel tool pack
    add_rounded_box("hazard_L", upper_root, (0.20, 0.0, 0.44), (0.14, 0.28, 0.06), MATS["accent"], bevel_w=0.01)
    add_rounded_box("hazard_R", upper_root, (-0.20, 0.0, 0.44), (0.14, 0.28, 0.06), MATS["accent"], bevel_w=0.01)
    add_rounded_box("chest_badge", upper_root, (0.0, -0.155, 0.24), (0.34, 0.05, 0.06), MATS["accent"], bevel_w=0.01)
    add_rounded_box("tool_pack", upper_root, (0.0, 0.22, 0.24), (0.38, 0.20, 0.36), MATS["pack"], bevel_w=0.03)
    add_cyl("tool_can", upper_root, (0.15, 0.24, 0.43), 0.055, 0.18, MATS["accent"])
else:
    # Generic civilian survivor
    add_rounded_box("shirt_front", upper_root, (0.0, -0.13, 0.26), (0.18, 0.07, 0.32), MATS["shirt"], bevel_w=0.02)
    add_rounded_box("field_pack", upper_root, (0.0, 0.21, 0.23), (0.34, 0.18, 0.32), MATS["pack"], bevel_w=0.03)

# Head
head_root = bpy.data.objects.new("HeadRoot", None)
head_root.location = (0.0, -0.02, 0.56)
scene.collection.objects.link(head_root)
head_root.parent = upper_root

add_sphere("head", head_root, (0.0, 0.0, 0.14), (0.22, 0.22, 0.23), MATS["skin"])
add_sphere("hair_cap", head_root, (0.0, 0.03, 0.20), (0.235, 0.235, 0.20), MATS["hair"])

if variant == "vance":
    # Glasses + neat clinical side hair
    add_rounded_box("glasses_L", head_root, (0.085, -0.21, 0.15), (0.11, 0.05, 0.08), MATS["visor"], bevel_w=0.012)
    add_rounded_box("glasses_R", head_root, (-0.085, -0.21, 0.15), (0.11, 0.05, 0.08), MATS["visor"], bevel_w=0.012)
    add_rounded_box("glasses_bridge", head_root, (0.0, -0.215, 0.155), (0.07, 0.03, 0.025), MATS["hair"], bevel_w=0.005)
elif variant == "ash":
    # Crimson tactical headband + rear tails + dark eyes
    add_rounded_box("headband", head_root, (0.0, 0.0, 0.24), (0.47, 0.47, 0.095), MATS["accent"], bevel_w=0.025)
    add_rounded_box("band_tail", head_root, (0.06, 0.24, 0.16), (0.09, 0.07, 0.18), MATS["accent"], rot=(0.28, 0.0, 0.15), bevel_w=0.015)
    add_sphere("eye_L", head_root, (0.08, -0.205, 0.14), (0.035, 0.03, 0.035), MATS["visor"])
    add_sphere("eye_R", head_root, (-0.08, -0.205, 0.14), (0.035, 0.03, 0.035), MATS["visor"])
elif variant == "kuro":
    # Amber welding goggles pushed onto brow/eyes
    add_rounded_box("goggle_strap", head_root, (0.0, 0.0, 0.21), (0.46, 0.46, 0.08), MATS["boot"], bevel_w=0.02)
    add_cyl("goggle_L", head_root, (0.09, -0.21, 0.21), 0.075, 0.07, MATS["visor"], rot=(math.radians(90.0), 0.0, 0.0))
    add_cyl("goggle_R", head_root, (-0.09, -0.21, 0.21), 0.075, 0.07, MATS["visor"], rot=(math.radians(90.0), 0.0, 0.0))
else:
    add_sphere("eye_L", head_root, (0.08, -0.205, 0.14), (0.035, 0.03, 0.035), MATS["visor"])
    add_sphere("eye_R", head_root, (-0.08, -0.205, 0.14), (0.035, 0.03, 0.035), MATS["visor"])

# Natural civilian/ally swinging arms at sides
arm_pivots = {}
for side, sx in (("L", 1.0), ("R", -1.0)):
    sh = bpy.data.objects.new(f"sh_{side}", None)
    sh.location = (0.31 * sx, 0.0, 0.38)
    scene.collection.objects.link(sh)
    sh.parent = upper_root

    sleeve_mat = MATS["coat"] if variant != "ash" else MATS["shirt"]
    add_cyl(f"uarm_{side}", sh, (0.0, 0.0, -0.14), 0.088, 0.28, sleeve_mat)
    add_cyl(f"farm_{side}", sh, (0.0, -0.04, -0.34), 0.078, 0.22, MATS["skin"], rot=(math.radians(18.0), 0.0, 0.0))
    add_sphere(f"hand_{side}", sh, (0.0, -0.08, -0.45), (0.075, 0.075, 0.075), MATS["skin"])
    arm_pivots[side] = sh


def set_walk_pose(yaw_deg: float, walk_phase: float):
    char_root.rotation_euler = Euler((0.0, 0.0, math.radians(yaw_deg)), "XYZ")
    char_root.location = (0.0, 0.0, 0.0)
    swing = math.sin(walk_phase)
    bob = abs(swing) * 0.035
    body_pivot.location = (0.0, 0.0, bob)
    upper_root.rotation_euler = Euler((math.radians(5.0), 0.0, -swing * math.radians(7.0)), "XYZ")

    hip_L, knee_L = leg_pivots["L"]
    hip_R, knee_R = leg_pivots["R"]
    hip_L.rotation_euler = Euler((swing * math.radians(32.0), 0.0, 0.0), "XYZ")
    hip_R.rotation_euler = Euler((-swing * math.radians(32.0), 0.0, 0.0), "XYZ")
    knee_L.rotation_euler = Euler((max(0.0, -swing) * math.radians(26.0), 0.0, 0.0), "XYZ")
    knee_R.rotation_euler = Euler((max(0.0, swing) * math.radians(26.0), 0.0, 0.0), "XYZ")

    arm_pivots["L"].rotation_euler = Euler((-swing * math.radians(24.0), 0.0, 0.0), "XYZ")
    arm_pivots["R"].rotation_euler = Euler((swing * math.radians(24.0), 0.0, 0.0), "XYZ")


DIRS = [("right", 90.0), ("down", 0.0), ("left", -90.0), ("up", 180.0)]
WALK_PHASES = [0.65 * math.pi, 0.0, -0.65 * math.pi, math.pi]

for d_name, yaw in DIRS:
    for f_i, wp in enumerate(WALK_PHASES):
        set_walk_pose(yaw, wp)
        scene.render.filepath = os.path.join(out_dir, f"walk_{d_name}_{f_i}.png")
        bpy.ops.render.render(write_still=True)

print("NPC_BLENDER_OK", variant)
'''


def _postprocess_pixel_frame(im_bytes: bytes, cell_size: int) -> bytes:
    import numpy as np
    from PIL import Image

    im = Image.open(io.BytesIO(im_bytes)).convert("RGBA")
    small = im.resize((cell_size, cell_size), Image.Resampling.NEAREST)
    arr = np.array(small, dtype=np.uint8)
    alpha = arr[:, :, 3] > 80

    padded = np.pad(alpha, 1, mode="constant", constant_values=False)
    dilated = padded[:-2, 1:-1] | padded[2:, 1:-1] | padded[1:-1, :-2] | padded[1:-1, 2:]
    outline_mask = dilated & (~alpha)
    out = arr.copy()
    out[~alpha] = (0, 0, 0, 0)
    out[alpha, 3] = 255
    out[outline_mask] = (17, 19, 24, 255)

    buf = io.BytesIO()
    Image.fromarray(out, "RGBA").save(buf, format="PNG")
    return buf.getvalue()


@app.function(image=blender_image, cpu=4.0, timeout=240)
def render_npc_sheet(spec: Dict[str, Any]) -> Dict[str, Any]:
    from PIL import Image

    cell_size = int(spec["cell_size"])
    dirs = ["right", "down", "left", "up"]
    sheet = Image.new("RGBA", (cell_size * 4, cell_size * 4), (0, 0, 0, 0))

    with tempfile.TemporaryDirectory() as tmp:
        script_path = Path(tmp) / "render_npc.py"
        render_out = Path(tmp) / "frames"
        script_path.write_text(BLENDER_NPC_SCRIPT, encoding="utf-8")
        cfg = json.dumps({"out_dir": str(render_out), "spec": spec})
        proc = subprocess.run(
            ["blender", "-b", "--python-exit-code", "1", "--python", str(script_path), "--", cfg],
            capture_output=True,
            text=True,
        )
        if proc.returncode != 0:
            raise RuntimeError(f"Blender failed for {spec['id']} (rc={proc.returncode}):\n{proc.stderr[-1500:]}")
        print(proc.stdout[-240:])

        for r_i, d_name in enumerate(dirs):
            for c_i in range(4):
                raw = (render_out / f"walk_{d_name}_{c_i}.png").read_bytes()
                fr = Image.open(io.BytesIO(_postprocess_pixel_frame(raw, cell_size))).convert("RGBA")
                sheet.paste(fr, (c_i * cell_size, r_i * cell_size), fr)

    buf = io.BytesIO()
    sheet.save(buf, format="PNG")
    return {"id": spec["id"], "sheet_png": buf.getvalue()}


def _build_spriteframes_tres(spec: Dict[str, Any]) -> str:
    cell = int(spec["cell_size"])
    sheet_path = f"res://assets/textures/custom/{spec['sheet_name']}"
    walk_fps = float(spec["walk_fps"])
    dirs = ["right", "down", "left", "up"]

    subresources: List[str] = []
    anims: List[str] = []

    for r_i, d_name in enumerate(dirs):
        fids = []
        for c_i in range(4):
            fid = f"walk_{d_name}_{c_i}"
            subresources.append(
                f'[sub_resource type="AtlasTexture" id="{fid}"]\n'
                f'atlas = ExtResource("1")\n'
                f'region = Rect2({c_i * cell}, {r_i * cell}, {cell}, {cell})'
            )
            fids.append(fid)
        entries = ", ".join(
            f'{{\n"duration": 1.0,\n"texture": SubResource("{fid}")\n}}'
            for fid in fids
        )
        anims.append(
            f'{{\n"frames": [{entries}],\n"loop": true,\n'
            f'"name": &"walk_{d_name}",\n"speed": {walk_fps}\n}}'
        )

    load_steps = 2 + len(subresources)
    return "\n".join([
        f'[gd_resource type="SpriteFrames" load_steps={load_steps} format=3]',
        "",
        f'[ext_resource type="Texture2D" path="{sheet_path}" id="1"]',
        "",
        "\n\n".join(subresources),
        "",
        "[resource]",
        "animations = [" + ", ".join(anims) + "]",
        "",
    ])


@app.local_entrypoint()
def main(who: str = "all", install: bool = True) -> None:
    from PIL import Image, ImageDraw, ImageFont

    if who == "all":
        who_list = list(NPC_SPECS.keys())
    elif who in NPC_SPECS:
        who_list = [who]
    else:
        raise ValueError(f"Unknown NPC '{who}'. Choose from ['all'] + {list(NPC_SPECS.keys())}")

    specs = [NPC_SPECS[k] for k in who_list]
    results = list(render_npc_sheet.map(specs))

    out_dir = Path("tools/ai_dev/out/modal_npcs")
    out_dir.mkdir(parents=True, exist_ok=True)
    install_dir = Path("assets/textures/custom")
    install_dir.mkdir(parents=True, exist_ok=True)

    street_path = Path("assets/textures/street_tile.png")
    day_tile = (
        Image.open(street_path).convert("RGB").crop((0, 0, 64, 64))
        if street_path.is_file()
        else Image.new("RGB", (64, 64), (36, 42, 52))
    )

    tile = 192
    preview = Image.new("RGBA", (140 + 4 * tile, 34 + len(results) * tile), (18, 22, 30, 255))
    draw = ImageDraw.Draw(preview)
    font = ImageFont.load_default()
    for c_i, lbl in enumerate(["WALK RIGHT", "WALK DOWN", "WALK LEFT", "WALK UP"]):
        draw.text((140 + c_i * tile + 48, 10), lbl, font=font, fill=(240, 220, 140, 255))

    for r_i, res in enumerate(results):
        nid = res["id"]
        spec = NPC_SPECS[nid]
        cell = int(spec["cell_size"])
        png_bytes = res["sheet_png"]

        (out_dir / spec["sheet_name"]).write_bytes(png_bytes)
        tres_text = _build_spriteframes_tres(spec)
        (out_dir / spec["tres_name"]).write_text(tres_text, encoding="utf-8")

        if install:
            (install_dir / spec["sheet_name"]).write_bytes(png_bytes)
            (install_dir / spec["tres_name"]).write_text(tres_text, encoding="utf-8")

        img = Image.open(io.BytesIO(png_bytes)).convert("RGBA")
        y0 = 34 + r_i * tile
        draw.text((12, y0 + tile // 2 - 8), f"{nid.upper()}\n(64x64)", font=font, fill=(226, 234, 246, 255))
        for d_i in range(4):
            x0 = 140 + d_i * tile
            bg = day_tile.resize((tile, tile), Image.Resampling.NEAREST).convert("RGBA")
            preview.paste(bg, (x0, y0))
            crop = img.crop((0, d_i * cell, cell, (d_i + 1) * cell))
            preview.alpha_composite(crop.resize((tile, tile), Image.Resampling.NEAREST), (x0, y0))
        print(f"[{nid}] saved {spec['sheet_name']} + {spec['tres_name']} ({len(png_bytes)} bytes)")

    preview_path = out_dir / "preview_all_npcs_4x.png"
    preview.save(preview_path, format="PNG")
    print("Preview saved:", preview_path)
