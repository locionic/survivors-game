# Z-Survivor: Outbreak

Z-Survivor: Outbreak is a 960x540 tactical zombie survival game built with Godot 4.3. It combines scavenging, stealth, building defense, close-quarters survival combat, and Day/Night hordes across quarantined districts.

## Core Loop

- **Day Scavenge:** search landmark containers and vehicle trunks (Police Cruisers, Ambulances, Sedans—prying risks triggering car alarms unless crouched), collect scrap and supplies, trade at the workbench, and barricade doors and side windows.
- **Night Horde:** survive escalating infected waves while managing noise, ammunition, panic, fever, stamina, grid blackouts, and rescue objectives.
- **Shove, Knockdown & Stomp:** shove encroaching zombies (`Space`) to knock them prone, then stomp downed targets for lethal finishers.
- **Panic & Heartbeat:** surrounding zombies, grabs, and nearby bosses drive panic, tightening sightlines, adding aim spread/flashlight tremor, and triggering a dynamic heartbeat pulse.
- **Breakable & Vaultable Windows:** buildings feature interactive West/East windows that can be opened, shattered, cleared of glass, vaulted through (`F`), or boarded up (`Hold B`); non-boss zombies climb through open/broken windows and tumble prone inside.
- **Fog of War:** flashlight cones, proximity light, burning barrels, building shadows, and window sightlines control visibility.
- **Stealth & Noise:** crouching, controlled movement, gunfire, glass shatters, car alarms, and barricades affect how quickly hordes arrive.
- **Safehouse Backup Generator:** start and refuel (`F`, 10 scrap) the Safehouse diesel generator to keep floodlights burning through Grid Blackouts, cut panic, heal HP/stamina, and auto-repair the Safehouse door—at the cost of diesel hum noise that draws nearby zombies.
- **Extraction:** endure 10 waves, defeat boss threats, and hold the central LZ as the animated Vanguard Extraction Chopper descends through rotor wash—or choose Endless Mode to continue Wave 11+.
- **Districts & Sectors:** Sector 7 — Suburbs (with North Transit Gate to Sector 4 — Rail Yard freight tracks & boxcars) and Sector 9 — Industrial Yard (tighter alleys, heavier horde pressure, Juggernaut boss).
- **Dawn Dilemmas & Synergy Perks:** 11 rotating bilingual Dawn Dilemmas plus 12 rule-breaking Synergy Perks (`ricochet_slugs`, `incendiary_rounds`, `shockwave_stomp`, `arc_alarm`, `corpse_detonation`, `barricade_thorns`, and more) offered in the Wave Shop and Supply Drafts.
- **Destructible Vehicles, Kill Streaks & Boss Kill-Cam:** Damaging cars sets off alarms, leaks burning gas, and detonates vehicles in chain-reaction blasts; ejecting brass/shotgun shell casings, `3/5/8/12+` multi-kill streak callouts, and boss slow-mo execution cams punch up every fight.
- **Special Threats:** Breachers smash doors and barricades, Screamers telegraph and emit noise spikes that pull nearby hordes, and Juggernauts charge and slam doors.
- **Daily Seed, Top-50 Leaderboard, Run Mutators & PNG Autopsy Cards:** Run deterministic daily outbreaks with a global + local Top-50 Daily Leaderboard and custom callsigns, toggle unlockable Run Mutators (`Mutant Strain`, `Volatile Streets`, `Overdrive Horde`) in the Lobby for bonus Meta Scrap, and download a `640×360` visual Outbreak Report PNG card after every run.

## Playable Cast & Art/Audio Pipeline

- 4 operators (SWAT, Scout, Pyro, Medic) on 3-Band Toon 3D-to-pixel Split-Rigs (16-angle upper body + 4-direction legs)
- 8 undead/boss archetypes and 3 distinct rescue NPCs (Dr. Vance, Ash, Kuro) on cohesive 3-Band Toon 4-direction sheets
- Unified FLUX tactical codec portraits (operators, rescue NPCs, Vanguard command) across Title Lobby, Radio Dispatches, Story Briefing, and Intel Codex, plus FLUX twilight key art & themed 16-bit interior floors (wood, clinic tile, industrial concrete)
- 12 weapons across melee and firearm classes with distinct firearm/melee/stomp/shove/glass/barricade/weather SFX, indoor-ducked rain ambience, dedicated Boss BGM, and tactical radio voice stingers
- Named Safehouse/Clinic/Diner/Hardware/Police landmarks
- English and Vietnamese UI/localization

## Controls

| Action | Keyboard / Pointer |
|---|---|
| Move | WASD or arrow keys |
| Crouch / stealth (quieter movement & lower car-alarm risk) | Ctrl or C |
| Sprint | Shift |
| Shove / Stomp downed zombie | Space |
| Search / pry trunk / rescue / open door / vault window | F |
| Barricade door or window | Hold B |
| Reload | R |
| Throw tool | E |
| Quick heal (bandage) | Q |
| Take antibiotics (fever) | H |
| Aim | Mouse / aim mode button |
| Pause (with BGM & SFX volume sliders) | Esc |
| Switch weapon | 1 / 2 |

Touch devices use the on-screen movement control and HUD actions.

## Tactical Crafting

The Safehouse workbench offers six recipes: Weapon, Gadget, Survival Stim, Barricade Kit, Suppressor Mod, and Antibiotic Pack. Barricade Kits repair a nearby door, Suppressor Mods reduce run noise, and Antibiotic Packs add bandages and antibiotics while easing fever.

## Run Locally

```bash
godot --path . --editor
# or
godot --headless --path . --import
./scripts/ci.sh
```

The executable verification scene is [tests/verify_game.gd](tests/verify_game.gd). It validates lobby bounds, 64x64 SpriteFrames, 3-Band Toon rigs/NPCs, shove/stomp, panic, breakable/vaultable windows, lootable vehicle trunks & alarms, HUD, Wave/Dawn state, and portal-safe fallbacks.

## Web Export

```bash
./export_web.sh
./export_web.sh crazygames
./export_web.sh poki
./scripts/dev_verify.sh
```

`dev_verify.sh` imports assets, runs CI, exports the Web build, synchronizes PCK metadata, and captures Playwright screenshots.

## itch.io / Desktop & Web Portals

- Web deploy target: `locionic/survivorquest:html5` (`./scripts/deploy_itch.sh`)
- Desktop deploy targets: `locionic/survivorquest:linux` & `locionic/survivorquest:windows` (`./scripts/deploy_desktop.sh`)
- Override with `ITCH_TARGET=owner/channel ./scripts/deploy_itch.sh`
- CrazyGames and Poki SDK hooks are optional; itch.io and local web builds use the same no-SDK fallback.
- Browser tab blur / visibility changes auto-pause active runs and mute background audio; BGM & SFX volume sliders persist across sessions.
- Meta progression uses `user://z_survivor_save.cfg`, mirrored to `localStorage` in Web builds.
- Global Daily Outbreak Top-50 leaderboard backend (`Cloudflare Worker + KV`) lives in `tools/leaderboard_worker/` (pass `LEADERBOARD_URL=...` to `prepare_web_build.py`; falls back cleanly to local rankings when offline).
- Storefront trailer, looping GIFs, covers, and copy live in `build/storefront/` (`python3 tools/ai_dev/capture_marketing.py`).

## Verification

```bash
./scripts/ci.sh
./scripts/dev_verify.sh
python3 tools/ai_dev/qa_visual.py --dry-run
```
