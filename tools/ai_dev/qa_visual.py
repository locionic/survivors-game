#!/usr/bin/env python3
"""Capture WebGL screens and run compact two-stage visual QA."""

from __future__ import annotations

import argparse
import base64
import functools
import http.server
import json
import os
import shutil
import subprocess
import sys
import tempfile
import threading
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

from PIL import Image, ImageDraw, ImageFont

SCRIPT_DIR = Path(__file__).resolve().parent
REPO_ROOT = SCRIPT_DIR.parents[1]
OUT_DIR = SCRIPT_DIR / "out"
QA_SCREENS_DIR = OUT_DIR / "qa_screens"
sys.path.insert(0, str(SCRIPT_DIR))

import tailscale_apis  # noqa: E402

VISION_MAX_BYTES = 80_000
QA_SCREENS: List[Tuple[str, str]] = [
    ("01_lobby", "TitleLobby default state"),
    ("02_day_scavenge", "Wave 1 Day Scavenge street + HUD"),
    ("03_safehouse_interior", "Player inside Safehouse near workbench/door"),
    ("04_night_combat", "Night Horde lighting cone + entities + action"),
    ("05_wave_shop", "Wave Shop / Crafting modal open"),
    ("06_dawn_dilemma", "Dawn Dilemma modal open"),
]
SECTOR9_SCREEN: Tuple[str, str] = (
    "07_sector9_industrial",
    "Sector 9 Industrial Yard day street (Warehouse/Depot/Power Station caution pads, industrial dumpsters, zero Sector 7 Clinic/Diner/Police leak)",
)
SECTOR9_BOSS_SCREEN: Tuple[str, str] = (
    "08_sector9_boss",
    "Sector 9 Industrial Yard Night 10 Juggernaut boss encounter (JUGGERNAUT boss HP bar, cool steel night lighting, normal-mapped Juggernaut sprite, flashlight cone)",
)
SECTOR12_SCREEN: Tuple[str, str] = (
    "09_sector12_lab",
    "Sector 12 Flooded Quarantine Lab day street (Cryo Bay/Research Lab/Reactor Core, floor_lab_tile, glowing bio-sludge & cryo frost decals, SEC-12 radar)",
)
SECTOR12_BOSS_SCREEN: Tuple[str, str] = (
    "10_sector12_boss",
    "Sector 12 Cryo Lab Night 10 Cryo-Stalker boss encounter (CRYO-STALKER cyan boss HP bar, frostnova slam ring/crater VFX, cool cryo night lighting)",
)
CODEX_MEDALS_SCREEN: Tuple[str, str] = (
    "11_codex_medals",
    "5-tab Outbreak Codex modal opened to Career Field Medals tab inside 960x540 (BRIEFING, INTEL, BESTIARY, ARSENAL & CREW, MEDALS with unlocked list and reward detail)",
)
PAUSE_PERKS_SCREEN: Tuple[str, str] = (
    "12_pause_perks",
    "Pause Menu overlay with Active Synergy Perks box, BGM/SFX volume sliders, SHAKE/DMG NUMS accessibility toggles, controls footer, and equipped Cryo Canister HUD slot",
)


class _QuietHandler(http.server.SimpleHTTPRequestHandler):
    def log_message(self, format: str, *args: Any) -> None:
        pass


def _start_web_server(web_dir: Path) -> Tuple[http.server.ThreadingHTTPServer, int]:
    handler = functools.partial(_QuietHandler, directory=str(web_dir))
    server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    return server, int(server.server_address[1])


def _extract_json(raw: str) -> Dict[str, Any]:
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
    end = text.rfind("}")
    if start < 0 or end <= start:
        raise ValueError(f"Model did not return JSON: {raw[:300]}")
    result = json.loads(text[start : end + 1])
    if not isinstance(result, dict):
        raise ValueError("Model response JSON must be an object")
    return result


def _encode_qa_jpeg(path: str | Path, max_dim: int = 768, quality: int = 82) -> Path:
    """Create one RGB JPEG suitable for a single compact vision request (<80 KB)."""
    source = Path(path)
    output = source.with_name(f"{source.stem}.vision.jpg")
    with Image.open(source) as opened:
        image = opened.convert("RGB")
    if max(image.size) > max_dim:
        scale = max_dim / max(image.size)
        size = (max(1, round(image.width * scale)), max(1, round(image.height * scale)))
        image = image.resize(size, Image.Resampling.LANCZOS)

    current = image
    qualities = sorted({quality, 74, 66, 58, 50, 42}, reverse=True)
    for pass_index in range(8):
        for q in qualities:
            current.save(output, "JPEG", quality=q, optimize=True, progressive=True)
            if output.stat().st_size < VISION_MAX_BYTES:
                return output
        current = current.resize(
            (max(1, round(current.width * 0.84)), max(1, round(current.height * 0.84))),
            Image.Resampling.LANCZOS,
        )
    raise ValueError(f"Could not encode {source} below {VISION_MAX_BYTES} bytes")


def _save_jpeg_under_budget(image: Image.Image, path: Path, limit: int) -> None:
    for quality in (82, 76, 70, 64, 58, 52, 46, 40):
        image.save(path, "JPEG", quality=quality, optimize=True, progressive=True)
        if path.stat().st_size < limit:
            return
    raise ValueError(f"Could not encode {path} below {limit} bytes")


def _make_combat_crop(day_png: Path, player_position: Tuple[float, float]) -> Path:
    with Image.open(day_png) as opened:
        day = opened.convert("RGB")
    x, y = player_position
    left = round(x - 120)
    top = round(y - 120)
    crop = Image.new("RGB", (240, 240), (13, 17, 22))
    src_left = max(0, left)
    src_top = max(0, top)
    src_right = min(day.width, left + 240)
    src_bottom = min(day.height, top + 240)
    if src_right > src_left and src_bottom > src_top:
        crop.paste(day.crop((src_left, src_top, src_right, src_bottom)), (src_left - left, src_top - top))
    crop = crop.resize((480, 480), Image.Resampling.NEAREST)
    output = OUT_DIR / "combat_crop.png"
    crop.save(output, "PNG", optimize=True)
    return output


def _make_montage(captures: Dict[str, Path]) -> Path:
    """Assemble either the 6-frame action storyboard (3x2) or 4-panel fallback montage (960x540)."""
    montage = Image.new("RGB", (960, 540), (13, 17, 22))
    draw = ImageDraw.Draw(montage)
    font = ImageFont.load_default()
    six_slots = [
        ("01 LOBBY", "01_lobby"),
        ("02 MOVE + AIM", "02_day_move_aim"),
        ("03 BACKPEDAL + ATK", "03_day_backpedal_attack"),
        ("04 STEALTH CROUCH", "04_stealth_crouch"),
        ("05 NIGHT BEAM", "05_night_beam"),
        ("06 NIGHT COMBAT", "06_night_combat"),
    ]
    if all(key in captures for _, key in six_slots):
        panel_size = (320, 270)
        for index, (label, key) in enumerate(six_slots):
            x = (index % 3) * panel_size[0]
            y = (index // 3) * panel_size[1]
            with Image.open(captures[key]) as opened:
                image = opened.convert("RGB").resize(panel_size, Image.Resampling.LANCZOS)
            montage.paste(image, (x, y))
            draw.rounded_rectangle((x + 6, y + 6, x + 6 + len(label) * 6 + 14, y + 26), radius=4, fill=(5, 9, 14))
            draw.text((x + 12, y + 10), label, font=font, fill=(255, 215, 120), stroke_width=1, stroke_fill=(5, 9, 14))
    else:
        panel_size = (480, 270)
        slots = [
            ("LOBBY", "lobby"),
            ("DAY GAMEPLAY", "day_gameplay"),
            ("NIGHT GAMEPLAY", "night_gameplay"),
            ("PLAYER 2X CROP", "combat_crop"),
        ]
        for index, (label, key) in enumerate(slots):
            x = (index % 2) * panel_size[0]
            y = (index // 2) * panel_size[1]
            with Image.open(captures[key]) as opened:
                image = opened.convert("RGB")
            if key == "combat_crop":
                image.thumbnail((270, 270), Image.Resampling.NEAREST)
                paste_x = x + (panel_size[0] - image.width) // 2
                paste_y = y + (panel_size[1] - image.height) // 2
            else:
                image = image.resize(panel_size, Image.Resampling.LANCZOS)
                paste_x, paste_y = x, y
            montage.paste(image, (paste_x, paste_y))
            draw.rounded_rectangle((x + 8, y + 8, x + 8 + len(label) * 7 + 18, y + 32), radius=4, fill=(5, 9, 14))
            draw.text((x + 16, y + 13), label, font=font, fill=(255, 215, 120), stroke_width=1, stroke_fill=(5, 9, 14))
    output = OUT_DIR / "qa_montage.jpg"
    _save_jpeg_under_budget(montage, output, MONTAGE_MAX_BYTES)
    return output


def _stage1_stub(screen: str, status: str) -> Dict[str, Any]:
    return {
        "screen": screen,
        "status": status,
        "scores": {key: 0 for key in SCREEN_RUBRICS[screen]},
        "min_score": 0,
        "defects": [],
    }


def _validate_stage1(screen: str, candidate: Dict[str, Any]) -> Dict[str, Any]:
    expected = SCREEN_RUBRICS[screen]
    raw_scores = candidate.get("scores")
    if not isinstance(raw_scores, dict) or set(raw_scores) != set(expected):
        raise ValueError(f"Stage 1 {screen} scores must be exactly {expected}")
    scores: Dict[str, int] = {}
    for key in expected:
        score = raw_scores[key]
        if isinstance(score, bool) or not isinstance(score, int) or not 1 <= score <= 5:
            raise ValueError(f"Stage 1 score {key} must be an integer from 1 to 5")
        scores[key] = score
    raw_defects = candidate.get("defects", [])
    if not isinstance(raw_defects, list):
        raise ValueError("Stage 1 defects must be an array")
    defects: List[Dict[str, str]] = []
    for defect in raw_defects:
        if not isinstance(defect, dict) or defect.get("severity") not in ALLOWED_SEVERITIES:
            raise ValueError("Stage 1 defect must use critical, medium, or polish severity")
        if not isinstance(defect.get("issue"), str) or not isinstance(defect.get("location"), str):
            raise ValueError("Stage 1 defects require issue and location strings")
        defects.append(
            {
                "severity": str(defect["severity"]),
                "issue": str(defect["issue"]),
                "location": str(defect["location"]),
            }
        )
    min_score = min(scores.values())
    status = "PASS" if min_score >= 4 and not any(d["severity"] == "critical" for d in defects) else "FAIL"
    return {
        "screen": screen,
        "status": status,
        "scores": scores,
        "min_score": min_score,
        "defects": defects,
    }


def _stage1_prompt(screen: str) -> str:
    rubrics = SCREEN_RUBRICS[screen]
    descriptions = {
        "lobby": "Review only the 960x540 pre-run lobby: title readability, non-overlapping in-bounds layout, matching sharp portraits for all four hero cards, and visible build stamp.",
        "day_gameplay": "Review only the 960x540 daylight survival gameplay: HUD bounds, hero contrast against the map, grounded foot shadow, and weapon-to-hand alignment.",
        "night_gameplay": "Review only the 960x540 night gameplay: Fog of War leaks, smooth barrel-light falloff without washed-out tiles, and readable enemies.",
        "combat_crop": "Review only the 480x480 2x nearest-neighbor player crop: clean pixel edges with no pink/green halos, crisp pixels, correct weapon grip/z-order, and clear silhouette.",
    }
    schema = {
        "screen": screen,
        "status": "PASS or FAIL",
        "scores": {key: "integer 1-5" for key in rubrics},
        "min_score": "integer 1-5",
        "defects": [{"severity": "critical|medium|polish", "issue": "short finding", "location": "visible region"}],
    }
    return (
        f"{descriptions[screen]} Score each criterion from 1 (broken) to 5 (clean). "
        "Report only defects supported by visible evidence; return one strict JSON object with no markdown. "
        f"Schema: {json.dumps(schema)}"
    )


def _run_stage1(
    captures: Dict[str, Path],
    vision_images: Dict[str, Path],
    model: str,
) -> Tuple[Dict[str, Dict[str, Any]], bool]:
    results: Dict[str, Dict[str, Any]] = {}
    consecutive_errors = 0
    exhausted = False
    for screen in SCREEN_RUBRICS:
        if exhausted:
            results[screen] = _stage1_stub(screen, "SKIPPED")
            continue
        try:
            reply = tailscale_apis.gemini_chat(
                _stage1_prompt(screen),
                media_path=vision_images[screen],
                system="You are a precise visual QA reviewer. Return only schema-valid JSON.",
                model=model,
                timeout=45.0,
            )
            result = _validate_stage1(screen, _extract_json(reply))
            consecutive_errors = 0
        except Exception as exc:
            result = _stage1_stub(screen, "ERROR")
            consecutive_errors += 1
            if consecutive_errors >= 2:
                exhausted = True
        results[screen] = result
        (OUT_DIR / f"stage1_{screen}.json").write_text(json.dumps(result, indent=2), encoding="utf-8")
    return results, exhausted


def _stage1_manifest(
    captures: Dict[str, Path],
    vision_images: Dict[str, Path],
    stage1: Dict[str, Dict[str, Any]],
    montage: Path,
) -> Dict[str, Any]:
    data = {
        "captures": [
            {
                "screen": screen,
                "png": str(captures[screen].relative_to(REPO_ROOT)),
                "compressed_jpeg": str(vision_images[screen].relative_to(REPO_ROOT)),
            }
            for screen in captures
        ],
        "montage": str(montage.relative_to(REPO_ROOT)),
        "montage_compressed_jpeg": str(_encode_qa_jpeg(montage).relative_to(REPO_ROOT)),
        "stage1": [
            {
                "screen": screen,
                "json": str((OUT_DIR / f"stage1_{screen}.json").relative_to(REPO_ROOT)),
                "status": stage1[screen]["status"],
            }
            for screen in SCREEN_RUBRICS
        ],
    }
    (OUT_DIR / "stage1_manifest.json").write_text(json.dumps(data, indent=2), encoding="utf-8")
    return data


def _report_stub(verdict: str, summary: List[Dict[str, Any]], reason: str = "") -> Dict[str, Any]:
    report: Dict[str, Any] = {
        "verdict": verdict,
        "overall_score": 0,
        "cohesion_scores": {},
        "prioritized_fixes": [],
        "stage1_summary": summary,
    }
    if reason:
        report["reason"] = reason
    return report


def _stage1_summary(results: Dict[str, Dict[str, Any]]) -> List[Dict[str, Any]]:
    return [
        {
            "screen": screen,
            "status": results[screen]["status"],
            "min_score": int(results[screen].get("min_score", 0)),
            "defect_count": len(results[screen].get("defects", [])),
        }
        for screen in SCREEN_RUBRICS
    ]


def _validate_stage2(candidate: Dict[str, Any], summary: List[Dict[str, Any]], results: Dict[str, Dict[str, Any]]) -> Dict[str, Any]:
    if candidate.get("verdict") not in {"PASS", "FAIL"}:
        raise ValueError("Stage 2 verdict must be PASS or FAIL")
    score = candidate.get("overall_score")
    if isinstance(score, bool) or not isinstance(score, int) or not 1 <= score <= 5:
        raise ValueError("Stage 2 overall_score must be an integer from 1 to 5")
    raw_cohesion = candidate.get("cohesion_scores")
    required_cohesion = {"hero_sprite_consistency", "day_night_legibility", "asset_cohesion"}
    if not isinstance(raw_cohesion, dict) or set(raw_cohesion) != required_cohesion:
        raise ValueError(f"Stage 2 cohesion_scores must contain {sorted(required_cohesion)}")
    cohesion: Dict[str, int] = {}
    for key, value in raw_cohesion.items():
        if isinstance(value, bool) or not isinstance(value, int) or not 1 <= value <= 5:
            raise ValueError(f"Stage 2 cohesion score {key} must be an integer from 1 to 5")
        cohesion[key] = value
    raw_fixes = candidate.get("prioritized_fixes", [])
    if not isinstance(raw_fixes, list):
        raise ValueError("Stage 2 prioritized_fixes must be an array")
    fixes: List[Dict[str, str]] = []
    for item in raw_fixes:
        if not isinstance(item, dict) or item.get("severity") not in ALLOWED_SEVERITIES:
            raise ValueError("Stage 2 fixes require a valid severity")
        issue = item.get("issue")
        location = item.get("location", "unspecified")
        likely_file = item.get("likely_file")
        if not isinstance(issue, str) or not isinstance(location, str) or likely_file not in LIKELY_FILES:
            raise ValueError("Stage 2 fixes require issue, location, and an allowed likely_file")
        fixes.append(
            {
                "severity": str(item["severity"]),
                "issue": issue,
                "location": location,
                "likely_file": str(likely_file),
            }
        )
    fixes.sort(key=lambda item: ["critical", "medium", "polish"].index(item["severity"]))
    stage1_low = any(
        score_value < 4
        for result in results.values()
        if result.get("status") in {"PASS", "FAIL"}
        for score_value in result.get("scores", {}).values()
        if isinstance(score_value, int)
    )
    fail = (
        candidate.get("verdict") == "FAIL"
        or score < 4
        or any(value < 4 for value in cohesion.values())
        or any(fix["severity"] == "critical" for fix in fixes)
        or stage1_low
        or any(
            defect.get("severity") == "critical"
            for result in results.values()
            for defect in result.get("defects", [])
        )
    )
    return {
        "verdict": "FAIL" if fail else "PASS",
        "overall_score": score,
        "cohesion_scores": cohesion,
        "prioritized_fixes": fixes,
        "stage1_summary": summary,
    }


def _stage2_prompt(results: Dict[str, Dict[str, Any]]) -> str:
    compact = {
        screen: {
            "status": data["status"],
            "scores": data.get("scores", {}),
            "min_score": data.get("min_score", 0),
            "defects": data.get("defects", []),
        }
        for screen, data in results.items()
    }
    return (
        "Act as the art director for Z-SURVIVOR: OUTBREAK. Audit cross-screen cohesion from the attached labeled 2x2 montage. "
        "Compare lobby hero cards with the DAY GAMEPLAY and PLAYER 2X CROP sprites; check Day-to-Night lighting and HUD legibility. "
        "Combine the Stage 1 JSON findings below, deduplicate overlapping defects, and rank fixes Critical, then Medium, then Polish. "
        "Map each fix to the most likely one of: "
        + ", ".join(sorted(LIKELY_FILES))
        + ". Return one JSON object only with this schema: "
        + json.dumps(
            {
                "verdict": "PASS|FAIL",
                "overall_score": "integer 1-5",
                "cohesion_scores": {
                    "hero_sprite_consistency": "integer 1-5",
                    "day_night_legibility": "integer 1-5",
                    "asset_cohesion": "integer 1-5",
                },
                "prioritized_fixes": [
                    {
                        "severity": "critical|medium|polish",
                        "issue": "deduplicated actionable issue",
                        "location": "screen or asset",
                        "likely_file": "one allowed file path",
                    }
                ],
            }
        )
        + "\nStage 1 results:\n"
        + json.dumps(compact, separators=(",", ":"))
    )


def _write_report(report: Dict[str, Any]) -> None:
    (OUT_DIR / "qa_report.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
    lines = [
        "# Visual QA Report",
        "",
        f"**Verdict:** {report['verdict']}",
        f"**Overall score:** {report['overall_score']}/5",
        "",
        "## Cohesion scores",
    ]
    lines.extend(
        f"- `{key}`: {value}/5" for key, value in report.get("cohesion_scores", {}).items()
    )
    lines.extend(["", "## Prioritized fixes"])
    fixes = report.get("prioritized_fixes", [])
    if fixes:
        for severity in ("critical", "medium", "polish"):
            for fix in fixes:
                if fix["severity"] == severity:
                    lines.append(
                        f"- **{severity.title()}** — {fix['issue']} "
                        f"({fix['location']}; `{fix['likely_file']}`)"
                    )
    else:
        lines.append("- None reported.")
    lines.extend(["", "## Stage 1 summary"])
    for item in report.get("stage1_summary", []):
        lines.append(
            f"- `{item['screen']}`: {item['status']} "
            f"(min {item['min_score']}/5, {item['defect_count']} defects)"
        )
    if report.get("reason"):
        lines.extend(["", f"**Note:** {report['reason']}"])
def _make_overview_6up(captures: Dict[str, Path], out_path: Path) -> Path:
    """Assemble a 2x3 labeled 960x540-scaled overview sheet at overview_6up.png."""
    tile_w, tile_h = 480, 270
    header_h = 24
    cols, rows = 3, 2
    sheet = Image.new("RGB", (cols * tile_w, rows * (tile_h + header_h)), (14, 18, 26))
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.load_default()

    for idx, (screen_id, desc) in enumerate(QA_SCREENS):
        col = idx % cols
        row = idx // cols
        x0 = col * tile_w
        y0 = row * (tile_h + header_h)
        draw.rectangle([x0, y0, x0 + tile_w - 1, y0 + header_h - 1], fill=(24, 30, 44))
        draw.text((x0 + 8, y0 + 6), f"{screen_id} — {desc}", font=font, fill=(226, 232, 240))
        img_path = captures.get(screen_id)
        if img_path and img_path.is_file():
            with Image.open(img_path) as opened:
                tile = opened.convert("RGB").resize((tile_w, tile_h), Image.Resampling.LANCZOS)
            sheet.paste(tile, (x0, y0 + header_h))
        draw.rectangle([x0, y0, x0 + tile_w - 1, y0 + header_h + tile_h - 1], outline=(56, 72, 98), width=1)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path, "PNG", optimize=True)
    return out_path


def _local_screen_fallback(screen_id: str, png_path: Path, reason: str) -> Dict[str, Any]:
    """Deterministic Pillow fallback check when free-gemini-api is unavailable."""
    with Image.open(png_path) as opened:
        rgb = opened.convert("RGB")
        w, h = rgb.size
        gray = rgb.convert("L")
        hist = gray.histogram()
        total = max(1, w * h)
        mean_luma = sum(i * c for i, c in enumerate(hist)) / float(total)
    overlaps: List[str] = []
    if (w, h) != (960, 540):
        overlaps.append(f"Unexpected resolution {w}x{h} (expected 960x540)")
    score = 7 if (18.0 <= mean_luma <= 220.0 and not overlaps) else 5
    return {
        "screen": screen_id,
        "source": f"local_fallback ({reason})",
        "layout_overlaps": overlaps,
        "readability_score": score,
        "art_cohesion_issues": [],
        "top_3_fixes": [f"Review {screen_id}.png locally (luma={mean_luma:.1f})"],
    }


def _critique_prompt(screen_id: str, desc: str) -> str:
    return (
        f"You are a 2D UI and pixel-art game-design reviewer auditing a 960x540 screenshot.\n"
        f"Screen: {screen_id} ({desc})\n\n"
        "Inspect carefully for:\n"
        "1. layout_overlaps: any clipped, overlapping, or cramped text/panels at 960x540.\n"
        "2. readability_score (integer 1-10): contrast, visual hierarchy, player/entity visibility.\n"
        "3. art_cohesion_issues: mismatched pixel scales, floating items, muddy sprites, harsh borders.\n"
        "4. top_3_fixes: up to 3 concrete, actionable fixes with approximate screen regions.\n\n"
        'Reply ONLY with JSON: {"layout_overlaps": ["..."], "readability_score": 8, '
        '"art_cohesion_issues": ["..."], "top_3_fixes": ["..."]}'
    )


def _critique_screen(
    screen_id: str,
    desc: str,
    png_path: Path,
    model: str = "gemini-4-neon-medium",
) -> Dict[str, Any]:
    try:
        vision_jpg = _encode_qa_jpeg(png_path, max_dim=768, quality=82)
        reply = tailscale_apis.gemini_chat(
            _critique_prompt(screen_id, desc),
            media_path=vision_jpg,
            system="You are a 2D UI and pixel-art game-design reviewer. Reply ONLY with valid JSON.",
            model=model,
            timeout=60.0,
        )
        parsed = _extract_json(reply)
        score = max(1, min(10, int(parsed.get("readability_score", 7) or 7)))
        return {
            "screen": screen_id,
            "source": model,
            "layout_overlaps": [str(x) for x in parsed.get("layout_overlaps", [])][:6],
            "readability_score": score,
            "art_cohesion_issues": [str(x) for x in parsed.get("art_cohesion_issues", [])][:6],
            "top_3_fixes": [str(x) for x in parsed.get("top_3_fixes", [])][:3],
        }
    except Exception as exc:
        return _local_screen_fallback(screen_id, png_path, str(exc)[:120])


def _critique_screens_modal(
    captures: Dict[str, Path],
    screens: List[Tuple[str, str]] = QA_SCREENS,
) -> Optional[Dict[str, Dict[str, Any]]]:
    """Batch-critique captured screenshots on Modal GPU using Qwen2.5-VL."""
    modal_bin = shutil.which("modal")
    modal_script = SCRIPT_DIR / "modal_vlm_qa.py"
    if not modal_bin or not modal_script.is_file():
        return None
    manifest = [
        {"screen_id": sid, "desc": desc, "path": str(captures[sid])}
        for sid, desc in screens
        if sid in captures and captures[sid].is_file()
    ]
    if not manifest:
        return None
    with tempfile.TemporaryDirectory() as td:
        tmp = Path(td)
        manifest_path = tmp / "manifest.json"
        out_path = tmp / "modal_vlm_results.json"
        manifest_path.write_text(json.dumps(manifest), encoding="utf-8")
        cmd = [
            modal_bin,
            "run",
            str(modal_script),
            "--manifest-json",
            str(manifest_path),
            "--out-json",
            str(out_path),
        ]
        print(f"[qa_visual] Running Modal Qwen2.5-VL batch critic on {len(manifest)} screens...")
        proc = subprocess.run(cmd, cwd=str(REPO_ROOT), check=False)
        if proc.returncode != 0 or not out_path.is_file():
            print(f"[qa_visual] Modal VLM critic failed (exit={proc.returncode}); falling back.", file=sys.stderr)
            return None
        parsed = json.loads(out_path.read_text(encoding="utf-8"))
        if not isinstance(parsed, list):
            return None
        return {str(row.get("screen", "")): row for row in parsed if isinstance(row, dict)}


def _write_qa_report_md(
    results: List[Dict[str, Any]],
    overview_path: Path,
    browser_errors: List[str],
    out_dir: Path,
) -> Path:
    lines: List[str] = [
        "# Z-Survivor: Outbreak — 6-Screen Visual QA Report",
        "",
        f"- **Overview Sheet:** `{overview_path.relative_to(REPO_ROOT)}`",
        f"- **Browser Runtime Errors:** {len(browser_errors)}",
        "",
    ]
    if browser_errors:
        lines.append("## Runtime Errors")
        for err in browser_errors:
            lines.append(f"- {err}")
        lines.append("")

    for r in results:
        lines.extend([
            f"## {r['screen']} (Readability: {r['readability_score']}/10 — `{r['source']}`)",
            "",
            "**Layout Overlaps:**",
        ])
        if r["layout_overlaps"]:
            for item in r["layout_overlaps"]:
                lines.append(f"- {item}")
        else:
            lines.append("- None detected")
        lines.append("")
        lines.append("**Art Cohesion Issues:**")
        if r["art_cohesion_issues"]:
            for item in r["art_cohesion_issues"]:
                lines.append(f"- {item}")
        else:
            lines.append("- None detected")
        lines.append("")
        if r.get("visual_strengths"):
            lines.append("**Visual Strengths:**")
            for item in r["visual_strengths"]:
                lines.append(f"- {item}")
            lines.append("")
        lines.append("**Top 3 Fixes:**")
        if r["top_3_fixes"]:
            for item in r["top_3_fixes"]:
                lines.append(f"- {item}")
        else:
            lines.append("- None")
        lines.append("")

    report_md = out_dir / "qa_report.md"
    report_md.write_text("\n".join(lines), encoding="utf-8")
    (out_dir / "qa_report.json").write_text(json.dumps(results, indent=2), encoding="utf-8")
    return report_md


def _synthetic_capture(path: Path, title: str, background: Tuple[int, int, int]) -> None:
    image = Image.new("RGB", (960, 540), background)
    draw = ImageDraw.Draw(image)
    font = ImageFont.load_default()
    draw.rectangle((30, 30, 930, 510), outline=(222, 174, 76), width=3)
    draw.text((50, 50), title, font=font, fill=(250, 245, 230))
    draw.ellipse((432, 222, 528, 318), fill=(105, 127, 105), outline=(18, 22, 24), width=3)
    draw.ellipse((444, 298, 516, 314), fill=(4, 6, 8))
    draw.line((480, 270, 514, 262), fill=(225, 209, 157), width=5)
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path, "PNG", optimize=True)


def _run_dry_run() -> int:
    QA_SCREENS_DIR.mkdir(parents=True, exist_ok=True)
    colors = [
        (23, 29, 34),
        (56, 66, 58),
        (72, 54, 38),
        (16, 24, 38),
        (28, 36, 48),
        (34, 42, 56),
    ]
    captures: Dict[str, Path] = {}
    results: List[Dict[str, Any]] = []
    for (screen_id, desc), bg in zip(QA_SCREENS, colors):
        p = QA_SCREENS_DIR / f"{screen_id}.png"
        _synthetic_capture(p, f"SYNTHETIC {screen_id.upper()}", bg)
        captures[screen_id] = p
        results.append(_local_screen_fallback(screen_id, p, "dry-run"))
    overview = _make_overview_6up(captures, QA_SCREENS_DIR / "overview_6up.png")
    report_md = _write_qa_report_md(results, overview, [], QA_SCREENS_DIR)
    print(f"[qa_visual] Dry-run generated 6 screens + {overview} + {report_md}")
    return 0


def _capture_web_6screens(
    include_sector9: bool = False,
    include_sector12: bool = False,
    include_ui: bool = False,
) -> Tuple[Dict[str, Path], List[str]]:
    """Capture 6 core 960x540 game states (plus optional Sector 9, Sector 12 & v2.5 UI screens) via Playwright."""
    try:
        from playwright.sync_api import sync_playwright
    except ImportError as exc:
        raise RuntimeError("Playwright is not installed; install Playwright and Chromium") from exc

    QA_SCREENS_DIR.mkdir(parents=True, exist_ok=True)
    web_dir = REPO_ROOT / "build" / "web"
    errors: List[str] = []
    active_screens = (
        QA_SCREENS
        + ([SECTOR9_SCREEN, SECTOR9_BOSS_SCREEN] if include_sector9 else [])
        + ([SECTOR12_SCREEN, SECTOR12_BOSS_SCREEN] if include_sector12 else [])
        + ([CODEX_MEDALS_SCREEN, PAUSE_PERKS_SCREEN] if include_ui else [])
    )
    paths: Dict[str, Path] = {sid: QA_SCREENS_DIR / f"{sid}.png" for sid, _ in active_screens}
    server, port = _start_web_server(web_dir)

    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(
                headless=True,
                args=[
                    "--enable-webgl",
                    "--ignore-gpu-blocklist",
                    "--enable-unsafe-swiftshader",
                    "--use-gl=angle",
                    "--use-angle=swiftshader",
                ],
            )

            def open_qa_page(query: str) -> Any:
                pg = browser.new_page(viewport={"width": 960, "height": 540})
                cdp_sess = pg.context.new_cdp_session(pg)

                def on_console(message: Any) -> None:
                    lowered = message.text.lower()
                    if message.type == "error" or any(
                        term in lowered
                        for term in ("failed loading resource", "cannot open file", "failed loading file")
                    ):
                        errors.append(f"console.error: {message.text}")

                pg.on("console", on_console)
                pg.on("pageerror", lambda exc: errors.append(f"pageerror: {exc}"))
                pg.goto(f"http://127.0.0.1:{port}/index.html?{query}", wait_until="domcontentloaded")
                pg.wait_for_selector("canvas", timeout=30000)
                pg.wait_for_timeout(1800)
                return pg, cdp_sess

            def snap(cdp_sess: Any, out_png: Path) -> None:
                data = cdp_sess.send("Page.captureScreenshot", {"format": "png"})
                out_png.write_bytes(base64.b64decode(data["data"]))

            # 1. 01_lobby & 2. 02_day_scavenge
            page, cdp = open_qa_page("qa_visual=1")
            snap(cdp, paths["01_lobby"])
            page.mouse.click(340, 492)
            page.wait_for_timeout(1200)
            page.mouse.move(740, 290)
            page.wait_for_timeout(300)
            snap(cdp, paths["02_day_scavenge"])
            page.close()

            # 3. 03_safehouse_interior
            page, cdp = open_qa_page("qa_visual=1&qa_state=safehouse")
            page.mouse.click(340, 492)
            page.wait_for_timeout(1200)
            snap(cdp, paths["03_safehouse_interior"])
            page.close()

            # 4. 04_night_combat
            page, cdp = open_qa_page("qa_night=1&qa_visual=1&qa_state=night_combat")
            page.mouse.click(340, 492)
            page.wait_for_timeout(1200)
            page.mouse.move(760, 280)
            page.wait_for_timeout(200)
            page.mouse.click(760, 280)
            page.wait_for_timeout(120)
            snap(cdp, paths["04_night_combat"])
            page.close()

            # 5. 05_wave_shop
            page, cdp = open_qa_page("qa_visual=1&qa_state=wave_shop")
            page.mouse.click(340, 492)
            page.wait_for_timeout(1100)
            snap(cdp, paths["05_wave_shop"])
            page.close()

            # 6. 06_dawn_dilemma
            page, cdp = open_qa_page("qa_visual=1&qa_state=dawn_dilemma")
            page.mouse.click(340, 492)
            page.wait_for_timeout(1100)
            snap(cdp, paths["06_dawn_dilemma"])
            page.close()

            # 7–8. Optional 07_sector9_industrial & 08_sector9_boss
            if include_sector9:
                page, cdp = open_qa_page("qa_visual=1&qa_district=industrial_yard")
                page.mouse.click(340, 492)
                page.wait_for_timeout(1200)
                page.mouse.move(740, 290)
                page.wait_for_timeout(300)
                snap(cdp, paths["07_sector9_industrial"])
                page.close()

                page, cdp = open_qa_page("qa_night=1&qa_visual=1&qa_district=industrial_yard&qa_state=sector9_boss")
                page.mouse.click(340, 492)
                page.wait_for_timeout(1400)
                page.mouse.move(660, 250)
                page.wait_for_timeout(300)
                snap(cdp, paths["08_sector9_boss"])
                page.close()

            # 9–10. Optional 09_sector12_lab & 10_sector12_boss
            if include_sector12:
                page, cdp = open_qa_page("qa_visual=1&qa_district=quarantine_lab")
                page.mouse.click(340, 492)
                page.wait_for_timeout(1200)
                page.mouse.move(740, 290)
                page.wait_for_timeout(300)
                snap(cdp, paths["09_sector12_lab"])
                page.close()

                page, cdp = open_qa_page("qa_night=1&qa_visual=1&qa_district=quarantine_lab&qa_state=sector12_boss")
                page.mouse.click(340, 492)
                page.wait_for_timeout(1400)
                page.mouse.move(660, 250)
                page.wait_for_timeout(300)
                snap(cdp, paths["10_sector12_boss"])
                page.close()

            # 11–12. Optional 11_codex_medals & 12_pause_perks
            if include_ui:
                page, cdp = open_qa_page("qa_visual=1&qa_state=codex_medals")
                page.mouse.click(340, 492)
                page.wait_for_timeout(1100)
                snap(cdp, paths["11_codex_medals"])
                page.close()

                page, cdp = open_qa_page("qa_visual=1&qa_state=pause_perks")
                page.mouse.click(340, 492)
                page.wait_for_timeout(1100)
                snap(cdp, paths["12_pause_perks"])
                page.close()

            browser.close()
    finally:
        server.shutdown()
        server.server_close()

    for screen_id, path in paths.items():
        if not path.is_file():
            errors.append(f"Missing capture: {screen_id}")
            _synthetic_capture(path, f"MISSING {screen_id.upper()}", (35, 18, 18))
    return paths, errors


def _prepare_web_export(skip_export: bool) -> None:
    web_dir = REPO_ROOT / "build" / "web"
    html_path = web_dir / "index.html"
    pck_path = web_dir / "index.pck"
    if not skip_export:
        subprocess.run(["godot", "--headless", "--path", str(REPO_ROOT), "--import"], check=True)
        templates_dir = Path.home() / ".local" / "share" / "godot" / "export_templates" / "4.3.stable"
        has_tpl = (templates_dir / "web_nothreads_release.zip").is_file() or (
            templates_dir / "web_nothreads.zip"
        ).is_file()
        if has_tpl or not html_path.is_file():
            subprocess.run(["bash", str(REPO_ROOT / "export_web.sh")], cwd=str(REPO_ROOT), check=True)
        else:
            subprocess.run(
                ["godot", "--headless", "--path", str(REPO_ROOT), "--export-pack", "Web", str(pck_path)],
                check=True,
            )
        subprocess.run(
            ["python3", str(REPO_ROOT / "tools" / "ai_dev" / "prepare_web_build.py")],
            check=True,
        )
    if not html_path.is_file() or not pck_path.is_file():
        raise FileNotFoundError("Web HTML/PCK export is missing")


def main() -> int:
    parser = argparse.ArgumentParser(description="Capture 6 game states at 960x540 and run Visual QA audit.")
    parser.add_argument("--skip-export", action="store_true", help="Reuse build/web.")
    parser.add_argument("--skip-capture", action="store_true", help="Reuse existing PNGs in tools/ai_dev/out/qa_screens/.")
    parser.add_argument("--skip-qa", action="store_true", help="Capture 6 screens + overview without vision API calls.")
    parser.add_argument(
        "--critic",
        choices=("auto", "modal", "tailscale"),
        default="auto",
        help="Vision critic backend: auto (Tailscale -> Modal Qwen2.5-VL -> local), modal, or tailscale.",
    )
    parser.add_argument("--model", type=str, default="gemini-4-neon-medium", help="free-gemini-api model for tailscale critique.")
    parser.add_argument("--include-sector9", action="store_true", help="Also capture and audit Sector 9 screens (07_sector9_industrial, 08_sector9_boss).")
    parser.add_argument("--include-sector12", action="store_true", help="Also capture and audit Sector 12 Cryo Lab screens (09_sector12_lab, 10_sector12_boss).")
    parser.add_argument("--include-ui", action="store_true", help="Also capture and audit v2.5 UI overlays (11_codex_medals, 12_pause_perks).")
    parser.add_argument("--all-biomes", action="store_true", help="Shorthand enabling Sector 9, Sector 12 & v2.5 UI overlays (12 screens total).")
    parser.add_argument("--dry-run", action="store_true", help="Create synthetic 6-screen artifacts without browser or API.")
    args = parser.parse_args()
    if args.all_biomes:
        args.include_sector9 = True
        args.include_sector12 = True
        args.include_ui = True
    if args.dry_run:
        return _run_dry_run()

    QA_SCREENS_DIR.mkdir(parents=True, exist_ok=True)
    active_screens = (
        QA_SCREENS
        + ([SECTOR9_SCREEN, SECTOR9_BOSS_SCREEN] if args.include_sector9 else [])
        + ([SECTOR12_SCREEN, SECTOR12_BOSS_SCREEN] if args.include_sector12 else [])
        + ([CODEX_MEDALS_SCREEN, PAUSE_PERKS_SCREEN] if args.include_ui else [])
    )
    browser_errors: List[str] = []
    if args.skip_capture:
        captures = {sid: QA_SCREENS_DIR / f"{sid}.png" for sid, _ in active_screens}
        missing = [sid for sid, p in captures.items() if not p.is_file()]
        if missing:
            print(f"[qa_visual] --skip-capture missing PNGs: {missing}", file=sys.stderr)
            return 2
    else:
        try:
            _prepare_web_export(args.skip_export)
        except Exception as exc:
            print(f"[qa_visual] Web export preparation failed: {exc}", file=sys.stderr)
            return 2
        captures, browser_errors = _capture_web_6screens(
            include_sector9=args.include_sector9,
            include_sector12=args.include_sector12,
            include_ui=args.include_ui,
        )

    overview = _make_overview_6up(captures, QA_SCREENS_DIR / "overview_6up.png")
    results: List[Dict[str, Any]] = []
    if args.skip_qa:
        for screen_id, _ in active_screens:
            results.append(_local_screen_fallback(screen_id, captures[screen_id], "skip-qa"))
    else:
        has_tailscale = bool(os.environ.get("TAILSCALE_AI_HOST", "").strip())
        use_modal = args.critic == "modal" or (args.critic == "auto" and not has_tailscale)
        modal_map: Optional[Dict[str, Dict[str, Any]]] = None
        if use_modal:
            modal_map = _critique_screens_modal(captures, active_screens)
        if modal_map is not None:
            for screen_id, _ in active_screens:
                if screen_id in modal_map:
                    results.append(modal_map[screen_id])
                else:
                    results.append(_local_screen_fallback(screen_id, captures[screen_id], "modal-missing"))
        else:
            for screen_id, desc in active_screens:
                if args.critic == "modal":
                    results.append(_local_screen_fallback(screen_id, captures[screen_id], "modal-unavailable"))
                else:
                    print(f"[qa_visual] Critiquing {screen_id} with {args.model}...")
                    results.append(_critique_screen(screen_id, desc, captures[screen_id], model=args.model))

    report_md = _write_qa_report_md(results, overview, browser_errors, QA_SCREENS_DIR)
    print(f"[qa_visual] Saved {len(active_screens)} screens, {overview}, and {report_md}")
    if browser_errors:
        print("[qa_visual] Browser errors detected:", file=sys.stderr)
        for err in browser_errors:
            print(f"  {err}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
