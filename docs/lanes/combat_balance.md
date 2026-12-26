# Lane: Combat, Spawns & Systems Balance

**Owner:** Gemini #2 (Combat & Systems Designer via `easy-mcp`)  
**Status:** `READY_FOR_REVIEW`  
**Last Updated:** `2026-12-13`

---

## Rules for Gemini #2

- **Only edit this file (`docs/lanes/combat_balance.md`).** Do not edit `.gd`, `.tscn`, or `docs/NEON_HANDOFF.md` directly so you never collide with Accounts #1, #3, #4, or Antigravity CLI.
- Read any files needed via `easy-mcp` (`scripts/game_data.gd`, `scripts/player.gd`, `scripts/zombie.gd`, `scripts/arena.gd`, `docs/NEON_HANDOFF.md`), cite exact symbol names and file paths, and write concrete, testable proposals below.

---

## Audit Scope Completed (`v2.3.0` / Sprint #8)

Scanned: `scripts/game_data.gd`, `scripts/player.gd`, `scripts/zombie.gd`, `scripts/arena.gd`, `scripts/bullet.gd`, `project.godot`.

---

## Proposals (Written by Gemini #2)

### Priority Index

| ID | Area | Severity | Primary Files |
|---|---|---|---|
| **CB-01** | Zombie wave & danger scaling wiped on spawn | **P0 Blocker** | `scripts/zombie.gd`, `scripts/arena.gd` |
| **CB-02** | Unreloadable `flamer`/`rpg`, empty bought guns, reload-cancel ammo loss, missing `bolts` drops | **P0 Blocker** | `scripts/game_data.gd`, `scripts/player.gd`, `scripts/zombie.gd` |
| **CB-03** | Full-slot weapon crafting/merging unreachable under 2-slot cap | **P0 Blocker** | `scripts/game_data.gd` |
| **CB-04** | Twin-stick gamepad aim desync & 6 input action collisions | **P0 Blocker** | `scripts/player.gd`, `project.godot` |
| **CB-05** | Firearm DPS outliers (`rifle`, `sawed_off`, `crossbow`), unenforced `range`, projectile visual bugs | **P1 High** | `scripts/game_data.gd`, `scripts/player.gd`, `scripts/bullet.gd` |
| **CB-06** | Melee tier/stat scaling, `fire_axe` durability, stealth noise, hitstop spam | **P1 High** | `scripts/player.gd`, `scripts/zombie.gd`, `scripts/game_data.gd` |
| **CB-07** | Sector 7 vs. 9 vs. 12 pacing: dead `threat_pressure`/`loot_bias`/`gold_mult`, Sector 12 hazards | **P1 High** | `scripts/game_data.gd`, `scripts/arena.gd`, `scripts/zombie.gd` |
| **CB-08** | Boss slams undodgeable, missing charge telegraphs, unimplemented Frost/Riot armor | **P1 High** | `scripts/zombie.gd`, `scripts/bullet.gd` |
| **CB-09** | Synergy Perks balance (`fever_mutation`, `executioner_boot`, `adrenaline_reload`, `corpse_detonation`) | **P2 Medium** | `scripts/game_data.gd`, `scripts/player.gd`, `scripts/zombie.gd` |
| **CB-10** | Run Mutators, Safehouse/Meta HP+Armor power creep & Field Medal tiered rewards | **P2 Medium** | `scripts/game_data.gd`, `scripts/player.gd`, `scripts/arena.gd` |

---

### CB-01 — Fix Zombie Wave & Danger Scaling Wipe on Spawn (P0)

**Root Cause:**
- `scripts/arena.gd` calls `z.setup(...)` *before* `world_layer.add_child(z)` in `_spawn_zombie()` (`:3225-3226`), `_spawn_opening_ambush()` (`:1688-1689`), and `_spawn_demo_zombie()` (`:1847-1848`).
- When `add_child(z)` runs, `scripts/zombie.gd:_ready()` (`:130`) calls `_configure_kind()`, overwriting scaled `max_hp`, `hp`, and `speed` back to Wave 1 Recruit defaults. Only `_spawn_house_sleepers()` (`arena.gd:3188-3189`) calls `add_child` first.
- Result: Wave 10 bosses, Endless Wave 15 hordes, and Veteran/Apocalypse (`danger_level` 1–2) have Wave 1 Recruit HP and speed.

**Concrete Changes:**
1. `scripts/zombie.gd`:
   - Track `var _setup_applied: bool = false`, `var _applied_wave: int = 1`, `var _applied_danger: int = 0`.
   - In `_ready()` (`:130`): if `_setup_applied` is `true`, only apply visuals (`_apply_zombie_spriteframes`) and `_shadow_node` scale without resetting `max_hp`/`hp`/`speed`; otherwise call `_configure_kind()`.
   - In `setup(z_kind, wave_num, danger)` (`:138-146`): set `_setup_applied = true`, recalibrate scaling so fixing this bug does not create late-game HP sponges:
     - Regular zombies: `wave_mult = 1.0 + float(wave_num - 1) * 0.16` (was `0.22`), `danger_mult = 1.0 + float(danger) * 0.28` (was `0.35`), `speed_mult = 1.0 + float(danger) * 0.10` (was `0.12`).
     - Bosses (`is_boss == true`): `wave_mult = 1.0 + float(wave_num - 1) * 0.10` (Wave 5 = `1.40x`, Wave 10 = `1.90x`), `danger_mult = 1.0 + float(danger) * 0.25`.
2. `scripts/arena.gd`:
   - Standardize `_spawn_zombie()` (`:3225-3226`) and `_spawn_opening_ambush()` (`:1688-1689`) to `world_layer.add_child(z)` followed by `z.setup(...)`.

**Acceptance Checks:**
- Spawn a `walker` at Wave 5, `danger_level = 1` (Veteran): `max_hp == 30 * 1.64 * 1.28 = 62.98` (not `30.0`), `speed == 78 * 1.10 = 85.8`.
- Spawn `boss` at Wave 10, `danger_level = 0`: `max_hp == 950 * 1.90 = 1805.0` (not `950.0`).
- Spawn `juggernaut_boss` at Wave 10, `danger_level = 0`: `max_hp == 1250 * 1.90 = 2375.0`.

---

### CB-02 — Fix Weapon Ammo Economy, Unreloadable Heavy Guns & Reload-Cancel Loss (P0)

**Root Cause:**
- `scripts/game_data.gd:ammo_type_for_weapon()` (`:1452-1463`) returns `""` for `"flamer"` and `"rpg"`. `scripts/player.gd:_start_reload()` (`:1449`) checks `GameData.ammo_reserve.get("", 0)` -> always `0`, so both guns can never reload.
- `scripts/player.gd:_rebuild_weapon_rig()` (`:840`) initializes any newly acquired firearm (`id != GameData.starting_firearm` and not in `old_slots`) to `ammo = 0`. Buying `flamer`/`rpg` bricks slot 1 immediately; buying `rifle`/`smg` leaves the player with an empty mag mid-fight.
- `scripts/player.gd:select_weapon_slot()` (`:1499-1502`) cancels an active reload by zeroing `reload_timer` and `reload_amount` without refunding `reload_amount` back to `GameData.ammo_reserve[ammo_type]` (ammo is permanently deleted).
- `scripts/zombie.gd:_die()` (`:1584`) only drops `["9mm", "shells", "rifle"]`; `"bolts"` (`crossbow`, `sawblade`) never drop from enemies.

**Concrete Changes:**
1. `scripts/game_data.gd`:
   - In `ammo_type_for_weapon()` (`:1452-1463`): map `"flamer"` -> `"shells"` (or add `"fuel"` with container/shop/kill drops; mapping `"flamer"` -> `"shells"` and `"rpg"` -> `"rifle"` or adding a unified `"heavy"` pool avoids HUD overflow—recommended: map `"flamer"` -> `"shells"` and `"rpg"` -> `"rifle"` at 2 reserve per rocket, OR add `"heavy"` to `ammo_reserve` with `1–2` drops on Bosses/Bloaters/Hardware). Pick one explicit contract; recommended: add `"heavy"` to `ammo_reserve` (`flamer` uses `5` ammo/reload or `shells`, `rpg` uses `"heavy"` with `4` starting reserve on purchase).
2. `scripts/player.gd`:
   - In `_rebuild_weapon_rig()` (`:840`): newly equipped firearms not in `old_slots` start with a full magazine (`mag_size`) instead of `0` (guard against infinite-ammo buy/sell cycling by only granting full mag on `buy_weapon`/`loot_weapon` once per acquisition, not on unrelated `arsenal_updated` refreshes).
   - In `select_weapon_slot()` (`:1499-1502`): before zeroing `slot["reload_amount"]`, refund `GameData.add_ammo(str(slot["ammo_type"]), int(slot["reload_amount"]))`.
3. `scripts/zombie.gd`:
   - In `_die()` (`:1584`): weight ammo drops 60% toward the player's currently equipped firearm's `ammo_type` (including `"bolts"`), and 40% random from `["9mm", "shells", "rifle", "bolts"]` (`bolts` amount: `randi_range(2, 4)`).

**Acceptance Checks:**
- Buy `flamer` and `rpg` from Wave Shop: both start with full magazine (`40` and `2`) and reload cleanly when reserve > 0.
- Start reloading `shotgun` (consumes 6 shells from reserve), press `1` to swap to melee mid-reload: reserve increases by `+6` shells immediately.
- Equip `crossbow` and kill 50 zombies: `"bolts"` pickups drop and refill reserve.

---

### CB-03 — Fix Unreachable Full-Slot Weapon Crafting & Merging (P0)

**Root Cause:**
- `GameData.MAX_WEAPON_SLOTS = 2` (`scripts/game_data.gd:22`), with slot 0 = melee and slot 1 = ranged (`_loadout_slot_for_weapon`, `:1535-1536`).
- Because both slots start filled (`start_new_run`, `:1213-1214`), `craft_random_weapon()` (`:1653-1680`) enters the `equipped_weapons.size() >= MAX_WEAPON_SLOTS` branch, picks an owned weapon to upgrade, and calls `loot_weapon(weapon_id, tier, modifier)` (`:1674`).
- `loot_weapon()` (`:1628-1640`) immediately returns `0` whenever `_loadout_slot_occupied(slot_index)` is `true` — so `craft_random_weapon()` always fails silently at `:1675-1676`! Likewise `can_merge_weapon()` (`:1562-1569`) requires `count >= 2` of the same weapon in `equipped_weapons`, which is impossible under a 1-melee + 1-ranged slot lock.

**Concrete Changes:**
1. `scripts/game_data.gd`:
   - Replace duplicate-in-inventory merge logic with direct **Tier Upgrade** on the equipped slot:
     - In `craft_random_weapon()` (`:1653-1680`): when `equipped_weapons.size() >= MAX_WEAPON_SLOTS`, directly increment `selected["tier"] = owned_tier + 1` and assign `selected["modifier"] = modifier` (if empty or replacing), consume `{"gun_parts": 2 + _merge_parts_cost(owned_tier), "gunpowder": 1}` and `40` scrap, and emit `arsenal_updated` + `gold_updated`.
     - In `can_merge_weapon()` / `merge_weapons()` (`:1562-1590`) and `buy_weapon()` (`:1544-1560`): if buying a weapon matching the currently equipped `weapon_id` and `tier < MAX_WEAPON_TIER` (with `_has_merge_parts(tier)`), upgrade `equipped_weapons[slot_index]["tier"] += 1` instead of overwriting at Tier 1.

**Acceptance Checks:**
- With both slots full (`baton` T1 + `shotgun` T1), 40+ scrap, 2 `gun_parts`, 1 `gunpowder`: `can_craft_weapon()` returns `true` and `craft_random_weapon()` upgrades one slot to Tier 2 with a modifier and deducts cost.
- Buying a duplicate `shotgun` T1 while holding `shotgun` T1 upgrades it to `shotgun` T2.

---

### CB-04 — Twin-Stick Gamepad Combat Ergonomics Overhaul (P0)

**Root Cause:**
1. **Aim-Fire Desync (`scripts/player.gd:1438-1443`):** `_update_flashlight()` (`:275-287`) sets `_gamepad_aim_active = true` and rotates the beam/rig to `_last_stick_aim`, but `_current_aim_direction()` ignores `_gamepad_aim_active` and still shoots toward `get_global_mouse_position()` on desktop (`not OS.has_feature("mobile")`).
2. **Six Simultaneous Input Collisions (`project.godot:34-126`, `scripts/player.gd:904, 927, 1057-1090`):**
   - `dash` (Shove/Stomp) includes `KEY_SHIFT` (`4194325`), `JOY_BUTTON_X` (`2`), and `JOY_AXIS_TRIGGER_LEFT` (`axis: 4`) -> pressing Shift, LT (Sprint), or X (Interact) fires an unintended Shove and burns 20 stamina.
   - `ui_attack` includes `JOY_BUTTON_A` (`0`) and `JOY_BUTTON_RIGHT_SHOULDER` (`10`) -> pressing A fires AND shoves (`ui_accept` at `player.gd:927`); pressing RB throws a Molotov (`_unhandled_input:1078`) AND fires the weapon.
   - `move_up` includes `JOY_BUTTON_DPAD_UP` (`11`) -> pressing D-Pad Up to bandage (`player.gd:1086`) also steps the player upward.
   - `JOY_BUTTON_B` (`1`) is both Barricade hold (`player.gd:1067`) and `ui_cancel` (`project.godot:122`).
3. **Hardcoded Device 0 & Missing Antibiotics Binding (`scripts/player.gd:904`, `:1057-1090`):** `Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT)` breaks on non-zero controller slots; `KEY_H` (Antibiotics) has no gamepad button.
4. **Axial Deadzone Snapping & No Hold-to-Fire (`project.godot:35-84`, `scripts/player.gd:276, 1383`):**
   - `aim_*` uses `deadzone: 0.35` per axis (snapping diagonals onto cardinals) *plus* `stick_aim.length() > 0.25` in code; `move_*` uses `deadzone: 0.5` per axis.
   - `_process_weapons()` (`:1383`) uses `is_action_just_pressed("ui_attack")`, forcing players to tap RT past 0.5 and release 6×/sec for `smg`/`flamer`.

**Concrete Changes:**
1. `scripts/player.gd`:
   - In `_current_aim_direction()` (`:1438-1443`):
     - First check `if _gamepad_aim_active: return _last_stick_aim`.
     - Optional soft aim assist when `_gamepad_aim_active`: within `±7°` of `_last_stick_aim` and within weapon `range`, gently magnetize shot direction toward nearest standing zombie (`lerp` 45% toward target angle).
   - In `_update_flashlight()` (`:275-278`): read `Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down", 0.20)` and activate on `stick_aim.length() > 0.01`; set `_gamepad_aim_active = false` only on mouse movement > `6.0px` (`:1054`, currently `2.0px` which cancels stick aim on tiny table vibration).
   - In `_physics_process()` (`:904, 927`):
     - Replace `Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT) > 0.4` with a proper `sprint` InputMap action (or iterate `Input.get_connected_joypads()` checking `> 0.25`).
     - Change `:927` to `if Input.is_action_just_pressed("dash"):` (remove `or Input.is_action_just_pressed("ui_accept")`).
   - In `_process_weapons()` (`:1383`): change `is_action_just_pressed("ui_attack")` to `is_action_pressed("ui_attack")` (cooldown already gates ROF; add auto-reload trigger when pressing fire on empty mag with reserve > 0).
   - In `_unhandled_input()` (`:1086-1089`): bind `JOY_BUTTON_DPAD_UP` to `use_bandage()`, `JOY_BUTTON_DPAD_DOWN` to `GameData.use_antibiotics()` (parity with `KEY_H`), and free `JOY_BUTTON_RIGHT_STICK` (prevent accidental bandage clicks while aiming right stick!).
2. `project.godot` InputMap Cleanup:
   - `move_*`: set `deadzone: 0.12`, **remove** D-Pad button events (`11, 12, 13, 14`).
   - `aim_*`: set `deadzone: 0.05` (circular deadzone `0.20` handled in `Input.get_vector`).
   - `dash` (Shove/Stomp): keep `KEY_SPACE` (`32`) and `JOY_BUTTON_A` (`0`); **remove** `KEY_SHIFT` (`4194325`), `JOY_BUTTON_X` (`2`), `JOY_AXIS_TRIGGER_LEFT` (`axis: 4`).
   - `ui_attack`: keep `LMB`, `J`, `K`, and `JOY_AXIS_TRIGGER_RIGHT` (`axis: 5`, `deadzone: 0.20`); **remove** `JOY_BUTTON_A` (`0`) and `JOY_BUTTON_RIGHT_SHOULDER` (`10`).
   - Add `sprint` action: `KEY_SHIFT` + `JOY_AXIS_TRIGGER_LEFT` (`axis: 4`, `deadzone: 0.25`).

**Acceptance Checks:**
- Desktop with controller connected and mouse cursor stationary at top-left: push right stick East and hold RT with `smg` -> flashlight, torso, and continuous bullet stream all fire East without tapping RT.
- Hold LT + left stick to sprint: stamina drains smoothly at `18/s` with zero unintended shove.
- Press X near container, RB to throw Molotov, D-Pad Up to bandage, D-Pad Down for antibiotics, A to shove/stomp: zero cross-triggers.

---

### CB-05 — Firearm Balance, Range Enforcement & Projectile Fixes (P1)

**Audit Snapshot (Tier 1 Base Stats in `GameData.WEAPONS`):**

| Weapon | Price | Current Dmg × Pel | CD | Mag / Rel | Burst DPS | Sust. DPS | Pierce | Issues Found |
|---|---:|---|---:|---|---:|---:|---:|---|
| `pistol` | 30 | `24 × 1` | 0.42 | 12 / 1.00 | 57.1 | 47.7 | 1 | Desc claims "high crit", `crit_bonus` missing (`0%`) |
| `smg` | 38 | `13 × 1` | 0.17 | 28 / 1.20 | 76.5 | 61.1 | 1 | `bullet.gd:94` renders cyan `#38BDF8` bullets as sawblades |
| `sawed_off` | 42 | `15 × 7` | 0.85 | 4 / 1.15 | 123.5 | **92.3** | 1 | Strictly dominates `shotgun` (cheaper, +24% DPS); `range: 250` unenforced |
| `shotgun` | 45 | `16 × 5` | 0.84 | 6 / 1.40 | 95.2 | 74.5 | 1 | Outclassed by cheaper `sawed_off` |
| `rifle` | 50 | `30 × 1` | 0.30 | 24 / 1.30 | 100.0 | **84.7** (169.4 w/ pierce) | 2 | Best-in-slot outlier; missing from `player.gd:1677` noise table (`720px` fallback) |
| `flamer` | 52 | `9 × 2` + burn | 0.18 | 40 / 1.50 | 100.0+ | N/A | 4 | Cannot reload (CB-02); flame dies at `0.65s` (~253px) |
| `crossbow` | 62 | `64 × 1` | 0.88 | 1 / 1.60 | 72.7 | **40.0** | 4 | Worst cost/DPS; manual reload every shot; no `bolts` drops |
| `rpg` | 65 | `135 × 1` AoE | 1.45 | 2 / 2.00 | 93.1 | N/A | 1 | Cannot reload (CB-02); no self-damage guard |
| `flare_gun` | 75 | `58` + 56 burn | 0.92 | 2 / 1.60 | 63.0+ | 33.7+ | 1 | `bullet.gd:82` renders RPG rocket sprite instead of `proj_flare.png` |
| `sawblade` | 80 | `56 × 1` | 0.62 | 4 / 1.35 | 90.3 | 58.5 | 4 | Ricochet bounds `±980` (`bullet.gd:176`) don't match `ARENA_PLAYABLE_RECT` |

**Concrete Changes (`scripts/game_data.gd:672-932`, `scripts/player.gd:1676-1740`, `scripts/bullet.gd`):**
1. **Enforce weapon `range` in `scripts/bullet.gd`:** add `var max_range: float = 500.0` and `var _traveled: float = 0.0`; pass `b.max_range = float(wdata["range"])` in `player.gd:1725`; free projectile (or detonate if `is_flare`) once `_traveled >= max_range` (for ricochet weapons, allow `max_range * (1.0 + 0.35 * bounces_used)`).
2. **Numeric Tuning Targets (`GameData.WEAPONS`):**
   - `pistol`: `cooldown: 0.36`, add `"crit_bonus": 0.15` (Sust. `54.1`, crisp sidearm).
   - `smg`: `damage: 14.0`, `cooldown: 0.15`, `mag_size: 30`, `noise_rating: 6` (Burst `93.3`, Sust. `73.7` — top close-mid single-target shredder once hold-to-fire works).
   - `sawed_off`: `price: 38`, `damage: 13.0`, `pellets: 6`, `cooldown: 0.55`, `mag_size: 2`, `reload_time: 1.25`, `range: 220.0`, `spread_deg: 34.0` (double-barrel panic burst: `156` in 0.55s, Sust. `66.4` — distinct from pump shotgun).
   - `shotgun`: `damage: 17.0`, `pellets: 5`, `cooldown: 0.78`, `mag_size: 6`, `reload_time: 1.35`, `range: 310.0` (Burst `109.0`, Sust. `84.6` — clear upgrade over `sawed_off`).
   - `rifle`: `damage: 42.0`, `cooldown: 0.52`, `mag_size: 10`, `reload_time: 1.45`, `pierce: 2`, `"crit_bonus": 0.12`, explicit `gun_noise_radius = 620.0` in `player.gd:1680` (replaces dead `"ak47"`, `"minigun"` keys; Burst `80.8`, Sust. `63.2` single / `126.4` lined-up piercer).
   - `crossbow`: `price: 54`, `damage: 78.0`, `cooldown: 0.55`, `mag_size: 2`, `reload_time: 1.20`, `"crit_bonus": 0.35` (Sust. `67.8` base, `~85.6` with crits + silent pierce-4; worth $54).
   - `flare_gun`: `damage: 66.0`, `cooldown: 0.85`, `mag_size: 3`, `reload_time: 1.45` (strong airdrop utility + Cryo-Boss counter).
3. **Projectile Visual/Bounds Fixes (`scripts/bullet.gd`):**
   - Pass explicit `b.is_sawblade = bool(wdata.get("is_sawblade", false))` from `player.gd:1731`; replace `bounces_left > 0 or bullet_color == Color("#38BDF8")` (`bullet.gd:94, 127, 190`) with `is_sawblade`.
   - Reorder `bullet.gd:82-93` so `if is_flare:` runs *before* `elif explosion_radius > 0.0:`.
   - Replace hardcoded `±980.0` bounce clamp (`bullet.gd:176-183`) with `arena.ARENA_PLAYABLE_RECT` bounds (`[-1756..1756, -1006..806]`).

**Acceptance Checks:**
- Fire `sawed_off` at target 300px away -> pellets expire at 220px.
- Fire `smg` -> tracer sprite renders, not sawblade; fire `flare_gun` -> `proj_flare.png` renders, not rocket.
- Sustained single-target DPS hierarchy at T1: `pistol` (54) < `rifle` (63, pierce 2) < `sawed_off` (66, burst) < `crossbow` (68, silent pierce 4) < `smg` (74) < `shotgun` (85, loud close-range).

---

### CB-06 — Melee Scaling, Stealth Noise & Hitstop Hygiene (P1)

**Root Cause:**
- `scripts/player.gd:_swing_melee()` (`:1742-1792`) ignores weapon `tier` (`pow(1.45, tier - 1)` is only in `_fire_gun`), ignores `run_bonuses["crit_chance"]` (hardcoded `0.12` at `:1767`), ignores `fire_rate_mult` (`:1420`), and ignores `lifesteal`.
- `fire_axe` drains `3.0` durability/swing (`:1418`, breaks in 33 swings vs. 100 for `baton`/`knife`/`machete`) and `18.0` stamina (`:1409`).
- All melee weapons advertise `noise_rating: 0` ("silent"), yet `_swing_melee()` (`:1750`) hardcodes `arena.emit_noise(global_position, 190.0, 2)` — as loud as sprinting!
- `scripts/zombie.gd:take_damage()` (`:1420-1422`) invokes `hit_arena.trigger_hitstop(0.035)` on **every single damage instance**, including burn/bleed DoT ticks, individual shotgun pellets, and rapid SMG hits, causing constant micro-stutter at `Engine.time_scale = 0.08`.

**Concrete Changes:**
1. `scripts/player.gd`:
   - Pass `slot` into `_swing_melee()` and apply `tier_mult = pow(1.35, float(slot["tier"] - 1))`, `crit_chance = clampf(float(GameData.run_bonuses.get("crit_chance", 0.05)) + 0.07, 0.05, 0.85)`, and melee `lifesteal` (`heal(dealt * lifesteal)`).
   - Scale melee cooldown in `_attack_selected_weapon()` (`:1420`): `slot["cd"] = float(wdata["cooldown"]) / clampf(float(GameData.run_bonuses.get("fire_rate_mult", 1.0)), 0.75, 1.75)`.
   - Reduce `fire_axe` durability drain (`:1418`) from `3.0` -> `1.5` (66 swings) and stamina cost (`:1409`) from `18.0` -> `15.0`.
   - Replace hardcoded `190.0` melee noise (`:1750`) with per-weapon stealth radii: `knife: 55.0 (p1)`, `baton: 75.0 (p1)`, `machete: 95.0 (p1)`, `fire_axe: 130.0 (p2)`.
2. `scripts/zombie.gd`:
   - Remove unconditional `hit_arena.trigger_hitstop(0.035)` from `take_damage()` (`:1420-1422`); hitstop is already intentionally triggered by crits/shotguns/heavy melee/stomp/explosions in `player.gd` and `bullet.gd`. Trigger `trigger_hitstop(0.022)` in `zombie.gd` only on `is_crit` or `hp <= 0.0` (kill) with a `0.15s` cooldown guard in `arena.gd:trigger_hitstop()`.

**Acceptance Checks:**
- Upgrade `machete` from T1 to T2: melee swing damage increases by `1.35x` (`34` -> `45.9`).
- Swing `knife` 100px from a wandering zombie: zombie does not enter `INVESTIGATE`.
- Ignite 8 zombies with Molotov: burn ticks deal damage with zero `Engine.time_scale` hitching.

---

### CB-07 — Sector 7 vs. Sector 9 vs. Sector 12 Pacing & Economy (P1)

**Root Cause:**
- `DISTRICTS[*]["threat_pressure"]` (`1.0 / 1.35 / 1.45`) and `DISTRICTS[*]["loot_bias"]` (`scripts/game_data.gd:284-330`) are **never read anywhere in `scripts/`**.
- `scripts/arena.gd:1595, 2954` write `GameData.run_bonuses["gold_mult"] += 0.15` for Sector 4, but `GameData.add_gold()` (`:1319`) only reads `run_bonuses["scrap_mult"]` — Sector 4's `+15% Scrap` bonus is dead.
- **Inverted Sector 12 risk/reward (`game_data.gd:307-330`):** `quarantine_lab` defines higher `threat_pressure` (`1.45` vs. Sector 9's `1.35`) but *lower* `loot_bias` (`scrap: 1.25, planks: 1.2, barrels: 5` vs. Sector 9's `1.35 / 1.5 / 6`), and receives no starting district supply bonus in `arena.gd:1591-1593` (only `industrial_yard` gets `+12 scrap, +2 planks`).
- **One-sided Sector 12 hazards (`arena.gd:2411-2434`):** `_sector12_sludge_spots` only damage zombies (never the player, contradicting `"toxic leaks"`), while `_sector12_frost_spots` only chill the player (`34px`, never slowing zombies).
- **Toxic puddle bleed/fever bug (`zombie.gd:1291`):** Bloater/Spitter acid puddle calls `p.take_damage(6.0)` with default `can_bleed = true`, causing acid pools to inflict Bleeding (22%) and `+22% Fever` (20%) every `0.65s`.
- **Stale scavenge UI text (`arena.gd:2057`):** Announces `SCAVENGE & REGROUP (15s)` even when `_get_scavenge_duration()` returns `18–23s`.

**Concrete Changes:**
1. `scripts/game_data.gd`:
   - In `DISTRICTS["quarantine_lab"]` (`:329-330`): update `loot_bias` to `{"scrap": 1.45, "planks": 1.25, "barrels": 5, "meds": 1.5}`.
   - In `add_gold()` (`:1318-1320`): multiply by `float(get_district_data()["loot_bias"].get("scrap", 1.0))` and `float(run_bonuses.get("gold_mult", 1.0))` (or unify `gold_mult` into `scrap_mult` in `arena.gd:1595, 2954`).
2. `scripts/arena.gd`:
   - Wire `threat_pressure` into horde spawn cadence (`:2479`): `var dist_threat := lerpf(1.0, float(GameData.get_district_data().get("threat_pressure", 1.0)), 0.55)` dividing `spawn_timer`, and raise `MAX_ACTIVE_ZOMBIES` dynamically: Sector 7 = `38`, Sector 9 = `44`, Sector 12 = `40`.
   - In `_start_run()` (`:1591-1593`): add `elif GameData.selected_district == "quarantine_lab": GameData.run_gold += 15; GameData.add_antibiotics(1); GameData.add_craft_material("med_chemicals", 1)`.
   - Differentiate `_spawn_zombie()` weights (`:3202-3213`) at Wave 4+:
     - **Sector 7 (Balanced):** `breacher 10%`, `screamer 12%`, `bloater 18%`, `spitter 14%`, `runner 20%`, `walker 26%`.
     - **Sector 9 (Siege/Heavy):** `breacher 22%`, `screamer 16%`, `bloater 18%`, `spitter 8%`, `runner 16%`, `walker 20%`.
     - **Sector 12 (Cryo Bio-Hazard):** `breacher 8%`, `screamer 12%`, `bloater 20%`, `spitter 24%`, `runner 22%`, `walker 14%`.
   - Rework Sector 12 hazards (`:2411-2434`):
     - `_sector12_sludge_spots` (radius `44px`): `6.0 dmg / 0.6s` to non-boss/non-bloater zombies; `3.0 dmg / 0.75s` (`can_bleed = false`) + `+4%` fever (halved for Medic) to player.
     - `_sector12_frost_spots` (radius `44px`): `apply_cryo_chill(0.9)` to non-Pyro player AND `apply_emp_slow(0.6)` (repurposed as `-25%` frost slow) to non-`cryo_boss` zombies so players can kite hordes across cryo vents.
   - Fix `:2057` banner text to interpolate `int(round(phase_time_left))` instead of literal `15s`.
3. `scripts/zombie.gd`:
   - In `_spawn_toxic_puddle()` (`:1291`): pass `p.take_damage(6.0, false)` so acid puddles cannot proc melee bleed/fever rolls.

**Acceptance Checks:**
- Enter Sector 4 gate: next zombie kill awards `round(gold * 1.15)` scrap (verify in HUD).
- Play Wave 5 in Sector 7 vs. Sector 9 vs. Sector 12: Sector 9 spawns noticeably more Breachers & Screamers; Sector 12 pays `1.45x` scrap, spawns more Spitters/Runners, and sludge damages both player (without bleed) and zombies.

---

### CB-08 — Boss Fight Tuning, Telegraphs & Advertised Armor Mechanics (P1)

**Root Cause:**
- **Mathematically undodgeable slams (`scripts/zombie.gd:1323, 1366-1387`):** Every boss uses `dur = 0.68s` windup regardless of radius. At base walk speed (`155 px/s`), a player covers only `105px` in `0.68s` (`153px` sprinting). `juggernaut_boss` (`180px` radius, `48 dmg`) and `cryo_boss` (`165px` radius, `37.8 dmg` + `2.4s` chill dropping walk speed to `105 px/s`) trap players in unavoidable slam chains.
- **Zero charge telegraph (`:1370-1387`):** Bosses snap immediately into `speed * 2.7` (`265 px/s` for Cryo, `281 px/s` for Alpha) with no windup or lane indicator.
- **Night 1 `alpha` spike (`:1383`):** Uses `30.0` slam damage — identical to Wave 10 Sector 7 `boss` (`Bio-Titan`), punishing Day 1 (100 HP, 0 armor) disproportionately.
- **Missing advertised armor/weakness (`INTEL #07`, `BESTIARY_DATA`):** `cryo_boss` lacks Frost Armor pellet reduction; `breacher` lacks SWAT riot plating mitigation.

**Concrete Changes (`scripts/zombie.gd`):**
1. **Per-Boss Slam & Cooldown Matrix (`_process_boss_attacks`, `_trigger_boss_slam`):**

| Boss | Trigger Dist | Slam Radius | Windup `dur` | Slam Dmg | Boss CD | Special / Phase 2 (`hp <= 50%`) |
|---|---:|---:|---:|---:|---:|---|
| `alpha` (Night 1) | `< 130px` | `115px` | `0.72s` | `20.0` | `4.0s` | Charge `2.25x` speed (0.50s) |
| `boss` (Bio-Titan, S7) | `< 150px` | `140px` | `0.80s` | `32.0` | `3.5s` | Phase 2: slam spawns 2 toxic puddles + CD `3.0s` |
| `juggernaut_boss` (S9) | `< 175px` | `165px` | `0.95s` | `42.0` | `3.8s` | Smashes barricades; Phase 2: `-20%` damage from `pierce <= 1` |
| `cryo_boss` (S12) | `< 160px` | `150px` | `0.86s` | `34.0` | `3.6s` | Chill `1.8s` (`0.74x` speed in `player.gd:931`, down from `0.68x` / `2.4s`) |

2. **Add `0.45s` Charge Telegraph (`scripts/zombie.gd`):**
   - Add `var _boss_charge_windup: float = 0.0`. Before launching charge (`speed * 2.45`), lock `_boss_charge_dir`, pause boss velocity for `0.45s`, and render a fading `Line2D` lane warning (`width = 24px`, length `260px`) in boss accent color.
3. **Implement Advertised Armor Mechanics (`scripts/zombie.gd:take_damage`, `scripts/bullet.gd`):**
   - Pass optional `pierce_level: int = 1` or `is_explosive: bool = false` (or `damage_tags`) into `take_damage()`:
     - `cryo_boss`: while `burn_timer <= 0.0`, non-crit, non-explosive hits take `0.70x` damage (spawn `"FROST ARMOR"` callout on 1.2s throttle); while `burn_timer > 0.0`, Frost Armor cracks -> `1.25x` damage taken (plus existing `1.75x` burn DPS).
     - `breacher`: non-crit, non-explosive projectile hits with `pierce <= 1` take `0.75x` damage (rewarding `rifle`, `crossbow`, `sawblade`, `flamer`, `nail_bomb`, and melee crits).

**Acceptance Checks:**
- Stand 40px from `juggernaut_boss` at 0 stamina (walk only) when slam telegraph begins -> player walking directly outward escapes `165px` radius before `0.95s` impact (`40 + 155 * 0.95 = 187px > 165px`).
- Hit `cryo_boss` with unignited `shotgun` -> deals `0.70x`; ignite with Molotov/`incendiary_rounds` -> deals `1.25x` + `"MELT!"`.
- Boss charge visibly displays 0.45s lane telegraph before lunging.

---

### CB-09 — Synergy Perks Rebalance (P2)

**Root Cause:**
- `fever_mutation` (`game_data.gd:1886-1895`, `player.gd:942-944`): grants up to `+80% DMG / +40% Speed` at 100% fever, while fever drain is only `1.2 HP/s` and clamps at `1.0 HP` (non-lethal). Easily offset by any heal/lifesteal.
- `executioner_boot` + `shockwave_stomp` (`player.gd:2056-2080`): stomp costs `14` stamina, kills restore `+25` stamina + `+8` HP + `-50%` panic, and `shockwave_stomp` knocks down everything within `130px` -> infinite self-sustaining AoE stomp loop.
- `adrenaline_reload` (`player.gd:1951-1960`): creates `50%` magazine ammo out of thin air without touching `ammo_reserve`, breaking ammo scarcity for `rpg`/`shotgun`/`rifle`.
- `corpse_detonation` (`zombie.gd:1483-1517`): flat `38.0` doesn't scale with `damage_mult`, passes `is_crit = true` inaccurately, and `_detonating_corpse` blocks same-frame chain detonations.
- Defensive perks (`barricade_thorns`, `shatter_shrapnel`) underperform late-game once Breachers/Juggernaut shred doors in 1–2 hits.

**Concrete Changes:**
1. `fever_mutation` (`scripts/game_data.gd:1886-1895`, `scripts/player.gd:942-944, 2190`):
   - Cap scaling at `+5% DMG` and `+2.5% Speed` per 10% Fever (max `+50% DMG / +25% Speed`).
   - At `fever_level >= 75.0`: increase drain from `1.2 HP/s` to `2.5 HP/s` and take `+15%` incoming hit damage (true high-risk glass cannon).
2. `executioner_boot` & `shockwave_stomp` (`scripts/player.gd:2056-2080`):
   - `executioner_boot`: `+6 HP`, `+16 stamina` (was `+8 / +25`) with a `1.5s` internal cooldown (`_vamp_stomp_cd`).
   - `shockwave_stomp`: radius `115px` (was `130px`), cap knockdown propagation to the `3` nearest standing zombies.
3. `adrenaline_reload` (`scripts/player.gd:1951-1960`):
   - Pull refilled rounds from `GameData.ammo_reserve` first; if reserve is empty, conjure at most `25%` mag (min `1` round, capped at `1` for `rpg`/`flare_gun`).
4. `corpse_detonation` (`scripts/zombie.gd:1483-1517`):
   - Scale blast damage to `32.0 * float(GameData.run_bonuses.get("damage_mult", 1.0))` with `is_crit = false`.
   - Allow up to 1 cascaded chain depth via `call_deferred` (`0.08s` timer, max 4 chain bursts/sec) so burning packs visibly chain-pop without recursion blowups.
5. Defensive Perks (`scripts/game_data.gd:951, 954` + house/barricade handlers):
   - `barricade_thorns`: raise reflected damage `28` -> `36` and bleed `8 DPS` for 4s (bypasses Breacher plating).
   - `shatter_shrapnel`: refund `+1 wood_plank` (50% chance) when a barricaded window/door breaks.

**Acceptance Checks:**
- At 100% Fever with `fever_mutation`: damage multiplier is `1.50x`, speed multiplier is `1.25x`, incoming hits deal `1.15x`.
- Stomping 6 clustered zombies with `shockwave_stomp` + `executioner_boot` knocks down at most 3 neighbors and triggers Vamp heal at most once per `1.5s`.

---

### CB-10 — Run Mutators, Meta/Safehouse Power Creep & Field Medal Rewards (P2)

**Root Cause:**
1. **Mutators are net buffs (`scripts/game_data.gd:961-966, 1244-1254`):** All 4 mutators grant a free `$48–$56` Synergy Perk on Wave 1 AND `+25%` to `+45%` Meta Scrap. Stacking all 4 starts the player with 4 top-tier Synergy Perks + `+140%` Meta Scrap while `volatile_streets` (extra explosive cars) and `mutant_strain` (`30%` fever buff) actively make Day 1–5 *easier*.
2. **Day 1–10 Meta HP/Armor Trivialization (`scripts/game_data.gd:171-179, 1233-1234, 1794-1829`, `scripts/player.gd:2189-2190`):**
   - Maxed `meta_upgrades["hp"]` (`+100`) + `field_vest` (`+40`) + SWAT (`+25`) = `265 HP` + `6` flat Armor on Day 1. Walkers (`10 dmg`) deal `4 dmg/hit` (67 hits to die).
   - Every `"hp"` shop/gear pickup (`Combat Rations`, `$32`) calls `p.heal(999.0)` — an instant full heal for 265+ HP.
3. **Flat Field Medal Rewards (`scripts/game_data.gd:968-979, 1379-1407`):** All 10 medals pay a flat `20` Meta Scrap regardless of difficulty (`first_blood` 25 kills == `endless_legend` Wave 15 == `cryo_hunter`), and `mutator_veteran` unlocks at just `current_wave >= 3` with 1 mutator.

**Concrete Changes:**
1. **Run Mutators (`scripts/game_data.gd:961-966, 1244-1254, 1922-1930`, `scripts/arena.gd`):**
   - Add genuine risk to each mutator and cap stacked bonus at `2.25x` (`+125%`):
     - `mutant_strain` (`+25%` Scrap): Start at `45%` Fever + `fever_mutation` perk, but fever rises `+8%` at every nightfall and antibiotics reduce fever by `-50%` (instead of `100%`).
     - `volatile_streets` (`+30%` Scrap): Extra explosive cars + `corpse_detonation` perk, **but** all zombie contact/acid/explosion damage to player is `+20%`.
     - `horde_surge` (`+35%` Scrap): `+35%` spawn rate + `MAX_ACTIVE_ZOMBIES +8`; replace free `shockwave_stomp` with `+15%` stamina regen (keep perk earned in-run).
     - `cryo_blackout` (`+40%` Scrap): `100%` blackout chance on Wave 2+ (`1.45x` duration) + `-10%` player speed during blackouts; replace free `incendiary_rounds` with `+1` starting Molotov charge.
2. **Meta/Safehouse HP, Armor & Ration Caps (`scripts/game_data.gd`, `scripts/player.gd`):**
   - `meta_upgrades["hp"]`: `+10 HP/rank` (max `+50`, was `+20/rank` = `+100`).
   - `SAFEHOUSE_UPGRADES["field_vest"]`: `max_rank: 3`, `+8 HP/rank` (max `+24`, was `max_rank: 4` = `+40`). Max Day 1 SWAT HP becomes `199` (down from `265`).
   - `player.gd:2190`: cap flat armor mitigation at `50%` of raw hit -> `var final_dmg := maxf(amount * 0.50, amount - float(armor))`.
   - `game_data.gd:1798, 1829` (`apply_gear_item` / `apply_shop_item` `"hp"`): replace `p.heal(999.0)` with `p.heal(45.0)` (update `Combat Rations` description to `"+20 Max HP & Heal 45 HP"`).
3. **Field Medals Tiered Rewards (`scripts/game_data.gd:968-979, 1392`):**

| Medal ID | Tier | Current Reward | Proposed Reward | Threshold Adjustment |
|---|---|---:|---:|---|
| `first_blood`, `barricade_eng` | Bronze | 20 | **15** | Keep (25 kills / 10 barricades) |
| `streak_breaker`, `squad_savior` | Silver | 20 | **30** | Keep (12x streak / rescue all 3) |
| `mutator_veteran` | Silver | 20 | **35** | Raise from `wave >= 3` -> **`wave >= 5` with `>= 1` mutator** (or `wave >= 4` with `>= 2`) |
| `titan_slayer` (S7 Boss) | Gold | 20 | **45** | Keep |
| `dawn_survivor` (Night 10) | Gold | 20 | **50** | Keep |
| `juggernaut_breaker` (S9 Boss) | Gold | 20 | **55** | Keep |
| `cryo_hunter` (S12 Boss) | Gold | 20 | **60** | Keep |
| `endless_legend` (Wave 15) | Platinum | 20 | **75** | Keep |

*(Total medal economy shifts from 200 flat Scrap to 395 back-loaded Scrap, preventing Day 1 Safehouse max-out while strongly rewarding Sector 9, Sector 12, and Endless mastery.)*

**Acceptance Checks:**
- Toggle all 4 mutators: `get_mutator_meta_scrap_mult()` returns `2.25` (capped), `active_perks` grants at most 2 starting perks (`fever_mutation`, `corpse_detonation`), and zombie damage is `1.20x`.
- With `armor_bonus = 6`, a `10 dmg` Walker deals `5.0 dmg` (not `4.0` or `1.0`).
- Buying `Combat Rations` at `20 / 120 HP` raises max HP to `140` and heals `+45` (adjusted by `heal_mult`), not full `140`.
- `mutator_veteran` does not pop on Wave 3; unlocks upon reaching Wave 5 with an active non-daily mutator and awards `35` Meta Scrap.
