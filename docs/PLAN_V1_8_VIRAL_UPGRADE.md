# Z-Survivor: Outbreak — v1.8 Viral Polish & Synergy Upgrade Plan

**Goal:** Transform `Z-Survivor: Outbreak` (currently `v1.7.1`, feature-complete) from a solid tactical survival game into a high-retention, clip-worthy, shareable viral hit by adding:
1. Rule-breaking synergy perks (replacing flat stat-stick builds)
2. Muted-clip battlefield spectacle (exploding vehicles, ejecting brass shells, multi-kill streaks, boss slow-mo kill-cam)
3. Instant 3-second action hook (zero-friction first deploy + immediate opening skirmish)
4. Social shareability & unlockable run mutators (visual Outbreak Autopsy PNG card + milestone mutator toys)

**Non-Negotiable Guardrails:**
- Preserve all existing `tests/verify_game.gd` and `tests/soak_playtest.tscn` invariants (960×540 HUD/Lobby bounds, zero overlaps, EN/VI localization, portal SDK compliance, 60 FPS WebGL budget).
- Every new gameplay system MUST support both **English and Vietnamese** (`GameData.t(...)`).
- Guard all `Engine.time_scale`, audio, and browser download calls cleanly in headless CI mode (`DisplayServer.get_name() == "headless"`).
- Add `docs/*` to `exclude_filter` in `export_presets.cfg` so plan docs are never packed into `index.pck`.

---

## Phase 1: Rule-Breaking Synergy Perks (`PERKS` System)

Replace flat-stat-only progression with **12 visual, rule-breaking synergy perks** that change how combat, windows, vehicles, fever, and stomps behave.

### 1.1 Data Model (`scripts/game_data.gd`)
- Add `const SYNERGY_PERKS: Array[Dictionary]` with 12 entries (`id`, `name_en`, `name_vi`, `desc_en`, `desc_vi`, `price`, `tag`, `icon_hint`):
  1. `shockwave_stomp` — **Seismic Boot**: Stomping a downed zombie unleashes a `130px` shockwave knocking down nearby zombies + dealing 22 damage.
  2. `incendiary_rounds` — **Dragon's Breath**: Firearms ignite hit zombies (`6 DPS` for `3s` with orange flame particles) and deal `2x` damage to vehicles/barrels.
  3. `corpse_detonation` — **Volatile Blood**: Bleeding or burning zombies explode on death (`95px` radius, `38` damage, chains ignite/bleed).
  4. `arc_alarm` — **Tesla Alarm**: Active car alarms discharge electric arcs (`155px`, `26` damage + stun) every `1.2s` at lured zombies.
  5. `shatter_shrapnel` — **Razor Glass**: Breaking windows or barricades blasts shrapnel (`115px`, `45` damage + heavy knockback + bleed).
  6. `adrenaline_reload` — **Combat Surge**: Stomp or melee kills instantly restore `50%` of the active firearm's magazine and grant `+25%` move speed for `2.5s`.
  7. `ricochet_slugs` — **Ricochet Rounds**: All firearm bullets gain `+1` wall bounce (`bounces_left += 1`).
  8. `barricade_thorns` — **Spiked Planks**: Zombies hitting doors or barricades take `28` reflected splinter damage and bleed.
  9. `fever_mutation` — **Mutant Strain** *(Signature Hook)*: Every `10%` Fever grants `+8%` damage and `+4%` move speed; at `>=50%` Fever, melee attacks knock zombies prone.
  10. `overclocked_gen` — **EMP Overdrive**: Running the Safehouse generator expands floodlight radius `+40%` and pulses a slowing shock ring (`240px`, `-45%` zombie speed) every `2.0s`.
  11. `executioner_boot` — **Vampiric Stomp**: Stomp kills heal `+8 HP`, restore `+25` stamina, and cut panic by `50%`.
  12. `chain_barrel` — **Napalm Fallout**: Explosive barrels and exploding vehicles spawn 3 lingering fire pools (`4.5s` burn zones) on detonation.
- Add run-state tracking on `GameData`:
  - `var active_perks: Array[String] = []` (reset in `start_new_run()`)
  - Helper methods: `has_perk(perk_id: String) -> bool`, `grant_perk(perk_id: String) -> bool`, `get_perk_data(perk_id: String) -> Dictionary`, `get_fever_damage_mult() -> float`, `get_fever_speed_mult() -> float`.
- Keep existing `SHOP_ITEMS` intact so existing tests/balance still work, while mixing unowned `SYNERGY_PERKS` prominently into drafts and the wave shop.

### 1.2 Shop & Draft Integration (`scripts/ui/wave_shop.gd`)
- Update `_open_scavenge_draft()` so at least **1–2 of the 3 draft cards** offer an unowned `SYNERGY_PERK` (highlighted with a gold/violet `SYNERGY` badge and border).
- Update `_roll_offers()` so at least **1 of the 4 shop cards** is always an unowned `SYNERGY_PERK` when available.
- Clicking/purchasing a perk calls `GameData.grant_perk(perk_id)`, spawns feedback, and prevents duplicate offers in the same run.

### 1.3 Gameplay Wiring
- `scripts/player.gd`:
  - `_perform_stomp()`: apply `shockwave_stomp` (AoE knockdown + expanding amber ring), `executioner_boot` (on kill: heal/stamina/panic drop), and `adrenaline_reload` (mag refill + speed buff timer `_adrenaline_timer`).
  - `_swing_melee()`: apply `fever_mutation` (`>=50%` fever knocks zombies prone), `adrenaline_reload` on melee kill, and scale damage/speed by `GameData.get_fever_damage_mult()` / `get_fever_speed_mult()`.
  - `_fire_active_weapon()`: pass `incendiary_rounds` & `ricochet_slugs` flags into spawned `Bullet`.
- `scripts/bullet.gd`:
  - Support `var is_incendiary: bool = false`, apply burn on zombie hit, deal `2x` damage to vehicles/barrels, and increment `bounces_left` when `ricochet_slugs` is active.
- `scripts/zombie.gd`:
  - Add lightweight `burn_timer: float` / `bleed_timer: float` DoT tick (with ember/blood particles).
  - On `_die()`: if `GameData.has_perk("corpse_detonation")` and (`burn_timer > 0.0` or `bleed_timer > 0.0`), trigger a `95px` AoE blast with chain flag (guard recursion with `_detonating_corpse` bool).
  - Add `apply_emp_slow(duration: float)` for `overclocked_gen`.
- `scripts/car_alarm.gd`:
  - When `alarm_active` and `GameData.has_perk("arc_alarm")`, discharge a cyan lightning arc (`Line2D` flash, `0.15s`) to up to 3 zombies within `155px` every `1.2s`.
- `scripts/house_building.gd` & `scripts/door_barricade.gd`:
  - `shatter_shrapnel` on window shatter / barricade destruction.
  - `barricade_thorns` when zombies damage doors/barricades.
  - `overclocked_gen` EMP pulse inside `_update_safehouse_generator()`.

---

## Phase 2: Muted-Clip Battlefield Spectacle & Juice

Make every 5 seconds of combat immediately readable and exciting even with audio muted.

### 2.1 Destructible Explosive Vehicles (`scripts/car_alarm.gd`, `scripts/bullet.gd`, `scripts/arena.gd`)
- Give `CarAlarm` `var hp: float = 120.0`, `var max_hp: float = 120.0`, `var is_burning: bool = false`, `var is_destroyed: bool = false`, `var _burn_fuse: float = 2.5`.
- Add `take_damage(amount: float, from_pos: Vector2 = Vector2.ZERO)` on `CarAlarm`:
  - Bullets hitting `cars` still trigger the alarm AND now call `body.take_damage(...)` (2x if `incendiary_rounds` or explosive).
  - Below `40% HP` (or at `0 HP`), set `is_burning = true` (flickering fire/smoke glow + urgent warning text `"GAS TANK LEAKING!"` / `"RÒ RỈ BÌNH XĂNG!"`) with a `2.2s` fuse (or instant boom on RPG/barrel blast).
  - On detonation (`_explode_vehicle()`):
    - `190px` AoE dealing `145` damage + knockdown to zombies (and triggering nearby barrels/cars for chain reactions!).
    - Spawns charred scorch decal on ground, fiery shockwave ring, screen shake (`9.0`), hitstop (`0.045s`), `SoundFX.play("explosion")`, and `3` napalm pools if `chain_barrel` is active.
    - Darkens car sprite (`Color(0.24, 0.22, 0.22)`), disables alarm/loot trunk cleanly, removes from `decoys`.
- Keep existing `verify_game.gd` car alarm tests passing (bullets triggering alarm still increments `car_alarms_triggered` and joins `decoys`).

### 2.2 Ejecting Brass Shells & Shotgun Hulls (`scripts/player.gd`, `scripts/arena.gd`)
- Add `arena.spawn_shell_casing(pos: Vector2, eject_dir: Vector2, is_shotgun: bool)` using a capped ring buffer (max `36` active casings on ground for 60 FPS WebGL).
- Each casing is a tiny crisp `ColorRect` (`3×2` brass `#FACC15` or `4×2` red hull `#EF4444`) animated via lightweight tween: parabolic pop-out perpendicular to aim direction, spin, single bounce, fade out after `6s`.
- Spawned from `player.gd` on firearm shots (not melee/crossbow/flamer).

### 2.3 Multi-Kill Streak Callouts (`scripts/arena.gd`, `scripts/ui/hud.gd`)
- Track `_kill_streak: int`, `_kill_streak_timer: float` (`2.2s` window), and `GameData.best_kill_streak: int`.
- On zombie kill, increment `_kill_streak` and reset timer. At thresholds (`3`: `TRIPLE KILL`, `5`: `MASSACRE x5`, `8`: `CARNAGE x8`, `12+`: `OUTBREAK BREAKER xN`):
  - Show a punchy, animated streak callout banner in `hud.gd` (non-blocking, below clock / above action, never overlapping HUD bounds) + bonus `+5..+15` scrap.

### 2.4 Boss Slow-Mo Execution Cam (`scripts/arena.gd`, `scripts/zombie.gd`)
- Add `arena.trigger_boss_kill_cam(boss_pos: Vector2)`:
  - Guarded: no-op when `DisplayServer.get_name() == "headless"` or `get_tree().paused`.
  - Sets `Engine.time_scale = 0.28` for `0.55s` real time (using `create_timer(0.55, true, false, true)` — ignore time scale!), zooms `cam.zoom` briefly to `Vector2(1.14, 1.14)` and smoothly tweens back to `Vector2.ONE`, adds white radial flash + screen shake.
  - Guaranteed cleanup in `_exit_tree()`, `_on_victory()`, `_return_to_lobby()`, and `_start_run()` (`Engine.time_scale = 1.0`).

---

## Phase 3: Instant 3-Second Action Hook (Cut First-Launch Friction)

### 3.1 Zero-Friction First Deploy (`scripts/ui/title_lobby.gd`, `scripts/arena.gd`)
- Ensure clicking `DEPLOY` on Title Lobby launches directly into `_start_run()` even when `intro_seen == false` (do NOT block first play with the 3-slide Story Modal).
- Keep the `STORY` / `INTEL CODEX` button on the Lobby top bar and Pause Menu fully functional (and keep `story_modal.show_intro()` working for manual opens and `verify_game.gd`).

### 3.2 Opening 10-Second Ambush (`scripts/arena.gd`)
- In `_start_run()` (when `not _qa_visual_mode` and `DisplayServer.get_name() != "headless"`):
  - Spawn 3 slow walkers (`190px–250px` away along the road toward Safehouse, already investigating the player's starting spot) so the player gets immediate gunplay/shove/stomp action within 3 seconds of clicking Deploy.
  - Display a single crisp 3.5s tactical callout banner: `"PERIMETER BREACHED — CLEAR THE STREET & REACH SAFEHOUSE"` / `"VÀNH ĐAI VỠ — DỌN ĐƯỜNG & VÀO NHÀ AN TOÀN"`.

---

## Phase 4: Social Shareability & Unlockable Run Mutators

### 4.1 Downloadable Visual Outbreak Autopsy Card PNG (`scripts/ui/hud.gd`)
- Add a `SAVE CARD PNG` button next to `COPY RUN CARD` on the End Screen (`end_overlay`, keeping within 960×540 bounds).
- Implement `_export_run_card_png()` using Godot's `Image` API (zero external dependencies):
  - Generates a `640×360` dark ballistic-slate PNG card showing: header (`OUTBREAK REPORT — SURVIVED / OVERRUN`), operator codec portrait, Wave/Day, Kills, Best Streak, Car Alarms, Active Synergy Perks, and Seed/Daily badge.
  - On Web (`OS.has_feature("web")`): encodes PNG bytes to base64 and triggers a clean browser file download (`z-survivor-run-<seed>.png`) via `JavaScriptBridge.eval`.
  - On Desktop/Headless: writes to `user://last_run_card.png` and updates button label to `SAVED!` / `ĐÃ LƯU!`.

### 4.2 Milestone Unlockable Run Mutators (`scripts/game_data.gd`, `scripts/ui/title_lobby.gd`)
- Add `const RUN_MUTATORS: Array[Dictionary]` (3 replayability toys unlocked automatically by persistent career stats, toggleable in Lobby):
  1. `mutant_strain` — **Mutant Strain** *(Unlock: 25 total kills)*: Start with `fever_mutation` perk + 30% starting Fever (`+25% Meta Scrap`).
  2. `volatile_streets` — **Volatile Streets** *(Unlock: 10 containers searched or 1 boss slain)*: Start with `corpse_detonation` perk + extra explosive vehicles (`+30% Meta Scrap`).
  3. `horde_surge` — **Overdrive Horde** *(Unlock: Reach Wave 3)*: `+35%` zombie spawn rate, start with `shockwave_stomp` perk (`+40% Meta Scrap`).
- Add `var active_mutators: Array[String] = []` persisted in `save_game()` / `load_save()` (both `ConfigFile` and `localStorage`).
- Add a compact **MUTATORS** toggle row (or modal button) in `title_lobby.gd` without shifting `op_info_box` height or `deploy_btn` Y position (strictly preserving `verify_game.gd` lines 180–187!).

---

## Phase 5: Verification, Packaging & Release Gate

1. **Export Config (`export_presets.cfg`)**: Add `docs/*` to `exclude_filter`.
2. **Automated Tests (`tests/verify_game.gd`)**: Add explicit assertions covering:
   - All 12 `SYNERGY_PERKS` definitions (EN/VI non-empty), `grant_perk()` / `has_perk()`, and `fever_mutation` multipliers.
   - `shockwave_stomp` AoE knockdown, `corpse_detonation` blast, `arc_alarm` electric damage, and `barricade_thorns` reflection.
   - Destructible explosive `CarAlarm`: taking damage → burning fuse → detonation destroys vehicle, damages nearby zombie, disables alarm.
   - Shell casing spawn cap & multi-kill streak counter + `best_kill_streak`.
   - `RUN_MUTATORS` unlock checks, persistence, and starting-perk application in `start_new_run()`.
   - Visual Outbreak Autopsy PNG generation (`_build_run_card_image()` returns valid `640×360` non-empty `Image`).
   - Boss kill-cam safety (`Engine.time_scale == 1.0` after cleanup).
3. **CI & Soak Verification**:
   - `./scripts/ci.sh` must pass **2 consecutive runs** with zero `SCRIPT ERROR`s.
   - `XDG_DATA_HOME="$(pwd)/.ci_userdata" godot --headless --path . res://tests/soak_playtest.tscn` must exit `0` with `issues=0`.
   - Export Web build + run `python3 tools/ai_dev/qa_visual.py --skip-export --skip-qa` and confirm all 6 screens pass with `0` browser errors.
4. **Docs & Release**:
   - Update `README.md` and `build/storefront/STORE_COPY.md` for `v1.8.0`.
   - Do **NOT** force-push or deploy until reviewed (or commit cleanly on `master` / feature branch as requested).
