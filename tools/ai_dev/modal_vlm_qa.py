#!/usr/bin/env python3
"""Modal.com GPU Pipeline #4: Serverless Qwen2.5-VL Visual QA Critic for Z-Survivor: Outbreak.

Audits all 6 WebGL 960x540 QA screenshots (plus optional overview_6up.png) in a single
Modal L40S GPU batch using `Qwen/Qwen2.5-VL-7B-Instruct` (weights cached in `hy3d-models-cache`).

Can be invoked standalone:
  modal run tools/ai_dev/modal_vlm_qa.py
  modal run tools/ai_dev/modal_vlm_qa.py --screens-dir tools/ai_dev/out/qa_screens --out-json /tmp/vlm_qa.json

Or called automatically by `tools/ai_dev/qa_visual.py --critic modal` / `--critic auto`.
"""
from __future__ import annotations

import ast
import io
import json
import re
from pathlib import Path
from typing import Any, Dict, List, Tuple

import modal

app = modal.App("z-survivor-vlm-qa")

vol = modal.Volume.from_name("hy3d-models-cache", create_if_missing=True)
CACHE_DIR = "/cache"
MODEL_ID = "Qwen/Qwen2.5-VL-7B-Instruct"

vlm_image = (
    modal.Image.debian_slim(python_version="3.11")
    .env({"HF_HOME": CACHE_DIR, "TOKENIZERS_PARALLELISM": "false"})
    .pip_install(
        "torch==2.5.1",
        "torchvision==0.20.1",
        index_url="https://download.pytorch.org/whl/cu124",
    )
    .pip_install(
        "transformers==4.49.0",
        "accelerate==1.2.1",
        "safetensors",
        "huggingface_hub>=0.27.0,<1.0",
        "pillow",
        "numpy<2.0",
    )
)

DEFAULT_SCREENS: List[Tuple[str, str]] = [
    ("01_lobby", "TitleLobby default state (operator portrait, armory, deploy button, background art)"),
    ("02_day_scavenge", "Wave 1 Day Scavenge street + HUD (seamless asphalt, FLUX building facades, street decals, neon signs, player sprite)"),
    ("03_safehouse_interior", "Player inside Safehouse near workbench/door (interior floor tiles, wall caps, props, warm lighting)"),
    ("04_night_combat", "Night Horde lighting cone + 2D normal-mapped shadows + entities + pixel projectiles/action"),
    ("05_wave_shop", "Wave Shop / Crafting modal open over arena"),
    ("06_dawn_dilemma", "Dawn Dilemma narrative modal open"),
]


def _repair_json_text(raw_obj: str) -> str:
    """Repair common minor VLM JSON formatting glitches before parsing."""
    s = raw_obj.strip()
    # Replace smart quotes with ASCII double quotes
    s = s.replace("\u201c", '"').replace("\u201d", '"').replace("\u2018", "'").replace("\u2019", "'")
    # Remove trailing commas before closing ] or }
    s = re.sub(r",\s*([}\]])", r"\1", s)
    # Insert missing commas between consecutive quoted strings across lines in arrays
    s = re.sub(r'("\s*)\n(\s*")', r'\1,\n\2', s)
    # Insert missing commas between } and { or ] and " across lines
    s = re.sub(r'([}\]])\s*\n(\s*["{\[])', r'\1,\n\2', s)
    return s


def _extract_json_obj(raw: str) -> Dict[str, Any]:
    text = raw.strip()
    if "```" in text:
        for chunk in text.split("```"):
            chunk = chunk.strip()
            if chunk.startswith("json"):
                chunk = chunk[4:].strip()
            if chunk.startswith("{"):
                text = chunk
                break
    start = text.find("{")
    if start < 0:
        raise ValueError(f"VLM did not return JSON: {raw[:260]}")
    end = text.rfind("}")
    candidate = text[start : end + 1] if end > start else text[start:]

    # Pass 1: strict json.loads
    try:
        parsed = json.loads(candidate)
        if isinstance(parsed, dict):
            return parsed
    except json.JSONDecodeError:
        pass

    # Pass 2: repaired JSON (trailing/missing commas, smart quotes)
    repaired = _repair_json_text(candidate)
    try:
        parsed = json.loads(repaired)
        if isinstance(parsed, dict):
            return parsed
    except json.JSONDecodeError:
        pass

    # Pass 3: close truncated trailing string/array/object cleanly
    trunc = repaired.rstrip().rstrip(",")
    if trunc.count('"') % 2 == 1:
        trunc += '"'
    open_sq = trunc.count("[") - trunc.count("]")
    open_br = trunc.count("{") - trunc.count("}")
    trunc += "]" * max(0, open_sq) + "}" * max(0, open_br)
    trunc = _repair_json_text(trunc)
    try:
        parsed = json.loads(trunc)
        if isinstance(parsed, dict):
            return parsed
    except json.JSONDecodeError:
        pass

    # Pass 4: Python-style dict literal fallback
    try:
        lit = ast.literal_eval(repaired)
        if isinstance(lit, dict):
            return lit
    except (SyntaxError, ValueError):
        pass

    # Pass 5: regex field extraction fallback so partial output is never lost
    score_m = re.search(r'"readability_score"\s*:\s*(\d+)', candidate)
    if score_m:
        def _extract_str_list(key: str) -> List[str]:
            m = re.search(rf'"{key}"\s*:\s*\[([^\]]*)', candidate, flags=re.DOTALL)
            if not m:
                return []
            return [x.strip() for x in re.findall(r'"([^"\\]*(?:\\.[^"\\]*)*)"', m.group(1)) if x.strip()]

        return {
            "layout_overlaps": _extract_str_list("layout_overlaps"),
            "readability_score": int(score_m.group(1)),
            "art_cohesion_issues": _extract_str_list("art_cohesion_issues"),
            "visual_strengths": _extract_str_list("visual_strengths"),
            "top_3_fixes": _extract_str_list("top_3_fixes"),
        }

    raise ValueError(f"Could not parse VLM JSON: {candidate[:240]}")


def _normalize_str_list(items: Any, limit: int) -> List[str]:
    if not isinstance(items, list):
        return []
    out: List[str] = []
    for x in items:
        if isinstance(x, dict):
            region = str(x.get("region") or x.get("area") or x.get("location") or "").strip()
            desc = str(x.get("description") or x.get("fix") or x.get("issue") or x.get("text") or "").strip()
            if region and desc:
                s = f"[{region}] {desc}"
            elif desc:
                s = desc
            else:
                s = "; ".join(f"{k}: {v}" for k, v in x.items() if str(v).strip())
        else:
            s = str(x).strip()
        if s:
            out.append(s)
        if len(out) >= limit:
            break
    return out


def _build_screen_prompt(screen_id: str, desc: str) -> str:
    return (
        f"You are a candid, senior 2D pixel-art director and UI/UX reviewer auditing a 960x540 indie top-down "
        f"zombie survival shooter screenshot (Z-Survivor: Outbreak).\n"
        f"Screen: {screen_id} ({desc})\n\n"
        "Be honest and specific—do NOT rubber-stamp generic praise. Inspect what is actually visible:\n"
        "1. layout_overlaps: list any clipped, overlapping, crowded, or misaligned UI text/buttons/panels at 960x540 (empty list if genuinely clean).\n"
        "2. readability_score (integer 1-10): be strict. Evaluate figure-ground contrast, player/zombie silhouette pop, lighting depth, and UI scannability.\n"
        "3. art_cohesion_issues: list real visual flaws visible in this frame (e.g., flat untextured rectangles, clashing pixel scales, repetitive ground, muddy/dark zones, harsh borders, awkward roof labels, floating objects).\n"
        "4. visual_strengths: 1-3 concrete elements that look cohesive and effective in this frame.\n"
        "5. top_3_fixes: up to 3 high-impact, actionable visual/UI improvements with approximate screen region (e.g. '[top-left HUD] ...', '[center asphalt] ...').\n\n"
        "CRITICAL FORMATTING RULES:\n"
        "- Reply ONLY with a single valid JSON object (no markdown fences, no commentary).\n"
        "- Every element inside every array MUST be a plain double-quoted string (never nested objects).\n"
        '{"layout_overlaps": [], "readability_score": 7, "art_cohesion_issues": ["..."], '
        '"visual_strengths": ["..."], "top_3_fixes": ["..."]}'
    )


@app.function(
    image=vlm_image,
    gpu="L40S",
    volumes={CACHE_DIR: vol},
    timeout=600,
)
def critique_screens_batch(items: List[Dict[str, Any]]) -> List[Dict[str, Any]]:
    import torch
    from PIL import Image
    from transformers import AutoProcessor, Qwen2_5_VLForConditionalGeneration

    device = "cuda" if torch.cuda.is_available() else "cpu"
    print(f"[modal_vlm_qa] Loading {MODEL_ID} on {device} for {len(items)} screens...")
    model = Qwen2_5_VLForConditionalGeneration.from_pretrained(
        MODEL_ID,
        torch_dtype=torch.bfloat16,
        attn_implementation="sdpa",
        device_map="auto",
    )
    model.eval()
    processor = AutoProcessor.from_pretrained(
        MODEL_ID,
        min_pixels=256 * 28 * 28,
        max_pixels=1024 * 28 * 28,
    )
    vol.commit()

    results: List[Dict[str, Any]] = []
    for idx, item in enumerate(items, start=1):
        screen_id = str(item["screen_id"])
        desc = str(item["desc"])
        img = Image.open(io.BytesIO(item["png_bytes"])).convert("RGB")

        messages = [
            {
                "role": "system",
                "content": "You are a candid 2D game art director and UI reviewer. Reply ONLY with valid JSON.",
            },
            {
                "role": "user",
                "content": [
                    {"type": "image"},
                    {"type": "text", "text": _build_screen_prompt(screen_id, desc)},
                ],
            },
        ]

        text = processor.apply_chat_template(messages, tokenize=False, add_generation_prompt=True)
        inputs = processor(
            text=[text],
            images=[img],
            padding=True,
            return_tensors="pt",
        ).to(device)

        with torch.no_grad():
            generated_ids = model.generate(
                **inputs,
                max_new_tokens=768,
                do_sample=False,
            )
        trimmed = [
            out_ids[len(in_ids) :]
            for in_ids, out_ids in zip(inputs.input_ids, generated_ids)
        ]
        raw_reply = processor.batch_decode(
            trimmed,
            skip_special_tokens=True,
            clean_up_tokenization_spaces=False,
        )[0].strip()

        try:
            parsed = _extract_json_obj(raw_reply)
            score = max(1, min(10, int(parsed.get("readability_score", 7) or 7)))
            entry = {
                "screen": screen_id,
                "source": f"modal:{MODEL_ID}",
                "layout_overlaps": _normalize_str_list(parsed.get("layout_overlaps", []), 6),
                "readability_score": score,
                "art_cohesion_issues": _normalize_str_list(parsed.get("art_cohesion_issues", []), 6),
                "visual_strengths": _normalize_str_list(parsed.get("visual_strengths", []), 4),
                "top_3_fixes": _normalize_str_list(parsed.get("top_3_fixes", []), 3),
            }
        except Exception as exc:
            entry = {
                "screen": screen_id,
                "source": f"modal:{MODEL_ID} (parse_error)",
                "layout_overlaps": [],
                "readability_score": 6,
                "art_cohesion_issues": [f"JSON parse error: {str(exc)[:140]}"],
                "visual_strengths": [],
                "top_3_fixes": [raw_reply[:200]],
            }
        results.append(entry)
        print(
            f"  [{idx}/{len(items)}] {screen_id:22s} score={entry['readability_score']}/10 "
            f"overlaps={len(entry['layout_overlaps'])} art_issues={len(entry['art_cohesion_issues'])}"
        )

    return results


@app.local_entrypoint()
def main(
    screens_dir: str = "tools/ai_dev/out/qa_screens",
    out_json: str = "tools/ai_dev/out/qa_screens/modal_vlm_audit.json",
    manifest_json: str = "",
) -> None:
    repo_root = Path(__file__).resolve().parents[2]
    sdir = Path(screens_dir)
    if not sdir.is_absolute():
        sdir = repo_root / sdir

    payload: List[Dict[str, Any]] = []
    if manifest_json:
        mpath = Path(manifest_json)
        if not mpath.is_absolute():
            mpath = repo_root / mpath
        manifest = json.loads(mpath.read_text(encoding="utf-8"))
        for row in manifest:
            p = Path(row["path"])
            if not p.is_absolute():
                p = repo_root / p
            if p.is_file():
                payload.append({
                    "screen_id": str(row["screen_id"]),
                    "desc": str(row["desc"]),
                    "png_bytes": p.read_bytes(),
                })
    else:
        for screen_id, desc in DEFAULT_SCREENS:
            p = sdir / f"{screen_id}.png"
            if p.is_file():
                payload.append({
                    "screen_id": screen_id,
                    "desc": desc,
                    "png_bytes": p.read_bytes(),
                })

    if not payload:
        raise SystemExit(f"No QA screen PNGs found in {sdir}")

    print(f"Dispatching {len(payload)} screenshots to Modal L40S ({MODEL_ID})...")
    results = critique_screens_batch.remote(payload)

    out_path = Path(out_json)
    if not out_path.is_absolute():
        out_path = repo_root / out_path
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(json.dumps(results, indent=2), encoding="utf-8")
    print(f"Saved Modal VLM visual QA audit ({len(results)} screens) to {out_path}")
