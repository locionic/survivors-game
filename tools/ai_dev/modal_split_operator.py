"""Modal.com serverless headless Blender 3D-to-16-bit Split-Rig Operator Generator (Approach A).

Generates two pixel-aligned 64x64 sprite layers per operator:
  1. Legs sheet (4 dirs x 4 walk frames = 256x256): pelvis/legs/kneepads/boots.
  2. Armed Upper-Body sheets (4 weapon stances x 16 aim angles x 2 action frames = 1024x128 each):
     torso, head/helmet, real 3D arms + gloved hands gripping real 3D weapons with true 3D occlusion.
  3. Metadata JSON with exact camera-projected 64x64 muzzle-tip coordinates for every stance & angle.

Usage:
  modal run tools/ai_dev/modal_split_operator.py --operator swat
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

OPERATOR_SPECS: Dict[str, Dict[str, Any]] = {
    "swat": {
        "id": "swat",
        "sprite_id": "survivor",
        "palette": {
            "primary": [0.20, 0.29, 0.44, 1.0],       # Tactical slate navy fatigues
            "primary_dark": [0.12, 0.18, 0.29, 1.0],  # Shaded navy
            "armor": [0.11, 0.14, 0.19, 1.0],         # Matte ballistic vest
            "armor_hi": [0.22, 0.27, 0.35, 1.0],      # Vest plates / pouches
            "helmet": [0.16, 0.22, 0.31, 1.0],        # Helmet shell
            "accent": [0.18, 0.78, 0.86, 1.0],        # Bright cyan SWAT visor
            "skin": [0.13, 0.15, 0.19, 1.0],          # Balaclava mask
            "glove": [0.10, 0.12, 0.15, 1.0],         # Tactical gloves
            "boot": [0.09, 0.10, 0.13, 1.0],          # Combat boots
            "gun_metal": [0.24, 0.28, 0.34, 1.0],     # Gunmetal receiver/barrel
            "gun_dark": [0.11, 0.13, 0.17, 1.0],      # Grip / barrel shroud
            "gun_wood": [0.46, 0.28, 0.16, 1.0],      # Tactical wood/tan furniture
            "gun_accent": [0.86, 0.56, 0.16, 1.0],    # Sight / amber trim
            "blade": [0.68, 0.76, 0.84, 1.0],         # Steel blade / baton tip
        },
        "headgear": "swat_helmet",
        "has_backpack": True,
    },
    "scout": {
        "id": "scout",
        "sprite_id": "ranger",
        "palette": {
            "primary": [0.24, 0.34, 0.22, 1.0],
            "primary_dark": [0.15, 0.22, 0.14, 1.0],
            "armor": [0.28, 0.24, 0.18, 1.0],
            "armor_hi": [0.42, 0.36, 0.26, 1.0],
            "helmet": [0.20, 0.28, 0.18, 1.0],
            "accent": [0.84, 0.64, 0.20, 1.0],
            "skin": [0.78, 0.58, 0.44, 1.0],
            "glove": [0.16, 0.14, 0.12, 1.0],
            "boot": [0.16, 0.13, 0.10, 1.0],
            "gun_metal": [0.24, 0.28, 0.34, 1.0],
            "gun_dark": [0.11, 0.13, 0.17, 1.0],
            "gun_wood": [0.48, 0.31, 0.17, 1.0],
            "gun_accent": [0.26, 0.78, 0.44, 1.0],
            "blade": [0.70, 0.78, 0.86, 1.0],
        },
        "headgear": "recon_hood",
        "has_backpack": True,
    },
    "pyro": {
        "id": "pyro",
        "sprite_id": "pyro",
        "palette": {
            "primary": [0.30, 0.22, 0.18, 1.0],
            "primary_dark": [0.18, 0.13, 0.11, 1.0],
            "armor": [0.18, 0.15, 0.14, 1.0],
            "armor_hi": [0.84, 0.38, 0.12, 1.0],
            "helmet": [0.22, 0.19, 0.18, 1.0],
            "accent": [0.96, 0.52, 0.14, 1.0],
            "skin": [0.14, 0.14, 0.16, 1.0],
            "glove": [0.18, 0.12, 0.10, 1.0],
            "boot": [0.12, 0.10, 0.10, 1.0],
            "gun_metal": [0.26, 0.29, 0.34, 1.0],
            "gun_dark": [0.12, 0.13, 0.16, 1.0],
            "gun_wood": [0.76, 0.24, 0.12, 1.0],
            "gun_accent": [0.96, 0.68, 0.16, 1.0],
            "blade": [0.76, 0.80, 0.86, 1.0],
        },
        "headgear": "gas_mask",
        "has_backpack": True,
    },
    "medic": {
        "id": "medic",
        "sprite_id": "knight",
        "palette": {
            "primary": [0.76, 0.82, 0.88, 1.0],
            "primary_dark": [0.54, 0.62, 0.70, 1.0],
            "armor": [0.16, 0.44, 0.48, 1.0],
            "armor_hi": [0.86, 0.20, 0.22, 1.0],
            "helmet": [0.82, 0.86, 0.90, 1.0],
            "accent": [0.22, 0.82, 0.86, 1.0],
            "skin": [0.82, 0.64, 0.50, 1.0],
            "glove": [0.20, 0.60, 0.68, 1.0],
            "boot": [0.14, 0.17, 0.22, 1.0],
            "gun_metal": [0.24, 0.28, 0.34, 1.0],
            "gun_dark": [0.11, 0.13, 0.17, 1.0],
            "gun_wood": [0.46, 0.28, 0.16, 1.0],
            "gun_accent": [0.88, 0.22, 0.24, 1.0],
            "blade": [0.72, 0.80, 0.88, 1.0],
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

# Crisp Cycles CPU setup with zero blur (pixel-art box filter)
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
scene.view_settings.exposure = 0.15

# Bright, readable 16-bit daylight lighting (fixed top-left key + subtle cool fill)
world = bpy.data.worlds.new("PixelWorld")
scene.world = world
world.use_nodes = True
bg = world.node_tree.nodes.get("Background")
if bg:
    bg.inputs[0].default_value = (0.58, 0.66, 0.78, 1.0)
    bg.inputs[1].default_value = 0.95

sun_key_data = bpy.data.lights.new(name="KeySun", type="SUN")
sun_key_data.energy = 3.2
sun_key_data.angle = 0.0
sun_key_data.color = (1.0, 0.97, 0.92)
sun_key = bpy.data.objects.new(name="KeySun", object_data=sun_key_data)
scene.collection.objects.link(sun_key)
sun_key.rotation_euler = Euler((math.radians(42.0), math.radians(-18.0), math.radians(-32.0)), "XYZ")

sun_rim_data = bpy.data.lights.new(name="RimSun", type="SUN")
sun_rim_data.energy = 1.15
sun_rim_data.angle = 0.0
sun_rim_data.color = (0.68, 0.84, 1.0)
sun_rim = bpy.data.objects.new(name="RimSun", object_data=sun_rim_data)
scene.collection.objects.link(sun_rim)
sun_rim.rotation_euler = Euler((math.radians(-35.0), math.radians(20.0), math.radians(150.0)), "XYZ")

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


def make_mat(name, rgba, emissive=0.0, rough=0.88):
    m = bpy.data.materials.new(name=name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = tuple(rgba)
        if "Roughness" in bsdf.inputs:
            bsdf.inputs["Roughness"].default_value = rough
        if emissive > 0.0 and "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = tuple(rgba)
            bsdf.inputs["Emission Strength"].default_value = emissive
    return m


MATS = {k: make_mat(k, v, emissive=(0.45 if k == "accent" else 0.0)) for k, v in pal.items()}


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

        # Shin + chunky combat boot
        add_cyl(f"shin_{side}", knee, (0.0, 0.0, -0.13), 0.098, 0.26, MATS["primary_dark"])
        add_rounded_box(f"boot_{side}", knee, (0.0, -0.06, -0.28), (0.17, 0.28, 0.16), MATS["boot"], bevel_w=0.03)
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
        # Tactical baton / combat blade held in right hand, ready guard stance (frame 0) -> slash (frame 1)
        weapon_root.location = (-0.26, -0.30, 0.94)
        add_cyl("melee_handle", weapon_root, (0.0, 0.0, 0.0), 0.042, 0.22, MATS["gun_dark"], rot=(math.radians(65), 0, math.radians(-18)))
        add_rounded_box("melee_guard", weapon_root, (0.02, -0.10, 0.04), (0.14, 0.05, 0.06), MATS["gun_accent"], bevel_w=0.01)
        add_rounded_box("melee_blade", weapon_root, (0.05, -0.34, 0.14), (0.06, 0.48, 0.10), MATS["blade"], rot=(math.radians(22), 0, math.radians(-12)), bevel_w=0.015)
        muzzle.location = (0.08, -0.56, 0.22)

        hand_R = Vector((-0.26, -0.30, 0.94))
        hand_L = Vector((0.24, -0.24, 0.92))
        elb_R = Vector((-0.34, -0.10, 0.92))
        elb_L = Vector((0.30, -0.06, 0.93))
        build_arm("R", sh_R, elb_R, hand_R)
        build_arm("L", sh_L, elb_L, hand_L)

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
    # Chest mag pouches (left & right front)
    add_rounded_box("pouch_L", upper_root, (0.12, -0.18, 0.88), (0.13, 0.08, 0.14), MATS["armor_hi"], bevel_w=0.02)
    add_rounded_box("pouch_R", upper_root, (-0.12, -0.18, 0.88), (0.13, 0.08, 0.14), MATS["armor_hi"], bevel_w=0.02)
    # Rear tactical backpack
    if spec.get("has_backpack", True):
        add_rounded_box("backpack", upper_root, (0.0, 0.21, 0.97), (0.34, 0.16, 0.34), MATS["primary_dark"], bevel_w=0.04)
        add_rounded_box("pack_strap", upper_root, (0.0, 0.29, 1.02), (0.28, 0.04, 0.07), MATS["armor_hi"], bevel_w=0.01)

    # Head (stylized chibi-tactical sphere + headgear)
    add_sphere("head_base", upper_root, (0.0, 0.0, 1.34), (0.21, 0.21, 0.22), MATS["skin"], segs=18, rings=14)
    if headgear == "swat_helmet":
        # Rounded tactical ballistic helmet dome + rim + glowing cyan tactical visor + NVG mount
        add_sphere("helmet_dome", upper_root, (0.0, 0.02, 1.43), (0.255, 0.265, 0.21), MATS["helmet"], segs=18, rings=14)
        add_rounded_box("helmet_brim", upper_root, (0.0, -0.13, 1.42), (0.44, 0.18, 0.07), MATS["helmet"], bevel_w=0.02)
        add_rounded_box("visor_glow", upper_root, (0.0, -0.19, 1.34), (0.34, 0.09, 0.105), MATS["accent"], bevel_w=0.03)
        add_rounded_box("nvg_mount", upper_root, (0.0, -0.22, 1.50), (0.13, 0.10, 0.08), MATS["armor_hi"], bevel_w=0.02)
    elif headgear == "recon_hood":
        add_sphere("hood_dome", upper_root, (0.0, 0.03, 1.41), (0.26, 0.27, 0.23), MATS["helmet"], segs=18, rings=14)
        add_rounded_box("goggles", upper_root, (0.0, -0.19, 1.38), (0.32, 0.08, 0.09), MATS["accent"], bevel_w=0.02)
    elif headgear == "gas_mask":
        add_sphere("helmet_dome", upper_root, (0.0, 0.02, 1.42), (0.25, 0.26, 0.21), MATS["helmet"], segs=18, rings=14)
        add_rounded_box("visor_glow", upper_root, (0.0, -0.19, 1.36), (0.33, 0.09, 0.10), MATS["accent"], bevel_w=0.03)
        add_cyl("respirator_L", upper_root, (0.11, -0.20, 1.24), 0.065, 0.09, MATS["armor_hi"], rot=(math.radians(90), 0, 0))
        add_cyl("respirator_R", upper_root, (-0.11, -0.20, 1.24), 0.065, 0.09, MATS["armor_hi"], rot=(math.radians(90), 0, 0))
    else:
        add_sphere("helmet_dome", upper_root, (0.0, 0.02, 1.43), (0.25, 0.26, 0.21), MATS["helmet"], segs=18, rings=14)
        add_rounded_box("med_cross_h", upper_root, (0.0, -0.23, 1.48), (0.14, 0.04, 0.045), MATS["armor_hi"], bevel_w=0.005)
        add_rounded_box("med_cross_v", upper_root, (0.0, -0.23, 1.48), (0.045, 0.04, 0.14), MATS["armor_hi"], bevel_w=0.005)
        add_rounded_box("visor_glow", upper_root, (0.0, -0.19, 1.34), (0.32, 0.08, 0.095), MATS["accent"], bevel_w=0.02)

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
                    upper_root.rotation_euler = Euler((math.radians(8.0), 0.0, math.radians(38.0)), "XYZ")
                    weapon_root.location = Vector((0.20, -0.40, 0.90))
                    weapon_root.rotation_euler = Euler((math.radians(-18.0), math.radians(24.0), math.radians(78.0)), "XYZ")
                    arms_holder.location = Vector((0.06, -0.06, -0.02))
                    arms_holder.rotation_euler = Euler((0.0, 0.0, math.radians(22.0)), "XYZ")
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

            scene.render.filepath = os.path.join(out_dir, f"upper_{stance}_{angle_idx:02d}_{act_f}.png")
            bpy.ops.render.render(write_still=True)

    meta_out["muzzle_offsets"] = muzzle_pixels
    with open(os.path.join(out_dir, f"meta_{stance}.json"), "w", encoding="utf-8") as mf:
        json.dump(meta_out, mf)

print("SPLIT_BLENDER_OK", task_mode, stance)
'''


def _postprocess_pixel_frame(im_bytes: bytes, cell_size: int = 64) -> bytes:
    """Downscale 128->64 NEAREST, quantize subtly for crisp 16-bit look, and add 1px #111318 outline."""
    import numpy as np
    from PIL import Image

    im = Image.open(io.BytesIO(im_bytes)).convert("RGBA")
    small = im.resize((cell_size, cell_size), Image.Resampling.NEAREST)
    arr = np.array(small, dtype=np.uint8)
    alpha = arr[:, :, 3] > 80

    # Gentle 16-bit color quantization (step of 10) for authentic pixel clusters
    rgb = arr[:, :, :3].astype(np.int16)
    rgb = np.clip(np.round(rgb / 10.0) * 10.0, 0, 255).astype(np.uint8)
    arr[:, :, :3] = rgb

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
            ["blender", "-b", "--python", str(script_path), "--", cfg],
            capture_output=True,
            text=True,
            check=True,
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
            return {"mode": "legs", "sheet_png": buf.getvalue(), "dirs": dirs}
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
            return {"mode": "upper", "stance": stance, "sheet_png": buf.getvalue(), "muzzle_offsets": meta["muzzle_offsets"]}


@app.local_entrypoint()
def main(operator: str = "swat", install: bool = True) -> None:
    from PIL import Image, ImageDraw, ImageFont

    if operator not in OPERATOR_SPECS:
        raise ValueError(f"Unknown operator '{operator}'. Choose from: {list(OPERATOR_SPECS.keys())}")
    spec = OPERATOR_SPECS[operator]
    stances = ["pistol", "long_gun", "heavy", "melee"]

    # Launch all 5 Blender jobs (1 legs + 4 weapon stances) in parallel on Modal!
    jobs = [(spec, "legs", "legs")] + [(spec, "upper", s) for s in stances]
    handles = [render_split_part.spawn(sp, md, st, 64) for sp, md, st in jobs]
    results = [h.get() for h in handles]

    out_dir = Path(f"tools/ai_dev/out/modal_split_{operator}")
    out_dir.mkdir(parents=True, exist_ok=True)
    install_dir = Path("assets/textures/custom")

    meta: Dict[str, Any] = {
        "operator": operator,
        "sprite_id": spec["sprite_id"],
        "cell_size": 64,
        "angles": 16,
        "angle_step_deg": 22.5,
        "leg_dirs": ["right", "down", "left", "up"],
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

    # Build a crisp 3x composited preview sheet (Legs + Upper + Muzzle Red Dot across 8 angles x 4 stances + action row)
    font = ImageFont.load_default()
    scale = 3
    tile = 64 * scale
    cols = 8  # 0, 45, 90, 135, 180, 225, 270, 315 deg
    rows_spec = [
        ("long_gun", 0, "LONG GUN (Ready)"),
        ("long_gun", 1, "LONG GUN (Recoil)"),
        ("pistol", 0, "PISTOL (Ready)"),
        ("heavy", 0, "HEAVY (Ready)"),
        ("melee", 0, "MELEE (Guard)"),
        ("melee", 1, "MELEE (Slash)"),
    ]
    sheet_w = 150 + cols * tile
    sheet_h = 30 + len(rows_spec) * tile
    preview = Image.new("RGBA", (sheet_w, sheet_h), (28, 34, 44, 255))
    draw = ImageDraw.Draw(preview)

    for c in range(cols):
        deg = c * 45
        draw.text((150 + c * tile + 60, 8), f"{deg} deg", font=font, fill=(240, 220, 140, 255))

    # Map angle deg -> closest leg row (0=right, 1=down, 2=left, 3=up)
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
        draw.text((8, y0 + tile // 2 - 6), title, font=font, fill=(230, 238, 248, 255))
        u_img = upper_imgs[st]
        muzzles = meta["stances"][st]["muzzle_offsets"]
        for c in range(cols):
            angle_idx = c * 2
            deg = angle_idx * 22.5
            lr = leg_row_for_deg(deg)
            leg_cell = legs_img.crop((64, lr * 64, 128, (lr + 1) * 64))
            up_cell = u_img.crop((angle_idx * 64, act_row * 64, (angle_idx + 1) * 64, (act_row + 1) * 64))
            comp = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
            comp.alpha_composite(leg_cell)
            comp.alpha_composite(up_cell)
            # Mark muzzle dot on ready row
            if act_row == 0:
                mx, my = muzzles[angle_idx]
                px, py = int(round(32 + mx)), int(round(32 + my))
                if 1 <= px < 63 and 1 <= py < 63:
                    comp.putpixel((px, py), (255, 70, 70, 255))
                    comp.putpixel((px + 1, py), (255, 220, 90, 255))
            scaled = comp.resize((tile, tile), Image.Resampling.NEAREST)
            preview.alpha_composite(scaled, (150 + c * tile, y0))
            draw.rectangle((150 + c * tile, y0, 150 + (c + 1) * tile - 1, y0 + tile - 1), outline=(54, 66, 84, 255))

    prev_path = out_dir / f"preview_{operator}_split.png"
    preview.convert("RGB").save(prev_path, "PNG", optimize=True)
    print(f"[modal_split_operator] DONE operator={operator} -> {out_dir} (installed={install})")
    print(f"[modal_split_operator] Preview: {prev_path}")
