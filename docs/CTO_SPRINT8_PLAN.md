# CTO Execution Order — Unified `v2.4.0` Build (P0 Fixes + Sprint #8 + UI/L10n/QA)

**PM / CEO / CTO:** Antigravity CLI  
**Status:** `SHIPPED_LIVE` (`93d34d4` — Unified `v2.4.0` Release Batch #5 deployed to HTML5 `#2694301`, Linux `#2694303`, Windows `#2694305` & CrazyGames/Poki/Web ZIPs)  
**Target Build:** `v2.4.0` (Folds Sprint #7 + Sprint #8 + `#2/#3/#4` P0/P1 blockers before Release Batch #5 multi-platform launch)  
**Date:** `2026-12-13`

---

## Executive Decision (Why We Held Live Deploy & Run 4 Workers Now)

1. Neon approved Sprint #7 (`v2.3.0`) at `11:40`, **before** Lanes `#2` (`combat_balance.md`), `#3` (`ui_l10n.md`), and `#4` (`qa_storefront.md`) finished their deep audits.
2. Those audits caught **verified live P0 blockers inside the current tree**:
   - **Twin-stick gamepad firing broken (`player.gd:1438`):** `_current_aim_direction()` still aims bullets toward the stationary mouse cursor even when `_gamepad_aim_active == true`.
   - **Controller buttons collide (`project.godot:86-125`, `hud.gd:2317`):** `JOY_BUTTON_B` & `JOY_BUTTON_BACK` hit `ui_cancel` in `HUD._unhandled_input` BEFORE gameplay (pausing instead of Barricading / toggling Radar); `X` & `LT` trigger `dash` (Shove); `RB` & `A` trigger `ui_attack`; `DPAD_UP` walks upward while healing.
   - **Wave & danger scaling wiped on spawn (`zombie.gd:130`, `arena.gd`):** `setup()` runs before `add_child()`, so `_ready()` -> `_configure_kind()` resets late-wave/boss/Veteran/Apocalypse HP & speed back to Wave 1 Recruit.
   - **Broken weapon/craft paths (`game_data.gd`):** `flamer`/`rpg` return `""` ammo; newly bought firearms spawn empty; mid-reload swap deletes reserve ammo; `craft_random_weapon()` silently fails when both slots are occupied.
   - **`960×540` UI blockers (`wave_shop.gd`, `hud.gd`):** `craft_panel` clips `~20px` off the bottom; combined debuffs blow `bars_vb` rightward into the wave clock; `_medal_toast_panel` (`y=84`) collides with `_streak_panel` (`y=84`) & `boss_panel` (`y=46..96`); VI toast says `[MEDAL] ... PHE TRAI`.
3. Rather than shipping known P0s live, all **4 Gemini accounts** will patch their disjoint file sets in parallel right now, then **Antigravity CLI (CTO)** runs integration, `./scripts/ci.sh`, `soak_playtest.tscn`, `export_web.sh`, Modal visual QA (`10` PNGs), direct visual inspection, and live multi-platform deployment!

---

## 1. Strict File Ownership Matrix (ZERO OVERLAPS)

> **CRITICAL RULE FOR ALL 4 GEMINI ACCOUNTS:** Only read across the repo; **ONLY modify the files explicitly listed under your Account below.** Never run shell/git commands (`Shell = OFF`), never modify `docs/NEON_HANDOFF.md` or another worker's files, and always annotate types explicitly in Godot 4.3 (`var x: Type = ...` instead of `:=` on untyped `Dictionary.get()` or `Node` lookups!).

| Worker | Role | Strictly Owned Files (ONLY edit these) | Done Signal |
| --- | --- | --- | --- |
| **Gemini #1** | Enemies, Projectiles & Arena World | `scripts/zombie.gd`, `scripts/bullet.gd`, `scripts/arena.gd`, `scripts/pickup.gd` | Report back to user + leave `docs/lanes/combat_balance.md` or chat summary |
| **Gemini #2** | Player, InputMap, Core Data & Buildings | `project.godot`, `scripts/player.gd`, `scripts/game_data.gd`, `scripts/house_building.gd`, `scripts/door_barricade.gd`, `scripts/searchable_container.gd`, `scripts/survivor_rescue.gd` | Report back in chat when all 7 files pass review |
| **Gemini #3** | UI Contrast, `960×540` Layout & EN/VI L10n | `scripts/ui_theme.gd`, `scripts/ui/hud.gd`, `scripts/ui/wave_shop.gd`, `scripts/ui/dawn_dilemma_modal.gd`, `scripts/ui/title_lobby.gd`, `scripts/ui/story_modal.gd` | Set `docs/lanes/ui_l10n.md` checklist / report in chat |
| **Gemini #4** | Verification Suite, Soak Audit & Storefront Prep | `tests/verify_game.gd`, `tests/soak_playtest.gd`, `build/storefront/STORE_COPY.md`, `build/storefront/PORTAL_SUBMISSION_PACK.md` | Set `docs/lanes/qa_storefront.md` status or report in chat |
| **Antigravity CLI** | **CTO / Integrator / QA / Release** | Merges any signature mismatches, runs `ci.sh`, `soak_playtest.tscn`, `export_web.sh`, `qa_visual.sh`, inspects PNGs, commits & deploys | `Status: READY_FOR_NEON_REVIEW` / Live Deploy |

---

## 2. Locked Cross-File Contracts (Read Before Coding!)

All 4 workers MUST match these exact constants, method names, and signatures:

1. **Version & Branding:**
   - `GameData.GAME_VERSION = "2.4.0"` (`scripts/game_data.gd`).
2. **InputMode & World Prompt Helper (`scripts/game_data.gd` owned by #2; read by #1 & #3):**
   - `GameData.active_input_mode: String = "kbm"` (`"kbm" | "gamepad" | "touch"`), `signal input_mode_changed(mode: String)`, `func set_input_mode(mode: String) -> void`.
   - `func prompt_key(action_name: String) -> String` (supports `"interact"` -> `"F"`/`"X"`, `"barricade"` -> `"B"`, `"reload"` -> `"R"`/`"Y"`, `"heal"` -> `"Q"`/`"R3"`, `"tool"` -> `"E"`/`"RB"`, `"map"` -> `"M"`/`"BACK"`). `#1`/`#3` may safely check `GameData.has_method("prompt_key")`.
3. **Ammo Types (`scripts/game_data.gd` #2, `scripts/player.gd` #2, `scripts/zombie.gd` #1, `scripts/pickup.gd` #1):**
   - `ammo_reserve` keys: `"9mm"`, `"shells"`, `"rifle"`, `"bolts"`, `"heavy"` (`rpg` -> `"heavy"`, `flamer` -> `"shells"`, `crossbow`/`sawblade` -> `"bolts"`).
   - Map `flamer` in `WEAPONS`: `ammo_type` `"shells"`, `mag_size: 20`, `damage: 14.0`, `cooldown: 0.20`. `rpg`: `ammo_type` `"heavy"`, `mag_size: 2`; buying/looting `rpg` grants full mag + `+4` `"heavy"` reserve.
4. **Zombie `take_damage` & `Bullet` Properties (`#1` + `#2`):**
   - `Zombie.take_damage(amount: float, from_pos: Vector2 = Vector2.ZERO, is_crit: bool = false, knockback_force: float = 140.0, pierce_level: int = 1, is_explosive: bool = false) -> void` (all trailing params optional with defaults!).
   - `Bullet` vars (`bullet.gd` #1, set by `player.gd:_fire_gun` #2): `var max_range: float = 500.0`, `var is_sawblade: bool = false`.
   - `Arena.trigger_hitstop(duration: float = 0.028) -> void` adds internal `0.15s` cooldown guard (`_hitstop_cd`).
5. **Cryo Debuff Localization & `verify_game.gd` Strings (`#2`, `#3`, `#4`):**
   - `_emit_cryo_chill_if_changed(force: bool = false) -> void` takes `bool` (Worker #4 updates any `0.0` arg in `tests/verify_game.gd` to `true`).
   - `Cryo-Chill` debuff duration `1.8s` (`player.gd:931` slow factor `0.74x` from `0.68x` per `CB-08`), HUD label strings:
     - EN: `"CHILLED (-26% SPD)"` (or `"[*] CHILLED (-26% SPD)"` when alone)
     - VI: `"LẠNH CÓNG (-26% TỐC)"` (or `"[*] LẠNH CÓNG (-26% TỐC)"` when alone)
     *(All workers `#1`, `#2`, `#3`, `#4` match **`-26%`** & **`LẠNH CÓNG`** cleanly!)*
   - Standardize Medal VI name across HUD toast, Pause button & Codex to **`HUY CHƯƠNG`** (`"[HUY CHƯƠNG] %s  (+%d PHẾ TRẠI)"`, `"HỒ SƠ & HUY CHƯƠNG (%d/%d)"`) and Synergy Perks VI to **`CỘNG HƯỞNG`**.
6. **Balance & Medal Economy Constants (`#2` sets in `game_data.gd` & `player.gd`; `#4` asserts in `verify_game.gd`):**
   - `meta_upgrades["hp"]`: `+10 HP/rank` (max 5 = `+50`); `SAFEHOUSE_UPGRADES["field_vest"]`: `max_rank: 3`, `+8 HP/rank` (`+24` at rank 3); flat armor mitigated cleanly (`maxf(amount * 0.50, amount - float(armor))`); `"hp"` gear/shop item (`Combat Rations`) heals `+45.0` (not `999.0`).
   - `FIELD_MEDALS` rewards: `first_blood: 15`, `barricade_eng: 15`, `streak_breaker: 30`, `squad_savior: 30`, `mutator_veteran: 35` (threshold **`current_wave >= 5`**, non-daily, `!active_mutators.is_empty()`), `titan_slayer: 45`, `dawn_survivor: 50`, `juggernaut_breaker: 55`, `cryo_hunter: 60`, `endless_legend: 75`.

---

## 3. Worker Assignments (Detailed Checklist)

### Gemini #1 — Enemies, Bosses, Projectiles & Arena World
**Edit ONLY:** `scripts/zombie.gd`, `scripts/bullet.gd`, `scripts/arena.gd`, `scripts/pickup.gd`.
- `scripts/zombie.gd`:
  - **CB-01:** Add `var _setup_applied: bool = false`. Guard `_ready()` (`_configure_kind()` only runs if `not _setup_applied`), set `_setup_applied = true` in `setup()`, and apply calibrated wave/danger scaling (`wave_mult = 1.0 + (wave-1)*0.16`, bosses `0.10`, `danger_mult = 1.0 + danger*0.28`, bosses `0.25`, `speed *= 1.0 + danger*0.10`).
  - **CB-08:** Extend `take_damage(amount, from_pos, is_crit, knockback_force, pierce_level = 1, is_explosive = false)`. Apply `cryo_boss` Frost Armor (`0.70x` unignited non-crit/non-explosive with throttled `"FROST ARMOR"` callout; `1.25x` while burning + `1.75x` burn DPS), `breacher` plating (`0.75x` when `pierce_level <= 1` and not crit/explosive), and Juggernaut Phase 2 (`<= 50% HP`: `-20%` from `pierce_level <= 1`). Implement per-boss slam matrix (`alpha`: 115px/0.72s/20dmg/4.0s; `boss`: 140px/0.80s/32dmg/3.5s + phase2 toxic puddles; `juggernaut_boss`: 165px/0.95s/42dmg/3.8s; `cryo_boss`: 150px/0.86s/34dmg/3.6s & `apply_cryo_chill(1.8)`). Add `0.45s` `_boss_charge_windup` lane `Line2D` telegraph before boss charge.
  - **CB-07 / CB-06 / CB-02 / CB-09:** Acid puddles call `p.take_damage(6.0, false)`; remove unconditional `trigger_hitstop` from every `take_damage` tick (only on `is_crit` or `hp <= 0`); weight `_die()` ammo drops (60% player's active firearm ammo type incl. `"bolts"` / `"heavy"`, 40% mixed); scale `corpse_detonation` (`32.0 * damage_mult`, `is_crit = false`, capped 1-hop deferred chain).
- `scripts/bullet.gd`:
  - **CB-05:** Add `var max_range: float = 500.0`, `var is_sawblade: bool = false`, `var _traveled: float = 0.0`, `var _bounces_used: int = 0`. Track `_traveled += previous_position.distance_to(next_position)` and free (or `_detonate_flare()` if flare) past `max_range * (1.0 + 0.35 * _bounces_used)`. Put `if is_flare:` BEFORE `elif explosion_radius > 0.0:` in sprite/draw selection, use `is_sawblade` instead of `bounces_left > 0 or bullet_color == Color("#38BDF8")`, replace hardcoded `±980.0` bounds with `ARENA_PLAYABLE_RECT`, and pass `pierce`, `(explosion_radius > 0.0)` into `body.take_damage(...)`.
- `scripts/arena.gd`:
  - **CB-01 / CB-06 / CB-07 / Sprint #8:** Standardize `world_layer.add_child(z)` BEFORE `z.setup(...)` in `_spawn_zombie()` and `_spawn_opening_ambush()`. Add `0.15s` cooldown guard (`_hitstop_cd`) in `trigger_hitstop()`. Unify Sector 4 `gold_mult` into `scrap_mult`, wire District `threat_pressure` + dynamic `MAX_ACTIVE_ZOMBIES` (`38/44/40`) + per-district Wave 4+ weights + Sector 12 starting supplies (`+15 scrap`, `+1 antibiotics`, `+1 med_chemicals`), make Sector 12 hazards two-sided (`_sector12_sludge_spots` hurts both non-boss zombies & non-bleeding player `+4%` fever; `_sector12_frost_spots` chills non-Pyro player `0.9s` & `apply_emp_slow(0.6)` on non-cryo zombies), fix scavenge banner `phase_time_left` text, call `GameData.check_field_medals()` immediately whenever `GameData.current_wave` increments on wave start / endless wave transition, and boost Sector 12 Cryo slam shockwave ring contrast (`#67E8F9`, alpha `0.92`, width `2.6px` + brighter inner ring flash).
- `scripts/pickup.gd`:
  - Allow `JOY_BUTTON_X` alongside `KEY_F` for swapping ground weapons cleanly, using `GameData.prompt_key("interact")` if available.

### Gemini #2 — Player, InputMap, Core Data & World Prompts
**Edit ONLY:** `project.godot`, `scripts/player.gd`, `scripts/game_data.gd`, `scripts/house_building.gd`, `scripts/door_barricade.gd`, `scripts/searchable_container.gd`, `scripts/survivor_rescue.gd`.
- `project.godot`:
  - **CB-04:** Clean InputMap collisions: `move_*` `deadzone: 0.12` (remove D-Pad `11..14`); `aim_*` `deadzone: 0.05`; `dash` = `KEY_SPACE` + `JOY_BUTTON_A(0)` only (remove `KEY_SHIFT`, `JOY_BUTTON_X(2)`, `JOY_AXIS_TRIGGER_LEFT`); `ui_attack` = LMB/`J`/`K` + `JOY_AXIS_TRIGGER_RIGHT(5)` only (remove `JOY_BUTTON_A(0)` and `JOY_BUTTON_RIGHT_SHOULDER(10)`); `ui_cancel` = `KEY_ESCAPE` only (remove `JOY_BUTTON_B(1)`, `JOY_BUTTON_BACK(4)`, `JOY_BUTTON_START(6)` so `B`/`Back`/`Start` go straight to gameplay/modals); add `sprint` (`KEY_SHIFT` + `JOY_AXIS_TRIGGER_LEFT(4)`, `deadzone: 0.25`).
- `scripts/player.gd`:
  - **CB-04 / CB-02 / CB-06 / CB-08 / CB-09:**
    - Update `GameData.set_input_mode("gamepad" | "kbm")` cleanly on joypad buttons/axes (`> 0.30`) vs key/mouse (`relative.length() > 6.0` for `_gamepad_aim_active = false`).
    - Fix `_current_aim_direction()` to return `_last_stick_aim` when `_gamepad_aim_active` (with optional ±7° soft magnet aim assist within weapon range toward nearest standing zombie). Use `Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down", 0.20)` in `_update_flashlight()`.
    - Use `Input.is_action_pressed("sprint")` or check all `Input.get_connected_joypads()` for `LT > 0.25` (**Sprint #8 T1**); remove `ui_accept` from `trigger_shove()` (`:927`); use `is_action_pressed("ui_attack")` for hold-to-fire (auto-reload when clicking empty mag with reserve > 0); change `DPAD_UP` -> `use_bandage()`, `DPAD_DOWN` -> `GameData.use_antibiotics()`, and free `JOY_BUTTON_RIGHT_STICK`.
    - Pass `b.max_range = float(wdata["range"])` & `b.is_sawblade = bool(wdata.get("is_sawblade", false))` in `_fire_gun()`.
    - Grant full `mag_size` on newly equipped guns (not from empty saves/cycling) and refund `reload_amount` to `GameData.ammo_reserve[ammo_type]` if swapped mid-reload.
    - Melee fixes: `pow(1.35, tier - 1)`, `run_bonuses["crit_chance"]`, `fire_rate_mult` cooldown scaling, melee `lifesteal`, `fire_axe` drain `1.5` durability / `15` stamina, quiet per-weapon noise (`knife 55`, `baton 75`, `machete 95`, `fire_axe 130`).
    - Cryo chill factor `0.74` (`player.gd:931`) and normalization `/ 1.8` matching `1.8s` Cryo-Stalker chill; apply `CB-09` (`fever_mutation` `+15%` incoming hit at `>=75%`, `executioner_boot` `+6 HP / +16 stam` with `1.5s` cooldown, `shockwave_stomp` `115px` cap `3`, `adrenaline_reload` reserve-first).
    - Damage armor mitigation cap (`maxf(amount * 0.50, amount - float(armor))` + `+20%` damage taken under `volatile_streets`).
- `scripts/game_data.gd`:
  - **Sprint #8 / CB-02 / CB-03 / CB-05 / CB-07 / CB-09 / CB-10:**
    - `const GAME_VERSION: String = "2.4.0"`.
    - Add `active_input_mode`, `input_mode_changed`, `set_input_mode()`, `prompt_key()`.
    - `"heavy": 0` in `ammo_reserve`, map `"rpg" -> "heavy"` (with `+4` reserve when bought) & `"flamer" -> "shells"` (`mag_size: 20, damage: 14.0, cooldown: 0.20`), tune `WEAPONS` per `CB-05` (`pistol`, `smg`, `sawed_off`, `shotgun`, `rifle`, `crossbow`, `flare_gun`, `"is_sawblade": true` on `sawblade`).
    - Fix `craft_random_weapon()` & `buy_weapon()`/`loot_weapon()` so full-slot upgrades & duplicate merges work properly (`CB-03`).
    - Update Sector 12 `loot_bias` (`scrap: 1.45, planks: 1.25`), wire district `scrap` bias + `gold_mult` inside `add_gold()`.
    - Apply `CB-09` (`fever_mutation` `+5% DMG / +2.5% SPD`, perk copy) & `CB-10` (mutator tradeoffs & `2.25x` cap, Meta HP `+10/rank`, `field_vest` max_rank `3` `+8 HP/rank`, `Combat Rations` heals `45.0`, tiered `FIELD_MEDALS` rewards `15/30/35/45/50/55/60/75` + `mutator_veteran` `wave >= 5`).
    - Polish District VI copy (`"Vật phẩm cân bằng"`, `"TIỆM SỬA CHỮA"`, `"KHU 9 — XƯỞNG CÔNG NGHIỆP"`).
- `scripts/house_building.gd`, `scripts/door_barricade.gd`, `scripts/searchable_container.gd`, `scripts/survivor_rescue.gd`:
  - Replace hardcoded `[F]` in world prompts with `[%s]` % `GameData.prompt_key("interact")` (and `[C]` / `[L3]` stealth hint), plus implement `barricade_thorns` (`36` reflected dmg bypassing Breacher plating + `8 DPS / 4s` bleed) and `shatter_shrapnel` (`+1 wood_plank` 50% refund on broken window/door/barricade) cleanly across `house_building.gd` and `door_barricade.gd`.

### Gemini #3 — UI / UX, `960×540` Layout & EN–VI Polish
**Edit ONLY:** `scripts/ui_theme.gd`, `scripts/ui/hud.gd`, `scripts/ui/wave_shop.gd`, `scripts/ui/dawn_dilemma_modal.gd`, `scripts/ui/title_lobby.gd`, `scripts/ui/story_modal.gd`.
- Implement all **Sprint #8 T1/T2** UI fixes + **`docs/lanes/ui_l10n.md`** P0–P2 audit fixes cleanly:
  - `scripts/ui_theme.gd`: Raise `font_disabled_color` to `#7A8BA3`.
  - `scripts/ui/hud.gd`:
    - Medal toast (`show_medal_toast()`): `GameData.t("[MEDAL] %s  (+%d META SCRAP)", "[HUY CHƯƠNG] %s  (+%d PHẾ TRẠI)")`, widen offsets `[-230..230]`, compute dynamic `base_y` (`118.0` if `_streak_panel.visible or boss_panel.visible or _event_banner_panel.visible` else `84.0`).
    - `boss_panel` compact margins (`4/5/10/10`) + `boss_lbl` `font_size = 13` (`outline_size = 2`).
    - `status_debuff_pill` wrapping `bleeding_lbl` (`<= 200px`, `"\n"` join, `font_size = 11`, `#38BDF8` border when cryo only, EN `"CHILLED (-26% SPD)"` / VI `"LẠNH CÓNG (-26% TỐC)"`).
    - `_unhandled_input`: Handle Pause ONLY via `KEY_ESCAPE` or `JOY_BUTTON_START` (remove generic `ui_cancel` pause so `B`/`Back` never collide on desktop).
    - `pause_overlay`: Cap/scroll `pause_perks_lbl` cleanly, add `pause_controls_lbl` footer reacting to `GameData.active_input_mode`, unify 4 pause buttons `Vector2(276, 38)`, unify `HỒ SƠ & HUY CHƯƠNG (%d/%d)`.
    - Fix VI `noise_label` (`"TIẾNG"` + `"YÊN"/"ẨN"/"ỒN"/"BẦY"`), `"RADAR %s"`, widen `pause_btn` `78×36`, `tool_slot`/`heal_slot` `82×54` with short names, relocate `_controls_hint_panel` cleanly (`PRESET_BOTTOM_LEFT`, non-overlapping `touch_action_bar`), context-swap hints on `input_mode_changed`, add `'`, `,`, `_` to `_CARD_GLYPHS`, clamp nav markers away from edges (`14px`) & minimap, symmetric `end_overlay` row.
  - `scripts/ui/wave_shop.gd`:
    - **P0:** Fix `craft_panel` (`offset_top = -215, offset_bottom = 215`, recipe height `36`, `sep = 6`) so all 6 recipes + close fit cleanly inside `960×540`.
    - **Sprint #8 T2:** Medical-rose `repair_btn` (`#581C2F` / `#FB7185` / `#FFE4E6`), brighter `REROLL`, 1px offer divider, unify `CỘNG HƯỞNG`, localize `ST`/`XUYÊN` & perk tags & weapon modifier labels & `locale_changed` refresh for craft/draft text.
  - `scripts/ui/dawn_dilemma_modal.gd`:
    - Steel-blue `btn_b` (`#24496E` / `#7DD3FC` / `#F8FAFC`) + `border_width_bottom = 3`, dynamic starved crimson `ration_pill`, VI text fixes (`Nhà An Toàn`, `Dược sĩ`, etc.).
  - `scripts/ui/title_lobby.gd`:
    - Operator shadows, distinct affordable vs disabled `_style_meta_card`, top-right anchored `build_stamp_lbl`, `HBoxContainer` aligned leaderboard header + localized leaderboard rows, compact `GAMEPAD CONNECTED` chip when joypad connected, standardized `PHẾ TRẠI` / `XƯỞNG CÔNG NGHIỆP` VI strings.
  - `scripts/ui/story_modal.gd`:
    - `6px` horizontal padding on 5 tabs, `SCROLL_MODE_DISABLED` + ellipsis on codex list buttons, `JOY_BUTTON_B` / `ui_cancel` closes modal, VI fixes (`"XƯỞNG CÔNG NGHIỆP"`, `MELEE`/`RANGED`).

### Gemini #4 — QA Coverage, Soak Audit & Storefront `v2.4.0`
**Edit ONLY:** `tests/verify_game.gd`, `tests/soak_playtest.gd`, `build/storefront/STORE_COPY.md`, `build/storefront/PORTAL_SUBMISSION_PACK.md`.
- `tests/verify_game.gd`:
  - Update existing assertions for locked `v2.4.0` values (`expected_base_hp` `10.0`/rank, Field Vest rank 3 `+24.0`, `"LẠNH CÓNG (-26% TỐC)"` / `"CHILLED (-26% SPD)"`, `_emit_cryo_chill_if_changed(true)`, `cryo_hunter` `+60` scrap).
  - Add unit tests for **CB-01..CB-10** (Wave/Danger zombie scaling preserved after `add_child`, `flamer`/`rpg` full starting mag + reload + mid-reload swap refund + `bolts`/`heavy` drops, full-slot `craft_random_weapon()` & duplicate buy upgrade, `_current_aim_direction()` with `_gamepad_aim_active`, multi-pad `sprint`, `sawed_off` max_range expiry & `flare` sprite, `cryo_boss` frost armor vs melt, `Combat Rations` +45 HP, Armor 50% cap, Mutator 2.25x cap & downsides).
  - Add unit tests for remaining **9/10 `FIELD_MEDALS`** (`first_blood=15`, `barricade_eng=15`, `squad_savior=30`, `streak_breaker=30`, `titan_slayer=45`, `dawn_survivor=50`, `juggernaut_breaker=55`, `mutator_veteran=35` requiring `wave >= 5`, `endless_legend=75`), `show_medal_toast()` bounds & EN/VI prefixes, `craft_panel.get_global_rect().end.y <= 540.0`, `_build_run_card_image()` at `"2.4.0"`, `pause_controls_lbl` bounds, and synthetic `InputEventJoypadButton` (`X/B/Y/LB/RB/A/Back/Start`) zero cross-collision checks.
- `tests/soak_playtest.gd`:
  - Add `"cryo_boss"` to `animation_audit.zombies`, exercise at least 1 Sector 7 & 1 Sector 12 Dawn Dilemma, clean duplicate long keys in `map_buildings_visited`, and log `medals_unlocked` + `cryo_chill_triggers`.
- `build/storefront/STORE_COPY.md` & `PORTAL_SUBMISSION_PACK.md`:
  - Draft complete **`v2.4.0`** storefront copy, itch.io/CrazyGames/Poki descriptions, 5-tab Codex (`10 Field Medals`), twin-stick Gamepad controls, Cryo/Balance polish bullets, using `<RELEASE_SHA>` / `<PCK_BYTES>` / `<BUILD_IDS>` markers where Antigravity will stamp live release numbers at deploy!
