# Z-Survivor: Outbreak

Z-Survivor: Outbreak (`v2.34.0`) is a 960x540 tactical zombie survival game built with Godot 4.3. It combines scavenging, stealth, building defense, close-quarters survival combat, and Day/Night hordes across 3 quarantined districts.

## Core Loop

- **Day Scavenge:** search landmark containers and vehicle trunks (Police Cruisers, Ambulances, Sedans—prying risks triggering car alarms unless crouched), collect scrap and supplies, trade at the workbench, and barricade doors and side windows.
- **Night Horde:** survive escalating infected waves while managing noise, ammunition, panic, fever, stamina, grid blackouts, and rescue objectives.
- **Shove, Knockdown & Stomp:** shove encroaching zombies (`Space`) to knock them prone, then stomp downed targets for lethal finishers.
- **Panic & Heartbeat:** surrounding zombies, grabs, and nearby bosses drive panic, tightening sightlines, adding aim spread/flashlight tremor, and triggering a dynamic heartbeat pulse.
- **Breakable & Vaultable Windows:** buildings feature interactive West/East windows that can be opened, shattered, cleared of glass, vaulted through (`F`), or boarded up (`Hold B`); non-boss zombies climb through open/broken windows and tumble prone inside.
- **Fog of War:** flashlight cones, proximity light, burning barrels, building shadows, and window sightlines control visibility.
- **Stealth & Noise:** crouching, controlled movement, gunfire, glass shatters, car alarms, and barricades affect how quickly hordes arrive.
- **Safehouse Backup Generator & 12 Permanent Camp Upgrades:** start and refuel (`F` / `X`, 10 scrap) the Safehouse diesel generator to keep floodlights burning through Grid Blackouts, cut panic, heal HP/stamina, and auto-repair the Safehouse door—at the cost of diesel hum noise that draws nearby zombies—and invest Meta Scrap across **12 Safehouse Camp Upgrades** (including *Auxiliary Battery*, *Salvage Workbench*, *Field Ammo Press*, *Field Trauma Kit*, *Barbed Perimeter*, *CQC Conditioning*, and *Storm Insulation*).
- **Extraction:** endure 10 waves, defeat boss threats, and hold the central LZ as the animated Vanguard Extraction Chopper descends through rotor wash—or choose Endless Mode to continue Wave 11+.
- **3 Playable Districts & 5 Night Weather Events:** **Sector 7 — Suburbs** (*Apex Bio-Titan*), **Sector 9 — Industrial Yard** (tighter alleys, heavier horde pressure, *Juggernaut* boss), and **Sector 12 — Flooded Cryo Lab** (cryo/sludge hazards, *Cryo-Stalker* boss), paired with **5 dynamic Night Weather events** (*Blood Moon*, *Acid Rain*, *Cryo Fog*, *Ion Storm*, and Clear).
- **Dawn Dilemmas & 38 Synergy Perks:** rotating bilingual Dawn Dilemmas plus **38 rule-breaking Synergy Perks** (*Combat Stimulant*, *Armor Breaker*, *Thermal Optics*, *Shockwave Doctrine*, *Blade Tempo*, *Demolitionist*, *Apex Hunter*, *Overwatch Brace*, *Parkour Breach*, *Silent Takedown*, *Reactive Plating*, *Deadeye Focus*, *Steel Bracing*, *Scrap Scavenger*, *Ricochet Rounds*, *Dragon's Breath*, *Seismic Boot*, *Tesla Alarm*, *Volatile Blood*, *Spiked Planks*, and more) offered in the Wave Shop and Supply Drafts.
- **Destructible Vehicles, Kill Streaks & Boss Kill-Cam:** Damaging cars sets off alarms, leaks burning gas, and detonates vehicles in chain-reaction blasts; ejecting brass/shotgun shell casings, `3/5/8/12+` multi-kill streak callouts, and boss slow-mo execution cams punch up every fight.
- **Special Threats & 4 Elite Affixes:** Breachers smash doors and barricades, Screamers telegraph and emit noise spikes that pull nearby hordes, Juggernauts charge and slam doors, and glowing **Elite Infected** spawn with **4 tactical affixes** (*Berserker*, *Cryo Shell*, *Volatile*, *Siphoner*).
- **Daily Seed, Top-50 Leaderboard, 12 Run Mutators, 12 Bounties & 27 Career Field Medals:** Run deterministic daily outbreaks with a global + local Top-50 Daily Leaderboard and custom callsigns, toggle **9 unlockable Run Mutators** (*Shadow Extraction*, *Lethal Protocol*, *Caustic Front*, *Mutant Strain*, *Volatile Streets*, *Overdrive Horde*, etc.) in the Lobby for bonus Meta Scrap, complete **12 rotating Wave Bounties** (including *Stomp Executioner* & *Silent Hunter*), track **14 Intel Logs** and **27 Career Field Medals** (including *Shadow Operative* & *Apex Vanquisher*) in the 5-tab Codex, and download a `640×360` visual Outbreak Report PNG card after every run.

## Playable Cast & Art/Audio Pipeline

- 4 operators (SWAT, Scout, Pyro, Medic) with persistent Career Mastery **Ranks I–V** on 3-Band Toon 3D-to-pixel Split-Rigs (16-angle upper body + 4-direction legs)
- 10 undead/boss archetypes (plus 4 Elite affixes) and 3 distinct rescue specialists (Dr. Vance, Ash, Kuro) with active wave-start dispatches on cohesive 3-Band Toon 4-direction sheets
- Unified FLUX tactical codec portraits (operators, rescue NPCs, Vanguard command) across Title Lobby, Radio Dispatches, Story Briefing, and Intel Codex, plus FLUX twilight key art & themed 16-bit interior floors (wood, clinic tile, industrial concrete, cryo lab ceramics)
- **16 weapons** across melee and firearm classes (including the *Suppressed Carbine*) (with **7 weapon modifiers** including *Corrosive*) and **12 Shop Gear items**, paired with distinct firearm/melee/stomp/shove/glass/barricade/weather SFX, indoor-ducked rain ambience, dedicated Boss BGM, and tactical radio voice stingers
- Named Safehouse/Clinic/Diner/Hardware/Police/Warehouse/Power Station/Cryo Lab landmarks
- English and Vietnamese UI/localization

## Controls

Full **Mouse + Keyboard**, **Twin-Stick Gamepad / Controller**, and **Mobile Touch** support (auto-enables virtual joystick + action bar on touch, with live KBM/Gamepad prompt switching).

| Action | Keyboard / Pointer | Gamepad / Controller |
|---|---|---|
| Move | WASD or Arrow keys | Left Stick |
| Aim & Attack | Mouse + Left Click (or Auto-Aim toggle) | Right Stick + RT (Hold to Fire) |
| Crouch / stealth (quieter movement & lower car-alarm risk) | Ctrl or C | L3 |
| Sprint | Shift | LT |
| Shove / Stomp downed zombie | Space | A |
| Search / pry trunk / rescue / open door / vault window / generator | F | X |
| Barricade door or window | Hold B | Hold B |
| Reload | R | Y |
| Throw tool | E | RB |
| Quick heal (bandage) | Q | D-Pad Up |
| Take antibiotics (fever) | H | D-Pad Down |
| Switch weapon | 1 / 2 | LB |
| Minimap / FPS Counter / Pause (with BGM & SFX sliders) | M / F3 / Esc | Back / — / Start |

## Tactical Crafting

The Safehouse workbench offers **11 recipes** (including Molotovs, Nail Bombs, Firecracker Decoys, Cryo Canisters, Proximity Arc Mines, Barricade Kits, Suppressor Mods, Antibiotic Packs, **Field Ammo Press**, **Trauma Dressing**, and **Weapon Mod Reforging** across all **8 traits** (including *Concussive*) using salvaged Gun Parts). Between runs, invest Meta Scrap across **12 permanent Safehouse Camp Upgrades** (including *Field Trauma Kit*, *Salvage Workbench*, *Field Ammo Press*, *CQC Conditioning*, and *Storm Insulation*).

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
