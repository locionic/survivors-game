# Lane: QA Coverage, Telemetry & Storefront Ops

**Owner:** Gemini #4 (QA Gap Hunter & Release Ops via `easy-mcp`)  
**Status:** `READY_FOR_REVIEW`  
**Last Updated:** `2026-12-13`

---

## Rules for Gemini #4

- **Only edit this file (`docs/lanes/qa_storefront.md`)** during planning/audits (only update `build/storefront/STORE_COPY.md` & `build/storefront/PORTAL_SUBMISSION_PACK.md` during an explicit release batch requested by Neon/User).
- Do not edit `.gd`, `.tscn`, or `docs/NEON_HANDOFF.md` unless explicitly acting as **Neon (#1) Quota Backup** when Account #1 hits limits.

---

## Proposed Queue for Next Audit (`v2.3.0+`)

- **Test Coverage Gaps:** Inspect `tests/verify_game.gd` and `tests/soak_playtest.tscn` vs `v2.3.0` features (e.g., remaining `FIELD_MEDALS` conditions like `first_blood`, `barricade_eng`, `squad_savior`, `streak_breaker`, `endless_legend`, `mutator_veteran`, `HUD.show_medal_toast()`, gamepad `X/B/Y/LB/RB/LS` actions, Run Card version string).
- **Telemetry & Logs:** Review `tools/ai_dev/out/soak_recording/soak_report.json` and `tools/ai_dev/out/qa_screens/qa_report.md` for subtle regressions or missing checks.
- **Storefront `v2.3.0` Draft:** Prepare updated feature bullets & changelog diffs comparing live `v2.2.0` against upcoming `v2.3.0` (`build/storefront/STORE_COPY.md`, `build/storefront/PORTAL_SUBMISSION_PACK.md`) so Release Batch #5 ships immediately upon sign-off.

---

## Findings & Drafts (Written by Gemini #4 — `2026-12-13`)

### 1. Test Coverage Gaps (`tests/verify_game.gd` vs `v2.3.0`)

**A. `FIELD_MEDALS` (9/10 Medals + Toast Untested)**
- Only `cryo_hunter` is currently asserted. Add unlock + negative boundary checks for:
  - `first_blood` (`total_kills`: 24 locked → 25 unlocked; also verify `total_kills` increments *before* `record_zombie_kill()` calls `check_field_medals()`, and save/restore `total_kills` in test teardown).
  - `barricade_eng` (`record_barricade_built()` 9 → 10), `squad_savior` (2/3 specialists locked → 3/3 unlocked), `titan_slayer` (`boss`), `juggernaut_breaker` (`juggernaut_boss`).
  - `streak_breaker` (`best_kill_streak >= 12` — verify live unlock timing on kill #12 rather than delayed to kill #13 or `end_run()`).
  - `dawn_survivor` (`end_run(false)` locked vs `end_run(true)` unlocked).
  - `endless_legend` (both `endless_mode && current_wave >= 15` and `best_wave >= 15`, plus negative case `endless_mode = false`, `wave = 15`, `best_wave = 10`).
  - `mutator_veteran` (negative: `is_daily_outbreak = true` + active mutator + Wave 3 stays locked; Wave 2 stays locked; positive: standard run + mutator + Wave 3 unlocks).
- Add `GameData.medal_unlocked` signal payload + `HUD.show_medal_toast()` assertions: visible at `y = 84` inside `960×540`, `mouse_filter == Control.MOUSE_FILTER_IGNORE`, ASCII `[MEDAL]` prefix, VI title localization, and back-to-back multi-medal unlock tween safety.

**B. Gamepad / Controller Edge Cases**
- Replace manual `GameData.gamepad_interact_held = true` assignments with real `InputEventJoypadButton` press + release dispatch for `X/B/Y/LB/RB/LS/A`.
- Assert held flags (`gamepad_interact_held`, `gamepad_barricade_held`) do not get stuck `true` when pausing (`JOY_BUTTON_START` / `Esc`) or opening a modal mid-hold.
- Assert right-stick deadzone ignores drift (e.g., `Vector2(0.08, 0.05)`) and stick release to `(0, 0)` preserves last aim vector.
- Assert `JOY_BUTTON_START` in Lobby (`not is_run_active`) does not pause the tree, and pressing Start while `story_modal` is open from Pause does not leave desynced overlays.

**C. UI Localization (`EN`/`VI`) & Layout Edge Cases**
- **Bug / Copy Mismatch:** `scripts/ui/hud.gd` uses `HỒ SƠ & HUY HIỆU (%d/%d)` while `scripts/ui/story_modal.gd:413` uses `HUY CHƯƠNG (%d/%d)`. Unify terminology and add assertion.
- Test combined **Bleeding + Cryo Chill** HUD debuff string in `EN` and `VI` (and verify clearing cryo chill preserves active bleeding label).
- Stress-test `pause_perks_lbl` with `0` perks (VI empty-state check) and `6–12` active perks in `EN` and `VI` (`pause_overlay.get_global_rect().end.y <= 540.0`).
- Upgrade Codex 5-tab layout check to assert pairwise non-overlap (`tab[i].end.x <= tab[i+1].position.x`) and verify VI detail body text in `story_modal.codex_detail_body`.
- Tighten `build_stamp_lbl` check (line 113) to assert `GameData.GAME_VERSION` (`"2.3.0"`) and add version-string assertion on Run Card export metadata.

### 2. Telemetry & Visual QA Review (`soak_report.json` & `qa_report.md`)
- `soak_report.json` (`PASS`, `issues: []`, `peak_node_count: 2377`):
  - **Gap:** `dawn_dilemmas_seen` is `[]` across all 3 districts—wire at least 1 Sector 7 & 1 Sector 12 Dawn Dilemma into the soak script.
  - **Schema cleanup:** `map_buildings_visited` emits duplicate empty long keys (`sector_7`, `industrial_yard`, `quarantine_lab`) alongside populated `s7`/`s9`/`s12`.
  - **Missing `v2.3.0` metrics:** Add `cryo_boss` to `animation_audit.zombies` and log `medals_unlocked`, `cryo_chill_triggers`, and `gamepad_inputs`.
- `qa_report.md` (`0` console errors, `0` overlaps, `7/10` across 10 screens):
  - Polish backlog: bottom-left safe margin for `'RESCUE: ASH'` (`07_sector9_industrial`), frost nova slam ring/crater contrast (`10_sector12_boss`), and button contrast on `05_wave_shop` (`REPAIR +35 HP` vs `BUY`) & `06_dawn_dilemma` (`Leave It Sealed`).
  - Add `v2.3.0` Playwright visual QA frames for: Codex `MEDALS` tab, Pause Menu Active Synergy Perks, Cryo Chill frost vignette + HUD debuff, and `[MEDAL]` unlock toast.

---

### 3. Storefront `v2.3.0` Copy Deltas (Draft — Do NOT edit `build/storefront/*` until Release Batch #5)

#### Global Delta Summary (`v2.2.0` → `v2.3.0`)
- Bump version headers & stamps: `v2.2.0` (`c4e9c21`) → `v2.3.0` (`<release_sha>` + refreshed ZIP/PCK/desktop sizes & butler build IDs).
- Update Codex copy everywhere: `4-Tab Codex` → **`5-Tab Codex`** (`Story`, `Intel (8)`, `Bestiary (10)`, `Arsenal & Crew`, **`Field Medals (10)`**).
- Add **Gamepad / Controller** to Controls & Portal input metadata.

#### A. itch.io (`STORE_COPY.md` & `PORTAL_SUBMISSION_PACK.md`)

**Feature Bullet Additions / Updates:**
- **4 Operators, 12 Weapons & 5-Tab Codex (New: 10 Field Medals):** Play as SWAT, Scout, Pyro, or Medic and track Story, Intel (`8` logs), Bestiary (`10` creatures), Arsenal & Crew, plus **10 Career Field Medals** (`+20 Meta Scrap` each with live `[MEDAL]` unlock banners).
- **Full Gamepad / Controller Support:** Twin-stick aim with instant mouse handoff, held interact/barricade controls, `Start` pause/resume, and `Back/Select` tactical minimap toggle—alongside keyboard/mouse and mobile touch.
- **Tactical Cryo Readability & Pause Perk Inspector:** Live frost vignette + localized chill debuff HUD, live Sector 12 sludge/cryo hazard zones and color-coded specialist pins on the minimap, plus an expanded Pause Menu listing active Synergy Perks and live Medal progress.

**Controls Addition:**
- **Gamepad / Controller:** Left Stick Move | Right Stick Aim (auto-switches with Mouse) | Face/Shoulder Buttons Attack, Shove, Interact, Barricade, Reload & Swap | `Back/Select` Minimap | `Start` Pause

**Concise itch.io `v2.3.0` Changelog:**
> **What's New in v2.3.0**
> - **10 Career Field Medals (+20 Meta Scrap each):** Earn career medals for combat milestones, barricades, full-squad rescues, 12x streaks, boss kills, Night 10 extraction, Endless Wave 15, and Run Mutators—with live `[MEDAL]` unlock toasts and a new 5th Codex tab.
> - **Full Gamepad Support:** Twin-stick aiming with seamless mouse handoff, held interact/barricade bindings, `Start` pause/resume, and `Back/Select` minimap toggle.
> - **Cryo HUD & Tactical Minimap Upgrades:** Frost vignette + localized `-32% SPD` chill indicator, plus live Sector 12 sludge/frost hazard zones and color-coded specialist pins on the minimap.
> - **Pause Menu Perk Inspector:** View all active Synergy Perks and live Codex/Medal progress (`X/10`) right from the Pause screen.

#### B. CrazyGames Portal Delta (`PORTAL_SUBMISSION_PACK.md` §2)
- **Controls / Input Note:** Update from Keyboard+Mouse/Touch to **`Mouse + Keyboard, Gamepad / Controller & Mobile Touch`**.
- **Short Portal Release Note (`v2.3.0`):**
  > `v2.3.0` adds **10 unlockable Career Field Medals** (`+20 Meta Scrap` each + 5th Codex tab), **full Gamepad/Controller twin-stick support** with instant mouse handoff, **Sector 12 cryo chill HUD/vignette & minimap hazard markers**, and an **Active Synergy Perks viewer** in the Pause menu.

#### C. Poki Portal Delta (`PORTAL_SUBMISSION_PACK.md` §3)
- **Controls Field:** `Mouse + Keyboard (WASD + Mouse), Gamepad / Controller & Touchscreen`
- **Short Version Update Summary (`v2.3.0`):**
  > Added 10 Career Field Medals with live unlock toasts and a 5th Codex tab, full twin-stick Gamepad support, Sector 12 cryo chill visual feedback + minimap hazard/specialist markers, and an in-pause Active Synergy Perks summary.
