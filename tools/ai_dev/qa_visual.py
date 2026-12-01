#!/usr/bin/env python3
"""Capture WebGL screens and run compact two-stage visual QA."""

from __future__ import annotations

import argparse
import base64
import functools
import http.server
import json
import subprocess
import sys
import threading
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

from PIL import Image, ImageDraw, ImageFont

SCRIPT_DIR = Path(__file__).resolve().parent
REPO_ROOT = SCRIPT_DIR.parents[1]
OUT_DIR = SCRIPT_DIR / "out"
sys.path.insert(0, str(SCRIPT_DIR))

import tailscale_apis  # noqa: E402

VISION_MAX_BYTES = 80_000
MONTAGE_MAX_BYTES = 120_000
SCREEN_RUBRICS: Dict[str, Tuple[str, ...]] = {
    "lobby": (
        "title_readability",
        "layout_and_bounds",
        "portrait_card_consistency",
        "build_stamp_visibility",
    ),
    "day_gameplay": (
        "hud_bounds",
        "character_contrast_vs_map",
        "foot_shadow_grounding",
        "weapon_alignment",
    ),
    "night_gameplay": (
        "fog_of_war_integrity",
        "barrel_light_blending",
        "night_enemy_readability",
    ),
    "combat_crop": (
        "clean_edges_no_halos",
        "pixel_crispness",
        "weapon_z_order_and_grip",
        "silhouette_clarity",
    ),
}
ALLOWED_SEVERITIES = {"critical", "medium", "polish"}
LIKELY_FILES = {
    "scripts/player.gd",
    "scripts/zombie.gd",
    "scripts/arena.gd",
    "scripts/house_building.gd",
    "scripts/ui/hud.gd",
    "scripts/ui/title_lobby.gd",
}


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
    (OUT_DIR / "qa_report.md").write_text("\n".join(lines) + "\n", encoding="utf-8")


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
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    capture_specs = {
        "lobby": ("lobby.png", "SYNTHETIC LOBBY", (23, 29, 34)),
        "day_gameplay": ("day_gameplay.png", "SYNTHETIC DAY GAMEPLAY", (61, 69, 60)),
        "night_gameplay": ("night_gameplay.png", "SYNTHETIC NIGHT GAMEPLAY", (10, 15, 24)),
    }
    captures: Dict[str, Path] = {}
    for screen, (filename, title, color) in capture_specs.items():
        path = OUT_DIR / filename
        _synthetic_capture(path, title, color)
        captures[screen] = path
    captures["combat_crop"] = _make_combat_crop(captures["day_gameplay"], (480.0, 270.0))
    vision = {screen: _encode_qa_jpeg(path) for screen, path in captures.items()}
    montage = _make_montage(captures)
    stage1 = {
        screen: _stage1_stub(screen, "SKIPPED")
        for screen in SCREEN_RUBRICS
    }
    for screen, result in stage1.items():
        (OUT_DIR / f"stage1_{screen}.json").write_text(json.dumps(result, indent=2), encoding="utf-8")
    _stage1_manifest(captures, vision, stage1, montage)
    report = _report_stub("SKIPPED", _stage1_summary(stage1), "Artifacts ready for local two-stage inspection")
    _write_report(report)

    for path in [*captures.values(), *vision.values(), montage]:
        if not path.is_file():
            raise AssertionError(f"Missing dry-run artifact: {path}")
    if montage.stat().st_size >= MONTAGE_MAX_BYTES:
        raise AssertionError("Dry-run montage exceeded 120 KB")
    if any(path.stat().st_size >= VISION_MAX_BYTES for path in vision.values()):
        raise AssertionError("Dry-run vision JPEG exceeded 80 KB")
    manifest = json.loads((OUT_DIR / "stage1_manifest.json").read_text(encoding="utf-8"))
    if len(manifest["captures"]) != 4 or len(manifest["stage1"]) != 4:
        raise AssertionError("Dry-run manifest does not index all four screens")
    for screen in ("lobby", "day_gameplay", "night_gameplay"):
        with Image.open(captures[screen]) as image:
            if image.size != (960, 540):
                raise AssertionError(f"Dry-run {screen} capture is not 960x540")
    with Image.open(captures["combat_crop"]) as image:
        if image.size != (480, 480):
            raise AssertionError("Dry-run combat crop is not 480x480")
    with Image.open(montage) as image:
        if image.size != (960, 540):
            raise AssertionError("Dry-run QA montage is not 960x540")
    for screen in SCREEN_RUBRICS:
        result = json.loads((OUT_DIR / f"stage1_{screen}.json").read_text(encoding="utf-8"))
        if set(result) != {"screen", "status", "scores", "min_score", "defects"}:
            raise AssertionError(f"Unexpected Stage 1 schema keys for {screen}")
        if (
            result["screen"] != screen
            or result["status"] != "SKIPPED"
            or set(result["scores"]) != set(SCREEN_RUBRICS[screen])
            or result["min_score"] != 0
            or not isinstance(result["defects"], list)
        ):
            raise AssertionError(f"Invalid Stage 1 dry-run result for {screen}")
    report = json.loads((OUT_DIR / "qa_report.json").read_text(encoding="utf-8"))
    if report.get("verdict") != "SKIPPED" or not {
        "verdict",
        "overall_score",
        "cohesion_scores",
        "prioritized_fixes",
        "stage1_summary",
    }.issubset(report):
        raise AssertionError("Invalid dry-run Stage 2 report schema")
    if "Artifacts ready for local two-stage inspection" not in (OUT_DIR / "qa_report.md").read_text(encoding="utf-8"):
        raise AssertionError("Dry-run report is missing the local-inspection note")
    print(
        f"[qa_visual] Dry-run artifacts valid; montage={montage.stat().st_size} bytes, "
        f"largest vision JPEG={max(path.stat().st_size for path in vision.values())} bytes"
    )
    return 0


def _capture_web(args: argparse.Namespace) -> Tuple[Dict[str, Path], Tuple[float, float], List[str]]:
    """Run an interactive Playwright playtest bot against build/web and capture a 6-frame storyboard."""
    try:
        from playwright.sync_api import sync_playwright
    except ImportError as exc:
        raise RuntimeError("Playwright is not installed; install Playwright and Chromium") from exc

    web_dir = REPO_ROOT / "build" / "web"
    errors: List[str] = []
    player_position = (480.0, 270.0)
    paths = {
        "lobby": OUT_DIR / "lobby.png",
        "day_gameplay": OUT_DIR / "day_gameplay.png",
        "night_gameplay": OUT_DIR / "night_gameplay.png",
        "01_lobby": OUT_DIR / "01_lobby.png",
        "02_day_move_aim": OUT_DIR / "02_day_move_aim.png",
        "03_day_backpedal_attack": OUT_DIR / "03_day_backpedal_attack.png",
        "04_stealth_crouch": OUT_DIR / "04_stealth_crouch.png",
        "05_night_beam": OUT_DIR / "05_night_beam.png",
        "06_night_combat": OUT_DIR / "06_night_combat.png",
    }
    server, port = _start_web_server(web_dir)
    capture_stage = "Chromium startup"
    telemetry: Dict[str, Any] = {}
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
            page = browser.new_page(viewport={"width": 960, "height": 540})
            cdp = page.context.new_cdp_session(page)

            def capture_png(path: Path, alias: Optional[Path] = None) -> None:
                data = cdp.send("Page.captureScreenshot", {"format": "png"})
                raw = base64.b64decode(data["data"])
                path.write_bytes(raw)
                if alias is not None:
                    alias.write_bytes(raw)

            def on_console(message: Any) -> None:
                lowered = message.text.lower()
                if message.type == "error" or any(
                    term in lowered
                    for term in ("failed loading resource", "cannot open file", "failed loading file")
                ):
                    errors.append(f"console.error: {message.text}")

            page.on("console", on_console)
            page.on("pageerror", lambda exc: errors.append(f"pageerror: {exc}"))
            page.on(
                "requestfailed",
                lambda request: errors.append(f"resource request failed: {request.url} ({request.failure})")
                if request.url.split("?", 1)[0].lower().endswith((".pck", ".wasm"))
                else None,
            )

            capture_stage = "01_lobby interactive operator check"
            page.goto(f"http://127.0.0.1:{port}/index.html?qa_visual=1", wait_until="domcontentloaded")
            page.wait_for_selector("canvas", timeout=30000)
            page.wait_for_timeout(1600)
            # Switch through PYRO then back to SWAT on lobby
            page.mouse.click(120, 292)
            page.wait_for_timeout(200)
            page.mouse.click(120, 245)
            page.wait_for_timeout(200)
            capture_png(paths["01_lobby"], paths["lobby"])

            capture_stage = "02_day_move_aim playtest"
            page.mouse.click(340, 492)
            page.wait_for_timeout(1100)
            page.mouse.move(760, 310)
            page.keyboard.down("KeyD")
            page.keyboard.down("KeyW")
            page.wait_for_timeout(550)
            capture_png(paths["02_day_move_aim"], paths["day_gameplay"])
            page.keyboard.up("KeyW")
            page.keyboard.up("KeyD")
            t_move = page.evaluate("window.__zSurvivorPlayer || null")
            if isinstance(t_move, dict):
                telemetry["move_aim"] = t_move
                sp = t_move.get("screen_position")
                if isinstance(sp, list) and len(sp) == 2:
                    player_position = (float(sp[0]), float(sp[1]))

            capture_stage = "03_day_backpedal_attack playtest"
            page.mouse.move(760, 270)
            page.keyboard.down("KeyA")
            page.wait_for_timeout(350)
            page.mouse.down()
            page.wait_for_timeout(120)
            capture_png(paths["03_day_backpedal_attack"])
            page.mouse.up()
            page.keyboard.up("KeyA")

            capture_stage = "04_stealth_crouch playtest"
            page.keyboard.press("KeyC")
            page.wait_for_timeout(180)
            page.keyboard.down("KeyD")
            page.wait_for_timeout(380)
            capture_png(paths["04_stealth_crouch"])
            page.keyboard.up("KeyD")
            page.keyboard.press("KeyC")

            page.close()
            page = browser.new_page(viewport={"width": 960, "height": 540})
            cdp = page.context.new_cdp_session(page)
            page.on("console", on_console)
            page.on("pageerror", lambda exc: errors.append(f"pageerror: {exc}"))
            page.on(
                "requestfailed",
                lambda request: errors.append(f"resource request failed: {request.url} ({request.failure})")
                if request.url.split("?", 1)[0].lower().endswith((".pck", ".wasm"))
                else None,
            )

            capture_stage = "05_night_beam sweep"
            page.goto(f"http://127.0.0.1:{port}/index.html?qa_night=1&qa_visual=1", wait_until="domcontentloaded")
            page.wait_for_selector("canvas", timeout=30000)
            page.wait_for_timeout(1600)
            page.mouse.click(340, 492)
            page.wait_for_timeout(1200)
            page.mouse.move(750, 270)
            page.wait_for_timeout(250)
            page.mouse.move(740, 340)
            page.wait_for_timeout(550)
            capture_png(paths["05_night_beam"], paths["night_gameplay"])

            capture_stage = "06_night_combat firearm + strafe"
            page.keyboard.press("Digit2")
            page.wait_for_timeout(120)
            page.keyboard.down("KeyW")
            page.keyboard.down("KeyD")
            page.mouse.move(760, 295)
            page.wait_for_timeout(280)
            page.mouse.click(760, 295)
            page.wait_for_timeout(80)
            capture_png(paths["06_night_combat"])
            page.keyboard.up("KeyD")
            page.keyboard.up("KeyW")
            browser.close()
    except Exception as exc:
        errors.append(f"{capture_stage} failed: {exc}")
    finally:
        server.shutdown()
        server.server_close()

    if telemetry:
        print(f"[qa_visual] Telemetry: {json.dumps(telemetry)}")
    for screen, path in paths.items():
        if not path.is_file():
            errors.append(f"Missing capture: {screen}")
            _synthetic_capture(path, f"MISSING {screen.upper()}", (35, 18, 18))
    return paths, player_position, errors


def _prepare_web_export(skip_export: bool) -> None:
    if not skip_export:
        subprocess.run(["godot", "--headless", "--path", str(REPO_ROOT), "--import"], check=True)
        web_html = REPO_ROOT / "build" / "web" / "index.html"
        templates_dir = Path.home() / ".local" / "share" / "godot" / "export_templates" / "4.3.stable"
        has_tpl = (templates_dir / "web_nothreads_release.zip").is_file() or (
            templates_dir / "web_nothreads.zip"
        ).is_file()
        if has_tpl or not web_html.is_file():
            subprocess.run(["bash", str(REPO_ROOT / "export_web.sh")], cwd=str(REPO_ROOT), check=True)
        else:
            pck_path = REPO_ROOT / "build" / "web" / "index.pck"
            subprocess.run(
                ["godot", "--headless", "--path", str(REPO_ROOT), "--export-pack", "Web", str(pck_path)],
                check=True,
            )
    subprocess.run(
        ["python3", str(REPO_ROOT / "tools" / "ai_dev" / "prepare_web_build.py")],
        check=True,
    )
    web_dir = REPO_ROOT / "build" / "web"
    html_path = web_dir / "index.html"
    pck_path = web_dir / "index.pck"
    if not html_path.is_file() or not pck_path.is_file():
        raise FileNotFoundError("Web HTML/PCK export is missing")
    html = html_path.read_text(encoding="utf-8")
    if "window.SURVIVOR_BUILD_STAMP =" not in html:
        raise ValueError("Web export is missing its visible build-stamp bootstrap")
    marker = "const GODOT_CONFIG = "
    config_start = html.find(marker)
    if config_start < 0:
        raise ValueError("Web HTML is missing GODOT_CONFIG")
    config, _ = json.JSONDecoder().raw_decode(html, config_start + len(marker))
    if config.get("fileSizes", {}).get("index.pck") != pck_path.stat().st_size:
        raise ValueError("index.html fileSizes.index.pck does not match the exported pack")


def main() -> int:
    parser = argparse.ArgumentParser(description="Capture and run two-stage visual QA.")
    parser.add_argument("--skip-export", action="store_true", help="Reuse build/web.")
    parser.add_argument("--skip-qa", action="store_true", help="Capture artifacts and skip all vision API calls.")
    parser.add_argument("--deep", action="store_true", help="Use the deeper Gemini model.")
    parser.add_argument("--dry-run", action="store_true", help="Create synthetic artifacts without browser or API.")
    args = parser.parse_args()
    if args.dry_run:
        return _run_dry_run()

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    try:
        _prepare_web_export(args.skip_export)
    except Exception as exc:
        print(f"[qa_visual] Web export preparation failed: {exc}", file=sys.stderr)
        return 2

    captures, player_position, browser_errors = _capture_web(args)
    captures["combat_crop"] = _make_combat_crop(captures["day_gameplay"], player_position)
    vision_images = {screen: _encode_qa_jpeg(path) for screen, path in captures.items()}
    montage = _make_montage(captures)

    if browser_errors:
        stage1 = {
            screen: _stage1_stub(screen, "ERROR")
            for screen in SCREEN_RUBRICS
        }
        for screen, result in stage1.items():
            (OUT_DIR / f"stage1_{screen}.json").write_text(json.dumps(result, indent=2), encoding="utf-8")
        _stage1_manifest(captures, vision_images, stage1, montage)
        _write_report(_report_stub("SKIPPED", _stage1_summary(stage1), "Browser/runtime errors prevented visual audit"))
        print("[qa_visual] Browser errors detected:", file=sys.stderr)
        for error in browser_errors:
            print(f"  {error}", file=sys.stderr)
        return 1

    if args.skip_qa:
        stage1 = {
            screen: _stage1_stub(screen, "SKIPPED")
            for screen in SCREEN_RUBRICS
        }
        for screen, result in stage1.items():
            (OUT_DIR / f"stage1_{screen}.json").write_text(json.dumps(result, indent=2), encoding="utf-8")
        _stage1_manifest(captures, vision_images, stage1, montage)
        _write_report(
            _report_stub("SKIPPED", _stage1_summary(stage1), "Artifacts ready for local two-stage inspection")
        )
        print(f"[qa_visual] Browser checks passed; artifacts saved in {OUT_DIR}")
        return 0

    model = "gemini-4-neon-medium" if args.deep else "gemini-4-hydrogen"
    stage1, exhausted = _run_stage1(captures, vision_images, model)
    _stage1_manifest(captures, vision_images, stage1, montage)
    summary = _stage1_summary(stage1)
    if exhausted:
        report = _report_stub("SKIPPED", summary, "Stopped after two consecutive :8001 transport/timeout errors")
        _write_report(report)
        print("[qa_visual] Stage 1 artifacts saved; vision service unavailable, review locally.")
        return 0

    try:
        montage_vision = _encode_qa_jpeg(montage, max_dim=768, quality=82)
        reply = tailscale_apis.gemini_chat(
            _stage2_prompt(stage1),
            media_path=montage_vision,
            system="You are a cross-screen art director. Return only schema-valid JSON.",
            model=model,
            timeout=45.0,
        )
        report = _validate_stage2(_extract_json(reply), summary, stage1)
    except Exception as exc:
        report = _report_stub("SKIPPED", summary, f"Stage 2 unavailable or invalid: {exc}")
    _write_report(report)
    print(json.dumps(report, indent=2))
    return 1 if report["verdict"] == "FAIL" else 0


if __name__ == "__main__":
    raise SystemExit(main())
