#!/usr/bin/env python3
"""Generate Walking-Dead-style day/night BGM loops via FlowMusic2API (:8000)."""

from __future__ import annotations

import argparse
import json
import shutil
import subprocess
import sys
from pathlib import Path
from typing import Dict

SCRIPT_DIR = Path(__file__).resolve().parent
REPO_ROOT = SCRIPT_DIR.parents[1]
AUDIO_DIR = REPO_ROOT / "assets" / "audio"
OUT_DIR = SCRIPT_DIR / "out" / "audio_raw"
sys.path.insert(0, str(SCRIPT_DIR))

import tailscale_apis  # noqa: E402

TRACKS: Dict[str, str] = {
    "bgm_day": (
        "Sparse haunting desolate acoustic guitar fingerpicking with subtle low wind drone, "
        "melancholic post-apocalyptic survival atmosphere, slow tempo, instrumental only, seamless loop"
    ),
    "bgm_night": (
        "Tense dark cello pulse, distant sub-bass heartbeat, eerie industrial dread and metallic swells, "
        "survival horror nightfall tension, instrumental only, seamless loop"
    ),
}


def _postprocess_to_ogg(raw_audio: Path, dest_ogg: Path, max_bytes: int = 350 * 1024) -> None:
    if not shutil.which("ffmpeg"):
        raise RuntimeError("ffmpeg is required to transcode and normalize BGM loops.")
    dest_ogg.parent.mkdir(parents=True, exist_ok=True)
    # Trim leading silence, take a 30s loop, normalize loudness, and apply 1.5s fade in/out
    filter_chain = (
        "silenceremove=start_periods=1:start_threshold=-48dB,"
        "atrim=0:30,asetpts=PTS-STARTPTS,"
        "loudnorm=I=-16:TP=-1.5:LRA=11,"
        "afade=t=in:st=0:d=1.5,afade=t=out:st=28.5:d=1.5"
    )
    for quality in ("5", "4", "3", "2"):
        subprocess.run(
            [
                "ffmpeg",
                "-y",
                "-i",
                str(raw_audio),
                "-af",
                filter_chain,
                "-ac",
                "1",
                "-c:a",
                "libvorbis",
                "-q:a",
                quality,
                str(dest_ogg),
            ],
            check=True,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        if dest_ogg.stat().st_size <= max_bytes:
            break


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate bgm_day.ogg and bgm_night.ogg via FlowMusic2API.")
    parser.add_argument("--track", choices=["all", "bgm_day", "bgm_night"], default="all")
    parser.add_argument("--dry-run", action="store_true", help="Print planned generation without calling Tailscale.")
    args = parser.parse_args()

    selected = list(TRACKS.keys()) if args.track == "all" else [args.track]
    if args.dry_run:
        print(
            json.dumps(
                {
                    "dry_run": True,
                    "tracks": {k: TRACKS[k] for k in selected},
                    "output_dir": str(AUDIO_DIR),
                    "target_max_kb": 350,
                },
                indent=2,
            )
        )
        return 0

    try:
        health = tailscale_apis.check_health(timeout=5.0)
    except Exception as exc:
        print(f"[gen_audio] Tailscale AI host unavailable: {exc}", file=sys.stderr)
        return 2
    if not health.get("services", {}).get("flow_music", {}).get("ok"):
        print(f"[gen_audio] FlowMusic2API (:8000) unreachable: {health}", file=sys.stderr)
        return 2

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    for name in selected:
        raw_path = tailscale_apis.generate_music(TRACKS[name], OUT_DIR / name, model="lyria")
        dest_ogg = AUDIO_DIR / f"{name}.ogg"
        _postprocess_to_ogg(raw_path, dest_ogg)
        print(f"[gen_audio] Wrote {dest_ogg} ({dest_ogg.stat().st_size // 1024} KB)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
