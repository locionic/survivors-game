"""Modal.com serverless headless Blender 3D-to-16-bit Zombie & Boss Sprite Sheet Generator.

Generates cohesive 3-Band Toon + Cavity AO sprite sheets matching the 4 playable operators
(`modal_split_operator.py`) for all 8 undead archetypes:
  Standard (64x64 cell, 256x832 atlas = 4 cols x 13 rows):
    walker, runner, bloater, spitter, breacher, screamer
  Bosses (96x96 cell, 384x1248 atlas = 4 cols x 13 rows):
    night_boss (also used by alpha), juggernaut_boss

Atlas Layout (4 cols x 13 rows):
  Rows  0..3 : walk_right, walk_down, walk_left, walk_up       (4 frames, frame 1 = neutral)
  Rows  4..7 : attack_right, attack_down, attack_left, attack_up (3 frames: windup -> strike -> follow)
  Rows  8..11: hurt_right, hurt_down, hurt_left, hurt_up       (2 frames: recoil -> recover)
  Row   12   : prone_right (cols 0..1), prone_left (cols 2..3) (toppled crawler/floor pose)

Usage:
  modal run tools/ai_dev/modal_zombie_sheets.py
  modal run tools/ai_dev/modal_zombie_sheets.py --kind walker
  modal run tools/ai_dev/modal_zombie_sheets.py --install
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

app = modal.App("z-survivor-zombie-sheets")

blender_image = (
    modal.Image.debian_slim(python_version="3.11")
    .apt_install("blender", "libgl1", "libglib2.0-0", "libxi6", "libxrender1")
    .pip_install("pillow", "numpy")
)

ZOMBIE_SPECS: Dict[str, Dict[str, Any]] = {
    "walker": {
        "id": "walker",
        "tres_name": "zombie_walker_spriteframes.tres",
        "sheet_name": "custom_zombie_walker_sheet.png",
        "cell_size": 64,
        "ortho_scale": 1.98,
        "walk_fps": 6.5,
        "attack_fps": 11.0,
        "body_scale": [1.0, 1.0, 1.0],
        "hunch_deg": 14.0,
        "variant": "walker",
        "palette": {
            "skin":       ["#2C4434", "#4E7458", "#7AA682", "#A4CCA8"],  # Necrotic slate-green flesh
            "clothes":    ["#232824", "#3E483E", "#5F6E5E", "#849682"],  # Tattered olive-grey jacket
            "pants":      ["#181C24", "#2B3242", "#434E66"],             # Faded navy trousers
            "armor":      ["#2E1E1C", "#54342E", "#7E4E46"],             # Exposed torn blood-stained cloth
            "glow":       ["#7A1818", "#C82E2E", "#FF6B6B"],             # Sunken bloodshot eyes / wounds
            "boot":       ["#121318", "#232630", "#3A4050"],
        },
    },
    "runner": {
        "id": "runner",
        "tres_name": "zombie_runner_spriteframes.tres",
        "sheet_name": "custom_zombie_runner_sheet.png",
        "cell_size": 64,
        "ortho_scale": 1.98,
        "walk_fps": 11.0,
        "attack_fps": 14.0,
        "body_scale": [0.88, 0.88, 1.02],
        "hunch_deg": 24.0,
        "variant": "runner",
        "palette": {
            "skin":       ["#4A2628", "#7E4244", "#B2686A", "#DA9292"],  # Flushed crimson-pale infected flesh
            "clothes":    ["#3A1418", "#6C2228", "#A23840", "#CE5C64"],  # Bloodied crimson hoodie
            "pants":      ["#1A181E", "#302C38", "#4A4456"],             # Torn dark track pants
            "armor":      ["#5A1216", "#9E2028", "#E0424A"],             # Fresh gore streaks / claws
            "glow":       ["#B82A12", "#FF5A24", "#FFE066"],             # Feral glowing amber eyes
            "boot":       ["#16141A", "#2C2832", "#484250"],
        },
    },
    "bloater": {
        "id": "bloater",
        "tres_name": "zombie_bloater_spriteframes.tres",
        "sheet_name": "custom_zombie_bloater_sheet.png",
        "cell_size": 64,
        "ortho_scale": 2.15,
        "walk_fps": 5.0,
        "attack_fps": 9.0,
        "body_scale": [1.34, 1.28, 1.04],
        "hunch_deg": 10.0,
        "variant": "bloater",
        "palette": {
            "skin":       ["#2A3C20", "#4A6834", "#729A4E", "#9AC470"],  # Swollen mottled toxic flesh
            "clothes":    ["#262030", "#443A54", "#66587C"],             # Burst purple-grey shirt scraps
            "pants":      ["#1B1E24", "#323844", "#4D5668"],             # Stretched work trousers
            "armor":      ["#32421A", "#5C782C", "#8AA846"],             # Bilious swollen fat folds
            "glow":       ["#269422", "#5AE842", "#C4FF7A"],             # Glowing toxic bio-pustules
            "boot":       ["#161816", "#2A2E2A", "#444A44"],
        },
    },
    "spitter": {
        "id": "spitter",
        "tres_name": "zombie_spitter_spriteframes.tres",
        "sheet_name": "custom_zombie_spitter_sheet.png",
        "cell_size": 64,
        "ortho_scale": 1.98,
        "walk_fps": 7.5,
        "attack_fps": 12.0,
        "body_scale": [0.92, 0.94, 1.0],
        "hunch_deg": 22.0,
        "variant": "spitter",
        "palette": {
            "skin":       ["#2C3E2A", "#4C6A46", "#749A6A", "#9EC490"],  # Acid-burned necrotic skin
            "clothes":    ["#3A483E", "#647C6A", "#96B29C", "#C2DEC8"],  # Stained lab / hazmat coat
            "pants":      ["#18201E", "#2C3A36", "#465A54"],             # Dark hazmat pants
            "armor":      ["#385A18", "#689E28", "#9AE044"],             # Dripping bile streaks
            "glow":       ["#48B010", "#94F424", "#EAFF82"],             # Glowing acid jaw & throat sac
            "boot":       ["#141A18", "#26302C", "#3E4C46"],
        },
    },
    "breacher": {
        "id": "breacher",
        "tres_name": "zombie_breacher_spriteframes.tres",
        "sheet_name": "custom_zombie_breacher_sheet.png",
        "cell_size": 64,
        "ortho_scale": 2.15,
        "walk_fps": 5.5,
        "attack_fps": 10.0,
        "body_scale": [1.24, 1.18, 1.08],
        "hunch_deg": 12.0,
        "variant": "breacher",
        "palette": {
            "skin":       ["#28343E", "#465868", "#6B8296", "#92ACC0"],  # Grey-blue undead flesh
            "clothes":    ["#141E36", "#24365E", "#3B568E", "#5A7CB8"],  # Cracked riot SWAT fatigues
            "pants":      ["#101628", "#1E2A48", "#324470"],             # Armored riot greaves
            "armor":      ["#1A202C", "#344054", "#586A86", "#8298B8"],  # Heavy steel riot armor & helmet
            "glow":       ["#A82610", "#F04E24", "#FFA056"],             # Cracked glowing orange visor / rage
            "boot":       ["#101218", "#202430", "#383E4E"],
        },
    },
    "screamer": {
        "id": "screamer",
        "tres_name": "zombie_screamer_spriteframes.tres",
        "sheet_name": "custom_zombie_screamer_sheet.png",
        "cell_size": 64,
        "ortho_scale": 1.98,
        "walk_fps": 9.0,
        "attack_fps": 13.0,
        "body_scale": [0.84, 0.84, 1.04],
        "hunch_deg": 10.0,
        "variant": "screamer",
        "palette": {
            "skin":       ["#484A58", "#7A7E92", "#AEBAD0", "#DAE4F4"],  # Pale corpse-blue gaunt flesh
            "clothes":    ["#383644", "#5E5A70", "#8A84A0", "#B4AECC"],  # Tattered asylum gown
            "pants":      ["#24222E", "#3E3A4E", "#5C5672"],             # Pale tattered lower gown
            "armor":      ["#641624", "#A8263E", "#E84C68"],             # Bloodied throat & hands
            "glow":       ["#B01228", "#FF2A4A", "#FF9EB0"],             # Glowing crimson shriek maw
            "boot":       ["#1A1820", "#2E2A36", "#484254"],
        },
    },
    "night_boss": {
        "id": "night_boss",
        "tres_name": "night_boss_spriteframes.tres",
        "sheet_name": "custom_night_boss_sheet.png",
        "cell_size": 128,
        "ortho_scale": 2.95,
        "walk_fps": 5.5,
        "attack_fps": 10.0,
        "body_scale": [1.46, 1.36, 1.24],
        "hunch_deg": 16.0,
        "variant": "night_boss",
        "palette": {
            "skin":       ["#203028", "#385644", "#588268", "#7EB090"],  # Mutated dark alpha hide
            "clothes":    ["#181A24", "#2C3042", "#464C68"],             # Shredded tactical harness
            "pants":      ["#14161E", "#242838", "#3A4058"],             # Heavy lower hide/rags
            "armor":      ["#322E28", "#5A5246", "#887C6A", "#B4A690"],  # Ossified bone plates & spikes
            "glow":       ["#189E44", "#38EE74", "#B8FFCE"],             # Glowing emerald Bio-Core & eyes
            "boot":       ["#101216", "#20242C", "#343A46"],
        },
    },
    "juggernaut_boss": {
        "id": "juggernaut_boss",
        "tres_name": "juggernaut_boss_spriteframes.tres",
        "sheet_name": "custom_juggernaut_boss_sheet.png",
        "cell_size": 128,
        "ortho_scale": 3.00,
        "walk_fps": 5.0,
        "attack_fps": 9.5,
        "body_scale": [1.56, 1.44, 1.28],
        "hunch_deg": 14.0,
        "variant": "juggernaut_boss",
        "palette": {
            "skin":       ["#2E282A", "#504448", "#78666C", "#9E8A90"],  # Scarred charcoal brute skin
            "clothes":    ["#22242C", "#3C404E", "#5C6276", "#828AA4"],  # Heavy industrial steel plates
            "pants":      ["#181A20", "#2C303C", "#444A5C"],             # Armored leg plating
            "armor":      ["#7C460E", "#CC7618", "#F8A832", "#FFD670"],  # Industrial hazard amber trim
            "glow":       ["#B8280E", "#FF541E", "#FFD060"],             # Molten reactor core & visor
            "boot":       ["#121418", "#262A32", "#404654"],
        },
    },
    "cryo_boss": {
        "id": "cryo_boss",
        "tres_name": "cryo_boss_spriteframes.tres",
        "sheet_name": "custom_cryo_boss_sheet.png",
        "cell_size": 128,
        "ortho_scale": 2.95,
        "walk_fps": 5.5,
        "attack_fps": 10.5,
        "body_scale": [1.44, 1.34, 1.26],
        "hunch_deg": 15.0,
        "variant": "cryo_boss",
        "palette": {
            "skin":       ["#162A38", "#284B62", "#42789A", "#6EA8CA"],  # Cryo-frosted obsidian hide
            "clothes":    ["#121C28", "#203246", "#35506C", "#527496"],  # Cracked lab containment suit
            "pants":      ["#0E1622", "#1A283C", "#2A405C"],             # Insulated cryo greaves
            "armor":      ["#18647C", "#28A2C6", "#58DCF8", "#B8F8FF"],  # Jagged glacial crystal shards
            "glow":       ["#0891B2", "#22D3EE", "#E0FCFF"],             # Bioluminescent Cryo-Core & eyes
            "boot":       ["#0E1218", "#1C2430", "#303E50"],
        },
    },
}


BLENDER_ZOMBIE_SCRIPT = r'''
import bpy
import json
import math
import os
import sys
from mathutils import Euler, Vector

argv = sys.argv
args = argv[argv.index("--") + 1:] if "--" in argv else []
cfg = json.loads(args[0])
out_dir = cfg["out_dir"]
spec = cfg["spec"]
pal = spec["palette"]
variant = spec["variant"]
cell_size = int(spec["cell_size"])
render_res = cell_size * 2  # 2x supersampled -> NEAREST downscale + 1px outline

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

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


def make_toon_mat(name, hex_stops, ao_strength=0.40, emissive_boost=0.0, hi_pos=0.74, rim_thresh=0.78):
    shadow_lin = hex_to_linear_rgb(hex_stops[0])
    mid_lin = hex_to_linear_rgb(hex_stops[1])
    hi_lin = hex_to_linear_rgb(hex_stops[2])
    rim_lin = hex_to_linear_rgb(hex_stops[3]) if len(hex_stops) >= 4 else None
    crease_lin = (shadow_lin[0] * 0.50, shadow_lin[1] * 0.54, shadow_lin[2] * 0.64)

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


glow_boost = 0.30 if variant in ("bloater", "spitter", "screamer", "night_boss", "juggernaut_boss") else 0.14
MATS = {
    "skin":    make_toon_mat("skin",    pal["skin"],    ao_strength=0.36),
    "clothes": make_toon_mat("clothes", pal["clothes"], ao_strength=0.40),
    "pants":   make_toon_mat("pants",   pal["pants"],   ao_strength=0.38),
    "armor":   make_toon_mat("armor",   pal["armor"],   ao_strength=0.35),
    "glow":    make_toon_mat("glow",    pal["glow"],    ao_strength=0.0, emissive_boost=glow_boost, hi_pos=0.66),
    "boot":    make_toon_mat("boot",    pal["boot"],    ao_strength=0.35),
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


# Rig hierarchy: CharRoot (yaw + prone tilt) -> Pelvis/Legs + UpperRoot (hunch + arm pivots)
char_root = bpy.data.objects.new("CharRoot", None)
scene.collection.objects.link(char_root)

body_pivot = bpy.data.objects.new("BodyPivot", None)
scene.collection.objects.link(body_pivot)
body_pivot.parent = char_root

bsx, bsy, bsz = spec["body_scale"]
body_pivot.scale = (bsx, bsy, bsz)

# Pelvis & articulated legs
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

    add_cyl(f"shin_{side}", knee, (0.0, 0.0, -0.13), 0.09, 0.26, MATS["skin"] if variant in ("runner", "screamer") else MATS["pants"])
    add_rounded_box(f"boot_{side}", knee, (0.0, -0.05, -0.28), (0.16, 0.26, 0.14), MATS["boot"], bevel_w=0.025)
    leg_pivots[side] = (hip, knee)

# Upper torso pivot (at waist z=0.72)
upper_root = bpy.data.objects.new("UpperRoot", None)
upper_root.location = (0.0, 0.0, 0.72)
scene.collection.objects.link(upper_root)
upper_root.parent = body_pivot

# Torso core (relative to upper_root z=0.72)
torso_w = 0.50 if variant != "bloater" else 0.60
torso_d = 0.30 if variant != "bloater" else 0.44
add_rounded_box("torso", upper_root, (0.0, 0.0, 0.24), (torso_w, torso_d, 0.44), MATS["clothes"], bevel_w=0.05)

# Archetype torso details
if variant == "walker":
    add_rounded_box("torn_chest", upper_root, (0.06, -0.13, 0.25), (0.20, 0.08, 0.22), MATS["skin"], bevel_w=0.02)
    add_rounded_box("gore_rib", upper_root, (0.06, -0.145, 0.24), (0.12, 0.06, 0.14), MATS["armor"], bevel_w=0.015)
elif variant == "runner":
    add_rounded_box("hood_collar", upper_root, (0.0, 0.04, 0.44), (0.42, 0.30, 0.14), MATS["clothes"], bevel_w=0.03)
    add_rounded_box("chest_slash", upper_root, (-0.05, -0.14, 0.25), (0.22, 0.06, 0.18), MATS["armor"], bevel_w=0.015)
elif variant == "bloater":
    add_sphere("gut_swell", upper_root, (0.02, -0.15, 0.14), (0.26, 0.22, 0.22), MATS["armor"])
    for px, py, pz, pr in [(-0.18, -0.16, 0.32, 0.085), (0.16, -0.19, 0.20, 0.095), (0.0, 0.18, 0.30, 0.09), (-0.14, 0.16, 0.16, 0.075)]:
        add_sphere("pustule", upper_root, (px, py, pz), (pr, pr, pr), MATS["glow"])
elif variant == "spitter":
    add_sphere("acid_sac", upper_root, (0.0, -0.17, 0.34), (0.14, 0.12, 0.13), MATS["glow"])
    add_rounded_box("coat_flap", upper_root, (0.0, 0.06, 0.02), (0.46, 0.26, 0.16), MATS["clothes"], bevel_w=0.02)
elif variant == "breacher":
    add_rounded_box("riot_vest", upper_root, (0.0, -0.02, 0.25), (0.54, 0.34, 0.38), MATS["armor"], bevel_w=0.04)
    add_rounded_box("pauldron_L", upper_root, (0.31, 0.0, 0.38), (0.18, 0.24, 0.18), MATS["armor"], bevel_w=0.03)
    add_rounded_box("pauldron_R", upper_root, (-0.31, 0.0, 0.38), (0.18, 0.24, 0.18), MATS["armor"], bevel_w=0.03)
elif variant == "screamer":
    add_rounded_box("blood_bib", upper_root, (0.0, -0.13, 0.26), (0.24, 0.06, 0.24), MATS["armor"], bevel_w=0.015)
elif variant == "night_boss":
    add_sphere("bio_core", upper_root, (0.0, -0.17, 0.28), (0.15, 0.11, 0.15), MATS["glow"])
    add_rounded_box("bone_plate_L", upper_root, (0.31, -0.02, 0.39), (0.20, 0.26, 0.20), MATS["armor"], bevel_w=0.03)
    add_rounded_box("bone_plate_R", upper_root, (-0.31, -0.02, 0.39), (0.20, 0.26, 0.20), MATS["armor"], bevel_w=0.03)
    for sz in (0.16, 0.30, 0.42):
        add_sphere("spine_cyst", upper_root, (0.0, 0.18, sz), (0.075, 0.085, 0.075), MATS["glow"])
elif variant == "juggernaut_boss":
    add_rounded_box("jug_chest", upper_root, (0.0, -0.02, 0.26), (0.58, 0.38, 0.42), MATS["clothes"], bevel_w=0.04)
    add_sphere("reactor_core", upper_root, (0.0, -0.21, 0.27), (0.12, 0.08, 0.12), MATS["glow"])
    add_rounded_box("hazard_L", upper_root, (0.33, 0.0, 0.39), (0.22, 0.28, 0.22), MATS["armor"], bevel_w=0.03)
    add_rounded_box("hazard_R", upper_root, (-0.33, 0.0, 0.39), (0.22, 0.28, 0.22), MATS["armor"], bevel_w=0.03)
elif variant == "cryo_boss":
    add_rounded_box("cryo_chest", upper_root, (0.0, -0.02, 0.26), (0.54, 0.34, 0.40), MATS["clothes"], bevel_w=0.04)
    add_sphere("cryo_core", upper_root, (0.0, -0.19, 0.28), (0.14, 0.10, 0.15), MATS["glow"])
    add_rounded_box("cryo_spire_L", upper_root, (0.32, 0.02, 0.44), (0.16, 0.20, 0.32), MATS["armor"], rot=(0.1, 0.28, 0.0), bevel_w=0.02)
    add_rounded_box("cryo_spire_R", upper_root, (-0.32, 0.02, 0.44), (0.16, 0.20, 0.32), MATS["armor"], rot=(0.1, -0.28, 0.0), bevel_w=0.02)
    for sz in (0.16, 0.32, 0.46):
        add_rounded_box("dorsal_crystal", upper_root, (0.0, 0.19, sz), (0.08, 0.14, 0.12), MATS["armor"], rot=(-0.35, 0.0, 0.0), bevel_w=0.015)

# Head & Eyes / Maw / Helmet
head_root = bpy.data.objects.new("HeadRoot", None)
head_root.location = (0.0, -0.04, 0.56)
scene.collection.objects.link(head_root)
head_root.parent = upper_root

add_sphere("head", head_root, (0.0, 0.0, 0.14), (0.23, 0.23, 0.24), MATS["skin"])
if variant == "breacher":
    add_rounded_box("riot_helm", head_root, (0.0, 0.02, 0.18), (0.50, 0.50, 0.38), MATS["armor"], bevel_w=0.06)
    add_rounded_box("cracked_visor", head_root, (0.0, -0.22, 0.15), (0.34, 0.08, 0.12), MATS["glow"], bevel_w=0.015)
elif variant == "juggernaut_boss":
    add_rounded_box("jug_helm", head_root, (0.0, 0.01, 0.18), (0.52, 0.50, 0.42), MATS["clothes"], bevel_w=0.06)
    add_rounded_box("jug_visor", head_root, (0.0, -0.23, 0.16), (0.34, 0.07, 0.10), MATS["glow"], bevel_w=0.015)
elif variant in ("screamer", "spitter"):
    add_sphere("eye_L", head_root, (0.09, -0.20, 0.18), (0.045, 0.04, 0.045), MATS["glow"])
    add_sphere("eye_R", head_root, (-0.09, -0.20, 0.18), (0.045, 0.04, 0.045), MATS["glow"])
    add_sphere("gaping_maw", head_root, (0.0, -0.21, 0.05), (0.11, 0.09, 0.11), MATS["glow"])
else:
    add_sphere("eye_L", head_root, (0.085, -0.20, 0.16), (0.042, 0.038, 0.042), MATS["glow"])
    add_sphere("eye_R", head_root, (-0.085, -0.20, 0.16), (0.042, 0.038, 0.042), MATS["glow"])
    if variant in ("night_boss", "cryo_boss"):
        horn_mat = MATS["glow"] if variant == "cryo_boss" else MATS["armor"]
        add_rounded_box("horns_L", head_root, (0.16, 0.04, 0.30), (0.09, 0.12, 0.22), horn_mat, rot=(0.2, 0.3, 0.0), bevel_w=0.02)
        add_rounded_box("horns_R", head_root, (-0.16, 0.04, 0.30), (0.09, 0.12, 0.22), horn_mat, rot=(0.2, -0.3, 0.0), bevel_w=0.02)

# Articulated Arms (reach forward along -Y in zombie shambling / clawing posture)
arm_pivots = {}
for side, sx in (("L", 1.0), ("R", -1.0)):
    sh = bpy.data.objects.new(f"sh_{side}", None)
    sh.location = ((torso_w * 0.5 + 0.06) * sx, -0.02, 0.37)
    scene.collection.objects.link(sh)
    sh.parent = upper_root

    is_big_claw = (variant in ("night_boss", "cryo_boss") and side == "R")
    arm_r = 0.125 if is_big_claw else 0.095
    arm_mat = MATS["armor"] if variant in ("breacher", "juggernaut_boss", "cryo_boss") else MATS["clothes"]
    add_cyl(f"uarm_{side}", sh, (0.0, -0.16, -0.04), arm_r, 0.34, arm_mat, rot=(math.radians(82.0), 0.0, 0.0))
    add_cyl(f"farm_{side}", sh, (0.0, -0.36, -0.06), arm_r * 0.92, 0.28, MATS["skin"], rot=(math.radians(88.0), 0.0, 0.0))
    hand_r = (0.12, 0.14, 0.10) if is_big_claw else (0.09, 0.11, 0.085)
    add_sphere(f"hand_{side}", sh, (0.0, -0.50, -0.07), hand_r, MATS["armor"] if variant == "runner" or is_big_claw else MATS["skin"])
    arm_pivots[side] = sh


def set_pose(yaw_deg, walk_phase, state, state_f):
    char_root.location = (0.0, 0.0, 0.0)
    char_root.rotation_euler = Euler((0.0, 0.0, math.radians(yaw_deg)), "XYZ")

    # Reset limb pivots (+X rotation pitches +Z head/torso forward toward -Y)
    hunch = math.radians(float(spec["hunch_deg"]))
    upper_root.rotation_euler = Euler((hunch, 0.0, 0.0), "XYZ")
    head_root.rotation_euler = Euler((-hunch * 0.45, 0.0, 0.0), "XYZ")
    body_pivot.location = (0.0, 0.0, 0.0)

    # Default leg stance
    swing = math.sin(walk_phase) * 0.52
    leg_pivots["L"][0].rotation_euler = Euler((swing, 0.0, 0.0), "XYZ")
    leg_pivots["R"][0].rotation_euler = Euler((-swing, 0.0, 0.0), "XYZ")
    leg_pivots["L"][1].rotation_euler = Euler((-max(0.0, swing) * 0.55, 0.0, 0.0), "XYZ")
    leg_pivots["R"][1].rotation_euler = Euler((-max(0.0, -swing) * 0.55, 0.0, 0.0), "XYZ")
    body_pivot.location.z = abs(math.sin(walk_phase)) * 0.04

    # Default shambling arms (asymmetric reach)
    arm_sway = math.sin(walk_phase) * 0.18
    arm_pivots["L"].rotation_euler = Euler((0.10 + arm_sway, 0.0, math.radians(-8.0)), "XYZ")
    arm_pivots["R"].rotation_euler = Euler((-0.08 - arm_sway, 0.0, math.radians(8.0)), "XYZ")

    if state == "attack":
        # state_f: 0=windup (lean back, arms raised), 1=lunge forward, 2=follow-through
        if state_f == 0:
            upper_root.rotation_euler = Euler((math.radians(-14.0), 0.0, math.radians(-10.0)), "XYZ")
            arm_pivots["L"].rotation_euler = Euler((math.radians(-42.0), 0.0, math.radians(-22.0)), "XYZ")
            arm_pivots["R"].rotation_euler = Euler((math.radians(-46.0), 0.0, math.radians(22.0)), "XYZ")
        elif state_f == 1:
            if variant == "screamer":
                upper_root.rotation_euler = Euler((math.radians(-18.0), 0.0, 0.0), "XYZ")
                arm_pivots["L"].rotation_euler = Euler((math.radians(-28.0), 0.0, math.radians(-48.0)), "XYZ")
                arm_pivots["R"].rotation_euler = Euler((math.radians(-28.0), 0.0, math.radians(48.0)), "XYZ")
                head_root.rotation_euler = Euler((math.radians(-26.0), 0.0, 0.0), "XYZ")
            else:
                upper_root.rotation_euler = Euler((math.radians(32.0), 0.0, math.radians(10.0)), "XYZ")
                arm_pivots["L"].rotation_euler = Euler((math.radians(24.0), 0.0, math.radians(14.0)), "XYZ")
                arm_pivots["R"].rotation_euler = Euler((math.radians(26.0), 0.0, math.radians(-14.0)), "XYZ")
        else:
            upper_root.rotation_euler = Euler((math.radians(20.0), 0.0, 0.0), "XYZ")
            arm_pivots["L"].rotation_euler = Euler((math.radians(12.0), 0.0, 0.0), "XYZ")
            arm_pivots["R"].rotation_euler = Euler((math.radians(10.0), 0.0, 0.0), "XYZ")
    elif state == "hurt":
        # state_f: 0=snap back, 1=recover
        snap = -24.0 if state_f == 0 else -10.0
        upper_root.rotation_euler = Euler((math.radians(snap), math.radians(8.0 if state_f == 0 else 0.0), 0.0), "XYZ")
        arm_pivots["L"].rotation_euler = Euler((math.radians(-26.0), 0.0, math.radians(-28.0)), "XYZ")
        arm_pivots["R"].rotation_euler = Euler((math.radians(-22.0), 0.0, math.radians(28.0)), "XYZ")
    elif state == "prone":
        # Toppled horizontally on ground, centered around cam_target (0, 0, 0.88)
        prone_sign = 1.0 if state_f < 2 else -1.0
        crawl_twitch = 0.22 if (state_f % 2 == 1) else -0.10
        char_root.location = (-0.72 * prone_sign, 0.0, 0.88)
        char_root.rotation_euler = Euler((math.radians(14.0), math.radians(84.0 * prone_sign), 0.0), "XYZ")
        upper_root.rotation_euler = Euler((math.radians(10.0), 0.0, 0.0), "XYZ")
        arm_pivots["L"].rotation_euler = Euler((crawl_twitch, 0.0, math.radians(-18.0)), "XYZ")
        arm_pivots["R"].rotation_euler = Euler((-crawl_twitch, 0.0, math.radians(18.0)), "XYZ")

    bpy.context.view_layer.update()


os.makedirs(out_dir, exist_ok=True)
# Engine mapping: right=0 -> yaw=+90, down=+90 -> yaw=0, left=180 -> yaw=-90, up=270 -> yaw=180
DIRS = [("right", 90.0), ("down", 0.0), ("left", -90.0), ("up", 180.0)]
WALK_PHASES = [0.65 * math.pi, 0.0, -0.65 * math.pi, math.pi]

# Walk (4x4)
for d_name, yaw in DIRS:
    for f_i, wp in enumerate(WALK_PHASES):
        set_pose(yaw, wp, "walk", f_i)
        scene.render.filepath = os.path.join(out_dir, f"walk_{d_name}_{f_i}.png")
        bpy.ops.render.render(write_still=True)

# Attack (4x3)
for d_name, yaw in DIRS:
    for f_i in range(3):
        set_pose(yaw, 0.35, "attack", f_i)
        scene.render.filepath = os.path.join(out_dir, f"attack_{d_name}_{f_i}.png")
        bpy.ops.render.render(write_still=True)

# Hurt (4x2)
for d_name, yaw in DIRS:
    for f_i in range(2):
        set_pose(yaw, 0.0, "hurt", f_i)
        scene.render.filepath = os.path.join(out_dir, f"hurt_{d_name}_{f_i}.png")
        bpy.ops.render.render(write_still=True)

# Prone (4 frames: 0..1 right, 2..3 left)
for f_i in range(4):
    set_pose(0.0, 0.0, "prone", f_i)
    scene.render.filepath = os.path.join(out_dir, f"prone_{f_i}.png")
    bpy.ops.render.render(write_still=True)

print("ZOMBIE_BLENDER_OK", variant)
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


@app.function(image=blender_image, cpu=4.0, timeout=300)
def render_zombie_sheet(spec: Dict[str, Any]) -> Dict[str, Any]:
    from PIL import Image

    cell_size = int(spec["cell_size"])
    dirs = ["right", "down", "left", "up"]
    # 4 cols x 13 rows
    sheet = Image.new("RGBA", (cell_size * 4, cell_size * 13), (0, 0, 0, 0))

    with tempfile.TemporaryDirectory() as tmp:
        script_path = Path(tmp) / "render_zombie.py"
        render_out = Path(tmp) / "frames"
        script_path.write_text(BLENDER_ZOMBIE_SCRIPT, encoding="utf-8")
        cfg = json.dumps({"out_dir": str(render_out), "spec": spec})
        proc = subprocess.run(
            ["blender", "-b", "--python-exit-code", "1", "--python", str(script_path), "--", cfg],
            capture_output=True,
            text=True,
        )
        if proc.returncode != 0:
            raise RuntimeError(
                f"Blender failed for {spec['id']} (rc={proc.returncode}):\n{proc.stderr[-1500:]}"
            )
        print(proc.stdout[-240:])

        # Rows 0..3: walk
        for r_i, d_name in enumerate(dirs):
            for c_i in range(4):
                raw = (render_out / f"walk_{d_name}_{c_i}.png").read_bytes()
                fr = Image.open(io.BytesIO(_postprocess_pixel_frame(raw, cell_size))).convert("RGBA")
                sheet.paste(fr, (c_i * cell_size, r_i * cell_size), fr)

        # Rows 4..7: attack (3 frames)
        for r_i, d_name in enumerate(dirs):
            for c_i in range(3):
                raw = (render_out / f"attack_{d_name}_{c_i}.png").read_bytes()
                fr = Image.open(io.BytesIO(_postprocess_pixel_frame(raw, cell_size))).convert("RGBA")
                sheet.paste(fr, (c_i * cell_size, (4 + r_i) * cell_size), fr)

        # Rows 8..11: hurt (2 frames)
        for r_i, d_name in enumerate(dirs):
            for c_i in range(2):
                raw = (render_out / f"hurt_{d_name}_{c_i}.png").read_bytes()
                fr = Image.open(io.BytesIO(_postprocess_pixel_frame(raw, cell_size))).convert("RGBA")
                sheet.paste(fr, (c_i * cell_size, (8 + r_i) * cell_size), fr)

        # Row 12: prone (0..1 right, 2..3 left)
        for c_i in range(4):
            raw = (render_out / f"prone_{c_i}.png").read_bytes()
            fr = Image.open(io.BytesIO(_postprocess_pixel_frame(raw, cell_size))).convert("RGBA")
            sheet.paste(fr, (c_i * cell_size, 12 * cell_size), fr)

    buf = io.BytesIO()
    sheet.save(buf, format="PNG")
    return {"id": spec["id"], "sheet_png": buf.getvalue()}


def _build_spriteframes_tres(spec: Dict[str, Any]) -> str:
    cell = int(spec["cell_size"])
    sheet_path = f"res://assets/textures/custom/{spec['sheet_name']}"
    walk_fps = float(spec["walk_fps"])
    atk_fps = float(spec["attack_fps"])
    all_dirs = ["right", "down", "left", "up"]
    emit_dirs = ["right", "left"] if spec["id"] in ("night_boss", "juggernaut_boss", "cryo_boss") else all_dirs

    subresources: List[str] = []
    anims: List[str] = []

    def add_sub(sub_id: str, col: int, row: int) -> None:
        x = col * cell
        y = row * cell
        subresources.append(
            f'[sub_resource type="AtlasTexture" id="{sub_id}"]\n'
            f'atlas = ExtResource("1")\n'
            f'region = Rect2({x}, {y}, {cell}, {cell})'
        )

    def add_anim(name: str, frame_ids: List[str], loop: bool, speed: float) -> None:
        entries = ", ".join(
            f'{{\n"duration": 1.0,\n"texture": SubResource("{fid}")\n}}'
            for fid in frame_ids
        )
        anims.append(
            f'{{\n"frames": [{entries}],\n"loop": {"true" if loop else "false"},\n'
            f'"name": &"{name}",\n"speed": {speed}\n}}'
        )

    # Walk (rows 0..3, 4 frames each)
    for r_i, d_name in enumerate(all_dirs):
        if d_name not in emit_dirs:
            continue
        fids = []
        for c_i in range(4):
            fid = f"walk_{d_name}_{c_i}"
            add_sub(fid, c_i, r_i)
            fids.append(fid)
        add_anim(f"walk_{d_name}", fids, True, walk_fps)

    # Attack (rows 4..7, 3 frames each)
    for r_i, d_name in enumerate(all_dirs):
        if d_name not in emit_dirs:
            continue
        fids = []
        for c_i in range(3):
            fid = f"attack_{d_name}_{c_i}"
            add_sub(fid, c_i, 4 + r_i)
            fids.append(fid)
        add_anim(f"attack_{d_name}", fids, False, atk_fps)

    # Hurt (rows 8..11, 2 frames each)
    for r_i, d_name in enumerate(all_dirs):
        if d_name not in emit_dirs:
            continue
        fids = []
        for c_i in range(2):
            fid = f"hurt_{d_name}_{c_i}"
            add_sub(fid, c_i, 8 + r_i)
            fids.append(fid)
        add_anim(f"hurt_{d_name}", fids, False, 10.0)

    # Prone (row 12: right 0..1, left 2..3)
    for idx, pname in enumerate(["prone_right", "prone_left"]):
        fids = []
        for c_i in range(2):
            fid = f"{pname}_{c_i}"
            add_sub(fid, idx * 2 + c_i, 12)
            fids.append(fid)
        add_anim(pname, fids, True, 4.0)

    load_steps = 2 + len(subresources)
    lines = [
        f'[gd_resource type="SpriteFrames" load_steps={load_steps} format=3]',
        "",
        f'[ext_resource type="Texture2D" path="{sheet_path}" id="1"]',
        "",
        "\n\n".join(subresources),
        "",
        "[resource]",
        "animations = [" + ", ".join(anims) + "]",
        "",
    ]
    return "\n".join(lines)


@app.local_entrypoint()
def main(kind: str = "all", install: bool = True) -> None:
    from PIL import Image, ImageDraw, ImageFont

    if kind == "all":
        kind_list = list(ZOMBIE_SPECS.keys())
    elif kind in ZOMBIE_SPECS:
        kind_list = [kind]
    else:
        raise ValueError(f"Unknown zombie kind '{kind}'. Choose from ['all'] + {list(ZOMBIE_SPECS.keys())}")

    specs = [ZOMBIE_SPECS[k] for k in kind_list]
    results = list(render_zombie_sheet.map(specs))

    out_dir = Path("tools/ai_dev/out/modal_zombies")
    out_dir.mkdir(parents=True, exist_ok=True)
    install_dir = Path("assets/textures/custom")
    install_dir.mkdir(parents=True, exist_ok=True)

    street_path = Path("assets/textures/street_tile.png")
    if street_path.is_file():
        day_tile = Image.open(street_path).convert("RGB").crop((0, 0, 64, 64))
    else:
        day_tile = Image.new("RGB", (64, 64), (36, 42, 52))

    # Build 4x preview strip comparing all generated undead archetypes
    tile = 192
    cols = 6  # walk_down, walk_right, walk_up, attack_right, hurt_right, prone_right
    preview = Image.new("RGBA", (150 + cols * tile, 34 + len(results) * tile), (18, 22, 30, 255))
    draw = ImageDraw.Draw(preview)
    font = ImageFont.load_default()
    col_labels = ["WALK DOWN", "WALK RIGHT", "WALK UP", "ATTACK R", "HURT R", "PRONE R"]
    for c_i, lbl in enumerate(col_labels):
        draw.text((150 + c_i * tile + 48, 10), lbl, font=font, fill=(240, 220, 140, 255))

    for r_i, res in enumerate(results):
        kid = res["id"]
        spec = ZOMBIE_SPECS[kid]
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
        draw.text((10, y0 + tile // 2 - 8), f"{kid.upper()}\n({cell}x{cell})", font=font, fill=(226, 234, 246, 255))

        sample_coords = [(0, 1), (0, 0), (0, 3), (1, 4), (0, 8), (0, 12)]
        for c_i, (sc, sr) in enumerate(sample_coords):
            x0 = 150 + c_i * tile
            bg = day_tile.resize((tile, tile), Image.Resampling.NEAREST).convert("RGBA")
            preview.paste(bg, (x0, y0))
            crop = img.crop((sc * cell, sr * cell, (sc + 1) * cell, (sr + 1) * cell))
            scaled = crop.resize((tile, tile), Image.Resampling.NEAREST)
            preview.alpha_composite(scaled, (x0, y0))

        print(f"[{kid}] saved {spec['sheet_name']} + {spec['tres_name']} ({len(png_bytes)} bytes)")

    preview_path = out_dir / "preview_all_zombies_4x.png"
    preview.save(preview_path, format="PNG")
    print("Preview saved:", preview_path)
