"""Modal.com serverless headless Blender True-2D layered cutout pixel-art generator.

Builds flat 2D Emission-shaded polygon layers rigged to 2D pivot bones in Blender,
renders directly to crisp 64x64 pixel-art frames (1 sample Cycles, BOX filter,
zero anti-aliasing, zero 3D lighting mud), and adds a clean 1px dark pixel outline.

Usage:
  modal run tools/ai_dev/modal_blender_2d.py --out-dir tools/ai_dev/out/modal_swat_2d
"""

from __future__ import annotations

import json
import os
import subprocess
import tempfile
from pathlib import Path
from typing import Dict, List

import modal

app = modal.App("z-survivor-blender-2d")

blender_image = (
    modal.Image.debian_slim(python_version="3.11")
    .apt_install("blender", "libgl1", "libglib2.0-0", "libxi6", "libxrender1")
    .pip_install("pillow", "numpy")
)

BLENDER_2D_SCRIPT = r'''
import json
import math
import os
import sys
import bpy
import bmesh
from mathutils import Euler, Matrix, Vector

argv = sys.argv
args = argv[argv.index("--") + 1:] if "--" in argv else []
cfg = json.loads(args[0]) if args else {}
out_dir = cfg["out_dir"]
frames_per_action = int(cfg.get("frames", 4))

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

# Pure 2D pixel-exact Cycles CPU rasterizer (1 sample, BOX filter -> hard pixel edges, zero AA)
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 1
scene.cycles.use_denoising = False
scene.cycles.max_bounces = 0
scene.cycles.pixel_filter_type = "BOX"
scene.cycles.filter_width = 0.01
scene.view_settings.view_transform = "Standard"

scene.render.resolution_x = 64
scene.render.resolution_y = 64
scene.render.resolution_percentage = 100
scene.render.film_transparent = True
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"

# Ortho camera looking straight along +Y at the X-Z 2D plane (64x64 pixels = 1.60 x 1.60 BU)
cam_data = bpy.data.cameras.new("Cam2D")
cam_data.type = "ORTHO"
cam_data.ortho_scale = 1.60
cam_obj = bpy.data.objects.new("Cam2D", cam_data)
scene.collection.objects.link(cam_obj)
cam_obj.location = (0.0, -5.0, 0.82)
cam_obj.rotation_euler = Euler((math.radians(90.0), 0.0, 0.0), "XYZ")
scene.camera = cam_obj

def srgb_to_linear(c):
    if c <= 0.04045:
        return c / 12.92
    return ((c + 0.055) / 1.055) ** 2.4

def make_flat_mat(name, hex_rgb):
    h = hex_rgb.lstrip("#")
    r = srgb_to_linear(int(h[0:2], 16) / 255.0)
    g = srgb_to_linear(int(h[2:4], 16) / 255.0)
    b = srgb_to_linear(int(h[4:6], 16) / 255.0)
    m = bpy.data.materials.new(name=name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = (r, g, b, 1.0)
    em.inputs["Strength"].default_value = 1.0
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    return m

# High-contrast SWAT tactical 2D palette (matches hero_pyro / hero_ranger brightness)
PAL = {
    "uniform": make_flat_mat("uniform", "#3a567c"),
    "uniform_hi": make_flat_mat("uniform_hi", "#5479a8"),
    "uniform_sh": make_flat_mat("uniform_sh", "#263a57"),
    "vest": make_flat_mat("vest", "#2d3746"),
    "vest_hi": make_flat_mat("vest_hi", "#445368"),
    "vest_sh": make_flat_mat("vest_sh", "#1e2530"),
    "helmet": make_flat_mat("helmet", "#425875"),
    "helmet_hi": make_flat_mat("helmet_hi", "#6282ab"),
    "helmet_sh": make_flat_mat("helmet_sh", "#2b3b52"),
    "visor": make_flat_mat("visor", "#4ad0ff"),
    "visor_hi": make_flat_mat("visor_hi", "#b5f0ff"),
    "mask": make_flat_mat("mask", "#272d38"),
    "skin": make_flat_mat("skin", "#d49b72"),
    "pouch": make_flat_mat("pouch", "#b08b54"),
    "pouch_hi": make_flat_mat("pouch_hi", "#d1aa6d"),
    "badge": make_flat_mat("badge", "#f0c24b"),
    "boot": make_flat_mat("boot", "#423429"),
    "boot_hi": make_flat_mat("boot_hi", "#634e3e"),
    "sole": make_flat_mat("sole", "#1f1914"),
    "glove": make_flat_mat("glove", "#252b34"),
    "glove_hi": make_flat_mat("glove_hi", "#3d4654"),
    "pack": make_flat_mat("pack", "#354152"),
    "pack_hi": make_flat_mat("pack_hi", "#4d5e75"),
    "crease": make_flat_mat("crease", "#171c24"),
}

def make_poly_2d(name, pts_xz, y_depth, mat, parent=None):
    """Create a flat 2D polygon in the X-Z plane at depth Y (smaller Y = closer to camera)."""
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm = bmesh.new()
    verts = [bm.verts.new((x, y_depth, z)) for (x, z) in pts_xz]
    bm.faces.new(verts)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    scene.collection.objects.link(obj)
    if parent is not None:
        obj.parent = parent
    return obj

def make_rect_2d(name, x0, z0, x1, z1, y_depth, mat, parent=None):
    return make_poly_2d(name, [(x0, z0), (x1, z0), (x1, z1), (x0, z1)], y_depth, mat, parent)

def make_pivot(name, x, z, parent=None):
    emp = bpy.data.objects.new(name, None)
    emp.empty_display_type = "PLAIN_AXES"
    emp.location = (x, 0.0, z)
    scene.collection.objects.link(emp)
    if parent is not None:
        emp.parent = parent
    return emp

def build_view_down():
    """Front-facing 2D cutout rig (height ~1.36 BU -> ~54px in 64x64)."""
    root = make_pivot("Root_down", 0.0, 0.0)
    pelvis = make_pivot("pelvis", 0.0, 0.62, root)
    torso = make_pivot("torso", 0.0, 0.0, pelvis)
    head = make_pivot("head", 0.0, 0.44, torso)

    # Legs (tapered cargo pants + knee pads + chunky boots with soles)
    leg_L = make_pivot("leg_L", -0.11, -0.02, pelvis)
    leg_R = make_pivot("leg_R", 0.11, -0.02, pelvis)
    for tag, leg in [("L", leg_L), ("R", leg_R)]:
        make_poly_2d(f"thigh_{tag}", [(-0.085, -0.32), (0.085, -0.32), (0.095, 0.03), (-0.095, 0.03)], 0.05, PAL["uniform"], leg)
        make_rect_2d(f"knee_{tag}", -0.070, -0.30, 0.070, -0.19, 0.04, PAL["vest_hi"], leg)
        make_poly_2d(f"shin_{tag}", [(-0.068, -0.47), (0.068, -0.47), (0.080, -0.30), (-0.080, -0.30)], 0.05, PAL["uniform_sh"], leg)
        make_poly_2d(f"boot_{tag}", [(-0.090, -0.57), (0.090, -0.57), (0.078, -0.45), (-0.078, -0.45)], 0.03, PAL["boot"], leg)
        make_rect_2d(f"boot_hi_{tag}", -0.060, -0.52, 0.060, -0.47, 0.02, PAL["boot_hi"], leg)
        make_rect_2d(f"sole_{tag}", -0.090, -0.60, 0.090, -0.56, 0.025, PAL["sole"], leg)

    # Torso & tactical vest (tapered waist, broad shoulders, collar)
    make_poly_2d("chest_base", [(-0.19, -0.02), (0.19, -0.02), (0.24, 0.40), (0.17, 0.46), (-0.17, 0.46), (-0.24, 0.40)], 0.02, PAL["uniform"], torso)
    make_poly_2d("chest_hi", [(-0.16, 0.36), (0.16, 0.36), (0.20, 0.43), (-0.20, 0.43)], 0.015, PAL["uniform_hi"], torso)
    make_poly_2d("vest", [(-0.16, 0.06), (0.16, 0.06), (0.19, 0.42), (-0.19, 0.42)], 0.00, PAL["vest"], torso)
    make_rect_2d("vest_crease", -0.16, 0.05, 0.16, 0.07, -0.005, PAL["crease"], torso)
    make_poly_2d("vest_plate", [(-0.12, 0.17), (0.12, 0.17), (0.14, 0.37), (-0.14, 0.37)], -0.01, PAL["vest_hi"], torso)
    make_rect_2d("badge", 0.04, 0.27, 0.11, 0.33, -0.02, PAL["badge"], torso)
    # Tactical belt & tan pouches
    make_rect_2d("belt", -0.19, -0.02, 0.19, 0.06, -0.01, PAL["vest_sh"], torso)
    make_rect_2d("pouch_L", -0.18, -0.01, -0.07, 0.10, -0.02, PAL["pouch"], torso)
    make_rect_2d("pouch_R", 0.07, -0.01, 0.18, 0.10, -0.02, PAL["pouch"], torso)
    make_rect_2d("pouch_hi_L", -0.17, 0.06, -0.08, 0.10, -0.025, PAL["pouch_hi"], torso)
    make_rect_2d("pouch_hi_R", 0.08, 0.06, 0.17, 0.10, -0.025, PAL["pouch_hi"], torso)
    make_rect_2d("buckle", -0.04, 0.00, 0.04, 0.06, -0.025, PAL["pouch_hi"], torso)

    # Arms (tapered tactical sleeves + rounded shoulder pads + gloves)
    arm_L = make_pivot("arm_L", -0.23, 0.38, torso)
    arm_R = make_pivot("arm_R", 0.23, 0.38, torso)
    for tag, arm in [("L", arm_L), ("R", arm_R)]:
        make_poly_2d(f"sh_pad_{tag}", [(-0.07, -0.10), (0.07, -0.10), (0.08, 0.03), (0.04, 0.07), (-0.04, 0.07), (-0.08, 0.03)], -0.02, PAL["vest_hi"], arm)
        make_poly_2d(f"sleeve_{tag}", [(-0.058, -0.34), (0.058, -0.34), (0.072, -0.05), (-0.072, -0.05)], -0.015, PAL["uniform"], arm)
        make_rect_2d(f"glove_{tag}", -0.060, -0.43, 0.060, -0.33, -0.02, PAL["glove"], arm)
        make_rect_2d(f"glove_hi_{tag}", -0.045, -0.39, 0.045, -0.35, -0.025, PAL["glove_hi"], arm)

    # Head & Rounded Tactical Helmet + Bright Cyan Visor
    make_rect_2d("neck", -0.09, -0.04, 0.09, 0.07, 0.01, PAL["vest_sh"], head)
    make_poly_2d("face_mask", [(-0.12, 0.02), (0.12, 0.02), (0.15, 0.22), (-0.15, 0.22)], -0.01, PAL["mask"], head)
    make_poly_2d("helmet", [(-0.18, 0.15), (0.18, 0.15), (0.18, 0.28), (0.13, 0.38), (0.05, 0.42), (-0.05, 0.42), (-0.13, 0.38), (-0.18, 0.28)], -0.02, PAL["helmet"], head)
    make_poly_2d("helmet_hi", [(-0.12, 0.31), (0.12, 0.31), (0.08, 0.39), (-0.08, 0.39)], -0.025, PAL["helmet_hi"], head)
    make_rect_2d("helmet_rim", -0.17, 0.21, 0.17, 0.24, -0.025, PAL["crease"], head)
    make_rect_2d("goggle_frame", -0.15, 0.12, 0.15, 0.22, -0.03, PAL["vest_sh"], head)
    make_rect_2d("visor", -0.13, 0.14, 0.13, 0.20, -0.035, PAL["visor"], head)
    make_rect_2d("visor_hi", -0.10, 0.175, -0.01, 0.198, -0.04, PAL["visor_hi"], head)

    return root, {"pelvis": pelvis, "torso": torso, "head": head, "leg_L": leg_L, "leg_R": leg_R, "arm_L": arm_L, "arm_R": arm_R}

def build_view_up():
    """Back-facing 2D cutout rig."""
    root = make_pivot("Root_up", 0.0, 0.0)
    pelvis = make_pivot("pelvis", 0.0, 0.62, root)
    torso = make_pivot("torso", 0.0, 0.0, pelvis)
    head = make_pivot("head", 0.0, 0.44, torso)

    leg_L = make_pivot("leg_L", -0.11, -0.02, pelvis)
    leg_R = make_pivot("leg_R", 0.11, -0.02, pelvis)
    for tag, leg in [("L", leg_L), ("R", leg_R)]:
        make_poly_2d(f"thigh_{tag}", [(-0.085, -0.34), (0.085, -0.34), (0.095, 0.03), (-0.095, 0.03)], 0.05, PAL["uniform_sh"], leg)
        make_poly_2d(f"shin_{tag}", [(-0.068, -0.47), (0.068, -0.47), (0.080, -0.32), (-0.080, -0.32)], 0.05, PAL["uniform"], leg)
        make_poly_2d(f"boot_{tag}", [(-0.088, -0.57), (0.088, -0.57), (0.078, -0.45), (-0.078, -0.45)], 0.03, PAL["boot"], leg)
        make_rect_2d(f"sole_{tag}", -0.088, -0.60, 0.088, -0.56, 0.025, PAL["sole"], leg)

    make_poly_2d("back_base", [(-0.19, -0.02), (0.19, -0.02), (0.24, 0.40), (0.17, 0.46), (-0.17, 0.46), (-0.24, 0.40)], 0.02, PAL["uniform"], torso)
    make_poly_2d("back_vest", [(-0.16, 0.06), (0.16, 0.06), (0.19, 0.42), (-0.19, 0.42)], 0.00, PAL["vest"], torso)
    make_poly_2d("backpack", [(-0.14, 0.10), (0.14, 0.10), (0.15, 0.37), (0.10, 0.40), (-0.10, 0.40), (-0.15, 0.37)], -0.02, PAL["pack"], torso)
    make_rect_2d("pack_hi", -0.11, 0.28, 0.11, 0.37, -0.025, PAL["pack_hi"], torso)
    make_rect_2d("pack_pouch", -0.12, 0.11, 0.12, 0.21, -0.03, PAL["pouch"], torso)
    make_rect_2d("pack_pouch_hi", -0.10, 0.17, 0.10, 0.21, -0.035, PAL["pouch_hi"], torso)
    make_rect_2d("belt", -0.19, -0.02, 0.19, 0.06, -0.01, PAL["vest_sh"], torso)

    arm_L = make_pivot("arm_L", -0.23, 0.38, torso)
    arm_R = make_pivot("arm_R", 0.23, 0.38, torso)
    for tag, arm in [("L", arm_L), ("R", arm_R)]:
        make_poly_2d(f"sh_pad_{tag}", [(-0.07, -0.10), (0.07, -0.10), (0.08, 0.03), (0.04, 0.07), (-0.04, 0.07), (-0.08, 0.03)], -0.01, PAL["vest_hi"], arm)
        make_poly_2d(f"sleeve_{tag}", [(-0.058, -0.34), (0.058, -0.34), (0.072, -0.05), (-0.072, -0.05)], -0.005, PAL["uniform"], arm)
        make_rect_2d(f"glove_{tag}", -0.060, -0.43, 0.060, -0.33, -0.01, PAL["glove"], arm)

    make_rect_2d("neck", -0.09, -0.04, 0.09, 0.07, 0.01, PAL["vest_sh"], head)
    make_poly_2d("helmet_back", [(-0.18, 0.09), (0.18, 0.09), (0.18, 0.28), (0.13, 0.38), (0.05, 0.42), (-0.05, 0.42), (-0.13, 0.38), (-0.18, 0.28)], -0.02, PAL["helmet"], head)
    make_poly_2d("helmet_hi", [(-0.12, 0.30), (0.12, 0.30), (0.08, 0.39), (-0.08, 0.39)], -0.025, PAL["helmet_hi"], head)
    make_rect_2d("goggle_strap", -0.18, 0.14, 0.18, 0.21, -0.03, PAL["vest_sh"], head)

    return root, {"pelvis": pelvis, "torso": torso, "head": head, "leg_L": leg_L, "leg_R": leg_R, "arm_L": arm_L, "arm_R": arm_R}

def build_view_right():
    """3/4 Side profile facing +X (right) — wider chest & poised stance so he doesn't look flat."""
    root = make_pivot("Root_right", 0.0, 0.0)
    pelvis = make_pivot("pelvis", 0.0, 0.62, root)
    torso = make_pivot("torso", 0.0, 0.0, pelvis)
    head = make_pivot("head", 0.02, 0.44, torso)

    # Far leg (slightly offset forward in X for natural 3/4 stance), Near leg
    leg_far = make_pivot("leg_L", 0.03, -0.02, pelvis)
    leg_near = make_pivot("leg_R", -0.02, -0.02, pelvis)
    for depth_off, leg, shade in [(0.10, leg_far, PAL["uniform_sh"]), (-0.02, leg_near, PAL["uniform"])]:
        make_poly_2d("thigh", [(-0.085, -0.32), (0.085, -0.32), (0.095, 0.03), (-0.095, 0.03)], depth_off, shade, leg)
        make_rect_2d("knee", -0.02, -0.30, 0.095, -0.19, depth_off - 0.005, PAL["vest_hi"], leg)
        make_poly_2d("shin", [(-0.072, -0.47), (0.072, -0.47), (0.082, -0.30), (-0.082, -0.30)], depth_off, shade, leg)
        make_poly_2d("boot", [(-0.085, -0.57), (0.145, -0.57), (0.145, -0.51), (0.075, -0.45), (-0.085, -0.45)], depth_off - 0.01, PAL["boot"], leg)
        make_rect_2d("boot_hi", 0.04, -0.56, 0.13, -0.51, depth_off - 0.015, PAL["boot_hi"], leg)
        make_rect_2d("sole", -0.085, -0.60, 0.145, -0.565, depth_off - 0.012, PAL["sole"], leg)

    # Far arm (behind torso)
    arm_far = make_pivot("arm_L", 0.07, 0.37, torso)
    make_poly_2d("far_sleeve", [(-0.06, -0.33), (0.06, -0.33), (0.07, 0.03), (-0.07, 0.03)], 0.12, PAL["uniform_sh"], arm_far)
    make_rect_2d("far_glove", -0.055, -0.43, 0.065, -0.32, 0.11, PAL["glove"], arm_far)

    # 3/4 Torso + backpack on left (-X) + vest on right (+X)
    make_poly_2d("backpack", [(-0.24, 0.09), (-0.08, 0.09), (-0.08, 0.40), (-0.21, 0.40), (-0.24, 0.35)], 0.03, PAL["pack"], torso)
    make_rect_2d("pack_hi", -0.22, 0.27, -0.10, 0.37, 0.025, PAL["pack_hi"], torso)
    make_poly_2d("torso_side", [(-0.15, -0.02), (0.18, -0.02), (0.19, 0.41), (0.14, 0.46), (-0.14, 0.46), (-0.17, 0.40)], 0.02, PAL["uniform"], torso)
    make_poly_2d("vest_side", [(-0.12, 0.06), (0.18, 0.06), (0.18, 0.42), (-0.13, 0.42)], 0.00, PAL["vest"], torso)
    make_rect_2d("vest_plate_side", 0.03, 0.17, 0.18, 0.36, -0.01, PAL["vest_hi"], torso)
    make_rect_2d("pouch_side", -0.06, -0.01, 0.12, 0.10, -0.015, PAL["pouch"], torso)
    make_rect_2d("pouch_hi_side", -0.04, 0.06, 0.10, 0.10, -0.02, PAL["pouch_hi"], torso)
    make_rect_2d("badge_side", -0.02, 0.26, 0.06, 0.33, -0.015, PAL["badge"], torso)

    # Head & Rounded Helmet profile facing +X
    make_rect_2d("neck", -0.08, -0.04, 0.08, 0.07, 0.01, PAL["vest_sh"], head)
    make_poly_2d("mask_side", [(-0.08, 0.02), (0.15, 0.02), (0.16, 0.22), (-0.09, 0.22)], -0.01, PAL["mask"], head)
    make_poly_2d("helmet_side", [(-0.17, 0.13), (0.17, 0.16), (0.16, 0.30), (0.10, 0.39), (0.02, 0.42), (-0.09, 0.42), (-0.16, 0.35), (-0.17, 0.26)], -0.02, PAL["helmet"], head)
    make_poly_2d("helmet_hi_side", [(-0.09, 0.31), (0.11, 0.31), (0.07, 0.39), (-0.06, 0.39)], -0.025, PAL["helmet_hi"], head)
    make_rect_2d("goggle_side", 0.00, 0.12, 0.17, 0.22, -0.03, PAL["vest_sh"], head)
    make_rect_2d("visor_side", 0.03, 0.14, 0.16, 0.20, -0.035, PAL["visor"], head)
    make_rect_2d("visor_hi_side", 0.06, 0.175, 0.14, 0.195, -0.04, PAL["visor_hi"], head)

    # Near arm (in front of torso)
    arm_near = make_pivot("arm_R", -0.03, 0.37, torso)
    make_poly_2d("near_sh", [(-0.075, -0.09), (0.075, -0.09), (0.08, 0.04), (0.03, 0.07), (-0.04, 0.07), (-0.08, 0.04)], -0.04, PAL["vest_hi"], arm_near)
    make_poly_2d("near_sleeve", [(-0.060, -0.34), (0.060, -0.34), (0.072, -0.03), (-0.072, -0.03)], -0.035, PAL["uniform_hi"], arm_near)
    make_rect_2d("near_glove", -0.060, -0.43, 0.060, -0.33, -0.04, PAL["glove"], arm_near)
    make_rect_2d("near_glove_hi", -0.045, -0.39, 0.045, -0.35, -0.045, PAL["glove_hi"], arm_near)

    return root, {"pelvis": pelvis, "torso": torso, "head": head, "leg_L": leg_far, "leg_R": leg_near, "arm_L": arm_far, "arm_R": arm_near}

def pose_view(bones, view_name, action, frame_idx, n_frames):
    for b in bones.values():
        b.rotation_euler = (0.0, 0.0, 0.0)
        b.scale = (1.0, 1.0, 1.0)
    bones["pelvis"].location = (0.0, 0.0, 0.62)
    bones["torso"].location = (0.0, 0.0, 0.0)
    bones["head"].location = (0.02 if view_name == "right" else 0.0, 0.0, 0.44)
    if view_name != "right":
        bones["leg_L"].location = (-0.11, 0.0, -0.02)
        bones["leg_R"].location = (0.11, 0.0, -0.02)
    else:
        bones["leg_L"].location = (0.03, 0.0, -0.02)
        bones["leg_R"].location = (-0.02, 0.0, -0.02)

    t = frame_idx / float(n_frames)
    ang = t * 2.0 * math.pi

    if action == "idle":
        bob = 0.022 if frame_idx in (1, 2) else 0.0
        bones["torso"].location = (0.0, 0.0, -bob)
        bones["head"].location = (bones["head"].location.x, 0.0, 0.44 - bob * 0.5)
        if view_name == "right":
            # Poised tactical idle stance (subtle knee/arm readiness)
            bones["leg_L"].rotation_euler = (0.0, math.radians(-5.0), 0.0)
            bones["leg_R"].rotation_euler = (0.0, math.radians(4.0), 0.0)
            bones["arm_R"].rotation_euler = (0.0, math.radians(-8.0 if frame_idx in (1, 2) else -4.0), 0.0)
    elif action == "walk":
        bob = 0.035 if frame_idx in (1, 3) else 0.0
        bones["pelvis"].location = (0.0, 0.0, 0.62 + bob)
        if view_name == "right":
            leg_angles = [-24.0, -4.0, 24.0, 4.0]
            far_angles = [24.0, 4.0, -24.0, -4.0]
            arm_angles = [20.0, 4.0, -20.0, -4.0]
            far_arm_angles = [-20.0, -4.0, 20.0, 4.0]
            bones["leg_R"].rotation_euler = (0.0, math.radians(leg_angles[frame_idx % 4]), 0.0)
            bones["leg_L"].rotation_euler = (0.0, math.radians(far_angles[frame_idx % 4]), 0.0)
            bones["arm_R"].rotation_euler = (0.0, math.radians(arm_angles[frame_idx % 4]), 0.0)
            bones["arm_L"].rotation_euler = (0.0, math.radians(far_arm_angles[frame_idx % 4]), 0.0)
            bones["torso"].rotation_euler = (0.0, math.radians(-4.0), 0.0)
        else:
            # Down/Up: alternate leg lift + subtle foreshortened arm swing
            lift_L = 0.065 if frame_idx == 1 else 0.0
            lift_R = 0.065 if frame_idx == 3 else 0.0
            bones["leg_L"].location = (-0.11, 0.0, -0.02 + lift_L)
            bones["leg_R"].location = (0.11, 0.0, -0.02 + lift_R)
            bones["arm_L"].scale = (1.0, 1.0, 0.88 if frame_idx == 1 else 1.0)
            bones["arm_R"].scale = (1.0, 1.0, 0.88 if frame_idx == 3 else 1.0)
            bones["torso"].rotation_euler = (0.0, math.radians(2.5 * math.sin(ang)), 0.0)
    elif action == "attack":
        if view_name == "right":
            # Upright tactical forward strike (windup -> lunge -> hold -> recover)
            arm_r = [22.0, -78.0, -58.0, -15.0]
            torso_r = [4.0, -8.0, -5.0, 0.0]
            leg_near = [6.0, -18.0, -12.0, 0.0]
            leg_far = [-6.0, 14.0, 10.0, 0.0]
            bones["arm_R"].rotation_euler = (0.0, math.radians(arm_r[frame_idx % 4]), 0.0)
            bones["arm_L"].rotation_euler = (0.0, math.radians(-arm_r[frame_idx % 4] * 0.35), 0.0)
            bones["torso"].rotation_euler = (0.0, math.radians(torso_r[frame_idx % 4]), 0.0)
            bones["leg_R"].rotation_euler = (0.0, math.radians(leg_near[frame_idx % 4]), 0.0)
            bones["leg_L"].rotation_euler = (0.0, math.radians(leg_far[frame_idx % 4]), 0.0)
        else:
            # Forward punch/strike in down/up without goofy side-waving
            arm_scale_z = [0.85, 1.08, 1.02, 0.95]
            arm_rot = [12.0, -24.0, -16.0, -4.0]
            torso_rot = [4.0, -6.0, -3.0, 0.0]
            bones["arm_R"].scale = (1.0, 1.0, arm_scale_z[frame_idx % 4])
            bones["arm_R"].rotation_euler = (0.0, math.radians(arm_rot[frame_idx % 4]), 0.0)
            bones["torso"].rotation_euler = (0.0, math.radians(torso_rot[frame_idx % 4]), 0.0)
            if frame_idx == 1:
                bones["leg_R"].location = (0.11, 0.0, -0.05)

def hide_all_views(views):
    for root, _ in views.values():
        root.hide_render = True
        for ch in root.children_recursive:
            ch.hide_render = True

def show_view(root):
    root.hide_render = False
    for ch in root.children_recursive:
        ch.hide_render = False

views = {
    "down": build_view_down(),
    "up": build_view_up(),
    "right": build_view_right(),
}

os.makedirs(out_dir, exist_ok=True)
for action in ["walk", "idle", "attack"]:
    for vname, (root, bones) in views.items():
        hide_all_views(views)
        show_view(root)
        for f in range(frames_per_action):
            pose_view(bones, vname, action, f, frames_per_action)
            scene.render.filepath = os.path.join(out_dir, f"{action}_{vname}_f{f}.png")
            bpy.ops.render.render(write_still=True)

print("BLENDER_2D_RENDER_OK")
'''


@app.function(image=blender_image, timeout=300)
def render_2d_sheets(frames: int = 4) -> Dict[str, bytes]:
    with tempfile.TemporaryDirectory() as tmp:
        raw_dir = Path(tmp) / "raw"
        raw_dir.mkdir(parents=True, exist_ok=True)
        script_path = Path(tmp) / "render_2d.py"
        script_path.write_text(BLENDER_2D_SCRIPT, encoding="utf-8")
        cfg = {"out_dir": str(raw_dir), "frames": frames}

        proc = subprocess.run(
            ["blender", "-b", "--factory-startup", "-P", str(script_path), "--", json.dumps(cfg)],
            capture_output=True,
            text=True,
        )
        if proc.returncode != 0:
            raise RuntimeError(f"Blender failed:\n{proc.stdout[-1500:]}\n{proc.stderr[-1500:]}")

        return {p.name: p.read_bytes() for p in sorted(raw_dir.glob("*.png"))}


def add_pixel_outline_and_ground(im, outline_rgba=(13, 15, 20, 255), target_bottom_y=62):
    """Add crisp 1px 4-connected dark pixel outline and snap feet to target_bottom_y."""
    import numpy as np
    from PIL import Image

    arr = np.array(im.convert("RGBA"))
    h, w, _ = arr.shape
    alpha = arr[:, :, 3] > 128

    # Threshold semi-alpha just in case, keep crisp pixels
    arr[~alpha] = [0, 0, 0, 0]
    arr[alpha, 3] = 255

    # 4-connected 1px outline around opaque pixels
    out = arr.copy()
    for dy, dx in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
        shifted = np.zeros_like(alpha)
        y0 = max(0, dy)
        y1 = h + min(0, dy)
        x0 = max(0, dx)
        x1 = w + min(0, dx)
        shifted[y0:y1, x0:x1] = alpha[y0 - dy:y1 - dy, x0 - dx:x1 - dx]
        border = shifted & (~alpha)
        out[border] = outline_rgba

    res = Image.fromarray(out, "RGBA")
    bbox = res.getbbox()
    if bbox:
        # Anchor bottom edge at target_bottom_y (e.g. 62 in 64x64)
        shift_y = target_bottom_y - bbox[3]
        if shift_y != 0:
            canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))
            canvas.paste(res, (0, shift_y))
            res = canvas
    return res


def assemble_sheets(raw_files: Dict[str, bytes], out_dir: Path, frames: int = 4) -> None:
    import io
    from PIL import Image, ImageDraw

    out_dir.mkdir(parents=True, exist_ok=True)
    actions = ["walk", "idle", "attack"]
    dirs = ["down", "right", "up", "left"]

    preview_rows: List[tuple[str, List[Image.Image]]] = []
    for action in actions:
        for d in dirs:
            src_d = "right" if d == "left" else d
            strip = Image.new("RGBA", (64 * frames, 64), (0, 0, 0, 0))
            row_imgs: List[Image.Image] = []
            for f in range(frames):
                key = f"{action}_{src_d}_f{f}.png"
                im = Image.open(io.BytesIO(raw_files[key])).convert("RGBA")
                if d == "left":
                    im = im.transpose(Image.FLIP_LEFT_RIGHT)
                im = add_pixel_outline_and_ground(im)
                strip.paste(im, (f * 64, 0))
                row_imgs.append(im)
            strip.save(out_dir / f"custom_hero_{action}_{d}.png")
            preview_rows.append((f"{action}_{d}".upper(), row_imgs))

    # Build crisp zoomed preview (2x)
    scale = 2
    cw, ch = 64 * scale, 64 * scale
    label_w = 150
    sheet = Image.new("RGBA", (label_w + cw * frames, 36 + ch * len(preview_rows)), (24, 27, 34, 255))
    draw = ImageDraw.Draw(sheet)
    for f in range(frames):
        draw.text((label_w + f * cw + 52, 10), f"F{f}", fill=(200, 210, 225, 255))
    for r_idx, (label, imgs) in enumerate(preview_rows):
        y = 36 + r_idx * ch
        draw.text((12, y + ch // 2 - 6), label, fill=(210, 220, 235, 255))
        for f_idx, im in enumerate(imgs):
            zoomed = im.resize((cw, ch), Image.Resampling.NEAREST)
            sheet.paste(zoomed, (label_w + f_idx * cw, y), zoomed)
    sheet.save(out_dir / "preview_2d.png")


@app.local_entrypoint()
def main(
    out_dir: str = "tools/ai_dev/out/modal_swat_2d",
    frames: int = 4,
):
    print(f"Rendering True-2D Blender cutout sheets on Modal (frames={frames})...")
    raw_files = render_2d_sheets.remote(frames=frames)
    out_path = Path(out_dir)
    assemble_sheets(raw_files, out_path, frames=frames)
    print(f"Saved 12 True-2D sheets + preview_2d.png to {out_path}")
