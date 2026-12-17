"""Modal.com serverless headless Blender 3D-to-16-bit Split-Rig Operator Generator (Approach A).

Generates two pixel-aligned 64x64 sprite layers per operator:
  1. Legs sheet (4 dirs x 4 walk frames = 256x256): pelvis/legs/kneepads/boots.
  2. Armed Upper-Body sheets (4 weapon stances x 16 aim angles x 2 action frames = 1024x128 each):
     torso, head/helmet, real 3D arms + gloved hands gripping real 3D weapons with true 3D occlusion.
  3. Metadata JSON with exact camera-projected 64x64 muzzle-tip coordinates for every stance & angle.

Usage:
  modal run tools/ai_dev/modal_split_operator.py --operator swat
  modal run tools/ai_dev/modal_split_operator.py --operator all
"""
from __future__ import annotations

import io
import json
import math
import os
import subprocess
import tempfile
from pathlib import Path
from typing import Any, Dict, List, Tuple

import modal

app = modal.App("z-survivor-split-operator")

blender_image = (
    modal.Image.debian_slim(python_version="3.11")
    .apt_install("blender", "libgl1", "libglib2.0-0", "libxi6", "libxrender1")
    .pip_install("pillow", "numpy")
)

# Hue-shifted 3-band 16-bit sRGB palettes per operator:
#   key: (shadow_hex, mid_hex, hi_hex[, rim_hex])
# Converted via IEC sRGB->linear inside Blender so ColorRamp + Emission output exact target
# luminances on Sector 7 Day (luma ~36.5) & Night (luma ~14.0) asphalt without pastel washout.
OPERATOR_SPECS: Dict[str, Dict[str, Any]] = {
    "swat": {
        "id": "swat",
        "sprite_id": "survivor",
        "palette": {
            "primary":      ["#15203E", "#264278", "#4268A8", "#6898D4"],  # Tactical cobalt-navy fatigues
            "primary_dark": ["#0E162C", "#1B2E56", "#314D82", "#4E76B2"],  # Deep navy shins / backpack / forearms
            "armor":        ["#121622", "#232B3E", "#3B4862", "#5B7296"],  # Matte ballistic vest & belt
            "armor_hi":     ["#1D2434", "#37445C", "#5B6E8C", "#829EC2"],  # Vest plates / pouches / pauldrons / NVG
            "helmet":       ["#14203A", "#263E6C", "#44669E", "#6A98CC"],  # SWAT ballistic helmet shell
            "accent":       ["#0D9BB0", "#22DCF0", "#B4FCFF"],             # Glowing cyan tactical visor
            "skin":         ["#10131C", "#1E2330", "#323A4E"],             # Balaclava mask
            "glove":        ["#12151C", "#242934", "#3E4656"],             # Tactical gloves
            "boot":         ["#0F1118", "#1E222E", "#363D4E"],             # Combat boots
            "gun_metal":    ["#36404F", "#647488", "#9AAAB8", "#C8D6E6"],  # Brushed steel receiver / barrel (~135 luma)
            "gun_dark":     ["#222732", "#424C5E", "#6B788E"],             # Grip / barrel shroud / under-tube
            "gun_wood":     ["#5C2E18", "#9C562C", "#D4884E", "#EDA86C"],  # Warm walnut stock / pump foregrip
            "gun_accent":   ["#9C5810", "#E89A24", "#FFE066"],             # Amber sight / badge / buckle
            "blade":        ["#5C6C80", "#9EB0C6", "#DCE8F6", "#FFFFFF"],  # Steel melee blade
        },
        "headgear": "swat_helmet",
        "has_backpack": True,
    },
    "scout": {
        "id": "scout",
        "sprite_id": "ranger",
        "palette": {
            "primary":      ["#1E2D1C", "#385232", "#5A7D4E", "#82AA70"],  # Olive-drab recon fatigues
            "primary_dark": ["#142014", "#263A24", "#3F5C3A", "#5E8254"],  # Deep forest shins / pack
            "armor":        ["#2E2218", "#56402C", "#826444", "#A6865E"],  # Saddle-brown chest rig & belt
            "armor_hi":     ["#463A26", "#786644", "#AC9668", "#D2BC8C"],  # Khaki pouches / kneepads / straps
            "helmet":       ["#1A281A", "#324A2E", "#527248", "#789E68"],  # Forest recon hood
            "accent":       ["#B06E12", "#F2B428", "#FFF08A"],             # Amber recon goggles
            "skin":         ["#6E4632", "#B47E5E", "#E4B08C"],             # Face skin tone
            "glove":        ["#1A1614", "#322B26", "#524840"],             # Brown tactical gloves
            "boot":         ["#181412", "#2E2620", "#4C4036"],             # Field boots
            "gun_metal":    ["#36404F", "#647488", "#9AAAB8", "#C8D6E6"],  # Brushed steel receiver / barrel (~135 luma)
            "gun_dark":     ["#222732", "#424C5E", "#6B788E"],             # Grip / shroud
            "gun_wood":     ["#5C2E18", "#9C562C", "#D4884E", "#EDA86C"],  # Walnut rifle furniture
            "gun_accent":   ["#14843E", "#2ED86C", "#9CFFB8"],             # Emerald recon optic / laser
            "blade":        ["#5C6C80", "#9EB0C6", "#DCE8F6", "#FFFFFF"],  # Steel combat knife
        },
        "headgear": "recon_hood",
        "has_backpack": True,
    },
    "pyro": {
        "id": "pyro",
        "sprite_id": "pyro",
        "palette": {
            "primary":      ["#2A1A18", "#50322C", "#7A5044", "#A47260"],  # Flame-retardant russet suit
            "primary_dark": ["#191416", "#30262A", "#4E4046", "#726068"],  # Soot charcoal shins / pack
            "armor":        ["#1A181C", "#322E36", "#524C58", "#767080"],  # Dark steel hazard vest
            "armor_hi":     ["#7C2E10", "#D85A1A", "#FF923C", "#FFBC6E"],  # High-vis burnt-orange plates / filters
            "helmet":       ["#1B1A20", "#34323C", "#565464", "#7C7A90"],  # Charcoal gas-mask helmet
            "accent":       ["#C4480A", "#FF881E", "#FFE678"],             # Glowing molten-amber mask visor
            "skin":         ["#121218", "#24242E", "#3C3C4A"],             # Sealed gas-mask hood
            "glove":        ["#221614", "#422A24", "#6A463C"],             # Heavy heat-proof gloves
            "boot":         ["#141214", "#282428", "#443E44"],             # Insulated boots
            "gun_metal":    ["#384150", "#66768A", "#9CACC0", "#CAD8E8"],  # Brushed steel nozzle / barrel (~135 luma)
            "gun_dark":     ["#242730", "#444B5C", "#6D778C"],             # Grip / shroud
            "gun_wood":     ["#6A1C14", "#BC3424", "#F06448", "#FF967A"],  # Crimson fuel canister / heat guard
            "gun_accent":   ["#A46610", "#F4B022", "#FFF078"],             # Hazard yellow-amber band / sight
            "blade":        ["#5C6C80", "#9EB0C6", "#DCE8F6", "#FFFFFF"],  # Steel fire-axe / blade
        },
        "headgear": "gas_mask",
        "has_backpack": True,
    },
    "medic": {
        "id": "medic",
        "sprite_id": "knight",
        "palette": {
            "primary":      ["#506278", "#8EA4BC", "#C6D6E6", "#EAF4FC"],  # Crisp ice-slate paramedic fatigues
            "primary_dark": ["#324258", "#5A708A", "#88A0BC", "#B2CAE2"],  # Cool slate-blue pants / pack
            "armor":        ["#103A44", "#1E6874", "#3898A6", "#64C4D0"],  # Deep surgical-teal trauma vest
            "armor_hi":     ["#74181E", "#CC2E34", "#F66064", "#FF9698"],  # Bold crimson medic cross & pouches
            "helmet":       ["#687A90", "#ACBECD", "#E0ECF6", "#FFFFFF"],  # White paramedic helmet
            "accent":       ["#129AB0", "#28DCE8", "#BAFDFF"],             # Glowing aqua visor
            "skin":         ["#744E3A", "#BC886A", "#EAB896"],             # Face skin tone
            "glove":        ["#144C58", "#288898", "#54C0CE"],             # Surgical-teal nitrile gloves
            "boot":         ["#121620", "#262E40", "#445068"],             # Tactical boots
            "gun_metal":    ["#181E28", "#2E3848", "#4E5C72", "#7E90AA"],  # Dark anodized gunmetal (high contrast vs white suit)
            "gun_dark":     ["#141820", "#262D3A", "#424C5E"],             # Matte grip / shroud
            "gun_wood":     ["#3E1E12", "#6E381E", "#9A5630", "#B87046"],  # Deep walnut stock / foregrip
            "gun_accent":   ["#881A20", "#E4363C", "#FF8084"],             # Crimson medic optic / trim
            "blade":        ["#5C6C80", "#9EB0C6", "#DCE8F6", "#FFFFFF"],  # Steel blade
        },
        "headgear": "medic_helmet",
        "has_backpack": True,
    },
}

BLENDER_SPLIT_SCRIPT = r'''
import json
import math
import os
import sys
import bpy
import bmesh
from mathutils import Euler, Matrix, Vector
from bpy_extras.object_utils import world_to_camera_view

argv = sys.argv
args = argv[argv.index("--") + 1:] if "--" in argv else []
cfg = json.loads(args[0])
out_dir = cfg["out_dir"]
task_mode = cfg["mode"]          # "legs" or "upper"
stance = cfg.get("stance", "long_gun")
spec = cfg["spec"]
pal = spec["palette"]
headgear = spec.get("headgear", "swat_helmet")

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

# Crisp 1-sample Cycles CPU setup for deterministic 3-Band Toon + Cavity AO:
# Pure Emission shaders need 0 light bounces and 1 camera sample (zero edge blur);
# ShaderNodeAmbientOcclusion traces its own hemisphere rays per shading evaluation.
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 1
scene.cycles.use_adaptive_sampling = False
scene.cycles.use_denoising = False
scene.cycles.seed = 0
scene.cycles.use_animated_seed = False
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

# Render at 128x128 -> downscale 2x NEAREST to 64x64 with crisp 1px outline
scene.render.resolution_x = 128
scene.render.resolution_y = 128
scene.render.resolution_percentage = 100
scene.render.film_transparent = True
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"

# Fixed 3/4 top-down orthographic camera (matches existing 64x64 3/4 character framing:
# feet at ~y=57, head top at ~y=6 in 64x64 cell, ~50px tall hero with zero barrel clipping)
cam_data = bpy.data.cameras.new("OrthoCam")
cam_data.type = "ORTHO"
cam_data.ortho_scale = 1.98
cam_obj = bpy.data.objects.new("OrthoCam", cam_data)
scene.collection.objects.link(cam_obj)
scene.camera = cam_obj

# Camera looks from -Y/+Z toward character center (0, 0, 0.86) at 42 deg pitch
cam_target = Vector((0.0, 0.0, 0.86))
cam_pitch_deg = 42.0
cam_dist = 6.0
cam_obj.location = (
    0.0,
    -cam_dist * math.cos(math.radians(cam_pitch_deg)),
    cam_target.z + cam_dist * math.sin(math.radians(cam_pitch_deg)),
)
direction = cam_target - cam_obj.location
cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

# Fixed world-space 16-bit key & rim directions (consistent across all 16 aim angles)
KEY_DIR = Vector((-0.55, -0.58, 0.60)).normalized()
RIM_DIR = Vector((0.45, 0.65, 0.52)).normalized()


def srgb_ch_to_linear(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_to_linear_rgb(h: str):
    h = h.lstrip("#")
    r = srgb_ch_to_linear(int(h[0:2], 16) / 255.0)
    g = srgb_ch_to_linear(int(h[2:4], 16) / 255.0)
    b = srgb_ch_to_linear(int(h[4:6], 16) / 255.0)
    return (r, g, b)


def make_toon_mat(
    name: str,
    hex_stops,
    ao_strength: float = 0.40,
    emissive_boost: float = 0.0,
    hi_pos: float = 0.74,
    rim_thresh: float = 0.78,
):
    shadow_lin = hex_to_linear_rgb(hex_stops[0])
    mid_lin = hex_to_linear_rgb(hex_stops[1])
    hi_lin = hex_to_linear_rgb(hex_stops[2])
    rim_lin = hex_to_linear_rgb(hex_stops[3]) if len(hex_stops) >= 4 else None
    # Subtle deep-crease stop (cool-tinted darker shadow for crisp 16-bit seam separation)
    crease_lin = (shadow_lin[0] * 0.50, shadow_lin[1] * 0.54, shadow_lin[2] * 0.64)

    m = bpy.data.materials.new(name=name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    emit = nt.nodes.new("ShaderNodeEmission")
    emit.inputs["Strength"].default_value = 1.0 + emissive_boost

    geom = nt.nodes.new("ShaderNodeNewGeometry")

    # N dot KEY_DIR -> [0, 1]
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
        # Contact/cavity Ambient Occlusion pulls crevices cleanly down across cel bands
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

    # Crisp CONSTANT cel ramp (crease -> shadow -> mid -> highlight)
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

        # Suppress rim highlights inside occluded crevices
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


MAT_TUNING = {
    "accent":     {"ao_strength": 0.0,  "emissive_boost": 0.12, "hi_pos": 0.72, "rim_thresh": 0.80},
    "gun_accent": {"ao_strength": 0.15, "emissive_boost": 0.04, "hi_pos": 0.70, "rim_thresh": 0.78},
    "gun_metal":  {"ao_strength": 0.32, "emissive_boost": 0.0,  "hi_pos": 0.70, "rim_thresh": 0.75},
    "blade":      {"ao_strength": 0.20, "emissive_boost": 0.0,  "hi_pos": 0.62, "rim_thresh": 0.70},
    "gun_wood":   {"ao_strength": 0.34, "emissive_boost": 0.0,  "hi_pos": 0.72, "rim_thresh": 0.76},
}

MATS = {
    k: make_toon_mat(k, v, **MAT_TUNING.get(k, {}))
    for k, v in pal.items()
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

def add_cyl(name, parent, loc, radius, depth, mat, rot=(0.0, 0.0, 0.0), verts=14):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.rotation_euler = Euler(rot, "XYZ")
    obj.data.materials.append(mat)
    if parent:
        obj.parent = parent
    return obj


def add_sphere(name, parent, loc, radii, mat, segs=16, rings=12):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = radii
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(mat)
    if parent:
        obj.parent = parent
    return obj


def add_limb_segment(name, parent, p0, p1, radius, mat):
    v0 = Vector(p0)
    v1 = Vector(p1)
    diff = v1 - v0
    length = max(0.01, diff.length)
    mid = (v0 + v1) * 0.5
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=radius, depth=length, location=mid)
    obj = bpy.context.active_object
    obj.name = name
    obj.rotation_euler = diff.to_track_quat("Z", "Y").to_euler()
    obj.data.materials.append(mat)
    if parent:
        obj.parent = parent
    # Joint sphere at start & end for seamless silhouette
    add_sphere(name + "_j0", parent, p0, (radius * 1.02, radius * 1.02, radius * 1.02), mat, segs=10, rings=8)
    return obj


# Character Root (rotated around Z for yaw; forward = -Y at yaw=0)
char_root = bpy.data.objects.new("CharRoot", None)
scene.collection.objects.link(char_root)

# Stylized 16-bit chibi-tactical proportions (total height ~1.64m):
#   feet: z=0.00..0.14
#   shins: z=0.14..0.40
#   thighs: z=0.40..0.68
#   pelvis/belt: z=0.64..0.80
#   torso/vest: z=0.72..1.18
#   head/helmet: z=1.18..1.64

def build_legs(parent):
    legs_root = bpy.data.objects.new("LegsRoot", None)
    scene.collection.objects.link(legs_root)
    legs_root.parent = parent

    # Pelvis / waist base
    add_rounded_box("pelvis", legs_root, (0.0, 0.0, 0.68), (0.44, 0.28, 0.18), MATS["primary_dark"], bevel_w=0.04)

    pivots = {}
    for side, sx in (("L", 1.0), ("R", -1.0)):
        hip = bpy.data.objects.new(f"hip_{side}", None)
        hip.location = (0.145 * sx, 0.0, 0.64)
        scene.collection.objects.link(hip)
        hip.parent = legs_root

        # Thigh + kneepad
        add_cyl(f"thigh_{side}", hip, (0.0, 0.0, -0.14), 0.11, 0.30, MATS["primary"])
        add_rounded_box(f"knee_{side}", hip, (0.0, -0.10, -0.27), (0.145, 0.075, 0.12), MATS["armor"], bevel_w=0.02)

        knee = bpy.data.objects.new(f"knee_piv_{side}", None)
        knee.location = (0.0, 0.0, -0.28)
        scene.collection.objects.link(knee)
        knee.parent = hip

        # Shin + chunky combat boot + contrasting sole
        add_cyl(f"shin_{side}", knee, (0.0, 0.0, -0.13), 0.098, 0.26, MATS["primary_dark"])
        add_rounded_box(f"boot_{side}", knee, (0.0, -0.06, -0.28), (0.17, 0.28, 0.16), MATS["boot"], bevel_w=0.03)
        add_rounded_box(f"boot_sole_{side}", knee, (0.0, -0.065, -0.342), (0.18, 0.29, 0.035), MATS["armor"], bevel_w=0.008)
        pivots[side] = (hip, knee)

    return legs_root, pivots


def build_weapon_and_arms(parent, stance_name):
    """Build real 3D weapon + 2 articulated 3D arms whose gloved hands physically grip the weapon."""
    weapon_root = bpy.data.objects.new("WeaponMount", None)
    scene.collection.objects.link(weapon_root)
    weapon_root.parent = parent

    muzzle = bpy.data.objects.new("MuzzleTip", None)
    scene.collection.objects.link(muzzle)
    muzzle.parent = weapon_root

    # Character faces -Y at yaw=0. Right side = -X, Left side = +X.
    # Shoulders in torso-local coords:
    sh_R = Vector((-0.27, 0.02, 1.06))
    sh_L = Vector((0.27, 0.02, 1.06))

    arms_holder = bpy.data.objects.new("ArmsHolder", None)
    scene.collection.objects.link(arms_holder)
    arms_holder.parent = parent

    def build_arm(side_tag, sh, elbow, hand):
        add_sphere(f"pauldron_{side_tag}", arms_holder, sh, (0.125, 0.125, 0.115), MATS["armor"])
        add_limb_segment(f"uarm_{side_tag}", arms_holder, sh, elbow, 0.078, MATS["primary"])
        add_limb_segment(f"farm_{side_tag}", arms_holder, elbow, hand, 0.068, MATS["primary_dark"])
        # Gloved fist gripping weapon
        add_sphere(f"glove_{side_tag}", arms_holder, hand, (0.078, 0.078, 0.072), MATS["glove"], segs=12, rings=10)

    if stance_name == "pistol":
        # Two-hand tactical Weaver/Isosceles stance holding heavy tactical sidearm pointing toward -Y
        weapon_root.location = (-0.06, -0.44, 0.96)
        # Pistol receiver + slide + grip + barrel + sight
        add_rounded_box("pistol_slide", weapon_root, (0.0, -0.08, 0.04), (0.085, 0.34, 0.095), MATS["gun_metal"], bevel_w=0.015)
        add_rounded_box("pistol_frame", weapon_root, (0.0, -0.06, -0.01), (0.075, 0.28, 0.06), MATS["gun_dark"], bevel_w=0.01)
        add_rounded_box("pistol_grip", weapon_root, (0.0, 0.06, -0.09), (0.075, 0.11, 0.16), MATS["gun_dark"], rot=(math.radians(14), 0, 0), bevel_w=0.015)
        add_rounded_box("pistol_sight", weapon_root, (0.0, -0.22, 0.095), (0.035, 0.04, 0.03), MATS["gun_accent"], bevel_w=0.005)
        muzzle.location = (0.0, -0.27, 0.04)

        hand_R = Vector((-0.07, -0.37, 0.90))
        hand_L = Vector((0.02, -0.38, 0.89))
        elb_R = Vector((-0.26, -0.18, 0.92))
        elb_L = Vector((0.24, -0.20, 0.91))
        build_arm("R", sh_R, elb_R, hand_R)
        build_arm("L", sh_L, elb_L, hand_L)

    elif stance_name == "long_gun":
        # Tactical pump shotgun / assault carbine shouldered on right, forward hand on pump/foregrip
        weapon_root.location = (-0.11, -0.28, 0.94)
        # Stock tucked into right shoulder (+Y)
        add_rounded_box("gun_stock", weapon_root, (0.0, 0.24, -0.03), (0.08, 0.28, 0.12), MATS["gun_wood"], bevel_w=0.015)
        # Receiver body
        add_rounded_box("gun_recv", weapon_root, (0.0, -0.04, 0.02), (0.095, 0.34, 0.12), MATS["gun_metal"], bevel_w=0.015)
        # Pistol grip / trigger guard
        add_rounded_box("gun_grip", weapon_root, (0.0, 0.06, -0.09), (0.07, 0.09, 0.14), MATS["gun_dark"], rot=(math.radians(16), 0, 0), bevel_w=0.012)
        # Barrel + under-tube (compact so 0/180 deg never clips 64x64 cell)
        add_cyl("gun_barrel", weapon_root, (0.0, -0.36, 0.055), 0.038, 0.40, MATS["gun_metal"], rot=(math.radians(90), 0, 0))
        add_cyl("gun_tube", weapon_root, (0.0, -0.31, 0.00), 0.032, 0.32, MATS["gun_dark"], rot=(math.radians(90), 0, 0))
        # Pump foregrip (contrasting wood/tan so it reads clearly at 64x64)
        add_rounded_box("gun_foregrip", weapon_root, (0.0, -0.28, -0.015), (0.10, 0.21, 0.095), MATS["gun_wood"], bevel_w=0.018)
        # Iron sight / rail accent
        add_rounded_box("gun_optic", weapon_root, (0.0, -0.05, 0.10), (0.065, 0.14, 0.055), MATS["gun_accent"], bevel_w=0.01)
        muzzle.location = (0.0, -0.58, 0.055)

        # Right hand on trigger grip, Left hand firmly wrapped under pump foregrip
        hand_R = Vector((-0.12, -0.22, 0.87))
        hand_L = Vector((-0.07, -0.54, 0.90))
        elb_R = Vector((-0.30, -0.06, 0.89))
        elb_L = Vector((0.20, -0.28, 0.88))
        build_arm("R", sh_R, elb_R, hand_R)
        build_arm("L", sh_L, elb_L, hand_L)

    elif stance_name == "heavy":
        # Heavy underslung flamer / rocket launcher with canister & wide muzzle
        weapon_root.location = (-0.12, -0.24, 0.90)
        add_cyl("heavy_tube", weapon_root, (0.0, -0.16, 0.04), 0.095, 0.68, MATS["gun_metal"], rot=(math.radians(90), 0, 0))
        add_cyl("heavy_nozzle", weapon_root, (0.0, -0.52, 0.04), 0.115, 0.14, MATS["gun_dark"], rot=(math.radians(90), 0, 0))
        add_rounded_box("heavy_band", weapon_root, (0.0, -0.32, 0.04), (0.20, 0.12, 0.20), MATS["gun_accent"], bevel_w=0.02)
        add_cyl("heavy_tank", weapon_root, (0.0, -0.14, -0.11), 0.072, 0.32, MATS["gun_wood"], rot=(math.radians(90), 0, 0))
        muzzle.location = (0.0, -0.60, 0.04)

        hand_R = Vector((-0.14, -0.12, 0.86))
        hand_L = Vector((-0.04, -0.44, 0.84))
        elb_R = Vector((-0.32, 0.02, 0.88))
        elb_L = Vector((0.20, -0.24, 0.86))
        build_arm("R", sh_R, elb_R, hand_R)
        build_arm("L", sh_L, elb_L, hand_L)

    else:  # melee
        # Unarmed melee combat guard (frame 0) -> torso-driven slash follow-through (frame 1).
        # The equipped per-weapon 2D pixel sprite (baton/knife/machete/fire_axe) attaches in-engine
        # at the 3D-projected right hand_grip coordinate so every melee weapon looks distinct & anchored.
        hand_R = Vector((-0.27, -0.22, 0.98))
        hand_L = Vector((0.24, -0.26, 0.96))
        elb_R = Vector((-0.34, 0.02, 0.94))
        elb_L = Vector((0.30, -0.06, 0.93))
        build_arm("R", sh_R, elb_R, hand_R)
        build_arm("L", sh_L, elb_L, hand_L)

        weapon_root.parent = arms_holder
        weapon_root.location = hand_R
        muzzle.location = (0.02, -0.26, 0.14)

    return weapon_root, arms_holder, muzzle


def build_upper_body(parent, stance_name):
    upper_root = bpy.data.objects.new("UpperRoot", None)
    scene.collection.objects.link(upper_root)
    upper_root.parent = parent

    # Waist tactical belt (overlaps legs slightly so split seam looks like a solid belt)
    add_rounded_box("belt", upper_root, (0.0, 0.0, 0.72), (0.48, 0.32, 0.11), MATS["armor"], bevel_w=0.02)
    add_rounded_box("buckle", upper_root, (0.0, -0.16, 0.72), (0.12, 0.05, 0.09), MATS["gun_accent"], bevel_w=0.01)

    # Torso + sculpted ballistic vest
    add_rounded_box("torso_core", upper_root, (0.0, 0.0, 0.95), (0.48, 0.30, 0.42), MATS["primary"], bevel_w=0.06)
    add_rounded_box("vest_plate", upper_root, (0.0, -0.01, 0.96), (0.52, 0.34, 0.36), MATS["armor"], bevel_w=0.05)
    # Chest mag pouches (left & right front) + badge + tactical collar
    add_rounded_box("pouch_L", upper_root, (0.125, -0.182, 0.88), (0.13, 0.08, 0.14), MATS["armor_hi"], bevel_w=0.018)
    add_rounded_box("pouch_R", upper_root, (-0.125, -0.182, 0.88), (0.13, 0.08, 0.14), MATS["armor_hi"], bevel_w=0.018)
    add_rounded_box("chest_badge", upper_root, (0.11, -0.182, 1.05), (0.13, 0.04, 0.065), MATS["gun_accent"], bevel_w=0.008)
    add_rounded_box("collar", upper_root, (0.0, 0.0, 1.15), (0.34, 0.26, 0.08), MATS["armor"], bevel_w=0.02)
    # Rear tactical backpack + lower pouch
    if spec.get("has_backpack", True):
        add_rounded_box("backpack", upper_root, (0.0, 0.21, 0.97), (0.34, 0.16, 0.34), MATS["primary_dark"], bevel_w=0.04)
        add_rounded_box("pack_strap", upper_root, (0.0, 0.29, 1.04), (0.28, 0.04, 0.065), MATS["armor_hi"], bevel_w=0.01)
        add_rounded_box("pack_pouch", upper_root, (0.0, 0.295, 0.90), (0.24, 0.055, 0.14), MATS["armor"], bevel_w=0.015)

    # Head (stylized chibi-tactical sphere + headgear)
    add_sphere("head_base", upper_root, (0.0, 0.0, 1.34), (0.21, 0.21, 0.22), MATS["skin"], segs=18, rings=14)
    if headgear == "swat_helmet":
        # Rounded tactical ballistic helmet dome + rim + glowing cyan tactical visor + NVG + ear comms
        add_sphere("helmet_dome", upper_root, (0.0, 0.02, 1.43), (0.255, 0.265, 0.21), MATS["helmet"], segs=18, rings=14)
        add_rounded_box("helmet_brim", upper_root, (0.0, -0.13, 1.42), (0.44, 0.18, 0.07), MATS["helmet"], bevel_w=0.02)
        add_rounded_box("visor_glow", upper_root, (0.0, -0.19, 1.34), (0.35, 0.095, 0.11), MATS["accent"], bevel_w=0.025)
        add_rounded_box("nvg_mount", upper_root, (0.0, -0.22, 1.50), (0.13, 0.10, 0.08), MATS["armor_hi"], bevel_w=0.018)
        add_cyl("ear_comm_L", upper_root, (0.24, 0.01, 1.35), 0.055, 0.05, MATS["armor_hi"], rot=(0, math.radians(90), 0))
        add_cyl("ear_comm_R", upper_root, (-0.24, 0.01, 1.35), 0.055, 0.05, MATS["armor_hi"], rot=(0, math.radians(90), 0))
    elif headgear == "recon_hood":
        add_sphere("hood_dome", upper_root, (0.0, 0.03, 1.41), (0.26, 0.27, 0.23), MATS["helmet"], segs=18, rings=14)
        add_rounded_box("goggles", upper_root, (0.0, -0.19, 1.38), (0.33, 0.085, 0.095), MATS["accent"], bevel_w=0.02)
    elif headgear == "gas_mask":
        add_sphere("helmet_dome", upper_root, (0.0, 0.02, 1.42), (0.25, 0.26, 0.21), MATS["helmet"], segs=18, rings=14)
        add_rounded_box("visor_glow", upper_root, (0.0, -0.19, 1.36), (0.34, 0.095, 0.105), MATS["accent"], bevel_w=0.025)
        add_cyl("respirator_L", upper_root, (0.11, -0.20, 1.24), 0.065, 0.09, MATS["armor_hi"], rot=(math.radians(90), 0, 0))
        add_cyl("respirator_R", upper_root, (-0.11, -0.20, 1.24), 0.065, 0.09, MATS["armor_hi"], rot=(math.radians(90), 0, 0))
    else:
        add_sphere("helmet_dome", upper_root, (0.0, 0.02, 1.43), (0.25, 0.26, 0.21), MATS["helmet"], segs=18, rings=14)
        add_rounded_box("med_cross_h", upper_root, (0.0, -0.23, 1.48), (0.14, 0.04, 0.045), MATS["armor_hi"], bevel_w=0.005)
        add_rounded_box("med_cross_v", upper_root, (0.0, -0.23, 1.48), (0.045, 0.04, 0.14), MATS["armor_hi"], bevel_w=0.005)
        add_rounded_box("visor_glow", upper_root, (0.0, -0.19, 1.34), (0.33, 0.085, 0.10), MATS["accent"], bevel_w=0.02)

    weapon_root, arms_holder, muzzle = build_weapon_and_arms(upper_root, stance_name)
    return upper_root, weapon_root, arms_holder, muzzle

os.makedirs(out_dir, exist_ok=True)
meta_out = {}

if task_mode == "legs":
    legs_root, pivots = build_legs(char_root)
    # 4 cardinal directions in Godot order: right(0), down(90), left(180), up(270)
    dir_yaws = [("right", 90.0), ("down", 0.0), ("left", -90.0), ("up", 180.0)]
    # 4 walk frames (frame 1 = neutral passing/idle)
    strides = [
        (0.58, 0.18, -0.52, 0.38, 0.02),   # F0: Right forward, Left back
        (0.06, 0.02, -0.06, 0.02, 0.00),   # F1: Neutral stance (also used for idle)
        (-0.52, 0.38, 0.58, 0.18, 0.02),   # F2: Left forward, Right back
        (-0.06, 0.02, 0.06, 0.02, 0.00),   # F3: Passing B
    ]
    for d_name, yaw_deg in dir_yaws:
        char_root.rotation_euler = Euler((0.0, 0.0, math.radians(yaw_deg)), "XYZ")
        for fi, (l_hip, l_kn, r_hip, r_kn, bob_z) in enumerate(strides):
            legs_root.location = (0.0, 0.0, bob_z)
            pivots["L"][0].rotation_euler = Euler((l_hip, 0.0, 0.0), "XYZ")
            pivots["L"][1].rotation_euler = Euler((-l_kn, 0.0, 0.0), "XYZ")
            pivots["R"][0].rotation_euler = Euler((r_hip, 0.0, 0.0), "XYZ")
            pivots["R"][1].rotation_euler = Euler((-r_kn, 0.0, 0.0), "XYZ")
            bpy.context.view_layer.update()
            scene.render.filepath = os.path.join(out_dir, f"legs_{d_name}_{fi:02d}.png")
            bpy.ops.render.render(write_still=True)
else:
    upper_root, weapon_root, arms_holder, muzzle = build_upper_body(char_root, stance)
    base_wpn_loc = weapon_root.location.copy()
    base_wpn_rot = weapon_root.rotation_euler.copy()
    base_arms_loc = arms_holder.location.copy()
    base_arms_rot = arms_holder.rotation_euler.copy()

    muzzle_pixels = []
    hand_pixels_idle = []
    hand_pixels_action = []
    for angle_idx in range(16):
        godot_deg = angle_idx * 22.5
        yaw_deg = 90.0 - godot_deg
        char_root.rotation_euler = Euler((0.0, 0.0, math.radians(yaw_deg)), "XYZ")

        for act_f in (0, 1):
            # Frame 0 = ready aim, Frame 1 = recoil kickback (firearms) or follow-through slash (melee)
            if act_f == 0:
                upper_root.rotation_euler = Euler((0.0, 0.0, 0.0), "XYZ")
                weapon_root.location = base_wpn_loc
                weapon_root.rotation_euler = base_wpn_rot
                arms_holder.location = base_arms_loc
                arms_holder.rotation_euler = base_arms_rot
            else:
                if stance == "melee":
                    upper_root.rotation_euler = Euler((math.radians(8.0), 0.0, math.radians(32.0)), "XYZ")
                    weapon_root.location = base_wpn_loc
                    weapon_root.rotation_euler = base_wpn_rot
                    arms_holder.location = Vector((0.04, -0.06, -0.02))
                    arms_holder.rotation_euler = Euler((math.radians(-6.0), 0.0, math.radians(38.0)), "XYZ")
                else:
                    kick = 0.09 if stance in ("long_gun", "heavy") else 0.06
                    upper_root.rotation_euler = Euler((math.radians(-5.0), 0.0, 0.0), "XYZ")
                    weapon_root.location = base_wpn_loc + Vector((0.0, kick, 0.03))
                    weapon_root.rotation_euler = Euler((math.radians(10.0), 0.0, 0.0), "XYZ")
                    arms_holder.location = base_arms_loc + Vector((0.0, kick * 0.75, 0.02))
                    arms_holder.rotation_euler = Euler((0.0, 0.0, 0.0), "XYZ")

            bpy.context.view_layer.update()
            if act_f == 0:
                # Project exact 3D MuzzleTip into 64x64 sprite coordinates (origin at center (32, 32))
                co_ndc = world_to_camera_view(scene, cam_obj, muzzle.matrix_world.translation)
                px_x = round(co_ndc.x * 64.0 - 32.0, 2)
                px_y = round((1.0 - co_ndc.y) * 64.0 - 32.0, 2)
                muzzle_pixels.append([px_x, px_y])
            if stance == "melee":
                co_hand = world_to_camera_view(scene, cam_obj, weapon_root.matrix_world.translation)
                hx = round(co_hand.x * 64.0 - 32.0, 2)
                hy = round((1.0 - co_hand.y) * 64.0 - 32.0, 2)
                if act_f == 0:
                    hand_pixels_idle.append([hx, hy])
                else:
                    hand_pixels_action.append([hx, hy])

            scene.render.filepath = os.path.join(out_dir, f"upper_{stance}_{angle_idx:02d}_{act_f}.png")
            bpy.ops.render.render(write_still=True)

    meta_out["muzzle_offsets"] = muzzle_pixels
    if stance == "melee":
        meta_out["hand_offsets_idle"] = hand_pixels_idle
        meta_out["hand_offsets_action"] = hand_pixels_action
    with open(os.path.join(out_dir, f"meta_{stance}.json"), "w", encoding="utf-8") as mf:
        json.dump(meta_out, mf)

print("SPLIT_BLENDER_OK", task_mode, stance)
'''


def _postprocess_pixel_frame(im_bytes: bytes, cell_size: int = 64) -> bytes:
    """Downscale 128->64 NEAREST preserving exact 3-band cel palette colors + 1px #111318 outline."""
    import numpy as np
    from PIL import Image

    im = Image.open(io.BytesIO(im_bytes)).convert("RGBA")
    small = im.resize((cell_size, cell_size), Image.Resampling.NEAREST)
    arr = np.array(small, dtype=np.uint8)
    alpha = arr[:, :, 3] > 80

    # 4-neighbor dilation for crisp 1px #111318 outline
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
    out[outline_mask] = (17, 19, 24, 255)  # #111318 matching project palette

    buf = io.BytesIO()
    Image.fromarray(out, "RGBA").save(buf, format="PNG")
    return buf.getvalue()


@app.function(image=blender_image, cpu=4.0, timeout=300)
def render_split_part(spec: Dict[str, Any], mode: str, stance: str = "long_gun", cell_size: int = 64) -> Dict[str, Any]:
    from PIL import Image

    with tempfile.TemporaryDirectory() as tmp:
        script_path = Path(tmp) / "render_split.py"
        render_out = Path(tmp) / "frames"
        script_path.write_text(BLENDER_SPLIT_SCRIPT, encoding="utf-8")
        cfg = json.dumps({"out_dir": str(render_out), "mode": mode, "stance": stance, "spec": spec})
        proc = subprocess.run(
            ["blender", "-b", "--python-exit-code", "1", "--python", str(script_path), "--", cfg],
            capture_output=True,
            text=True,
        )
        if proc.returncode != 0:
            raise RuntimeError(
                f"Blender failed (rc={proc.returncode}):\nSTDOUT:\n{proc.stdout[-1500:]}\nSTDERR:\n{proc.stderr[-1500:]}"
            )
        print(proc.stdout[-300:])
        if mode == "legs":
            # 4 cols (walk frames) x 4 rows (right, down, left, up) = 256x256
            dirs = ["right", "down", "left", "up"]
            sheet = Image.new("RGBA", (cell_size * 4, cell_size * 4), (0, 0, 0, 0))
            for r, d_name in enumerate(dirs):
                for c in range(4):
                    raw = (render_out / f"legs_{d_name}_{c:02d}.png").read_bytes()
                    fr = Image.open(io.BytesIO(_postprocess_pixel_frame(raw, cell_size))).convert("RGBA")
                    sheet.paste(fr, (c * cell_size, r * cell_size), fr)
            buf = io.BytesIO()
            sheet.save(buf, format="PNG")
            return {"operator": spec["id"], "mode": "legs", "sheet_png": buf.getvalue(), "dirs": dirs}
        else:
            # 16 cols (0..337.5 deg by 22.5) x 2 rows (0=ready, 1=action/recoil) = 1024x128
            sheet = Image.new("RGBA", (cell_size * 16, cell_size * 2), (0, 0, 0, 0))
            for c in range(16):
                for r in range(2):
                    raw = (render_out / f"upper_{stance}_{c:02d}_{r}.png").read_bytes()
                    fr = Image.open(io.BytesIO(_postprocess_pixel_frame(raw, cell_size))).convert("RGBA")
                    sheet.paste(fr, (c * cell_size, r * cell_size), fr)
            buf = io.BytesIO()
            sheet.save(buf, format="PNG")
            meta = json.loads((render_out / f"meta_{stance}.json").read_text(encoding="utf-8"))
            ret = {
                "operator": spec["id"],
                "mode": "upper",
                "stance": stance,
                "sheet_png": buf.getvalue(),
                "muzzle_offsets": meta["muzzle_offsets"],
            }
            if "hand_offsets_idle" in meta:
                ret["hand_offsets_idle"] = meta["hand_offsets_idle"]
                ret["hand_offsets_action"] = meta["hand_offsets_action"]
            return ret


def _audit_operator_sheet(legs_img, upper_long_gun_img) -> Dict[str, Any]:
    """Compute objective 64x64 pixel readability metrics over Sector 7 Night asphalt (luma ~14)."""
    import numpy as np
    from PIL import Image

    def comp_frame(angle_idx: int, leg_row: int) -> np.ndarray:
        leg_cell = legs_img.crop((64, leg_row * 64, 128, (leg_row + 1) * 64))
        up_cell = upper_long_gun_img.crop((angle_idx * 64, 0, (angle_idx + 1) * 64, 64))
        c = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
        c.alpha_composite(leg_cell)
        c.alpha_composite(up_cell)
        return np.array(c, dtype=np.uint8)

    f0 = comp_frame(0, 0)    # 0 deg right
    f90 = comp_frame(4, 1)   # 90 deg front

    def luma_of(slice_rgba: np.ndarray) -> float:
        m = (slice_rgba[:, :, 3] > 120) & ~(
            (slice_rgba[:, :, 0] == 17) & (slice_rgba[:, :, 1] == 19) & (slice_rgba[:, :, 2] == 24)
        )
        rgb = slice_rgba[m, :3].astype(np.float32)
        if len(rgb) == 0:
            return 0.0
        return float((0.299 * rgb[:, 0] + 0.587 * rgb[:, 1] + 0.114 * rgb[:, 2]).mean())

    wpn_luma = luma_of(f0[:, 40:61, :])
    torso_luma = luma_of(f0[:, 22:39, :])
    body_luma = luma_of(f90)

    non_out = (f90[:, :, 3] > 120) & ~(
        (f90[:, :, 0] == 17) & (f90[:, :, 1] == 19) & (f90[:, :, 2] == 24)
    )
    uniq_colors = int(len(np.unique(f90[non_out, :3].reshape(-1, 3), axis=0))) if non_out.any() else 0

    return {
        "body_luma": round(body_luma, 1),
        "torso_luma": round(torso_luma, 1),
        "wpn_luma": round(wpn_luma, 1),
        "wpn_torso_sep": round(abs(wpn_luma - torso_luma), 1),
        "wpn_night_contrast": round(wpn_luma - 14.0, 1),
        "uniq_colors_front": uniq_colors,
    }


def _load_sector7_tiles():
    import numpy as np
    from PIL import Image

    street_path = Path("assets/textures/street_tile.png")
    if street_path.is_file():
        street = Image.open(street_path).convert("RGB")
        day_tile = street.crop((0, 0, 64, 64))
        night_arr = (np.array(day_tile, dtype=np.float32) * np.array([0.32, 0.38, 0.52])).clip(0, 255).astype(np.uint8)
        night_tile = Image.fromarray(night_arr, "RGB")
        return day_tile, night_tile
    return Image.new("RGB", (64, 64), (32, 37, 45)), Image.new("RGB", (64, 64), (10, 14, 23))


@app.local_entrypoint()
def main(operator: str = "swat", install: bool = True, only_stance: str = "") -> None:
    from PIL import Image, ImageDraw, ImageFont

    if operator == "all":
        op_list = list(OPERATOR_SPECS.keys())
    elif operator in OPERATOR_SPECS:
        op_list = [operator]
    else:
        raise ValueError(f"Unknown operator '{operator}'. Choose from: ['all'] + {list(OPERATOR_SPECS.keys())}")

    all_stances = ["pistol", "long_gun", "heavy", "melee"]
    if only_stance:
        if only_stance not in all_stances:
            raise ValueError(f"Unknown stance '{only_stance}'. Choose from: {all_stances}")
        stances = [only_stance]
    else:
        stances = all_stances

    # Launch Blender CPU jobs in parallel
    handles = []
    for op in op_list:
        sp = OPERATOR_SPECS[op]
        if not only_stance:
            handles.append(render_split_part.spawn(sp, "legs", "legs", 64))
        for st in stances:
            handles.append(render_split_part.spawn(sp, "upper", st, 64))
    all_results = [h.get() for h in handles]

    by_op: Dict[str, List[Dict[str, Any]]] = {op: [] for op in op_list}
    for res in all_results:
        by_op[res["operator"]].append(res)

    install_dir = Path("assets/textures/custom")
    install_dir.mkdir(parents=True, exist_ok=True)
    day_tile, night_tile = _load_sector7_tiles()
    font = ImageFont.load_default()

    # Map angle deg -> closest leg row (0=right, 1=down, 2=left, 3=up)
    def leg_row_for_deg(deg: float) -> int:
        if deg < 45 or deg >= 315:
            return 0
        if deg < 135:
            return 1
        if deg < 225:
            return 2
        return 3

    summary_rows: List[Tuple[str, Image.Image, Image.Image, Dict[str, Any]]] = []

    for op in op_list:
        spec = OPERATOR_SPECS[op]
        out_dir = Path(f"tools/ai_dev/out/modal_split_{op}")
        out_dir.mkdir(parents=True, exist_ok=True)

        meta_fname = f"rig_{op}_meta.json"
        if only_stance and (install_dir / meta_fname).is_file():
            meta = json.loads((install_dir / meta_fname).read_text(encoding="utf-8"))
        else:
            meta = {
                "operator": op,
                "sprite_id": spec["sprite_id"],
                "shader": "blender_3band_toon_cavity_ao",
                "cell_size": 64,
                "angles": 16,
                "angle_step_deg": 22.5,
                "leg_dirs": ["right", "down", "left", "up"],
                "stances": {},
            }

        legs_img = None
        upper_imgs: Dict[str, Image.Image] = {}

        for res in by_op[op]:
            if res["mode"] == "legs":
                fname = f"rig_{op}_legs.png"
                (out_dir / fname).write_bytes(res["sheet_png"])
                if install:
                    (install_dir / fname).write_bytes(res["sheet_png"])
                legs_img = Image.open(io.BytesIO(res["sheet_png"])).convert("RGBA")
            else:
                st = res["stance"]
                fname = f"rig_{op}_upper_{st}.png"
                (out_dir / fname).write_bytes(res["sheet_png"])
                if install:
                    (install_dir / fname).write_bytes(res["sheet_png"])
                upper_imgs[st] = Image.open(io.BytesIO(res["sheet_png"])).convert("RGBA")
                st_meta: Dict[str, Any] = {
                    "sheet": f"res://assets/textures/custom/{fname}",
                    "muzzle_offsets": res["muzzle_offsets"],
                }
                if "hand_offsets_idle" in res:
                    st_meta["hand_offsets_idle"] = res["hand_offsets_idle"]
                    st_meta["hand_offsets_action"] = res["hand_offsets_action"]
                meta["stances"][st] = st_meta

        meta_text = json.dumps(meta, indent=2)
        (out_dir / meta_fname).write_text(meta_text, encoding="utf-8")
        if install:
            (install_dir / meta_fname).write_text(meta_text, encoding="utf-8")

        if only_stance:
            print(f"[modal_split_operator] DONE partial operator={op} stance={only_stance} (installed={install})")
            continue

        qa = _audit_operator_sheet(legs_img, upper_imgs["long_gun"])
        summary_rows.append((op, legs_img, upper_imgs["long_gun"], qa))

        # Build crisp 3x composited preview sheet over real Sector 7 Day & Night asphalt
        scale = 3
        tile = 64 * scale
        cols = 8  # 0, 45, 90, 135, 180, 225, 270, 315 deg
        rows_spec = [
            ("long_gun", 0, "LONG GUN (Ready)", "day"),
            ("long_gun", 1, "LONG GUN (Night)", "night"),
            ("pistol", 0, "PISTOL (Ready)", "day"),
            ("heavy", 0, "HEAVY (Ready)", "night"),
            ("melee", 0, "MELEE (Guard)", "day"),
            ("melee", 1, "MELEE (Slash)", "day"),
        ]
        sheet_w = 160 + cols * tile
        sheet_h = 30 + len(rows_spec) * tile
        preview = Image.new("RGBA", (sheet_w, sheet_h), (18, 22, 30, 255))
        draw = ImageDraw.Draw(preview)

        for c in range(cols):
            deg = c * 45
            draw.text((160 + c * tile + 60, 8), f"{deg} deg", font=font, fill=(240, 220, 140, 255))

        for r_idx, (st, act_row, title, tod) in enumerate(rows_spec):
            y0 = 30 + r_idx * tile
            draw.text((8, y0 + tile // 2 - 6), title, font=font, fill=(230, 238, 248, 255))
            u_img = upper_imgs[st]
            muzzles = meta["stances"][st]["muzzle_offsets"]
            bg_src = day_tile if tod == "day" else night_tile
            for c in range(cols):
                angle_idx = c * 2
                deg = angle_idx * 22.5
                lr = leg_row_for_deg(deg)
                leg_cell = legs_img.crop((64, lr * 64, 128, (lr + 1) * 64))
                up_cell = u_img.crop((angle_idx * 64, act_row * 64, (angle_idx + 1) * 64, (act_row + 1) * 64))
                comp = bg_src.convert("RGBA")
                comp.alpha_composite(leg_cell)
                comp.alpha_composite(up_cell)
                if act_row == 0:
                    mx, my = muzzles[angle_idx]
                    px, py = int(round(32 + mx)), int(round(32 + my))
                    if 1 <= px < 63 and 1 <= py < 63:
                        comp.putpixel((px, py), (255, 70, 70, 255))
                        comp.putpixel((px + 1, py), (255, 220, 90, 255))
                scaled = comp.resize((tile, tile), Image.Resampling.NEAREST)
                preview.alpha_composite(scaled, (160 + c * tile, y0))
                draw.rectangle((160 + c * tile, y0, 160 + (c + 1) * tile - 1, y0 + tile - 1), outline=(54, 66, 84, 255))

        prev_path = out_dir / f"preview_{op}_split.png"
        preview.convert("RGB").save(prev_path, "PNG", optimize=True)
        print(f"[modal_split_operator] DONE operator={op} -> {out_dir} (installed={install}) | QA={json.dumps(qa)}")
        print(f"[modal_split_operator] Preview: {prev_path}")

    if len(summary_rows) > 1:
        # Build 4x lineup sheet comparing all rendered operators over Sector 7 Day & Night
        zoom = 4
        tile_z = 64 * zoom
        info_w = 230
        col_specs = [
            (0, 0, "day", "0 deg RIGHT (Day)"),
            (4, 1, "day", "90 deg FRONT (Day)"),
            (8, 2, "night", "180 deg LEFT (Night)"),
            (12, 3, "day", "270 deg BACK (Day)"),
        ]
        lineup = Image.new("RGB", (info_w + len(col_specs) * tile_z, 32 + len(summary_rows) * tile_z), (14, 18, 26))
        draw = ImageDraw.Draw(lineup)
        draw.text((12, 10), "OPERATOR / 3-BAND TOON QA", font=font, fill=(245, 220, 120))
        for ci, (_, _, _, title) in enumerate(col_specs):
            draw.text((info_w + ci * tile_z + 12, 10), title, font=font, fill=(245, 220, 120))

        for ri, (op, legs_img, u_lg, qa) in enumerate(summary_rows):
            y0 = 32 + ri * tile_z
            draw.rectangle((0, y0, lineup.width - 1, y0 + tile_z - 1), outline=(44, 56, 74), width=1)
            draw.text((12, y0 + 16), f"{op.upper()} ({OPERATOR_SPECS[op]['sprite_id']})", font=font, fill=(255, 255, 255))
            lines = [
                f"Body luma: {qa['body_luma']}",
                f"Torso luma: {qa['torso_luma']}",
                f"Weapon luma: {qa['wpn_luma']}",
                f"Wpn/Torso sep: {qa['wpn_torso_sep']}",
                f"Night contrast: +{qa['wpn_night_contrast']}",
                f"Unique colors: {qa['uniq_colors_front']}",
            ]
            for li, line in enumerate(lines):
                draw.text((12, y0 + 48 + li * 20), line, font=font, fill=(210, 224, 240))
            for ci, (a_idx, l_row, tod, _) in enumerate(col_specs):
                x0 = info_w + ci * tile_z
                comp = (day_tile if tod == "day" else night_tile).convert("RGBA")
                comp.alpha_composite(legs_img.crop((64, l_row * 64, 128, (l_row + 1) * 64)))
                comp.alpha_composite(u_lg.crop((a_idx * 64, 0, (a_idx + 1) * 64, 64)))
                lineup.paste(comp.convert("RGB").resize((tile_z, tile_z), Image.Resampling.NEAREST), (x0, y0))
                draw.rectangle((x0, y0, x0 + tile_z - 1, y0 + tile_z - 1), outline=(52, 66, 86), width=1)

        lineup_path = Path("tools/ai_dev/out/preview_all_operators_4x.png")
        lineup.save(lineup_path, "PNG", optimize=True)
        print(f"[modal_split_operator] All-operator lineup: {lineup_path}")