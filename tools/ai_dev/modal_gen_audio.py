"""Modal.com GPU Audio Pack Generator for Z-Survivor: Outbreak (v1.5).

Generates three cohesive, 100% ungated open-weight audio asset sets in parallel:
  1. Bespoke Survival/Combat/Weapon SFX  -> cvssp/audioldm2-large (Modal L4 GPU)
  2. Dedicated Boss Combat BGM Loop      -> facebook/musicgen-medium (Modal L4 GPU)
  3. Walkie-Talkie Radio Voice Stingers  -> hexgrad/Kokoro-82M (Modal CPU) + DSP

Post-processes all clips with ffmpeg into compact mono OGG Vorbis files ready for
Godot 4.3 Web/HTML5 export (< 1 MB total footprint).

Usage:
  modal run tools/ai_dev/modal_gen_audio.py
  modal run tools/ai_dev/modal_gen_audio.py --only sfx
  modal run tools/ai_dev/modal_gen_audio.py --only bgm
  modal run tools/ai_dev/modal_gen_audio.py --only radio
"""
from __future__ import annotations

import io
import math
import subprocess
import tempfile
from pathlib import Path
from typing import Any, Dict, List

import modal

app = modal.App("z-survivor-audio-pack")

vol = modal.Volume.from_name("hy3d-models-cache", create_if_missing=True)
CACHE_DIR = "/cache"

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

kokoro_cpu_image = (
    modal.Image.debian_slim(python_version="3.11")
    .apt_install("ffmpeg", "espeak-ng")
    .env({"HF_HOME": CACHE_DIR})
    .pip_install("kokoro>=0.9.4", "soundfile", "numpy", "scipy")
)


# ---------------------------------------------------------------------------
# 1. Bespoke SFX Specs (cvssp/audioldm2-large)
# ---------------------------------------------------------------------------
SFX_SPECS: List[Dict[str, Any]] = [
    # Environmental & Windows
    {
        "rel_path": "pack/v15/glass_shatter_01.ogg",
        "prompt": "Sharp window glass pane shattering loudly and crashing into small shards on concrete, crisp impact sound effect, no music",
        "neg": "low quality, music, speech, voice, wind",
        "gen_sec": 2.5,
        "max_sec": 1.35,
        "seed": 101,
        "trim_silence": True,
        "lufs": -14,
    },
    {
        "rel_path": "pack/v15/glass_shatter_02.ogg",
        "prompt": "Breaking glass window smash with tinkling glass debris falling, dry studio foley sound effect, no music",
        "neg": "low quality, music, speech, voice",
        "gen_sec": 2.5,
        "max_sec": 1.35,
        "seed": 102,
        "trim_silence": True,
        "lufs": -14,
    },
    {
        "rel_path": "pack/v15/barricade_build.ogg",
        "prompt": "Three rapid hammer strikes nailing thick wooden plank boards onto a doorframe, carpentry foley sound effect, no music",
        "neg": "low quality, music, speech, voice",
        "gen_sec": 2.5,
        "max_sec": 1.4,
        "seed": 103,
        "trim_silence": True,
        "lufs": -14,
    },
    {
        "rel_path": "pack/v15/barricade_smash_01.ogg",
        "prompt": "Heavy wooden planks splintering and cracking violently from a brutal impact, wood breaking sound effect, no music",
        "neg": "low quality, music, speech, voice",
        "gen_sec": 2.5,
        "max_sec": 1.25,
        "seed": 104,
        "trim_silence": True,
        "lufs": -13,
    },
    {
        "rel_path": "pack/v15/barricade_smash_02.ogg",
        "prompt": "Thick wooden door barricade slamming and snapping apart with sharp wood splinters, heavy impact foley, no music",
        "neg": "low quality, music, speech, voice",
        "gen_sec": 2.5,
        "max_sec": 1.25,
        "seed": 105,
        "trim_silence": True,
        "lufs": -13,
    },
    {
        "rel_path": "pack/v15/door_creak.ogg",
        "prompt": "Heavy weathered wooden house door opening with a short tense hinge creak and latch click, dry foley, no music",
        "neg": "low quality, music, speech, voice",
        "gen_sec": 2.5,
        "max_sec": 1.0,
        "seed": 106,
        "trim_silence": True,
        "lufs": -16,
    },
    {
        "rel_path": "pack/v15/window_vault.ogg",
        "prompt": "Tactical gear cloth rustle and quick boot thud climbing over a wooden window sill, foley sound effect, no music",
        "neg": "low quality, music, speech, voice",
        "gen_sec": 2.0,
        "max_sec": 0.9,
        "seed": 107,
        "trim_silence": True,
        "lufs": -15,
    },
    # Shove & Stomp Combat
    {
        "rel_path": "pack/v15/stomp_crunch.ogg",
        "prompt": "Heavy military boot stomping violently onto concrete with a visceral bone crunch thud, punchy combat impact foley, no music",
        "neg": "low quality, music, speech, voice",
        "gen_sec": 2.0,
        "max_sec": 0.85,
        "seed": 108,
        "trim_silence": True,
        "lufs": -12,
    },
    {
        "rel_path": "pack/v15/shove_whoosh.ogg",
        "prompt": "Quick forceful body shove air whoosh followed by dull chest impact thud, close combat foley sound effect, no music",
        "neg": "low quality, music, speech, voice",
        "gen_sec": 2.0,
        "max_sec": 0.75,
        "seed": 109,
        "trim_silence": True,
        "lufs": -14,
    },
    {
        "rel_path": "pack/v15/melee_swing.ogg",
        "prompt": "Fast sharp combat machete blade slicing through air whoosh, crisp melee swing sound effect, no music",
        "neg": "low quality, music, speech, voice",
        "gen_sec": 2.0,
        "max_sec": 0.65,
        "seed": 110,
        "trim_silence": True,
        "lufs": -15,
    },
    # Alarms, Weather & Monsters
    {
        "rel_path": "pack/v15/car_alarm_horn.ogg",
        "prompt": "Urgent loud car alarm horn honking in rapid two-tone panic pulses echoing on an empty city street, sound effect, no music",
        "neg": "low quality, music, speech, voice",
        "gen_sec": 3.0,
        "max_sec": 1.6,
        "seed": 111,
        "trim_silence": True,
        "lufs": -14,
    },
    {
        "rel_path": "pack/v15/power_blackout.ogg",
        "prompt": "City power grid electrical transformer shutting down with heavy breaker clunk and descending pitch power failure hum, sound effect, no music",
        "neg": "low quality, music, speech, voice",
        "gen_sec": 3.5,
        "max_sec": 2.4,
        "seed": 112,
        "trim_silence": True,
        "lufs": -14,
    },
    {
        "rel_path": "pack/v15/thunder_crack_01.ogg",
        "prompt": "Close lightning strike sharp crack followed by deep rumbling rolling thunder in heavy storm, cinematic weather sound effect, no music",
        "neg": "low quality, music, speech, voice",
        "gen_sec": 4.5,
        "max_sec": 3.8,
        "seed": 113,
        "trim_silence": True,
        "lufs": -13,
    },
    {
        "rel_path": "pack/v15/thunder_crack_02.ogg",
        "prompt": "Deep distant thunderstorm boom and rolling sub-bass thunderclap echo across dark sky, weather foley, no music",
        "neg": "low quality, music, speech, voice",
        "gen_sec": 4.5,
        "max_sec": 3.8,
        "seed": 114,
        "trim_silence": True,
        "lufs": -13,
    },
    {
        "rel_path": "pack/v15/screamer_shriek.ogg",
        "prompt": "Terrifying raspy monster zombie screech shriek howling echo, horror creature vocal sound effect, no music",
        "neg": "low quality, music, normal human speech, laughter",
        "gen_sec": 2.5,
        "max_sec": 1.7,
        "seed": 115,
        "trim_silence": True,
        "lufs": -13,
    },
    {
        "rel_path": "pack/v15/juggernaut_roar.ogg",
        "prompt": "Deep guttural monstrous giant brute roar growl resonating with heavy bass, boss monster sound effect, no music",
        "neg": "low quality, music, speech, high pitch",
        "gen_sec": 3.0,
        "max_sec": 2.0,
        "seed": 116,
        "trim_silence": True,
        "lufs": -12,
    },
    {
        "rel_path": "pack/v15/rain_loop.ogg",
        "prompt": "Steady continuous rainfall hitting wet asphalt street and rooftops at night, consistent ambient rain bed without thunder or music",
        "neg": "thunder, lightning, music, speech, voice, cars, birds, loud spikes",
        "gen_sec": 10.0,
        "max_sec": 8.0,
        "seed": 117,
        "trim_silence": False,
        "seamless_loop": True,
        "lufs": -22,
    },
    # Distinct Weapon Fire SFX
    {
        "rel_path": "pack/weapons/smg_shot.ogg",
        "prompt": "Single punchy tight tactical 9mm submachine gun shot crack with metallic bolt snap, dry weapon foley, no music",
        "neg": "low quality, music, speech, long echo",
        "gen_sec": 2.0,
        "max_sec": 0.55,
        "seed": 201,
        "trim_silence": True,
        "lufs": -13,
    },
    {
        "rel_path": "pack/weapons/rifle_shot.ogg",
        "prompt": "Loud high-caliber tactical hunting rifle gunshot crack with crisp tail, single firearm shot sound effect, no music",
        "neg": "low quality, music, speech, machine gun burst",
        "gen_sec": 2.0,
        "max_sec": 0.90,
        "seed": 202,
        "trim_silence": True,
        "lufs": -12,
    },
    {
        "rel_path": "pack/weapons/crossbow_shot.ogg",
        "prompt": "Taut crossbow bowstring snap twang and fast wooden bolt zipping through air, dry mechanical weapon sound effect, no music",
        "neg": "low quality, music, speech, explosion",
        "gen_sec": 2.0,
        "max_sec": 0.70,
        "seed": 203,
        "trim_silence": True,
        "lufs": -14,
    },
    {
        "rel_path": "pack/weapons/flamer_burst.ogg",
        "prompt": "Short pressurized flamethrower gas ignition roar and blazing fire jet whoosh, weapon sound effect, no music",
        "neg": "low quality, music, speech, explosion",
        "gen_sec": 2.0,
        "max_sec": 0.85,
        "seed": 204,
        "trim_silence": True,
        "lufs": -14,
    },
]


# ---------------------------------------------------------------------------
# 2. Radio Voice Stinger Specs (hexgrad/Kokoro-82M)
# ---------------------------------------------------------------------------
RADIO_SPECS: List[Dict[str, Any]] = [
    {
        "rel_path": "pack/radio/radio_vanguard_alpha.ogg",
        "voice": "am_michael",
        "speed": 1.08,
        "text": "Vanguard zero-one. Alpha Brute on perimeter. Put it down.",
    },
    {
        "rel_path": "pack/radio/radio_vanguard_gate.ogg",
        "voice": "am_michael",
        "speed": 1.06,
        "text": "Alpha neutralized. North transit gate is now open.",
    },
    {
        "rel_path": "pack/radio/radio_vanguard_extract.ogg",
        "voice": "am_michael",
        "speed": 1.08,
        "text": "Extraction chopper inbound. Hold the landing zone.",
    },
    {
        "rel_path": "pack/radio/radio_sensor_boss.ogg",
        "voice": "am_adam",
        "speed": 1.05,
        "text": "Warning. Apex bio-signature breached the perimeter.",
    },
    {
        "rel_path": "pack/radio/radio_vance_saved.ogg",
        "voice": "af_bella",
        "speed": 1.05,
        "text": "Doctor Vance here. Med bay is online.",
    },
    {
        "rel_path": "pack/radio/radio_ash_saved.ogg",
        "voice": "af_sarah",
        "speed": 1.08,
        "text": "Ash checking in. Your ammo supply is covered.",
    },
    {
        "rel_path": "pack/radio/radio_kuro_saved.ogg",
        "voice": "am_echo",
        "speed": 1.06,
        "text": "Kuro at the bench. Let's reinforce those doors.",
    },
]


def _make_seamless_loop_wav(samples, sr: int, out_wav: Path, xfade_sec: float = 1.2) -> None:
    import numpy as np
    import scipy.io.wavfile as wavfile

    arr = np.asarray(samples, dtype=np.float32)
    if arr.ndim > 1:
        arr = arr.mean(axis=-1)
    xfade = min(int(xfade_sec * sr), len(arr) // 4)
    if xfade > 64 and len(arr) > xfade * 2:
        body = arr[xfade:-xfade]
        head = arr[:xfade]
        tail = arr[-xfade:]
        t = np.linspace(0.0, 1.0, xfade, dtype=np.float32)
        # Equal-power crossfade
        fade_in = np.sin(t * (math.pi * 0.5))
        fade_out = np.cos(t * (math.pi * 0.5))
        seam = tail * fade_out + head * fade_in
        looped = np.concatenate([seam, body])
    else:
        looped = arr
    peak = float(np.max(np.abs(looped))) + 1e-6
    looped = np.clip(looped / max(1.0, peak), -0.98, 0.98)
    wavfile.write(str(out_wav), sr, (looped * 32767.0).astype(np.int16))


def _extract_active_sfx_wav(samples, sr: int, out_wav: Path, max_sec: float) -> float:
    import numpy as np
    import scipy.io.wavfile as wavfile

    arr = np.asarray(samples, dtype=np.float32)
    if arr.ndim > 1:
        arr = arr.mean(axis=-1)
    arr = arr - float(np.mean(arr))
    raw_peak = float(np.max(np.abs(arr)))
    if raw_peak < 1e-6:
        wavfile.write(str(out_wav), sr, np.zeros(int(sr * max_sec), dtype=np.int16))
        return 0.0

    # Short-time RMS envelope (25ms window, 5ms hop) to locate the active event cleanly
    win = max(64, int(0.025 * sr))
    hop = max(16, int(0.005 * sr))
    n_frames = max(1, (len(arr) - win) // hop + 1)
    rms = np.empty(n_frames, dtype=np.float32)
    for i in range(n_frames):
        seg = arr[i * hop : i * hop + win]
        rms[i] = float(np.sqrt(np.mean(seg * seg) + 1e-12))
    peak_idx = int(np.argmax(rms))
    peak_rms = float(rms[peak_idx])

    # Walk backward from peak to find onset (12% of peak RMS), keeping 15ms pre-roll
    onset_idx = peak_idx
    thresh = peak_rms * 0.12
    while onset_idx > 0 and rms[onset_idx - 1] >= thresh:
        onset_idx -= 1
    start_sample = max(0, onset_idx * hop - int(0.015 * sr))
    max_samples = max(int(0.35 * sr), int(round(max_sec * sr)))
    if start_sample + int(0.35 * sr) > len(arr):
        start_sample = max(0, len(arr) - max_samples)
    clip = arr[start_sample : start_sample + max_samples].copy()

    # Normalize to -1.0 dBFS and gently lift very spikey transients so SFX punch in-game
    c_peak = float(np.max(np.abs(clip))) + 1e-8
    clip = (clip / c_peak) * 0.89
    c_rms = float(np.sqrt(np.mean(clip * clip) + 1e-12))
    if c_rms < 0.085:
        drive = min(3.2, 0.12 / max(c_rms, 0.02))
        clip = np.tanh(clip * drive)
        clip = (clip / (float(np.max(np.abs(clip))) + 1e-8)) * 0.89

    # Crisp anti-click fades
    fi = min(int(0.006 * sr), len(clip) // 6)
    fo = min(int(0.075 * sr), len(clip) // 4)
    if fi > 1:
        clip[:fi] *= np.linspace(0.0, 1.0, fi, dtype=np.float32)
    if fo > 1:
        clip[-fo:] *= np.linspace(1.0, 0.0, fo, dtype=np.float32)

    wavfile.write(str(out_wav), sr, (np.clip(clip, -0.98, 0.98) * 32767.0).astype(np.int16))
    return raw_peak


def _ffmpeg_to_ogg(
    in_wav: Path,
    out_ogg: Path,
    *,
    max_sec: float,
    trim_silence: bool = True,
    seamless_loop: bool = False,
    lufs: int = -14,
    quality: str = "4",
) -> bytes:
    filters: List[str] = ["highpass=f=45"]
    if seamless_loop:
        filters.append(f"atrim=0:{max_sec:.2f},asetpts=PTS-STARTPTS")
        filters.append(f"loudnorm=I={lufs}:TP=-1.5:LRA=11")
    subprocess.run(
        [
            "ffmpeg",
            "-y",
            "-i",
            str(in_wav),
            "-af",
            ",".join(filters),
            "-ac",
            "1",
            "-c:a",
            "libvorbis",
            "-q:a",
            quality,
            str(out_ogg),
        ],
        check=True,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    return out_ogg.read_bytes()


@app.function(image=audio_gpu_image, gpu="L4", volumes={CACHE_DIR: vol}, timeout=600)
def generate_sfx_pack(specs: List[Dict[str, Any]]) -> Dict[str, bytes]:
    import numpy as np
    import torch
    from diffusers import AudioLDM2Pipeline

    pipe = AudioLDM2Pipeline.from_pretrained(
        "cvssp/audioldm2-large",
        torch_dtype=torch.float16,
    ).to("cuda")
    vol.commit()

    sr = 16000
    outputs: Dict[str, bytes] = {}
    with tempfile.TemporaryDirectory() as tmp:
        tmp_dir = Path(tmp)
        for idx, spec in enumerate(specs):
            steps = 55 if spec.get("seamless_loop") else 50
            gen_sec = float(spec["gen_sec"]) if spec.get("seamless_loop") else max(3.2, float(spec["gen_sec"]))
            best_audio = None
            best_peak = -1.0
            for attempt in range(3):
                seed = int(spec["seed"]) + attempt * 97
                gen = torch.Generator("cuda").manual_seed(seed)
                res = pipe(
                    spec["prompt"],
                    negative_prompt=spec.get("neg", "low quality, music, speech"),
                    num_inference_steps=steps,
                    audio_length_in_s=gen_sec,
                    guidance_scale=4.2,
                    generator=gen,
                )
                cand = np.asarray(res.audios[0], dtype=np.float32)
                cand_peak = float(np.max(np.abs(cand - float(np.mean(cand)))))
                if cand_peak > best_peak:
                    best_peak = cand_peak
                    best_audio = cand
                if cand_peak >= 0.04:
                    break

            raw_wav = tmp_dir / f"sfx_{idx}.wav"
            out_ogg = tmp_dir / f"sfx_{idx}.ogg"
            if spec.get("seamless_loop"):
                _make_seamless_loop_wav(best_audio, sr, raw_wav, xfade_sec=1.4)
            else:
                _extract_active_sfx_wav(best_audio, sr, raw_wav, float(spec["max_sec"]))

            ogg_bytes = _ffmpeg_to_ogg(
                raw_wav,
                out_ogg,
                max_sec=float(spec["max_sec"]),
                trim_silence=False,
                seamless_loop=bool(spec.get("seamless_loop", False)),
                lufs=int(spec.get("lufs", -14)),
                quality="3" if spec.get("seamless_loop") else "4",
            )
            outputs[spec["rel_path"]] = ogg_bytes
            print(f"[sfx {idx + 1}/{len(specs)}] {spec['rel_path']} ({len(ogg_bytes)} B, raw_peak={best_peak:.3f})")

    return outputs


@app.function(image=audio_gpu_image, gpu="L4", volumes={CACHE_DIR: vol}, timeout=420)
def generate_boss_bgm() -> Dict[str, bytes]:
    import numpy as np
    import torch
    from transformers import AutoProcessor, MusicgenForConditionalGeneration

    model_id = "facebook/musicgen-medium"
    processor = AutoProcessor.from_pretrained(model_id)
    model = MusicgenForConditionalGeneration.from_pretrained(
        model_id,
        torch_dtype=torch.float16,
    ).to("cuda")
    vol.commit()

    prompt = (
        "Dark relentless industrial survival horror boss battle theme, pounding distorted taiko war drums, "
        "pulsing gritty analog sub-bass ostinato, eerie metallic screeches and tense low brass swells, "
        "132 BPM, intense video game boss combat soundtrack, instrumental only, no vocals"
    )
    inputs = processor(text=[prompt], padding=True, return_tensors="pt").to("cuda")
    torch.manual_seed(404)
    # ~50 tokens/sec -> 1150 tokens ~= 23 seconds of audio
    audio_values = model.generate(
        **inputs,
        do_sample=True,
        guidance_scale=3.2,
        max_new_tokens=1150,
    )
    sr = int(model.config.audio_encoder.sampling_rate)
    wav = audio_values[0, 0].detach().float().cpu().numpy()

    with tempfile.TemporaryDirectory() as tmp:
        tmp_dir = Path(tmp)
        loop_wav = tmp_dir / "boss_loop.wav"
        out_ogg = tmp_dir / "bgm_boss.ogg"
        # Trim first 0.4s attack transient and crossfade 1.8s into a seamless loop
        start_trim = min(int(0.4 * sr), len(wav) // 10)
        _make_seamless_loop_wav(wav[start_trim:], sr, loop_wav, xfade_sec=1.8)
        ogg_bytes = b""
        for q in ("4", "3", "2"):
            ogg_bytes = _ffmpeg_to_ogg(
                loop_wav,
                out_ogg,
                max_sec=20.0,
                trim_silence=False,
                seamless_loop=True,
                lufs=-15,
                quality=q,
            )
            if len(ogg_bytes) <= 320 * 1024:
                break
        print(f"[bgm] bgm_boss.ogg ({len(ogg_bytes)} B, sr={sr})")
        return {"bgm_boss.ogg": ogg_bytes}


def _synthesize_ptt_chirp(sr: int = 24000, is_end: bool = False):
    import numpy as np

    dur = 0.09 if not is_end else 0.11
    n = int(sr * dur)
    t = np.linspace(0.0, dur, n, endpoint=False, dtype=np.float32)
    rng = np.random.default_rng(77 if not is_end else 88)
    noise = rng.normal(0.0, 0.14, n).astype(np.float32) * np.exp(-t * 28.0)
    f0, f1 = (1350.0, 1780.0) if not is_end else (1420.0, 920.0)
    freq = np.linspace(f0, f1, n, dtype=np.float32)
    phase = np.cumsum(2.0 * np.pi * freq / sr)
    tone = 0.22 * np.sin(phase) * np.sin(np.pi * t / dur)
    return (tone + noise).astype(np.float32)


@app.function(image=kokoro_cpu_image, cpu=4.0, volumes={CACHE_DIR: vol}, timeout=300)
def generate_radio_voices(specs: List[Dict[str, Any]]) -> Dict[str, bytes]:
    import numpy as np
    import scipy.io.wavfile as wavfile
    from kokoro import KPipeline

    pipeline = KPipeline(lang_code="a")
    vol.commit()

    sr = 24000
    outputs: Dict[str, bytes] = {}

    with tempfile.TemporaryDirectory() as tmp:
        tmp_dir = Path(tmp)

        # Standalone radio squelch chirp for generic radio dispatches
        squelch = _synthesize_ptt_chirp(sr, is_end=False)
        sq_wav = tmp_dir / "squelch.wav"
        sq_ogg = tmp_dir / "squelch.ogg"
        wavfile.write(str(sq_wav), sr, (np.clip(squelch, -0.95, 0.95) * 32767.0).astype(np.int16))
        subprocess.run(
            [
                "ffmpeg", "-y", "-i", str(sq_wav),
                "-af", "highpass=f=380,lowpass=f=3400,loudnorm=I=-16:TP=-1.5:LRA=9",
                "-ac", "1", "-c:a", "libvorbis", "-q:a", "4", str(sq_ogg),
            ],
            check=True,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        outputs["pack/radio/radio_squelch.ogg"] = sq_ogg.read_bytes()

        for idx, spec in enumerate(specs):
            chunks = []
            for _gs, _ps, audio in pipeline(spec["text"], voice=spec["voice"], speed=float(spec.get("speed", 1.05))):
                chunks.append(np.asarray(audio, dtype=np.float32))
            voice_arr = np.concatenate(chunks) if chunks else np.zeros(sr // 2, dtype=np.float32)

            # Mix subtle walkie-talkie static floor + PTT start/end chirps
            rng = np.random.default_rng(500 + idx)
            static = rng.normal(0.0, 0.016, len(voice_arr)).astype(np.float32)
            body = voice_arr + static
            gap = np.zeros(int(0.045 * sr), dtype=np.float32)
            full = np.concatenate([
                _synthesize_ptt_chirp(sr, is_end=False),
                gap,
                body,
                gap,
                _synthesize_ptt_chirp(sr, is_end=True),
            ])
            peak = float(np.max(np.abs(full))) + 1e-6
            full = np.clip(full / max(1.0, peak), -0.98, 0.98)

            raw_wav = tmp_dir / f"radio_{idx}.wav"
            out_ogg = tmp_dir / f"radio_{idx}.ogg"
            wavfile.write(str(raw_wav), sr, (full * 32767.0).astype(np.int16))

            # Tactical comms bandpass + crisp compression + slight overdrive
            radio_fx = (
                "highpass=f=360,lowpass=f=3100,"
                "acompressor=threshold=-20dB:ratio=4.5:attack=4:release=50,"
                "acrusher=bits=11:mode=log:aa=1,"
                "loudnorm=I=-15:TP=-1.5:LRA=9"
            )
            subprocess.run(
                [
                    "ffmpeg", "-y", "-i", str(raw_wav),
                    "-af", radio_fx,
                    "-ac", "1", "-c:a", "libvorbis", "-q:a", "4", str(out_ogg),
                ],
                check=True,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
            ogg_bytes = out_ogg.read_bytes()
            outputs[spec["rel_path"]] = ogg_bytes
            print(f"[radio {idx + 1}/{len(specs)}] {spec['rel_path']} ({len(ogg_bytes)} B)")

    return outputs


@app.local_entrypoint()
def main(only: str = "all", names: str = "") -> None:
    audio_dir = Path("assets/audio")
    name_filters = [n.strip() for n in names.split(",") if n.strip()]
    jobs = {}
    if only in ("all", "sfx"):
        sfx_list = [s for s in SFX_SPECS if not name_filters or any(f in s["rel_path"] for f in name_filters)]
        if sfx_list:
            jobs["sfx"] = generate_sfx_pack.spawn(sfx_list)
    if only in ("all", "bgm"):
        jobs["bgm"] = generate_boss_bgm.spawn()
    if only in ("all", "radio"):
        radio_list = [s for s in RADIO_SPECS if not name_filters or any(f in s["rel_path"] for f in name_filters)]
        if radio_list:
            jobs["radio"] = generate_radio_voices.spawn(radio_list)

    if not jobs:
        raise ValueError(f"Unknown --only value '{only}'. Use all, sfx, bgm, or radio.")

    total_bytes = 0
    total_files = 0
    for name, call in jobs.items():
        res: Dict[str, bytes] = call.get()
        for rel_path, data in res.items():
            dest = audio_dir / rel_path
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_bytes(data)
            total_bytes += len(data)
            total_files += 1
        print(f"Installed [{name}]: {len(res)} files")

    print(f"DONE: {total_files} audio files written under {audio_dir} ({total_bytes / 1024:.1f} KB total)")
