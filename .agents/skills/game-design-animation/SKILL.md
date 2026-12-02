---
name: game-design-animation
description: >-
  2D top-down pixel-art animation, modular weapon rigging, and game-feel
  standards for Z-Survivor (Godot 4.3). Use when creating or auditing character
  sprites, SpriteFrames, combat animations, or procedural motion.
---

# Z-Survivor 2D Top-Down Animation & Game Feel Playbook

## 1. Modular Layering (360-Degree Combat)
- **Body (`AnimatedSprite2D`)**: 4-direction (`down`, `right`, `left`, `up`) pixel-art animations (`walk`, `idle`, `attack`, optional `hurt`) with **empty gloved hands** so weapons never bake into body frames.
- **Weapon + Grip Hands (`WeaponRig`)**: Rotates smoothly 360° toward `_aim_direction` at 60 FPS with dynamic Z-sorting (`z_index = -1` when aiming up `_aim_direction.y < -0.25`, `z_index = 1` otherwise) and small gloved grip hand overlays holding the weapon grip/foregrip.

## 2. 360-Degree Proportion & Palette Lock
- Every direction (`down`, `right`, `up`, `left`) and action (`walk`, `idle`, `attack`) for a character MUST share identical vertical bounds (`y=5..63`, `h=58` at 64×64), head/helmet silhouette, sleeve/vest/trouser palette, and planted foot ground line.
- When generating AI sheets via `tools/ai_dev/gen_sheet_2x2.py`, ALWAYS pass a verified character reference (`--ref` or auto-resolved `idle`/`walk` frame) to `tailscale_apis.generate_image(..., ref_path=...)` rather than relying on text-only prompts, and visually inspect all 4 directions side-by-side before installing.

## 3. Walk Cycle Weight & Readability
- Sell 3/4 top-down motion with **1px vertical torso bob**, **oppositional shoulder/arm swing**, **bent-knee/heel-lift silhouettes**, and slightly darker rear feet for depth.
- Avoid rigid whole-block leg shifts on `down`/`up` when artist-posed strides are available; keep footstep dust puffs synced to stride cadence.

## 4. Combat Feel Arc: Anticipation -> Fast Strike -> Follow-Through
- **Player**: Minimal wind-up (1–2 fast frames) for snappy input response, fast 1–2 frame active strike + **melee slash smear arc**, and 2–3 frame recoil/recovery.
- **Enemies**: Longer anticipation telegraph before lunges/spits so players can read and dodge.
- **Micro-Juice**:
  - **HitStop**: Brief 20–30ms micro-freeze on heavy melee/shotgun impacts (`Engine.time_scale` pulse, safe in headless CI).
  - **Ranged Feedback**: Gun kickback, muzzle-flash light pulse, and ejected brass shell particles.
  - **Variable Timing**: Fast active frames (`12+ FPS` on attacks) vs slower idle breathing (`5 FPS`) and walk (`8 FPS`).
