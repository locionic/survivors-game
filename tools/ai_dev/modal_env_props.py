"""Modal.com serverless Blender 3D-to-16-bit Environment Props & Window State Sprites Generator.

Generates cohesive 3-Band Toon + Cavity AO pixel-art sprites matching the operators and zombies:
  1. 4-State Side Window Sprites (20x56 px):
       win_closed.png, win_open.png, win_broken.png, win_cleared.png
  2. Sector 4 Rail Yard Props:
       rail_track_tile.png (64x36 tileable weathered steel rails & timber ties)
       rail_boxcar.png     (128x64 weathered freight boxcar cover)
       rail_buffer_stop.png (44x44 hazard railway bumper)

Usage:
  modal run tools/ai_dev/modal_env_props.py --install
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

app = modal.App("z-survivor-env-props")

blender_image = (
    modal.Image.debian_slim(python_version="3.11")
    .apt_install("blender", "libgl1", "libglib2.0-0", "libxi6", "libxrender1")
    .pip_install("pillow", "numpy")
)

PROP_SPECS: List[Dict[str, Any]] = [
    {"id": "win_closed",       "w": 20, "h": 56, "ortho": 1.65, "cam": "top34", "outline": True,  "kind": "window", "state": "closed"},
    {"id": "win_open",         "w": 20, "h": 56, "ortho": 1.65, "cam": "top34", "outline": True,  "kind": "window", "state": "open"},
    {"id": "win_broken",       "w": 20, "h": 56, "ortho": 1.65, "cam": "top34", "outline": True,  "kind": "window", "state": "broken"},
    {"id": "win_cleared",      "w": 20, "h": 56, "ortho": 1.65, "cam": "top34", "outline": True,  "kind": "window", "state": "cleared"},
    {"id": "rail_track_tile",  "w": 64, "h": 36, "ortho": 1.80, "cam": "flat",  "outline": False, "kind": "rail_tile"},
    {"id": "rail_boxcar",      "w": 128,"h": 64, "ortho": 3.40, "cam": "top34", "outline": True,  "kind": "boxcar"},
    {"id": "rail_buffer_stop", "w": 44, "h": 44, "ortho": 1.55, "cam": "top34", "outline": True,  "kind": "buffer"},
]


BLENDER_PROP_SCRIPT = r'''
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
scene.cycles.samples = 1
scene.cycles.use_adaptive_sampling = False
scene.cycles.use_denoising = False
scene.cycles.seed = 0
scene.cycles.max_bounces = 1
scene.cycles.diffuse_bounces = 0
scene.cycles.glossy_bounces = 0
scene.cycles.transparent_max_bounces = 6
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

if spec["cam"] == "flat":
    cam_obj.location = (0.0, 0.0, 5.0)
    cam_obj.rotation_euler = Euler((0.0, 0.0, 0.0), "XYZ")
else:
    cam_target = Vector((0.0, 0.0, 0.25))
    pitch = math.radians(52.0)
    dist = 6.0
    cam_obj.location = (0.0, -dist * math.cos(pitch), cam_target.z + dist * math.sin(pitch))
    cam_obj.rotation_euler = (cam_target - cam_obj.location).to_track_quat("-Z", "Y").to_euler()

KEY_DIR = Vector((-0.55, -0.58, 0.60)).normalized()


def srgb_to_lin(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_lin(h: str):
    h = h.lstrip("#")
    return (srgb_to_lin(int(h[0:2], 16) / 255.0), srgb_to_lin(int(h[2:4], 16) / 255.0), srgb_to_lin(int(h[4:6], 16) / 255.0))


def make_mat(name, stops, alpha=1.0, ao_strength=0.35, emissive=0.0):
    s0, s1, s2 = hex_lin(stops[0]), hex_lin(stops[1]), hex_lin(stops[2])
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
    shade_sock = mr.outputs["Result"]

    if ao_strength > 0.0:
        ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
        ao.samples = 12
        ao.inputs["Distance"].default_value = 0.25
        aor = nt.nodes.new("ShaderNodeMapRange")
        aor.inputs["From Min"].default_value = 0.30
        aor.inputs["From Max"].default_value = 0.90
        aor.clamp = True
        nt.links.new(ao.outputs["AO"], aor.inputs["Value"])
        inv = nt.nodes.new("ShaderNodeMath")
        inv.operation = "SUBTRACT"
        inv.inputs[0].default_value = 1.0
        nt.links.new(aor.outputs["Result"], inv.inputs[1])
        mul = nt.nodes.new("ShaderNodeMath")
        mul.operation = "MULTIPLY"
        mul.inputs[1].default_value = ao_strength
        nt.links.new(inv.outputs["Value"], mul.inputs[0])
        sub = nt.nodes.new("ShaderNodeMath")
        sub.operation = "SUBTRACT"
        sub.use_clamp = True
        nt.links.new(shade_sock, sub.inputs[0])
        nt.links.new(mul.outputs["Value"], sub.inputs[1])
        shade_sock = sub.outputs["Value"]

    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "CONSTANT"
    ramp.color_ramp.elements[0].position = 0.0
    ramp.color_ramp.elements[0].color = (*s0, 1.0)
    ramp.color_ramp.elements[1].position = 0.36
    ramp.color_ramp.elements[1].color = (*s1, 1.0)
    e2 = ramp.color_ramp.elements.new(0.72)
    e2.color = (*s2, 1.0)
    nt.links.new(shade_sock, ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], emit.inputs["Color"])

    if alpha < 0.999:
        transp = nt.nodes.new("ShaderNodeBsdfTransparent")
        mix_s = nt.nodes.new("ShaderNodeMixShader")
        mix_s.inputs["Fac"].default_value = alpha
        nt.links.new(transp.outputs["BSDF"], mix_s.inputs[1])
        nt.links.new(emit.outputs["Emission"], mix_s.inputs[2])
        nt.links.new(mix_s.outputs["Shader"], out.inputs["Surface"])
    else:
        nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    return m


def add_box(name, loc, dims, mat, rot=(0.0, 0.0, 0.0), bevel=0.02):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = dims
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel > 0.0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = min(bevel, min(dims) * 0.25)
        mod.segments = 2
    obj.rotation_euler = Euler(rot, "XYZ")
    obj.data.materials.append(mat)
    return obj


def add_cyl(name, loc, r, d, mat, rot=(0.0, 0.0, 0.0), verts=12):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=d, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.rotation_euler = Euler(rot, "XYZ")
    obj.data.materials.append(mat)
    return obj


if kind == "window":
    w_state = spec["state"]
    frame_mat = make_mat("frame", ["#334155", "#64748B", "#94A3B8"])
    wood_mat = make_mat("sill", ["#422A1B", "#6D462B", "#9A6842"])
    glass_mat = make_mat("glass", ["#38BDF8", "#7DD3FC", "#E0F2FE"], alpha=0.68, ao_strength=0.0, emissive=0.12)
    shard_mat = make_mat("shard", ["#67E8F9", "#BAE6FD", "#FFFFFF"], alpha=0.88, ao_strength=0.0, emissive=0.22)

    # Outer sill caps (top & bottom) + dark side tracks
    add_box("cap_top", (0.0, 0.72, 0.24), (0.42, 0.14, 0.26), frame_mat)
    add_box("cap_bot", (0.0, -0.72, 0.24), (0.42, 0.14, 0.26), frame_mat)
    add_box("sill_base", (0.0, 0.0, 0.06), (0.36, 1.44, 0.10), wood_mat)
    add_box("rail_L", (-0.15, 0.0, 0.18), (0.06, 1.38, 0.18), frame_mat, bevel=0.008)
    add_box("rail_R", (0.15, 0.0, 0.18), (0.06, 1.38, 0.18), frame_mat, bevel=0.008)

    if w_state == "closed":
        add_box("glass_pane", (0.0, 0.0, 0.22), (0.09, 1.28, 0.24), glass_mat, bevel=0.005)
        add_box("mullion_mid", (0.0, 0.0, 0.25), (0.12, 0.06, 0.26), frame_mat, bevel=0.005)
    elif w_state == "open":
        # Raised sash tucked near top
        add_box("raised_sash", (0.0, 0.44, 0.26), (0.13, 0.34, 0.24), frame_mat, bevel=0.01)
        add_box("sash_glass", (0.0, 0.44, 0.28), (0.08, 0.26, 0.24), glass_mat, bevel=0.004)
    elif w_state == "broken":
        # Jagged glass teeth along top & bottom sill
        for sy, ang, sz in [(-0.52, 0.35, 0.22), (-0.30, -0.45, 0.16), (0.28, 0.50, 0.18), (0.50, -0.30, 0.24)]:
            add_box(f"shard_{sy}", (0.02 if sy > 0 else -0.02, sy, 0.24), (0.08, sz, 0.20), shard_mat, rot=(ang, 0.15, ang * 0.5), bevel=0.002)

elif kind == "rail_tile":
    ballast_mat = make_mat("ballast", ["#1B1E24", "#282D36", "#373E4A"], ao_strength=0.25)
    tie_mat = make_mat("tie", ["#291C14", "#442F21", "#614431"], ao_strength=0.40)
    rail_mat = make_mat("rail", ["#3F4652", "#717A8A", "#A8B3C4"], ao_strength=0.22)
    plate_mat = make_mat("plate", ["#523120", "#824D31", "#AD6A44"], ao_strength=0.35)

    # Gravel ballast bed (tileable horizontally)
    add_box("ballast", (0.0, 0.0, -0.06), (1.85, 0.94, 0.08), ballast_mat, bevel=0.0)
    # 3 evenly spaced timber ties across width=1.80 -> repeat cleanly at 0.60 intervals
    for tx in (-0.60, 0.0, 0.60):
        add_box(f"tie_{tx}", (tx, 0.0, 0.01), (0.19, 0.84, 0.07), tie_mat, bevel=0.01)
        for ry in (-0.25, 0.25):
            add_box(f"plate_{tx}_{ry}", (tx, ry, 0.045), (0.22, 0.12, 0.03), plate_mat, bevel=0.005)
    # Continuous twin steel rails
    for ry in (-0.25, 0.25):
        add_box(f"rail_{ry}", (0.0, ry, 0.08), (1.85, 0.085, 0.06), rail_mat, bevel=0.006)

elif kind == "boxcar":
    body_mat = make_mat("car_body", ["#4E1D1B", "#863430", "#BC504A"])
    roof_mat = make_mat("car_roof", ["#2C313A", "#4A5262", "#6F7B90"])
    steel_mat = make_mat("car_steel", ["#1C2028", "#353D4C", "#59667E"])
    trim_mat = make_mat("car_trim", ["#7A4E12", "#C88420", "#F4B844"])

    # Undercarriage & bogie wheels
    add_box("chassis", (0.0, 0.0, 0.14), (2.78, 1.06, 0.20), steel_mat)
    for wx in (-1.05, -0.78, 0.78, 1.05):
        add_cyl(f"wheel_{wx}", (wx, 0.0, 0.08), 0.12, 1.14, steel_mat, rot=(math.radians(90), 0.0, 0.0))
    # Main freight body + roof ribs
    add_box("hull", (0.0, 0.0, 0.56), (2.70, 1.02, 0.68), body_mat, bevel=0.04)
    add_box("roof", (0.0, 0.0, 0.92), (2.74, 1.06, 0.10), roof_mat, bevel=0.03)
    for rx in (-1.0, -0.5, 0.0, 0.5, 1.0):
        add_box(f"rib_{rx}", (rx, 0.0, 0.98), (0.08, 1.04, 0.04), steel_mat, bevel=0.008)
    # Corrugated sliding cargo door & hazard stripe
    add_box("cargo_door", (0.0, -0.51, 0.56), (0.76, 0.08, 0.62), roof_mat, bevel=0.015)
    add_box("door_track", (0.0, -0.53, 0.87), (1.30, 0.06, 0.05), steel_mat, bevel=0.008)
    add_box("hazard_band", (-0.88, -0.51, 0.38), (0.55, 0.04, 0.10), trim_mat, bevel=0.005)
    add_box("hazard_band_r", (0.88, -0.51, 0.38), (0.55, 0.04, 0.10), trim_mat, bevel=0.005)

elif kind == "buffer":
    steel_mat = make_mat("buf_steel", ["#222630", "#404858", "#667288"])
    hazard_mat = make_mat("buf_hazard", ["#8A5410", "#E0901E", "#FFD054"])
    wood_mat = make_mat("buf_wood", ["#3B2418", "#643D28", "#8C583B"])

    add_box("base_L", (-0.36, 0.0, 0.08), (0.14, 0.88, 0.12), steel_mat, bevel=0.01)
    add_box("base_R", (0.36, 0.0, 0.08), (0.14, 0.88, 0.12), steel_mat, bevel=0.01)
    add_box("strut_L", (-0.36, 0.05, 0.32), (0.12, 0.16, 0.52), steel_mat, rot=(math.radians(24), 0.0, 0.0), bevel=0.01)
    add_box("strut_R", (0.36, 0.05, 0.32), (0.12, 0.16, 0.52), steel_mat, rot=(math.radians(24), 0.0, 0.0), bevel=0.01)
    add_box("crossbeam", (0.0, -0.08, 0.44), (0.98, 0.20, 0.22), hazard_mat, bevel=0.02)
    add_box("buffer_pad", (0.0, -0.19, 0.44), (0.72, 0.08, 0.16), wood_mat, bevel=0.01)

scene.render.filepath = out_path
bpy.ops.render.render(write_still=True)
print("PROP_BLENDER_OK", spec["id"])
'''


def _postprocess(im_bytes: bytes, w: int, h: int, outline: bool) -> bytes:
    import numpy as np
    from PIL import Image

    im = Image.open(io.BytesIO(im_bytes)).convert("RGBA")
    small = im.resize((w, h), Image.Resampling.NEAREST)
    arr = np.array(small, dtype=np.uint8)
    alpha = arr[:, :, 3] > 60
    out = arr.copy()
    out[~alpha] = (0, 0, 0, 0)
    if outline:
        padded = np.pad(alpha, 1, mode="constant", constant_values=False)
        dilated = padded[:-2, 1:-1] | padded[2:, 1:-1] | padded[1:-1, :-2] | padded[1:-1, 2:]
        out[dilated & (~alpha)] = (17, 19, 24, 255)
    buf = io.BytesIO()
    Image.fromarray(out, "RGBA").save(buf, format="PNG")
    return buf.getvalue()


@app.function(image=blender_image, cpu=4.0, timeout=180)
def render_prop(spec: Dict[str, Any]) -> Dict[str, Any]:
    with tempfile.TemporaryDirectory() as tmp:
        script_path = Path(tmp) / "render_prop.py"
        out_raw = Path(tmp) / f"{spec['id']}_raw.png"
        script_path.write_text(BLENDER_PROP_SCRIPT, encoding="utf-8")
        cfg = json.dumps({"out_path": str(out_raw), "spec": spec})
        proc = subprocess.run(
            ["blender", "-b", "--python-exit-code", "1", "--python", str(script_path), "--", cfg],
            capture_output=True,
            text=True,
        )
        if proc.returncode != 0:
            raise RuntimeError(f"Blender failed for {spec['id']}:\n{proc.stderr[-1200:]}")
        png = _postprocess(out_raw.read_bytes(), int(spec["w"]), int(spec["h"]), bool(spec["outline"]))
        return {"id": spec["id"], "png": png}


@app.local_entrypoint()
def main(install: bool = True) -> None:
    from PIL import Image, ImageDraw, ImageFont

    results = list(render_prop.map(PROP_SPECS))
    out_dir = Path("tools/ai_dev/out/modal_env_props")
    out_dir.mkdir(parents=True, exist_ok=True)
    install_dir = Path("assets/textures/env")
    install_dir.mkdir(parents=True, exist_ok=True)

    preview = Image.new("RGBA", (760, 340), (24, 28, 36, 255))
    draw = ImageDraw.Draw(preview)
    font = ImageFont.load_default()
    x_cursor = 20
    y_cursor = 24

    for idx, res in enumerate(results):
        pid = res["id"]
        png = res["png"]
        (out_dir / f"{pid}.png").write_bytes(png)
        if install:
            (install_dir / f"{pid}.png").write_bytes(png)

        im = Image.open(io.BytesIO(png)).convert("RGBA")
        scale = 3 if im.width <= 64 else 2
        scaled = im.resize((im.width * scale, im.height * scale), Image.Resampling.NEAREST)
        if x_cursor + scaled.width + 24 > preview.width:
            x_cursor = 20
            y_cursor += 180
        preview.alpha_composite(scaled, (x_cursor, y_cursor + 18))
        draw.text((x_cursor, y_cursor), f"{pid} ({im.width}x{im.height})", font=font, fill=(230, 238, 248, 255))
        x_cursor += scaled.width + 26
        print(f"Saved {pid}.png ({len(png)} bytes)")

    preview_path = out_dir / "preview_env_props.png"
    preview.save(preview_path, format="PNG")
    print("Preview saved:", preview_path)
