"""Modal.com v1.7 Asset Generator (Blender CPU 3-Band Toon Chopper + L4 GPU Audio).

Generates:
  1. Blender CPU ($0 GPU):
     - assets/textures/env/extraction_chopper_hull.png  (192x112 tactical rescue helicopter hull)
     - assets/textures/env/extraction_chopper_rotor.png (160x160 spinning 4-blade main rotor)
  2. AudioLDM2-large (Modal L4 GPU, cached weights):
     - assets/audio/pack/v15/generator_start.ogg        (diesel generator crank & ignition)
     - assets/audio/pack/v15/chopper_rotor.ogg          (4.0s seamless helicopter rotor thump loop)

Usage:
  modal run tools/ai_dev/modal_v17_assets.py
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

app = modal.App("z-survivor-v17-assets")

vol = modal.Volume.from_name("hy3d-models-cache", create_if_missing=True)
CACHE_DIR = "/cache"

blender_image = (
    modal.Image.debian_slim(python_version="3.11")
    .apt_install("blender", "libgl1", "libglib2.0-0", "libxi6", "libxrender1")
    .pip_install("pillow", "numpy")
)

audio_gpu_image = (
    modal.Image.debian_slim(python_version="3.11")
    .apt_install("ffmpeg")
    .env({"HF_HOME": CACHE_DIR, "TOKENIZERS_PARALLELISM": "false"})
    .pip_install(
        "torch==2.5.1",
        "torchaudio==2.5.1",
        index_url="https://download.pytorch.org/whl/cu124",
    )
    .pip_install(
        "diffusers==0.32.2",
        "transformers==4.48.3",
        "accelerate==1.2.1",
        "scipy",
        "numpy<2.0",
        "soundfile",
    )
)


BLENDER_CHOPPER_SCRIPT = r'''
import bpy
import json
import math
import sys
from mathutils import Euler, Vector

argv = sys.argv
args = argv[argv.index("--") + 1:] if "--" in argv else []
cfg = json.loads(args[0])
out_path = cfg["out_path"]
part = cfg["part"]
w_px = int(cfg["w"])
h_px = int(cfg["h"])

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

world = bpy.data.worlds.new("ChopperWorld")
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
cam_data.ortho_scale = float(cfg["ortho"])
cam_obj = bpy.data.objects.new("OrthoCam", cam_data)
scene.collection.objects.link(cam_obj)
scene.camera = cam_obj

if part == "rotor":
    cam_obj.location = (0.0, 0.0, 6.0)
    cam_obj.rotation_euler = Euler((0.0, 0.0, 0.0), "XYZ")
else:
    cam_target = Vector((0.0, 0.0, 0.65))
    pitch = math.radians(52.0)
    dist = 8.0
    cam_obj.location = (0.0, -dist * math.cos(pitch), cam_target.z + dist * math.sin(pitch))
    cam_obj.rotation_euler = (cam_target - cam_obj.location).to_track_quat("-Z", "Y").to_euler()

KEY_DIR = Vector((-0.55, -0.58, 0.60)).normalized()
RIM_DIR = Vector((0.45, 0.65, 0.52)).normalized()


def srgb_to_lin(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_lin(h: str):
    h = h.lstrip("#")
    return (srgb_to_lin(int(h[0:2], 16) / 255.0), srgb_to_lin(int(h[2:4], 16) / 255.0), srgb_to_lin(int(h[4:6], 16) / 255.0))


def make_toon_mat(name, stops, ao_str=0.35, emissive=0.0):
    s0, s1, s2 = hex_lin(stops[0]), hex_lin(stops[1]), hex_lin(stops[2])
    s3 = hex_lin(stops[3]) if len(stops) >= 4 else None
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
    shade = mr.outputs["Result"]

    if ao_str > 0.0:
        ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
        ao.samples = 10
        ao.inputs["Distance"].default_value = 0.30
        ao_inv = nt.nodes.new("ShaderNodeMath")
        ao_inv.operation = "SUBTRACT"
        ao_inv.inputs[0].default_value = 1.0
        nt.links.new(ao.outputs["AO"], ao_inv.inputs[1])
        ao_mul = nt.nodes.new("ShaderNodeMath")
        ao_mul.operation = "MULTIPLY"
        ao_mul.inputs[1].default_value = ao_str
        nt.links.new(ao_inv.outputs["Value"], ao_mul.inputs[0])
        sub = nt.nodes.new("ShaderNodeMath")
        sub.operation = "SUBTRACT"
        sub.use_clamp = True
        nt.links.new(shade, sub.inputs[0])
        nt.links.new(ao_mul.outputs["Value"], sub.inputs[1])
        shade = sub.outputs["Value"]

    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "CONSTANT"
    ramp.color_ramp.elements[0].position = 0.0
    ramp.color_ramp.elements[0].color = (*s0, 1.0)
    ramp.color_ramp.elements[1].position = 0.38
    ramp.color_ramp.elements[1].color = (*s1, 1.0)
    e2 = ramp.color_ramp.elements.new(0.74)
    e2.color = (*s2, 1.0)
    nt.links.new(shade, ramp.inputs["Fac"])
    col = ramp.outputs["Color"]

    if s3 is not None:
        dot_r = nt.nodes.new("ShaderNodeVectorMath")
        dot_r.operation = "DOT_PRODUCT"
        dot_r.inputs[1].default_value = tuple(RIM_DIR)
        nt.links.new(geom.outputs["Normal"], dot_r.inputs[0])
        gt = nt.nodes.new("ShaderNodeMath")
        gt.operation = "GREATER_THAN"
        gt.inputs[1].default_value = 0.78
        nt.links.new(dot_r.outputs["Value"], gt.inputs[0])
        mix = nt.nodes.new("ShaderNodeMixRGB")
        mix.inputs["Color2"].default_value = (*s3, 1.0)
        nt.links.new(gt.outputs["Value"], mix.inputs["Fac"])
        nt.links.new(col, mix.inputs["Color1"])
        col = mix.outputs["Color"]

    nt.links.new(col, emit.inputs["Color"])
    nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    return m


def add_box(name, loc, dims, mat, rot=(0.0, 0.0, 0.0), bevel=0.04):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    o = bpy.context.active_object
    o.name = name
    o.scale = dims
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel > 0.0:
        mod = o.modifiers.new("Bevel", "BEVEL")
        mod.width = min(bevel, min(dims) * 0.28)
        mod.segments = 2
    o.rotation_euler = Euler(rot, "XYZ")
    o.data.materials.append(mat)
    return o


def add_cyl(name, loc, r, d, mat, rot=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_cylinder_add(vertices=18, radius=r, depth=d, location=loc)
    o = bpy.context.active_object
    o.name = name
    o.rotation_euler = Euler(rot, "XYZ")
    o.data.materials.append(mat)
    return o


m_hull   = make_toon_mat("hull",   ["#1E2B26", "#344A40", "#527060", "#769884"])
m_dark   = make_toon_mat("dark",   ["#13171F", "#242C3B", "#3E4A60"])
m_glass  = make_toon_mat("glass",  ["#0E4B5A", "#22D3EE", "#CFFAFE"], ao_str=0.0, emissive=0.22)
m_amber  = make_toon_mat("amber",  ["#92400E", "#F59E0B", "#FEF08A"], ao_str=0.0, emissive=0.28)
m_green  = make_toon_mat("green",  ["#14532D", "#22C55E", "#86EFAC"], ao_str=0.0, emissive=0.35)
m_red    = make_toon_mat("red",    ["#7F1D1D", "#EF4444", "#FCA5A5"], ao_str=0.0, emissive=0.35)
m_blade  = make_toon_mat("blade",  ["#181D26", "#333D4E", "#64748B"])

if part == "hull":
    # Tactical olive-slate Vanguard rescue gunship facing Left (-X)
    add_box("cabin_main", (-0.30, 0.0, 0.72), (2.20, 1.12, 0.88), m_hull, bevel=0.14)
    add_box("nose_cone", (-1.52, 0.0, 0.56), (0.80, 0.88, 0.54), m_hull, rot=(0.0, math.radians(-16.0), 0.0), bevel=0.12)
    add_box("cockpit_glass", (-1.28, 0.0, 0.90), (0.72, 0.82, 0.36), m_glass, rot=(0.0, math.radians(-28.0), 0.0), bevel=0.05)
    add_box("cabin_door_bay", (-0.28, -0.55, 0.62), (0.95, 0.08, 0.56), m_dark, bevel=0.02)
    add_box("cabin_stripe", (-0.25, -0.57, 0.96), (1.75, 0.04, 0.12), m_amber, bevel=0.01)
    add_box("cabin_stripe_b", (-0.25, 0.57, 0.96), (1.75, 0.04, 0.12), m_amber, bevel=0.01)
    # Twin turbine pods + rotor mast
    add_cyl("turb_L", (-0.05, 0.38, 1.18), 0.20, 1.25, m_dark, rot=(0.0, math.radians(90.0), 0.0))
    add_cyl("turb_R", (-0.05, -0.38, 1.18), 0.20, 1.25, m_dark, rot=(0.0, math.radians(90.0), 0.0))
    add_cyl("mast", (-0.22, 0.0, 1.32), 0.14, 0.34, m_dark)
    # Tail boom + stabilizer + tail rotor
    add_box("tail_boom", (1.65, 0.0, 0.78), (2.15, 0.34, 0.36), m_hull, rot=(0.0, math.radians(4.0), 0.0), bevel=0.06)
    add_box("tail_stripe", (1.85, 0.0, 0.78), (0.28, 0.37, 0.39), m_amber, bevel=0.01)
    add_box("tail_fin", (2.68, 0.0, 1.08), (0.48, 0.16, 0.92), m_hull, rot=(0.0, math.radians(-22.0), 0.0), bevel=0.03)
    add_box("h_stab", (2.20, 0.0, 0.80), (0.28, 1.10, 0.08), m_dark, bevel=0.015)
    add_cyl("tail_rotor", (2.78, -0.16, 1.22), 0.34, 0.06, m_blade, rot=(math.radians(90.0), 0.0, 0.0))
    # Landing skids & struts
    for sy in (-0.64, 0.64):
        add_cyl(f"skid_{sy}", (-0.30, sy, 0.10), 0.055, 2.25, m_dark, rot=(0.0, math.radians(90.0), 0.0))
        for sx in (-0.95, 0.25):
            add_cyl(f"strut_{sx}_{sy}", (sx, sy * 0.78, 0.28), 0.045, 0.42, m_dark, rot=(math.radians(22.0 * (1 if sy > 0 else -1)), 0.0, 0.0))
    # Navigation beacons + nose searchlight
    add_box("nose_lamp", (-1.86, 0.0, 0.42), (0.14, 0.24, 0.14), m_amber, bevel=0.02)
    add_box("nav_port", (-0.15, -0.60, 0.44), (0.12, 0.10, 0.10), m_red, bevel=0.02)
    add_box("nav_stbd", (-0.15, 0.60, 0.44), (0.12, 0.10, 0.10), m_green, bevel=0.02)
else:
    # 4-blade main rotor centered at origin for smooth Godot rotation
    add_cyl("hub", (0.0, 0.0, 0.0), 0.22, 0.14, m_dark)
    add_cyl("hub_cap", (0.0, 0.0, 0.08), 0.10, 0.06, m_amber)
    for angle_deg in (0, 90, 180, 270):
        ang = math.radians(angle_deg)
        bx, by = math.cos(ang) * 1.15, math.sin(ang) * 1.15
        add_box(f"blade_{angle_deg}", (bx, by, 0.0), (2.15, 0.17, 0.04), m_blade, rot=(0.0, 0.0, ang), bevel=0.01)
        tx, ty = math.cos(ang) * 2.08, math.sin(ang) * 2.08
        add_box(f"tip_{angle_deg}", (tx, ty, 0.005), (0.24, 0.18, 0.045), m_amber, rot=(0.0, 0.0, ang), bevel=0.005)

scene.render.filepath = out_path
bpy.ops.render.render(write_still=True)
print("CHOPPER_OK", part)
'''


def _postprocess_outline(png_bytes: bytes, w: int, h: int, alpha_scale: float = 1.0) -> bytes:
    import numpy as np
    from PIL import Image

    im = Image.open(io.BytesIO(png_bytes)).convert("RGBA")
    small = im.resize((w, h), Image.Resampling.NEAREST)
    arr = np.array(small, dtype=np.uint8)
    alpha = arr[:, :, 3] > 80
    padded = np.pad(alpha, 1, mode="constant", constant_values=False)
    dilated = padded[:-2, 1:-1] | padded[2:, 1:-1] | padded[1:-1, :-2] | padded[1:-1, 2:]
    outline = dilated & (~alpha)
    out = arr.copy()
    out[~alpha] = (0, 0, 0, 0)
    out[alpha, 3] = int(round(255 * alpha_scale))
    out[outline] = (17, 19, 24, int(round(255 * alpha_scale)))
    buf = io.BytesIO()
    Image.fromarray(out, "RGBA").save(buf, format="PNG")
    return buf.getvalue()


@app.function(image=blender_image, cpu=4.0, timeout=240)
def generate_chopper_sprites() -> Dict[str, bytes]:
    specs = [
        {"rel": "assets/textures/env/extraction_chopper_hull.png", "part": "hull", "w": 192, "h": 112, "ortho": 5.35, "alpha_scale": 1.0},
        {"rel": "assets/textures/env/extraction_chopper_rotor.png", "part": "rotor", "w": 160, "h": 160, "ortho": 4.75, "alpha_scale": 0.88},
    ]
    outputs: Dict[str, bytes] = {}
    with tempfile.TemporaryDirectory() as tmp:
        tmp_dir = Path(tmp)
        script_path = tmp_dir / "chopper.py"
        script_path.write_text(BLENDER_CHOPPER_SCRIPT, encoding="utf-8")
        for spec in specs:
            raw_out = tmp_dir / f"{spec['part']}.png"
            cfg = json.dumps({"out_path": str(raw_out), "part": spec["part"], "w": spec["w"], "h": spec["h"], "ortho": spec["ortho"]})
            proc = subprocess.run(
                ["blender", "-b", "--python-exit-code", "1", "--python", str(script_path), "--", cfg],
                capture_output=True,
                text=True,
            )
            if proc.returncode != 0:
                raise RuntimeError(f"Blender failed for {spec['part']}:\n{proc.stderr[-1200:]}")
            outputs[spec["rel"]] = _postprocess_outline(raw_out.read_bytes(), int(spec["w"]), int(spec["h"]), float(spec["alpha_scale"]))
            print(f"[blender] {spec['rel']} ({len(outputs[spec['rel']])} B)")
    return outputs


@app.function(image=audio_gpu_image, gpu="L4", volumes={CACHE_DIR: vol}, timeout=420)
def generate_v17_audio() -> Dict[str, bytes]:
    import numpy as np
    import scipy.io.wavfile as wavfile
    import torch
    from diffusers import AudioLDM2Pipeline

    pipe = AudioLDM2Pipeline.from_pretrained("cvssp/audioldm2-large", torch_dtype=torch.float16).to("cuda")
    vol.commit()

    sr = 16000
    specs = [
        {
            "rel": "assets/audio/pack/v15/generator_start.ogg",
            "prompt": "Portable diesel emergency backup generator engine cranking over and starting up into a steady mechanical hum, dry foley sound effect, no music",
            "neg": "music, speech, voice, explosion",
            "gen_sec": 3.5,
            "max_sec": 2.2,
            "loop": False,
            "seed": 701,
        },
        {
            "rel": "assets/audio/pack/v15/chopper_rotor.ogg",
            "prompt": "Military rescue helicopter heavy rhythmic spinning main rotor blades thumping steadily overhead in night air, continuous loop sound effect, no music",
            "neg": "music, speech, voice, explosion, siren",
            "gen_sec": 6.0,
            "max_sec": 4.0,
            "loop": True,
            "seed": 702,
        },
    ]

    outputs: Dict[str, bytes] = {}
    with tempfile.TemporaryDirectory() as tmp:
        tmp_dir = Path(tmp)
        for idx, spec in enumerate(specs):
            best = None
            best_peak = -1.0
            for attempt in range(3):
                gen = torch.Generator("cuda").manual_seed(int(spec["seed"]) + attempt * 53)
                res = pipe(
                    spec["prompt"],
                    negative_prompt=spec["neg"],
                    num_inference_steps=50,
                    audio_length_in_s=float(spec["gen_sec"]),
                    guidance_scale=4.0,
                    generator=gen,
                )
                cand = np.asarray(res.audios[0], dtype=np.float32)
                cand = cand - float(np.mean(cand))
                pk = float(np.max(np.abs(cand)))
                if pk > best_peak:
                    best_peak = pk
                    best = cand
                if pk >= 0.05:
                    break

            raw_wav = tmp_dir / f"v17_{idx}.wav"
            out_ogg = tmp_dir / f"v17_{idx}.ogg"
            if spec["loop"]:
                arr = best
                xfade = min(int(0.85 * sr), len(arr) // 4)
                body = arr[xfade:-xfade]
                t = np.linspace(0.0, 1.0, xfade, dtype=np.float32)
                seam = arr[-xfade:] * np.cos(t * math.pi * 0.5) + arr[:xfade] * np.sin(t * math.pi * 0.5)
                looped = np.concatenate([seam, body])[: int(spec["max_sec"] * sr)]
                looped = (looped / (float(np.max(np.abs(looped))) + 1e-8)) * 0.85
                wavfile.write(str(raw_wav), sr, (np.clip(looped, -0.98, 0.98) * 32767.0).astype(np.int16))
            else:
                clip = best[: int(spec["max_sec"] * sr)].copy()
                clip = (clip / (float(np.max(np.abs(clip))) + 1e-8)) * 0.89
                fi, fo = int(0.01 * sr), int(0.12 * sr)
                clip[:fi] *= np.linspace(0.0, 1.0, fi, dtype=np.float32)
                clip[-fo:] *= np.linspace(1.0, 0.0, fo, dtype=np.float32)
                wavfile.write(str(raw_wav), sr, (np.clip(clip, -0.98, 0.98) * 32767.0).astype(np.int16))

            subprocess.run(
                ["ffmpeg", "-y", "-i", str(raw_wav), "-af", "highpass=f=40", "-ac", "1", "-c:a", "libvorbis", "-q:a", "4", str(out_ogg)],
                check=True,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
            outputs[spec["rel"]] = out_ogg.read_bytes()
            print(f"[audio] {spec['rel']} ({len(outputs[spec['rel']])} B, peak={best_peak:.3f})")
    return outputs


@app.local_entrypoint()
def main() -> None:
    c_call = generate_chopper_sprites.spawn()
    a_call = generate_v17_audio.spawn()
    total = 0
    for res in (c_call.get(), a_call.get()):
        for rel, data in res.items():
            dest = Path(rel)
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_bytes(data)
            total += len(data)
            print("Wrote:", dest, len(data))
    print(f"DONE v1.7 assets ({total / 1024:.1f} KB)")
