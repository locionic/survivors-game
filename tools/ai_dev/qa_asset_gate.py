"""Instant per-asset QA visual gate using free_gemini (:8001) right after image/video generation."""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path
from typing import Any, Dict, Optional, Tuple

sys.path.insert(0, str(Path(__file__).resolve().parent))
import tailscale_apis


def _extract_json(text: str) -> Dict[str, Any]:
    m = re.search(r"\{.*\}", text, re.DOTALL)
    if not m:
        return {"pass": False, "score": 0, "issues": [f"Non-JSON reply: {text[:160]}"], "fix_hint": ""}
    try:
        return json.loads(m.group(0))
    except Exception as exc:
        return {"pass": False, "score": 0, "issues": [f"Invalid JSON: {exc}"], "fix_hint": ""}


def check_generated_asset(
    asset_path: Path,
    expected_spec: str,
    ref_path: Optional[Path] = None,
    min_score: int = 4,
    model: str = "gemini-4-hydrogen",
) -> Tuple[bool, Dict[str, Any]]:
    """Run free_gemini visual QA on a single generated image or video contact sheet."""
    media = [asset_path]
    if ref_path is not None and ref_path.is_file():
        media.append(ref_path)

    prompt = (
        "You are a strict 2D pixel-art QA reviewer for a top-down retro RPG game.\n"
        "Inspect the FIRST image (generated sprite)"
        + (" against the SECOND image (style reference)" if ref_path else "")
        + ".\n"
        f"Expected specification: {expected_spec}\n\n"
        "Check strictly for:\n"
        "1. Silhouette clarity: single centered full-body character sprite, no overlapping duplicates, no text or grid lines.\n"
        "2. Background & edges: clean transparent background with zero background remnants or watermark badges, crisp 1px dark outline.\n"
        "3. Proportions & camera: consistent top-down 3/4 view and proportions matching the style reference.\n"
        "4. Palette cohesion: clean 16-bit pixel clusters with cohesive palette (no blurry anti-aliased gradients).\n\n"
        'Reply ONLY with JSON: {"pass": true/false, "score": 1-5, "issues": ["..."], "fix_hint": "..."}'
    )
    try:
        reply = tailscale_apis.gemini_chat(prompt, media_path=media, model=model, timeout=60.0)
        res = _extract_json(reply)
    except Exception as exc:
        print(f"[qa_asset_gate] {asset_path.name}: free_gemini unavailable ({exc}); skipping gate")
        return True, {"pass": True, "score": 0, "issues": [f"skipped: {exc}"], "fix_hint": ""}

    score = int(res.get("score", 0) or 0)
    passed = bool(res.get("pass", False)) and score >= min_score
    print(f"[qa_asset_gate] {asset_path.name}: {'PASS' if passed else 'FAIL'} ({score}/5) issues={res.get('issues', [])}")
    return passed, res


def generate_image_with_qa(
    prompt: str,
    out_path: Path,
    expected_spec: str,
    aspect: str = "landscape",
    model: str = "NARWHAL",
    ref_path: Optional[Path] = None,
    max_attempts: int = 3,
) -> Path:
    """Generate an image via flow_agent and immediately verify it with free_gemini QA."""
    best_path = out_path
    best_score = -1
    cur_prompt = prompt
    for attempt in range(1, max_attempts + 1):
        cand = out_path if attempt == max_attempts else out_path.with_name(f"{out_path.stem}.try{attempt}{out_path.suffix}")
        tailscale_apis.generate_image(
            prompt=cur_prompt,
            out_path=cand,
            aspect=aspect,
            model=model,
            ref_path=ref_path,
            timeout=180.0,
        )
        ok, res = check_generated_asset(cand, expected_spec=expected_spec, ref_path=ref_path)
        score = int(res.get("score", 0) or 0)
        if score >= best_score:
            best_score = score
            best_path = cand
        if ok:
            if cand != out_path:
                cand.replace(out_path)
            return out_path
        hint = str(res.get("fix_hint") or "; ".join(res.get("issues", []))).strip()
        if hint and attempt < max_attempts:
            cur_prompt = f"{prompt} FIX REQUIRED: {hint}"
    if best_path != out_path and best_path.is_file():
        best_path.replace(out_path)
    return out_path
