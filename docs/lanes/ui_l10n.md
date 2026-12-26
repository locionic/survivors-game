# Lane: UI / UX & EN–VI Localization Audit

**Owner:** Gemini #3 (UI / UX & Localization Auditor via `easy-mcp`)  
**Status:** `READY_FOR_REVIEW`  
**Last Updated:** `2026-12-13`

---

## Rules for Gemini #3

- **Only edit this file (`docs/lanes/ui_l10n.md`).** Do not edit `.gd`, `.tscn`, or `docs/NEON_HANDOFF.md` directly so you never collide with Accounts #1, #2, #4, or Antigravity CLI.
- Inspect UI code (`scripts/ui/hud.gd`, `scripts/ui/story_modal.gd`, `scripts/ui/title_lobby.gd`, `scripts/ui/wave_shop.gd`, `scripts/ui/dawn_dilemma_modal.gd`, `scripts/ui_theme.gd`) and text QA output (`tools/ai_dev/out/qa_screens/qa_report.md`, note `easy-mcp` reads text files only—Antigravity inspects PNGs).

---

## Proposed Queue for Next Audit (`v2.3.0+` / Sprint #8+)

- **Visual Critic Fixes (`qa_report.md`):** Prioritize the highest-value readability upgrades noted in `tools/ai_dev/out/qa_screens/qa_report.md` (e.g. `WaveShop` `REPAIR +35 HP` vs `BUY` contrast, `DawnDilemma` secondary button contrast, Lobby contrast/hierarchy).
- **EN / VI & Glyph Safety:** Check `v2.3.0` UI strings (`hud.gd` `show_medal_toast()` / `pause_perks_lbl` / `bleeding_lbl` & `story_modal.gd` `MEDALS` tab) for accurate Vietnamese copy, `960×540` fit, and font glyph coverage.
- **Gamepad / Touch Discoverability:** Check whether pause/lobby/HUD control hints cleanly surface right-stick aiming and `X/B/Y/LB/RB/Start/Back` bindings without cluttering `960×540`.

---

## Proposals (Written by Gemini #3 — v2.3.0 Audit)

**Audited Sources:** `tools/ai_dev/out/qa_screens/qa_report.md`, `project.godot`, `scripts/ui_theme.gd`, `scripts/ui/hud.gd`, `scripts/ui/story_modal.gd`, `scripts/ui/title_lobby.gd`, `scripts/ui/wave_shop.gd`, `scripts/ui/dawn_dilemma_modal.gd`, `scripts/ui/world_interaction_prompt.gd`, plus localization/input definitions in `scripts/game_data.gd`, `scripts/player.gd`, `scripts/arena.gd`, and `scripts/survivor_rescue.gd`.

---

### Priority Summary (P0 -> P2)

| Pri | Category | Issue | Target File(s) & Lines |
|---|---|---|---|
| **P0** | L10n (`v2.3.0`) | Medal toast has untranslated `[MEDAL]`, stripped diacritics (`PHE TRAI`), and wrong currency label (`SCRAP` instead of `META SCRAP`) | `scripts/ui/hud.gd:1470` |
| **P0** | `960×540` Layout | `craft_panel` expands to ~465px tall (`y = 95..560`), clipping ~20px off the bottom of `540px` viewport | `scripts/ui/wave_shop.gd:191-236` |
| **P0** | `960×540` Layout | Multi-debuff `bleeding_lbl` (Bleed + Fever + Chilled) has no wrap/pill; blows `bars_vb` past `x = 218` backdrop and collides with `center_vb` (`x = 295`) | `scripts/ui/hud.gd:336-341, 1254-1281` |
| **P0** | `960×540` Layout | `_medal_toast_panel` (`y = 84..114`) overlaps `_streak_panel` (`y = 84..112`) and expanded `boss_panel` (`y = 46..96`) | `scripts/ui/hud.gd:666-773, 1464-1485` |
| **P0** | Gamepad UX Flag | `HUD._unhandled_input` catches `ui_cancel` (`JOY_BUTTON_B`, `JOY_BUTTON_BACK`) before `Player`/`Arena`, breaking gamepad Barricade & Minimap; zero controller hints exist anywhere in UI | `project.godot:90-125`, `scripts/ui/hud.gd:2317`, `scripts/player.gd:1057-1090` |
| **P1** | Visual Critic | `WaveShop` `REPAIR +35 HP` teal-green blends into emerald `BUY` buttons; `REROLL` & disabled button contrast too low | `scripts/ui/wave_shop.gd:105-142, 862-874`, `scripts/ui_theme.gd:215-216` |
| **P1** | Visual Critic | `DawnDilemma` `btn_b` (`#1C3650`) blends into dark modal (`#0E131C`); starved `ration_lbl` puts red text on dark blue pill | `scripts/ui/dawn_dilemma_modal.gd:206-249, 279-281` |
| **P1** | Visual Critic | `TitleLobby` Armory panel & disabled/affordable meta cards blend together; hover corner-radius jitter (`4 -> 7`); hardcoded `build_stamp_lbl` coords; proportional-font space-aligned leaderboard header | `scripts/ui/title_lobby.gd:394-398, 603-610, 1150-1168, 1194-1198` |
| **P1** | `960×540` Layout | `_controls_hint_panel` fixed at `y = 126` overlaps `bars_vb` (`rescue_panel`/debuffs); VI `noise_hb` (`TIẾNG ĐỘNG` + `CẢNH GIÁC`) exceeds `200px` width; `RESCUE: ASH` nav pill hugs `x = 8` edge | `scripts/ui/hud.gd:190-195, 292-327, 1164, 1539-1546, 1635` |
| **P1** | L10n Consistency | Mixed VI terms (`HIỆP LỰC` vs `CỘNG HƯỞNG`, `Safehouse` vs `Nhà An Toàn`, `TIẾNG ĐỘNG` vs `ỒN`, `PHẾ TRẠI` vs `PHẾ LIỆU TRẠI`) + untranslated strings in WaveShop, Codex Arsenal, Leaderboard, Touch bar | Multiple UI scripts (detailed in §3) |
| **P2** | `960×540` / Glyph | Pause perks box overflows vertically with 6+ perks; `StoryModal` 5-tab VI padding tight (`HUY CHƯƠNG (10/10)`); `_CARD_GLYPHS` missing `'`, `,`, `_`; `StoryModal` ignores gamepad `ui_cancel` | `scripts/ui/hud.gd:925-1049, 2084-2133`, `scripts/ui/story_modal.gd:100, 124-182, 699-725` |

---

### 1. Visual Critic Contrast & Readability Fixes (`qa_report.md`)

#### 1.1 `WaveShop` (`scripts/ui/wave_shop.gd` — QA Screen 05)
- **`REPAIR +35 HP` vs `BUY` hue collision (`wave_shop.gd:134-142` vs `873`):**
  - *Problem:* `repair_btn` uses teal-green (`#0B2828` fill / `#2DD4BF` border / `#99F6E4` text) directly underneath emerald `buy_btn` (`#22C55E`).
  - *Fix:* Shift `repair_btn` to a medical-rose triage palette matching the HUD HP bar (`#DC2626`) so healing is immediately distinct from green `BUY` and cyan `CRAFT`:
    ```gdscript
    UITheme.style_button(repair_btn, Color("#3B1220"), Color("#FB7185"), Color("#FFE4E6"))
    ```
- **`REROLL` prominence (`wave_shop.gd:105-114`):**
  - *Problem:* Cyan text (`#38BDF8`) on `#102A3A` (~4.7:1) and compact `158×38` size blends into header.
  - *Fix:* Increase to `Vector2(168, 40)`, brighten fill to `Color("#143B52")`, and change text to `Color("#E0F2FE")` (~11:1 contrast) with 2px `UITheme.CYAN` border.
- **Offer card action separation & disabled button legibility (`wave_shop.gd:862-913`, `ui_theme.gd:215-216`):**
  - Insert a 1px divider (`ColorRect`, `custom_minimum_size = Vector2(0, 1)`, `Color("#334155")`) between `desc_box` and `act_hb`, and bump `act_hb` separation from `4` to `6`.
  - In `scripts/ui_theme.gd:215-216`, raise `font_disabled_color` from `#475569` (~2.4:1 on `#0D1219`) to `#7A8BA3` (~4.9:1) so unaffordable `BUY (65)` prices stay readable.

#### 1.2 `DawnDilemmaModal` (`scripts/ui/dawn_dilemma_modal.gd` — QA Screen 06)
- **Secondary button `btn_b` (`Leave It Sealed`) contrast (`dawn_dilemma_modal.gd:242-249`):**
  - *Problem:* `Color("#1C3650")` sits too close in luminance to the `#0E131C` modal surface.
  - *Fix:* Lift surface and border contrast and give both choices clear tactile bevels:
    ```gdscript
    UITheme.style_button(btn_b, Color("#24496E"), Color("#7DD3FC"), Color("#F8FAFC"))
    ```
    Set `border_width_bottom = 3` on both `btn_a` and `btn_b` normal styleboxes.
- **Starved ration pill color clash (`dawn_dilemma_modal.gd:206-216, 279-281`):**
  - *Problem:* When `starved > 0`, `ration_lbl` switches to `UITheme.CRIMSON` (`#EF4444`) on top of the fixed dark-cyan `#0B2536` pill (~4.2:1, chromatic vibration).
  - *Fix:* Dynamically restyle `ration_pill` when `starved > 0` to `bg = Color("#2A0F14")`, `border = UITheme.CRIMSON`, `font_color = Color("#FCA5A5")` (~9.2:1), and reset to `#0B2536` / `UITheme.CYAN` / `#86EFAC` when fed.

#### 1.3 `TitleLobby` (`scripts/ui/title_lobby.gd` — QA Screen 01)
- **Armory panel & meta card contrast (`title_lobby.gd:394-398, 1150-1168, 1315-1329`):**
  - *Problem:* `LobbyArmoryPanel` (`Color(0.09, 0.08, 0.105, 0.94)`) and `_style_meta_card` (`#162030`) look muddy; worse, `disabled` reuses `normal` verbatim so affordable vs unaffordable cards look identical! Also `hover` changes corner radius `4 -> 7` causing visual pop.
  - *Fix:*
    - Darken `LobbyArmoryPanel` base slightly to `Color(0.06, 0.065, 0.095, 0.95)` with `Color("#F59E0B", 0.78)` top border.
    - In `_style_meta_card(button, can_afford)`: unify corner radius to `6`, add subtle card elevation (`shadow_size = 3`, `shadow_color = Color(0, 0, 0, 0.42)`), use `bg = Color("#1B283A"), border = Color("#D97706")` when affordable vs `bg = Color("#111824"), border = Color("#273447")` when disabled/maxed, and dim `stat_lbl` to `Color("#CBD5E1")` when maxed/unaffordable.
- **Operator cards separation (`title_lobby.gd:230-250, 1252-1257`):**
  - Add `shadow_size = 3` (`Color(0, 0, 0, 0.45)`) and `border_width_bottom = 2` on `op_buttons` so they separate cleanly from `LobbyOperatorPanel`.
- **Radio objective reward badges (`title_lobby.gd:511-529`):**
  - Increase `badge` font weight to `UITheme.bold_font()`, color to `#86EFAC`, and `badge_style.border_color` to `Color("#22C55E", 0.7)` so `+40 Scrap` / `+6 Ammo` pills stand out (QA Screen 01 fix #3).

#### 1.4 Combat HUD Contrast & Scannability (`scripts/ui/hud.gd` — QA Screens 04, 07, 08, 09, 10)
- **Pause button prominence & VI width (`hud.gd:511-519`):**
  - *Problem:* `pause_btn` is `68×36` at `font_size = 10` with muted `#2E3D4F` border. In VI, `"TẠM DỪNG"` (~60px) nearly touches both edges (`68 - 8 = 60px`).
  - *Fix:* Widen `pause_btn` to `78×36` (`font_size = 11`), shift `mute_btn` right offset `84 -> 94` and `aim_btn` `166 -> 176`, and brighten `pause_btn` border to `Color("#94A3B8")` (`bg = Color("#1E293B")`).
- **Debuff / Cryo status pill (`hud.gd:329-341, 1254-1281`):**
  - *Problem:* `bleeding_lbl` and `stealth_badge_lbl` are raw unbacked `Label`s below `left_backdrop` (`offset_bottom = 68`) with no background pill and no outline—hard to read over Sector 12 ice/snow or night ground.
  - *Fix:* Wrap `bleeding_lbl` inside a dedicated `status_debuff_pill: PanelContainer` (`bg = Color(0.04, 0.06, 0.10, 0.90)`, `border_width = 1`, `content_margin = 6/3`) whose border tints dynamically: `UITheme.CRIMSON` for bleed/fever, `Color("#38BDF8")` for Cryo chill. Add `outline_size = 2` (`Color.BLACK`) and bump `font_size` from `10` to `11`.
- **Boss bar typography & compactness (`hud.gd:666-698` — QA Screens 08 & 10):**
  - *Problem:* `boss_lbl` is tiny (`11px`, flagged on `CRYO-STALKER`), while `UITheme.make_panel`'s default `12px` top/bottom margins inflate `boss_panel` to `50px` tall (`y = 46..96`), overlapping `y = 84` toasts!
  - *Fix:* Set `boss_panel` `content_margin_top = 4`, `content_margin_bottom = 5`, `content_margin_left = 10`, `content_margin_right = 10`; raise `boss_lbl` to `font_size = 13` with `outline_size = 2`; keep `boss_bar` height `8px`. Total height drops to `~34px` (`y = 44..78`) while making `CRYO-STALKER` noticeably more legible.
- **Top-right resource pill (`FOOD · WOOD · SCRAP`, `hud.gd:468-474, 1747-1750` — QA Screens 07, 09, 10):**
  - *Problem:* Single monochrome `UITheme.AMBER` string makes `FOOD` and `WOOD` visually blend.
  - *Fix:* Replace single `planks_lbl` text with three inline color-coded labels (or `RichTextLabel` with `fit_content = true`, `bbcode_enabled = true`, `scroll_active = false`): Food in `#86EFAC`, Wood in `#FDE68A`, Scrap in `#38BDF8` (or `#F59E0B`), separated by compact muted `|`.
- **Bottom loadout `TOOL` & `HEAL` slots (`hud.gd:631-636, 1751-1755, 1943-1956` — QA Screen 10):**
  - *Problem:* `tool_slot_panel` (`62×54`) has no bold font, dim `#2E3D4F` border, and long throwable names (`"Chai Xăng Molotov  x2"`, `"Firecracker Decoy  x2"`) stretch the slot horizontally past `62px`, making the 4-slot bar lopsided.
  - *Fix:* Set `tool_slot_panel` and `heal_slot_panel` to `Vector2(82, 54)` with `clip_text = true`, apply `UITheme.bold_font()`, brighten borders (amber `#D97706` for Tool, green `#22C55E` for Heal), and use short slot names (`MOLOTOV`/`NAIL BOMB`/`DECOY` and `MOLOTOV`/`BOM ĐINH`/`PHÁO`, `BANDAGE`/`BĂNG`).

---

### 2. `960×540` Layout Risks & Exact Fixes

1. **`WaveShop` Crafting Modal Bottom Clipping (`scripts/ui/wave_shop.gd:191-236`):**
   - *Math:* `offset_top = -175` starts panel at `y = 95`. Children require `title(28) + materials(19) + 6×46(276) + close(38) + 8×10 sep(80) + 24 margins = 465px` -> ends at `y = 560` (**20px clipped below `540px`!**).
   - *Fix:* Change `craft_panel` offsets to `offset_top = -215, offset_bottom = 215` (`y = 55..485`), reduce recipe button `custom_minimum_size.y` from `46` to `36`, and reduce `content` `separation` from `10` to `6` (total ~375px).
2. **`HUD` Top-Left `bars_vb` Horizontal Blowout (`scripts/ui/hud.gd:221-224, 336-341, 1254-1281`):**
   - *Math:* `bars_vb` expects `200px` width (matching `left_backdrop` `offset_right = 218`). Combined debuffs (`"[!] CHẢY MÁU [Q] • SỐT 45% [H:1] • ĐÓNG BĂNG (-32% TỐC)"`) measure `~330px` at 10px with no `autowrap_mode`, stretching the entire `bars_vb` into `center_vb` (`x = 295`)!
   - *Fix:* Inside the new `status_debuff_pill`, set `bleeding_lbl.custom_minimum_size = Vector2(188, 0)`, `autowrap_mode = TextServer.AUTOWRAP_WORD_SMART`, and join multiple debuffs with `"\n"` instead of `" • "` so width stays locked `<= 200px`.
3. **`HUD` Top-Left `_noise_hb` Vietnamese Overflow (`scripts/ui/hud.gd:292-327, 1164, 1635`):**
   - *Math:* `_refresh_static_labels()` overwrites `noise_label` to `"TIẾNG ĐỘNG"` (~66px) and `noise_state_lbl` can show `"CẢNH GIÁC"` (~56px). `66 + 46(bar) + 26(val) + 56 + 6(pad) + 16(gaps) = 216px > 200px`.
   - *Fix:* Set VI `noise_label` to `"TIẾNG"` (or `"ỒN"`, matching line 298) and compact VI states: `"YÊN"` (Quiet), `"ẨN"` (Hide), `"ỒN"` (Alert), `"BẦY"` (Swarm).
4. **`HUD` `_controls_hint_panel` Overlaps `bars_vb` (`scripts/ui/hud.gd:190-204`):**
   - *Math:* Fixed at `Vector2(12, 126)` (expands to `y = 126..164` due to 12px `make_panel` vertical margins). Whenever `rescue_panel`, `stealth_badge_lbl`, or `bleeding_lbl` shows, `bars_vb` reaches `y = 150..170` and collides directly. VI string also stretches width to ~450px.
   - *Fix:* Give `_controls_hint_panel` tight margins (`top/bottom = 4, left/right = 8`) and dock at `PRESET_BOTTOM_LEFT` (`offset_left = 12, offset_bottom = -14`, hidden automatically if `touch_action_bar.visible`), OR dock at `PRESET_CENTER_BOTTOM` at `y = -104` when `_radio_panel` is hidden.
5. **`HUD` Top-Center Toast Stack Collisions (`scripts/ui/hud.gd:399-415, 666-773, 1464-1485`):**
   - *Math:* `_medal_toast_panel` (`y = 84..114`, actually `y = 84..125` with 12px margins) sits directly on top of `_streak_panel` (`y = 84..112`) and overlaps expanded `boss_panel` (`y = 46..96`). Triggering `"Outbreak Breaker"` (12x kill streak) or a boss kill medal fires both simultaneously! Also `_event_banner_panel` (`y = 48..80`) collides with `boss_panel` and `onboarding_panel` (`y = 46..72`).
   - *Fix:*
     - Use compact margins (`top/bottom = 5, left/right = 12`) on `_medal_toast_panel`, `_streak_panel`, and `_event_banner_panel`.
     - In `show_medal_toast()`, compute dynamic Y: `var base_y := 118.0 if (_streak_panel.visible or boss_panel.visible or _event_banner_panel.visible) else 84.0` (and tween `base_y - 14.0 -> base_y`), ensuring zero overlap even during boss kills + streak callouts.
6. **`HUD` Pause Menu Vertical Growth & Button Width (`scripts/ui/hud.gd:925-1049, 1184-1196`):**
   - *Risk:* With 6–10 active Synergy Perks in Endless mode, `pause_perks_lbl` grows to 5+ wrapped lines, pushing `pause_overlay` past `470px` on a `540px` screen. Also `pause_intel_btn` (`min 240px`) stretches wider than other 240px buttons in VI (`"HỒ SƠ & HUY CHƯƠNG (16/16)"`).
   - *Fix:* Wrap `pause_perks_lbl` inside a `ScrollContainer` (`custom_minimum_size = Vector2(332, 48)`, `horizontal_scroll_mode = SCROLL_MODE_DISABLED`), or truncate after 4 perks (`"+N more"` / `"+N nữa"`). Unify all 4 pause buttons to `custom_minimum_size = Vector2(276, 38)` and `font_size = 13`.
7. **`HUD` End-Screen Victory Row Off-Center Expansion (`scripts/ui/hud.gd:829-916, 2279-2289`):**
   - *Math:* On Victory, `retry_btn` + `lobby_btn` (`"EXTRACT — RETURN TO LOBBY"`) + `copy_card_btn` + `save_card_png_btn` total `~662px > 572px` inner width, expanding `end_overlay` asymmetrically to the right (`offset_left = -300` stays fixed).
   - *Fix:* Set `end_overlay.grow_horizontal = Control.GROW_DIRECTION_BOTH`, shorten Victory `lobby_btn` to `"RETURN TO LOBBY"` / `"VỀ SẢNH"`, and set `content_margin_left/right = 8` on the 4 `end_hb` buttons.
8. **`HUD` Nav Marker Edge Clipping (`scripts/ui/hud.gd:1539-1560` — QA Screen 07):**
   - *Problem:* `label_x` clamps to `8.0`px from screen edge (causing `"RESCUE: ASH"` near bottom-left to hug the edge) and `_get_nav_marker_positions()` doesn't avoid `minimap_panel` (`x = 796..946, y = 426..526`) or `touch_action_bar` (`x = 14..198, y = 436..526`).
   - *Fix:* Increase `label_x` horizontal clamp margin `8.0 -> 14.0`, bump `margin_l`/`margin_r` `36.0 -> 44.0`, and push markers out of `minimap_panel.get_global_rect().grow(12.0)` when `minimap_panel.visible`.
9. **`StoryModal` 5-Tab Bar & Medals List Scroll Width (`scripts/ui/story_modal.gd:124-182, 240-248, 699-725`):**
   - *Math:* `UITheme.make_btn` applies `28px` horizontal padding per tab (`140px` across 5 tabs), squeezing `"HUY CHƯƠNG (10/10)"` inside the `732px` inner width. Medal list buttons (`250px` scroll width minus scrollbar & 28px padding = `~210px`) can trigger a horizontal scrollbar on `"[OK] Fortification Engineer"` or `"[--] Người Hùng Giải Cứu"`.
   - *Fix:* Override `content_margin_left = 6`, `content_margin_right = 6` on all 5 tab buttons; set `list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED`, `btn.clip_text = true`, `btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS`, and `content_margin_left/right = 8` on codex list buttons.
10. **`TitleLobby` Hardcoded `build_stamp_lbl` & Space-Aligned Leaderboard Header (`scripts/ui/title_lobby.gd:603-610, 1194-1198`):**
    - Anchor `build_stamp_lbl` cleanly to `PRESET_TOP_RIGHT` (or inside `title_box` beside `subtitle_lbl`) instead of fixed `Vector2(420, 45)` which risks colliding with long VI subtitle text and drifts under `aspect="expand"`.
    - Replace space-padded `lb_header_lbl` with an `HBoxContainer` matching `_render_leaderboard_rows` column widths (`44`, `EXPAND`, `64`, `88`, `68`, `72`, `84`, `separation = 8`) so EN and VI columns align accurately under proportional `BeVietnamPro`.

---

### 3. EN / VI Localization Accuracy & Terminology Audit

#### 3.1 `v2.3.0` UI Strings (Priority Fixes)
- **`scripts/ui/hud.gd:1470` (`show_medal_toast`) — [P0]:**
  - *Current:* `"[MEDAL] %s  (+%d SCRAP)"` / `"[MEDAL] %s  (+%d PHE TRAI)"`
  - *Fix:*
    ```gdscript
    _medal_toast_lbl.text = GameData.t(
        "[MEDAL] %s  (+%d META SCRAP)",
        "[HUY CHƯƠNG] %s  (+%d PHẾ TRẠI)"
    ) % [medal_title, reward_scrap]
    ```
    *(Fixes missing VI translation of `[MEDAL]`, missing diacritics on `PHẾ TRẠI`, and clarifies Meta Scrap vs in-run Scrap.)*
- **`scripts/ui/hud.gd:1269, 1279` (Cryo status pill):**
  - *Current:* `"CHILLED (-32% SPD)"` / `"ĐÓNG BĂNG (-32% TỐC)"`
  - *Note:* `"ĐÓNG BĂNG"` implies frozen solid/immobilized; **`"LẠNH CÓNG (-32% TỐC)"`** or **`"NHIỄM LẠNH (-32% TỐC)"`** communicates movement slow more accurately.
- **`scripts/ui/hud.gd:1187, 1195` (Pause perks) vs `scripts/ui/wave_shop.gd:411, 498, 809, 882`:**
  - *Inconsistency:* `hud.gd` calls Synergy Perks **`KỸ NĂNG CỘNG HƯỞNG`** / **`CỘNG HƯỞNG`**, whereas `wave_shop.gd` calls them **`HIỆP LỰC`**.
  - *Fix:* Standardize to **`CỘNG HƯỞNG`** across both files (`wave_shop.gd:411, 498, 809, 882` -> `"CỘNG HƯỞNG • %s"`, `"MỞ KHÓA CỘNG HƯỞNG!"`).
- **`scripts/ui/story_modal.gd:734-743` (`MEDALS` tab):**
  - EN/VI copy is accurate and diacritic-safe (`ĐÃ ĐẠT`, `CHƯA MỞ`, `PHẾ TRẠI`, `ĐÃ CỘNG VÀO TRẠI`). Good! Only polish: `game_data.gd:968-979` `FIELD_MEDALS` VI copy is clean and natural.

#### 3.2 Untranslated Strings in VI Mode
| File & Line(s) | Current (EN leaked into VI) | Recommended VI Fix |
|---|---|---|
| `wave_shop.gd:801` | `"%d DMG • %.1f/s • %d PIERCE"` | `GameData.t("%d DMG • %.1f/s • %d PIERCE", "%d ST • %.1f/s • XUYÊN %d")` |
| `wave_shop.gd:411, 809` | Perk `tag` (`STOMP`, `FIRE`, `CHAIN`, `TRAP`, `DEFENSE`, `TEMPO`, `BALLISTIC`, `FEVER`, `BASE`) | Map tags via helper dict: `GIẪM`, `LỬA`, `CHUỖI`, `BẪY`, `PHÒNG THỦ`, `NHỊP ĐỘ`, `ĐẠN ĐẠO`, `SỐT`, `CĂN CỨ` |
| `wave_shop.gd:232, 343, 352` | Craft `close_btn` & Draft `heading`/`instruction` set once in `_build_*`, never refreshed on `locale_changed` | Store refs and refresh in `_refresh_craft()` / `_build_draft_cards()` |
| `wave_shop.gd:246` | Raw IDs `"%s %s" % [result["id"], result["modifier"]]` | Resolve localized weapon name (`WEAPONS[id]["name_vi"]`) & modifier label |
| `story_modal.gd:673` | `"LOẠI: RANGED"` / `"MELEE"` | Localize `mode`: `GameData.t("MELEE", "CẬN CHIẾN")` / `GameData.t("RANGED", "TẦM XA")` |
| `title_lobby.gd:1093-1126` | Leaderboard rows: `(YOU)`, `SWAT`/`SCOUT`, `SEC-7`, `WIN W%d`/`WAVE %d`, `%d KILLS`, `%d PTS` | `(BẠN)`, localized operator short names, `KHU 7/9/12`, `THẮNG Đ%d`/`ĐỢT %d`, `%d HẠ`, `%d ĐIỂM` |
| `hud.gd:1094, 1777` | `"RADAR [M]"` / `"RADA %s [M]"` (typo `RADA`, untranslated `SEC-7`) | Standardize to `GameData.t("%s RADAR [M]", "RADAR %s [M]")` (and localize tag `KHU 7/9/12`) |
| `hud.gd:1126-1153, 1509` | Touch buttons: `ACT [F]`, `BAR [B]`, `RLD [R]`, `CRCH`, `SHV`, `STM` | Refresh in `_refresh_static_labels()`: `DÙNG`, `CHẮN`, `NẠP`, `NGỒI`, `ĐẨY`, `GIẪM` |

#### 3.3 Unnatural / Inconsistent Vietnamese Copy
- `dawn_dilemma_modal.gd:19, 30` & `story_modal.gd:45`: `"Safehouse"` -> **`"Nhà An Toàn"`** (matches rest of VI script).
- `dawn_dilemma_modal.gd:32`: `"+15 HP"` -> **`"+15 MÁU"`** (matches line 21 `"+10 MÁU TỐI ĐA"`).
- `dawn_dilemma_modal.gd:56`: `"Giữ Vật Tư (Để Sốt Được Tiếp Tục)"` -> **`"Giữ Vật Tư (Mặc Kệ Cơn Sốt)"`**.
- `dawn_dilemma_modal.gd:96`: `"Nhà dược"` -> **`"Dược sĩ"`**.
- `dawn_dilemma_modal.gd:127`: `"BÌNH MINH — KÉT TIỆM KHO CẢNH SÁT"` -> **`"BÌNH MINH — KHÓA KHO VŨ KHÍ CẢNH SÁT"`**.
- `dawn_dilemma_modal.gd:129`: `"tăng nhận thức của bầy xác sống"` -> **`"khiến bầy xác sống cảnh giác hơn"`**.
- `dawn_dilemma_modal.gd:142`: `"+15 ỒN"` -> **`"+15 TIẾNG ĐỘNG"`** (consistent with lines 32, 65, 87, 131, 153).
- `wave_shop.gd:220, 285`: `"Phụ Kiện Tiếng Nhẹ"` -> **`"Nòng Giảm Thanh"`**; lines `217, 282`: `"Vật ném ngẫu nhiên + đạn"` -> **`"Vật ném ngẫu nhiên + lượt dùng"`**.
- `game_data.gd:277`: `"Lược đồ cân bằng"` ("Balanced loot") -> **`"Vật phẩm cân bằng"`**.
- `game_data.gd:290`: `"PHÂN PHỐI CƠ KHÍ"` -> **`"TIỆM SỬA CHỮA"`** (matches `story_modal.gd:45`).
- `story_modal.gd:58` & `game_data.gd:298`: `"KHU 9 — KHU CÔNG NGHIỆP"` (duplicate "KHU") -> **`"KHU 9 — XƯỞNG CÔNG NGHIỆP"`**.
- Meta Scrap terminology: standardize across `title_lobby.gd:1340, 1384, 1409`, `story_modal.gd:736`, `hud.gd:1470`, and `game_data.gd:962-965` to **`PHẾ TRẠI`** (compact) / **`PHẾ LIỆU TRẠI`** (full header), avoiding bare `"%d TRẠI"` (`title_lobby.gd:1409` -> `"%d PHẾ TRẠI"`).

---

### 4. Glyph & ASCII Safety Check (`v2.3.0` + Font Stack)

- **Active Fonts:** `BeVietnamPro-Regular.ttf` (`project.godot:23`) & `BeVietnamPro-Bold.ttf` (`ui_theme.gd:102-110`). Full Vietnamese Latin Extended-A/B + `•` (`U+2022`), `·` (`U+00B7`), `—` (`U+2014`), `\u00A0` (NBSP). Note `assets/fonts/Symbola.ttf` is **not** attached as a fallback font, so emojis/Unicode checkmarks (`✓`, `🏆`, `❄`) must remain banned.
- **`v2.3.0` Audit Result — PASS (ASCII-safe), with 3 polish fixes:**
  1. `story_modal.gd:709` (`[OK] ` / `[--] `), `hud.gd:1470` (`[MEDAL]`), `hud.gd:1265, 1279` (`[!]`, `[*]`), and `hud.gd:1187-1195` (`pause_perks_lbl`) contain **zero** unsupported emoji/symbol glyphs.
  2. **PNG Run Card custom 5×7 bitmap font (`scripts/ui/hud.gd:2084-2133`, `_CARD_GLYPHS`):** Missing `'`, `,`, and `_`! Perk `"Dragon's Breath"` (`game_data.gd:948`) currently renders with a blank gap (`"DRAGON S BREATH"`), and callsigns with `_` lose the underscore. Add 5×7 glyph rows for `"'"`, `","`, and `"_"`.
  3. **Vietnamese stacked diacritics at 9–10px:** Raise `pause_perks_lbl` (`hud.gd:1022`), `bleeding_lbl` (`hud.gd:338`), and `controls_hint_lbl` (`hud.gd:200`) from `9–10px` to `11px` so double diacritics (`Ủng Địa Chấn`, `Đạn Hơi Rồng`, `ĐÓNG BĂNG`) stay crisp at `960×540`. Also standardize `hud.gd:1748` middle dot `·` to bullet `•` (or `|`) for consistency.

---

### 5. Gamepad / Controller Hint Clarity & Cross-Lane Input Flags

#### 5.1 Cross-Lane Bug Flag (For Account #1 / Gameplay Input Owner — Do Not Skip Before Shipping Hints!)
While auditing controller bindings against UI hints, four live input collisions were found:
1. **`JOY_BUTTON_B` (`button_index = 1`) & `JOY_BUTTON_BACK` (`button_index = 4`) are bound to `ui_cancel` (`project.godot:122-123`).** Because `HUD` is added after `Player`, `hud.gd:2317` (`event.is_action_pressed("ui_cancel")`) fires **before** `player.gd:1067` (Barricade `B`) and `arena.gd:3657` (Minimap `Back`), pausing the game instead of barricading or toggling radar!
   - *Fix:* Remove `button_index: 1` (`B`) and `button_index: 4` (`Back`) from `ui_cancel` during active gameplay (or gate `hud.gd:2317` pause trigger to `KEY_ESCAPE` and `JOY_BUTTON_START` only, keeping `B` for closing modals when paused/in-modal!).
2. **`JOY_BUTTON_X` (`button_index = 2`) and `LT` (`axis = 4`) are bound to `dash` (`project.godot:90-91`)** while `player.gd:1060` binds `X` to Interact and `player.gd:904` binds `LT` to Sprint! Reassign Shove/Stomp (`dash`) to `A` (`button_index = 0`) and keep `RT` (`axis = 5`) as primary Fire (removing `RB` `button_index = 10` from `ui_attack` at `project.godot:107` so `RB` cleanly throws Tools).
3. **`story_modal.gd:100`** checks only `KEY_ESCAPE` — add `event.is_action_pressed("ui_cancel")` so gamepad `B` closes Briefing/Codex/Medals.
4. **Modal focus:** Call `grab_focus()` on the default action button (`deploy_btn`, `pause_resume_btn`, `btn_a`, `next_btn`, `skip_btn`) when modals open so gamepad D-Pad navigation works immediately.

#### 5.2 Clean, Zero-Clutter Controller Hint Plan for `960×540`
Currently **zero** UI elements mention gamepad controls (`RS` aim, `X/B/Y/LB/RB/L3/R3/Start/Back`). Rather than permanently crowding `960×540` with dual `[F / X]` strings everywhere:

1. **Track Active Input Mode (`GameData.active_input_mode`: `"kbm"` | `"gamepad"` | `"touch"`):**
   - Flip to `"gamepad"` on any `InputEventJoypadButton` or `InputEventJoypadMotion` (`abs(axis_value) > 0.30`); flip back to `"kbm"` on key/mouse press; emit `input_mode_changed(mode)`.
2. **Swap Contextual Badges In-Place (Zero Extra Pixels on HUD):**
   - `_controls_hint_panel` (auto-fades after 12s movement):
     - **KB/M:** `WASD MOVE • C CROUCH • F ACT • B BARRICADE • M MAP`
     - **Gamepad:**
       - EN: `LS MOVE • RS AIM • RT FIRE • X ACT • B BARRICADE\nY RELOAD • LB SWAP • RB TOOL • L3 CROUCH • BACK MAP`
       - VI: `LS DI CHUYỂN • RS NGẮM • RT BẮN • X DÙNG • B CHẮN\nY NẠP ĐẠN • LB ĐỔI • RB NÉM • L3 NGỒI • BACK BẢN ĐỒ`
   - **Dynamic slot & prompt badges when `"gamepad"`:**
     - `aim_btn`: `"AIM: STICK"` / `"NGẮM: CẦN"` (clearly surfaces right-stick aiming!)
     - `tool_slot_lbl`: `"RB  TOOL"` / `"RB  NÉM"`
     - `heal_slot_lbl`: `"R3  HEAL"` / `"R3  HỒI MÁU"`
     - `reload_hint_lbl`: `"[Y] RELOAD"` / `"[Y] NẠP ĐẠN"`
     - `dash_lbl`: `"[A] STOMP"` / `"[A] GIẪM"` (matching resolved `dash` binding)
     - `minimap_title_lbl`: `"%s RADAR [BACK]"` / `"RADAR %s [BACK]"`
     - `stealth_badge_lbl`: `"[L3] STEALTH • LOW NOISE"` / `"[L3] LÉN LÚT • ÍT ỒN"`
     - `bleeding_lbl`: `"[!] BLEED [R3]"` / `"[!] CHẢY MÁU [R3]"`
     - Onboarding strip (`hud.gd:1688-1689`): swap `[F]` -> `[X]` and `[B]` -> `[B]` (still `[B]`!).
     - `WorldInteractionPrompt` callers (`searchable_container.gd`, `house_building.gd`, `survivor_rescue.gd`): read helper `GameData.prompt_key("interact")` (`"F"` vs `"X"`) and `GameData.prompt_key("barricade")` (`"B"`).
3. **Pause Menu Compact Control Reference (`scripts/ui/hud.gd:949-954`):**
   - Add a 1-line muted control summary right under `pause_subtitle_lbl` (auto-switching by `active_input_mode`):
     - **Gamepad EN:** `RS Aim • RT Fire • X Act • B Barricade • Y Reload • LB/RB Swap/Tool • Start/Back`
     - **Gamepad VI:** `RS Ngắm • RT Bắn • X Dùng • B Chắn • Y Nạp • LB/RB Đổi/Ném • Start/Back`
     - **KB/M EN:** `WASD Move • Mouse Aim • F Act • B Barricade • R Reload • E Tool • Q Heal • M Map`
     - **KB/M VI:** `WASD Đi • Chuột Ngắm • F Dùng • B Chắn • R Nạp • E Ném • Q Hồi • M Bản đồ`
   - At `font_size = 10` with `autowrap_mode = AUTOWRAP_WORD_SMART` (max 2 lines = ~24px), it fits inside `pause_overlay` without exceeding `420px` total height once `pause_perks_lbl` is height-capped.
4. **Lobby Gamepad Status Chip (`scripts/ui/title_lobby.gd`):**
   - Only when `not Input.get_connected_joypads().is_empty()`, show a compact cyan pill in the top bar or under `subtitle_lbl`: `GameData.t("GAMEPAD CONNECTED • RS AIM • START PAUSE", "ĐÃ KẾT NỐI TAY CẦM • CẦN PHẢI NGẮM • START TẠM DỪNG")`. Zero visual noise for keyboard/mouse players.

---

### Verification Checklist After Implementation

- [ ] Re-run `scripts/qa_visual.sh` in both `en` and `vi` locales at `960×540` and confirm `craft_panel`, `pause_overlay`, `end_overlay`, `StoryModal` (all 5 tabs), and multi-debuff `bars_vb` have zero clipping or overlap.
- [ ] Trigger `show_medal_toast()` simultaneously with `show_streak_callout()` and an active `boss_panel` to confirm stacked Y positioning and clean VI diacritics (`[HUY CHƯƠNG] ... (+20 PHẾ TRẠI)`).
- [ ] Export a Run Card PNG with `Dragon's Breath` equipped and a callsign containing `_` to confirm `_CARD_GLYPHS` renders `'` and `_`.
- [ ] Connect a standard controller and verify `RS` aim updates `aim_btn` to `AIM: STICK`, `X` searches without triggering Shove, `B` barricades without pausing, `Back` toggles radar without pausing, and `B` closes `StoryModal`.
