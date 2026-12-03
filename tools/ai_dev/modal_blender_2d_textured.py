"""Modal.com serverless headless Blender True-2D textured cutout sprite-sheet generator.

Takes the segmented painted 2D body-part PNGs + rig_layout.json, UV-maps each
part onto a 2D card parented to 2D pivot bones in Blender, animates walk/idle/attack
across down/right/up/left, and renders crisp 64x64 sprite sheets.

Usage:
  modal run tools/ai_dev/modal_blender_2d_textured.py --parts-dir tools/ai_dev/out/modal_swat_2d/parts --out-dir tools/ai_dev/out/modal_swat_2d_tex
"""

from __future__ import annotations

import io
import json
import os
import subprocess
import tempfile
from pathlib import Path
from typing import Dict, List

import modal

app = modal.App("z-survivor-blender-2d-textured")

blender_image = (
    modal.Image.debian_slim(python_version="3.11")
    .apt_install("blender", "libgl1", "libglib2.0-0", "libxi6", "libxrender1")
    .pip_install("pillow", "numpy")
)

BLENDER_2D_TEX_SCRIPT = r'''
import json
import math
import os
import sys
import bpy
import bmesh
from mathutils import Euler

argv = sys.argv
args = argv[argv.index("--") + 1:] if "--" in argv else []
cfg = json.loads(args[0]) if args else {}
parts_dir = cfg["parts_dir"]
out_dir = cfg["out_dir"]
frames_per_action = int(cfg.get("frames", 4))

with open(os.path.join(parts_dir, "rig_layout.json"), "r", encoding="utf-8") as f:
    layout = json.load(f)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 4
scene.cycles.use_denoising = False
scene.cycles.max_bounces = 0
scene.cycles.transparent_max_bounces = 8
scene.cycles.pixel_filter_type = "BOX"
scene.cycles.filter_width = 0.55
scene.view_settings.view_transform = "Standard"

scene.render.resolution_x = 64
scene.render.resolution_y = 64
scene.render.resolution_percentage = 100
scene.render.film_transparent = True
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"

cam_data = bpy.data.cameras.new("Cam2D")
cam_data.type = "ORTHO"
cam_data.ortho_scale = 1.60
cam_obj = bpy.data.objects.new("Cam2D", cam_data)
scene.collection.objects.link(cam_obj)
cam_obj.location = (0.0, -5.0, 0.78)
cam_obj.rotation_euler = Euler((math.radians(90.0), 0.0, 0.0), "XYZ")
scene.camera = cam_obj

def make_pivot(name, x, z, parent=None):
    emp = bpy.data.objects.new(name, None)
    emp.empty_display_type = "PLAIN_AXES"
    emp.location = (x, 0.0, z)
    scene.collection.objects.link(emp)
    if parent is not None:
        emp.parent = parent
    return emp

def make_textured_card(name, img_path, quad_xz, y_depth, parent):
    x0, z0, x1, z1 = quad_xz
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm = bmesh.new()
    v0 = bm.verts.new((x0, y_depth, z0))
    v1 = bm.verts.new((x1, y_depth, z0))
    v2 = bm.verts.new((x1, y_depth, z1))
    v3 = bm.verts.new((x0, y_depth, z1))
    face = bm.faces.new((v0, v1, v2, v3))
    uv_layer = bm.loops.layers.uv.new("UVMap")
    uvs = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
    for loop, uv in zip(face.loops, uvs):
        loop[uv_layer].uv = uv
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    scene.collection.objects.link(obj)
    obj.parent = parent

    mat = bpy.data.materials.new(name=name + "_mat")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out_n = nt.nodes.new("ShaderNodeOutputMaterial")
    mix_n = nt.nodes.new("ShaderNodeMixShader")
    trans_n = nt.nodes.new("ShaderNodeBsdfTransparent")
    em_n = nt.nodes.new("ShaderNodeEmission")
    em_n.inputs["Strength"].default_value = 1.0
    tex_n = nt.nodes.new("ShaderNodeTexImage")
    img = bpy.data.images.load(img_path)
    img.colorspace_settings.name = "sRGB"
    tex_n.image = img
    tex_n.extension = "CLIP"
    tex_n.interpolation = "Linear"

    nt.links.new(tex_n.outputs["Color"], em_n.inputs["Color"])
    nt.links.new(tex_n.outputs["Alpha"], mix_n.inputs["Fac"])
    nt.links.new(trans_n.outputs["BSDF"], mix_n.inputs[1])
    nt.links.new(em_n.outputs["Emission"], mix_n.inputs[2])
    nt.links.new(mix_n.outputs["Shader"], out_n.inputs["Surface"])
    obj.data.materials.append(mat)
    return obj

def build_textured_view(vname, vinfo):
    root = make_pivot(f"Root_{vname}", 0.0, 0.0)
    parts = vinfo["parts"]
    tx, tz = parts["torso"]["pivot_xz"]
    pelvis = make_pivot("pelvis", tx, tz, root)
    torso = make_pivot("torso", 0.0, 0.0, pelvis)

    bones = {"pelvis": pelvis, "torso": torso}
    base_locs = {"pelvis": (tx, 0.0, tz), "torso": (0.0, 0.0, 0.0)}

    # Torso card
    make_textured_card(f"{vname}_torso", os.path.join(parts_dir, parts["torso"]["file"]), parts["torso"]["quad_xz"], parts["torso"]["y_depth"], torso)

    # Head parented to torso
    hx, hz = parts["head"]["pivot_xz"]
    head = make_pivot("head", hx - tx, hz - tz, torso)
    bones["head"] = head
    base_locs["head"] = (hx - tx, 0.0, hz - tz)
    make_textured_card(f"{vname}_head", os.path.join(parts_dir, parts["head"]["file"]), parts["head"]["quad_xz"], parts["head"]["y_depth"], head)

    # Arms parented to torso
    for aname in ["arm_L", "arm_R"]:
        ax, az = parts[aname]["pivot_xz"]
        ab = make_pivot(aname, ax - tx, az - tz, torso)
        bones[aname] = ab
        base_locs[aname] = (ax - tx, 0.0, az - tz)
        make_textured_card(f"{vname}_{aname}", os.path.join(parts_dir, parts[aname]["file"]), parts[aname]["quad_xz"], parts[aname]["y_depth"], ab)

    # Legs parented to pelvis
    for lname in ["leg_L", "leg_R"]:
        lx, lz = parts[lname]["pivot_xz"]
        lb = make_pivot(lname, lx - tx, lz - tz, pelvis)
        bones[lname] = lb
        base_locs[lname] = (lx - tx, 0.0, lz - tz)
        make_textured_card(f"{vname}_{lname}", os.path.join(parts_dir, parts[lname]["file"]), parts[lname]["quad_xz"], parts[lname]["y_depth"], lb)

    return root, bones, base_locs

def pose_view(bones, base_locs, view_name, action, frame_idx, n_frames):
    for bname, b in bones.items():
        b.rotation_euler = (0.0, 0.0, 0.0)
        b.scale = (1.0, 1.0, 1.0)
        b.location = base_locs[bname]

    t = frame_idx / float(n_frames)
    ang = t * 2.0 * math.pi

    if action == "idle":
        bob = 0.020 if frame_idx in (1, 2) else 0.0
        bx, by, bz = base_locs["torso"]
        bones["torso"].location = (bx, by, bz - bob)
        hx, hy, hz = base_locs["head"]
        bones["head"].location = (hx, hy, hz - bob * 0.4)
        if view_name == "right":
            bones["arm_R"].rotation_euler = (0.0, math.radians(-4.0 if frame_idx in (1, 2) else 0.0), 0.0)
    elif action == "walk":
        bob = 0.032 if frame_idx in (1, 3) else 0.0
        px, py, pz = base_locs["pelvis"]
        bones["pelvis"].location = (px, py, pz + bob)
        if view_name == "right":
            leg_angles = [-16.0, -3.0, 16.0, 3.0]
            far_angles = [16.0, 3.0, -16.0, -3.0]
            arm_angles = [14.0, 3.0, -14.0, -3.0]
            far_arm_angles = [-12.0, -3.0, 12.0, 3.0]
            bones["leg_R"].rotation_euler = (0.0, math.radians(leg_angles[frame_idx % 4]), 0.0)
            bones["leg_L"].rotation_euler = (0.0, math.radians(far_angles[frame_idx % 4]), 0.0)
            bones["arm_R"].rotation_euler = (0.0, math.radians(arm_angles[frame_idx % 4]), 0.0)
            bones["arm_L"].rotation_euler = (0.0, math.radians(far_arm_angles[frame_idx % 4]), 0.0)
            bones["torso"].rotation_euler = (0.0, math.radians(-2.5), 0.0)
        else:
            lift_L = 0.055 if frame_idx == 1 else 0.0
            lift_R = 0.055 if frame_idx == 3 else 0.0
            lx, ly, lz = base_locs["leg_L"]
            rx, ry, rz = base_locs["leg_R"]
            bones["leg_L"].location = (lx, ly, lz + lift_L)
            bones["leg_R"].location = (rx, ry, rz + lift_R)
            bones["arm_L"].scale = (1.0, 1.0, 0.88 if frame_idx == 1 else 1.0)
            bones["arm_R"].scale = (1.0, 1.0, 0.88 if frame_idx == 3 else 1.0)
            bones["torso"].rotation_euler = (0.0, math.radians(2.0 * math.sin(ang)), 0.0)
    elif action == "attack":
        if view_name == "right":
            arm_r = [14.0, -48.0, -34.0, -10.0]
            torso_r = [3.0, -5.0, -3.0, 0.0]
            leg_near = [4.0, -12.0, -7.0, 0.0]
            leg_far = [-4.0, 10.0, 6.0, 0.0]
            bones["arm_R"].rotation_euler = (0.0, math.radians(arm_r[frame_idx % 4]), 0.0)
            bones["arm_L"].rotation_euler = (0.0, math.radians(-arm_r[frame_idx % 4] * 0.35), 0.0)
            bones["torso"].rotation_euler = (0.0, math.radians(torso_r[frame_idx % 4]), 0.0)
            bones["leg_R"].rotation_euler = (0.0, math.radians(leg_near[frame_idx % 4]), 0.0)
            bones["leg_L"].rotation_euler = (0.0, math.radians(leg_far[frame_idx % 4]), 0.0)
        else:
            arm_scale_z = [0.86, 1.06, 1.02, 0.96]
            arm_rot = [10.0, -22.0, -14.0, -4.0]
            torso_rot = [3.0, -5.0, -2.0, 0.0]
            bones["arm_R"].scale = (1.0, 1.0, arm_scale_z[frame_idx % 4])
            bones["arm_R"].rotation_euler = (0.0, math.radians(arm_rot[frame_idx % 4]), 0.0)
            bones["torso"].rotation_euler = (0.0, math.radians(torso_rot[frame_idx % 4]), 0.0)
            if frame_idx == 1:
                rx, ry, rz = base_locs["leg_R"]
                bones["leg_R"].location = (rx, ry, rz - 0.04)

def hide_all(views):
    for root, _, _ in views.values():
        root.hide_render = True
        for ch in root.children_recursive:
            ch.hide_render = True

def show_view(root):
    root.hide_render = False
    for ch in root.children_recursive:
        ch.hide_render = False

views = {vname: build_textured_view(vname, vinfo) for vname, vinfo in layout["views"].items()}

os.makedirs(out_dir, exist_ok=True)
for action in ["walk", "idle", "attack"]:
    for vname, (root, bones, base_locs) in views.items():
        hide_all(views)
        show_view(root)
        for f in range(frames_per_action):
            pose_view(bones, base_locs, vname, action, f, frames_per_action)
            scene.render.filepath = os.path.join(out_dir, f"{action}_{vname}_f{f}.png")
            bpy.ops.render.render(write_still=True)

print("BLENDER_2D_TEXTURED_OK")
'''


@app.function(image=blender_image, timeout=300)
def render_textured_2d(parts_files: Dict[str, bytes], frames: int = 4) -> Dict[str, bytes]:
    with tempfile.TemporaryDirectory() as tmp:
        parts_dir = Path(tmp) / "parts"
        raw_dir = Path(tmp) / "raw"
        parts_dir.mkdir(parents=True, exist_ok=True)
        raw_dir.mkdir(parents=True, exist_ok=True)
        for name, data in parts_files.items():
            (parts_dir / name).write_bytes(data)

        script_path = Path(tmp) / "render_2d_tex.py"
        script_path.write_text(BLENDER_2D_TEX_SCRIPT, encoding="utf-8")
        cfg = {"parts_dir": str(parts_dir), "out_dir": str(raw_dir), "frames": frames}

        proc = subprocess.run(
            ["blender", "-b", "--factory-startup", "-P", str(script_path), "--", json.dumps(cfg)],
            capture_output=True,
            text=True,
        )
        if proc.returncode != 0:
            raise RuntimeError(f"Blender failed:\n{proc.stdout[-1500:]}\n{proc.stderr[-1500:]}")

        return {p.name: p.read_bytes() for p in sorted(raw_dir.glob("*.png"))}


def clean_pixel_alpha_and_ground(im, target_bottom_y=62):
    import numpy as np
    from PIL import Image

    arr = np.array(im.convert("RGBA"))
    h, w, _ = arr.shape
    alpha = arr[:, :, 3] > 110
    arr[~alpha] = [0, 0, 0, 0]
    arr[alpha, 3] = 255
    res = Image.fromarray(arr, "RGBA")
    bbox = res.getbbox()
    if bbox:
        shift_y = target_bottom_y - bbox[3]
        if shift_y != 0:
            canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))
            canvas.paste(res, (0, shift_y))
            res = canvas
    return res


def assemble_sheets(raw_files: Dict[str, bytes], out_dir: Path, frames: int = 4) -> None:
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
                im = clean_pixel_alpha_and_ground(im)
                strip.paste(im, (f * 64, 0))
                row_imgs.append(im)
            strip.save(out_dir / f"custom_hero_{action}_{d}.png")
            preview_rows.append((f"{action}_{d}".upper(), row_imgs))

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
    sheet.save(out_dir / "preview_2d_textured.png")


@app.local_entrypoint()
def main(
    parts_dir: str = "tools/ai_dev/out/modal_swat_2d/parts",
    out_dir: str = "tools/ai_dev/out/modal_swat_2d_tex",
    frames: int = 4,
):
    pdir = Path(parts_dir)
    parts_files = {p.name: p.read_bytes() for p in pdir.iterdir() if p.suffix in {".png", ".json"}}
    print(f"Uploading {len(parts_files)} 2D part files to Modal and rendering in Blender...")
    raw_files = render_textured_2d.remote(parts_files=parts_files, frames=frames)
    assemble_sheets(raw_files, Path(out_dir), frames=frames)
    print(f"Saved 12 textured 2D sheets + preview_2d_textured.png to {out_dir}")
