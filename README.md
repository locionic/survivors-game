# Z-Survivor: Outbreak

Z-Survivor: Outbreak is a 960x540 tactical zombie survival game built with Godot 4.3. It combines scavenging, stealth, building defense, and Day/Night survival across two distinct quarantine districts.

## Core Loop

- **Day Scavenge:** search containers, collect scrap and supplies, enter buildings, trade at the workbench, and barricade doors.
- **Night Horde:** survive escalating infected waves while managing noise, ammunition, fever, stamina, and rescue objectives.
- **Fog of War:** flashlight cones, proximity light, building shadows, and line-of-sight effects control visibility.
- **Stealth & Noise:** crouching, controlled movement, gunfire, alarms, and barricades affect how quickly hordes arrive.
- **Extraction:** endure 10 waves, defeat boss threats, and reach extraction—or choose Endless Mode to continue Wave 11+.
- **Districts:** Sector 7 — Suburbs offers balanced loot and open sightlines; Sector 9 — Industrial Yard adds tighter alleys, more scrap/planks and barrels, heavier horde pressure, and a Juggernaut boss.
- **Dawn Dilemmas:** 11 rotating bilingual risk/reward choices appear without repeating within a run.
- **Special Threats:** Breachers smash doors and barricades, Screamers telegraph and emit noise spikes that pull nearby hordes, and Juggernauts charge and slam doors.
- **Daily Seed:** run deterministic daily outbreaks or choose an unrestricted run seed.

## Playable Cast

- 4 operators: SWAT, Scout, Pyro, and Medic
- 12 weapons across melee and firearm classes
- Rescue characters, named Safehouse/Clinic/Diner/Hardware/Police landmarks
- English and Vietnamese UI/localization

## Controls

| Action | Keyboard / Pointer |
|---|---|
| Move | WASD or arrow keys |
| Crouch / stealth | Ctrl or C |
| Sprint / shove | Shift / Space |
| Search / interact / open door | F |
| Barricade door | Hold B |
| Reload | R |
| Throw tool | E |
| Quick heal | Q |
| Aim | Mouse / aim mode button |
| Pause | Esc |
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

The executable verification scene is [tests/verify_game.gd](tests/verify_game.gd). It validates lobby bounds, 64x64 SpriteFrames, roster animations, HUD, Wave/Dawn state, zombies, houses, and portal-safe fallbacks.

## Web Export

```bash
./export_web.sh
./export_web.sh crazygames
./export_web.sh poki
./scripts/dev_verify.sh
```

`dev_verify.sh` imports assets, runs CI, exports the Web build, synchronizes PCK metadata, and captures Playwright screenshots.

## itch.io / Web Portals

- Deploy target: `locionic/z-survivor-outbreak:html5`
- Override with `ITCH_TARGET=owner/channel ./scripts/deploy_itch.sh`
- CrazyGames and Poki SDK hooks are optional; itch.io and local web builds use the same no-SDK fallback.
- Meta progression uses `user://z_survivor_save.cfg`, mirrored to `localStorage` in Web builds.

## Verification

```bash
./scripts/ci.sh
./scripts/dev_verify.sh
python3 tools/ai_dev/qa_visual.py --dry-run
```
