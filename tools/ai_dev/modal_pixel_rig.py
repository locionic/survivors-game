"""Modal.com serverless headless Blender 3D-to-64x64 pixel-art sprite-sheet generator.

Usage:
  modal run tools/ai_dev/modal_pixel_rig.py --out-dir tools/ai_dev/out/modal_swat
  modal run tools/ai_dev/modal_pixel_rig.py --glb path/to/rigged_char.glb --out-dir tools/ai_dev/out/modal_custom
"""

from __future__ import annotations

import io
import json
import os
import subprocess
import tempfile
from pathlib import Path
from typing import Dict, List, Optional

import modal

app = modal.App("z-survivor-pixel-rig")

blender_image = (
    modal.Image.debian_slim(python_version="3.11")
    .apt_install("blender", "libgl1", "libglib2.0-0", "libxi6", "libxrender1")
    .pip_install("pillow", "numpy")
)

BLENDER_RENDER_SCRIPT = r'''
import json
import math
import os
import sys
import bpy
from mathutils import Euler, Vector

argv = sys.argv
args = argv[argv.index("--") + 1:] if "--" in argv else []
cfg = json.loads(args[0]) if args else {}
out_dir = cfg["out_dir"]
glb_path = cfg.get("glb_path")
frames_per_action = int(cfg.get("frames", 8))

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

# Cycles CPU with 4 samples renders crisp flat/toon 128x128 sprites headlessly with zero OpenGL/X11
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 4
scene.cycles.use_denoising = False
scene.cycles.max_bounces = 1
scene.cycles.diffuse_bounces = 0
scene.cycles.glossy_bounces = 0
scene.cycles.pixel_filter_type = "BOX"
scene.cycles.filter_width = 0.01

world = bpy.data.worlds.new("PixelWorld")
scene.world = world
world.use_nodes = True
bg = world.node_tree.nodes.get("Background")
if bg:
    bg.inputs[0].default_value = (0.55, 0.58, 0.65, 1.0)
    bg.inputs[1].default_value = 0.85

sun_data = bpy.data.lights.new(name="KeySun", type="SUN")
sun_data.energy = 2.6
sun_data.angle = 0.0
sun_obj = bpy.data.objects.new(name="KeySun", object_data=sun_data)
scene.collection.objects.link(sun_obj)
sun_obj.rotation_euler = Euler((math.radians(38.0), math.radians(15.0), math.radians(-25.0)), "XYZ")

scene.render.resolution_x = 128
scene.render.resolution_y = 128
scene.render.resolution_percentage = 100
scene.render.film_transparent = True
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"

def make_mat(name, rgba):
    m = bpy.data.materials.new(name=name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = rgba
        if "Roughness" in bsdf.inputs:
            bsdf.inputs["Roughness"].default_value = 0.92
    return m

MATS = {
    "navy": make_mat("navy", (0.14, 0.19, 0.27, 1.0)),
    "navy_dark": make_mat("navy_dark", (0.09, 0.12, 0.18, 1.0)),
    "armor": make_mat("armor", (0.07, 0.08, 0.10, 1.0)),
    "helmet": make_mat("helmet", (0.11, 0.14, 0.18, 1.0)),
    "visor": make_mat("visor", (0.16, 0.24, 0.30, 1.0)),
    "boot": make_mat("boot", (0.05, 0.05, 0.06, 1.0)),
    "glove": make_mat("glove", (0.04, 0.04, 0.05, 1.0)),
}

def build_articulated_swat():
    bpy.ops.object.armature_add(enter_editmode=True, location=(0, 0, 0))
    arm_obj = bpy.context.active_object
    arm_obj.name = "SWAT_Rig"
    arm = arm_obj.data
    # Remove default bone
    for b in list(arm.edit_bones):
        arm.edit_bones.remove(b)

    def add_bone(name, head, tail, parent=None):
        b = arm.edit_bones.new(name)
        b.head = Vector(head)
        b.tail = Vector(tail)
        if parent:
            b.parent = arm.edit_bones[parent]
        return b

    add_bone("pelvis", (0, 0, 0.88), (0, 0, 1.02))
    add_bone("torso", (0, 0, 1.02), (0, 0, 1.46), "pelvis")
    add_bone("head", (0, 0, 1.46), (0, 0, 1.78), "torso")

    # Arms
    add_bone("upper_arm_L", (0.22, 0, 1.42), (0.27, 0, 1.16), "torso")
    add_bone("forearm_L", (0.27, 0, 1.16), (0.29, 0, 0.90), "upper_arm_L")
    add_bone("upper_arm_R", (-0.22, 0, 1.42), (-0.27, 0, 1.16), "torso")
    add_bone("forearm_R", (-0.27, 0, 1.16), (-0.29, 0, 0.90), "upper_arm_R")

    # Legs
    add_bone("thigh_L", (0.11, 0, 0.88), (0.11, 0, 0.48), "pelvis")
    add_bone("shin_L", (0.11, 0, 0.48), (0.11, 0, 0.12), "thigh_L")
    add_bone("foot_L", (0.11, 0, 0.12), (0.11, -0.14, 0.04), "shin_L")

    add_bone("thigh_R", (-0.11, 0, 0.88), (-0.11, 0, 0.48), "pelvis")
    add_bone("shin_R", (-0.11, 0, 0.48), (-0.11, 0, 0.12), "thigh_R")
    add_bone("foot_R", (-0.11, 0, 0.12), (-0.11, -0.14, 0.04), "shin_R")

    bpy.ops.object.mode_set(mode="OBJECT")

    def attach_box(name, bone_name, loc, scale, mat):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
        obj = bpy.context.active_object
        obj.name = name
        obj.scale = scale
        obj.data.materials.append(mat)
        obj.parent = arm_obj
        obj.parent_type = "BONE"
        obj.parent_bone = bone_name
        # Convert world loc to bone-local
        b = arm_obj.data.bones[bone_name]
        obj.matrix_parent_inverse = (arm_obj.matrix_world @ b.matrix_local).inverted()
        return obj

    # Pelvis / belt
    attach_box("pelvis_mesh", "pelvis", (0, 0, 0.94), (0.36, 0.22, 0.16), MATS["navy_dark"])
    # Torso + tactical plate carrier
    attach_box("torso_mesh", "torso", (0, 0, 1.24), (0.38, 0.22, 0.42), MATS["navy"])
    attach_box("vest_mesh", "torso", (0, 0, 1.25), (0.41, 0.26, 0.36), MATS["armor"])
    attach_box("pouch_L", "torso", (0.11, -0.14, 1.14), (0.10, 0.06, 0.12), MATS["navy_dark"])
    attach_box("pouch_R", "torso", (-0.11, -0.14, 1.14), (0.10, 0.06, 0.12), MATS["navy_dark"])

    # Head + balaclava + NVG helmet + visor
    attach_box("head_balaclava", "head", (0, 0, 1.58), (0.22, 0.22, 0.22), MATS["armor"])
    attach_box("helmet_dome", "head", (0, 0.01, 1.67), (0.28, 0.28, 0.17), MATS["helmet"])
    attach_box("helmet_nvg", "head", (0, -0.15, 1.70), (0.12, 0.08, 0.07), MATS["armor"])
    attach_box("goggles", "head", (0, -0.11, 1.61), (0.21, 0.05, 0.07), MATS["visor"])

    # Arms + elbow pads + gloves
    for side, sx in (("L", 1), ("R", -1)):
        attach_box(f"uarm_{side}", f"upper_arm_{side}", (0.25 * sx, 0, 1.30), (0.12, 0.12, 0.26), MATS["navy"])
        attach_box(f"farm_{side}", f"forearm_{side}", (0.28 * sx, 0, 1.04), (0.11, 0.11, 0.22), MATS["navy_dark"])
        attach_box(f"glove_{side}", f"forearm_{side}", (0.29 * sx, 0, 0.90), (0.11, 0.11, 0.10), MATS["glove"])

    # Legs + knee pads + boots
    for side, sx in (("L", 1), ("R", -1)):
        attach_box(f"thigh_{side}", f"thigh_{side}", (0.11 * sx, 0, 0.68), (0.15, 0.16, 0.38), MATS["navy"])
        attach_box(f"knee_{side}", f"thigh_{side}", (0.11 * sx, -0.08, 0.49), (0.14, 0.05, 0.11), MATS["armor"])
        attach_box(f"shin_{side}", f"shin_{side}", (0.11 * sx, 0, 0.30), (0.13, 0.14, 0.34), MATS["navy_dark"])
        attach_box(f"boot_{side}", f"foot_{side}", (0.11 * sx, -0.04, 0.08), (0.14, 0.24, 0.14), MATS["boot"])

    return arm_obj

def normalize_imported_mesh():
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    if not meshes:
        return None
    # Join or parent all imported meshes under an empty normalized root
    root = bpy.data.objects.new("NormalizedRoot", None)
    bpy.context.scene.collection.objects.link(root)
    min_x = min_y = min_z = 1e9
    max_x = max_y = max_z = -1e9
    for m in meshes:
        m.parent = root
        for v in m.bound_box:
            wv = m.matrix_world @ Vector(v)
            min_x = min(min_x, wv.x); max_x = max(max_x, wv.x)
            min_y = min(min_y, wv.y); max_y = max(max_y, wv.y)
            min_z = min(min_z, wv.z); max_z = max(max_z, wv.z)
    h = max(0.01, max_z - min_z)
    scale = 1.75 / h
    cx = (min_x + max_x) * 0.5
    cy = (min_y + max_y) * 0.5
    root.scale = (scale, scale, scale)
    root.location = (-cx * scale, -cy * scale, -min_z * scale)
    return root

if glb_path and os.path.isfile(glb_path):
    bpy.ops.import_scene.gltf(filepath=glb_path)
    rig = next((o for o in bpy.data.objects if o.type == "ARMATURE"), None)
    if rig is None:
        normalize_imported_mesh()
else:
    rig = build_articulated_swat()

# Set up 3/4 top-down orthographic camera
cam_data = bpy.data.cameras.new("IsoCam")
cam_data.type = "ORTHO"
cam_data.ortho_scale = 2.05
cam_obj = bpy.data.objects.new("IsoCam", cam_data)
scene.collection.objects.link(cam_obj)
scene.camera = cam_obj

# Camera pivot so we can orbit 0, 90, 180, 270 cleanly around character center
pivot = bpy.data.objects.new("CamPivot", None)
pivot.location = (0, 0, 0.90)
scene.collection.objects.link(pivot)
cam_obj.parent = pivot
# 3/4 top-down angle (~50 deg pitch looking toward -Y/+Y)
cam_obj.location = (0, -4.5, 3.6)
cam_obj.rotation_euler = Euler((math.radians(52.0), 0.0, 0.0), "XYZ")

def set_pose(arm_obj, action_name, t):
    # t in [0, 1)
    pb = arm_obj.pose.bones
    for b in pb:
        b.rotation_mode = "XYZ"
        b.rotation_euler = (0.0, 0.0, 0.0)
        b.location = (0.0, 0.0, 0.0)

    ang = t * 2.0 * math.pi
    if action_name == "walk":
        stride = math.sin(ang)
        lift_L = max(0.0, math.cos(ang))
        lift_R = max(0.0, -math.cos(ang))
        # Hip bob & slight twist
        pb["pelvis"].location = (0.0, 0.0, abs(math.cos(ang)) * 0.045)
        pb["pelvis"].rotation_euler = (0.0, 0.0, stride * 0.08)
        pb["torso"].rotation_euler = (0.08, 0.0, -stride * 0.12)
        pb["head"].rotation_euler = (-0.06, 0.0, stride * 0.05)
        # Legs with real knee bend!
        pb["thigh_L"].rotation_euler = (stride * 0.62, 0.0, 0.0)
        pb["shin_L"].rotation_euler = (-lift_L * 0.65 - max(0.0, -stride) * 0.35, 0.0, 0.0)
        pb["thigh_R"].rotation_euler = (-stride * 0.62, 0.0, 0.0)
        pb["shin_R"].rotation_euler = (-lift_R * 0.65 - max(0.0, stride) * 0.35, 0.0, 0.0)
        # Oppositional arm swing
        pb["upper_arm_L"].rotation_euler = (-stride * 0.48, 0.0, 0.08)
        pb["forearm_L"].rotation_euler = (0.35 - stride * 0.20, 0.0, 0.0)
        pb["upper_arm_R"].rotation_euler = (stride * 0.48, 0.0, -0.08)
        pb["forearm_R"].rotation_euler = (0.35 + stride * 0.20, 0.0, 0.0)
    elif action_name == "idle":
        breath = math.sin(ang)
        pb["pelvis"].location = (0.0, 0.0, breath * 0.012)
        pb["torso"].rotation_euler = (0.03 + breath * 0.02, 0.0, 0.0)
        pb["upper_arm_L"].rotation_euler = (0.08, 0.0, 0.08 + breath * 0.02)
        pb["forearm_L"].rotation_euler = (0.28, 0.0, 0.0)
        pb["upper_arm_R"].rotation_euler = (0.08, 0.0, -0.08 - breath * 0.02)
        pb["forearm_R"].rotation_euler = (0.28, 0.0, 0.0)
        pb["thigh_L"].rotation_euler = (0.05, 0.0, 0.03)
        pb["thigh_R"].rotation_euler = (-0.05, 0.0, -0.03)
    elif action_name == "attack":
        # 0: windup, 0.25: strike thrust, 0.55: follow-through, 0.85: recover
        if t < 0.25:
            k = t / 0.25
            pb["torso"].rotation_euler = (-0.12 * k, 0.0, -0.25 * k)
            pb["upper_arm_R"].rotation_euler = (-0.45 * k, 0.0, -0.20)
            pb["forearm_R"].rotation_euler = (0.85 * k, 0.0, 0.0)
            pb["upper_arm_L"].rotation_euler = (0.25 * k, 0.0, 0.12)
        elif t < 0.60:
            k = (t - 0.25) / 0.35
            pb["pelvis"].location = (0.0, -0.08 * math.sin(k * math.pi), 0.0)
            pb["torso"].rotation_euler = (0.26 * (1.0 - 0.3 * k), 0.0, 0.32 * (1.0 - 0.3 * k))
            pb["upper_arm_R"].rotation_euler = (1.15, 0.0, -0.05)
            pb["forearm_R"].rotation_euler = (0.15, 0.0, 0.0)
            pb["upper_arm_L"].rotation_euler = (-0.30, 0.0, 0.15)
        else:
            k = (t - 0.60) / 0.40
            pb["torso"].rotation_euler = (0.18 * (1.0 - k), 0.0, 0.20 * (1.0 - k))
            pb["upper_arm_R"].rotation_euler = (1.15 * (1.0 - k), 0.0, -0.08)
            pb["forearm_R"].rotation_euler = (0.25, 0.0, 0.0)

directions = {
    "down": 0.0,
    "right": 90.0,
    "up": 180.0,
    "left": 270.0,
}

os.makedirs(out_dir, exist_ok=True)
actions_to_render = ("walk", "idle", "attack") if rig is not None else ("idle",)
for act in actions_to_render:
    for d_name, yaw_deg in directions.items():
        pivot.rotation_euler = Euler((0.0, 0.0, math.radians(yaw_deg)), "XYZ")
        n_frames = frames_per_action if rig is not None else 1
        for f in range(n_frames):
            if rig is not None:
                set_pose(rig, act, f / float(n_frames))
            bpy.context.view_layer.update()
            scene.render.filepath = os.path.join(out_dir, f"{act}_{d_name}_{f:02d}.png")
            bpy.ops.render.render(write_still=True)
print("BLENDER_RENDER_OK")
'''


def _postprocess_pixel_frame(im_bytes: bytes, cell_size: int = 64) -> bytes:
    """Downscale 128->64 NEAREST, add crisp 1px dark pixel outline, and return PNG bytes."""
    import numpy as np
    from PIL import Image

    im = Image.open(io.BytesIO(im_bytes)).convert("RGBA")
    small = im.resize((cell_size, cell_size), Image.Resampling.NEAREST)
    arr = np.array(small, dtype=np.uint8)
    alpha = arr[:, :, 3] > 60

    # 4-neighbor dilation for crisp 1px dark pixel-art outline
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
    out[outline_mask] = (12, 14, 18, 255)
    buf = io.BytesIO()
    Image.fromarray(out, "RGBA").save(buf, format="PNG")
    return buf.getvalue()


@app.function(image=blender_image, timeout=300)
def render_swat_sheets(frames: int = 4, cell_size: int = 64, glb_bytes: Optional[bytes] = None) -> Dict[str, bytes]:
    with tempfile.TemporaryDirectory() as tmp:
        script_path = Path(tmp) / "render.py"
        render_out = Path(tmp) / "frames"
        glb_file = Path(tmp) / "input.glb"
        if glb_bytes:
            glb_file.write_bytes(glb_bytes)
        script_path.write_text(BLENDER_RENDER_SCRIPT, encoding="utf-8")
        cfg = json.dumps({"out_dir": str(render_out), "frames": frames, "glb_path": str(glb_file) if glb_bytes else None})
        proc = subprocess.run(
            ["blender", "-b", "--python", str(script_path), "--", cfg],
            capture_output=True,
            text=True,
            check=True,
        )
        print(proc.stdout[-400:])

        from PIL import Image

        results: Dict[str, bytes] = {}
        for act in ("walk", "idle", "attack"):
            for d in ("down", "right", "up", "left"):
                first = render_out / f"{act}_{d}_00.png"
                if not first.is_file():
                    continue
                strip = Image.new("RGBA", (cell_size * frames, cell_size), (0, 0, 0, 0))
                for f in range(frames):
                    raw_p = render_out / f"{act}_{d}_{f:02d}.png"
                    if not raw_p.is_file():
                        raw_p = first
                    pix_bytes = _postprocess_pixel_frame(raw_p.read_bytes(), cell_size=cell_size)
                    fr = Image.open(io.BytesIO(pix_bytes)).convert("RGBA")
                    strip.paste(fr, (f * cell_size, 0), fr)
                out_buf = io.BytesIO()
                strip.save(out_buf, format="PNG")
                results[f"{act}_{d}.png"] = out_buf.getvalue()
        return results


@app.local_entrypoint()
def main(out_dir: str = "tools/ai_dev/out/modal_swat", frames: int = 4, glb: str = "") -> None:
    from PIL import Image, ImageDraw

    out_path = Path(out_dir)
    out_path.mkdir(parents=True, exist_ok=True)
    glb_bytes = Path(glb).read_bytes() if glb and Path(glb).is_file() else None
    sheets = render_swat_sheets.remote(frames=frames, cell_size=64, glb_bytes=glb_bytes)
    for name, data in sheets.items():
        (out_path / name).write_bytes(data)

    # Render quick preview grid
    actions = [act for act in ("walk", "idle", "attack") if any(f"{act}_down.png" == k for k in sheets)]
    dirs = ["down", "right", "up", "left"]
    cell = 96
    canvas = Image.new("RGBA", (frames * cell + 140, len(actions) * len(dirs) * cell + 32), (28, 32, 40, 255))
    draw = ImageDraw.Draw(canvas)
    for f in range(frames):
        draw.text((140 + f * cell + 36, 8), f"F{f}", fill=(220, 220, 220, 255))
    r = 0
    for act in actions:
        for d in dirs:
            y = 32 + r * cell
            draw.text((10, y + 40), f"{act.upper()} {d.upper()}", fill=(255, 255, 255, 255))
            strip = Image.open(out_path / f"{act}_{d}.png").convert("RGBA")
            for f in range(frames):
                fr = strip.crop((f * 64, 0, (f + 1) * 64, 64)).resize((cell, cell), Image.Resampling.NEAREST)
                canvas.alpha_composite(fr, (140 + f * cell, y))
            r += 1
    preview = out_path / ("preview_glb.png" if glb_bytes else "preview_grid.png")
    canvas.save(preview, "PNG")
    print(f"[modal_pixel_rig] Saved {len(sheets)} sheets + {preview}")
