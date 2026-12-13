#!/usr/bin/env python3
"""Capture 6 looping feature GIFs + a ~41s 960x540 H.264 multi-biome gameplay trailer via Playwright video + ffmpeg.

Outputs under build/storefront/:
  - gif_01_car_alarm.gif          (Car alarm strobe + shotgun horde clear)
  - gif_02_window_stomp.gif       (Window climb tumble + stomp finisher)
  - gif_03_blackout_generator.gif (Grid blackout + Safehouse generator floodlights)
  - gif_04_extraction_chopper.gif (Night 10 LZ hold + animated Vanguard Extraction Chopper)
  - gif_05_sector9_juggernaut.gif (Sector 9 Industrial Yard + Siege Juggernaut encounter)
  - gif_06_sector12_cryolab.gif   (Sector 12 Flooded Cryo Lab + Cryo-Stalker Frostnova encounter)
  - trailer_30s.mp4               (Multi-biome stitched H.264 trailer with captions + bgm_boss.ogg)

Usage:
  python3 tools/ai_dev/capture_marketing.py
"""
from __future__ import annotations

import functools
import http.server
import io
import shutil
import subprocess
import tempfile
import threading
import time
from pathlib import Path
from typing import Any, Callable, List, Tuple

from PIL import Image, ImageDraw, ImageFont

REPO_ROOT = Path(__file__).resolve().parents[2]
WEB_DIR = REPO_ROOT / "build" / "web"
STOREFRONT_DIR = REPO_ROOT / "build" / "storefront"
FONT_BOLD = REPO_ROOT / "assets" / "fonts" / "BeVietnamPro-Bold.ttf"
FONT_REG = REPO_ROOT / "assets" / "fonts" / "BeVietnamPro-Regular.ttf"
BOSS_BGM = REPO_ROOT / "assets" / "audio" / "bgm_boss.ogg"
COVER_16X9 = STOREFRONT_DIR / "cover_16x9_1280x720.png"


class _QuietHandler(http.server.SimpleHTTPRequestHandler):
    def log_message(self, format: str, *args: Any) -> None:
        pass


def _start_server(directory: Path) -> Tuple[http.server.ThreadingHTTPServer, int]:
    handler = functools.partial(_QuietHandler, directory=str(directory))
    server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    return server, int(server.server_address[1])


def _load_font(path: Path, size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    try:
        if path.is_file():
            return ImageFont.truetype(str(path), size)
    except OSError:
        pass
    return ImageFont.load_default()


def _make_title_slate(out_png: Path, headline: str, subline: str, cta: str = "") -> None:
    if COVER_16X9.is_file():
        bg = Image.open(COVER_16X9).convert("RGB").resize((960, 540), Image.Resampling.LANCZOS)
        overlay = Image.new("RGBA", (960, 540), (8, 12, 20, 152))
        img = Image.alpha_composite(bg.convert("RGBA"), overlay).convert("RGB")
    else:
        img = Image.new("RGB", (960, 540), (10, 14, 22))
    draw = ImageDraw.Draw(img)
    f_big = _load_font(FONT_BOLD, 44)
    f_sub = _load_font(FONT_BOLD, 20)
    f_cta = _load_font(FONT_REG, 16)

    draw.rectangle((0, 0, 960, 5), fill=(245, 158, 11))
    draw.rectangle((0, 535, 960, 540), fill=(245, 158, 11))

    hb = draw.textbbox((0, 0), headline, font=f_big)
    hw = hb[2] - hb[0]
    draw.text(((960 - hw) // 2 + 2, 182), headline, font=f_big, fill=(5, 8, 14))
    draw.text(((960 - hw) // 2, 180), headline, font=f_big, fill=(245, 158, 11))

    sb = draw.textbbox((0, 0), subline, font=f_sub)
    sw = sb[2] - sb[0]
    draw.text(((960 - sw) // 2 + 1, 246), subline, font=f_sub, fill=(5, 8, 14))
    draw.text(((960 - sw) // 2, 245), subline, font=f_sub, fill=(248, 250, 252))

    if cta:
        cb = draw.textbbox((0, 0), cta, font=f_cta)
        cw = cb[2] - cb[0]
        box_x0, box_y0 = (960 - cw) // 2 - 22, 310
        box_x1, box_y1 = (960 + cw) // 2 + 22, 352
        draw.rounded_rectangle((box_x0, box_y0, box_x1, box_y1), radius=8, fill=(20, 83, 45), outline=(34, 197, 94), width=2)
        draw.text(((960 - cw) // 2, 320), cta, font=f_cta, fill=(220, 252, 231))

    img.save(out_png, format="PNG")


def _make_caption_overlay(out_png: Path, caption: str, size: Tuple[int, int] = (960, 540)) -> None:
    overlay = Image.new("RGBA", size, (0, 0, 0, 0))
    draw = ImageDraw.Draw(overlay)
    font = _load_font(FONT_BOLD, 19)
    bb = draw.textbbox((0, 0), caption, font=font)
    tw, th = bb[2] - bb[0], bb[3] - bb[1]
    pad_x, pad_y = 18, 8
    x0 = (size[0] - tw) // 2 - pad_x
    y0 = size[1] - th - 36
    draw.rounded_rectangle(
        (x0, y0, x0 + tw + pad_x * 2, y0 + th + pad_y * 2),
        radius=6,
        fill=(10, 14, 22, 205),
        outline=(245, 158, 11, 235),
        width=2,
    )
    draw.text((x0 + pad_x, y0 + pad_y - 1), caption, font=font, fill=(248, 250, 252, 255))
    overlay.save(out_png, format="PNG")


def _probe_duration(video_path: Path) -> float:
    out = subprocess.check_output(
        [
            "ffprobe", "-v", "error",
            "-show_entries", "format=duration",
            "-of", "default=noprint_wrappers=1:nokey=1",
            str(video_path),
        ],
        text=True,
    ).strip()
    try:
        return float(out)
    except ValueError:
        return 0.0


def _pixel_at_play_now(page: Any) -> Tuple[int, int, int]:
    raw = page.screenshot(type="png")
    im = Image.open(io.BytesIO(raw)).convert("RGB")
    return im.getpixel((180, 506))


def _is_play_now_orange(rgb: Tuple[int, int, int]) -> bool:
    r, g, b = rgb
    return r > 190 and 100 <= g <= 215 and b < 70


def _record_scene_video(
    browser: Any,
    port: int,
    query: str,
    vid_dir: Path,
    clip_sec: float,
    action_fn: Callable[[Any], None],
) -> Tuple[Path, float]:
    vid_dir.mkdir(parents=True, exist_ok=True)
    ctx = browser.new_context(
        viewport={"width": 960, "height": 540},
        record_video_dir=str(vid_dir),
        record_video_size={"width": 960, "height": 540},
    )
    page = ctx.new_page()
    t_start = time.monotonic()
    page.goto(f"http://127.0.0.1:{port}/index.html?{query}", wait_until="domcontentloaded")
    page.wait_for_selector("canvas", timeout=30000)

    # Wait deterministically until Godot mounts TitleLobby and renders the PLAY NOW button.
    deadline_lobby = time.monotonic() + 22.0
    lobby_ready = False
    while time.monotonic() < deadline_lobby:
        if _is_play_now_orange(_pixel_at_play_now(page)):
            lobby_ready = True
            break
        page.wait_for_timeout(250)
    if not lobby_ready:
        raise RuntimeError(f"TitleLobby PLAY NOW button never appeared for query '{query}'")

    page.wait_for_timeout(350)
    # Click dead-center on PLAY NOW (180, 506) and verify transition into Arena.
    deadline_enter = time.monotonic() + 14.0
    entered_arena = False
    for attempt in range(28):
        if attempt % 3 == 0:
            page.mouse.click(180, 506)
        page.wait_for_timeout(350)
        if not _is_play_now_orange(_pixel_at_play_now(page)):
            entered_arena = True
            break
        if time.monotonic() >= deadline_enter:
            break
    if not entered_arena:
        raise RuntimeError(f"Clicking PLAY NOW did not leave Lobby for query '{query}'")

    page.wait_for_timeout(900)
    action_offset = max(0.0, time.monotonic() - t_start)

    action_fn(page)
    # Ensure we recorded at least clip_sec + 0.35s after gameplay started so end-trim never clips
    elapsed_action = time.monotonic() - (t_start + action_offset)
    if elapsed_action < (clip_sec + 0.35):
        page.wait_for_timeout(int(((clip_sec + 0.35) - elapsed_action) * 1000))

    video = page.video
    page.close()
    ctx.close()
    raw_webm = Path(video.path())
    return raw_webm, action_offset


def _trim_to_gif_and_mp4(
    raw_webm: Path,
    trim_start: float,
    clip_sec: float,
    out_gif: Path,
    out_mp4: Path,
    caption: str,
    tmp_dir: Path,
) -> None:
    total_dur = _probe_duration(raw_webm)
    start_s = min(trim_start, max(0.0, total_dur - clip_sec - 0.1)) if total_dur > 0.5 else trim_start

    # 1. Looping 640px 10fps palette-optimized GIF
    gif_vf = (
        "fps=10,scale=640:-1:flags=lanczos,"
        "split[s0][s1];[s0]palettegen=max_colors=128:stats_mode=diff[p];"
        "[s1][p]paletteuse=dither=bayer:bayer_scale=3"
    )
    subprocess.run(
        [
            "ffmpeg", "-y",
            "-ss", f"{start_s:.2f}",
            "-t", f"{clip_sec:.2f}",
            "-i", str(raw_webm),
            "-vf", gif_vf,
            "-loop", "0",
            str(out_gif),
        ],
        check=True,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )

    # 2. 960x540 24fps H.264 trailer segment with crisp PNG caption overlay
    cap_png = tmp_dir / f"cap_{out_mp4.stem}.png"
    _make_caption_overlay(cap_png, caption)
    subprocess.run(
        [
            "ffmpeg", "-y",
            "-ss", f"{start_s:.2f}",
            "-t", f"{clip_sec:.2f}",
            "-i", str(raw_webm),
            "-i", str(cap_png),
            "-filter_complex", "[0:v]scale=960:540,fps=24,format=yuv420p[v];[v][1:v]overlay=0:0[out]",
            "-map", "[out]",
            "-c:v", "libx264", "-pix_fmt", "yuv420p", "-video_track_timescale", "24000", "-crf", "20", "-preset", "fast",
            str(out_mp4),
        ],
        check=True,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )


def _still_to_mp4(img_path: Path, out_mp4: Path, dur: float = 3.0) -> None:
    subprocess.run(
        [
            "ffmpeg", "-y",
            "-loop", "1", "-i", str(img_path),
            "-t", f"{dur:.2f}",
            "-vf", f"fade=t=in:st=0:d=0.45,fade=t=out:st={max(0.1, dur - 0.45):.2f}:d=0.45",
            "-c:v", "libx264", "-pix_fmt", "yuv420p", "-r", "24", "-video_track_timescale", "24000", "-crf", "19", "-preset", "fast",
            str(out_mp4),
        ],
        check=True,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )


def main() -> int:
    from playwright.sync_api import sync_playwright

    if not (WEB_DIR / "index.html").is_file() or not (WEB_DIR / "index.pck").is_file():
        raise SystemExit("build/web export missing — run export first.")
    if not shutil.which("ffmpeg"):
        raise SystemExit("ffmpeg not found on PATH.")

    STOREFRONT_DIR.mkdir(parents=True, exist_ok=True)
    server, port = _start_server(WEB_DIR)

    # 6 scenes x 5.5s = 33.0s + 3.5s intro + 4.5s outro (~41.0s multi-biome trailer)
    def act_alarm(pg: Any) -> None:
        for _ in range(4):
            pg.mouse.move(580, 220)
            pg.mouse.click(580, 220)
            pg.wait_for_timeout(1200)
        pg.keyboard.down("KeyS")
        pg.wait_for_timeout(600)
        pg.keyboard.up("KeyS")

    def act_window_stomp(pg: Any) -> None:
        pg.mouse.move(340, 270)
        pg.wait_for_timeout(1600)
        for _ in range(4):
            pg.keyboard.press("Space")
            pg.wait_for_timeout(750)
            pg.mouse.click(380, 270)
            pg.wait_for_timeout(350)

    def act_blackout_gen(pg: Any) -> None:
        for px, py in [(680, 320), (540, 420), (360, 360), (620, 260), (500, 400)]:
            pg.mouse.move(px, py)
            pg.wait_for_timeout(650)
            pg.mouse.click(px, py)
            pg.wait_for_timeout(550)

    def act_extraction(pg: Any) -> None:
        for px, py in [(700, 240), (320, 210), (660, 340), (360, 360), (680, 260)]:
            pg.mouse.move(px, py)
            pg.mouse.click(px, py)
            pg.wait_for_timeout(1150)

    def act_sector9_boss(pg: Any) -> None:
        for px, py in [(660, 250), (640, 280), (620, 240), (660, 260)]:
            pg.mouse.move(px, py)
            pg.mouse.click(px, py)
            pg.wait_for_timeout(1050)

    def act_sector12_cryo(pg: Any) -> None:
        for px, py in [(660, 250), (680, 290), (620, 240), (650, 260)]:
            pg.mouse.move(px, py)
            pg.mouse.click(px, py)
            pg.wait_for_timeout(1050)

    scenes = [
        (
            "01_car_alarm",
            "qa_visual=1&qa_state=demo_alarm",
            "gif_01_car_alarm.gif",
            "TESLA ALARMS & CHAIN-REACTION CAR BOMBS",
            act_alarm,
        ),
        (
            "02_window_stomp",
            "qa_visual=1&qa_state=demo_window_stomp",
            "gif_02_window_stomp.gif",
            "SEISMIC SHOCKWAVE STOMPS & FINISHERS",
            act_window_stomp,
        ),
        (
            "03_blackout_generator",
            "qa_night=1&qa_visual=1&qa_state=demo_blackout_gen",
            "gif_03_blackout_generator.gif",
            "EMP GENERATOR OVERDRIVE IN BLACKOUTS",
            act_blackout_gen,
        ),
        (
            "04_extraction_chopper",
            "qa_night=1&qa_visual=1&qa_state=demo_extraction",
            "gif_04_extraction_chopper.gif",
            "VOLATILE BLOOD CHAINS & LZ EXTRACTION",
            act_extraction,
        ),
        (
            "05_sector9_juggernaut",
            "qa_night=1&qa_visual=1&qa_district=industrial_yard&qa_state=sector9_boss",
            "gif_05_sector9_juggernaut.gif",
            "SECTOR 9 INDUSTRIAL YARD • SIEGE JUGGERNAUT",
            act_sector9_boss,
        ),
        (
            "06_sector12_cryolab",
            "qa_night=1&qa_visual=1&qa_district=quarantine_lab&qa_state=sector12_boss",
            "gif_06_sector12_cryolab.gif",
            "SECTOR 12 CRYO LAB • CRYO-STALKER FROSTNOVA",
            act_sector12_cryo,
        ),
    ]

    try:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_dir = Path(tmp)
            seg_files: List[Path] = []

            intro_png = tmp_dir / "intro.png"
            intro_mp4 = tmp_dir / "seg_00_intro.mp4"
            _make_title_slate(
                intro_png,
                "Z-SURVIVOR: OUTBREAK",
                "SCAVENGE BY DAY  •  HOLD THE LINE BY NIGHT",
            )
            _still_to_mp4(intro_png, intro_mp4, dur=3.5)
            seg_files.append(intro_mp4)

            with sync_playwright() as p:
                browser = p.chromium.launch(
                    headless=True,
                    args=[
                        "--enable-webgl",
                        "--ignore-gpu-blocklist",
                        "--enable-unsafe-swiftshader",
                        "--use-gl=angle",
                        "--use-angle=swiftshader",
                    ],
                )
                for sid, query, gif_name, caption, action_fn in scenes:
                    print(f"[marketing] Recording {sid}...", flush=True)
                    raw_webm, trim_start = _record_scene_video(
                        browser, port, query, tmp_dir / f"vid_{sid}", clip_sec=5.5, action_fn=action_fn
                    )
                    gif_path = STOREFRONT_DIR / gif_name
                    seg_mp4 = tmp_dir / f"seg_{sid}.mp4"
                    _trim_to_gif_and_mp4(raw_webm, trim_start, 5.5, gif_path, seg_mp4, caption, tmp_dir)
                    # Guard against capturing a static Lobby screen inside any GIF
                    gif_check = Image.open(gif_path)
                    for probe_idx in (0, max(0, getattr(gif_check, "n_frames", 1) // 2)):
                        try:
                            gif_check.seek(probe_idx)
                        except EOFError:
                            pass
                        if _is_play_now_orange(gif_check.convert("RGB").getpixel((120, 337))):
                            raise RuntimeError(f"Captured Lobby frame {probe_idx} inside {gif_name} — check startup timing")
                    seg_files.append(seg_mp4)
                    print(f"[marketing] Wrote {gif_path.name} ({gif_path.stat().st_size / 1024:.1f} KB)", flush=True)
                browser.close()

            outro_png = tmp_dir / "outro.png"
            outro_mp4 = tmp_dir / "seg_99_outro.mp4"
            _make_title_slate(
                outro_png,
                "Z-SURVIVOR: OUTBREAK",
                "3 DISTRICTS  •  3 APEX BOSSES  •  4 OPERATORS",
                cta="PLAY FREE IN BROWSER & DESKTOP  —  ITCH.IO / WEB",
            )
            _still_to_mp4(outro_png, outro_mp4, dur=4.5)
            seg_files.append(outro_mp4)

            concat_txt = tmp_dir / "concat.txt"
            concat_txt.write_text("\n".join(f"file '{s}'" for s in seg_files), encoding="utf-8")
            raw_video = tmp_dir / "trailer_raw.mp4"
            subprocess.run(
                ["ffmpeg", "-y", "-f", "concat", "-safe", "0", "-i", str(concat_txt), "-c", "copy", str(raw_video)],
                check=True,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )

            final_mp4 = STOREFRONT_DIR / "trailer_30s.mp4"
            if BOSS_BGM.is_file():
                subprocess.run(
                    [
                        "ffmpeg", "-y",
                        "-i", str(raw_video),
                        "-stream_loop", "-1", "-i", str(BOSS_BGM),
                        "-map", "0:v:0", "-map", "1:a:0",
                        "-af", "afade=t=in:st=0:d=0.6,afade=t=out:st=38.0:d=2.2,volume=0.85",
                        "-c:v", "copy", "-c:a", "aac", "-b:a", "160k",
                        "-shortest",
                        str(final_mp4),
                    ],
                    check=True,
                    stdout=subprocess.DEVNULL,
                    stderr=subprocess.DEVNULL,
                )
            else:
                shutil.copy2(raw_video, final_mp4)
            print(f"[marketing] Wrote {final_mp4.name} ({final_mp4.stat().st_size / 1048576:.2f} MiB)", flush=True)
    finally:
        server.shutdown()
        server.server_close()

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
