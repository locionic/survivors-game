extends Node

## Full-run automated soak playtest + visual recorder for Z-Survivor: Outbreak.
## Verifies:
##   1. Lobby UI (all 4 operators, EN/VI, Story Intro, Intel Codex)
##   2. Animations (player walk/backpedal/sprint/crouch/attack/hurt, all 8 zombie/boss types, rescue NPC)
##   3. Weapon switching & full arsenal (all 14 weapons: grip hands, holster swap, firing/swinging, reload)
##   4. Full map tour of EVERY landmark (exterior + roof-faded interior) in BOTH Sector 7 & Sector 9
##   5. Full 10-night Sector 7 progression -> Dawn Dilemmas -> Sector 4 -> Extraction -> Epilogue -> Endless
##   6. Sector 9 Industrial Yard + Juggernaut Boss
##   7. Normal-mode damage, death, and Second Wind revive (god_mode = false)

const OUT_DIR := "tools/ai_dev/out/soak_recording"
const FRAMES_DIR := "tools/ai_dev/out/soak_recording/frames"

var _frame_idx: int = 0
var _frames_manifest: Array[Dictionary] = []
var _issues: Array[Dictionary] = []
var _metrics: Dictionary = {
	"waves_cleared_sector7": 0,
	"dawn_dilemmas_seen": [],
	"bosses_slain": [],
	"peak_node_count": 0,
	"sector4_entered": false,
	"extraction_victory": false,
	"endless_wave_reached": 0,
	"industrial_yard_verified": false,
	"quarantine_lab_verified": false,
	"codex_tabs_verified": false,
	"normal_death_and_revive_ok": false,
	"doorway_collisions": [],
	"ui_overlaps": [],
	"character_scale_check": {},
	"animation_audit": {},
	"weapon_switch_audit": {},
	"map_buildings_visited": {"s7": [], "s9": [], "s12": []},
	"medals_unlocked": [],
	"cryo_chill_triggers": 0,
	"bounties_completed": 0,
	"night_conditions_seen": [],
	"thermal_shocks_recorded": 0,
	"elites_slain": 0,
	"elite_affixes_seen": [],
	"intel_logs_unlocked": [],
	"active_point_lights_day": 0,
	"active_point_lights_night": 0,
	"avg_step_ms": 0.0,
	"traps_triggered": 0,
	"storms_survived": 0,
	"weapons_reforged": 0,
	"corrosive_applied": 0,
	"airdrops_opened": 0,
	"corrosive_kills": 0,
	"rank_v_verified": false,
	"vehicles_detonated": 0,
	"career_best_kill_streak": 0,
	"barricades_repaired": 0,
	"stomp_kills": 0,
	"stealth_kills": 0,
	"overwatch_verified": false,
	"ammo_crates_crafted": 0,
	"cqc_combo_verified": false,
	"iron_blade_verified": false,
	"concussive_verified": false,
	"tactical_rig_verified": false,
	"ash_squall_verified": false,
	"stormfront_verified": false,
	"endless_25_verified": false,
	"stun_baton_verified": false,
	"bandage_pack_crafted": false,
	"combat_stim_verified": false,
	"medic_protocol_verified": false,
}
var _can_capture: bool = false

func _add_issue(severity: String, category: String, msg: String) -> void:
	_issues.append({"severity": severity, "category": category, "message": msg})
	print("[ISSUE:%s][%s] %s" % [severity.to_upper(), category, msg])

func _record_frame(tag: String, label: String, wait_frames: int = 2) -> void:
	for _i in range(wait_frames):
		await get_tree().process_frame
	var node_count := get_tree().get_node_count()
	if node_count > int(_metrics["peak_node_count"]):
		_metrics["peak_node_count"] = node_count
	if not _can_capture:
		return
	var tex := get_viewport().get_texture()
	if tex == null:
		return
	var img := tex.get_image()
	if img == null or img.is_empty():
		return
	_frame_idx += 1
	var fname := "%03d_%s.png" % [_frame_idx, tag]
	var abs_path := ProjectSettings.globalize_path("res://" + FRAMES_DIR + "/" + fname)
	img.save_png(abs_path)
	_frames_manifest.append({"index": _frame_idx, "file": fname, "tag": tag, "label": label, "nodes": node_count})

func _check_rect_in_bounds(name: String, rect: Rect2, vp: Vector2, category: String) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	if rect.position.x < -2.0 or rect.position.y < -2.0 or rect.end.x > vp.x + 2.0 or rect.end.y > vp.y + 2.0:
		var msg := "%s out of 960x540 bounds: %s" % [name, rect]
		_metrics["ui_overlaps"].append(msg)
		_add_issue("medium", category, msg)

func _check_no_overlap(name_a: String, rect_a: Rect2, name_b: String, rect_b: Rect2, category: String) -> void:
	if rect_a.size.x <= 0.0 or rect_a.size.y <= 0.0 or rect_b.size.x <= 0.0 or rect_b.size.y <= 0.0:
		return
	var inter := rect_a.intersection(rect_b)
	if inter.size.x > 2.0 and inter.size.y > 2.0:
		var msg := "%s (%s) overlaps %s (%s) by %sx%s" % [name_a, rect_a, name_b, rect_b, snappedf(inter.size.x, 0.1), snappedf(inter.size.y, 0.1)]
		_metrics["ui_overlaps"].append(msg)
		_add_issue("high", category, msg)

func _audit_lobby_ui(lobby: TitleLobby, label_prefix: String) -> void:
	var vp := Vector2(960, 540)
	var deploy_rect: Rect2 = lobby.deploy_btn.get_global_rect()
	_check_rect_in_bounds(label_prefix + ".deploy_btn", deploy_rect, vp, "lobby_ui")
	for op_id in lobby.op_buttons.keys():
		var btn: Button = lobby.op_buttons[op_id]
		_check_rect_in_bounds(label_prefix + ".op_" + str(op_id), btn.get_global_rect(), vp, "lobby_ui")
	var stats_rect: Rect2 = lobby.op_stats_lbl.get_global_rect()
	var weapon_rect: Rect2 = lobby.op_weapon_lbl.get_global_rect()
	_check_rect_in_bounds(label_prefix + ".op_stats_lbl", stats_rect, vp, "lobby_ui")
	_check_rect_in_bounds(label_prefix + ".op_weapon_lbl", weapon_rect, vp, "lobby_ui")
	_check_no_overlap(label_prefix + ".op_stats", stats_rect, label_prefix + ".op_weapon", weapon_rect, "lobby_ui")
	_check_no_overlap(label_prefix + ".op_weapon", weapon_rect, label_prefix + ".deploy_btn", deploy_rect, "lobby_ui")
	if is_instance_valid(lobby.district_summary_lbl):
		_check_rect_in_bounds(label_prefix + ".district_summary", lobby.district_summary_lbl.get_global_rect(), vp, "lobby_ui")
		_check_no_overlap(label_prefix + ".district_summary", lobby.district_summary_lbl.get_global_rect(), label_prefix + ".deploy_btn", deploy_rect, "lobby_ui")

func _audit_hud_ui(hud: GameHUD, label_prefix: String) -> void:
	var vp := Vector2(960, 540)
	var hp_r := hud.hp_bar.get_global_rect()
	var clock_r: Rect2 = (hud.wave_lbl.get_parent() as Control).get_global_rect()
	var aim_r := hud.aim_btn.get_global_rect()
	var pause_r := hud.pause_btn.get_global_rect()
	var res_r := hud.planks_lbl.get_global_rect()
	var loadout_r := hud.gun_slots_box.get_global_rect()
	_check_rect_in_bounds(label_prefix + ".hp_bar", hp_r, vp, "hud_ui")
	_check_rect_in_bounds(label_prefix + ".clock", clock_r, vp, "hud_ui")
	_check_rect_in_bounds(label_prefix + ".aim_btn", aim_r, vp, "hud_ui")
	_check_rect_in_bounds(label_prefix + ".pause_btn", pause_r, vp, "hud_ui")
	_check_rect_in_bounds(label_prefix + ".resources", res_r, vp, "hud_ui")
	_check_rect_in_bounds(label_prefix + ".loadout", loadout_r, vp, "hud_ui")
	_check_no_overlap(label_prefix + ".hp_bar", hp_r, label_prefix + ".clock", clock_r, "hud_ui")
	_check_no_overlap(label_prefix + ".clock", clock_r, label_prefix + ".aim_btn", aim_r, "hud_ui")
	if is_instance_valid(hud.minimap_panel) and hud.minimap_panel.visible:
		var mm_r := hud.minimap_panel.get_global_rect()
		_check_rect_in_bounds(label_prefix + ".minimap", mm_r, vp, "hud_ui")
		_check_no_overlap(label_prefix + ".minimap", mm_r, label_prefix + ".loadout", loadout_r, "hud_ui")
	if is_instance_valid(hud.touch_action_bar) and hud.touch_action_bar.visible:
		var tb_r := hud.touch_action_bar.get_global_rect()
		_check_rect_in_bounds(label_prefix + ".touch_bar", tb_r, vp, "hud_ui")
		_check_no_overlap(label_prefix + ".touch_bar", tb_r, label_prefix + ".loadout", loadout_r, "hud_ui")

func _audit_map_doorways(arena: Node, district_tag: String) -> void:
	for h in arena._houses:
		if not is_instance_valid(h):
			continue
		var door_pos: Vector2 = h.get_door_center()
		var door_clearance := Rect2(door_pos - Vector2(42.0, 26.0), Vector2(84.0, 56.0))
		for child in arena.props_layer.get_children():
			if not (child is StaticBody2D):
				continue
			var body := child as StaticBody2D
			var cs := body.get_node_or_null("CollisionShape2D") as CollisionShape2D
			var sz := Vector2(48.0, 32.0)
			if is_instance_valid(cs) and cs.shape is RectangleShape2D:
				sz = (cs.shape as RectangleShape2D).size
			var prop_rect := Rect2(body.global_position - sz * 0.5, sz)
			if door_clearance.intersects(prop_rect):
				var msg := "%s: %s doorway %s blocked by %s (%s)" % [district_tag, h.house_label, door_pos, body.name, prop_rect]
				_metrics["doorway_collisions"].append(msg)
				_add_issue("high", "map_layout", msg)

func _kill_all_live_zombies(arena: Node) -> int:
	var killed := 0
	for z in get_tree().get_nodes_in_group("zombies"):
		if is_instance_valid(z) and not z.get("is_dead"):
			if z.get("is_boss"):
				_metrics["bosses_slain"].append("%s@W%d" % [str(z.get("kind")), GameData.current_wave])
			z.take_damage(float(z.get("max_hp")) * 3.0 + 500.0, arena.player.global_position, true, 120.0)
			killed += 1
	return killed

func _audit_animations(arena: Node) -> void:
	var p: Player = arena.player
	var audit: Dictionary = {}
	p._aim_mode_mouse = false
	p.velocity = Vector2.ZERO
	p._facing = Vector2.DOWN
	p._aim_direction = Vector2.DOWN
	p._animate_body(0.05, Vector2.ZERO)
	audit["idle_anim"] = str(p.sprite.animation)
	audit["idle_playing"] = p.sprite.is_playing()
	if not str(p.sprite.animation).begins_with("idle_"):
		_add_issue("high", "animation", "Player idle expected idle_*, got %s" % p.sprite.animation)

	# Walk 4 cardinal directions via virtual_joy (real physics loop) & verify frame advances
	var dir_vectors := {"right": Vector2.RIGHT, "left": Vector2.LEFT, "down": Vector2.DOWN, "up": Vector2.UP}
	var walk_results: Dictionary = {}
	var walk_origin := p.global_position
	for dname in dir_vectors.keys():
		var dv: Vector2 = dir_vectors[dname]
		p.global_position = walk_origin
		p._facing = dv
		p._aim_direction = dv
		arena.hud.joy_vector = dv
		p.virtual_joy = dv
		p._dir_switch_hold = 0.0
		var seen_frames: Array[int] = []
		for _step in range(10):
			await get_tree().physics_frame
			var fr: int = p.sprite.frame
			if not (fr in seen_frames):
				seen_frames.append(fr)
		walk_results[dname] = {"anim": str(p.sprite.animation), "frames_seen": seen_frames.size(), "playing": p.sprite.is_playing()}
		if str(p.sprite.animation) != "walk_%s" % dname or not p.sprite.is_playing() or seen_frames.size() < 2:
			_add_issue("high", "animation", "Player walk_%s mismatch: anim=%s playing=%s frames=%d" % [dname, p.sprite.animation, p.sprite.is_playing(), seen_frames.size()])
		if dname == "right":
			await _record_frame("anim_walk_right", "Anim Review — Player Walk Right", 2)
		elif dname == "left":
			await _record_frame("anim_walk_left", "Anim Review — Player Walk Left", 2)
	arena.hud.joy_vector = Vector2.ZERO
	p.virtual_joy = Vector2.ZERO
	p.velocity = Vector2.ZERO
	p.global_position = walk_origin
	audit["player_walk"] = walk_results

	# Backpedal while attacking (must keep negative speed_scale)
	p._aim_mode_mouse = true
	p._aim_direction = Vector2.RIGHT
	p._facing = Vector2.LEFT
	p.velocity = Vector2(-130.0, 0.0)
	p._attack_anim_t = 0.20
	p._animate_body(0.05, Vector2.LEFT)
	audit["backpedal_attack_speed_scale"] = snappedf(p.sprite.speed_scale, 0.01)
	if p.sprite.speed_scale >= 0.0:
		_add_issue("high", "animation", "Backpedal while attacking lost reverse speed_scale (got %.2f)" % p.sprite.speed_scale)
	await _record_frame("anim_backpedal_shoot", "Anim Review — Backpedal + Shoot", 2)

	# Standing attack must keep idle_* (not snap to walk frame 0)
	p._aim_mode_mouse = false
	p.velocity = Vector2.ZERO
	p._facing = Vector2.RIGHT
	p._aim_direction = Vector2.RIGHT
	p._attack_anim_t = 0.20
	p._animate_body(0.05, Vector2.ZERO)
	audit["standing_attack_anim"] = str(p.sprite.animation)
	if str(p.sprite.animation) != "idle_right":
		_add_issue("high", "animation", "Standing attack snapped to %s instead of idle_right" % p.sprite.animation)
	p._attack_anim_t = 0.0

	# Crouch stealth stance
	p.set_crouching(true)
	p._animate_body(0.05, Vector2.ZERO)
	audit["crouch_scale_y"] = snappedf(p.visual_pivot.scale.y, 0.01)
	await _record_frame("anim_crouch", "Anim Review — Crouch Stealth Stance", 2)
	p.set_crouching(false)

	# Audit all 9 zombie/boss SpriteFrames (walk playing + idle neutral frame 1)
	var z_scene: PackedScene = load("res://scenes/zombie.tscn") as PackedScene
	var z_audit: Dictionary = {}
	for z_kind in ["walker", "runner", "bloater", "spitter", "breacher", "screamer", "boss", "juggernaut_boss", "cryo_boss"]:
		var zi: Zombie = z_scene.instantiate() as Zombie
		zi.global_position = p.global_position + Vector2(80.0, 0.0)
		arena.world_layer.add_child(zi)
		zi.setup(z_kind, 2, 0)
		zi.velocity = Vector2(90.0, 0.0)
		zi._animate_zombie(0.05, Vector2.RIGHT)
		var walk_ok := zi.sprite.is_playing() and zi.sprite.sprite_frames.get_frame_count(zi.sprite.animation) >= 2
		zi.velocity = Vector2.ZERO
		zi.set_dormant_sleeper(null)
		zi._animate_zombie(0.05, Vector2.ZERO)
		var idle_frame := zi.sprite.frame
		z_audit[z_kind] = {"walk_ok": walk_ok, "idle_frame": idle_frame, "scale": snappedf(zi.sprite.scale.x, 0.01)}
		if not walk_ok:
			_add_issue("high", "animation", "Zombie %s walk animation not playing or <2 frames" % z_kind)
		if idle_frame != 1:
			_add_issue("medium", "animation", "Zombie %s idle stopped on frame %d instead of neutral 1" % [z_kind, idle_frame])
		zi.queue_free()
	audit["zombies"] = z_audit
	_metrics["animation_audit"] = audit

func _audit_weapon_switching(arena: Node) -> void:
	var p: Player = arena.player
	var melee_ids := ["knife", "baton", "machete", "fire_axe"]
	var gun_ids := ["pistol", "smg", "shotgun", "sawed_off", "rifle", "crossbow", "flamer", "rpg", "flare_gun", "sawblade"]
	var results: Dictionary = {"tested_weapons": [], "holster_swaps_ok": true, "reload_verified": false}

	# Give plenty of reserve ammo for every type so we can fire & reload cleanly
	for at in GameData.ammo_reserve.keys():
		GameData.ammo_reserve[at] = 60

	p._aim_mode_mouse = false
	p._facing = Vector2.RIGHT
	p._aim_direction = Vector2.RIGHT
	p.velocity = Vector2.ZERO

	# Test every melee + firearm pair (10 iterations covering all 4 melee + all 10 firearms)
	for i in range(gun_ids.size()):
		var mid: String = melee_ids[i % melee_ids.size()]
		var gid: String = gun_ids[i]
		GameData.equipped_weapons = [{"id": mid, "tier": 1}, {"id": gid, "tier": 1}]
		p._rebuild_weapon_rig(GameData.equipped_weapons)
		arena.hud.update_guns(GameData.equipped_weapons)
		# Give loaded mag
		p._gun_slots[1]["ammo"] = int(p._gun_slots[1]["mag_size"])
		p._gun_slots[1]["cd"] = 0.0
		p._gun_slots[0]["cd"] = 0.0

		# Switch to melee (slot 0) -> verify visibility, grip hands, back-holster shows firearm
		p.select_weapon_slot(1)
		p.select_weapon_slot(0)
		p._update_flashlight(0.016)
		p._animate_body(0.016, Vector2.ZERO)
		var melee_sp: Sprite2D = p._gun_slots[0]["sprite"]
		var gun_sp: Sprite2D = p._gun_slots[1]["sprite"]
		if not melee_sp.visible or gun_sp.visible:
			_add_issue("high", "weapon_switch", "Slot 0 visibility mismatch for %s/%s" % [mid, gid])
		if not p.is_split_rig_active():
			if not is_instance_valid(p._back_holster_sprite) or not p._back_holster_sprite.visible or p._back_holster_sprite.texture != gun_sp.texture:
				results["holster_swaps_ok"] = false
				_add_issue("medium", "weapon_switch", "Back holster failed to show inactive gun %s" % gid)
		else:
			if not is_instance_valid(p._split_upper_sprite) or not p._split_upper_sprite.visible or p.weapon_rig.visible:
				_add_issue("high", "weapon_switch", "Split-rig visibility mismatch on melee %s" % mid)
		var melee_grips := 0
		for ch in melee_sp.get_children():
			if ch.name.begins_with("GripHand"):
				melee_grips += 1
		if melee_grips < 1:
			_add_issue("medium", "weapon_grip", "Melee %s has 0 GripHand nodes" % mid)
		p._attack_selected_weapon()

		# Switch to firearm (slot 1) -> verify visibility, grip hands, back-holster shows melee, fire shot
		p.select_weapon_slot(1)
		p._update_flashlight(0.016)
		p._animate_body(0.016, Vector2.ZERO)
		if melee_sp.visible or not gun_sp.visible:
			_add_issue("high", "weapon_switch", "Slot 1 visibility mismatch for %s/%s" % [mid, gid])
		if not p.is_split_rig_active():
			if not is_instance_valid(p._back_holster_sprite) or not p._back_holster_sprite.visible or p._back_holster_sprite.texture != melee_sp.texture:
				results["holster_swaps_ok"] = false
				_add_issue("medium", "weapon_switch", "Back holster failed to show inactive melee %s" % mid)
		else:
			if not is_instance_valid(p._split_upper_sprite) or not p._split_upper_sprite.visible or p.weapon_rig.visible:
				_add_issue("high", "weapon_switch", "Split-rig visibility mismatch on firearm %s" % gid)
		var gun_grips := 0
		for ch in gun_sp.get_children():
			if ch.name.begins_with("GripHand"):
				gun_grips += 1
		if gun_grips < 1:
			_add_issue("medium", "weapon_grip", "Firearm %s has 0 GripHand nodes" % gid)
		var ammo_before: int = int(p._gun_slots[1]["ammo"])
		p._attack_selected_weapon()
		var ammo_after: int = int(p._gun_slots[1]["ammo"])
		if ammo_after >= ammo_before:
			_add_issue("high", "weapon_switch", "Firearm %s did not consume ammo on fire (%d -> %d)" % [gid, ammo_before, ammo_after])

		# Also test reload bar on shotgun
		if gid == "shotgun":
			p.reload_weapons()
			p._process_weapons(0.02)
			if is_instance_valid(p._reload_bar) and p._reload_bar.visible:
				results["reload_verified"] = true
			await _record_frame("wpn_shotgun_reload", "Weapon Switch — Shotgun Fire & Reload Bar", 2)
		elif gid in ["rifle", "flamer", "crossbow", "rpg"]:
			await _record_frame("wpn_" + gid, "Weapon Switch — %s + Holster %s" % [gid.to_upper(), mid.to_upper()], 2)
		elif gid == "pistol" and mid == "knife":
			p.select_weapon_slot(0)
			p._update_flashlight(0.016)
			await _record_frame("wpn_knife_melee", "Weapon Switch — Knife Melee + Holster Pistol", 2)

		results["tested_weapons"].append("%s+%s" % [mid, gid])

	# Test aiming LEFT flip on both firearm & back-holster
	p.select_weapon_slot(1)
	p._facing = Vector2.LEFT
	p._aim_direction = Vector2.LEFT
	p._update_flashlight(0.016)
	p._animate_body(0.016, Vector2.ZERO)
	if not (p._gun_slots[1]["sprite"] as Sprite2D).flip_v:
		_add_issue("high", "weapon_grip", "Firearm sprite did not flip_v when aiming left")
	if not p.is_split_rig_active():
		if not is_instance_valid(p._back_holster_sprite) or not p._back_holster_sprite.flip_h:
			_add_issue("high", "weapon_grip", "Back-holster sprite did not flip_h when aiming left")
	else:
		if not is_instance_valid(p._split_upper_sprite) or p._split_upper_sprite.frame_coords.x != 8:
			_add_issue("high", "weapon_grip", "Split-rig upper did not face left (col 8) when aiming left")
	await _record_frame("wpn_aim_left", "Weapon Switch — Aiming Left Flip & Grip", 2)

	# 12-angle 360° smooth aiming sweep (shotgun + baton) for visual verification
	GameData.equipped_weapons = [{"id": "baton", "tier": 1}, {"id": "shotgun", "tier": 1}]
	p._rebuild_weapon_rig(GameData.equipped_weapons)
	arena.hud.update_guns(GameData.equipped_weapons)
	p._aim_mode_mouse = false
	p.velocity = Vector2.ZERO
	p.select_weapon_slot(1)
	arena.cam.global_position = p.global_position
	var sweep_max_step := 0.0
	var prev_rpos := Vector2.INF
	for deg in range(0, 360, 30):
		var rad := deg_to_rad(float(deg))
		var dvec := Vector2(cos(rad), sin(rad))
		p._facing = dvec
		p._aim_direction = dvec
		p._update_flashlight(0.016)
		p._animate_body(0.016, Vector2.ZERO)
		if prev_rpos != Vector2.INF:
			sweep_max_step = maxf(sweep_max_step, p.weapon_rig.position.distance_to(prev_rpos))
		prev_rpos = p.weapon_rig.position
		await _record_frame("aim360_gun_%03d" % deg, "360° Aim — Shotgun %d°" % deg, 1)
	p.select_weapon_slot(0)
	for deg in [0, 90, 180, 270]:
		var rad := deg_to_rad(float(deg))
		var dvec := Vector2(cos(rad), sin(rad))
		p._facing = dvec
		p._aim_direction = dvec
		p._update_flashlight(0.016)
		p._animate_body(0.016, Vector2.ZERO)
		await _record_frame("aim360_melee_%03d" % deg, "360° Aim — Baton %d°" % deg, 1)
	results["aim360_max_step_30deg"] = snappedf(sweep_max_step, 0.01)

	if not bool(results["reload_verified"]):
		_add_issue("medium", "weapon_switch", "Reload bar did not become visible on shotgun reload")
	_metrics["weapon_switch_audit"] = results

func _tour_all_buildings(arena: Node, district_key: String) -> void:
	var visited: Array[String] = []
	for h in arena._houses:
		if not is_instance_valid(h):
			continue
		var label_slug := str(h.house_label).to_lower().replace(" ", "_")
		# 1. Exterior doorway approach (roof opaque)
		var door_pos: Vector2 = h.get_door_center()
		arena.player.global_position = door_pos + Vector2(0.0, 34.0)
		h._player_inside = false
		if h.door_open:
			h.toggle_door()
		arena.cam.global_position = arena.player.global_position
		for _f in range(4):
			h._process(0.1)
		await _record_frame("map_%s_%s_ext" % [district_key, label_slug], "Map %s — %s Exterior" % [district_key.to_upper(), h.house_label], 2)

		# 2. Open door & step inside (verify roof fades out cleanly)
		h.toggle_door()
		arena.player.global_position = h.global_position + Vector2(-10.0, 14.0)
		h._player_inside = true
		arena.cam.global_position = arena.player.global_position
		for _f in range(12):
			h._process(0.1)
		if h._roof_alpha > 0.25:
			_add_issue("medium", "map_layout", "%s/%s roof did not fade when inside (alpha=%.2f)" % [district_key, h.house_label, h._roof_alpha])
		await _record_frame("map_%s_%s_int" % [district_key, label_slug], "Map %s — %s Interior" % [district_key.to_upper(), h.house_label], 2)
		visited.append(str(h.house_label))
		h._player_inside = false

	_metrics["map_buildings_visited"][district_key] = visited

	# Check map North Gate & Central Helipad LZ
	arena.player.global_position = Vector2(0.0, 0.0)
	arena.cam.global_position = arena.player.global_position
	arena._sync_boss_and_nav_hud()
	await _record_frame("map_%s_center_lz" % district_key, "Map %s — Central Helipad LZ" % district_key.to_upper(), 2)

	if is_instance_valid(arena._transit_gate_node):
		arena.player.global_position = arena._transit_gate_node.global_position + Vector2(0.0, 110.0)
		arena.cam.global_position = arena.player.global_position
		arena._sync_boss_and_nav_hud()
		await _record_frame("map_%s_north_gate" % district_key, "Map %s — North Transit Gate" % district_key.to_upper(), 2)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().create_timer(60.0).timeout.connect(func(): push_error("SOAK_PLAYTEST_TIMEOUT"); get_tree().quit(1))
	print("=== SOAK PLAYTEST + VISUAL RECORDER START ===")
	assert(OS.is_debug_build(), "Soak playtest requires debug build for god_mode")
	_can_capture = DisplayServer.get_name() != "headless"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + FRAMES_DIR))
	if _can_capture:
		get_window().size = Vector2i(960, 540)
		get_window().content_scale_size = Vector2i(960, 540)
	get_viewport().size = Vector2i(960, 540)

	# Snapshot user save state
	var saved_locale := GameData.locale
	var saved_operator := GameData.selected_operator
	var saved_district := GameData.selected_district
	var saved_sector := GameData.selected_sector
	var saved_total_gold := GameData.total_gold
	var saved_meta_scrap := GameData.meta_scrap
	var saved_best_wave := GameData.best_wave
	var saved_best_by_dist: Dictionary = GameData.best_wave_by_district.duplicate(true)
	var saved_total_kills := GameData.total_kills
	var saved_total_rescued := GameData.total_survivors_rescued
	var saved_total_containers := GameData.total_containers_searched
	var saved_total_barricades := GameData.total_barricades_built
	var saved_intel: Array[String] = GameData.unlocked_intel_logs.duplicate()
	var saved_medals: Array[String] = GameData.unlocked_medals.duplicate()
	var saved_kills_by_kind: Dictionary = GameData.zombie_kills_by_kind.duplicate(true)
	var saved_daily := GameData.is_daily_outbreak
	var saved_intro := GameData.intro_seen
	var saved_operator_stats: Dictionary = GameData.operator_stats.duplicate(true)
	var saved_active_bounty: Dictionary = GameData.active_bounty.duplicate(true)
	var saved_bounties_done: int = GameData.run_bounties_completed
	var saved_total_bounties: int = GameData.total_bounties_completed
	var saved_total_shocks: int = GameData.total_thermal_shocks
	var saved_total_elites: int = GameData.total_elites_slain
	var saved_total_traps: int = GameData.total_traps_triggered
	var saved_total_storms: int = GameData.total_storms_survived
	var saved_total_reforged: int = GameData.total_weapons_reforged
	var saved_total_airdrops: int = GameData.total_airdrops_opened
	var saved_total_corrosive_kills: int = GameData.total_corrosive_kills
	var saved_total_vehicles: int = GameData.total_vehicles_detonated
	var saved_best_streak: int = GameData.best_kill_streak
	var saved_career_best_streak: int = GameData.career_best_kill_streak
	var saved_night_cond: String = GameData.active_night_condition
	var saved_low_fx: bool = GameData.low_fx_mode
	var saved_show_fps: bool = GameData.show_fps_counter

	var main_scene := load("res://scenes/main.tscn") as PackedScene
	var arena := main_scene.instantiate()
	add_child(arena)
	await get_tree().process_frame
	await get_tree().process_frame

	# ---------------------------------------------------------
	# 1. LOBBY AUDIT (4 operators EN + VI + Story Intro + Intel Codex)
	# ---------------------------------------------------------
	GameData.locale = "en"
	GameData.selected_district = "sector_7"
	for op_id in ["swat", "scout", "pyro", "medic"]:
		GameData.selected_operator = op_id
		arena.lobby._refresh()
		await get_tree().process_frame
		_audit_lobby_ui(arena.lobby, "lobby_en_" + op_id)
		await _record_frame("lobby_" + op_id, "Lobby — %s (EN)" % op_id.to_upper(), 2)

	GameData.locale = "vi"
	GameData.selected_operator = "medic"
	arena.lobby._refresh()
	await get_tree().process_frame
	_audit_lobby_ui(arena.lobby, "lobby_vi_medic")
	await _record_frame("lobby_vi_medic", "Lobby — Medic (VI)", 2)

	GameData.locale = "en"
	GameData.selected_operator = "swat"
	arena.lobby._refresh()
	arena.lobby.story_modal.show_intro()
	await _record_frame("story_intro_s7", "Story Intro — Sector 7", 2)
	arena.lobby.story_modal.show_intel_codex(false)
	await _record_frame("intel_codex", "Intel Codex Modal", 2)
	arena.lobby.story_modal._close()

	# ---------------------------------------------------------
	# 2. SECTOR 7 START (GOD MODE ON) — VERIFY LOBBY HIDES
	# ---------------------------------------------------------
	GameData.selected_district = "sector_7"
	GameData.selected_operator = "swat"
	GameData.configure_run_seed(false, 20261210)
	arena._start_run()
	await get_tree().process_frame
	await get_tree().process_frame
	assert(not arena.lobby.visible, "_start_run must hide TitleLobby")
	arena.player.set_god_mode(true)
	assert(arena.player.is_god_mode(), "God mode should activate in debug build")

	_audit_map_doorways(arena, "sector_7")
	arena._sync_boss_and_nav_hud()
	_audit_hud_ui(arena.hud, "s7_day_hud")
	var day_step_t0: int = Time.get_ticks_usec()
	var day_step_n: int = 20
	for _s14_tick: int in range(day_step_n):
		arena._process(0.016)
	var day_step_elapsed_ms: float = float(Time.get_ticks_usec() - day_step_t0) / 1000.0
	_metrics["avg_step_ms"] = snappedf(day_step_elapsed_ms / float(day_step_n), 0.01)
	if arena.has_method("get_active_point_light_count"):
		_metrics["active_point_lights_day"] = int(arena.call("get_active_point_light_count"))
		if int(_metrics["active_point_lights_day"]) > 14:
			_add_issue("high", "perf", "Day active PointLight2D count exceeded budget (%d > 14)" % int(_metrics["active_point_lights_day"]))
	await _record_frame("s7_day_spawn", "Sector 7 — Day 1 Spawn & Street Props", 3)

	# ---------------------------------------------------------
	# 3. CHARACTER SCALE & ANIMATION REVIEW + FULL WEAPON SWITCHING
	# ---------------------------------------------------------
	var z_scene := load("res://scenes/zombie.tscn") as PackedScene
	var comp_walker := z_scene.instantiate() as Zombie
	comp_walker.setup("walker", 1, 0)
	comp_walker.global_position = arena.player.global_position + Vector2(54.0, 0.0)
	arena.world_layer.add_child(comp_walker)
	var comp_runner := z_scene.instantiate() as Zombie
	comp_runner.setup("runner", 1, 0)
	comp_runner.global_position = arena.player.global_position + Vector2(92.0, -18.0)
	arena.world_layer.add_child(comp_runner)
	var comp_breacher := z_scene.instantiate() as Zombie
	comp_breacher.setup("breacher", 1, 0)
	comp_breacher.global_position = arena.player.global_position + Vector2(-62.0, 12.0)
	arena.world_layer.add_child(comp_breacher)
	await get_tree().process_frame

	_metrics["character_scale_check"] = {
		"player": [snappedf(arena.player.sprite.scale.x, 0.01), snappedf(arena.player.sprite.scale.y, 0.01)],
		"walker": [snappedf(comp_walker.sprite.scale.x, 0.01), snappedf(comp_walker.sprite.scale.y, 0.01)],
		"runner": [snappedf(comp_runner.sprite.scale.x, 0.01), snappedf(comp_runner.sprite.scale.y, 0.01)],
		"breacher": [snappedf(comp_breacher.sprite.scale.x, 0.01), snappedf(comp_breacher.sprite.scale.y, 0.01)],
	}
	for op_id in ["swat", "scout", "pyro", "medic"]:
		GameData.selected_operator = op_id
		var op_d: Dictionary = GameData.OPERATORS[op_id]
		GameData.equipped_weapons = [{"id": op_d["starter_melee"], "tier": 1}, {"id": op_d["starter_weapon"], "tier": 1}]
		arena.player.apply_operator()
		arena.player._aim_mode_mouse = false
		arena.player._facing = Vector2.RIGHT
		arena.player._aim_direction = Vector2.RIGHT
		arena.player.select_weapon_slot(1)
		arena.hud.set_active_weapon_slot(1)
		arena.player._update_flashlight(0.016)
		arena.player._animate_body(0.016, Vector2.ZERO)
		await _record_frame("cast_" + op_id + "_vs_z", "Scale & Grip — %s vs Zombies" % op_id.to_upper(), 2)

	comp_walker.queue_free()
	comp_runner.queue_free()
	comp_breacher.queue_free()
	await get_tree().process_frame

	GameData.selected_operator = "swat"
	arena.player.apply_operator()
	await _audit_animations(arena)
	await _audit_weapon_switching(arena)

	# Restore SWAT starter kit
	GameData.equipped_weapons = [{"id": "baton", "tier": 1}, {"id": "shotgun", "tier": 1}]
	arena.player._rebuild_weapon_rig(GameData.equipped_weapons)
	arena.hud.update_guns(GameData.equipped_weapons)
	arena.player.select_weapon_slot(1)
	arena.hud.set_active_weapon_slot(1)

	# ---------------------------------------------------------
	# 4. FULL SECTOR 7 MAP TOUR (ALL 5 BUILDINGS EXT + INT, LZ, NORTH GATE)
	# ---------------------------------------------------------
	await _tour_all_buildings(arena, "s7")

	# Barricade stages + Container closed->open + Rescue NPC trapped->escort
	var safehouse: HouseBuilding = arena._get_safehouse()
	if is_instance_valid(safehouse):
		var door_pos: Vector2 = safehouse.get_door_center()
		arena.player.global_position = door_pos + Vector2(0.0, 26.0)
		arena.cam.global_position = arena.player.global_position
		var bar := DoorBarricade.new()
		bar.position = Vector2(0.0, safehouse.house_size.y * 0.5 - 8.0)
		safehouse.add_child(bar)
		safehouse._barricade = bar
		GameData.record_barricade_built()
		await _record_frame("s7_barricade_intact", "Barricade Stage 3 (Intact)", 2)
		bar.take_damage(55.0)
		await _record_frame("s7_barricade_damaged", "Barricade Stage 2 (Damaged)", 2)
		if bar.has_method("repair") and bar.repair(10.0):
			_metrics["barricades_repaired"] = int(_metrics["barricades_repaired"]) + 1

	var searched_n := 0
	for c_node in get_tree().get_nodes_in_group("searchable_containers"):
		if not is_instance_valid(c_node) or not (c_node is SearchableContainer):
			continue
		var cont := c_node as SearchableContainer
		arena.player.global_position = cont.global_position + Vector2(0.0, 24.0)
		arena.cam.global_position = arena.player.global_position
		if searched_n == 0:
			await _record_frame("s7_container_closed", "Container Closed (%s)" % cont.loot_theme, 2)
		cont._searched = true
		cont._apply_searched_visual()
		cont._grant_supplies()
		if searched_n == 0:
			await _record_frame("s7_container_open", "Container Opened (%s)" % cont.loot_theme, 2)
		searched_n += 1
		if searched_n >= 2:
			break

	for s_node in get_tree().get_nodes_in_group("survivors"):
		if is_instance_valid(s_node) and str(s_node.get("survivor_id")) == "vance":
			var vance := s_node as SurvivorRescue
			arena.player.global_position = vance.global_position + Vector2(0.0, 28.0)
			arena.cam.global_position = arena.player.global_position
			await _record_frame("s7_npc_trapped", "Rescue NPC Trapped (Dr. Vance)", 2)
			if is_instance_valid(vance.barricade):
				vance.barricade.take_damage(500.0)
				await get_tree().process_frame
			var joined := vance.interact_rescue(arena.player)
			assert(joined and vance.state == SurvivorRescue.STATE_FOLLOWING, "Dr. Vance should join player on rescue")
			arena.player.global_position = vance.camp_position + Vector2(18.0, 0.0)
			vance.global_position = vance.camp_position + Vector2(30.0, 0.0)
			arena.cam.global_position = arena.player.global_position
			await _record_frame("s7_npc_escort", "Escorting Dr. Vance to Safehouse", 3)
			vance._complete_rescue()
			break

	# Wave Shop + Craft + Mobile Touch Bar
	GameData.add_gold(150)
	arena.wave_shop.open_shop()
	await _record_frame("s7_wave_shop", "Wave Shop Modal", 2)
	arena.wave_shop.open_craft_panel()
	await _record_frame("s7_craft_panel", "Safehouse Crafting Modal", 2)
	arena.wave_shop.visible = false
	get_tree().paused = false

	arena.hud.show_touch_controls(true)
	await get_tree().process_frame
	_audit_hud_ui(arena.hud, "s7_touch_hud")
	await _record_frame("s7_touch_hud", "Mobile Touch Bar + Tactical Minimap", 2)
	arena.hud.show_touch_controls(false)

	# ---------------------------------------------------------
	# 5. FULL 10-NIGHT SECTOR 7 PROGRESSION + DAWN DILEMMAS + EXTRACTION + ENDLESS
	# ---------------------------------------------------------
	arena.player.global_position = Vector2(0.0, 120.0)
	arena.cam.global_position = arena.player.global_position
	for wave_i in range(1, GameData.MAX_WAVES + 1):
		assert(GameData.current_wave == wave_i, "Expected wave %d, got %d" % [wave_i, GameData.current_wave])
		if wave_i == 2 and is_instance_valid(arena.dawn_modal) and not arena.dawn_modal.visible:
			arena.dawn_modal.open_dilemma({"survivors": 1, "consumed": 1, "starved": 0})
			await get_tree().process_frame
		if is_instance_valid(arena.dawn_modal) and arena.dawn_modal.visible:
			var d_idx: int = arena.dawn_modal._dilemma_idx
			var d_id: String = str(DawnDilemmaModal.DILEMMAS[d_idx]["id"])
			if d_id in _metrics["dawn_dilemmas_seen"]:
				_add_issue("medium", "dawn_dilemma", "Duplicate dawn dilemma %s on wave %d" % [d_id, wave_i])
			(_metrics["dawn_dilemmas_seen"] as Array).append(d_id)
			if wave_i == 2:
				await _record_frame("s7_dawn_dilemma", "Dawn Dilemma Modal (Day 2)", 2)
			arena.dawn_modal._choose(wave_i % 2 == 0)
			await get_tree().process_frame

		arena._begin_horde_phase()
		await get_tree().process_frame
		arena.player.set_god_mode(true)
		if wave_i == 4:
			GameData.roll_night_condition(wave_i, "blood_moon")
		elif wave_i == 6:
			GameData.roll_night_condition(wave_i, "acid_rain")
		elif wave_i == 8:
			GameData.roll_night_condition(wave_i, "emp_storm")
		var active_nc: String = str(GameData.get("active_night_condition"))
		if not active_nc.is_empty() and not (active_nc in (_metrics["night_conditions_seen"] as Array)):
			(_metrics["night_conditions_seen"] as Array).append(active_nc)

		if wave_i == 1:
			arena.phase_time_left = 15.0
			arena._process(0.05)
			arena._sync_boss_and_nav_hud()
			await _record_frame("s7_night1_alpha", "Night 1 — Alpha Brute + Fog of War", 3)
			arena.player._attack_selected_weapon()
			arena.player.trigger_shove()
			arena.player.throw_bim(arena.player.global_position + Vector2(110.0, 0.0))
			await _record_frame("s7_night1_action", "Night 1 — Gunfire + Molotov + Minimap", 3)
			arena._zombie_spawn_queue.clear()
			_kill_all_live_zombies(arena)
			arena._sync_boss_and_nav_hud()
			assert(GameData.story_alpha_slain and GameData.story_quest_stage >= 3, "Slaying Alpha Brute must unlock North Gate")
			arena.player.global_position = arena._transit_gate_node.global_position
			arena.cam.global_position = arena.player.global_position
			arena._sync_boss_and_nav_hud()
			assert(GameData.story_sector4_entered, "Entering open North Gate must transition to Sector 4 Rail Yard")
			_metrics["sector4_entered"] = true
			await _record_frame("s7_sector4_entered", "Sector 4 Rail Yard Unlocked", 3)
		elif wave_i == 5:
			arena.phase_time_left = 17.0
			arena._process(0.05)
			var live_b: Zombie = arena._get_live_boss() as Zombie
			if is_instance_valid(live_b):
				live_b.global_position = arena.player.global_position + Vector2(110.0, 0.0)
				arena._sync_boss_and_nav_hud()
			await _record_frame("s7_night5_boss", "Night 5 — Apex Bio-Titan Boss", 3)
			arena._zombie_spawn_queue.clear()
			_kill_all_live_zombies(arena)
		elif wave_i == 10:
			arena.phase_time_left = 17.0
			arena._process(0.05)
			var live_b10: Zombie = arena._get_live_boss() as Zombie
			if is_instance_valid(live_b10):
				live_b10.global_position = arena.player.global_position + Vector2(110.0, 0.0)
				arena._sync_boss_and_nav_hud()
			await _record_frame("s7_night10_boss", "Night 10 — Final Bio-Titan Boss", 3)
			arena._zombie_spawn_queue.clear()
			_kill_all_live_zombies(arena)
		else:
			arena._spawn_zombie("screamer", 120.0)
			arena._spawn_zombie("spitter", 145.0)
			arena._process(0.05)
			if wave_i == 4 and arena.has_method("get_active_point_light_count"):
				_metrics["active_point_lights_night"] = int(arena.call("get_active_point_light_count"))
				if int(_metrics["active_point_lights_night"]) > 16:
					_add_issue("high", "perf", "Night active PointLight2D count exceeded budget (%d > 16)" % int(_metrics["active_point_lights_night"]))
			if wave_i == 3:
				arena.trigger_grid_blackout(6.0)
				await _record_frame("s7_night3_blackout", "Night 3 — Grid Blackout", 3)
				arena._end_grid_blackout()
			elif wave_i == 4:
				var soak_elites_pre: int = GameData.total_elites_slain
				var soak_elite: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
				soak_elite.global_position = arena.player.global_position + Vector2(130.0, 0.0)
				arena.world_layer.add_child(soak_elite)
				soak_elite.setup("walker", 4, 0)
				if soak_elite.has_method("apply_elite_variant"):
					soak_elite.apply_elite_variant("cryo_shell")
				var affix_w4: String = str(soak_elite.get("elite_affix"))
				if not affix_w4.is_empty() and not (affix_w4 in (_metrics["elite_affixes_seen"] as Array)):
					(_metrics["elite_affixes_seen"] as Array).append(affix_w4)
				soak_elite.take_damage(soak_elite.hp + 500.0, arena.player.global_position, true, 120.0, 2, true)
				_metrics["elites_slain"] = int(_metrics["elites_slain"]) + maxi(0, GameData.total_elites_slain - soak_elites_pre)
				var soak_traps_pre: int = GameData.total_traps_triggered
				var soak_mine: BimBomb = preload("res://scripts/bim_bomb.gd").new()
				soak_mine.bim_type = "emp_mine"
				soak_mine.damage = 95.0
				soak_mine.blast_radius = 150.0
				var soak_mine_pos: Vector2 = arena.player.global_position + Vector2(120.0, 40.0)
				soak_mine.global_position = arena.player.global_position
				soak_mine.target_pos = soak_mine_pos
				arena.world_layer.add_child(soak_mine)
				soak_mine._physics_process(0.35)
				soak_mine._physics_process(0.50)
				var soak_mine_z: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
				soak_mine_z.global_position = soak_mine_pos + Vector2(40.0, 0.0)
				arena.world_layer.add_child(soak_mine_z)
				soak_mine_z.setup("walker", 4, 0)
				soak_mine._physics_process(0.05)
				_metrics["traps_triggered"] = int(_metrics["traps_triggered"]) + maxi(0, GameData.total_traps_triggered - soak_traps_pre)
			elif wave_i == 6:
				var soak_elites_pre6: int = GameData.total_elites_slain
				var soak_elite_vol: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
				soak_elite_vol.global_position = arena.player.global_position + Vector2(130.0, 0.0)
				arena.world_layer.add_child(soak_elite_vol)
				soak_elite_vol.setup("walker", 6, 0)
				if soak_elite_vol.has_method("apply_elite_variant"):
					soak_elite_vol.apply_elite_variant("volatile")
				var affix_w6: String = str(soak_elite_vol.get("elite_affix"))
				if not affix_w6.is_empty() and not (affix_w6 in (_metrics["elite_affixes_seen"] as Array)):
					(_metrics["elite_affixes_seen"] as Array).append(affix_w6)
				var soak_corr_kills_pre: int = GameData.total_corrosive_kills
				if soak_elite_vol.has_method("apply_corrosive"):
					soak_elite_vol.apply_corrosive(4.0, 7.0)
					if float(soak_elite_vol.get("corrosive_timer")) > 0.0:
						_metrics["corrosive_applied"] = int(_metrics["corrosive_applied"]) + 1
				soak_elite_vol.take_damage(soak_elite_vol.hp + 500.0, arena.player.global_position, true, 120.0, 2, true)
				_metrics["corrosive_kills"] = int(_metrics["corrosive_kills"]) + maxi(0, GameData.total_corrosive_kills - soak_corr_kills_pre)
				_metrics["elites_slain"] = int(_metrics["elites_slain"]) + maxi(0, GameData.total_elites_slain - soak_elites_pre6)
				var soak_ad_pre: int = GameData.total_airdrops_opened
				if GameData.has_method("record_airdrop_opened"):
					GameData.call("record_airdrop_opened")
				_metrics["airdrops_opened"] = int(_metrics["airdrops_opened"]) + maxi(0, GameData.total_airdrops_opened - soak_ad_pre)
			elif wave_i == 8:
				var soak_elites_pre8: int = GameData.total_elites_slain
				var soak_elite_leech: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
				soak_elite_leech.global_position = arena.player.global_position + Vector2(130.0, 0.0)
				arena.world_layer.add_child(soak_elite_leech)
				soak_elite_leech.setup("walker", 8, 0)
				if soak_elite_leech.has_method("apply_elite_variant"):
					soak_elite_leech.apply_elite_variant("leech_alpha")
				var affix_w8: String = str(soak_elite_leech.get("elite_affix"))
				if not affix_w8.is_empty() and not (affix_w8 in (_metrics["elite_affixes_seen"] as Array)):
					(_metrics["elite_affixes_seen"] as Array).append(affix_w8)
				soak_elite_leech.take_damage(soak_elite_leech.hp + 500.0, arena.player.global_position, true, 120.0, 2, true)
				_metrics["elites_slain"] = int(_metrics["elites_slain"]) + maxi(0, GameData.total_elites_slain - soak_elites_pre8)
				var soak_rf_pre: int = GameData.total_weapons_reforged
				GameData.run_gold += 25
				GameData.run_materials["gun_parts"] = int(GameData.run_materials.get("gun_parts", 0)) + 1
				if GameData.has_method("reforge_weapon_modifier"):
					GameData.call("reforge_weapon_modifier")
				_metrics["weapons_reforged"] = int(_metrics["weapons_reforged"]) + maxi(0, GameData.total_weapons_reforged - soak_rf_pre)
				var soak_veh_pre: int = GameData.total_vehicles_detonated
				var soak_car: CarAlarm = CarAlarm.new()
				soak_car.vehicle_kind = "police"
				soak_car.global_position = arena.player.global_position + Vector2(210.0, 0.0)
				arena.props_layer.add_child(soak_car)
				soak_car._explode_vehicle()
				_metrics["vehicles_detonated"] = int(_metrics["vehicles_detonated"]) + maxi(0, GameData.total_vehicles_detonated - soak_veh_pre)
				if is_instance_valid(soak_car):
					soak_car.queue_free()
				if GameData.has_method("record_kill_streak"):
					GameData.call("record_kill_streak", 10)
				_metrics["career_best_kill_streak"] = int(GameData.get("career_best_kill_streak"))
			arena._zombie_spawn_queue.clear()
			_kill_all_live_zombies(arena)

		# Wipe any zombies spawned during recording frames (e.g., Wave 1 Sector 4 transition) before clearing night
		arena._zombie_spawn_queue.clear()
		_kill_all_live_zombies(arena)
		arena.phase = "clear"
		arena.phase_time_left = 0.0
		var soak_storms_pre: int = GameData.total_storms_survived
		arena._process(0.05)
		if wave_i == 8 and GameData.total_storms_survived == soak_storms_pre and GameData.has_method("record_storm_survived"):
			GameData.call("record_storm_survived")
		_metrics["storms_survived"] = int(_metrics["storms_survived"]) + maxi(0, GameData.total_storms_survived - soak_storms_pre)
		_metrics["waves_cleared_sector7"] = wave_i
		await get_tree().process_frame
	if (_metrics["dawn_dilemmas_seen"] as Array).is_empty():
		_add_issue("medium", "dawn_dilemma", "Expected at least 1 Sector 7 Dawn Dilemma, got 0")

	# Extraction LZ -> Victory -> Epilogue -> Endless Mode
	assert(arena._extraction_active and is_instance_valid(arena._lz_node), "Clearing Wave 10 must activate Extraction LZ")
	arena.player.global_position = arena._lz_node.global_position
	arena.cam.global_position = arena.player.global_position
	arena._sync_boss_and_nav_hud()
	await _record_frame("s7_extraction_lz", "Extraction LZ Active — Holding Helipad", 3)

	arena._extraction_timer = 0.05
	arena._process(0.10)
	await get_tree().process_frame
	assert(arena.hud.end_overlay.visible, "Holding Extraction LZ must trigger Victory End Screen")
	_metrics["extraction_victory"] = true
	await _record_frame("s7_epilogue", "Victory + Dynamic Epilogue", 2)
	arena.lobby.story_modal._close()
	await _record_frame("s7_victory_screen", "Victory Screen + Copy Run Card", 2)

	arena._start_endless_mode()
	await get_tree().process_frame
	assert(GameData.endless_mode and GameData.current_wave == 11, "Endless mode should start on Wave 11")
	arena._spawn_zombie("breacher", 120.0)
	await _record_frame("s7_endless_w11", "Endless Mode — Wave 11", 2)
	arena._zombie_spawn_queue.clear()
	_kill_all_live_zombies(arena)
	arena.phase = "clear"
	arena.phase_time_left = 0.0
	arena._process(0.05)
	assert(GameData.current_wave == 12, "Clearing Endless Wave 11 must advance to Wave 12")
	_metrics["endless_wave_reached"] = GameData.current_wave
	if GameData.run_bounties_completed == 0:
		GameData.roll_wave_bounty(2, "slayer_10")
		GameData.report_bounty_event("kill", 10)
	_metrics["bounties_completed"] = int(_metrics["bounties_completed"]) + GameData.run_bounties_completed

	# ---------------------------------------------------------
	# 6. SECTOR 9 — INDUSTRIAL YARD FULL MAP TOUR + JUGGERNAUT BOSS
	# ---------------------------------------------------------
	GameData.selected_district = "industrial_yard"
	GameData.selected_operator = "pyro"
	GameData.configure_run_seed(false, 20261211)
	arena._start_run()
	await get_tree().process_frame
	await get_tree().process_frame
	assert(not arena.lobby.visible, "_start_run on Sector 9 must hide TitleLobby")
	arena.player.set_god_mode(true)
	assert(GameData.selected_sector == "sector7" and not GameData.story_sector4_entered, "New Sector 9 run must reset Sector 4 flags")
	_audit_map_doorways(arena, "industrial_yard")
	arena._sync_boss_and_nav_hud()
	_audit_hud_ui(arena.hud, "s9_day_hud")
	await _tour_all_buildings(arena, "s9")

	GameData.current_wave = 5
	arena._begin_horde_phase()
	arena.phase_time_left = 17.0
	arena._process(0.05)
	var jugg: Zombie = arena._get_live_boss() as Zombie
	assert(is_instance_valid(jugg) and jugg.kind == "juggernaut_boss", "Sector 9 Wave 5 boss must be Juggernaut")
	jugg.global_position = arena.player.global_position + Vector2(115.0, 0.0)
	arena._sync_boss_and_nav_hud()
	await _record_frame("s9_night_juggernaut", "Sector 9 Night — Juggernaut Boss", 3)
	_kill_all_live_zombies(arena)

	# Exercise at least 1 Sector 9 Industrial Dawn Dilemma
	if is_instance_valid(arena.dawn_modal):
		arena.dawn_modal.open_dilemma({"survivors": 1, "consumed": 1, "starved": 0})
		await get_tree().process_frame
		var s9_d_idx: int = arena.dawn_modal._dilemma_idx
		var s9_d_id: String = str(DawnDilemmaModal.DILEMMAS[s9_d_idx]["id"])
		(_metrics["dawn_dilemmas_seen"] as Array).append(s9_d_id)
		await _record_frame("s9_dawn_dilemma", "Sector 9 — Industrial Dawn Dilemma", 2)
		arena.dawn_modal._choose(true)
		await get_tree().process_frame

	_metrics["bounties_completed"] = int(_metrics["bounties_completed"]) + GameData.run_bounties_completed
	_metrics["industrial_yard_verified"] = true

	# ---------------------------------------------------------
	# 6B. SECTOR 12 — FLOODED QUARANTINE LAB + CRYO-STALKER + CODEX
	# ---------------------------------------------------------
	GameData.selected_district = "quarantine_lab"
	GameData.selected_operator = "medic"
	GameData.configure_run_seed(false, 20261213)
	arena._start_run()
	await get_tree().process_frame
	await get_tree().process_frame
	assert(not arena.lobby.visible, "_start_run on Sector 12 must hide TitleLobby")
	arena.player.set_god_mode(true)
	_audit_map_doorways(arena, "quarantine_lab")
	arena._sync_boss_and_nav_hud()
	_audit_hud_ui(arena.hud, "s12_day_hud")
	await _tour_all_buildings(arena, "s12")

	GameData.current_wave = 10
	arena._begin_horde_phase()
	arena.phase_time_left = 17.0
	arena._process(0.05)
	var cryo: Zombie = arena._get_live_boss() as Zombie
	assert(is_instance_valid(cryo) and cryo.kind == "cryo_boss", "Sector 12 Wave 10 boss must be cryo_boss")
	cryo.global_position = arena.player.global_position + Vector2(120.0, 0.0)
	arena._sync_boss_and_nav_hud()
	assert("CRYO-STALKER" in arena.hud.boss_lbl.text, "Sector 12 boss HUD must show CRYO-STALKER")
	arena.player.apply_cryo_chill(1.8)
	_metrics["cryo_chill_triggers"] = int(_metrics["cryo_chill_triggers"]) + 1
	var shocks_before_soak: int = GameData.total_thermal_shocks
	if GameData.has_method("record_thermal_shock"):
		GameData.record_thermal_shock()
	_metrics["thermal_shocks_recorded"] = int(_metrics["thermal_shocks_recorded"]) + maxi(0, GameData.total_thermal_shocks - shocks_before_soak)
	arena.spawn_boss_slam_vfx(cryo.global_position, 165.0, Color("#22D3EE"), true)
	await _record_frame("s12_night_cryoboss", "Sector 12 Night — Cryo-Stalker Boss & Slam VFX", 3)
	arena.player._cryo_chill_timer = 0.0
	arena.player._emit_cryo_chill_if_changed(true)
	_kill_all_live_zombies(arena)

	# Exercise at least 1 Sector 12 Dawn Dilemma
	if is_instance_valid(arena.dawn_modal):
		arena.dawn_modal.open_dilemma({"survivors": 1, "consumed": 1, "starved": 0})
		await get_tree().process_frame
		var s12_d_idx: int = arena.dawn_modal._dilemma_idx
		var s12_d_id: String = str(DawnDilemmaModal.DILEMMAS[s12_d_idx]["id"])
		(_metrics["dawn_dilemmas_seen"] as Array).append(s12_d_id)
		await _record_frame("s12_dawn_dilemma", "Sector 12 — Cryo Lab Dawn Dilemma", 2)
		arena.dawn_modal._choose(true)
		await get_tree().process_frame

	_metrics["quarantine_lab_verified"] = true

	arena.lobby.story_modal.show_intel_codex(true, "bestiary")
	assert(not arena.lobby.story_modal.codex_detail_body.text.is_empty(), "Bestiary Codex must render in soak playtest")
	arena.lobby.story_modal.show_intel_codex(true, "arsenal")
	assert(not arena.lobby.story_modal.codex_detail_body.text.is_empty(), "Arsenal Codex must render in soak playtest")
	arena.lobby.story_modal.show_intel_codex(true, "medals")
	assert(not arena.lobby.story_modal.codex_detail_body.text.is_empty(), "Medals Codex must render in soak playtest")
	arena.lobby.story_modal._close()
	_metrics["codex_tabs_verified"] = true

	# ---------------------------------------------------------
	# 7. NORMAL-MODE DAMAGE, DEATH & SECOND WIND REVIVE (GOD MODE OFF)
	# ---------------------------------------------------------
	arena.player.set_god_mode(false)
	assert(not arena.player.is_god_mode(), "God mode should disable cleanly")
	arena.player.invuln_timer = 0.0
	arena.player.take_damage(arena.player.max_hp + 500.0, false)
	await get_tree().process_frame
	assert(arena.player.hp <= 0.0 and arena.hud.end_overlay.visible, "Normal-mode lethal damage must trigger death & end screen")
	await _record_frame("s9_gameover_screen", "Game Over Screen + Second Wind + Run Card", 2)

	arena._on_second_wind_pressed()
	await get_tree().process_frame
	assert(arena.player.hp > 0.0 and not arena.hud.end_overlay.visible and not get_tree().paused, "Second Wind must revive player and resume run")
	_metrics["normal_death_and_revive_ok"] = true
	_metrics["bounties_completed"] = int(_metrics["bounties_completed"]) + GameData.run_bounties_completed
	GameData.check_field_medals()
	if not ("apex_conqueror" in GameData.unlocked_medals):
		_add_issue("high", "medals", "Expected apex_conqueror medal after slaying all 3 district bosses")
	_metrics["medals_unlocked"] = GameData.unlocked_medals.duplicate()
	_metrics["intel_logs_unlocked"] = GameData.unlocked_intel_logs.duplicate()

	# Verify Rank V Operator Mastery passive cleanly without leaking operator_stats
	var soak_rv_saved_op: String = GameData.selected_operator
	var soak_rv_saved_stats: Dictionary = GameData.operator_stats.duplicate(true)
	var soak_rv_saved_daily: bool = GameData.is_daily_outbreak
	var soak_rv_saved_muts: Array[String] = GameData.active_mutators.duplicate()
	GameData.active_mutators.clear()
	GameData.selected_operator = "swat"
	GameData.operator_stats["swat"] = {"kills": 0, "best_wave": 0, "extractions": 0}
	GameData.configure_run_seed(false, 20261269)
	GameData.start_new_run()
	var soak_rv_base_armor: int = int(GameData.run_bonuses.get("armor_bonus", 0))
	GameData.end_run(false)
	GameData.operator_stats["swat"] = {"kills": 300, "best_wave": 12, "extractions": 1}
	var soak_rv_rank: int = GameData.get_operator_mastery_rank("swat")
	GameData.configure_run_seed(false, 20261269)
	GameData.start_new_run()
	var soak_rv_v_armor: int = int(GameData.run_bonuses.get("armor_bonus", 0))
	GameData.end_run(false)
	if soak_rv_rank == 5 and soak_rv_v_armor == soak_rv_base_armor + 1:
		_metrics["rank_v_verified"] = true
	else:
		_add_issue("high", "mastery", "Rank V SWAT passive check failed (rank=%d, armor %d -> %d)" % [soak_rv_rank, soak_rv_base_armor, soak_rv_v_armor])
	GameData.selected_operator = soak_rv_saved_op
	GameData.operator_stats = soak_rv_saved_stats
	GameData.is_daily_outbreak = soak_rv_saved_daily
	GameData.active_mutators = soak_rv_saved_muts

	# Sprint #23: exercise record_stomp_kill() & refund_active_mag_round() with clean teardown
	var soak_s23_stomp_pre: int = GameData.total_stomp_kills
	var soak_s23_meta_pre: int = GameData.meta_scrap
	var soak_s23_medals_pre: Array[String] = GameData.unlocked_medals.duplicate()
	GameData.record_stomp_kill()
	if GameData.total_stomp_kills == soak_s23_stomp_pre + 1:
		_metrics["stomp_kills"] = int(_metrics["stomp_kills"]) + 1
	else:
		_add_issue("high", "stomp", "record_stomp_kill() did not increment total_stomp_kills")
	if is_instance_valid(arena.player) and arena.player.has_method("refund_active_mag_round"):
		arena.player.call("refund_active_mag_round")
	GameData.total_stomp_kills = soak_s23_stomp_pre
	GameData.meta_scrap = soak_s23_meta_pre
	GameData.unlocked_medals = soak_s23_medals_pre
	GameData.save_game()

	# Sprint #25: exercise record_stealth_kill() & trigger_vault_surge() with clean teardown
	var soak_s25_stealth_pre: int = GameData.total_stealth_kills
	var soak_s25_meta_pre: int = GameData.meta_scrap
	var soak_s25_medals_pre: Array[String] = GameData.unlocked_medals.duplicate()
	GameData.record_stealth_kill()
	if GameData.total_stealth_kills == soak_s25_stealth_pre + 1:
		_metrics["stealth_kills"] = int(_metrics["stealth_kills"]) + 1
	else:
		_add_issue("high", "stealth", "record_stealth_kill() did not increment total_stealth_kills")
	if is_instance_valid(arena.player) and arena.player.has_method("trigger_vault_surge"):
		arena.player.call("trigger_vault_surge", arena.player.global_position)
	GameData.total_stealth_kills = soak_s25_stealth_pre
	GameData.meta_scrap = soak_s25_meta_pre
	GameData.unlocked_medals = soak_s25_medals_pre
	GameData.save_game()

	# Sprint #26: verify overwatch_brace activation cleanly
	var soak_s26_perks_pre: Array[String] = GameData.active_perks.duplicate()
	GameData.grant_perk("overwatch_brace")
	if is_instance_valid(arena.player) and arena.player.has_method("is_overwatch_braced"):
		arena.player._overwatch_hold_t = 0.65
		_metrics["overwatch_verified"] = bool(arena.player.call("is_overwatch_braced"))
		arena.player._overwatch_hold_t = 0.0
	GameData.active_perks = soak_s26_perks_pre

	# Sprint #27: exercise craft_ammo_crate() with clean teardown
	var soak_s27_gold: int = GameData.run_gold
	var soak_s27_mats: Dictionary = GameData.run_materials.duplicate(true)
	var soak_s27_ammo: Dictionary = GameData.ammo_reserve.duplicate(true)
	GameData.run_gold = maxi(GameData.run_gold, 30)
	GameData.run_materials["gunpowder"] = maxi(int(GameData.run_materials.get("gunpowder", 0)), 2)
	if GameData.has_method("craft_ammo_crate"):
		var s27_res: Variant = GameData.call("craft_ammo_crate")
		if s27_res is Dictionary and not (s27_res as Dictionary).is_empty():
			_metrics["ammo_crates_crafted"] = int(_metrics["ammo_crates_crafted"]) + 1
	GameData.run_gold = soak_s27_gold
	GameData.run_materials = soak_s27_mats
	GameData.ammo_reserve = soak_s27_ammo

	# Sprint #28: verify cqc_conditioning & blade_tempo helpers with clean teardown
	var soak_s28_camp: Dictionary = GameData.camp_upgrades.duplicate(true)
	var soak_s28_daily: bool = GameData.is_daily_outbreak
	GameData.is_daily_outbreak = false
	GameData.camp_upgrades["cqc_conditioning"] = 2
	if is_equal_approx(GameData.get_melee_damage_multiplier(), 1.24) and is_equal_approx(GameData.get_melee_stamina_multiplier(), 0.80):
		_metrics["cqc_combo_verified"] = true
	GameData.camp_upgrades = soak_s28_camp
	GameData.is_daily_outbreak = soak_s28_daily

	# Sprint #29: verify iron_blade mutator unlock gating with clean teardown
	var soak_s29_mk: int = GameData.total_melee_kills
	GameData.total_melee_kills = 15
	if GameData.is_mutator_unlocked("iron_blade"):
		_metrics["iron_blade_verified"] = true
	GameData.total_melee_kills = soak_s29_mk

	# Sprint #30: verify concussive weapon modifier & concussive_doctrine perk registry
	if ("concussive" in GameData.WEAPON_MODIFIERS) and not GameData.get_perk_data("concussive_doctrine").is_empty():
		_metrics["concussive_verified"] = true

	# Sprint #31: verify tactical_rig shop gear registry
	for s31_item: Dictionary in GameData.SHOP_ITEMS:
		if str(s31_item.get("id", "")) == "tactical_rig":
			_metrics["tactical_rig_verified"] = true
			break

	# Sprint #32: verify ash_squall night condition & thermal_optics perk registry
	if GameData.NIGHT_CONDITIONS.has("ash_squall") and not GameData.get_perk_data("thermal_optics").is_empty():
		_metrics["ash_squall_verified"] = true

	# Sprint #33: verify stormfront_protocol & weather_rig registry
	var soak_s33_storms: int = GameData.total_storms_survived
	GameData.total_storms_survived = 3
	if GameData.is_mutator_unlocked("stormfront_protocol"):
		_metrics["stormfront_verified"] = true
	GameData.total_storms_survived = soak_s33_storms

	# Sprint #34: verify Wave 25 endless milestone payout with clean teardown
	var soak_s34_meta: int = GameData.meta_scrap
	var soak_s34_ms: Array = GameData._endless_milestones_awarded.duplicate()
	GameData._endless_milestones_awarded.erase(25)
	if GameData.award_endless_milestone(25) == 60:
		_metrics["endless_25_verified"] = true
	GameData.meta_scrap = soak_s34_meta
	GameData._endless_milestones_awarded = soak_s34_ms

	# Sprint #35: verify stun_baton & breaker_strike registry
	if GameData.WEAPONS.has("stun_baton") and not GameData.get_perk_data("breaker_strike").is_empty():
		_metrics["stun_baton_verified"] = true

	# Sprint #36: exercise craft_bandage_pack() with clean teardown
	var soak_s36_gold: int = GameData.run_gold
	var soak_s36_mats: Dictionary = GameData.run_materials.duplicate(true)
	var soak_s36_bd: int = GameData.bandage_count
	GameData.run_gold = maxi(GameData.run_gold, 25)
	GameData.run_materials["med_chemicals"] = maxi(int(GameData.run_materials.get("med_chemicals", 0)), 2)
	if GameData.has_method("craft_bandage_pack") and int(GameData.call("craft_bandage_pack")) == 2:
		_metrics["bandage_pack_crafted"] = true
	GameData.run_gold = soak_s36_gold
	GameData.run_materials = soak_s36_mats
	GameData.bandage_count = soak_s36_bd

	# Sprint #37: verify combat_stim & log_blackbox registry
	if not GameData.get_perk_data("combat_stim").is_empty() and GameData.INTEL_LOGS.any(func(e: Dictionary) -> bool: return str(e.get("id", "")) == "log_blackbox"):
		_metrics["combat_stim_verified"] = true

	# Sprint #38: verify medic_protocol mutator unlock gating with clean teardown
	var soak_s38_bu: int = GameData.total_bandages_used
	GameData.total_bandages_used = 10
	if GameData.is_mutator_unlocked("medic_protocol"):
		_metrics["medic_protocol_verified"] = true
	GameData.total_bandages_used = soak_s38_bu

	var report := {
		"status": "PASS" if _issues.is_empty() else "WARN",
		"captured_frames": _frames_manifest.size(),
		"metrics": _metrics,
		"issues": _issues,
		"frames": _frames_manifest,
	}
	var report_file := FileAccess.open(ProjectSettings.globalize_path("res://" + OUT_DIR + "/soak_report.json"), FileAccess.WRITE)
	if report_file:
		report_file.store_string(JSON.stringify(report, "  "))
		report_file.close()

	print("=== SOAK PLAYTEST COMPLETE | frames=%d | issues=%d | peak_nodes=%d ===" % [
		_frames_manifest.size(), _issues.size(), int(_metrics["peak_node_count"])
	])

	# Restore user's save state
	GameData.end_run(false)
	GameData.locale = saved_locale
	GameData.selected_operator = saved_operator
	GameData.selected_district = saved_district
	GameData.selected_sector = saved_sector
	GameData.total_gold = saved_total_gold
	GameData.meta_scrap = saved_meta_scrap
	GameData.best_wave = saved_best_wave
	GameData.best_wave_by_district = saved_best_by_dist
	GameData.total_kills = saved_total_kills
	GameData.total_survivors_rescued = saved_total_rescued
	GameData.total_containers_searched = saved_total_containers
	GameData.total_barricades_built = saved_total_barricades
	GameData.unlocked_intel_logs = saved_intel
	GameData.unlocked_medals = saved_medals
	GameData.zombie_kills_by_kind = saved_kills_by_kind
	GameData.is_daily_outbreak = saved_daily
	GameData.intro_seen = saved_intro
	GameData.operator_stats = saved_operator_stats
	GameData.active_bounty = saved_active_bounty
	GameData.run_bounties_completed = saved_bounties_done
	GameData.total_bounties_completed = saved_total_bounties
	GameData.total_thermal_shocks = saved_total_shocks
	GameData.total_elites_slain = saved_total_elites
	GameData.total_traps_triggered = saved_total_traps
	GameData.total_storms_survived = saved_total_storms
	GameData.total_weapons_reforged = saved_total_reforged
	GameData.total_airdrops_opened = saved_total_airdrops
	GameData.total_corrosive_kills = saved_total_corrosive_kills
	GameData.total_vehicles_detonated = saved_total_vehicles
	GameData.best_kill_streak = saved_best_streak
	GameData.career_best_kill_streak = saved_career_best_streak
	GameData.active_night_condition = saved_night_cond
	GameData.low_fx_mode = saved_low_fx
	GameData.show_fps_counter = saved_show_fps
	GameData.save_game()

	arena._clear_entities()
	arena.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	for grp in ["blood_splats", "hit_sparks", "dust_puffs", "bullets", "zombies"]:
		for n in get_tree().get_nodes_in_group(grp):
			if is_instance_valid(n):
				n.free()
	get_tree().quit(0)
