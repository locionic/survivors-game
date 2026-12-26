# 4-Account Gemini Squad + Antigravity CTO Playbook (`easy-mcp`)

This playbook runs **4 `gemini.google.com` worker accounts in parallel** through **1 `easy-mcp` server** under **Antigravity CLI as CTO / QA Runner**.

---

## Quick Setup Checklist

1. **Keep 1 persistent `easy-mcp` server running:**
   ```bash
   node easy-mcp.js /home/hongloc/Desktop/hobbies/survivors-game --funnel
   ```
   - Keep **Disable Shell Execution = ON** and **Read-Only Mode = OFF** in `http://127.0.0.1:9494/`.
   - **Rule:** Gemini Accounts **#1–#4** write **100% of Sprint #23 (`v2.19.0`)** code in parallel across strictly disjoint files. **Antigravity CLI** acts ONLY as CTO integrator, test runner (`ci.sh`, `soak_playtest.tscn`, `export_web.sh`, 12-screen `qa_visual.sh`), and `git`/itch deployer once all 4 report done.

---

## Copy-Paste Sprint #23 (`v2.19.0` — Tactical Counter-Strike, Specialist Field Doctrine & Armory Contrast) Work Orders (Send 1 Per Chrome Account)

### Gemini #1 (Neon) — Stomp Kill Hook, Reactive Plating Shockwave & Deadeye Crit Mag Refund

```text
Sprint #23 Work Order (Worker #1): Read "### Sprint #23" in docs/NEON_HANDOFF.md (Sections 1, 2 Locked Cross-File Contracts, and Worker #1 checklist in Section 3).
STRICT FILE OWNERSHIP — ONLY edit these 3 files:
- scripts/arena.gd
- scripts/player.gd
- scripts/zombie.gd
Do NOT edit docs/NEON_HANDOFF.md or any other file outside your list.

Implementation rules (match Locked Contracts in Section 2 verbatim):
- `scripts/arena.gd`:
  - Where stomp kills are credited in `arena.gd`, call `if GameData.has_method("record_stomp_kill"): GameData.call("record_stomp_kill")`.
- `scripts/player.gd`:
  - Add `var _reactive_cd: float = 0.0` and `var _reactive_speed_timer: float = 0.0`, ticking both down in `_physics_process(delta)` and multiplying movement speed by `1.15` while `_reactive_speed_timer > 0.0`.
  - In `take_damage()` after taking positive damage (`amount > 0.0`) when `GameData.has_perk("reactive_plating")` and `_reactive_cd <= 0.0`:
    - Set `_reactive_cd = 3.5` and `_reactive_speed_timer = 1.8`.
    - Damage & knock down zombies in group `"zombies"` within `110.0` px for `24.0 * float(GameData.run_bonuses.get("damage_mult", 1.0))` (`is_armor_piercing = true`) + `knockdown(1.6)` on non-bosses (`not z.is_boss`), spawn a short-lived `Line2D` cyan shockwave ring (ZERO `PointLight2D`s), and spawn `FloatingText.spawn(global_position + Vector2(0.0, -36.0), GameData.t("REACTIVE BLAST!", "GIÁP PHẢN XUNG!"), Color("#38BDF8"), 12)`.
  - When firing a firearm bullet: if `GameData.has_perk("deadeye_focus")`, multiply bullet velocity by `1.20`.
  - Add `func refund_active_mag_round() -> void` that increments `current_ammo = mini(current_mag_size, current_ammo + 1)` when `active_weapon_slot == 1` and emits `ammo_updated`.
- `scripts/zombie.gd`:
  - Add `var _killed_by_crit: bool = false`, set `_killed_by_crit = is_crit` in `take_damage()` right before `_die()`, and in `_die()` if `_killed_by_crit and GameData.has_perk("deadeye_focus")`, locate the player via `get_tree().get_first_node_in_group("player")`, call `p.call("refund_active_mag_round")` if `has_method("refund_active_mag_round")`, and spawn `FloatingText.spawn(global_position + Vector2(0.0, -28.0), "+1 AMMO", Color("#FACC15"), 11)`.
- Keep ZERO extra persistent lights (`active_point_lights_day <= 14`, `active_point_lights_night <= 16`).
- Never use `:=` on untyped Dictionary `.get(...)` or untyped node lookups in Godot 4.3 (use explicit types).
When all 3 files are cleanly edited, reply with a concise summary of changes and any edge notes for the CTO integrator.
```

---

### Gemini #2 — Core Data (`v2.19.0`), Stomp Persistence, Perks #27–#28, Safehouse Upgrade #9, Bounty #11 & Medal #22

```text
Sprint #23 Work Order (Worker #2): Read "### Sprint #23" in docs/NEON_HANDOFF.md (Sections 1, 2 Locked Cross-File Contracts, and Worker #2 checklist in Section 3).
STRICT FILE OWNERSHIP — ONLY edit this 1 file:
- scripts/game_data.gd
Do NOT edit docs/NEON_HANDOFF.md or any other file outside your list.

Implementation rules (match Locked Contracts in Section 2 verbatim):
- Bump `const GAME_VERSION: String = "2.19.0"`.
- Add persistent `var total_stomp_kills: int = 0` (saved & loaded in BOTH Desktop `ConfigFile` `"meta", "total_stomp_kills"` and Web `localStorage` JSON `"total_stomp_kills"` inside `save_game()` / `load_save()`).
- Add `func record_stomp_kill() -> void`:
  - `total_stomp_kills += 1`
  - `report_bounty_event("stomp_kill", 1)`
  - `check_field_medals()`
  - `save_game()`
- Append 2 perks to `SYNERGY_PERKS` (`SYNERGY_PERKS.size() == 28`):
  - `{"id": "reactive_plating", "name_en": "Reactive Plating", "name_vi": "Giáp Phản Xung", "desc_en": "Taking a hit blasts a 110px shockwave (24 armor-piercing DMG + knockdown, 3.5s CD) and +15% SPD for 1.8s.", "desc_vi": "Khi trúng đòn phát xung 110px (24 ST xuyên giáp + đánh ngã, hồi 3.5s) và +15% Tốc trong 1.8s.", "price": 48, "tag": "DEFENSE", "icon_hint": "shield"}`
  - `{"id": "deadeye_focus", "name_en": "Deadeye Focus", "name_vi": "Xạ Thủ Tập Trung", "desc_en": "+12% Crit Chance, +20% bullet speed, and critical kills refund +1 round into your active magazine.", "desc_vi": "+12% Chí mạng, +20% tốc độ đạn, và hạ gục chí mạng hoàn +1 viên vào băng đạn đang dùng.", "price": 48, "tag": "BALLISTIC", "icon_hint": "gun"}`
  - In `grant_perk(perk_id: String)` (when newly added): if `perk_id == "deadeye_focus"`, `run_bonuses["crit_chance"] = minf(0.85, float(run_bonuses.get("crit_chance", 0.05)) + 0.12)`.
- Append 9th Safehouse Upgrade to `SAFEHOUSE_UPGRADES` (`SAFEHOUSE_UPGRADES.size() == 9`):
  - `{"id": "field_clinic", "name_en": "Field Trauma Kit", "name_vi": "Túi Cấp Cứu Dã Chiến", "desc_en": "+1 starting bandage per rank", "desc_vi": "+1 băng gạc khởi đầu mỗi cấp", "max_rank": 3, "base_cost": 35, "cost_step": 25}`
  - Initialize `"field_clinic": 0` in `camp_upgrades` & `_reset_save_defaults()`, and in `start_new_run()` (inside `if not is_daily_outbreak:`) add `bandage_count += get_active_safehouse_rank("field_clinic")`.
- Append 11th Wave Bounty to `WAVE_BOUNTIES` (`WAVE_BOUNTIES.size() == 11`):
  - `{"id": "stomp_executioner", "event": "stomp_kill", "target": 3, "reward_run": 40, "reward_meta": 15, "title_en": "Stomp 3 downed infected", "title_vi": "Giẫm hạ 3 xác sống ngã"}`
- Append 22nd Field Medal to `FIELD_MEDALS` (`FIELD_MEDALS.size() == 22`):
  - `{"id": "stomp_master", "title_en": "Boot Executioner", "title_vi": "Đao Phủ Ủng Thép", "desc_en": "Stomp 15 downed infected across all runs.", "desc_vi": "Giẫm hạ 15 xác sống ngã qua các lượt chơi.", "reward": 45, "color": "#38BDF8"}`
  - Wire `"stomp_master": total_stomp_kills >= 15` inside `check_field_medals()`.
- Never use `:=` on untyped Dictionary `.get(...)` or untyped node lookups in Godot 4.3 (use explicit types).
When `scripts/game_data.gd` is cleanly edited, reply with a concise summary of changes.
```

---

### Gemini #3 — Visual QA Contrast Polish (Wave Shop Repair/Scrap, Dawn Dilemma Header, Lobby Armory & Codex Medal Bevel)

```text
Sprint #23 Work Order (Worker #3): Read "### Sprint #23" in docs/NEON_HANDOFF.md (Sections 1, 2 Locked Cross-File Contracts, and Worker #3 checklist in Section 3).
STRICT FILE OWNERSHIP — ONLY edit these 4 files:
- scripts/ui/wave_shop.gd
- scripts/ui/dawn_dilemma_modal.gd
- scripts/ui/title_lobby.gd
- scripts/ui/story_modal.gd
Do NOT edit docs/NEON_HANDOFF.md or any other file outside your list.

Implementation rules (match Locked Contracts in Section 2 verbatim):
- `scripts/ui/wave_shop.gd`:
  - Brighten `repair_btn` normal fill to `Color("#B91C47")` (`hover` `Color("#D62454")`, `2px` `#FFE4E6` border) and add `shadow_size = 3` (`shadow_color = Color(0.0, 0.0, 0.0, 0.45)`) on `ShopScrapPill` (`05_wave_shop` QA note).
- `scripts/ui/dawn_dilemma_modal.gd`:
  - Give `ration_lbl` a subtle `StyleBoxFlat` backdrop (`Color(0.08, 0.12, 0.19, 0.90)`, `1px` `#38BDF8` border, `shadow_size = 3`, `06_dawn_dilemma` QA note).
- `scripts/ui/title_lobby.gd`:
  - Lift `LobbyArmoryPanel` header tint and `2px` `#F59E0B` (`0.85` alpha) border while keeping 9-item `SafehouseUpgradesModal` & 8-item `RunMutatorsModal` inside `960×540` (`01_lobby` QA note).
- `scripts/ui/story_modal.gd`:
  - Add an inner bevel highlight ring on `_draw_medal_crest()` and keep 5-tab `MEDALS (X/22)` strictly within `end.x <= 860.0` in both EN & VI (`11_codex_medals` QA note).
- Never use `:=` on untyped Dictionary `.get(...)` or untyped node lookups in Godot 4.3 (use explicit types).
When all 4 files are cleanly edited, reply with a concise summary of changes.
```

---

### Gemini #4 — Verification Suite, Soak Telemetry & `v2.19.0` Storefront Draft

```text
Sprint #23 Work Order (Worker #4): Read "### Sprint #23" in docs/NEON_HANDOFF.md (Sections 1, 2 Locked Cross-File Contracts, and Worker #4 checklist in Section 3).
STRICT FILE OWNERSHIP — ONLY edit these 4 files:
- tests/verify_game.gd
- tests/soak_playtest.gd
- build/storefront/STORE_COPY.md
- build/storefront/PORTAL_SUBMISSION_PACK.md
Do NOT edit docs/NEON_HANDOFF.md, project.godot, or any `.gd` under scripts/.

Implementation rules (match Locked Contracts in Section 2 verbatim):
- `tests/verify_game.gd`:
  - Update assertions to `GAME_VERSION == "2.19.0"`, `SYNERGY_PERKS.size() == 28`, `SAFEHOUSE_UPGRADES.size() == 9`, `WAVE_BOUNTIES.size() == 11`, and `FIELD_MEDALS.size() == 22`.
  - Add unit/layout tests `(a)–(d)` with complete teardown restoration:
    - (a) `grant_perk("reactive_plating")` triggers a `110px` shockwave on `player.take_damage()`, sets `_reactive_cd > 0.0`, and boosts speed by `1.15×`.
    - (b) `grant_perk("deadeye_focus")` adds `+0.12` `crit_chance`, and a crit kill refunds `+1` active firearm round via `refund_active_mag_round()`.
    - (c) `"field_clinic"` rank `2` grants `+2` starting bandages in `start_new_run()` (and `0` on `is_daily_outbreak = true`); `record_stomp_kill()` persists `total_stomp_kills`, advances `"stomp_executioner"`, and unlocks `"stomp_master"` (`+45` Meta Scrap) at `15`.
    - (d) 5-tab `StoryModal` (`MEDALS (X/22)`) stays `end.x <= 860.0` in both EN & VI, and 9-item `SafehouseUpgradesModal` fits inside `960×540`.
  - CRITICAL: Save and cleanly restore EVERY mutated `GameData` / `player` / `arena` field (`total_stomp_kills`, `camp_upgrades`, `bandage_count`, `active_perks`, `run_bonuses`, `unlocked_medals`, `meta_scrap`, `active_bounty`, `locale`, etc.) and `save_game()` cleanly during teardown!
- `tests/soak_playtest.gd`:
  - Exercise `GameData.record_stomp_kill()` and `player.refund_active_mag_round()` during soak and log `stomp_kills` in `soak_report.json` (`metrics`), restoring `total_stomp_kills` cleanly on teardown.
- `build/storefront/STORE_COPY.md` & `build/storefront/PORTAL_SUBMISSION_PACK.md`:
  - Draft complete `v2.19.0` storefront updates (`28` Synergy Perks incl. *Reactive Plating* & *Deadeye Focus*, `9` Safehouse Upgrades incl. *Field Trauma Kit*, `11` Wave Bounties, `22` Career Field Medals incl. *Boot Executioner*, and WaveShop/DawnDilemma/Lobby/Codex contrast polish) keeping `<RELEASE_SHA>`, `<PCK_BYTES>`, and `<BUILD_IDS>` placeholders ready for Release Batch #20.
- Never use `:=` on untyped Dictionary `.get(...)` or untyped node lookups in Godot 4.3 (use explicit types).
When all 4 files are cleanly edited, reply with a concise summary of changes.
```
