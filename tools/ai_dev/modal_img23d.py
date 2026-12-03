"""Modal.com GPU Image-to-3D (.glb) generator using Tencent Hunyuan3D-2.

Usage:
  modal run tools/ai_dev/modal_img23d.py --image tools/ai_dev/out/modal_swat/swat_concept.png --out tools/ai_dev/out/modal_swat/swat.glb
"""

from __future__ import annotations

from pathlib import Path

import modal

app = modal.App("z-survivor-img23d")
vol = modal.Volume.from_name("hy3d-models-cache", create_if_missing=True)
CACHE_DIR = "/cache"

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


@app.function(
    image=hy3d_image,
    gpu="L40S",
    volumes={CACHE_DIR: vol},
    timeout=1800,
)
def image_to_glb(image_bytes: bytes, with_texture: bool = True) -> bytes:
    import io
    import sys
    sys.path.insert(0, "/opt/Hunyuan3D-2")

    from PIL import Image
    from hy3dgen.rembg import BackgroundRemover
    from hy3dgen.shapegen import Hunyuan3DDiTFlowMatchingPipeline

    img = Image.open(io.BytesIO(image_bytes)).convert("RGBA")
    rembg = BackgroundRemover()
    img = rembg(img)

    shape_pipe = Hunyuan3DDiTFlowMatchingPipeline.from_pretrained(
        "tencent/Hunyuan3D-2",
        subfolder="hunyuan3d-dit-v2-0",
        use_safetensors=True,
    )
    mesh = shape_pipe(image=img, num_inference_steps=30, octree_resolution=256)[0]

    if with_texture:
        from hy3dgen.texgen import Hunyuan3DPaintPipeline
        paint_pipe = Hunyuan3DPaintPipeline.from_pretrained("tencent/Hunyuan3D-2")
        mesh = paint_pipe(mesh, image=img)

    vol.commit()
    buf = io.BytesIO()
    mesh.export(buf, file_type="glb")
    return buf.getvalue()


@app.local_entrypoint()
def main(
    image: str = "tools/ai_dev/out/modal_swat/swat_concept.png",
    out: str = "tools/ai_dev/out/modal_swat/swat.glb",
    no_texture: bool = False,
) -> None:
    src = Path(image)
    if not src.is_file():
        raise FileNotFoundError(f"Missing input image: {src}")
    print(f"[modal_img23d] Uploading {src} to Modal L40S (Hunyuan3D-2)...")
    glb_bytes = image_to_glb.remote(src.read_bytes(), with_texture=not no_texture)
    dst = Path(out)
    dst.parent.mkdir(parents=True, exist_ok=True)
    dst.write_bytes(glb_bytes)
    print(f"[modal_img23d] Saved {dst} ({len(glb_bytes)} bytes)")
