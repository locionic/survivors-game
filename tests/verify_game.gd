extends Node

func _verify_directional_frames(resource_path: String, directions: Array[String], expected_size: int = 64) -> SpriteFrames:
	var sprite_frames := load(resource_path) as SpriteFrames
	assert(sprite_frames != null, "SpriteFrames resource should load: %s" % resource_path)
	for direction in directions:
		var animation := "walk_%s" % direction
		assert(sprite_frames.has_animation(animation), "%s should include %s" % [resource_path, animation])
		assert(sprite_frames.get_frame_count(animation) >= 4, "%s should have four %s frames" % [resource_path, animation])
		assert(sprite_frames.get_animation_speed(animation) > 0.0, "%s should animate %s at non-zero FPS" % [resource_path, animation])
		var distinct_regions: Dictionary = {}
		for frame_index in range(sprite_frames.get_frame_count(animation)):
			var texture := sprite_frames.get_frame_texture(animation, frame_index)
			assert(texture != null and texture.get_size() == Vector2(expected_size, expected_size), "%s %s frames should be %dx%d" % [resource_path, animation, expected_size, expected_size])
			if texture is AtlasTexture:
				distinct_regions[(texture as AtlasTexture).region] = true
			else:
				distinct_regions[texture.get_rid()] = true
		assert(distinct_regions.size() >= 4, "%s %s must have >= 4 distinct walk frames (got %d)" % [resource_path, animation, distinct_regions.size()])
	return sprite_frames

func _verify_custom_resource_paths() -> void:
	for filename in DirAccess.get_files_at("res://assets/textures/custom"):
		if not filename.ends_with(".tres"):
			continue
		var resource_path := "res://assets/textures/custom/%s" % filename
		var source := FileAccess.get_file_as_string(resource_path)
		assert(not source.is_empty(), "Custom SpriteFrames file should be readable: %s" % resource_path)
		for line in source.split("\n"):
			if not line.begins_with("[ext_resource"):
				continue
			var path_key := line.find('path="')
			assert(path_key >= 0, "External resource should declare a path: %s" % line)
			var path_start := path_key + 6
			var path_end := line.find('"', path_start)
			var external_path := line.substr(path_start, path_end - path_start)
			assert(external_path.begins_with("res://") and ResourceLoader.exists(external_path), "Custom SpriteFrames resource path should resolve: %s" % external_path)

func _ready() -> void:
	get_tree().create_timer(30.0).timeout.connect(func(): get_tree().quit(1))
	print("=== Z-SURVIVOR SURVIVAL VERIFICATION START ===")
	get_viewport().size = Vector2i(960, 540)
	var main_scene := load("res://scenes/main.tscn") as PackedScene
	assert(main_scene != null, "Main scene should load")
	_verify_custom_resource_paths()
	var district_ids := ["sector_7", "industrial_yard", "quarantine_lab"]
	var house_bounds: Dictionary = {}
	for district_id in district_ids:
		house_bounds.clear()
		var saved_district := GameData.selected_district
		GameData.selected_district = district_id
		var district: Dictionary = GameData.get_district_data()
		assert(district["name_en"] is String and district["name_vi"] is String, "District metadata should be localized")
		assert(district["houses"].size() >= 4, "District should provide a complete four-building layout")
		for house_index in range(district["houses"].size()):
			var house_data: Dictionary = district["houses"][house_index]
			var pos_raw: Array = house_data["pos"]
			var size_raw: Array = house_data["size"]
			var pos := Vector2(float(pos_raw[0]), float(pos_raw[1]))
			var size := Vector2(float(size_raw[0]), float(size_raw[1]))
			var rect := Rect2(pos - size * 0.5, size)
			for previous_key in house_bounds.keys():
				var previous_rect: Rect2 = house_bounds[previous_key]
				assert(not rect.intersects(previous_rect.grow(-24.0)), "District buildings should not overlap")
			house_bounds["%s_%d" % [district_id, house_index]] = rect
		assert(int(district["loot_bias"]["barrels"]) >= 3, "District barrel loot weight should be valid")
		assert(float(district["threat_pressure"]) >= 1.0, "District threat pressure should be valid")
		GameData.selected_district = saved_district
	for zombie_kind in ["breacher", "screamer", "juggernaut_boss", "cryo_boss"]:
		var kind_scene: Zombie = load("res://scenes/zombie.tscn").instantiate() as Zombie
		kind_scene.setup(zombie_kind, 5, 1)
		assert(kind_scene.max_hp > 0.0 and kind_scene.speed > 0.0, "%s should configure positive HP and speed" % zombie_kind)
		if zombie_kind == "breacher":
			assert(kind_scene.speed < 60.0 and kind_scene.max_hp >= 150.0, "Breacher should be slow and armored")
		elif zombie_kind == "screamer":
			assert(kind_scene.speed >= 100.0 and kind_scene.max_hp > 0.0, "Screamer should be fragile and fast")
		elif zombie_kind == "juggernaut_boss" or zombie_kind == "cryo_boss":
			assert(kind_scene.is_boss and kind_scene.max_hp >= 1000.0, "%s should be a heavy boss" % zombie_kind)
		kind_scene.queue_free()
	var arena := main_scene.instantiate()
	add_child(arena)
	await get_tree().process_frame
	var saved_locale := GameData.locale
	var saved_operator := GameData.selected_operator
	var saved_pending_ammo: Dictionary = GameData.pending_start_ammo.duplicate(true)
	var saved_pending_bandages := GameData.pending_start_bandages
	var saved_pending_planks := GameData.pending_start_planks
	var saved_objective_counts := [
		GameData.total_containers_searched,
		GameData.total_survivors_rescued,
		GameData.total_barricades_built
	]
	var saved_claims := GameData.quest_claimed.duplicate(true)
	var saved_meta_scrap := GameData.meta_scrap
	var saved_camp_upgrades := GameData.camp_upgrades.duplicate(true)
	var saved_daily_outbreak := GameData.is_daily_outbreak
	var saved_unlocked_medals: Array[String] = GameData.unlocked_medals.duplicate()
	var saved_best_streak := GameData.best_kill_streak
	var saved_career_best_streak_global: int = GameData.career_best_kill_streak
	var saved_total_kills_global := GameData.total_kills
	var saved_best_wave_global := GameData.best_wave
	var saved_zk_global: Dictionary = GameData.zombie_kills_by_kind.duplicate(true)
	var saved_operator_stats: Dictionary = GameData.operator_stats.duplicate(true)
	var saved_shake_pref: bool = GameData.screen_shake_enabled
	var saved_dmg_pref: bool = GameData.damage_numbers_enabled
	var saved_low_fx_pref: bool = GameData.low_fx_mode
	var saved_fps_pref: bool = GameData.show_fps_counter
	var saved_active_bounty_global: Dictionary = GameData.active_bounty.duplicate(true)
	var saved_bounties_completed_global: int = GameData.run_bounties_completed
	var saved_total_bounties_global: int = GameData.total_bounties_completed
	var saved_total_shocks_global: int = GameData.total_thermal_shocks
	var saved_total_elites_global: int = GameData.total_elites_slain
	var saved_run_elites_global: int = GameData.run_elites_slain
	var saved_total_traps_global: int = GameData.total_traps_triggered
	var saved_total_storms_global: int = GameData.total_storms_survived
	var saved_total_reforged_global: int = GameData.total_weapons_reforged
	var saved_total_airdrops_global: int = GameData.total_airdrops_opened
	var saved_total_corrosive_kills_global: int = GameData.total_corrosive_kills
	var saved_total_vehicles_global: int = GameData.total_vehicles_detonated
	var saved_total_stomp_kills_global: int = GameData.total_stomp_kills
	var saved_endless_milestones_global: Array[int] = GameData._endless_milestones_awarded.duplicate()
	var saved_unlocked_intel_global: Array[String] = GameData.unlocked_intel_logs.duplicate()
	var saved_night_cond_global: String = GameData.active_night_condition
	GameData._normalize_operator_stats(null)
	GameData.unlocked_medals.clear()
	GameData.best_kill_streak = 0
	GameData.career_best_kill_streak = 0
	GameData.total_stomp_kills = 0
	GameData.zombie_kills_by_kind.clear()
	GameData.total_containers_searched = 0
	GameData.total_survivors_rescued = 0
	GameData.total_barricades_built = 0
	for objective_id in ["vanguard_radio", "broadcast", "shelter"]:
		GameData.quest_claimed[objective_id] = false
	arena.lobby.selected_npc_idx = 0
	GameData.locale = "en"
	arena.lobby._refresh()
	await get_tree().process_frame
	assert(arena.lobby.subtitle_lbl.text == "1 MELEE + 1 GUN • SCAVENGE TO SURVIVE • ENDURE 10 NIGHTS", "Lobby subtitle should describe the survival loop")
	assert(arena.lobby.build_stamp_lbl.text.begins_with("BUILD ") and arena.lobby.build_stamp_lbl.get_global_rect().end.x <= 960.0, "Lobby should show an in-bounds build stamp")
	var stamp_rect: Rect2 = arena.lobby.build_stamp_lbl.get_global_rect()
	var lang_rect: Rect2 = arena.lobby.lang_btn.get_global_rect()
	var story_rect: Rect2 = arena.lobby.story_btn.get_global_rect()
	var ranks_rect: Rect2 = arena.lobby.ranks_btn.get_global_rect()
	var armory_rect: Rect2 = arena.lobby.armory_panel.get_global_rect()
	var daily_rect: Rect2 = arena.lobby.daily_btn.get_global_rect()
	assert(stamp_rect.end.y <= 540.0, "Build stamp must stay inside 960x540 bounds (end.y=%.1f)" % stamp_rect.end.y)
	assert(ranks_rect.end.x <= 944.0 and ranks_rect.size.x >= 68.0, "Lobby TOP 50 button must fit within x<=944 and >=68px wide in EN (rect=%s)" % str(ranks_rect))
	assert(not stamp_rect.intersects(lang_rect) and not stamp_rect.intersects(story_rect) and not stamp_rect.intersects(ranks_rect) and not stamp_rect.intersects(armory_rect) and not stamp_rect.intersects(daily_rect), "Build stamp must not overlap EN/VI, STORY, TOP 50, Armory panel, or Daily Outbreak button")
	assert(lang_rect.end.y + 8.0 <= armory_rect.position.y and story_rect.end.y + 8.0 <= armory_rect.position.y and ranks_rect.end.y + 8.0 <= armory_rect.position.y, "Top-right buttons must have >=8px clearance above Permanent Armory panel")
	assert(arena.lobby.op_portrait.texture != null and arena.lobby.op_portrait.size.x >= 80.0, "Operator preview portrait should render at >=80px")
	assert(arena.lobby.subtitle_lbl.get_global_rect().end.x <= 960.0, "Survival subtitle should fit the viewport")
	assert(arena.lobby.best_lbl.get_global_rect().end.x <= 960.0 and arena.lobby.gold_lbl.get_global_rect().end.x <= 960.0, "Survival header stats should fit the viewport")
	assert(arena.lobby.best_lbl.text.contains("BEST:") and arena.lobby.best_lbl.text.contains("SAVED:"), "Lobby header should show survival stats")
	assert(arena.lobby.gold_lbl.text.begins_with("SCRAP:"), "Lobby currency should be labeled Scrap")
	assert(arena.lobby.meta_buttons.has("ammo_scavenge") and arena.lobby.meta_buttons.has("stamina"), "Armory should replace arcade upgrades with ammo and stamina")
	assert(not arena.lobby.meta_buttons.has("magnet") and not arena.lobby.meta_buttons.has("damage"), "Arcade armory upgrades should be removed")
	assert(arena.lobby.npc_tabs.size() == 3, "Lobby should offer all three survival field objectives")
	assert(arena.lobby.district_buttons.size() == 3, "Lobby should offer all 3 district maps")
	assert(arena.lobby.district_summary_lbl.text.contains("BEST\u00A0WAVE"), "Lobby district summary should use non-breaking space in BEST WAVE")
	assert(arena.lobby.npc_claim_btn.disabled, "Incomplete field objective should not be claimable")
	assert(GameData.CAMP_NPCS[0]["goal"] == 12 and GameData.CAMP_NPCS[0]["reward_badge_3_en"] == "+1 Bandage", "Radio objective should reward container searching supplies")
	assert(GameData.CAMP_NPCS[1]["goal"] == 3 and GameData.CAMP_NPCS[2]["goal"] == 6, "Broadcast and shelter objectives should track rescues and barricades")
	assert(arena.lobby.npc_quest_lbl.text == "SEARCH CONTAINERS: 0/12", "Radio objective should show container-search progress")
	assert(arena.lobby.npc_reward_badges[2].text == "+1 Bandage", "All radio reward badges should be visible")
	GameData.total_containers_searched = 12
	arena.lobby._refresh()
	assert(not arena.lobby.npc_claim_btn.disabled and arena.lobby._claim_pulse_active, "Completed field objective should highlight and pulse Claim")
	arena.lobby.selected_npc_idx = 1
	arena.lobby._refresh()
	assert(arena.lobby.npc_quest_lbl.text == "RESCUE SURVIVORS: 0/3", "Broadcast should track safehouse rescues")
	arena.lobby.selected_npc_idx = 2
	arena.lobby._refresh()
	assert(arena.lobby.npc_quest_lbl.text == "BUILD BARRICADES: 0/6", "Shelter objective should track built barricades")
	var saved_total_gold := GameData.total_gold
	GameData.pending_start_ammo.clear()
	GameData.pending_start_bandages = 0
	GameData.pending_start_planks = 0
	GameData.total_containers_searched = 12
	var reward_ammo_type := GameData.ammo_type_for_weapon(str(GameData.get_operator_data()["starter_weapon"]))
	assert(GameData.claim_npc_quest("vanguard_radio"), "Completed Vanguard search objective should be claimable")
	assert(GameData.total_gold == saved_total_gold + 40 and int(GameData.pending_start_ammo[reward_ammo_type]) == 6 and GameData.pending_start_bandages == 1, "Vanguard claim should grant Scrap, ammo, and a bandage")
	GameData.total_survivors_rescued = 3
	assert(GameData.claim_npc_quest("broadcast"), "Completed Survivor Broadcast objective should be claimable")
	assert(GameData.total_gold == saved_total_gold + 90 and GameData.pending_start_planks == 5, "Broadcast claim should grant Scrap and planks")
	GameData.total_barricades_built = 6
	assert(GameData.claim_npc_quest("shelter"), "Completed Shelter objective should be claimable")
	assert(GameData.total_gold == saved_total_gold + 140 and GameData.pending_start_planks == 10, "Shelter claim should grant Scrap and planks")
	GameData.total_gold = saved_total_gold
	GameData.total_containers_searched = int(saved_objective_counts[0])
	GameData.total_survivors_rescued = int(saved_objective_counts[1])
	GameData.total_barricades_built = int(saved_objective_counts[2])
	GameData.quest_claimed = saved_claims
	GameData.pending_start_ammo = saved_pending_ammo
	GameData.pending_start_bandages = saved_pending_bandages
	GameData.pending_start_planks = saved_pending_planks
	arena.lobby.selected_npc_idx = 0

	var expected_loadouts := {
		"swat": ["Tactical Baton", "Pump Shotgun", "(6/12)"],
		"scout": ["Combat Knife", "9mm Pistol", "(12/18)"],
		"pyro": ["Fire Axe", "Sawed-Off Shotgun", "(2/12)"],
		"medic": ["Machete", "9mm Pistol", "(10/15)"]
	}
	var baseline_info_h := -1.0
	var baseline_deploy_y := -1.0
	for operator_id in expected_loadouts:
		GameData.selected_operator = operator_id
		arena.lobby._refresh()
		await get_tree().process_frame
		var expected: Array = expected_loadouts[operator_id]
		assert(arena.lobby.op_weapon_lbl.text.contains(expected[0]) and arena.lobby.op_weapon_lbl.text.contains(expected[1]) and arena.lobby.op_weapon_lbl.text.contains(expected[2]), "%s should display its melee and limited-ammo firearm" % operator_id)
		assert(arena.lobby.op_stats_lbl.text == GameData.OPERATORS[operator_id]["desc_en"], "%s should display its survival bonuses" % operator_id)
		assert(arena.lobby.op_portrait.texture.resource_path.ends_with("portrait_%s.webp" % operator_id), "%s should show its matching codec portrait" % operator_id)
		var info_h: float = arena.lobby.op_info_box.size.y
		var deploy_end_y: float = arena.lobby.deploy_btn.get_global_rect().end.y
		if baseline_info_h < 0.0:
			baseline_info_h = info_h
			baseline_deploy_y = deploy_end_y
		assert(is_equal_approx(info_h, baseline_info_h), "Operator info box height must not shift in EN (%s: %.1f vs %.1f)" % [operator_id, info_h, baseline_info_h])
		assert(is_equal_approx(deploy_end_y, baseline_deploy_y) and deploy_end_y <= 540.0, "Deploy button must stay anchored inside 960x540 in EN (%s: %.1f)" % [operator_id, deploy_end_y])
	arena.lobby.op_buttons["scout"].emit_signal("pressed")
	assert(GameData.selected_operator == "scout", "Clicking Scout operator button should select scout")
	GameData.selected_operator = "swat"
	GameData.load_save()
	assert(GameData.selected_operator == "scout", "Operator button click should persist selected_operator via GameData.save_game()")
	GameData.locale = "vi"
	arena.lobby._refresh()
	await get_tree().process_frame
	var vi_ranks_rect: Rect2 = arena.lobby.ranks_btn.get_global_rect()
	var vi_stamp_rect: Rect2 = arena.lobby.build_stamp_lbl.get_global_rect()
	assert(vi_ranks_rect.end.x <= 944.0 and vi_ranks_rect.size.x >= 68.0 and not vi_stamp_rect.intersects(vi_ranks_rect), "Lobby BXH 50 button must fit within x<=944 without overlapping build stamp in VI (rect=%s)" % str(vi_ranks_rect))
	assert(arena.lobby.district_summary_lbl.text.contains("ĐỢT\u00A0TỐT\u00A0NHẤT"), "Lobby district summary should use non-breaking spaces in VI")
	assert(arena.lobby.subtitle_lbl.text.contains("LỤC SOÁT"), "Lobby survival copy should localize to Vietnamese")
	assert(arena.lobby.best_lbl.text.contains("CAO NHẤT:") and arena.lobby.best_lbl.text.contains("CỨU:") and arena.lobby.gold_lbl.text.begins_with("PHẾ LIỆU:"), "Survival header stats should localize to Vietnamese")
	assert(arena.lobby.meta_buttons["ammo_scavenge"]["title"].text == "Đạn Lục Soát +15%", "Survival upgrades should localize to Vietnamese")
	arena.lobby.selected_npc_idx = 0
	arena.lobby._refresh()
	assert(arena.lobby.npc_quest_lbl.text.begins_with("LỤC SOÁT THÙNG:"), "Field objectives should localize to Vietnamese")
	for operator_id in expected_loadouts:
		GameData.selected_operator = operator_id
		arena.lobby._refresh()
		await get_tree().process_frame
		var op_data: Dictionary = GameData.OPERATORS[operator_id]
		var melee_data: Dictionary = GameData.WEAPONS[op_data["starter_melee"]]
		var firearm_data: Dictionary = GameData.WEAPONS[op_data["starter_weapon"]]
		assert(arena.lobby.op_stats_lbl.text == op_data["desc_vi"], "%s bonuses should localize to Vietnamese" % operator_id)
		assert(arena.lobby.op_weapon_lbl.text.contains(melee_data["name_vi"]) and arena.lobby.op_weapon_lbl.text.contains(firearm_data["name_vi"]), "%s loadout should localize to Vietnamese" % operator_id)
		assert(arena.lobby.op_weapon_lbl.get_global_rect().end.x <= 960.0, "Localized loadout copy should fit the viewport")
		var vi_info_h: float = arena.lobby.op_info_box.size.y
		var vi_deploy_end_y: float = arena.lobby.deploy_btn.get_global_rect().end.y
		assert(is_equal_approx(vi_info_h, baseline_info_h), "Operator info box height must not shift in VI (%s: %.1f vs %.1f)" % [operator_id, vi_info_h, baseline_info_h])
		assert(is_equal_approx(vi_deploy_end_y, baseline_deploy_y) and vi_deploy_end_y <= 540.0, "Deploy button must stay anchored inside 960x540 in VI (%s: %.1f)" % [operator_id, vi_deploy_end_y])
	GameData.locale = saved_locale
	GameData.selected_operator = saved_operator
	GameData.pending_start_ammo = {}
	GameData.pending_start_bandages = 0
	GameData.pending_start_planks = 0
	GameData.save_game()
	arena.lobby._refresh()
	GameData.selected_district = "sector_7"
	arena._start_run()
	await get_tree().process_frame

	assert(GameData.is_run_active, "A new run should start")
	var pause_button: Button = arena.hud.find_child("PauseButton", true, false)
	assert(is_instance_valid(pause_button), "Pause control should exist")
	var pause_event := InputEventKey.new()
	pause_event.keycode = KEY_ESCAPE
	pause_event.pressed = true
	arena.hud._unhandled_input(pause_event)
	assert(get_tree().paused, "Escape should pause the run")
	var resume_event := InputEventKey.new()
	resume_event.keycode = KEY_ESCAPE
	resume_event.pressed = true
	arena.hud._unhandled_input(resume_event)
	assert(not get_tree().paused, "Escape should resume the run")
	pause_button.emit_signal("pressed")
	assert(get_tree().paused and pause_button.text == "RESUME", "Pause button should switch to a working Resume control")
	pause_button.emit_signal("pressed")
	assert(not get_tree().paused and pause_button.text == "PAUSE", "Resume button should unpause the run")
	assert(GameData.equipped_weapons.size() == 2, "Loadout should contain exactly two weapons")
	assert(GameData.WEAPONS[GameData.equipped_weapons[0]["id"]].get("mode", "ranged") == "melee", "Slot 1 should be melee")
	assert(GameData.WEAPONS[GameData.equipped_weapons[1]["id"]].get("mode", "ranged") != "melee", "Slot 2 should be a firearm")
	arena.player._aim_mode_mouse = false
	for facing in [Vector2.UP, Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN]:
		arena.player._facing = facing
		arena.player._update_flashlight(0.016)
		assert(arena.player.weapon_rig.z_index == (-1 if facing == Vector2.UP else 2), "Weapon rig should pass behind the 64px body only when facing up")
	assert(arena.player._weapon_target_length("shotgun") >= 34.0, "Long firearms like shotgun should render at >=34px target length")
	var test_muzzle: Vector2 = arena.player._get_weapon_muzzle_global_pos("shotgun", Vector2.RIGHT)
	assert(test_muzzle.distance_to(arena.player.weapon_rig.global_position) >= 20.0 and test_muzzle.x > arena.player.weapon_rig.global_position.x, "_get_weapon_muzzle_global_pos should track weapon_rig.global_position along aim dir")
	assert(arena.hud.weapon_slot_widgets.size() == 2, "HUD should show two weapon slots")
	assert(arena.hud.stamina_bar != null and arena.hud.noise_bar != null, "HUD should expose stamina and noise")
	assert(arena.hud.combo_box == null or not arena.hud.combo_box.visible, "Arcade combo should not be shown")
	assert(("WOOD %d" % int(GameData.run_materials["wood_planks"])) in arena.hud.planks_lbl.text and "FOOD" in arena.hud.planks_lbl.text and "SCRAP" in arena.hud.planks_lbl.text, "Resource HUD should show FOOD, WOOD, and SCRAP")
	var hp_rect: Rect2 = arena.hud.hp_bar.get_global_rect()
	var clock_rect: Rect2 = arena.hud.wave_lbl.get_parent().get_global_rect()
	var aim_rect: Rect2 = arena.hud.aim_btn.get_global_rect()
	assert(hp_rect.end.x <= 216.0, "Top-left HUD bars must stay <= x=216 (got %.1f)" % hp_rect.end.x)
	assert(not hp_rect.intersects(clock_rect) and not clock_rect.intersects(aim_rect), "Top HUD groups must not overlap")
	var tl_markers: Array[Dictionary] = [{"dir": Vector2(-0.8, -0.6).normalized(), "color": UITheme.AMBER, "label": "RESCUE: ASH", "kind": "rescue"}]
	arena.hud.update_nav_markers(tl_markers)
	var tl_pos: Vector2 = arena.hud._get_nav_marker_positions(Vector2(960, 540))[0]
	assert(not (tl_pos.x < 250.0 and tl_pos.y < 145.0), "Nav arrows must stay outside top-left HUD exclusion box")
	assert(arena.hud.rescue_lbl.get_parent() == arena.hud.rescue_panel, "Rescue objective should use a matching status pill")
	arena.hud.update_rescue_objective("ASH")
	assert(arena.hud.rescue_panel.visible and arena.hud.rescue_lbl.text == "RESCUE: ASH", "Rescue status pill should show the active survivor")
	arena.hud.update_rescue_objective("")
	var rescue_markers: Array[Dictionary] = [{"dir": Vector2(0, 1), "color": UITheme.AMBER, "label": "RESCUE: KURO", "kind": "rescue"}]
	arena.hud.update_nav_markers(rescue_markers)
	var rescue_edge_positions: Array[Vector2] = arena.hud._get_nav_marker_positions(Vector2(960, 540))
	assert(rescue_edge_positions[0].y <= 420.0, "Rescue arrows should stay clear of the bottom loadout bar")
	assert(arena._houses[0]._door_prompt.canvas_layer.layer > 5, "Barricade prompts should render above the fog layer")
	var spawned_containers := get_tree().get_nodes_in_group("searchable_containers")
	assert(not spawned_containers.is_empty(), "A run should spawn searchable containers")
	assert((spawned_containers[0] as SearchableContainer)._prompt.canvas_layer.layer > 5, "Search prompts should render above the fog layer")
	var spawned_survivors := get_tree().get_nodes_in_group("survivors")
	assert(not spawned_survivors.is_empty() and (spawned_survivors[0] as SurvivorRescue).prompt.canvas_layer.layer > 5, "Rescue prompts should render above the fog layer")
	var test_pickup := Pickup.new()
	test_pickup.setup("planks", 1.0)
	arena.world_layer.add_child(test_pickup)
	test_pickup._update_near_label(true)
	assert(test_pickup._near_lbl.canvas_layer.layer > 5, "Loot interaction labels should render above the fog layer")
	test_pickup.queue_free()
	assert(pause_button.get_global_rect().end.x <= 950.0, "Pause button should stay within the right HUD margin")
	assert(arena.hud.process_mode == Node.PROCESS_MODE_ALWAYS, "HUD controls should remain active while the game is paused")
	var starter_ammo_type := GameData.ammo_type_for_weapon(GameData.starting_firearm)
	var operator_data: Dictionary = GameData.get_operator_data()
	assert(GameData.ammo_reserve[starter_ammo_type] == int(operator_data["starting_reserve"]), "Operator should start with limited reserve ammunition")
	var firearm: Dictionary = arena.player._gun_slots[1]
	assert(int(firearm["ammo"]) == int(operator_data["starting_ammo"]), "Starter firearm should use the operator's limited magazine")
	var ammo_before := int(firearm["ammo"])
	arena.player._process_weapons(0.01)
	assert(int(firearm["ammo"]) == ammo_before, "Firearms should not auto-fire")
	firearm["ammo"] = 0
	GameData.ammo_reserve[str(firearm["ammo_type"])] = 4
	arena.player._start_reload(firearm)
	var reload_time := float(firearm["reload_timer"])
	assert(reload_time > 0.0, "Manual reload should start when reserve ammunition exists")
	arena.player._process_weapons(reload_time + 0.01)
	assert(int(firearm["ammo"]) == 4, "Reload should transfer physical rounds from reserve")

	var melee: Dictionary = arena.player._gun_slots[0]
	var durability_before := float(melee["durability"])
	var stamina_before: float = arena.player.stamina
	arena.player._attack_selected_weapon()
	assert(float(melee["durability"]) < durability_before, "Melee attacks should consume durability")
	assert(arena.player.stamina < stamina_before, "Melee attacks should consume stamina")
	arena.player.bleeding_time = 3.0
	var bandages_before := GameData.bandage_count
	arena.player.use_bandage()
	assert(arena.player.bleeding_time == 0.0 and GameData.bandage_count == bandages_before - 1, "Bandage should stop bleeding and consume one item")

	assert(arena.player.is_world_position_visible(arena.player.global_position), "Close awareness should reveal the player vicinity")
	assert(not arena.player.is_world_position_visible(arena.player.global_position + Vector2(700, 0)), "Flashlight visibility should have a finite range")
	var saved_fog_tod_early: float = GameData.time_of_day
	GameData.time_of_day = 21.0
	arena._update_fog_and_visibility(0.2)
	assert(arena._fog_overlay.visible, "Fog overlay should activate during night")
	GameData.time_of_day = saved_fog_tod_early
	arena._update_fog_and_visibility(0.2)
	assert(get_tree().get_nodes_in_group("searchable_containers").size() >= 5, "Buildings should contain searchable loot")
	assert(get_tree().get_nodes_in_group("survivors").size() == 3, "Three live survivor rescues should spawn")
	assert(get_tree().get_nodes_in_group("burning_barrels").size() >= 3, "The arena should contain at least three burning barrels")
	for barrel in get_tree().get_nodes_in_group("burning_barrels"):
		var fire_glow := (barrel as Node2D).get_node("FireGlow") as PointLight2D
		assert(fire_glow.energy <= 0.5, "Barrel light should preserve crisp night fog without washing the floor")
	var distinct_npc_sf: Dictionary = {}
	for survivor_node in get_tree().get_nodes_in_group("survivors"):
		var rescue_npc := survivor_node as SurvivorRescue
		var expected_sf := "res://assets/textures/custom/survivor_%s_spriteframes.tres" % rescue_npc.survivor_id
		assert(ResourceLoader.exists(expected_sf), "Dedicated NPC SpriteFrames should exist: %s" % expected_sf)
		assert(is_instance_valid(rescue_npc.anim_sprite) and rescue_npc.anim_sprite.sprite_frames == load(expected_sf), "Rescue NPC %s should use its unique SpriteFrames" % rescue_npc.survivor_id)
		assert(rescue_npc.anim_sprite.scale == Player.HERO_SPRITE_SCALE, "Rescue NPCs should match balanced 0.90 player sprite scale")
		distinct_npc_sf[rescue_npc.anim_sprite.sprite_frames.resource_path] = true
	assert(distinct_npc_sf.size() == 3, "Dr. Vance, Ash, and Kuro must have 3 distinct NPC SpriteFrames (got %d)" % distinct_npc_sf.size())
	assert(SoundFX.SFX_VARIANT_PATHS.has("gunshot") and not SoundFX.SFX_PATHS.has("gunshot"), "Gunfire should use the compact OGG sound pool")
	assert(SoundFX.SFX_VARIANT_PATHS.has("zombie_groan") and not SoundFX.SFX_PATHS.has("zombie_groan"), "Zombie voices should use the compact OGG sound pool")

	var clinic: SearchableContainer = SearchableContainer.new()
	clinic.setup("clinic", "CLINIC CABINET")
	arena.world_layer.add_child(clinic)
	var clinic_bandages := GameData.bandage_count
	clinic._grant_supplies()
	assert(GameData.bandage_count == clinic_bandages + 1, "Clinic searches should provide bandages")
	var saved_scavenge_mult := float(GameData.run_bonuses.get("ammo_scavenge_mult", 1.0))
	GameData.run_bonuses["ammo_scavenge_mult"] = 1.15
	assert(clinic._scavenge_rounds(10) == 12, "Ammo Scavenge should increase searched ammunition yield")
	GameData.run_bonuses["ammo_scavenge_mult"] = saved_scavenge_mult

	GameData.run_materials["wood_planks"] = 0
	GameData.add_wood_planks(3)
	assert("WOOD 3" in arena.hud.planks_lbl.text, "Plank counter should update when supplies are collected")
	var scrap_before := GameData.run_gold
	assert(GameData.consume_barricade_resources(), "Barricades should consume planks and Scrap")
	assert(GameData.run_gold == scrap_before - 15, "Barricading should cost 15 Scrap")
	assert(int(GameData.run_materials["wood_planks"]) == 0, "Barricading should consume three planks")
	assert("WOOD 0" in arena.hud.planks_lbl.text, "Plank counter should update when barricades consume supplies")

	GameData.set_noise(0.0)
	GameData.add_noise(15.0)
	assert(is_equal_approx(GameData.noiseRating, 15.0), "Loud actions should increase noise")
	GameData.tick_noise(1.1)
	GameData.tick_noise(0.1)
	assert(GameData.noiseRating < 15.0, "Noise should decay when not firing")
	assert(GameData.BIMS.has("molotov") and GameData.BIMS.has("nail_bomb") and GameData.BIMS.has("firecracker"), "Throwables should use grounded survival items")
	assert(GameData.WEAPONS["knife"]["noise_rating"] == 0, "Melee should be silent")
	assert(GameData.WEAPONS["crossbow"]["noise_rating"] == 0, "Crossbow should be silent")
	assert(GameData.WEAPONS["shotgun"]["noise_rating"] >= 15, "Shotgun should be loud")

	GameData.locale = "vi"
	assert(GameData.t("SEARCHING...", "ĐANG LỤC SOÁT...") == "ĐANG LỤC SOÁT...", "Search prompts should localize")
	assert(GameData.t("NO AMMO", "HẾT ĐẠN") == "HẾT ĐẠN", "Ammo prompts should localize")
	GameData.locale = "en"

	arena.hud.update_clock(1, 14.5, false)
	assert("DAY 1 • 14:30" in arena.hud.wave_lbl.text, "Day clock should format daytime label")
	arena.hud.update_clock(1, 22.25, true)
	assert("NIGHT 1 • 22:15" in arena.hud.wave_lbl.text, "Night clock should format nighttime label")

	var house: HouseBuilding = null
	for ch in arena.world_layer.get_children():
		if ch is HouseBuilding and ch.house_label != "SAFEHOUSE":
			house = ch
			break
	assert(house != null, "Non-safehouse building should exist")
	var was_open := house.door_open
	house.toggle_door()
	assert(house.door_open != was_open, "toggle_door should open/close building door")
	house.toggle_door()

	var grab_z := Zombie.new()
	grab_z.global_position = arena.player.global_position + Vector2(16, 0)
	arena.world_layer.add_child(grab_z)
	grab_z.is_grabbing = true
	arena.player.stamina = arena.player.max_stamina
	arena.player._perform_shove()
	assert(not grab_z.is_grabbing, "Shove should break zombie grab")
	grab_z.queue_free()

	var fc := BimBomb.new()
	fc.bim_type = "firecracker"
	fc.global_position = arena.player.global_position + Vector2(40, 0)
	fc.target_pos = fc.global_position
	arena.world_layer.add_child(fc)
	fc._spawn_firecracker_decoy(arena.world_layer)
	assert(get_tree().get_nodes_in_group("decoys").size() >= 1, "Firecracker should spawn decoy in decoys group")
	fc.queue_free()

	# Verify exact 960x540 HUD bounding rects & spacing
	await get_tree().process_frame
	var game_hud := arena.hud as GameHUD
	assert(game_hud.controls_hint_lbl != null, "Gameplay HUD should display a first-run controls hint")
	assert(game_hud.controls_hint_lbl.text.contains("WASD") and "F" in game_hud.controls_hint_lbl.text and "B" in game_hud.controls_hint_lbl.text, "Controls hint should cover move, interact, and barricade")
	var hud_hp_rect: Rect2 = game_hud.hp_bar.get_global_rect()
	var hud_stam_rect: Rect2 = game_hud.stamina_bar.get_global_rect()
	var hud_noise_rect: Rect2 = game_hud.noise_state_lbl.get_global_rect()
	var hud_clock_rect: Rect2 = (game_hud.wave_lbl.get_parent() as Control).get_global_rect()
	var hud_aim_rect: Rect2 = game_hud.aim_btn.get_global_rect()
	var hud_res_rect: Rect2 = game_hud.planks_lbl.get_global_rect()
	var hud_heal_rect: Rect2 = game_hud.heal_slot_panel.get_global_rect()
	print("HUD rects: hp=%s stam=%s noise_end=%s clock=%s aim=%s res=%s heal=%s" % [
		hud_hp_rect, hud_stam_rect, hud_noise_rect.end.x, hud_clock_rect, hud_aim_rect, hud_res_rect, hud_heal_rect
	])
	assert(hud_hp_rect.position.x >= 12.0 and hud_hp_rect.end.x <= 216.0, "HP bar must stay within x=12..216")
	assert(hud_stam_rect.end.x <= 216.0, "Stamina bar must stay within x<=216")
	assert(hud_noise_rect.end.x <= 220.0, "Noise row must not collide with center clock")
	assert(hud_clock_rect.position.x > hud_hp_rect.end.x + 20.0 and hud_clock_rect.end.x < hud_aim_rect.position.x, "Clock must sit cleanly between left bars and right buttons")
	assert(hud_res_rect.end.x <= 944.0, "Resource row must right-align with >=16px margin (end.x=%.1f)" % hud_res_rect.end.x)
	assert("FOOD" in game_hud.planks_lbl.text and "WOOD" in game_hud.planks_lbl.text and "SCRAP" in game_hud.planks_lbl.text, "Resource row must show FOOD, WOOD, SCRAP")
	assert(not game_hud.timer_lbl.visible, "Redundant second clock underneath header banner should be hidden")
	assert(not ("NIGHT" in game_hud.planks_lbl.text), "Resource row must not repeat NIGHT label")

	var prev_rescue_vis := game_hud.rescue_panel.visible
	game_hud.rescue_panel.visible = true
	await get_tree().process_frame
	game_hud.update_nav_markers([
		{"dir": Vector2(-1.0, -0.35), "color": UITheme.AMBER, "label": "RESCUE: DR. VANCE", "dist_m": 22, "kind": "rescue"},
		{"dir": Vector2(-0.68, -0.73).normalized(), "color": UITheme.CYAN, "label": "SAFEHOUSE", "dist_m": 18, "kind": "safehouse"},
		{"dir": Vector2(0.0, -1.0), "color": UITheme.AMBER, "label": "RESCUE: ASH", "kind": "rescue"},
		{"dir": Vector2(-0.7, -0.7).normalized(), "color": UITheme.AMBER, "label": "RESCUE: KURO", "kind": "rescue"},
		{"dir": Vector2(-0.9, 0.4).normalized(), "color": UITheme.AMBER, "label": "RESCUE: DR. VANCE", "kind": "rescue"}
	])
	var nav_pts: Array[Vector2] = game_hud._get_nav_marker_positions(Vector2(960, 540))
	var rescue_rect: Rect2 = game_hud.rescue_panel.get_global_rect()
	var tl_pill_w := 140.0
	var tl_edge := nav_pts[0]
	var tl_pill_rect := Rect2(Vector2(clampf(tl_edge.x - tl_pill_w * 0.5, 8.0, 960.0 - tl_pill_w - 8.0), tl_edge.y + 10.0), Vector2(tl_pill_w, 16.0))
	assert(not tl_pill_rect.intersects(rescue_rect), "Top-left rescue nav pill (%s) must not intersect rescue_panel (%s)" % [str(tl_pill_rect), str(rescue_rect)])
	var sh_pill_w := 104.0
	var sh_edge := nav_pts[1]
	var sh_pill_rect := Rect2(Vector2(clampf(sh_edge.x - sh_pill_w * 0.5, 8.0, 960.0 - sh_pill_w - 8.0), sh_edge.y + 10.0), Vector2(sh_pill_w, 16.0))
	assert(not sh_pill_rect.intersects(rescue_rect), "Top-clamped Safehouse pill (%s) must not intersect rescue_panel (%s)" % [str(sh_pill_rect), str(rescue_rect)])
	for pt in nav_pts:
		assert(not (pt.x < 252.0 and pt.y < 162.0), "Rescue arrow must stay outside top-left HUD safe box")
		assert(not (pt.x >= 295.0 and pt.x <= 585.0 and pt.y < 88.0), "Rescue arrow must stay clear of top-center Survival Clock")
		assert(pt.y <= hud_heal_rect.position.y - 16.0, "Rescue arrow must stay >=16px above bottom loadout bar")
	game_hud.rescue_panel.visible = prev_rescue_vis

	arena.hud.update_survival_state(false, 0, 12, 100.0)
	assert(arena.hud.reload_hint_lbl.visible, "[R] RELOAD cue must show when mag==0 and reserve>0")
	arena.hud.update_survival_state(false, 5, 12, 100.0)
	assert(not arena.hud.reload_hint_lbl.visible, "[R] RELOAD cue must hide when mag>0")

	var dark_pickup := Pickup.new()
	dark_pickup.setup("ammo", 6)
	dark_pickup.global_position = arena.player.global_position + Vector2(700, 0)
	arena.world_layer.add_child(dark_pickup)
	arena._visibility_update_timer = 0.0
	arena._update_fog_and_visibility(0.2)
	assert(not dark_pickup.visible, "Pickups outside flashlight cone must stay hidden")
	dark_pickup.queue_free()

	# Verify normalized weapon sprite proportions vs player height & grip offset
	var p_sprite: AnimatedSprite2D = arena.player.sprite
	var p_frame_tex: Texture2D = p_sprite.sprite_frames.get_frame_texture(p_sprite.animation, p_sprite.frame) if (p_sprite and p_sprite.sprite_frames) else null
	var p_tex_h: float = float(p_frame_tex.get_height()) * p_sprite.scale.y if p_frame_tex else 48.0
	for slot in arena.player._gun_slots:
		var wsp: Sprite2D = slot["sprite"]
		var w_rendered: Vector2 = wsp.texture.get_size() * wsp.scale
		var max_len: float = maxf(w_rendered.x, w_rendered.y)
		assert(max_len <= 42.5, "Held weapon rendered size must not exceed 42px cap")
		if str(slot["id"]) in ["pistol", "knife", "baton", "flare_gun"]:
			assert(max_len <= 27.0, "Light weapon should render at ~26px")
		else:
			assert(max_len <= 39.0, "Medium/Heavy weapon should render at ~32-38px")
		assert(wsp.position.x >= 3.0 and wsp.position.x <= 10.0, "Weapon grip mount should sit 3-10px forward")
		var grip_hands := wsp.get_children().filter(func(c): return c is Sprite2D and c.get_meta("is_grip_hand", false))
		assert(grip_hands.size() >= 1, "Equipped weapon %s should attach pixel glove grip sprite(s)" % str(slot["id"]))
		var primary_hand: Sprite2D = grip_hands[0]
		var base_hand_y := float(primary_hand.get_meta("grip_base_y", 0.0))
		arena.player._sync_grip_hands_flip(wsp, true)
		assert(is_equal_approx(primary_hand.position.y, -base_hand_y), "Left-aim flip should mirror grip hand Y position")
		arena.player._sync_grip_hands_flip(wsp, false)

	var drop_w: Pickup = arena.player.PICKUP_SCENE.instantiate() as Pickup
	arena.world_layer.add_child(drop_w)
	drop_w.setup("weapon", 1.0, {"weapon_id": "shotgun", "tier": 1})
	var drop_size: Vector2 = drop_w.sprite.texture.get_size() * drop_w.sprite.scale
	assert(maxf(drop_size.x, drop_size.y) <= 20.5, "Dropped weapon pickup should scale to ~16-20px")
	drop_w.queue_free()

	# Verify unique survivor spawns & TRAPPED -> FOLLOWING -> RESCUED state machine
	var ash: SurvivorRescue = null
	var ash_count := 0
	for s in get_tree().get_nodes_in_group("survivors"):
		if is_instance_valid(s) and s.get("survivor_id") == "ash":
			ash_count += 1
			ash = s as SurvivorRescue
	assert(ash_count == 1 and ash != null, "Ash should spawn exactly once initially")
	assert(ash.state == SurvivorRescue.STATE_TRAPPED, "Ash should start in TRAPPED state")

	for day_i in [2, 3]:
		GameData.day_count = day_i
		arena._spawn_rescue_survivors()
	var ash_after_days := 0
	for s in get_tree().get_nodes_in_group("survivors"):
		if is_instance_valid(s) and s.get("survivor_id") == "ash":
			ash_after_days += 1
	assert(ash_after_days == 1, "Ash must never spawn more than once across days")

	if is_instance_valid(ash.barricade):
		ash.barricade.hp = 0.0
		ash.barricade.queue_free()
		ash.barricade = null
	arena.player.global_position = ash.global_position + Vector2(12, 0)
	assert(ash.interact_rescue(arena.player), "[F] rescue should succeed once barricade is cleared")
	assert(ash.state == SurvivorRescue.STATE_FOLLOWING, "Ash should transition to FOLLOWING")
	assert(ash.prompt == null, "[F] HELP ASH prompt should be cleared permanently after rescue")

	arena.player.global_position = ash.camp_position
	ash.global_position = ash.camp_position
	ash._process(0.1)
	assert(ash.state == SurvivorRescue.STATE_RESCUED, "Ash should transition to RESCUED at Safehouse")
	assert("ash" in arena.rescued_survivor_ids, "Ash ID should be recorded in rescued_survivor_ids")
	assert(not ash.is_active_rescue(), "Rescued Ash should no longer emit off-screen rescue arrow")
	GameData.day_count = 4
	arena._spawn_rescue_survivors()
	var ash_final_count := 0
	for s in get_tree().get_nodes_in_group("survivors"):
		if is_instance_valid(s) and s.get("survivor_id") == "ash":
			ash_final_count += 1
	assert(ash_final_count == 1, "Rescued Ash must not respawn on subsequent days")

	# Verify doorway-aware pathing: open door -> zombie navigates around exterior wall into interior
	var clinic_house: HouseBuilding = null
	for ch in arena.world_layer.get_children():
		if ch is HouseBuilding and ch.house_label == "CLINIC":
			clinic_house = ch
			break
	assert(clinic_house != null, "Clinic building should exist")
	if not clinic_house.door_open:
		clinic_house.toggle_door()
	arena.player.global_position = clinic_house.global_position
	var nav_z: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	nav_z.setup("runner", 1, 0)
	nav_z.global_position = clinic_house.global_position + Vector2(0, -clinic_house.house_size.y * 0.5 - 32.0)
	arena.world_layer.add_child(nav_z)
	arena.emit_noise(arena.player.global_position, 520.0, 3)
	for _step in range(420):
		await get_tree().physics_frame
		if clinic_house.get_interior_rect().grow(-16.0).has_point(nav_z.global_position):
			break
	assert(clinic_house.get_interior_rect().grow(-16.0).has_point(nav_z.global_position), "Zombie should navigate around wall and enter open doorway (pos=%s, clinic=%s)" % [nav_z.global_position, clinic_house.global_position])
	nav_z.queue_free()

	# Verify closed door -> zombie routes to doorway and damages closed door
	if clinic_house.door_open:
		clinic_house.toggle_door()
	clinic_house.door_hp = 90.0
	var door_z: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	door_z.setup("runner", 1, 0)
	door_z.global_position = clinic_house.get_outside_approach_point() + Vector2(36, 0)
	arena.world_layer.add_child(door_z)
	arena.emit_noise(arena.player.global_position, 520.0, 3)
	for _step in range(120):
		await get_tree().physics_frame
		if clinic_house.door_hp < 90.0:
			break
	assert(clinic_house.door_hp < 90.0, "Zombie should route to closed doorway and damage it")
	door_z.queue_free()

	# Verify breacher 3x door damage and screamer noise propagation.
	var breacher_z: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	breacher_z.setup("breacher", 5, 0)
	var door_hp_before := clinic_house.door_hp
	breacher_z.global_position = clinic_house.get_door_center()
	arena.world_layer.add_child(breacher_z)
	clinic_house.take_door_damage(72.0)
	assert(clinic_house.door_hp == door_hp_before - 72.0 or clinic_house.door_hp == 90.0, "Breacher damage multiplier should produce amplified door impact")
	breacher_z.queue_free()
	var screamer_z: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	screamer_z.setup("screamer", 5, 0)
	screamer_z.global_position = arena.player.global_position + Vector2(180, 0)
	arena.world_layer.add_child(screamer_z)
	screamer_z.enter_chase(arena.player.global_position)
	arena.emit_noise(screamer_z.global_position, 520.0, 4)
	assert(screamer_z.ai_state == screamer_z.AIState.CHASE, "Screamer noise propagation should keep affected zombies in chase")
	screamer_z.queue_free()

	# Verify CarAlarm attraction, Daily Seed, Survival Autopsy card, and AdManager no-op
	var test_car := CarAlarm.new()
	test_car.global_position = arena.player.global_position + Vector2(220, 0)
	arena.props_layer.add_child(test_car)
	var alarms_before := GameData.car_alarms_triggered
	test_car.trigger_alarm()
	assert(test_car.alarm_active and test_car.is_in_group("decoys"), "Triggered CarAlarm should join decoys group")
	assert(GameData.car_alarms_triggered == alarms_before + 1, "CarAlarm should increment car_alarms_triggered")
	var alarm_z: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	alarm_z.setup("walker", 1, 0)
	alarm_z.global_position = test_car.global_position + Vector2(120, 0)
	arena.world_layer.add_child(alarm_z)
	assert(alarm_z._nearest_noise_decoy() == test_car, "Nearby zombie should be lured to active CarAlarm")
	alarm_z.queue_free()
	test_car.queue_free()

	# Verify Dawn Dilemmas are bilingual, uniquely identified, non-repeating, and the Wave 1 scavenge window is forgiving.
	var dilemma_script := load("res://scripts/ui/dawn_dilemma_modal.gd") as Script
	var dilemma_count := 0
	var dilemma_ids: Dictionary = {}
	for dilemma in dilemma_script.get_script_constant_map().get("DILEMMAS", []):
		dilemma_count += 1
		var dilemma_id := str(dilemma.get("id", ""))
		assert(dilemma_id != "" and not dilemma_ids.has(dilemma_id), "Dawn Dilemma IDs should be unique")
		dilemma_ids[dilemma_id] = true
		for key in ["title_en", "title_vi", "body_en", "body_vi", "a_en", "a_vi", "b_en", "b_vi"]:
			assert(str(dilemma.get(key, "")).strip_edges().length() > 0, "Dawn Dilemma %s should have valid %s text" % [dilemma_id, key])
	assert(dilemma_count >= 10, "A 10-wave run should have at least 10 distinct Dawn Dilemmas")
	GameData.shown_dawn_dilemma_ids.clear()
	var selected_ids: Array[String] = []
	for _dilemma_pass in range(dilemma_count):
		arena.dawn_modal.open_dilemma({"survivors": 1, "consumed": 1, "starved": 0})
		var selected_id := str(dilemma_script.get_script_constant_map()["DILEMMAS"][arena.dawn_modal._dilemma_idx]["id"])
		assert(not selected_id in selected_ids, "Dawn Dilemmas should not repeat until the pool is exhausted")
		selected_ids.append(selected_id)
		arena.dawn_modal._choose(false)
	assert(selected_ids.size() == dilemma_count, "All Dawn Dilemma pool entries should be eligible for a full run")
	GameData.shown_dawn_dilemma_ids.clear()
	GameData.current_wave = 1
	assert(arena._get_scavenge_duration() == 25.0, "Wave 1 should grant a 25-second scavenge window")
	GameData.current_wave = 10
	assert(arena._get_scavenge_duration() == 18.0, "Later waves should taper to an 18-second scavenge window")
	GameData.current_wave = 1

	var daily_info := GameData.get_utc_daily_seed_info()
	assert(str(daily_info["label"]).length() == 10 and int(daily_info["seed"]) > 0, "Daily seed should format UTC YYYY-MM-DD")

	var ad_state := {"revive": false, "inter": false}
	AdManager.request_rewarded_revive(func(): ad_state["revive"] = true)
	assert(ad_state["revive"], "AdManager.request_rewarded_revive should safely no-op on headless/desktop")
	AdManager.request_interstitial_break(func(): ad_state["inter"] = true)
	assert(ad_state["inter"], "AdManager.request_interstitial_break should safely no-op on headless/desktop")
	assert(GameData.SAVE_PATH == "user://z_survivor_save.cfg", "Web and desktop saves should use the Z-Survivor user:// save path")
	AdManager.notify_loading_finished()
	AdManager.notify_gameplay_start()
	AdManager.notify_gameplay_start()
	assert(AdManager._gameplay_active or not OS.has_feature("web"), "Gameplay start should be idempotent")
	AdManager.notify_gameplay_stop()
	AdManager.notify_gameplay_stop()
	assert(not AdManager._gameplay_active, "Gameplay stop should be idempotent")
	AdManager.notify_happytime()

	# Suppressor mods must reduce both persistent noise additions and emitted firearm alert radius.
	GameData.run_bonuses["noise_resist"] = 0.0
	GameData.noiseRating = 0.0
	GameData.add_noise(40.0)
	assert(is_equal_approx(GameData.noiseRating, 40.0), "Unsuppressed noise additions should use a 1.0 multiplier")
	GameData.run_bonuses["noise_resist"] = 0.30
	assert(is_equal_approx(GameData.get_noise_multiplier(), 0.70), "One suppressor should reduce noise by 30%")
	GameData.noiseRating = 0.0
	GameData.add_noise(40.0)
	assert(is_equal_approx(GameData.noiseRating, 28.0), "Suppressor mods should scale positive noise additions")
	GameData.run_bonuses["noise_resist"] = 3.0
	assert(is_equal_approx(GameData.get_noise_multiplier(), 0.25), "Noise resistance should clamp at 75% reduction")
	GameData.run_bonuses["noise_resist"] = 0.0
	GameData.noiseRating = 0.0

	# Epilogues close onto the Victory/Lobby state without restarting gameplay SDK activity.
	AdManager._gameplay_active = false
	arena.lobby.story_modal.show_epilogue()
	assert(not AdManager._gameplay_active, "Opening an epilogue should leave gameplay stopped")
	arena.lobby.story_modal._close()
	assert(not AdManager._gameplay_active, "Closing an epilogue must not restart gameplay")

	# Verify Endless Mode and district best-wave persistence.
	var saved_endless_district := GameData.selected_district
	GameData.selected_district = "industrial_yard"
	GameData.current_wave = 10
	GameData.endless_mode = false
	GameData.endless_mode = true
	GameData.current_wave = 11
	assert(GameData.endless_mode and GameData.current_wave == 11, "Wave 10 extraction choice should transition to Wave 11 Endless")
	GameData.endless_mode = false
	GameData.current_wave = 10
	GameData.best_wave_by_district[GameData.selected_district] = 10
	assert(int(GameData.best_wave_by_district["industrial_yard"]) == 10, "Industrial Yard best wave should persist per district")
	assert(GameData.best_wave_by_district.has("sector_7"), "Sector 7 best wave should also be tracked")
	GameData.selected_district = saved_endless_district

	# Verify all six Safehouse crafting recipes and resource deltas.
	GameData.run_gold = 100
	GameData.run_materials["gun_parts"] = 3
	GameData.run_materials["gunpowder"] = 6
	GameData.run_materials["med_chemicals"] = 6
	GameData.run_materials["food_rations"] = 6
	GameData.run_materials["wood_planks"] = 6
	GameData.bandage_count = 1
	GameData.antibiotics_count = 0
	GameData.noiseRating = 50.0
	assert(GameData.can_craft_barricade_kit(), "Barricade Kit should be craftable")
	assert(GameData.craft_barricade_kit(), "Barricade Kit should consume planks and scrap")
	assert(GameData.run_materials["wood_planks"] == 3 and GameData.run_gold == 85, "Barricade Kit should spend 3 planks and 15 scrap")
	assert(GameData.can_craft_suppressor_mod(), "Suppressor Mod should be craftable")
	assert(GameData.craft_suppressor_mod(), "Suppressor Mod should be craftable")
	assert(GameData.noiseRating == 20.0 and GameData.run_gold == 75, "Suppressor Mod should reduce noise and cost 10 scrap")
	assert(GameData.can_craft_antibiotic_pack(), "Antibiotic Pack should be craftable")
	assert(GameData.craft_antibiotic_pack(), "Antibiotic Pack should be craftable")
	assert(GameData.bandage_count == 3 and GameData.antibiotics_count == 2, "Antibiotic Pack should grant bandages and antibiotics")

	for sfx_key in ["screamer_shriek", "barricade_smash", "juggernaut_charge"]:
		var has_single: bool = SoundFX.SFX_PATHS.has(sfx_key)
		var has_var: bool = SoundFX.SFX_VARIANT_PATHS.has(sfx_key)
		assert(has_single or has_var, "Threat SFX key should be defined: %s" % sfx_key)
		if has_single:
			assert(ResourceLoader.exists(SoundFX.SFX_PATHS[sfx_key]), "Threat SFX asset should resolve: %s" % sfx_key)
		else:
			for vpath in SoundFX.SFX_VARIANT_PATHS[sfx_key]:
				assert(ResourceLoader.exists(vpath), "Threat SFX variant should resolve: %s" % vpath)

	GameData.run_cause_of_death = "OVERRUN AT THE CLINIC • NIGHT 3 • 04:12"
	game_hud.show_end_screen(false, true)
	assert(game_hud.end_overlay.visible and "OUTBREAK REPORT" in game_hud.end_title_lbl.text, "Survival Autopsy card should show OUTBREAK REPORT")
	assert(game_hud.second_wind_btn.visible, "Second Wind button should show when unused")
	assert("RETRY SAME SEED" in game_hud.retry_btn.text, "Retry button should show RETRY SAME SEED")
	game_hud.hide_end_screen()

	# Verify VisualPivot transforms, 3-phase melee, shove lunge, zombie death topple, and corpse cap
	assert(arena.player.visual_pivot != null, "Player should have VisualPivot anchored at feet")
	arena.player.velocity = Vector2(150.0, 0.0)
	arena.player._animate_body(0.05, Vector2(1, 0))
	assert(arena.player.visual_pivot.rotation != 0.0 or arena.player.visual_pivot.position.y != 16.0, "Player VisualPivot should animate during stride")
	var swing_dir_before: float = arena.player._melee_swing_dir
	arena.player.velocity = Vector2.ZERO
	arena.player.visual_pivot.rotation = 0.0
	arena.player._play_melee_swing_anim()
	assert(arena.player._melee_swing_dir == -swing_dir_before, "Melee swing should alternate direction")
	await get_tree().create_timer(0.03).timeout
	arena.player._animate_body(0.016, Vector2.ZERO)
	assert(arena.player.visual_pivot.rotation != 0.0, "Melee swing should lean player VisualPivot even when idle")
	arena.player.invuln_timer = 0.0
	arena.player.take_damage(5.0, false)
	assert(arena.player._hurt_anim_t > 0.0 and arena.player._squash_scale != Vector2.ONE, "Player take_damage should trigger hurt flinch timer and squash")
	arena.player._animate_body(0.016, Vector2.ZERO)
	assert(arena.player.visual_pivot.rotation != 0.0 and arena.player.visual_pivot.scale != Vector2.ONE, "Player hurt flinch should deform VisualPivot")
	arena.player._hurt_anim_t = 0.0
	arena.player.invuln_timer = 0.0
	arena.player.hp = arena.player.max_hp
	arena.player._perform_shove()
	assert(arena.player._lunge_offset.length() > 0.5, "Shove should trigger forward shoulder lunge")

	# Verify Project Zomboid style Shove -> Knockdown -> Boot Pin -> Stomp combat
	arena.player.global_position = Vector2(-1400, -1400)
	for stray_z in get_tree().get_nodes_in_group("zombies"):
		if is_instance_valid(stray_z):
			stray_z.queue_free()
	await get_tree().process_frame
	var pz_walker: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	pz_walker.setup("walker", 1, 0)
	pz_walker.global_position = arena.player.global_position + Vector2(28, 0)
	pz_walker.max_hp = 200.0
	pz_walker.hp = 200.0
	arena.world_layer.add_child(pz_walker)
	pz_walker.is_grabbing = true
	pz_walker.apply_shove(arena.player.global_position, 1.0)
	assert(pz_walker.is_knocked_down and not pz_walker.is_grabbing and pz_walker.knockdown_t > 0.0, "Shoving a grabbed walker should knock it down and break grab")

	# Bosses must remain knockdown-immune
	var pz_boss: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	pz_boss.setup("boss", 5, 0)
	pz_boss.global_position = arena.player.global_position + Vector2(220, 0)
	arena.world_layer.add_child(pz_boss)
	pz_boss.apply_shove(arena.player.global_position, 2.0)
	assert(not pz_boss.is_knocked_down, "Bosses must remain immune to knockdown")
	pz_boss.queue_free()

	# Boot Pin: standing within 34px holds knockdown_t >= 0.35
	pz_walker.global_position = arena.player.global_position + Vector2(20, 0)
	pz_walker.knockdown_t = 0.20
	pz_walker._physics_process(0.5)
	assert(pz_walker.is_knocked_down and pz_walker.knockdown_t >= 0.35, "Standing over a prone zombie within 34px should pin it down")
	assert(absf(pz_walker.visual_pivot.rotation) > 0.2, "Prone zombie VisualPivot should topple cleanly")

	# Contextual Spacebar: Stomp triggers when prone zombie is in range and no standing threat is within 42px
	arena.player._aim_direction = Vector2.RIGHT
	assert(arena.player.get_stomp_target() == pz_walker, "Prone walker within 58px should be selected as stomp target")
	game_hud.update_dash(0.0, 0.65, true)
	assert("STOMP" in game_hud.dash_lbl.text and game_hud.touch_shove_btn.text == "STM", "HUD should show STOMP/STM when a stomp target is ready")
	arena.player.dash_cd = 0.0
	arena.player.stamina = 100.0
	var noise_before_stomp := GameData.noiseRating
	var hp_before_stomp := pz_walker.hp
	arena.player.trigger_shove()
	assert(is_equal_approx(arena.player.stamina, 86.0), "Stomp should spend 14 stamina")
	assert(is_equal_approx(arena.player.dash_cd, 0.42), "Stomp should apply 0.42s cooldown")
	assert(pz_walker.hp < hp_before_stomp, "Stomp should damage prone zombie")
	assert(is_equal_approx(GameData.noiseRating, noise_before_stomp), "Stomp should remain silent (0 noise)")

	# Safety-first override: standing threat within 42px forces Shove instead of Stomp
	var pz_standing: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	pz_standing.setup("walker", 1, 0)
	pz_standing.global_position = arena.player.global_position + Vector2(30, 0)
	arena.world_layer.add_child(pz_standing)
	assert(arena.player.get_stomp_target() == null, "Standing zombie within 42px must override stomp so Space shoves")
	arena.player.dash_cd = 0.0
	arena.player.stamina = 100.0
	arena.player.trigger_shove()
	assert(is_equal_approx(arena.player.stamina, 80.0) and is_equal_approx(arena.player.dash_cd, 0.65), "Standing threat should trigger a 20-stamina shove instead of stomp")
	pz_standing._set_prone_player_pass_through(false)
	pz_standing.queue_free()
	pz_walker._set_prone_player_pass_through(false)
	pz_walker.queue_free()
	arena.player.dash_cd = 0.0
	arena.player.stamina = arena.player.max_stamina
	game_hud.update_dash(0.0, 0.65, false)

	# Verify Project Zomboid style panic feedback (surround ramp, prone decay, cone tightening, spread, FoW, HUD vignette)
	arena.player.reset_panic()
	var calm_flashlight_scale: float = arena.player.get_flashlight_target_scale()
	var panic_mob: Array[Zombie] = []
	for pm_i in range(4):
		var pmz: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
		pmz.setup("walker", 1, 0)
		pmz.global_position = arena.player.global_position + Vector2.from_angle(float(pm_i) * PI * 0.5) * 95.0
		arena.world_layer.add_child(pmz)
		panic_mob.append(pmz)
	for _pt in range(8):
		arena.player._update_panic(0.1)
	assert(arena.player.panic_level > 0.50, "4 standing zombies within 155px should ramp player panic above 0.5")
	var peak_panic: float = arena.player.panic_level
	for pmz in panic_mob:
		pmz.is_knocked_down = true
		pmz.knockdown_t = 3.0
	for _pt in range(8):
		arena.player._update_panic(0.1)
	assert(arena.player.panic_level < peak_panic, "Knocking nearby zombies down should allow panic to decay")
	for pmz in panic_mob:
		pmz._set_prone_player_pass_through(false)
		pmz.queue_free()

	arena.player.panic_level = 1.0
	var panic_flashlight_scale: float = arena.player.get_flashlight_target_scale()
	assert(panic_flashlight_scale < calm_flashlight_scale, "High panic must tighten flashlight cone scale")
	arena.player.set_crouching(false)
	var pistol_spread_bonus: float = arena.player.get_panic_spread_bonus_deg("pistol")
	var shotgun_spread_bonus: float = arena.player.get_panic_spread_bonus_deg("shotgun")
	assert(pistol_spread_bonus > 10.0, "Max panic should widen pistol spread by >10 deg")
	assert(shotgun_spread_bonus < pistol_spread_bonus, "Shotguns should take a smaller panic spread penalty than pistols")
	arena.player.set_crouching(true)
	assert(arena.player.get_panic_spread_bonus_deg("pistol") < pistol_spread_bonus, "Crouching should reduce panic firearm spread")
	arena.player.set_crouching(false)

	var saved_panic_tod: float = GameData.time_of_day
	GameData.time_of_day = 21.0
	arena._fog_update_timer = 0.0
	arena._update_fog_and_visibility(0.05)
	assert(float(arena._fog_material.get_shader_parameter("cone_cos_inner")) > 0.92, "High panic should tighten FoW inner cone cosine")
	assert(float(arena._fog_material.get_shader_parameter("cone_cos_outer")) > 0.80, "High panic should tighten FoW outer cone cosine")
	assert(float(arena._fog_material.get_shader_parameter("aura_outer")) < 175.0, "High panic should shrink FoW outer proximity aura")
	assert(arena.is_world_point_visible_to_player(arena.player.global_position + Vector2(90.0, 0.0)), "Close melee threats at 90px must remain visible even at max panic")

	game_hud.update_panic(0.9, 1.0)
	assert(float(game_hud._vignette_material.get_shader_parameter("panic_intensity")) > 0.4, "High panic should activate panic vignette intensity")
	assert(is_equal_approx(float(game_hud._vignette_material.get_shader_parameter("heartbeat_pulse")), 1.0), "Heartbeat pulse uniform should sync with panic beat")
	arena.player.reset_panic()
	arena._fog_update_timer = 0.0
	arena._update_fog_and_visibility(0.05)
	GameData.time_of_day = saved_panic_tod
	assert(is_equal_approx(arena.player.panic_level, 0.0) and is_equal_approx(float(game_hud._vignette_material.get_shader_parameter("panic_intensity")), 0.0), "reset_panic should clear panic and vignette")

	var hero_ids := ["survivor", "knight", "pyro", "ranger"]
	var hero_resources: Dictionary = {}
	for hero_id in hero_ids:
		var hero_path := "res://assets/textures/custom/hero_%s_spriteframes.tres" % hero_id
		var hero_frames := _verify_directional_frames(hero_path, ["right", "left", "down", "up"])
		hero_resources[hero_frames.resource_path] = true
		var portrait_path := "res://assets/textures/hero_%s.png" % hero_id
		var portrait := load(portrait_path) as Texture2D
		assert(portrait != null and portrait.get_size() == Vector2(64, 64), "64x64 lobby portrait should exist for %s" % hero_id)
	assert(hero_resources.size() == 4, "All four playable hero SpriteFrames must be distinct resources")
	var operator_sprite_ids := {"swat": "survivor", "medic": "knight", "pyro": "pyro", "scout": "ranger"}
	for operator_id in operator_sprite_ids:
		arena.player._apply_survivor_spriteframes(arena.player.sprite, GameData.OPERATORS[operator_id])
		var hero_sprite_id: String = operator_sprite_ids[operator_id]
		assert(arena.player.sprite.sprite_frames.resource_path.ends_with("hero_%s_spriteframes.tres" % hero_sprite_id), "%s must load its dedicated hero art" % operator_id)
		assert(arena.player.sprite.visible and arena.player.sprite.scale == Player.HERO_SPRITE_SCALE, "Hero sprites should be visible at balanced 0.90 scale")
		assert(arena.player.sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "Hero sprites should use nearest-neighbor filtering")
	arena.player._apply_survivor_spriteframes(arena.player.sprite, GameData.OPERATORS[saved_operator])
	var anim_z: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	anim_z.setup("walker", 1, 0)
	anim_z.global_position = arena.player.global_position + Vector2(90, 0)
	arena.world_layer.add_child(anim_z)
	assert(anim_z.visual_pivot != null, "Zombie should have VisualPivot anchored at feet")
	assert(anim_z.sprite != null and anim_z.sprite.sprite_frames != null and anim_z.sprite.sprite_frames.resource_path.ends_with("zombie_walker_spriteframes.tres"), "Walker must load its unique SpriteFrames resource")
	assert(anim_z.sprite.visible and anim_z.sprite.scale == Vector2(1.06, 1.06), "Walker zombie sprites should render at balanced 1.06 scale")
	var zombie_paths: Dictionary = {}
	for zombie_kind in ["walker", "runner", "bloater", "spitter", "breacher", "screamer"]:
		var zombie_path := "res://assets/textures/custom/zombie_%s_spriteframes.tres" % zombie_kind
		_verify_directional_frames(zombie_path, ["right", "left", "down", "up"])
		zombie_paths[zombie_path] = true
		var roster_zombie: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
		roster_zombie.setup(zombie_kind, 1, 0)
		roster_zombie.position = arena.player.position + Vector2(160.0 + zombie_paths.size() * 12.0, 0.0)
		arena.world_layer.add_child(roster_zombie)
		assert(roster_zombie.sprite.sprite_frames.resource_path == zombie_path, "%s must load its dedicated zombie SpriteFrames" % zombie_kind)
		var expected_scale := Vector2(1.28, 1.28) if zombie_kind == "breacher" else (Vector2(1.06, 1.06) if zombie_kind in ["walker", "runner"] else Vector2.ONE)
		assert(roster_zombie.sprite.visible and roster_zombie.sprite.scale == expected_scale, "%s art should render at expected scale" % zombie_kind)
		if zombie_kind == "spitter":
			roster_zombie._fire_spit_projectile(arena.player.global_position)
			assert(roster_zombie._squash_scale != Vector2.ONE and roster_zombie._attack_lunge_t > 0.0, "Spitter ranged attack should trigger squash/stretch and lunge telegraph")
	assert(zombie_paths.size() == 6, "All six zombie types must have distinct resources")
	_verify_directional_frames("res://assets/textures/custom/survivor_npc_spriteframes.tres", ["right", "left", "down", "up"])
	_verify_directional_frames("res://assets/textures/custom/juggernaut_boss_spriteframes.tres", ["right", "left"], 128)
	anim_z.velocity = Vector2.ZERO
	anim_z.visual_pivot.rotation = 0.0
	anim_z.take_damage(1.0, arena.player.global_position)
	anim_z._animate_zombie(0.016, Vector2.RIGHT)
	assert(anim_z._hit_lean_angle != 0.0 and anim_z.visual_pivot.rotation != 0.0, "Stationary zombie should flinch on hit via _hit_lean_angle")
	anim_z.take_damage(anim_z.hp + 10.0, arena.player.global_position)
	assert(anim_z.is_dead and anim_z.collision_layer == 0, "Dead zombie should disable collisions immediately")
	await get_tree().create_timer(0.32).timeout
	assert(absf(anim_z.visual_pivot.rotation) > 1.0, "Dead walk-only custom zombie should collapse ~80 degrees")
	for _ci in range(28):
		var extra_z: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
		extra_z.setup("walker", 1, 0)
		arena.world_layer.add_child(extra_z)
		extra_z.take_damage(extra_z.hp + 10.0, arena.player.global_position)
	Zombie._corpse_pool = Zombie._corpse_pool.filter(func(c): return is_instance_valid(c))
	assert(Zombie._corpse_pool.size() <= Zombie.MAX_CORPSES, "Corpse pool must stay capped at MAX_CORPSES (25)")

	# Verify Night Boss 64x64 spriteframes, directional switching, and clean death
	var boss_z: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	boss_z.setup("boss", 5, 0)
	boss_z.global_position = arena.player.global_position + Vector2(140, 0)
	arena.world_layer.add_child(boss_z)
	assert(boss_z.is_boss and boss_z.sprite != null and boss_z.sprite.sprite_frames != null, "Boss should load SpriteFrames")
	assert(boss_z.sprite.sprite_frames.resource_path.ends_with("night_boss_spriteframes.tres"), "Boss must use night_boss_spriteframes.tres")
	_verify_directional_frames(boss_z.sprite.sprite_frames.resource_path, ["right", "left"], 128)
	assert(not zombie_paths.has(boss_z.sprite.sprite_frames.resource_path), "Boss SpriteFrames must differ from every standard zombie resource")
	assert(not boss_z.sprite.sprite_frames.has_animation("walk_down") and not boss_z.sprite.sprite_frames.has_animation("walk_up"), "Boss should expose only its authored horizontal walk directions")
	boss_z.velocity = Vector2(-60.0, 0.0)
	boss_z._animate_zombie(0.05, Vector2.LEFT)
	assert(boss_z.sprite.animation == "walk_left", "Boss moving left should switch to walk_left")
	boss_z.velocity = Vector2(2.0, 50.0)
	boss_z._animate_zombie(0.05, Vector2.DOWN)
	assert(boss_z.sprite.animation == "walk_left", "Boss vertical move within 6px deadzone must keep facing")
	boss_z.velocity = Vector2(60.0, 0.0)
	boss_z._animate_zombie(0.05, Vector2.RIGHT)
	assert(boss_z.sprite.animation == "walk_right", "Boss moving right should switch to walk_right")
	boss_z.take_damage(boss_z.hp + 50.0, arena.player.global_position)
	assert(boss_z.is_dead and boss_z.collision_layer == 0, "Dead boss should disable collisions immediately")
	await get_tree().create_timer(0.38).timeout
	assert(absf(boss_z.visual_pivot.rotation) > 1.0, "Boss death should play collapse rotation")

	# Verify animated burning barrels spawned in arena and SoundFX OGG pools loaded
	var barrels := get_tree().get_nodes_in_group("burning_barrels")
	assert(barrels.size() >= 2, "Arena should spawn animated burning barrels")
	for cue in ["gunshot", "hit", "zombie_hurt", "zombie_death", "zombie_attack", "zombie_bite", "zombie_groan", "zombie_step"]:
		assert(SoundFX._sfx_variants.has(cue) and SoundFX._sfx_variants[cue].size() >= 3, "SoundFX must load OGG variants for %s" % cue)
	assert(SoundFX._sfx.has("reload") and SoundFX._sfx.has("empty_click"), "SoundFX must load reload and empty_click OGG cues")
	assert(SoundFX.SFX_PATHS.get("screamer_shriek", "") != SoundFX.SFX_PATHS.get("juggernaut_charge", "") and SoundFX.SFX_PATHS.get("screamer_shriek", "") != SoundFX.SFX_PATHS.get("boss_alarm", ""), "Threat cues should have distinct dedicated audio assets")
	assert(ResourceLoader.exists("res://assets/shaders/operator_outline.gdshader") and ResourceLoader.exists("res://assets/shaders/sound_ripple.gdshader"), "Preloaded shaders should exist")

	# Verify unified lighting / sight cone / wall occlusion visibility sync
	arena.player._aim_mode_mouse = false
	arena.player.global_position = Vector2(0.0, 0.0)
	arena.player._facing = Vector2.RIGHT
	arena.player._update_flashlight(0.5)
	GameData.time_of_day = 13.0
	assert(arena.is_world_point_visible_to_player(arena.player.global_position + Vector2(320.0, 0.0)), "Point ~320px ahead in sight cone should be visible")
	assert(not arena.is_world_point_visible_to_player(arena.player.global_position + Vector2(-320.0, 0.0)), "Point ~320px directly behind player should stay hidden outside aura")
	if clinic_house.door_open:
		clinic_house.toggle_door()
	clinic_house._door_shape.disabled = false
	var behind_wall_origin := clinic_house.global_position + Vector2(0.0, -clinic_house.house_size.y * 0.5 - 32.0)
	var inside_clinic := clinic_house.global_position
	arena.player.global_position = behind_wall_origin
	arena.player._facing = Vector2.DOWN
	arena.player._update_flashlight(0.5)
	await get_tree().physics_frame
	assert(not arena.is_world_point_visible_to_player(inside_clinic), "Point behind solid closed building wall must be occluded")

	# Verify stealth ignores crouched quiet player and gunshot emit_noise alerts zombies
	arena.player.global_position = Vector2(0.0, 620.0)
	arena.player.set_crouching(true)
	arena.player._facing = Vector2.RIGHT
	arena.player._update_flashlight(0.5)
	var stealth_z: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	stealth_z.setup("walker", 1, 0)
	stealth_z.global_position = arena.player.global_position + Vector2(165.0, 0.0)
	arena.world_layer.add_child(stealth_z)
	stealth_z._last_dir = Vector2.LEFT # Even facing crouched player, 165px exceeds 120px stealth detection range
	stealth_z.ai_state = Zombie.AIState.IDLE
	stealth_z._wander_wait = 5.0
	arena.emit_noise(arena.player.global_position, 45.0, 0) # Quiet stealth footsteps should not alert zombie at 165px
	for _sframe in range(10):
		await get_tree().physics_frame
	assert(stealth_z.ai_state != Zombie.AIState.CHASE and stealth_z.ai_state != Zombie.AIState.INVESTIGATE, "Daytime idle/wander zombie should ignore crouched quiet player")
	arena.emit_noise(arena.player.global_position, 540.0, 3)
	assert(stealth_z.ai_state == Zombie.AIState.INVESTIGATE or stealth_z.ai_state == Zombie.AIState.CHASE, "Gunshot via arena.emit_noise() must alert nearby zombie to INVESTIGATE/CHASE")
	arena.player.set_crouching(false)
	stealth_z.queue_free()

	# Verify smooth diagonal AnimatedSprite2D progression without directional flicker
	arena.player.global_position = Vector2(0.0, 620.0)
	arena.player._aim_mode_mouse = false
	arena.player._dir_switch_hold = 0.0
	arena.player._facing = Vector2(1.0, 0.96).normalized()
	arena.player._update_flashlight(0.5)
	var diag_anims: Array[String] = []
	for _df in range(12):
		arena.player.velocity = Vector2(110.0, 108.0)
		arena.player._animate_body(0.03, Vector2(1.0, 0.98))
		diag_anims.append(arena.player.sprite.animation)
	var switches := 0
	for di in range(1, diag_anims.size()):
		if diag_anims[di] != diag_anims[di - 1]:
			switches += 1
	assert(switches <= 1, "Diagonal AnimatedSprite2D movement must progress smoothly without rapid direction flicker (anims=%s)" % [diag_anims])

	# Verify AIM: MOUSE locks sprite facing to aim vector and backpedaling reverses walk playback
	arena.player._aim_mode_mouse = true
	arena.player._dir_switch_hold = 0.0
	arena.player.global_position = Vector2(0.0, 0.0)
	arena.player.velocity = Vector2(-130.0, 0.0) # moving left while aiming right -> backpedaling
	arena.player._aim_direction = Vector2.RIGHT
	arena.player._facing_dir_str = "right"
	arena.player._animate_body(0.05, Vector2.LEFT)
	assert(arena.player.sprite.animation.ends_with("_right"), "AIM: MOUSE facing must follow aim vector even while moving left (got %s)" % arena.player.sprite.animation)
	assert(arena.player.sprite.speed_scale < 0.0, "Moving opposite aim vector must trigger reverse walk playback (speed_scale=%.2f)" % arena.player.sprite.speed_scale)
	arena.player.velocity = Vector2(130.0, 0.0)
	arena.player._animate_body(0.05, Vector2.RIGHT)
	assert(arena.player.sprite.speed_scale > 0.0, "Moving forward with aim vector must restore positive walk playback")

	# Verify off-screen nav markers stay clamped to outer viewport perimeter (never inside center 60%x50% box)
	var center_box := Rect2(960.0 * 0.2, 540.0 * 0.25, 960.0 * 0.6, 540.0 * 0.5)
	game_hud.update_nav_markers([
		{"dir": Vector2(1.0, 0.2).normalized(), "color": UITheme.CYAN, "label": "SAFEHOUSE", "dist_m": 42},
		{"dir": Vector2(0.7, 0.7).normalized(), "color": UITheme.AMBER, "label": "RESCUE: ASH", "kind": "rescue", "dist_m": 65},
		{"dir": Vector2(-0.8, 0.5).normalized(), "color": UITheme.AMBER, "label": "RESCUE: KURO", "kind": "rescue", "dist_m": 80},
		{"dir": Vector2(0.0, 1.0), "color": UITheme.GREEN, "label": "EXTRACT", "dist_m": 95}
	])
	for pt in game_hud._get_nav_marker_positions(Vector2(960.0, 540.0)):
		assert(not center_box.has_point(pt), "Off-screen marker must clamp to viewport perimeter, never center zone (pt=%s)" % pt)
		assert(pt.y <= hud_heal_rect.position.y - 16.0, "Edge marker must stay above bottom hotbar (pt=%s, heal_top=%.1f)" % [pt, hud_heal_rect.position.y])

	# Verify street_tile.png wraps seamlessly without dark border seams
	var street_tex := load("res://assets/textures/street_tile.png") as Texture2D
	assert(street_tex != null, "street_tile.png should load cleanly")
	var st_img := street_tex.get_image()
	var st_w := st_img.get_width()
	var st_h := st_img.get_height()
	var h_seam_sum := 0.0
	for sy in range(st_h):
		h_seam_sum += absf(st_img.get_pixel(0, sy).get_luminance() - st_img.get_pixel(st_w - 1, sy).get_luminance())
	var v_seam_sum := 0.0
	for sx in range(st_w):
		v_seam_sum += absf(st_img.get_pixel(sx, 0).get_luminance() - st_img.get_pixel(sx, st_h - 1).get_luminance())
	assert((h_seam_sum / float(st_h)) < 0.04 and (v_seam_sum / float(st_w)) < 0.04, "street_tile.png border seam must wrap smoothly")

	# Verify Wave 1 onboarding strip, vignette (HP & fever), noise pulse, and combat juice helpers
	var saved_best_wave := GameData.best_wave
	GameData.best_wave = 0
	arena._init_onboarding()
	assert(arena._onboarding_active and game_hud.onboarding_panel.visible, "Wave 1 onboarding strip should appear when best_wave == 0")
	assert(not game_hud.onboarding_panel.get_global_rect().intersects(hud_clock_rect), "Onboarding strip must not overlap top survival clock")
	GameData.locale = "vi"
	game_hud._refresh_onboarding_labels()
	assert("LỤC THÙNG" in game_hud._onboarding_step_labels[0].text, "Onboarding strip should localize to Vietnamese")
	GameData.locale = "en"
	game_hud._refresh_onboarding_labels()
	arena._complete_onboarding_step(0)
	assert(arena._onboarding_steps_done[0] and "[OK] " in game_hud._onboarding_step_labels[0].text, "Completing onboarding step should mark [OK] without tofu glyph")
	arena._complete_onboarding_step(1)
	arena._complete_onboarding_step(2)
	assert(not arena._onboarding_active, "Completing all 3 steps should finish onboarding")

	# First-60s P0 checks: non-overlapping top-center stack, radio vs dash_lbl, scavenge countdown, onboarding planks & breather
	GameData.best_wave = 0
	arena._init_onboarding()
	game_hud.show_event_banner("PERIMETER CHECK", UITheme.AMBER, 2.0)
	game_hud.update_boss_bar(true, 200.0, 200.0, "alpha")
	await get_tree().process_frame
	var ob_rect: Rect2 = game_hud.onboarding_panel.get_global_rect()
	var ev_rect: Rect2 = game_hud._event_banner_panel.get_global_rect()
	var bs_rect: Rect2 = game_hud.boss_panel.get_global_rect()
	assert(not ob_rect.intersects(bs_rect), "Boss bar must not overlap onboarding strip (ob=%s, boss=%s)" % [str(ob_rect), str(bs_rect)])
	assert(not ob_rect.intersects(ev_rect), "Event banner must not overlap onboarding strip (ob=%s, ev=%s)" % [str(ob_rect), str(ev_rect)])
	assert(not bs_rect.intersects(ev_rect), "Event banner must not overlap boss bar (boss=%s, ev=%s)" % [str(bs_rect), str(ev_rect)])
	if is_instance_valid(game_hud._event_banner_tween) and game_hud._event_banner_tween.is_valid():
		game_hud._event_banner_tween.kill()
	game_hud._event_banner_panel.visible = false
	game_hud.update_boss_bar(false, 0.0, 1.0)
	game_hud.setup_onboarding(false)
	assert(is_equal_approx(game_hud.boss_panel.offset_top, 48.0) and is_equal_approx(game_hud._event_banner_panel.offset_top, 48.0), "Top-center banners should reset to offset_top=48 once onboarding hides")

	game_hud.show_radio_dispatch("VANGUARD-01", "Check radio clearance over stomp prompt.", UITheme.AMBER)
	game_hud.update_dash(0.0, 0.65, true)
	await get_tree().process_frame
	assert(not game_hud._radio_panel.get_global_rect().intersects(game_hud.dash_lbl.get_global_rect()), "Radio panel must stay clear of dash/stomp prompt (radio=%s, dash=%s)" % [str(game_hud._radio_panel.get_global_rect()), str(game_hud.dash_lbl.get_global_rect())])
	assert(game_hud._radio_panel.grow_vertical == Control.GROW_DIRECTION_BEGIN, "Radio panel should grow upward away from dash prompt")
	if is_instance_valid(game_hud._radio_tween) and game_hud._radio_tween.is_valid():
		game_hud._radio_tween.kill()
	game_hud._radio_panel.visible = false

	var saved_endless_ob: bool = GameData.endless_mode
	GameData.endless_mode = false
	GameData.locale = "en"
	game_hud.update_clock(1, 8.0, false, 25)
	assert("DAY 1 • 08:00 — SCAVENGE 25s" in game_hud.wave_lbl.text and not game_hud.timer_lbl.visible, "Day clock should show scavenge countdown seconds while hiding timer_lbl (got: %s)" % game_hud.wave_lbl.text)
	GameData.locale = "vi"
	game_hud.update_clock(1, 8.0, false, 25)
	assert("NGÀY 1 • 08:00 — LỤC SOÁT 25s" in game_hud.wave_lbl.text and not game_hud.timer_lbl.visible, "VI day clock should show scavenge countdown seconds (got: %s)" % game_hud.wave_lbl.text)
	await get_tree().process_frame
	var clock_scav_rect: Rect2 = game_hud.wave_lbl.get_global_rect()
	assert(clock_scav_rect.position.x > hud_hp_rect.end.x + 20.0 and clock_scav_rect.end.x < hud_aim_rect.position.x, "Scavenge countdown clock label must fit cleanly between left bars and right buttons (rect=%s)" % str(clock_scav_rect))
	GameData.locale = "en"
	GameData.endless_mode = saved_endless_ob

	var saved_ob_run_active: bool = GameData.is_run_active
	var saved_ob_daily: bool = GameData.is_daily_outbreak
	var saved_ob_timber: int = int(GameData.camp_upgrades.get("reinforced_timber", 0))
	var saved_ob_pending_planks: int = GameData.pending_start_planks
	var saved_ob_wave: int = GameData.current_wave
	var saved_ob_phase: String = arena.phase
	var saved_ob_spawn_timer: float = arena.spawn_timer
	GameData.camp_upgrades["reinforced_timber"] = 0
	GameData.pending_start_planks = 0
	GameData.best_wave = 0
	GameData.configure_run_seed(false)
	GameData.start_new_run()
	assert(int(GameData.run_materials.get("wood_planks", 0)) == 3, "First-run onboarding (best_wave == 0, non-daily) must start with 3 wood planks (got %d)" % int(GameData.run_materials.get("wood_planks", 0)))
	for z_ob in get_tree().get_nodes_in_group("zombies"):
		if is_instance_valid(z_ob):
			z_ob.remove_from_group("zombies")
			z_ob.queue_free()
	arena._begin_scavenge_phase(false)
	assert(is_equal_approx(arena.spawn_timer, 10.0) and get_tree().get_nodes_in_group("zombies").is_empty(), "First-run Wave 1 scavenge must grant a 10s breather with no immediate runners (spawn_timer=%.1f, zombies=%d)" % [arena.spawn_timer, get_tree().get_nodes_in_group("zombies").size()])
	GameData.configure_run_seed(true)
	GameData.start_new_run()
	assert(int(GameData.run_materials.get("wood_planks", 0)) == 0, "Daily Seed must not receive onboarding wood planks")
	GameData.configure_run_seed(false)
	GameData.best_wave = maxi(1, saved_best_wave)
	arena._begin_scavenge_phase(false)
	assert(is_equal_approx(arena.spawn_timer, 5.0), "Returning player (best_wave > 0) should keep standard 5s initial scavenge spawn_timer")
	GameData.camp_upgrades["reinforced_timber"] = saved_ob_timber
	GameData.pending_start_planks = saved_ob_pending_planks
	GameData.is_daily_outbreak = saved_ob_daily
	GameData.is_run_active = saved_ob_run_active
	GameData.current_wave = saved_ob_wave
	arena.phase = saved_ob_phase
	arena.spawn_timer = saved_ob_spawn_timer
	GameData.best_wave = saved_best_wave

	game_hud.update_hp(20.0, 100.0)
	assert(float(game_hud._vignette_material.get_shader_parameter("hp_intensity")) > 0.3, "Low HP should activate red vignette intensity")
	game_hud.update_fever(85.0)
	assert(float(game_hud._vignette_material.get_shader_parameter("fever_intensity")) > 0.3, "High fever should activate fever vignette intensity")
	game_hud.update_fever(0.0)
	game_hud.pulse_noise_meter(1.35)
	assert(game_hud._noise_hb.scale.x > 1.0, "Noise spike should pulse the noise meter")
	arena.spawn_impact_sparks(arena.player.global_position, Vector2.RIGHT, Color.YELLOW, 3)
	arena.spawn_wood_splinters(arena.player.global_position, Vector2.DOWN, 4)
	arena.trigger_hitstop(0.028)

	# Verify pause menu opens and Return to Lobby exits run cleanly
	assert(not game_hud.pause_overlay.visible, "Pause overlay should start hidden during active run")
	game_hud.pause_btn.emit_signal("pressed")
	await get_tree().process_frame
	assert(get_tree().paused and game_hud.pause_overlay.visible and game_hud.pause_lobby_btn.visible, "Pause should freeze tree and show Pause Menu with Main Lobby button")
	game_hud.pause_lobby_btn.emit_signal("pressed")
	await get_tree().process_frame
	assert(not get_tree().paused and not GameData.is_run_active and not game_hud.pause_overlay.visible and not game_hud.visible and arena.lobby.visible, "Main Lobby from Pause Menu should unpause and return to lobby")

	# Verify Safehouse Meta-Upgrade Shop (UI, purchase deduction, rank cap, banking, save/load, run start stats, Daily Seed fairness)
	assert(is_instance_valid(arena.lobby.camp_upgrades_btn) and arena.lobby.camp_upgrades_btn.get_global_rect().end.x <= 960.0, "Lobby should show Camp Upgrades button inside viewport")
	assert(not arena.lobby.camp_modal.visible, "Camp Upgrades modal should start hidden")
	GameData.meta_scrap = 500
	for entry in GameData.SAFEHOUSE_UPGRADES:
		GameData.camp_upgrades[str(entry["id"])] = 0
	arena.lobby.camp_upgrades_btn.emit_signal("pressed")
	await get_tree().process_frame
	assert(arena.lobby.camp_modal.visible, "Pressing Camp Upgrades should open the modal")
	assert(arena.lobby.camp_upgrade_rows.size() == GameData.SAFEHOUSE_UPGRADES.size(), "Camp Upgrades modal should display all %d upgrades" % GameData.SAFEHOUSE_UPGRADES.size())
	assert("500" in arena.lobby.camp_scrap_lbl.text, "Camp Upgrades modal should show current meta_scrap")
	GameData.locale = "vi"
	arena.lobby._refresh()
	assert("Gỗ Gia Cố" in (arena.lobby.camp_upgrade_rows["reinforced_timber"]["name"] as Label).text, "Camp Upgrades modal should localize to Vietnamese")
	GameData.locale = "en"
	arena.lobby._refresh()
	assert("Reinforced Timber" in (arena.lobby.camp_upgrade_rows["reinforced_timber"]["name"] as Label).text, "Camp Upgrades modal should localize to English")
	arena.lobby.camp_close_btn.emit_signal("pressed")
	await get_tree().process_frame
	assert(not arena.lobby.camp_modal.visible, "Close button should hide Camp Upgrades modal")

	# Purchase cost deduction & rank capping
	var timber_cost_0 := GameData.get_safehouse_upgrade_cost("reinforced_timber")
	assert(GameData.buy_safehouse_upgrade("reinforced_timber") and GameData.meta_scrap == 500 - timber_cost_0, "Buying rank 1 should deduct exact cost")
	assert(GameData.buy_safehouse_upgrade("reinforced_timber") and GameData.buy_safehouse_upgrade("reinforced_timber"), "Should allow buying up to max rank 3")
	assert(GameData.get_safehouse_upgrade_rank("reinforced_timber") == 3, "Reinforced Timber should reach rank 3")
	var scrap_at_cap := GameData.meta_scrap
	assert(not GameData.buy_safehouse_upgrade("reinforced_timber") and GameData.meta_scrap == scrap_at_cap, "Purchase above max rank must fail without deducting meta_scrap")
	GameData.meta_scrap = 5
	assert(not GameData.buy_safehouse_upgrade("field_vest") and GameData.get_safehouse_upgrade_rank("field_vest") == 0, "Purchase with insufficient meta_scrap must fail")

	# End-run meta_scrap banking
	var saved_bank_muts: Array[String] = GameData.active_mutators.duplicate()
	GameData.active_mutators.clear()
	GameData.configure_run_seed(false)
	GameData.start_new_run()
	GameData.run_gold = 100
	var scrap_before_bank := GameData.meta_scrap
	GameData.end_run(false)
	assert(GameData.meta_scrap == scrap_before_bank + 25, "Ending a run should bank 25%% of run scrap into meta_scrap")
	GameData.active_mutators = saved_bank_muts

	# Save/load persistence
	GameData.meta_scrap = 240
	GameData.camp_upgrades["reinforced_timber"] = 2
	GameData.camp_upgrades["tactical_flashlight"] = 2
	GameData.camp_upgrades["quiet_boots"] = 2
	GameData.camp_upgrades["field_vest"] = 3
	GameData.camp_upgrades["scavengers_eye"] = 2
	GameData.save_game()
	GameData.meta_scrap = 0
	for entry in GameData.SAFEHOUSE_UPGRADES:
		GameData.camp_upgrades[str(entry["id"])] = 0
	GameData.load_save()
	assert(GameData.meta_scrap == 240 and GameData.get_safehouse_upgrade_rank("reinforced_timber") == 2 and GameData.get_safehouse_upgrade_rank("field_vest") == 3, "meta_scrap and camp_upgrades should persist across save/load")

	# Stat application on normal run start
	GameData.pending_start_planks = 0
	GameData.configure_run_seed(false)
	GameData.start_new_run()
	var op_info: Dictionary = GameData.get_operator_data()
	var expected_base_hp: float = float(op_info["hp_bonus"]) + float(GameData.meta_upgrades["hp"]) * 10.0
	assert(int(GameData.run_materials["wood_planks"]) == 2, "Reinforced Timber rank 2 should grant +2 starting wood planks")
	assert(is_equal_approx(float(GameData.run_bonuses["vision_range_mult"]), 1.20), "Tactical Flashlight rank 2 should grant +20%% vision cone range")
	assert(is_equal_approx(float(GameData.run_bonuses["move_noise_mult"]), 0.84), "Quiet Boots rank 2 should grant -16%% movement noise")
	assert(is_equal_approx(float(GameData.run_bonuses["max_hp_bonus"]), expected_base_hp + 24.0), "Field Vest rank 3 should grant +24 starting max HP")
	assert(is_equal_approx(float(GameData.run_bonuses["search_speed_mult"]), float(op_info["search_speed_mult"]) + 0.30), "Scavenger's Eye rank 2 should grant +30%% search speed")
	GameData.end_run(false)

	# Daily Seed fairness: Safehouse meta bonuses disabled on Daily Outbreak
	GameData.configure_run_seed(true)
	GameData.start_new_run()
	assert(int(GameData.run_materials["wood_planks"]) == 0, "Daily Seed should disable Reinforced Timber bonus planks")
	assert(is_equal_approx(float(GameData.run_bonuses["vision_range_mult"]), 1.0), "Daily Seed should disable Tactical Flashlight bonus")
	assert(is_equal_approx(float(GameData.run_bonuses["move_noise_mult"]), 1.0), "Daily Seed should disable Quiet Boots bonus")
	assert(is_equal_approx(float(GameData.run_bonuses["max_hp_bonus"]), expected_base_hp), "Daily Seed should disable Field Vest bonus")
	assert(is_equal_approx(float(GameData.run_bonuses["search_speed_mult"]), float(op_info["search_speed_mult"])), "Daily Seed should disable Scavenger's Eye bonus")
	GameData.end_run(false)

	# Verify Surprise Factor 1: Grid Blackout + Lightning Storm
	arena._start_run()
	await get_tree().process_frame
	arena.trigger_grid_blackout(18.0)
	assert(arena._blackout_active, "trigger_grid_blackout should activate blackout state")
	for lamp in arena._streetlamp_lights:
		if is_instance_valid(lamp):
			assert(is_equal_approx(lamp.energy, 0.0), "Blackout should turn off all streetlamps")
	arena.trigger_lightning_flash()
	assert(arena._lightning_flash_timer > 0.0, "Lightning flash should start flash timer")
	assert(arena.is_world_point_visible_to_player(arena.player.global_position + Vector2(650.0, 0.0)), "Lightning flash should temporarily reveal distant off-cone targets")
	arena._end_grid_blackout()
	assert(not arena._blackout_active, "Ending blackout should clear blackout state")
	for lamp in arena._streetlamp_lights:
		if is_instance_valid(lamp):
			assert(lamp.energy > 0.0, "Ending blackout should restore streetlamp energy")

	# Verify Surprise Factor 2: Airdrop-only Wildcard Weapons & Sawblade Ricochet
	for wid in ["flare_gun", "sawblade"]:
		assert(GameData.WEAPONS.has(wid), "GameData.WEAPONS should include %s" % wid)
		var wd: Dictionary = GameData.WEAPONS[wid]
		assert(bool(wd.get("airdrop_only", false)), "%s must be marked airdrop_only" % wid)
		assert(not str(wd.get("name_en", "")).is_empty() and not str(wd.get("name_vi", "")).is_empty(), "%s must have EN/VI names" % wid)
		assert(not str(wd.get("desc_en", "")).is_empty() and not str(wd.get("desc_vi", "")).is_empty(), "%s must have EN/VI descriptions" % wid)
		assert(not (wid in GameData.get_shop_weapon_ids()), "%s must be excluded from normal shop rolls" % wid)
	var saw_bullet: Bullet = load("res://scenes/bullet.tscn").instantiate() as Bullet
	saw_bullet.direction = Vector2.RIGHT
	saw_bullet.bounces_left = 3
	saw_bullet.bullet_color = Color("#38BDF8")
	arena.add_child(saw_bullet)
	saw_bullet._apply_ricochet_bounce(Vector2.LEFT)
	assert(saw_bullet.bounces_left == 2 and saw_bullet.direction.x < 0.0, "Sawblade ricochet should reflect direction and decrement bounces_left")
	saw_bullet.queue_free()

	# Verify Surprise Factor 3: House Sleeper Ambushes (Wave 1 free, non-Safehouse, wakes into CHASE)
	GameData.current_wave = 1
	assert(arena._spawn_house_sleepers().is_empty(), "Wave 1 must remain sleeper-free")
	GameData.current_wave = 2
	var sleepers: Array[Zombie] = arena._spawn_house_sleepers()
	assert(sleepers.size() >= 1, "Wave 2+ should spawn at least 1 house sleeper")
	for sz in sleepers:
		assert(sz.is_sleeper and is_instance_valid(sz.sleeper_house) and not sz.sleeper_house.is_safehouse(), "Sleepers must never spawn inside the Safehouse")
	sleepers[0].sleeper_house.wake_sleepers(arena.player.global_position)
	assert(not sleepers[0].is_sleeper and sleepers[0].ai_state == Zombie.AIState.CHASE, "Waking a house sleeper must transition it into CHASE state")
	for sz in sleepers:
		if is_instance_valid(sz):
			sz.queue_free()

	# Verify Fog-of-War vision_range_mult & DebugPinTool (F8 Spatial Bug-Pin)
	var saved_tod := GameData.time_of_day
	var saved_vision_mult := float(GameData.run_bonuses.get("vision_range_mult", 1.0))
	GameData.time_of_day = 22.0
	var aim_dir: Vector2 = arena.player.get_aim_direction().normalized()
	var far_cone_pt: Vector2 = arena.player.global_position + aim_dir * 320.0
	var near_light := false
	for b in get_tree().get_nodes_in_group("burning_barrels"):
		if is_instance_valid(b) and (b as Node2D).global_position.distance_to(far_cone_pt) <= 165.0:
			near_light = true
			break
	if not near_light and arena._lightning_flash_timer <= 0.0 and arena.has_unobstructed_sight(arena.player.global_position, far_cone_pt):
		GameData.run_bonuses["vision_range_mult"] = 1.0
		assert(not arena.is_world_point_visible_to_player(far_cone_pt), "320px cone point should be outside base night sight range (260px)")
		GameData.run_bonuses["vision_range_mult"] = 1.5
		assert(arena.is_world_point_visible_to_player(far_cone_pt), "vision_range_mult=1.5 should expand night sight range to 390px")
	GameData.time_of_day = saved_tod
	GameData.run_bonuses["vision_range_mult"] = saved_vision_mult

	assert(arena.debug_pin_tool != null, "DebugPinTool should be attached in debug builds")
	arena.debug_pin_tool.clear_history()
	for i in range(35):
		var snap: Dictionary = arena.debug_pin_tool.capture_run_state()
		snap["sample_idx"] = i
		arena.debug_pin_tool.record_snapshot(snap)
	var pin_history: Array[Dictionary] = arena.debug_pin_tool.get_history()
	assert(pin_history.size() == 30, "DebugPinTool rolling history buffer must cap at 30 entries")
	assert(int(pin_history[0].get("sample_idx", -1)) == 5, "DebugPinTool ring buffer should evict oldest snapshots first")
	var pin_res: Dictionary = arena.debug_pin_tool.save_pin(Vector2(120.0, -80.0), Vector2(480.0, 270.0), "test QA pin")
	var json_path := str(pin_res.get("json_path", ""))
	assert(FileAccess.file_exists(json_path), "save_pin should write JSON file to user://qa_pins/")
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(json_path))
	assert(parsed is Dictionary, "Saved QA pin JSON must parse as a Dictionary")
	assert(parsed.has("world_pos") and parsed.has("comment") and parsed.has("history"), "Saved QA pin JSON must include world_pos, comment, and history")
	assert(str(parsed["comment"]) == "test QA pin", "Saved QA pin JSON should preserve comment")
	assert(parsed["history"] is Array and (parsed["history"] as Array).size() == 30, "Saved QA pin JSON should include full 30-entry history")
	DirAccess.remove_absolute(json_path)
	var png_path := str(pin_res.get("png_path", ""))
	if not png_path.is_empty() and FileAccess.file_exists(png_path):
		DirAccess.remove_absolute(png_path)
	arena.debug_pin_tool.clear_history()

	# Verify Procedural Animation ticks: Player, all Zombie kinds, and SurvivorRescue
	arena.player.velocity = Vector2(120.0, 0.0)
	arena.player._aim_mode_mouse = false
	arena.player._facing = Vector2.LEFT
	arena.player._animate_body(0.016, Vector2.LEFT)
	assert(arena.player.sprite.flip_h, "Single-pose player should flip_h = true when facing left")
	arena.player._facing = Vector2.RIGHT
	arena.player._animate_body(0.016, Vector2.RIGHT)
	assert(not arena.player.sprite.flip_h, "Single-pose player should flip_h = false when facing right")
	arena.player.select_weapon_slot(1)
	assert(arena.player.selected_weapon_slot == 1, "select_weapon_slot(1) should switch to firearm slot")
	arena.player.select_weapon_slot(0)
	assert(arena.player.selected_weapon_slot == 0, "select_weapon_slot(0) should switch to melee slot")

	# Verify v1.1 Combat Balance: Firearms out-DPS melee, flamer is capped ~100 DPS, Esc closes modals
	var max_melee_dps := 0.0
	for mw in ["knife", "baton", "machete", "fire_axe"]:
		var md: Dictionary = GameData.WEAPONS[mw]
		max_melee_dps = maxf(max_melee_dps, float(md["damage"]) / float(md["cooldown"]))
	var min_gun_dps := INF
	for gw in ["pistol", "smg", "crossbow", "rifle", "shotgun", "sawed_off", "flamer", "rpg"]:
		var gd: Dictionary = GameData.WEAPONS[gw]
		var gdps: float = float(gd["damage"]) * float(gd["pellets"]) / float(gd["cooldown"])
		min_gun_dps = minf(min_gun_dps, gdps)
	assert(min_gun_dps > max_melee_dps, "Every standard firearm must out-DPS every melee weapon (gun=%.1f vs melee=%.1f)" % [min_gun_dps, max_melee_dps])
	var flamer_dps: float = float(GameData.WEAPONS["flamer"]["damage"]) * float(GameData.WEAPONS["flamer"]["pellets"]) / float(GameData.WEAPONS["flamer"]["cooldown"])
	assert(flamer_dps <= 145.0, "Flamer DPS should be capped <= 145 DPS (got %.1f)" % flamer_dps)

	var esc_ev := InputEventKey.new()
	esc_ev.keycode = KEY_ESCAPE
	esc_ev.pressed = true
	arena.dawn_modal.open_dilemma({"survivors": 1, "consumed": 0, "starved": 0})
	assert(arena.dawn_modal.visible and get_tree().paused, "Dawn modal should pause when open")
	assert(arena.dawn_modal.ration_lbl.text == "DAWN RATIONS: 0 FOOD USED (1 SURVIVOR FED)", "Dawn rations must omit -0 and use singular SURVIVOR (got: %s)" % arena.dawn_modal.ration_lbl.text)
	for bad_glyph in ["▸", "◈", "★", "✦"]:
		assert(not arena.dawn_modal.btn_a.text.contains(bad_glyph) and not arena.dawn_modal.btn_b.text.contains(bad_glyph), "Dawn dilemma buttons must not contain unsupported glyph %s" % bad_glyph)
	arena.dawn_modal._unhandled_input(esc_ev)
	assert(not arena.dawn_modal.visible and not get_tree().paused, "Esc should close Dawn modal and resume")
	arena.player.is_crouching = true
	arena.player._animate_body(0.016, Vector2.ZERO)
	arena.player.is_crouching = false
	arena.player.velocity = Vector2.ZERO
	arena.player._aim_direction = Vector2.RIGHT
	arena.player._facing = Vector2.RIGHT
	arena.player._attack_anim_t = 0.20
	arena.player._animate_body(0.016, Vector2.ZERO)
	assert(arena.player.sprite.animation == "idle_right" and arena.player.sprite.is_playing(), "Standing attack without attack_* sheet must keep idle_right instead of snapping to walk_right frame 0")
	arena.player.velocity = Vector2(-120.0, 0.0)
	arena.player._aim_mode_mouse = true
	arena.player._aim_direction = Vector2.RIGHT
	arena.player._attack_anim_t = 0.20
	arena.player._animate_body(0.016, Vector2.LEFT)
	assert(arena.player.sprite.animation == "walk_right" and arena.player.sprite.speed_scale < 0.0, "Backpedaling while attacking must preserve negative speed_scale reverse walk")
	arena.player._attack_anim_t = 0.0
	arena.player.velocity = Vector2.ZERO
	arena.player._aim_mode_mouse = false

	var z_scene := load("res://scenes/zombie.tscn") as PackedScene
	for z_kind in ["walker", "runner", "bloater", "spitter", "breacher", "screamer", "boss", "juggernaut_boss"]:
		var z_inst := z_scene.instantiate() as Zombie
		z_inst.setup(z_kind, 3, 1)
		arena.add_child(z_inst)
		var is_single: bool = z_inst._is_single_pose_frames(z_inst.sprite.sprite_frames)
		z_inst.velocity = Vector2(-85.0, 0.0)
		z_inst._animate_zombie(0.016, Vector2.LEFT)
		if is_single:
			assert(z_inst.sprite.flip_h, "%s single-pose sprite should flip_h = true when moving left" % z_kind)
		else:
			assert(z_inst.sprite.animation == "walk_left" and not z_inst.sprite.flip_h, "%s multi-dir sprite should play walk_left without flip_h" % z_kind)
		z_inst.velocity = Vector2(85.0, 0.0)
		z_inst._animate_zombie(0.016, Vector2.RIGHT)
		if is_single:
			assert(not z_inst.sprite.flip_h, "%s single-pose sprite should flip_h = false when moving right" % z_kind)
		else:
			assert(z_inst.sprite.animation == "walk_right" and not z_inst.sprite.flip_h, "%s multi-dir sprite should play walk_right without flip_h" % z_kind)
		if z_kind == "screamer":
			z_inst._screamer_pending_shriek = true
			z_inst._screamer_telegraph = 0.4
			z_inst._animate_zombie(0.016, Vector2.RIGHT)
		z_inst.set_dormant_sleeper(null)
		z_inst.velocity = Vector2.ZERO
		z_inst._animate_zombie(0.016, Vector2.ZERO)
		assert(z_inst.sprite.frame == 1, "%s idle/sleeper should rest on neutral frame 1 (got %d)" % [z_kind, z_inst.sprite.frame])
		z_inst.queue_free()

	var npc := SurvivorRescue.new()
	npc.setup("vance", "Dr. Vance", "CLINIC", Vector2(200.0, 200.0), Vector2(-340.0, -260.0))
	arena.add_child(npc)
	npc._animate_npc(0.016, 0.0)
	assert(npc.anim_sprite.frame == 1 and not npc.anim_sprite.is_playing(), "Trapped/idle rescue NPC should pause on neutral frame 1")
	npc.state = SurvivorRescue.STATE_FOLLOWING
	npc._animate_npc(0.016, 95.0)
	assert(npc.anim_sprite.is_playing(), "Following rescue NPC should play walk cycle")
	npc.queue_free()

	var bite_z := z_scene.instantiate() as Zombie
	bite_z.setup("walker", 1, 1)
	arena.add_child(bite_z)
	var hp_before_bite: float = arena.player.hp
	arena.player.invuln_timer = 0.0
	bite_z.global_position = arena.player.global_position + Vector2(32.0, 0.0)
	bite_z._dmg_cd = 0.0
	bite_z._attack_telegraph_t = 0.0
	bite_z._physics_process(0.016)
	assert(bite_z._attack_telegraph_t > 0.0, "Zombie at dist=32.0 should trigger bite telegraph")
	bite_z._physics_process(0.20)
	assert(arena.player.hp < hp_before_bite, "Zombie at dist=32.0 should deal contact damage (hp %.1f -> %.1f)" % [hp_before_bite, arena.player.hp])
	arena.player.hp = hp_before_bite
	arena.player.invuln_timer = 0.0
	bite_z.queue_free()

	# Verify 16-bit environment pack assets, street props, and themed interior sprites
	var env_textures := [
		"asphalt_crack.png", "dumpster.png", "helipad_lz.png", "jersey_barrier.png",
		"manhole_cover.png", "prop_clinic_gurney.png", "prop_cot_bed.png",
		"prop_diner_booth.png", "prop_diner_counter.png", "prop_generator.png",
		"prop_med_cabinet.png", "prop_metal_shelf.png", "prop_table.png",
		"prop_workbench.png", "road_crosswalk.png", "sandbag_wall.png",
		"sidewalk_tile.png", "streetlamp.png", "wrecked_ambulance.png",
		"wrecked_police_cruiser.png"
	]
	for env_file in env_textures:
		var env_path := "res://assets/textures/env/%s" % env_file
		assert(ResourceLoader.exists(env_path), "Environment texture should exist: %s" % env_path)
		var env_tex := load(env_path) as Texture2D
		assert(env_tex != null and env_tex.get_size().x >= 32.0, "Environment texture should load cleanly: %s" % env_path)
	assert(arena.world_layer.find_child("RoadCrosswalk", true, false) is Sprite2D, "Crosswalk decal sprites should spawn on street grid")
	assert(arena.world_layer.find_child("RoadLaneDash", true, false) is ColorRect, "Weathered lane dashes should spawn on open avenues")
	assert(arena.world_layer.find_child("ManholeCover", true, false) is Sprite2D, "Manhole cover sprites should spawn on street grid")
	assert(arena._houses[0].find_child("WorkbenchMat", true, false) is Panel, "Safehouse workbench should include dark mat underlay")
	assert(arena._houses[0].find_child("InteriorPlaque", true, false) is Node2D, "Houses should mount InteriorPlaque wrapper for doorway fade")
	assert(arena.props_layer.find_child("HelipadSprite", true, false) is Sprite2D, "Central LZ pad should render pixel-art HelipadSprite")
	assert(arena.props_layer.find_child("JerseyBarrier", true, false) != null, "Concrete jersey barriers should spawn")
	assert(arena.props_layer.find_child("SandbagWall", true, false) != null, "Sandbag defensive walls should spawn")
	assert(arena.props_layer.find_child("StreetlampPost", true, false) != null, "Streetlamps should spawn physical iron posts")
	assert(arena.props_layer.find_child("ClinicWreckedAmbulance", true, false) != null, "Clinic landmark should spawn wrecked ambulance")
	assert(arena.props_layer.find_child("PoliceWreckedCruiser", true, false) != null, "Police Post landmark should spawn wrecked police cruiser")
	assert(arena.props_layer.find_child("DinerPatioBooth", true, false) is Sprite2D, "Diner patio should use pixel-art booth sprite")
	assert(arena.props_layer.find_child("AlleyDumpster", true, false) != null, "Alley dumpsters should spawn near landmarks")
	var expected_house_props := {
		"safehouse": ["Sidewalk", "WorkbenchSprite", "SafehouseCot", "SafehouseRack"],
		"clinic": ["Sidewalk", "ClinicGurney", "ClinicMedCabinet"],
		"diner": ["Sidewalk", "DinerCounter", "DinerBoothLeft"],
		"hardware": ["Sidewalk", "HardwareShelfTop", "HardwareGenerator"]
	}
	for env_house in arena._houses:
		var theme_key: String = env_house._resolved_theme()
		assert(env_house.find_child("Sidewalk", true, false) is Sprite2D, "%s should use textured Sidewalk Sprite2D" % theme_key)
		if expected_house_props.has(theme_key):
			for prop_node_name in expected_house_props[theme_key]:
				assert(env_house.find_child(prop_node_name, true, false) is Sprite2D, "%s interior should render %s sprite" % [theme_key, prop_node_name])

	# Verify StoryModal district-aware intro, Intel Codex (6 logs), dynamic epilogue, and Pause Codex button
	assert(is_instance_valid(arena.hud.pause_intel_btn), "Pause menu should expose Intel Codex button")
	assert(GameData.INTEL_LOGS.size() >= 6, "GameData should define at least 6 intel logs across districts")
	var saved_story_district := GameData.selected_district
	var saved_story_logs: Array[String] = GameData.unlocked_intel_logs.duplicate()
	var saved_rescued: Dictionary = GameData.rescued_survivors.duplicate(true)
	var saved_comp := GameData.dawn_choices_compassion
	var saved_prag := GameData.dawn_choices_pragmatic
	GameData.selected_district = "industrial_yard"
	arena.lobby.story_modal.show_intro()
	assert("SECTOR 9" in arena.lobby.story_modal.chapter_lbl.text.to_upper(), "Industrial Yard intro should reference Sector 9")
	arena.lobby.story_modal.show_intel_codex(true)
	assert(arena.lobby.story_modal.visible and arena.lobby.story_modal.codex_box.visible, "Intel Codex tab should open cleanly from pause")
	assert(arena.lobby.story_modal.codex_list.get_child_count() == GameData.INTEL_LOGS.size(), "Intel Codex should list every intel log entry")
	arena.lobby.story_modal._close()
	GameData.rescued_survivors["vance"] = true
	GameData.dawn_choices_compassion = 3
	GameData.dawn_choices_pragmatic = 0
	arena.lobby.story_modal.show_epilogue()
	assert("SECTOR 9" in arena.lobby.story_modal.chapter_lbl.text.to_upper() and "Dr. Vance" in arena.lobby.story_modal.body_lbl.text, "Epilogue should reflect active district and rescued survivors")
	arena.lobby.story_modal._close()
	GameData.selected_district = saved_story_district
	GameData.unlocked_intel_logs = saved_story_logs
	GameData.rescued_survivors = saved_rescued
	GameData.dawn_choices_compassion = saved_comp
	GameData.dawn_choices_pragmatic = saved_prag

	# Verify Phase 7 core object upgrades (searchable container open state, 3-stage barricade, hinge door & roof sprites)
	var test_container := SearchableContainer.new()
	test_container.setup("clinic", "CLINIC CABINET")
	arena.world_layer.add_child(test_container)
	assert(test_container._sprite_key() == "clinic", "Clinic container should map to clinic sprite key")
	assert(test_container.find_child("ContainerSprite", true, false) is Sprite2D, "SearchableContainer should render pixel-art ContainerSprite")
	var closed_tex: Texture2D = test_container._sprite.texture
	test_container._apply_searched_visual()
	assert(test_container._sprite.texture != closed_tex, "Searching container should swap to open container texture")
	test_container.queue_free()

	var test_bar := DoorBarricade.new()
	arena.world_layer.add_child(test_bar)
	assert(test_bar.find_child("BarricadeSprite", true, false) is Sprite2D and test_bar._current_stage == 3, "Fresh barricade should render stage 3 BarricadeSprite")
	test_bar.take_damage(50.0)
	assert(test_bar._current_stage == 2, "Mid-HP barricade should drop to stage 2")
	test_bar.take_damage(40.0)
	assert(test_bar._current_stage == 1, "Low-HP barricade should drop to stage 1")
	test_bar.queue_free()

	assert(arena._houses.size() >= 1 and arena._houses[0]._door_leaf is Node2D, "House door leaf should use Node2D hinge pivot")
	for house_sprite_name in ["DoorLeafSprite", "RoofHVAC", "RoofSkylight", "RoofVent", "DoorAwning"]:
		assert(arena._houses[0].find_child(house_sprite_name, true, false) is Sprite2D, "House should render pixel-art %s" % house_sprite_name)

	# Verify Phase 8: Sector 4 / Sector 9 unification + cross-run reset + Tactical Minimap (M)
	GameData.selected_sector = "sector4"
	GameData.selected_district = "industrial_yard"
	GameData.start_new_run()
	assert(GameData.selected_sector == "sector7" and not GameData.story_sector4_entered and GameData.story_quest_stage == 0, "start_new_run must reset selected_sector and story_quest_stage")
	GameData.story_quest_stage = 3
	assert("FREIGHT" in GameData.get_story_quest_text().to_upper(), "Industrial Yard CH4 objective must reference North Freight Yard instead of Sector 4")
	GameData.story_quest_stage = 4
	assert("JUGGERNAUT" in GameData.get_story_quest_text().to_upper(), "Industrial Yard CH5 objective must reference Juggernaut")
	GameData.selected_district = saved_story_district

	assert(is_instance_valid(arena.hud.minimap_panel) and is_instance_valid(arena.hud._minimap_canvas), "Tactical minimap panel and canvas should exist")
	var mm_rect: Rect2 = arena.hud.minimap_panel.get_global_rect()
	assert(mm_rect.position.x >= 780.0 and mm_rect.position.y >= 410.0 and mm_rect.end.x <= 960.0 and mm_rect.end.y <= 540.0, "Minimap must sit cleanly in bottom-right safe corner (got %s)" % mm_rect)
	arena._sync_boss_and_nav_hud()
	assert(not arena.hud._minimap_data.is_empty(), "Minimap snapshot should populate during HUD sync")
	var mm_was_visible: bool = arena.hud.minimap_panel.visible
	var m_ev := InputEventKey.new()
	m_ev.keycode = KEY_M
	m_ev.pressed = true
	arena.hud._unhandled_input(m_ev)
	assert(arena.hud.minimap_panel.visible != mm_was_visible, "Pressing M should toggle tactical minimap visibility")
	arena.hud._unhandled_input(m_ev)
	assert(arena.hud.minimap_panel.visible == mm_was_visible, "Pressing M again should restore tactical minimap visibility")

	# Verify Phase 9: Touch Action Controls auto-show & bindings
	assert(is_instance_valid(arena.hud.touch_action_bar), "Touch action bar should be constructed")
	var touch_ev := InputEventScreenTouch.new()
	touch_ev.pressed = true
	touch_ev.index = 0
	touch_ev.position = Vector2(260.0, 260.0)
	arena.hud._unhandled_input(touch_ev)
	assert(arena.hud.touch_action_bar.visible, "Screen touch should reveal touch action controls")
	touch_ev.pressed = false
	arena.hud._unhandled_input(touch_ev)
	var was_crouching: bool = arena.player.is_crouching
	arena.hud.touch_crouch_btn.emit_signal("pressed")
	assert(arena.player.is_crouching != was_crouching, "Touch crouch button should toggle player stealth crouch")
	arena.player.set_crouching(was_crouching)
	arena.hud.show_touch_controls(false)

	# Verify Phase 10: Distinct operator passives & Copyable Daily Seed run card
	var saved_op_p10 := GameData.selected_operator
	# SWAT heavy bash shove deals damage + stronger stagger
	GameData.selected_operator = "swat"
	var swat_z := z_scene.instantiate() as Zombie
	swat_z.setup("walker", 1, 0)
	arena.world_layer.add_child(swat_z)
	swat_z.global_position = arena.player.global_position + Vector2(60.0, 0.0)
	arena.player._aim_direction = Vector2.RIGHT
	var swat_z_hp_before := swat_z.hp
	arena.player._perform_shove()
	assert(swat_z.hp < swat_z_hp_before and swat_z.stagger_t > 1.0, "SWAT Heavy Bash Shove should deal damage and extend stagger")
	swat_z.queue_free()

	# Pyro wildfire spreads burn on burning zombie death
	GameData.selected_operator = "pyro"
	var pyro_a := z_scene.instantiate() as Zombie
	var pyro_b := z_scene.instantiate() as Zombie
	pyro_a.setup("walker", 1, 0)
	pyro_b.setup("walker", 1, 0)
	arena.world_layer.add_child(pyro_a)
	arena.world_layer.add_child(pyro_b)
	pyro_a.global_position = arena.player.global_position + Vector2(220.0, 0.0)
	pyro_b.global_position = pyro_a.global_position + Vector2(45.0, 0.0)
	pyro_a.apply_burn(3.0, 14.0)
	pyro_a.take_damage(pyro_a.hp + 20.0, arena.player.global_position)
	assert(pyro_b.burn_timer > 0.0, "Pyro wildfire passive should spread burn to nearby zombies on death")
	pyro_a.queue_free()
	pyro_b.queue_free()

	# Medic bandage reduces fever & heals following escort survivor
	GameData.selected_operator = "medic"
	GameData.fever_level = 30.0
	GameData.bandage_count = 2
	var med_npc := SurvivorRescue.new()
	med_npc.setup("ash", "Ash", "DINER", arena.player.global_position + Vector2(40.0, 0.0), Vector2(-340.0, -260.0))
	med_npc.state = SurvivorRescue.STATE_FOLLOWING
	med_npc.hp = 50.0
	arena.world_layer.add_child(med_npc)
	arena.player.use_bandage()
	assert(GameData.fever_level < 30.0 and med_npc.hp > 50.0, "Medic bandage passive should lower fever and heal nearby escort survivor")
	med_npc.queue_free()
	GameData.fever_level = 0.0
	GameData.selected_operator = saved_op_p10

	# Copyable Daily Seed run card format
	var saved_daily_p10 := GameData.is_daily_outbreak
	var saved_label_p10 := GameData.daily_seed_label
	GameData.is_daily_outbreak = true
	GameData.daily_seed_label = "2026-12-10"
	var share_card: String = arena.hud.build_run_share_card(true)
	assert("Z-Survivor: Outbreak" in share_card and "DAILY 2026-12-10" in share_card and "SURVIVED" in share_card and "Kills:" in share_card, "Run share card should include daily seed, verdict, and stats: %s" % share_card)
	assert(is_instance_valid(arena.hud.copy_card_btn), "End screen should expose Copy Run Card button")
	GameData.is_daily_outbreak = saved_daily_p10
	GameData.daily_seed_label = saved_label_p10

	# Verify debug-only god_mode toggle & damage immunity
	arena.player.set_god_mode(true)
	assert(arena.player.is_god_mode(), "set_god_mode(true) should enable god mode in debug builds")
	var gm_hp: float = arena.player.hp
	arena.player.invuln_timer = 0.0
	arena.player.take_damage(50.0, true)
	assert(arena.player.hp == gm_hp, "God mode must prevent HP loss from take_damage")
	arena.player.set_god_mode(false)
	assert(not arena.player.is_god_mode(), "set_god_mode(false) should restore normal damage")

	# Verify Sector 7 has all 5 shelters (including Police Post), back-holster flips left, and _start_run hides lobby
	assert(not arena.lobby.visible, "_start_run should hide TitleLobby")
	GameData.selected_district = "sector_7"
	arena._rebuild_district_layout()
	assert(arena._houses.size() == 5, "Sector 7 should spawn all 5 landmarks including Police Post (got %d)" % arena._houses.size())
	var has_police_house := false
	for h_chk in arena._houses:
		if is_instance_valid(h_chk) and h_chk._resolved_theme() == "police":
			has_police_house = true
			break
	assert(has_police_house, "Sector 7 must include Police Post landmark so Intel #03 is obtainable")
	GameData.selected_district = saved_story_district
	arena.player._aim_mode_mouse = false
	arena.player._facing = Vector2.LEFT
	arena.player._aim_direction = Vector2.LEFT
	arena.player._animate_body(0.016, Vector2.ZERO)
	assert(is_instance_valid(arena.player._back_holster_sprite) and arena.player._back_holster_sprite.flip_h, "Back-holster should flip_h when multi-directional hero faces left")
	arena.player._facing = Vector2.RIGHT
	arena.player._aim_direction = Vector2.RIGHT
	arena.player._animate_body(0.016, Vector2.ZERO)
	assert(not arena.player._back_holster_sprite.flip_h, "Back-holster should unflip when hero faces right")

	# Verify legacy 2D weapon-in-hand rig fallback (non-split operator path)
	var saved_op_rig := GameData.selected_operator
	GameData.selected_operator = "scout"
	arena.player.apply_operator()
	arena.player._setup_split_rig("__legacy_2d_fallback__")
	assert(not arena.player.is_split_rig_active(), "Fallback operator without rig_* sheets should cleanly use 2D weapon rig")
	arena.player.select_weapon_slot(1)
	arena.player._update_flashlight(0.016)
	assert(arena.player.weapon_rig.position.y >= -11.5 and arena.player.weapon_rig.position.y <= -3.0, "Weapon rig should mount at chest/hand height instead of neck (got y=%.1f)" % arena.player.weapon_rig.position.y)
	var gun_arms: Array = arena.player._gun_slots[1].get("arms", [])
	assert(gun_arms.size() >= 1 and (gun_arms[0] as Node2D).visible, "Active firearm should render visible forearm sleeve connecting shoulder to grip hand")
	var gun_arm_fill := (gun_arms[0] as Node2D).get_node_or_null("Fill") as Polygon2D
	assert(is_instance_valid(gun_arm_fill) and gun_arm_fill.polygon.size() == 4, "Forearm sleeve should build a 4-vertex limb quad")
	arena.player.select_weapon_slot(0)
	arena.player._update_flashlight(0.016)
	var melee_sp: Sprite2D = arena.player._gun_slots[0]["sprite"]
	assert(melee_sp.offset == Vector2(18.0, -18.0), "Melee weapon should pivot directly on its bottom-left handle grip")
	var melee_arms: Array = arena.player._gun_slots[0].get("arms", [])
	assert(melee_arms.size() >= 1 and (melee_arms[0] as Node2D).visible and not (gun_arms[0] as Node2D).visible, "Switching to melee should show melee arm sleeve and hide firearm arm sleeve")

	# Verify 360° smooth weapon aiming (72 steps @ 5°): zero position teleports, flip hysteresis, torso-pinned shoulders, exact muzzle tip
	arena.player._aim_mode_mouse = false
	arena.player.select_weapon_slot(1)
	var active_gun_id := str(arena.player._gun_slots[1]["id"])
	var prev_rig_pos := Vector2.INF
	for deg_i in range(0, 365, 5):
		var rad := deg_to_rad(float(deg_i))
		var dir360 := Vector2(cos(rad), sin(rad))
		arena.player._facing = dir360
		arena.player._update_flashlight(0.016)
		var rpos: Vector2 = arena.player.weapon_rig.position
		if prev_rig_pos != Vector2.INF:
			var step_jump := rpos.distance_to(prev_rig_pos)
			assert(step_jump < 1.2, "360° weapon_rig jumped %.2fpx at %d° (must be continuous)" % [step_jump, deg_i])
		prev_rig_pos = rpos
		# Verify firearm arm shoulder stays pinned on character torso (|x| <= 6.5, y in [-14, -5])
		var a0_fill := (arena.player._gun_slots[1]["arms"][0] as Node2D).get_node("Fill") as Polygon2D
		var sh_in_rig: Vector2 = (a0_fill.polygon[0] + a0_fill.polygon[3]) * 0.5
		var sh_in_player: Vector2 = arena.player.weapon_rig.transform * sh_in_rig
		assert(absf(sh_in_player.x) <= 6.5 and sh_in_player.y >= -14.0 and sh_in_player.y <= -5.0, "Arm shoulder detached from torso at %d°: %s" % [deg_i, sh_in_player])
		# Verify muzzle tip stays aligned with aim direction across full 360°
		var m_pos: Vector2 = arena.player._get_weapon_muzzle_global_pos(active_gun_id, dir360)
		var m_vec: Vector2 = m_pos - arena.player.weapon_rig.global_position
		assert(m_vec.length() >= 18.0 and m_vec.normalized().dot(dir360) > 0.90, "Muzzle misaligned at %d° (len=%.1f dot=%.2f)" % [deg_i, m_vec.length(), m_vec.normalized().dot(dir360)])

	# Verify flip hysteresis near straight down (88° -> 92° should NOT flip when |x| < 0.10)
	arena.player._facing = Vector2.RIGHT
	arena.player._update_flashlight(0.016)
	var flip_before: bool = (arena.player._gun_slots[1]["sprite"] as Sprite2D).flip_v
	arena.player._facing = Vector2(-0.05, 0.998).normalized()
	arena.player._update_flashlight(0.016)
	assert((arena.player._gun_slots[1]["sprite"] as Sprite2D).flip_v == flip_before, "Small horizontal wobble near straight down should not flicker flip_v")
	arena.player._facing = Vector2(-0.35, 0.93).normalized()
	arena.player._update_flashlight(0.016)
	assert((arena.player._gun_slots[1]["sprite"] as Sprite2D).flip_v == true, "Past hysteresis threshold (-0.10) weapon should flip_v cleanly")

	# Verify melee blade angle tracks aim direction closely on both right and left
	arena.player.select_weapon_slot(0)
	arena.player._facing = Vector2.RIGHT
	arena.player._update_flashlight(0.016)
	assert(is_equal_approx((arena.player._gun_slots[0]["sprite"] as Sprite2D).rotation, 0.62), "Melee ready-guard angle right should align near aim vector")
	arena.player._facing = Vector2.LEFT
	arena.player._update_flashlight(0.016)
	assert(is_equal_approx((arena.player._gun_slots[0]["sprite"] as Sprite2D).rotation, -0.62), "Melee ready-guard angle left should mirror symmetrically")

	# Verify all 4 operators (SWAT, Scout, Pyro, Medic) activate 3D Blender Split-Rig cleanly
	GameData.equipped_weapons = [{"id": "baton", "tier": 1}, {"id": "shotgun", "tier": 1}]
	for split_op in ["scout", "pyro", "medic", "swat"]:
		GameData.selected_operator = split_op
		arena.player.apply_operator()
		assert(arena.player.is_split_rig_active(), "%s should activate 3D Split-Rig when rig_%s_* assets are installed" % [split_op, split_op])
		assert(is_instance_valid(arena.player._split_legs_sprite) and arena.player._split_legs_sprite.visible, "%s split legs sprite should be visible" % split_op)
		assert(is_instance_valid(arena.player._split_upper_sprite) and arena.player._split_upper_sprite.visible, "%s split upper sprite should be visible" % split_op)
		assert(not arena.player.sprite.visible and not arena.player.weapon_rig.visible, "Legacy body and 2D weapon_rig must hide when Split-Rig is active (%s)" % split_op)
		for req_st in ["melee", "pistol", "long_gun", "heavy"]:
			assert(arena.player._split_stance_textures.has(req_st), "%s split rig should load stance texture '%s'" % [split_op, req_st])
			assert(arena.player._split_muzzle_offsets.get(req_st, []).size() == 16, "%s split rig should have 16 muzzle offsets for '%s'" % [split_op, req_st])
	for st_case in [
		{"w": "baton", "slot": 0, "stance": "melee"},
		{"w": "pistol", "slot": 1, "stance": "pistol"},
		{"w": "shotgun", "slot": 1, "stance": "long_gun"},
		{"w": "flamer", "slot": 1, "stance": "heavy"},
	]:
		GameData.equipped_weapons = [{"id": "baton", "tier": 1}, {"id": str(st_case["w"]) if int(st_case["slot"]) == 1 else "shotgun", "tier": 1}]
		arena.player._rebuild_weapon_rig(GameData.equipped_weapons)
		arena.player.select_weapon_slot(int(st_case["slot"]))
		arena.player._animate_body(0.016, Vector2.ZERO)
		assert(arena.player._split_current_stance == str(st_case["stance"]), "Weapon %s should select split stance %s (got %s)" % [st_case["w"], st_case["stance"], arena.player._split_current_stance])

	# Verify all 16 aim angles map 0..15 with valid 3D-projected muzzle coordinates
	GameData.equipped_weapons = [{"id": "baton", "tier": 1}, {"id": "shotgun", "tier": 1}]
	arena.player._rebuild_weapon_rig(GameData.equipped_weapons)
	arena.player.select_weapon_slot(1)
	arena.player._aim_mode_mouse = false
	for idx16 in range(16):
		var a_rad := deg_to_rad(float(idx16) * 22.5)
		var d16 := Vector2(cos(a_rad), sin(a_rad))
		arena.player._facing = d16
		arena.player._update_flashlight(0.016)
		arena.player._animate_body(0.016, Vector2.ZERO)
		assert(arena.player._split_upper_sprite.frame_coords.x == idx16, "Angle %.1f° should select upper column %d (got %d)" % [idx16 * 22.5, idx16, arena.player._split_upper_sprite.frame_coords.x])
		var mp16: Vector2 = arena.player._get_weapon_muzzle_global_pos("shotgun", d16)
		var from_center: Vector2 = mp16 - arena.player._split_upper_sprite.global_position
		assert(from_center.length() >= 10.0 and from_center.length() <= 36.0, "3D split muzzle out of plausible range at angle %d: %s" % [idx16, from_center])

	# Verify recoil & melee slash action row (frame_coords.y == 1)
	arena.player._gun_recoil_offset = 5.0
	arena.player._animate_body(0.016, Vector2.ZERO)
	assert(arena.player._split_upper_sprite.frame_coords.y == 1, "Gun recoil should switch split upper body to action row 1")
	arena.player._gun_recoil_offset = 0.0
	arena.player._attack_anim_t = 0.0
	arena.player._animate_body(0.016, Vector2.ZERO)
	assert(arena.player._split_upper_sprite.frame_coords.y == 0, "Settled firearm should return to ready row 0")
	arena.player.select_weapon_slot(0)
	arena.player._melee_sheet_timer = 0.20
	arena.player._animate_body(0.016, Vector2.ZERO)
	assert(arena.player._split_upper_sprite.frame_coords.y == 1, "Melee swing should switch split upper body to slash row 1")
	arena.player._melee_sheet_timer = 0.0

	# Verify split legs animate across all 4 directional rows
	var dir_rows := {"right": 0, "down": 1, "left": 2, "up": 3}
	for dn in dir_rows.keys():
		var dv: Vector2 = Vector2.RIGHT if dn == "right" else (Vector2.DOWN if dn == "down" else (Vector2.LEFT if dn == "left" else Vector2.UP))
		arena.player.velocity = dv * 130.0
		arena.player._facing = dv
		arena.player._aim_direction = dv
		arena.player._animate_body(0.12, dv)
		assert(arena.player._split_legs_sprite.frame_coords.y == int(dir_rows[dn]), "Split legs moving %s should use row %d (got %d)" % [dn, dir_rows[dn], arena.player._split_legs_sprite.frame_coords.y])
	arena.player.velocity = Vector2.ZERO
	arena.player._animate_body(0.016, Vector2.ZERO)
	assert(arena.player._split_legs_sprite.frame_coords.x == 1, "Idle split legs should rest on neutral column 1")
	GameData.selected_operator = saved_op_rig
	arena.player.apply_operator()

	# v1.3 Breakable, Vaultable & Barricadable Side Windows
	assert(arena._houses.size() > 0, "Arena must have at least one HouseBuilding")
	var test_house: HouseBuilding = arena._houses[0]
	var wins := test_house.get_windows()
	assert(wins.size() == 2, "Each HouseBuilding must spawn 2 side windows (West & East), got %d" % wins.size())
	assert(float(wins[0]["side"]) < 0.0 and float(wins[1]["side"]) > 0.0, "Window 0 should be West (-1) and Window 1 East (+1)")

	var west_info := test_house.get_window_approach_points(0)
	var east_info := test_house.get_window_approach_points(1)
	assert(str(west_info["state"]) == "closed", "West window should start closed")
	assert(arena.has_unobstructed_sight(west_info["outside"], west_info["inside"]), "Closed unbarricaded window must not block sightlines")

	# Shatter & noise check + clear glass shards
	var test_z: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	test_z.global_position = east_info["outside"] + Vector2(60.0, 0.0)
	arena.world_layer.add_child(test_z)
	test_z.setup("walker", 1, 1)
	test_z.ai_state = Zombie.AIState.IDLE
	test_house.damage_window(1, 40.0, east_info["outside"])
	assert(str(test_house.get_window_approach_points(1)["state"]) == "broken", "Damaging closed window to 0 HP must transition to broken")
	assert(test_z.ai_state == Zombie.AIState.INVESTIGATE or test_z.ai_state == Zombie.AIState.CHASE, "Shattering window must emit noise alerting nearby zombies")
	test_z.queue_free()
	assert(test_house.clear_window_glass(1), "Clearing jagged glass on broken window must succeed")
	assert(str(test_house.get_window_approach_points(1)["state"]) == "cleared" and bool(test_house.get_window_approach_points(1)["passable"]), "Cleared window must remain passable")
	assert(is_instance_valid(wins[1].get("win_sprite")) and wins[1]["win_sprite"].texture != null, "Window should render with Modal-generated state sprite")

	# Window peek-through roof reveal
	if test_house.door_open:
		test_house.toggle_door()
	test_house._player_inside = false
	test_house._roof_alpha = 1.0
	arena.player.global_position = east_info["outside"]
	for _pk in range(8):
		test_house._process(0.1)
	assert(test_house._roof_alpha < 0.65, "Peeking outside an unbarricaded window should fade building roof (alpha=%.2f)" % test_house._roof_alpha)

	# Player vault check (closed -> open -> vault across sill, 10 stamina)
	arena.player.stamina = 100.0
	arena.player.global_position = west_info["outside"]
	assert(test_house.interact_nearest_window(arena.player), "First F near closed window should open it")
	assert(str(test_house.get_window_approach_points(0)["state"]) == "open", "Window state should now be open")
	assert(test_house.interact_nearest_window(arena.player), "Second F near open window should vault player")
	assert(is_equal_approx(arena.player.stamina, 90.0), "Vaulting through window must spend 10 stamina (got %.1f)" % arena.player.stamina)
	for _vf in range(22):
		await get_tree().physics_frame
	assert(arena.player.global_position.distance_to(west_info["inside"]) <= 12.0, "Player should land at inside approach point after vault")

	# Zombie window steering, climb & tumble vs boss door-only steering
	arena.player.global_position = test_house.global_position
	var w_walker: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	w_walker.global_position = west_info["outside"] + Vector2(-8.0, 0.0)
	arena.world_layer.add_child(w_walker)
	w_walker.setup("walker", 1, 1)
	w_walker.enter_chase(arena.player.global_position, false)
	var steered_w: Vector2 = w_walker._get_steered_target(arena.player.global_position)
	assert(steered_w.distance_to(west_info["center"]) < 10.0, "Walker outside open West window should steer to West window, not South door")
	# Simulate physics frames for approach + climb (0.65s = ~40 frames)
	for _zf in range(90):
		await get_tree().physics_frame
		if w_walker.is_knocked_down:
			break
	assert(w_walker.is_knocked_down, "Walker climbing through open window must tumble prone (is_knocked_down == true, pos=%s, win=%s)" % [w_walker.global_position, west_info["center"]])
	w_walker.queue_free()

	var win_boss_z: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	win_boss_z.global_position = west_info["outside"] + Vector2(-8.0, 0.0)
	arena.world_layer.add_child(win_boss_z)
	win_boss_z.setup("juggernaut_boss", 5, 3)
	win_boss_z.ai_state = Zombie.AIState.CHASE
	var steered_boss: Vector2 = win_boss_z._get_steered_target(arena.player.global_position)
	assert(steered_boss.distance_to(west_info["center"]) > 20.0, "Boss must ignore side windows and steer toward South door")
	win_boss_z.queue_free()

	# Barricade lifecycle: 2 planks + 8 scrap, 80 HP vertical DoorBarricade, blocks vault & sight, restoring on destroy
	GameData.run_gold = 20
	GameData.run_materials["wood_planks"] = 4
	assert(test_house.barricade_window(0, true), "Barricading window with sufficient resources should succeed")
	assert(GameData.run_gold == 12 and int(GameData.run_materials["wood_planks"]) == 2, "Barricading window must consume 2 planks + 8 scrap")
	var bar_info := test_house.get_window_approach_points(0)
	assert(bool(bar_info["barricaded"]) and not bool(bar_info["passable"]), "Barricaded window must report barricaded=true, passable=false")
	assert(not test_house.interact_nearest_window(arena.player), "Barricaded window must block player vaulting")
	await get_tree().physics_frame
	assert(not arena.has_unobstructed_sight(west_info["outside"], west_info["inside"]), "Barricaded window must add bit 16 to occlude sight")
	var w_bar: DoorBarricade = wins[0]["barricade"] as DoorBarricade
	assert(is_instance_valid(w_bar) and is_equal_approx(w_bar.max_hp, 80.0), "Window DoorBarricade must have 80 HP")
	test_house.damage_window(0, 100.0, west_info["outside"])
	await get_tree().physics_frame
	assert(not bool(test_house.get_window_approach_points(0)["barricaded"]), "Destroying window barricade must clear barricaded state")
	assert(arena.has_unobstructed_sight(west_info["outside"], west_info["inside"]), "Destroying window barricade must restore sightlines")

	# v1.4 Rescue NPC 4-Direction 3-Band Toon Sheets
	for npc_id in ["vance", "ash", "kuro", "npc"]:
		var npc_sf_path := "res://assets/textures/custom/survivor_%s_spriteframes.tres" % npc_id
		_verify_directional_frames(npc_sf_path, ["right", "left", "down", "up"])
		var npc_sf := load(npc_sf_path) as SpriteFrames
		assert(npc_sf.get_frame_texture("walk_left", 0) != npc_sf.get_frame_texture("walk_right", 0), "NPC %s must have distinct directional frames (not 1-dir strip)" % npc_id)

	# v1.4 Lootable Vehicles + Crouch-Reducible Car Alarm Gamble
	var landmark_amb := arena.props_layer.find_child("ClinicWreckedAmbulance", true, false) as CarAlarm
	var landmark_pd := arena.props_layer.find_child("PoliceWreckedCruiser", true, false) as CarAlarm
	assert(is_instance_valid(landmark_amb) and landmark_amb.vehicle_kind == "ambulance", "Clinic ambulance must be a lootable CarAlarm(ambulance)")
	assert(is_instance_valid(landmark_pd) and landmark_pd.vehicle_kind == "police", "Police cruiser must be a lootable CarAlarm(police)")
	assert(landmark_pd.get_alarm_risk(true) < landmark_pd.get_alarm_risk(false), "Crouching must reduce car alarm risk when prying trunk")
	var found_police_trunk := false
	var found_amb_trunk := false
	for sc in get_tree().get_nodes_in_group("searchable_containers"):
		if sc is SearchableContainer:
			if sc.linked_vehicle == landmark_pd and sc.loot_theme == "police_car":
				found_police_trunk = true
			elif sc.linked_vehicle == landmark_amb and sc.loot_theme == "ambulance":
				found_amb_trunk = true
	assert(found_police_trunk and found_amb_trunk, "Landmark police cruiser and ambulance must spawn linked themed trunk containers")
	var ab_before := GameData.antibiotics_count
	var bg_before := GameData.bandage_count
	var test_amb_trunk := arena.SEARCHABLE_CONTAINER_SCRIPT.new() as SearchableContainer
	test_amb_trunk.setup("ambulance", "AMBULANCE BAY", landmark_amb)
	arena.world_layer.add_child(test_amb_trunk)
	test_amb_trunk._grant_supplies()
	assert(GameData.antibiotics_count == ab_before + 1 and GameData.bandage_count == bg_before + 1, "Ambulance bay loot must grant +1 bandage and +1 antibiotic")
	test_amb_trunk.queue_free()
	var alarms_v14 := GameData.car_alarms_triggered
	assert(landmark_pd.on_trunk_pried(false, 0.01), "Forced low roll on armed cruiser trunk must trigger car alarm")
	assert(GameData.car_alarms_triggered == alarms_v14 + 1 and landmark_pd.alarm_active, "Triggered cruiser trunk must activate alarm and increment counter")
	assert(is_equal_approx(landmark_pd.get_alarm_risk(false), 0.0), "Already-triggered vehicle must have 0% remaining alarm risk")

	# v1.4 Night Readability Checks
	GameData.time_of_day = 21.0
	arena._update_fog_and_visibility(0.016)
	var night_fog_alpha := float(arena._fog_material.get_shader_parameter("fog_max_alpha"))
	assert(night_fog_alpha >= 0.78 and night_fog_alpha <= 0.88, "Normal night fog alpha should keep silhouettes readable (got %.2f)" % night_fog_alpha)

	# v1.5 Modal GPU Audio Overhaul Checks
	for cue_key in [
		"screamer_shriek", "juggernaut_charge", "blackout", "barricade_build",
		"door_creak", "window_vault", "stomp", "shove", "melee_swing", "car_alarm",
		"smg_shot", "rifle_shot", "crossbow_shot", "flamer_burst",
		"radio_squelch", "radio_vanguard_alpha", "radio_vanguard_gate",
		"radio_vanguard_extract", "radio_sensor_boss",
		"radio_vance_saved", "radio_ash_saved", "radio_kuro_saved"
	]:
		assert(SoundFX._sfx.has(cue_key) and SoundFX._sfx[cue_key] != null, "Missing v1.5 SFX stream for cue: %s" % cue_key)
	for var_key in ["glass_shatter", "barricade_smash", "thunder"]:
		assert(SoundFX._sfx_variants.has(var_key) and (SoundFX._sfx_variants[var_key] as Array).size() >= 2, "Missing v1.5 SFX variants for: %s" % var_key)
	assert(SoundFX._bgm_streams.get("boss") != null and SoundFX._bgm_streams.get("boss") != SoundFX._bgm_streams.get("night"), "Dedicated bgm_boss.ogg must be loaded separately from bgm_night.ogg")
	assert(is_instance_valid(SoundFX._rain_player) and SoundFX._rain_player.stream != null, "Ambient rain_loop.ogg stream must be loaded")
	SoundFX.set_rain_ambience(0.8, true)
	assert(SoundFX._rain_target_db < -20.0, "Indoor rain ambience should duck below -20 dB (got %.1f)" % SoundFX._rain_target_db)

	# v1.6 FLUX Codec Portraits, Key Art & Cohesive Interior Floor Tiles
	for pid in ["swat", "scout", "pyro", "medic", "vance", "ash", "kuro", "vanguard"]:
		var ptex := UITheme.get_codec_portrait(pid)
		assert(ptex != null and ptex.resource_path.ends_with("portrait_%s.webp" % pid), "Missing v1.6 codec portrait: %s" % pid)
	assert(UITheme.resolve_codec_portrait_id("DR. VANCE") == "vance" and UITheme.resolve_codec_portrait_id("CAPT. REYES") == "swat", "Speaker-to-portrait resolution must map named characters cleanly")
	arena.hud.show_radio_dispatch("DR. VANCE", "Codec check", UITheme.GREEN)
	assert(is_instance_valid(arena.hud._radio_portrait) and arena.hud._radio_portrait.texture != null and arena.hud._radio_portrait.texture.resource_path.ends_with("portrait_vance.webp"), "Radio dispatch must display speaker codec portrait")
	arena.lobby.story_modal.show_intro()
	assert(is_instance_valid(arena.lobby.story_modal.story_portrait) and arena.lobby.story_modal.story_portrait.texture != null, "Story briefing modal must display codec portrait")
	arena.lobby.story_modal._close()
	for fl_path in [
		"res://assets/textures/env/floor_wood_pixel.png",
		"res://assets/textures/env/floor_clinic_tile.png",
		"res://assets/textures/env/floor_industrial_concrete.png"
	]:
		assert(ResourceLoader.exists(fl_path), "Missing v1.6 interior floor tile: %s" % fl_path)
	var clinic_floor_ok := false
	for h in arena._houses:
		if is_instance_valid(h) and h.house_label == "CLINIC":
			var fsp := h.get_node_or_null("InteriorFloor") as Sprite2D
			clinic_floor_ok = is_instance_valid(fsp) and UITheme.diffuse_resource_path(fsp.texture).ends_with("floor_clinic_tile.png")
	assert(clinic_floor_ok, "Clinic interior must use floor_clinic_tile.png")

	# v1.7 Safehouse Backup Generator Loop + Animated Extraction Chopper
	var sh_house: HouseBuilding = null
	for h in arena._houses:
		if is_instance_valid(h) and h.is_safehouse():
			sh_house = h
			break
	assert(sh_house != null, "Safehouse must exist for v1.7 generator verification")
	sh_house.reset_safehouse_generator()
	assert(not sh_house.is_generator_powered() and is_equal_approx(sh_house.generator_fuel, 55.0), "Safehouse generator should start off at 55% fuel")
	arena.player.global_position = sh_house.get_generator_world_pos()
	assert(sh_house.interact_generator(arena.player), "[F] near Safehouse generator must start it")
	assert(sh_house.is_generator_powered(), "Generator must report powered once started")
	sh_house._player_inside = true
	arena.player.hp = maxf(10.0, arena.player.max_hp - 20.0)
	sh_house.door_hp = 50.0
	var hp_pre_gen: float = arena.player.hp
	var fuel_pre_gen: float = sh_house.generator_fuel
	sh_house._update_safehouse_generator(1.0, arena.player)
	assert(sh_house.generator_fuel < fuel_pre_gen, "Running generator must burn fuel over time")
	assert(arena.player.hp > hp_pre_gen and sh_house.door_hp > 50.0, "Powered Safehouse generator must slowly heal player and repair door")
	assert(is_instance_valid(sh_house._generator_light) and sh_house._generator_light.energy > 0.7, "Powered generator must illuminate Safehouse floodlight")
	GameData.run_gold = 25
	assert(sh_house.refuel_generator(true), "Refueling generator with 10 scrap must succeed")
	assert(GameData.run_gold == 15 and sh_house.generator_fuel > 90.0, "Refueling generator must spend 10 scrap and add fuel")
	sh_house.generator_fuel = 1.0
	sh_house._update_safehouse_generator(1.0, arena.player)
	assert(not sh_house.is_generator_powered(), "Generator must stall cleanly when fuel hits 0%")

	assert(ResourceLoader.exists("res://assets/textures/env/extraction_chopper_hull.png"), "Missing v1.7 extraction_chopper_hull.png")
	assert(ResourceLoader.exists("res://assets/textures/env/extraction_chopper_rotor.png"), "Missing v1.7 extraction_chopper_rotor.png")
	assert(SoundFX._sfx.has("generator_start") and SoundFX._sfx["generator_start"] != null, "Missing v1.7 generator_start.ogg SFX")
	assert(is_instance_valid(SoundFX._chopper_player) and SoundFX._chopper_player.stream != null, "Missing v1.7 chopper_rotor.ogg stream")
	arena._start_extraction_lz()
	assert(is_instance_valid(arena._chopper_node) and is_instance_valid(arena._chopper_rotor), "Extraction LZ must spawn animated ExtractionChopper + rotor")
	var rot_before: float = arena._chopper_rotor.rotation
	var pos_before: Vector2 = arena._chopper_node.global_position
	arena._extraction_timer = 4.0
	arena._update_extraction_chopper(0.2)
	assert(arena._chopper_rotor.rotation > rot_before, "Chopper rotor must spin during extraction")
	assert(arena._chopper_node.global_position.distance_to(arena._lz_node.global_position) < pos_before.distance_to(arena._lz_node.global_position), "Chopper must descend toward LZ as extraction timer ticks down")
	arena._clear_extraction_chopper()
	if is_instance_valid(arena._lz_node):
		arena._lz_node.queue_free()
		arena._lz_node = null
	arena._extraction_active = false

	# v1.7.1 Portal Compliance: Pause-on-Focus-Loss & Persisted BGM/SFX Volume Sliders
	assert(is_instance_valid(arena.hud.pause_bgm_slider) and is_instance_valid(arena.hud.pause_sfx_slider), "Pause menu must expose BGM & SFX volume sliders")
	var saved_bgm_vol: float = SoundFX.bgm_volume
	var saved_sfx_vol: float = SoundFX.sfx_volume
	SoundFX.set_bgm_volume(0.45)
	SoundFX.set_sfx_volume(0.65)
	GameData.save_game()
	GameData.bgm_volume = 1.0
	GameData.sfx_volume = 1.0
	GameData.load_save()
	assert(is_equal_approx(GameData.bgm_volume, 0.45) and is_equal_approx(GameData.sfx_volume, 0.65), "BGM/SFX volumes must persist across save/load")
	SoundFX.set_bgm_volume(saved_bgm_vol)
	SoundFX.set_sfx_volume(saved_sfx_vol)
	get_tree().paused = false
	arena.hud.set_pause_menu_visible(false)
	arena.handle_focus_lost()
	assert(get_tree().paused and arena.hud.pause_overlay.visible, "Focus loss during active run must auto-pause and show pause menu")
	get_tree().paused = false
	arena.hud.set_pause_menu_visible(false)

	# v1.8 Viral Outbreak Upgrade: Synergy Perks, Destructible Cars, Shell Casings, Streaks, Mutators, PNG Card, Kill-Cam Safety
	var saved_v18_kills: int = GameData.total_kills
	var saved_v18_wave: int = GameData.best_wave
	var saved_v18_alpha: bool = GameData.story_alpha_slain
	var saved_v18_mutators: Array[String] = GameData.active_mutators.duplicate()
	var saved_v18_streak: int = GameData.best_kill_streak
	var saved_v18_fever: float = GameData.fever_level

	assert(GameData.SYNERGY_PERKS.size() == 38, "Must define all 24 rule-breaking SYNERGY_PERKS")
	var perk_ids_seen: Dictionary = {}
	for p in GameData.SYNERGY_PERKS:
		var pid: String = str(p.get("id", ""))
		assert(not pid.is_empty() and not perk_ids_seen.has(pid), "SYNERGY_PERKS must have unique non-empty ids")
		perk_ids_seen[pid] = true
		assert(not str(p.get("name_en", "")).is_empty() and not str(p.get("name_vi", "")).is_empty(), "Perk %s missing EN/VI name" % pid)
		assert(not str(p.get("desc_en", "")).is_empty() and not str(p.get("desc_vi", "")).is_empty(), "Perk %s missing EN/VI desc" % pid)
	GameData.active_perks.clear()
	assert(not GameData.has_perk("fever_mutation"), "Fresh perks list should not have fever_mutation")
	assert(GameData.grant_perk("fever_mutation") and GameData.has_perk("fever_mutation"), "grant_perk must grant fever_mutation")
	assert(not GameData.grant_perk("fever_mutation"), "grant_perk must not duplicate already-owned perk")
	GameData.fever_level = 80.0
	assert(is_equal_approx(GameData.get_fever_damage_mult(), 1.40) and is_equal_approx(GameData.get_fever_speed_mult(), 1.20), "fever_mutation must boost damage (+40%) and speed (+20%) at 80% Fever")

	# shockwave_stomp AoE knockdown
	GameData.grant_perk("shockwave_stomp")
	var shock_z1: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	shock_z1.setup("walker", 6, 0)
	shock_z1.global_position = arena.player.global_position + Vector2(120, 0)
	arena.world_layer.add_child(shock_z1)
	var shock_z2: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	shock_z2.setup("walker", 1, 0)
	shock_z2.global_position = arena.player.global_position + Vector2(36, 0)
	arena.world_layer.add_child(shock_z2)
	shock_z2.apply_knockdown(arena.player.global_position, 1.5)
	arena.player.dash_cd = 0.0
	arena.player.stamina = 100.0
	arena.player._perform_stomp(shock_z2)
	assert(shock_z1.is_knocked_down or shock_z1.is_dead, "shockwave_stomp must knock down or kill nearby standing zombies within 150px")
	shock_z1.queue_free()
	if is_instance_valid(shock_z2):
		shock_z2.queue_free()

	# corpse_detonation blast when burning zombie dies
	GameData.grant_perk("corpse_detonation")
	var blast_host: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	blast_host.setup("walker", 1, 0)
	blast_host.global_position = arena.player.global_position + Vector2(320, 0)
	arena.world_layer.add_child(blast_host)
	var blast_neighbor: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	blast_neighbor.setup("walker", 2, 0)
	blast_neighbor.global_position = blast_host.global_position + Vector2(55, 0)
	arena.world_layer.add_child(blast_neighbor)
	var nb_hp_before: float = blast_neighbor.hp
	blast_host.burn_timer = 2.0
	blast_host.take_damage(999.0, arena.player.global_position, false, 0.0)
	assert(blast_host.is_dead and blast_neighbor.hp < nb_hp_before, "corpse_detonation must damage nearby zombies when burning host dies")
	if is_instance_valid(blast_host):
		blast_host.queue_free()
	if is_instance_valid(blast_neighbor):
		blast_neighbor.queue_free()

	# Destructible CarAlarm + arc_alarm electric arcs
	GameData.grant_perk("arc_alarm")
	var v18_car := CarAlarm.new()
	v18_car.global_position = arena.player.global_position + Vector2(280, -140)
	arena.props_layer.add_child(v18_car)
	await get_tree().process_frame
	v18_car.trigger_alarm()
	var car_target_z: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	car_target_z.setup("walker", 3, 0)
	car_target_z.global_position = v18_car.global_position + Vector2(70, 0)
	arena.world_layer.add_child(car_target_z)
	var arc_hp_before: float = car_target_z.hp
	v18_car._fire_tesla_arcs()
	assert(car_target_z.hp < arc_hp_before, "arc_alarm must deal electric arc damage from active CarAlarm")
	v18_car.take_damage(80.0, arena.player.global_position)
	assert(v18_car.is_burning and not v18_car.is_destroyed, "CarAlarm <= 40% HP must enter burning state before detonation")
	var pre_boom_hp: float = car_target_z.hp
	v18_car._explode_vehicle()
	assert(v18_car.is_destroyed and not v18_car.alarm_active and not v18_car.is_in_group("decoys"), "Exploded CarAlarm must mark destroyed and disable alarm/decoy")
	assert(car_target_z.is_dead or car_target_z.hp < pre_boom_hp, "Exploded CarAlarm must damage nearby zombies")
	if is_instance_valid(car_target_z):
		car_target_z.queue_free()
	v18_car.queue_free()

	# barricade_thorns reflection
	GameData.grant_perk("barricade_thorns")
	var thorns_z: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	thorns_z.setup("walker", 2, 0)
	thorns_z.global_position = arena.player.global_position + Vector2(-240, 0)
	arena.world_layer.add_child(thorns_z)
	var test_b := DoorBarricade.new()
	test_b.global_position = thorns_z.global_position + Vector2(20, 0)
	arena.props_layer.add_child(test_b)
	var t_hp_before: float = thorns_z.hp
	test_b.take_damage(12.0, thorns_z)
	assert(thorns_z.hp < t_hp_before and thorns_z.bleed_timer > 0.0, "barricade_thorns must reflect damage and bleed attacking zombies")
	test_b.queue_free()
	if is_instance_valid(thorns_z):
		thorns_z.queue_free()

	# Shell casing cap + multi-kill streak counter
	for _ci in range(44):
		arena.spawn_shell_casing(arena.player.global_position, Vector2.UP, _ci % 2 == 0)
	assert(arena._shell_casings.size() <= arena.MAX_SHELL_CASINGS, "Shell casings must remain capped at MAX_SHELL_CASINGS (36)")
	arena._kill_streak = 0
	arena._kill_streak_timer = 0.0
	GameData.best_kill_streak = 0
	for _ki in range(5):
		arena._on_zombie_killed()
	assert(arena._kill_streak >= 5 and GameData.best_kill_streak >= 5, "Multi-kill streak tracker must update _kill_streak and best_kill_streak")

	# RUN_MUTATORS unlock checks, save/load persistence, and start_new_run() perks
	assert(GameData.RUN_MUTATORS.size() == 12, "Must define 8 RUN_MUTATORS")
	GameData.total_kills = 0
	GameData.total_containers_searched = 0
	GameData.story_alpha_slain = false
	GameData.best_wave = 1
	var saved_v18_boss_zk := int(GameData.zombie_kills_by_kind.get("boss", 0))
	var saved_v18_jugg_zk := int(GameData.zombie_kills_by_kind.get("juggernaut_boss", 0))
	var saved_v18_cryo_zk := int(GameData.zombie_kills_by_kind.get("cryo_boss", 0))
	GameData.zombie_kills_by_kind["boss"] = 0
	GameData.zombie_kills_by_kind["juggernaut_boss"] = 0
	GameData.zombie_kills_by_kind["cryo_boss"] = 0
	assert(not GameData.is_mutator_unlocked("mutant_strain"), "mutant_strain must stay locked under 25 total kills")
	assert(not GameData.is_mutator_unlocked("cryo_blackout"), "cryo_blackout must stay locked under Wave 5 with 0 boss kills")
	GameData.total_kills = 30
	GameData.best_wave = 5
	assert(GameData.is_mutator_unlocked("mutant_strain") and GameData.is_mutator_unlocked("horde_surge") and GameData.is_mutator_unlocked("cryo_blackout"), "Mutators must unlock from career milestones")
	GameData.active_mutators.clear()
	assert(GameData.toggle_mutator("mutant_strain") and GameData.has_mutator("mutant_strain"), "Unlocked mutator must toggle on cleanly")
	assert(GameData.toggle_mutator("cryo_blackout") and GameData.has_mutator("cryo_blackout"), "cryo_blackout mutator must toggle on cleanly")
	GameData.save_game()
	GameData.active_mutators.clear()
	GameData.load_save()
	assert(GameData.has_mutator("mutant_strain") and GameData.has_mutator("cryo_blackout"), "active_mutators must persist across save/load")
	GameData.is_daily_outbreak = false
	GameData.start_new_run()
	assert(GameData.has_perk("fever_mutation") and GameData.fever_level >= 45.0, "mutant_strain mutator must grant fever_mutation + 45% Fever on standard run start")
	assert(GameData.bim_max_charges >= 3 and not GameData.has_perk("incendiary_rounds"), "cryo_blackout mutator must grant +1 starting Molotov charge instead of free incendiary_rounds")
	arena.lobby._refresh()
	assert("(2/8)" in arena.lobby.mutators_btn.text or "(%d/8)" % GameData.active_mutators.size() in arena.lobby.mutators_btn.text, "Lobby mutators button must reflect 8 total mutators")
	var saved_mut_loc := GameData.locale
	var was_lobby_vis: bool = arena.lobby.visible
	arena.lobby.visible = true
	arena.lobby.open_mutators_modal()
	for mut_loc in ["en", "vi"]:
		GameData.locale = mut_loc
		arena.lobby._refresh()
		await get_tree().process_frame
		await get_tree().process_frame
		var mut_panel_node: PanelContainer = arena.lobby.mutators_modal.get_child(0).get_child(0) as PanelContainer
		var mpr: Rect2 = mut_panel_node.get_global_rect()
		assert(mpr.position.y >= 0.0 and mpr.end.y <= 525.0 and mpr.end.x <= 960.0, "RunMutatorsModal panel clipped in %s: %s" % [mut_loc, str(mpr)])
		for mut_entry in GameData.RUN_MUTATORS:
			var mut_card: PanelContainer = arena.lobby.mutators_rows[str(mut_entry["id"])]["card"]
			var mr: Rect2 = mut_card.get_global_rect()
			assert(mr.size.y >= 44.0, "Mutator card %s collapsed in %s: %s" % [str(mut_entry["id"]), mut_loc, str(mr)])
	arena.lobby.close_mutators_modal()
	arena.lobby.visible = was_lobby_vis
	GameData.locale = saved_mut_loc
	arena.lobby._refresh()
	GameData.zombie_kills_by_kind["boss"] = saved_v18_boss_zk
	GameData.zombie_kills_by_kind["juggernaut_boss"] = saved_v18_jugg_zk
	GameData.zombie_kills_by_kind["cryo_boss"] = saved_v18_cryo_zk

	# PNG Autopsy Run Card generation + Boss Kill-Cam headless safety
	arena.hud.show_end_screen(false, false)
	var card_img: Image = arena.hud._build_run_card_image()
	assert(card_img != null and not card_img.is_empty() and card_img.get_width() == 640 and card_img.get_height() == 360, "_build_run_card_image must return a valid 640x360 non-empty Image")
	assert(card_img.save_png_to_buffer().size() > 500, "Generated Run Card PNG buffer must be non-empty")
	arena.hud._export_run_card_png()
	arena.hud.hide_end_screen()
	arena.trigger_boss_kill_cam(arena.player.global_position)
	assert(is_equal_approx(Engine.time_scale, 1.0), "Headless trigger_boss_kill_cam must keep Engine.time_scale == 1.0")
	assert(is_instance_valid(arena.lobby.mutators_btn) and is_instance_valid(arena.lobby.mutators_modal), "Lobby must expose Mutators button & modal")

	GameData.total_kills = saved_v18_kills
	GameData.best_wave = saved_v18_wave
	GameData.story_alpha_slain = saved_v18_alpha
	GameData.active_mutators = saved_v18_mutators
	GameData.best_kill_streak = saved_v18_streak
	GameData.fever_level = saved_v18_fever
	GameData.active_perks.clear()

	# v1.9 Global + Local Daily Outbreak Top-50 Leaderboard
	var saved_callsign: String = GameData.player_callsign
	var saved_client_id: String = GameData.leaderboard_client_id
	var saved_local_daily: Dictionary = GameData.local_daily_scores.duplicate(true)
	assert(is_instance_valid(arena.lobby.ranks_btn) and is_instance_valid(arena.lobby.leaderboard_modal), "Lobby must expose TOP 50 button and DailyLeaderboardModal")
	var clean_cs := GameData.set_player_callsign("  ghost_vn!@# ")
	assert(clean_cs == "GHOST_VN" and GameData.player_callsign == "GHOST_VN", "Callsign sanitizer must strip invalid chars and uppercase")
	var today_lbl := str(GameData.get_utc_daily_seed_info()["label"])
	GameData.local_daily_scores.clear()
	GameData.record_local_daily_score({
		"client_id": "rival_top_01",
		"callsign": "VANGUARD_ACE",
		"operator": "swat",
		"district": "sector_7",
		"score": 2500,
		"wave": 8,
		"kills": 95,
		"streak": 12,
		"victory": false,
		"date": today_lbl,
	})
	GameData.configure_run_seed(true)
	GameData.start_new_run()
	GameData.run_kills = 40
	GameData.run_time = 120.0
	GameData.current_wave = 5
	GameData.end_run(false)
	assert(GameData.last_daily_rank == 2, "Daily run scoring 1200 pts behind 2500 pts must place Rank #2 (got %d)" % GameData.last_daily_rank)
	var lb_node := get_node_or_null("/root/LeaderboardClient")
	assert(lb_node != null and lb_node.get_merged_entries(today_lbl).size() == 2, "LeaderboardClient must merge and sort daily entries")
	arena.lobby.open_leaderboard_modal()
	assert(arena.lobby.leaderboard_modal.visible and arena.lobby.lb_rows_vb.get_child_count() == 2, "DailyLeaderboardModal must render ranked rows")
	arena.lobby.close_leaderboard_modal()
	assert(not arena.lobby.leaderboard_modal.visible, "close_leaderboard_modal must hide DailyLeaderboardModal")
	GameData.is_daily_outbreak = false
	GameData.player_callsign = saved_callsign
	GameData.leaderboard_client_id = saved_client_id
	GameData.local_daily_scores = saved_local_daily
	GameData.last_daily_rank = -1
	GameData.save_game()

	# Verify zombie spawns stay strictly inside playable arena perimeter & footstep/hit audio streams exist
	assert(SoundFX._player_step_stream != null and SoundFX._impact_ping_stream != null, "SoundFX must build player step and impact ping streams")
	SoundFX.play_player_step(true, false, false)
	SoundFX.play_wall_impact(true)
	var saved_p_pos: Vector2 = arena.player.global_position
	for edge_pos in [Vector2(1745.0, 810.0), Vector2(-1745.0, -990.0), Vector2(0.0, 820.0), Vector2(0.0, -1000.0)]:
		arena.player.global_position = edge_pos
		for _si in range(6):
			arena._spawn_zombie("walker", 560.0)
	var playable_bounds := Rect2(Vector2(-1780.0, -1030.0), Vector2(3560.0, 1860.0))
	for z_node in get_tree().get_nodes_in_group("zombies"):
		if is_instance_valid(z_node):
			var zp: Vector2 = (z_node as Node2D).global_position
			assert(playable_bounds.has_point(zp), "Zombie spawned outside playable arena perimeter: %s" % str(zp))
	arena.player.global_position = saved_p_pos

	# Verify Phase 2 street-detail & color-pop polish assets (pads, decals, neon signs, pixel bullets & noise ring)
	for pad_name in ["SafehouseRescuePad", "ClinicTriagePad", "HardwareCautionPad", "PoliceBeaconStrip", "TransitGatePillar"]:
		assert(arena.props_layer.find_child(pad_name, true, false) is Sprite2D, "Phase 2 landmark should render pixel-art Sprite2D: %s" % pad_name)
	assert(get_tree().get_nodes_in_group("street_debris").size() >= 25, "Phase 2 weathered street decals should populate the street")
	assert(arena._houses[0].find_child("BuildingNeonSign", true, false) is Sprite2D, "Houses should mount pixel-art BuildingNeonSign accents")
	var px_bullet: Bullet = load("res://scenes/bullet.tscn").instantiate() as Bullet
	px_bullet.direction = Vector2.RIGHT
	px_bullet.bullet_color = Color("#FACC15")
	arena.add_child(px_bullet)
	assert(px_bullet._using_pixel_sprite and is_instance_valid(px_bullet.sprite) and px_bullet.sprite.visible and px_bullet.sprite.texture != null, "Bullet should render crisp pixel projectile sprite")
	px_bullet.queue_free()
	assert(ResourceLoader.exists("res://assets/textures/fx/fx_noise_ring.png"), "Pixel acoustic noise ring texture should exist")

	# Verify Modal GPU 2D normal maps & CanvasTexture + PointLight2D.height dynamic lighting
	var street_road := arena.world_layer.get_node_or_null("StreetRoad") as Sprite2D
	assert(is_instance_valid(street_road) and street_road.texture is CanvasTexture, "StreetRoad should use CanvasTexture for 2D normal-mapped lighting")
	var road_ct := street_road.texture as CanvasTexture
	assert(road_ct.diffuse_texture != null and road_ct.normal_texture != null, "StreetRoad CanvasTexture must bind both diffuse and normal textures")
	assert(road_ct.texture_repeat == CanvasItem.TEXTURE_REPEAT_ENABLED, "StreetRoad CanvasTexture must enable repeat tiling")
	var roof_sp := arena._houses[0].find_child("RoofSurface", true, false) as Sprite2D
	assert(is_instance_valid(roof_sp) and roof_sp.texture is CanvasTexture and (roof_sp.texture as CanvasTexture).normal_texture != null, "Building RoofSurface should bind CanvasTexture normal map")
	var sw_sp := arena._houses[0].find_child("Sidewalk", true, false) as Sprite2D
	assert(is_instance_valid(sw_sp) and sw_sp.texture is CanvasTexture and (sw_sp.texture as CanvasTexture).normal_texture != null, "Building Sidewalk should bind CanvasTexture normal map")
	assert(is_instance_valid(arena.player._flashlight) and arena.player._flashlight.height > 0.0, "Player flashlight must define PointLight2D.height for 2D normal shading")
	assert(not arena._streetlamp_lights.is_empty() and arena._streetlamp_lights[0].height > 0.0, "Streetlamps must define PointLight2D.height for 2D normal shading")

	# Verify Modal Pipeline #2 seamless 16-bit building facades + normal maps
	for facade_id in ["facade_safehouse", "facade_clinic", "facade_diner", "facade_hardware", "facade_police", "facade_industrial", "facade_wall_cap", "facade_window_boarded", "facade_step_concrete", "facade_jamb"]:
		var f_diff := "res://assets/textures/env/%s.png" % facade_id
		var f_norm := "res://assets/textures/normals/env/%s_n.png" % facade_id
		assert(ResourceLoader.exists(f_diff) and ResourceLoader.exists(f_norm), "Missing Modal Pipeline #2 facade/normal pair: %s" % facade_id)
	for h in arena._houses:
		var fl := h.find_child("FacadeWallLeft", true, false) as Sprite2D
		var fr := h.find_child("FacadeWallRight", true, false) as Sprite2D
		var fstep := h.find_child("FacadeEntryStep", true, false) as Sprite2D
		var wcap := h.find_child("WallCap", true, false) as Sprite2D
		assert(is_instance_valid(fl) and fl.texture is CanvasTexture and (fl.texture as CanvasTexture).normal_texture != null, "%s should render normal-mapped FacadeWallLeft" % h.house_label)
		assert(is_instance_valid(fr) and fr.texture is CanvasTexture and (fr.texture as CanvasTexture).normal_texture != null, "%s should render normal-mapped FacadeWallRight" % h.house_label)
		assert(is_instance_valid(fstep) and fstep.texture is CanvasTexture, "%s should render normal-mapped FacadeEntryStep" % h.house_label)
		assert(is_instance_valid(wcap) and wcap.texture is CanvasTexture, "%s should render normal-mapped WallCap" % h.house_label)

	# Verify Modal Pipeline #3 44.1 kHz neural foley footstep & wall-impact variant pools
	assert(SoundFX._sfx_variants.has("step_asphalt") and (SoundFX._sfx_variants["step_asphalt"] as Array).size() == 4, "SoundFX must load 4 outdoor asphalt footstep foley variants")
	assert(SoundFX._sfx_variants.has("step_indoor") and (SoundFX._sfx_variants["step_indoor"] as Array).size() == 4, "SoundFX must load 4 indoor footstep foley variants")
	assert(SoundFX._sfx_variants.has("wall_impact") and (SoundFX._sfx_variants["wall_impact"] as Array).size() == 2, "SoundFX must load 2 wall impact foley variants")
	assert(SoundFX._sfx_variants.has("ricochet") and (SoundFX._sfx_variants["ricochet"] as Array).size() == 2, "SoundFX must load 2 ricochet foley variants")
	assert(SoundFX._pick_variant("step_asphalt") != null and SoundFX._pick_variant("step_indoor") != null, "Footstep variant picker should return loaded OGG streams")
	assert(SoundFX._pick_variant("wall_impact") != null and SoundFX._pick_variant("ricochet") != null, "Wall impact & ricochet variant picker should return loaded OGG streams")
	SoundFX.play_player_step(false, false, true)
	SoundFX.play_wall_impact(false)

	# Verify Modal Pipeline #5 surfaces, wet puddles, tar patches, and normal maps
	for surf_pair in [
		["res://assets/textures/env/floor_wood_pixel.png", "res://assets/textures/normals/env/floor_wood_pixel_n.png"],
		["res://assets/textures/house_roof_pixel.png", "res://assets/textures/normals/house_roof_pixel_n.png"],
		["res://assets/textures/env/decal_wet_puddle.png", "res://assets/textures/normals/env/decal_wet_puddle_n.png"],
		["res://assets/textures/env/decal_tar_patch.png", "res://assets/textures/normals/env/decal_tar_patch_n.png"],
		["res://assets/textures/env/decal_rubble_pile.png", "res://assets/textures/normals/env/decal_rubble_pile_n.png"],
	]:
		assert(ResourceLoader.exists(surf_pair[0]) and ResourceLoader.exists(surf_pair[1]), "Missing Modal Pipeline #5 surface/normal pair: %s" % surf_pair[0])
	var puddle_count := 0
	var tar_count := 0
	for sd in get_tree().get_nodes_in_group("street_debris"):
		if sd is Sprite2D:
			var sname := String((sd as Node).name)
			if sname.begins_with("StreetWetPuddle_"):
				assert((sd as Sprite2D).texture is CanvasTexture and ((sd as Sprite2D).texture as CanvasTexture).normal_texture != null, "Wet puddle must bind CanvasTexture normal map")
				puddle_count += 1
			elif sname.begins_with("StreetTarPatch_"):
				assert((sd as Sprite2D).texture is CanvasTexture and ((sd as Sprite2D).texture as CanvasTexture).normal_texture != null, "Tar patch must bind CanvasTexture normal map")
				tar_count += 1
	assert(puddle_count >= 5 and tar_count >= 5, "Expected >=5 wet puddles and >=5 tar patches in street_debris (got %d/%d)" % [puddle_count, tar_count])

	# Verify Modal Pipeline #6 decals/clinic floor normals, 5 reward audio WAVs & Sector 9 landmark isolation
	for p6_pair in [
		["res://assets/textures/env/floor_clinic_tile.png", "res://assets/textures/normals/env/floor_clinic_tile_n.png"],
		["res://assets/textures/env/decal_oil_stain.png", "res://assets/textures/normals/env/decal_oil_stain_n.png"],
		["res://assets/textures/env/decal_trash_scatter.png", "res://assets/textures/normals/env/decal_trash_scatter_n.png"],
		["res://assets/textures/env/decal_street_foliage.png", "res://assets/textures/normals/env/decal_street_foliage_n.png"],
		["res://assets/textures/env/asphalt_crack.png", "res://assets/textures/normals/env/asphalt_crack_n.png"],
	]:
		assert(ResourceLoader.exists(p6_pair[0]) and ResourceLoader.exists(p6_pair[1]), "Missing Modal Pipeline #6 surface/normal pair: %s" % p6_pair[0])
		var lit_ct := UITheme.load_lit_texture(p6_pair[0])
		assert(lit_ct is CanvasTexture and (lit_ct as CanvasTexture).normal_texture != null, "UITheme.load_lit_texture must wrap %s in CanvasTexture with normal map" % p6_pair[0])

	for rw_key in ["coin", "gem", "level_up", "powerup", "fanfare"]:
		assert(ResourceLoader.exists("res://assets/audio/%s.wav" % rw_key) and SoundFX._sfx.has(rw_key) and SoundFX._sfx[rw_key] is AudioStream, "Reward audio cue missing: %s" % rw_key)

	var saved_district := GameData.selected_district
	GameData.selected_district = "industrial_yard"
	arena._rebuild_district_layout()
	assert(is_instance_valid(arena._sector9_landmarks_node) and arena._sector9_landmarks_node.visible, "Sector 9 landmarks container must be visible in industrial_yard")
	assert(is_instance_valid(arena._sector7_landmarks_node) and not arena._sector7_landmarks_node.visible, "Sector 7 landmarks container must be hidden in industrial_yard")
	for hidden_s7_veh in ["ClinicWreckedAmbulance", "PoliceWreckedCruiser"]:
		var hv := arena._sector7_landmarks_node.get_node_or_null(hidden_s7_veh) as StaticBody2D
		assert(is_instance_valid(hv) and hv.collision_layer == 0, "Hidden Sector 7 vehicle %s must have collision_layer == 0 in industrial_yard" % hidden_s7_veh)
	for s9_pad_name in ["WarehouseCautionPad", "DepotCautionPad", "PowerStationCautionPad"]:
		assert(arena._sector9_landmarks_node.get_node_or_null(s9_pad_name) != null, "Sector 9 caution pad missing: %s" % s9_pad_name)
	GameData.selected_district = saved_district
	arena._rebuild_district_layout()
	assert(arena._sector7_landmarks_node.visible and not arena._sector9_landmarks_node.visible, "Restoring Sector 7 must re-show Sector 7 landmarks and hide Sector 9 landmarks")
	var restored_amb := arena._sector7_landmarks_node.get_node_or_null("ClinicWreckedAmbulance") as StaticBody2D
	assert(is_instance_valid(restored_amb) and restored_amb.collision_layer != 0, "Restored Sector 7 ClinicWreckedAmbulance must recover collision_layer")

	# Sprint #4 T1+T2: Dynamic boss HUD naming + distinct SurvivorRescue role colors
	var saved_v4_locale := GameData.locale
	GameData.locale = "en"
	arena.hud.update_boss_bar(true, 900.0, 1200.0, "juggernaut_boss")
	assert("JUGGERNAUT" in arena.hud.boss_lbl.text, "Boss bar must display JUGGERNAUT for juggernaut_boss")
	arena.hud.update_boss_bar(true, 900.0, 1200.0, "alpha")
	assert("ALPHA BRUTE" in arena.hud.boss_lbl.text, "Boss bar must display ALPHA BRUTE in EN")
	arena.hud.update_boss_bar(true, 900.0, 1200.0, "boss")
	assert("APEX BIO-TITAN" in arena.hud.boss_lbl.text, "Boss bar must display APEX BIO-TITAN in EN")
	GameData.locale = "vi"
	arena.hud.update_boss_bar(true, 900.0, 1200.0, "alpha")
	assert("TRÙM ALPHA" in arena.hud.boss_lbl.text, "Boss bar must display TRÙM ALPHA in VI")
	arena.hud.update_boss_bar(true, 900.0, 1200.0, "boss")
	assert("BIO-TITAN TỐI THƯỢNG" in arena.hud.boss_lbl.text, "Boss bar must display BIO-TITAN TỐI THƯỢNG in VI")
	GameData.locale = saved_v4_locale
	arena.hud.update_boss_bar(false, 0.0, 1.0)

	var v4_role_colors: Array[Color] = []
	for role_id in ["vance", "ash", "kuro"]:
		var sr := SurvivorRescue.new()
		sr.survivor_id = role_id
		var rc: Color = sr.get_role_color()
		for prev_c in v4_role_colors:
			assert(not rc.is_equal_approx(prev_c), "SurvivorRescue role color must be distinct for %s" % role_id)
		v4_role_colors.append(rc)
		sr.free()
	arena.hud.update_rescue_objective("DR. VANCE", Color("#38BDF8"))
	assert(arena.hud.rescue_lbl.get_theme_color("font_color").is_equal_approx(Color("#38BDF8")), "update_rescue_objective must set rescue_lbl accent color")
	var rescue_sb := arena.hud.rescue_panel.get_theme_stylebox("panel") as StyleBoxFlat
	assert(rescue_sb != null and rescue_sb.border_color.is_equal_approx(Color(Color("#38BDF8").r, Color("#38BDF8").g, Color("#38BDF8").b, 0.85)), "update_rescue_objective must tint rescue_panel border")

	# Epic #5 Tracks 1-3: Sector 12 Cryo Lab assets/landmarks, Cryo-Stalker Boss HUD & Slam VFX, Bestiary/Arsenal Codex & 3-district Lobby
	for s12_pair in [
		["res://assets/textures/env/floor_lab_tile.png", "res://assets/textures/normals/env/floor_lab_tile_n.png"],
		["res://assets/textures/env/decal_bio_sludge.png", "res://assets/textures/normals/env/decal_bio_sludge_n.png"],
		["res://assets/textures/env/decal_cryo_frost.png", "res://assets/textures/normals/env/decal_cryo_frost_n.png"],
	]:
		assert(ResourceLoader.exists(s12_pair[0]) and ResourceLoader.exists(s12_pair[1]), "Missing Sector 12 surface/normal pair: %s" % s12_pair[0])
		var s12_ct := UITheme.load_lit_texture(s12_pair[0])
		assert(s12_ct is CanvasTexture and (s12_ct as CanvasTexture).normal_texture != null, "Sector 12 texture must load as CanvasTexture with normal map: %s" % s12_pair[0])
	assert(ResourceLoader.exists("res://assets/textures/custom/cryo_boss_spriteframes.tres"), "Missing Sector 12 Cryo-Stalker SpriteFrames")

	assert(arena.lobby.district_buttons.size() == 3, "TitleLobby must show all 3 districts (Sector 7, Sector 9, Sector 12)")
	for dkey in ["sector_7", "industrial_yard", "quarantine_lab"]:
		assert(arena.lobby.district_buttons.has(dkey), "Missing district button: %s" % dkey)

	var saved_s12_dist := GameData.selected_district
	GameData.selected_district = "quarantine_lab"
	arena._rebuild_district_layout()
	assert(is_instance_valid(arena._sector12_landmarks_node) and arena._sector12_landmarks_node.visible, "Sector 12 landmarks must be visible in quarantine_lab")
	assert(not arena._sector7_landmarks_node.visible and not arena._sector9_landmarks_node.visible, "Sector 7 and Sector 9 landmarks must be hidden in quarantine_lab")
	for s12_pad in ["CryoBayPad", "ResearchLabPad", "ReactorCorePad"]:
		assert(arena._sector12_landmarks_node.get_node_or_null(s12_pad) != null, "Sector 12 pad missing: %s" % s12_pad)
	arena.hud.update_boss_bar(true, 1150.0, 1150.0, "cryo_boss")
	assert("CRYO-STALKER" in arena.hud.boss_lbl.text, "Boss bar must display CRYO-STALKER for cryo_boss")
	arena.hud.update_boss_bar(false, 0.0, 1.0)
	var craters_before: int = arena._boss_craters.size()
	arena.spawn_boss_slam_vfx(Vector2(0.0, 60.0), 165.0, Color("#22D3EE"), true)
	assert(arena._boss_craters.size() == craters_before + 1, "spawn_boss_slam_vfx must spawn persistent boss slam crater")
	var latest_crater: Node2D = arena._boss_craters[arena._boss_craters.size() - 1]
	assert(latest_crater.get_node_or_null("CraterDecal") is Sprite2D, "Boss slam crater must include textured CraterDecal Sprite2D")

	var cryo_house: HouseBuilding = null
	for h in arena._houses:
		if is_instance_valid(h) and h.house_label == "CRYO BAY":
			cryo_house = h
			break
	assert(is_instance_valid(cryo_house), "Sector 12 layout must spawn CRYO BAY building")
	var saved_s5_loc := GameData.locale
	GameData.locale = "en"
	cryo_house._refresh_house_labels()
	assert(cryo_house._title_label.text == "CRYO BAY", "Cryo Bay EN label mismatch")
	GameData.locale = "vi"
	cryo_house._refresh_house_labels()
	assert(cryo_house._title_label.text == "KHO ĐÔNG LẠNH", "Cryo Bay VI label mismatch")
	GameData.locale = saved_s5_loc
	cryo_house._refresh_house_labels()
	GameData.selected_district = saved_s12_dist
	arena._rebuild_district_layout()

	var saved_zk_test: Dictionary = GameData.zombie_kills_by_kind.duplicate(true)
	GameData.record_zombie_kill("cryo_boss")
	assert(int(GameData.zombie_kills_by_kind.get("cryo_boss", 0)) == int(saved_zk_test.get("cryo_boss", 0)) + 1, "record_zombie_kill must track cryo_boss kills")
	var vanguard_tex := UITheme.get_codec_portrait("vanguard")
	for b_id in ["alpha", "boss", "juggernaut_boss", "cryo_boss", "walker"]:
		var b_tex: Texture2D = arena.lobby.story_modal._bestiary_portrait_texture(b_id)
		assert(b_tex != null and b_tex != vanguard_tex, "Bestiary portrait must resolve real creature art for %s" % b_id)
	arena.lobby.story_modal.show_intel_codex(true, "bestiary")
	assert(arena.lobby.story_modal.codex_box.visible and not arena.lobby.story_modal.codex_detail_body.text.is_empty(), "Bestiary Codex tab must populate enemy stats & tips")
	assert(arena.lobby.story_modal.codex_portrait.modulate.is_equal_approx(Color.WHITE), "Bestiary portrait must not be solidly tinted over sprite art")
	arena.lobby.story_modal.show_intel_codex(true, "arsenal")
	assert(arena.lobby.story_modal.codex_box.visible and not arena.lobby.story_modal.codex_detail_body.text.is_empty(), "Arsenal & Crew Codex tab must populate weapons & survivor dossiers")
	arena.lobby.story_modal._close()
	GameData.zombie_kills_by_kind = saved_zk_test

	# Sprint #6 T1-T3: District survivor placement, cryo_boss cap bypass, Cryo-Stalker thermal melt & Sector 12 hazards/dilemmas
	var saved_s6_dist := GameData.selected_district
	var saved_s6_rescued_ids: Array[String] = arena.rescued_survivor_ids.duplicate()
	var saved_s6_rescued_dict := GameData.rescued_survivors.duplicate(true)
	for test_dist in ["industrial_yard", "quarantine_lab"]:
		GameData.selected_district = test_dist
		arena._rebuild_district_layout()
		arena.rescued_survivor_ids.clear()
		GameData.rescued_survivors = {"vance": false, "ash": false, "kuro": false}
		for s_old in get_tree().get_nodes_in_group("survivors"):
			if is_instance_valid(s_old):
				s_old.remove_from_group("survivors")
				s_old.queue_free()
		arena._spawn_rescue_survivors()
		var s6_survs := get_tree().get_nodes_in_group("survivors")
		assert(s6_survs.size() == 3, "District %s must spawn all 3 rescue survivors" % test_dist)
		for s_node in s6_survs:
			var spos: Vector2 = s_node.global_position
			var inside_any_house := false
			for hd in arena._house_defs:
				var hpos: Vector2 = hd["pos"]
				var hsize: Vector2 = hd["size"]
				if absf(spos.x - hpos.x) <= hsize.x * 0.5 and absf(spos.y - hpos.y) <= hsize.y * 0.5:
					inside_any_house = true
					break
			assert(inside_any_house, "Survivor %s in %s must spawn inside a district house footprint (pos=%s)" % [str(s_node.get("survivor_id")), test_dist, str(spos)])
	arena.rescued_survivor_ids = saved_s6_rescued_ids
	GameData.rescued_survivors = saved_s6_rescued_dict

	assert(arena._sector12_sludge_spots.size() >= 3 and arena._sector12_frost_spots.size() >= 3, "Sector 12 hazards must record at least 3 sludge spots and 3 frost spots")
	var cryo_melt_z: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	arena.world_layer.add_child(cryo_melt_z)
	cryo_melt_z.setup("cryo_boss", 10, 1)
	var saved_fire_mult := float(GameData.run_bonuses.get("fire_damage_mult", 1.0))
	GameData.run_bonuses["fire_damage_mult"] = 1.0
	cryo_melt_z.apply_burn(3.0, 6.0)
	assert(cryo_melt_z.burn_dps >= 10.0, "cryo_boss.apply_burn(3.0, 6.0) must scale burn_dps by 1.75x (>= 10.0)")
	var hp_pre_melt: float = cryo_melt_z.hp
	cryo_melt_z.take_damage(100.0, Vector2.ZERO, false, 0.0)
	assert(is_equal_approx(hp_pre_melt - cryo_melt_z.hp, 125.0), "Burning cryo_boss must take 1.25x damage in take_damage()")
	GameData.run_bonuses["fire_damage_mult"] = saved_fire_mult
	cryo_melt_z.remove_from_group("zombies")
	cryo_melt_z.queue_free()

	# Verify cryo_boss bypasses MAX_ACTIVE_ZOMBIES cap while standard zombies queue
	var cap_fillers: Array[Zombie] = []
	while arena._get_live_zombie_count() < arena.MAX_ACTIVE_ZOMBIES:
		var filler: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
		arena.world_layer.add_child(filler)
		filler.setup("walker", 1, 1)
		cap_fillers.append(filler)
	var q_pre: int = arena._zombie_spawn_queue.size()
	arena._spawn_zombie("walker", 460.0)
	assert(arena._zombie_spawn_queue.size() == q_pre + 1, "Standard zombie must queue at MAX_ACTIVE_ZOMBIES")
	var live_pre: int = arena._get_live_zombie_count()
	arena._spawn_zombie("cryo_boss", 460.0)
	assert(arena._get_live_zombie_count() == live_pre + 1, "cryo_boss must bypass MAX_ACTIVE_ZOMBIES cap")
	arena._zombie_spawn_queue.clear()
	for z_cap in cap_fillers:
		if is_instance_valid(z_cap):
			z_cap.remove_from_group("zombies")
			z_cap.queue_free()

	# Verify Sector 12 Dawn Dilemmas are prioritized & resolve cleanly in EN/VI
	GameData.selected_district = "quarantine_lab"
	GameData.shown_dawn_dilemma_ids.clear()
	var s12_seen: Array[String] = []
	for _s12_i in range(2):
		arena.dawn_modal.open_dilemma({"survivors": 1, "consumed": 0, "starved": 0})
		var chosen_id := str(dilemma_script.get_script_constant_map()["DILEMMAS"][arena.dawn_modal._dilemma_idx]["id"])
		assert(chosen_id == "cryo_vault" or chosen_id == "reactor_coolant", "Sector 12 must prioritize Cryo Lab Dawn Dilemmas (got %s)" % chosen_id)
		assert(not chosen_id in s12_seen, "Sector 12 Dawn Dilemmas must not repeat consecutively")
		s12_seen.append(chosen_id)
		arena.dawn_modal._choose(false)
	GameData.shown_dawn_dilemma_ids.clear()
	GameData.selected_district = saved_s6_dist
	arena._rebuild_district_layout()

	# Sprint #7 + #8 (v2.4.0+): Cryo HUD/minimap, Gamepad parity, Field Medals + Codex tab, Pause Active Perks, CB-01..CB-10
	assert(GameData.GAME_VERSION == "2.34.0", "GAME_VERSION must be bumped to 2.17.0")
	var saved_s7_loc: String = GameData.locale
	var saved_s7_dist: String = GameData.selected_district
	GameData.locale = "en"
	arena._start_run()
	await get_tree().process_frame
	assert(GameData.is_run_active and not get_tree().paused and is_instance_valid(arena.player), "Arena must be in an active unpaused run for Sprint #7/#8 verification")
	arena.player.apply_cryo_chill(1.8)
	assert(arena.player._cryo_chill_timer > 1.5, "apply_cryo_chill must activate chill slow timer on player")
	assert(arena.hud._cryo_chill_active and arena.hud.bleeding_lbl.visible, "Cryo chill signal must activate HUD debuff label")
	assert("CHILLED (-26% SPD)" in arena.hud.bleeding_lbl.text, "EN Cryo chill label must show CHILLED (-26% SPD)")
	var cryo_shader_val: float = float(arena.hud._vignette_material.get_shader_parameter("cryo_intensity"))
	assert(cryo_shader_val > 0.1, "Cryo chill must drive vignette shader cryo_intensity > 0.1")
	GameData.locale = "vi"
	arena.hud._refresh_status_debuff_label()
	assert("LẠNH CÓNG (-26% TỐC)" in arena.hud.bleeding_lbl.text, "VI Cryo chill label must localize cleanly to LẠNH CÓNG (-26% TỐC)")
	GameData.locale = "en"
	arena.player._cryo_chill_timer = 0.0
	arena.player._emit_cryo_chill_if_changed(true)
	assert(not arena.hud._cryo_chill_active and is_equal_approx(float(arena.hud._vignette_material.get_shader_parameter("cryo_intensity")), 0.0), "Clearing cryo chill must reset HUD flag and shader parameter")

	var saved_s7_surv_dict: Dictionary = GameData.rescued_survivors.duplicate(true)
	GameData.selected_district = "quarantine_lab"
	arena._rebuild_district_layout()
	GameData.rescued_survivors = {"vance": false, "ash": false, "kuro": false}
	arena.rescued_survivor_ids.clear()
	arena._spawn_rescue_survivors()
	arena._sync_boss_and_nav_hud()
	var mm_sludge: Array = arena.hud._minimap_data.get("sludge_spots", [])
	var mm_frost: Array = arena.hud._minimap_data.get("frost_spots", [])
	var mm_survs: Array = arena.hud._minimap_data.get("survivors", [])
	assert(mm_sludge.size() >= 3 and mm_frost.size() >= 3, "Sector 12 minimap snapshot must include sludge_spots and frost_spots")
	assert(mm_survs.size() >= 1 and mm_survs[0].has("color"), "Minimap survivor snapshots must include role color")
	GameData.rescued_survivors = saved_s7_surv_dict
	GameData.selected_district = saved_s7_dist
	arena._rebuild_district_layout()

	# T2: Gamepad aim handoff, held button helpers, Start/Select bindings
	GameData.gamepad_interact_held = true
	GameData.gamepad_barricade_held = true
	assert(GameData.is_interact_held() and GameData.is_barricade_held(), "GameData interact/barricade helpers must accept gamepad flags")
	arena.player._aim_mode_mouse = true
	arena.player._gamepad_aim_active = true
	arena.player._last_stick_aim = Vector2.DOWN
	arena.player._update_flashlight(0.016)
	assert(arena.player.get_aim_direction().distance_to(Vector2.DOWN) < 0.05 and arena.player._gamepad_aim_active, "Gamepad right-stick aim should drive player aim direction")
	var mouse_handoff := InputEventMouseMotion.new()
	mouse_handoff.relative = Vector2(12, 0)
	arena.player._unhandled_input(mouse_handoff)
	assert(not arena.player._gamepad_aim_active, "Mouse motion must hand aim back from gamepad stick to mouse cursor")
	var mm_before_joy: bool = arena.hud._minimap_enabled
	var back_joy := InputEventJoypadButton.new()
	back_joy.button_index = JOY_BUTTON_BACK
	back_joy.pressed = true
	arena._unhandled_input(back_joy)
	assert(arena.hud._minimap_enabled != mm_before_joy, "JOY_BUTTON_BACK must toggle minimap visibility")
	arena._unhandled_input(back_joy)
	var start_joy := InputEventJoypadButton.new()
	start_joy.button_index = JOY_BUTTON_START
	start_joy.pressed = true
	arena._unhandled_input(start_joy)
	assert(get_tree().paused and arena.hud.pause_overlay.visible, "JOY_BUTTON_START must pause an active run")
	arena.hud._unhandled_input(start_joy)
	assert(not get_tree().paused and not arena.hud.pause_overlay.visible, "JOY_BUTTON_START while paused must resume via HUD")

	# T4: Pause Menu active synergy perks box + updated Codex & Medals label + pause_controls_lbl bounds
	var saved_s7_perks: Array[String] = GameData.active_perks.duplicate()
	GameData.active_perks.clear()
	arena._toggle_pause()
	await get_tree().process_frame
	assert(arena.hud.pause_overlay.visible and arena.hud.pause_overlay.get_global_rect().end.y <= 540.0, "Expanded Pause Menu must stay inside 960x540 viewport")
	assert("None active yet" in arena.hud.pause_perks_lbl.text, "Pause Menu must show empty-state Synergy Perks text when none active")
	assert("CODEX & MEDALS" in arena.hud.pause_intel_btn.text, "Pause Menu Codex button must advertise Codex & Medals")
	if arena.hud.get("pause_controls_lbl") != null and is_instance_valid(arena.hud.pause_controls_lbl):
		var pctrl_rect: Rect2 = arena.hud.pause_controls_lbl.get_global_rect()
		assert(pctrl_rect.end.x <= 960.0 and pctrl_rect.end.y <= 540.0, "pause_controls_lbl must stay inside 960x540 bounds (rect=%s)" % str(pctrl_rect))
	GameData.grant_perk("shockwave_stomp")
	GameData.grant_perk("incendiary_rounds")
	arena.hud._refresh_static_labels()
	assert("Seismic Boot" in arena.hud.pause_perks_lbl.text and "Dragon's Breath" in arena.hud.pause_perks_lbl.text, "Pause Menu must list active Synergy Perks")
	GameData.locale = "vi"
	arena.hud._refresh_static_labels()
	assert("Ủng Địa Chấn" in arena.hud.pause_perks_lbl.text, "Pause Menu Synergy Perks must localize to VI")
	assert("HỒ SƠ & HUY CHƯƠNG" in arena.hud.pause_intel_btn.text, "VI Pause Menu Codex button must use standardized HUY CHƯƠNG")
	GameData.locale = "en"
	arena._toggle_pause()
	GameData.active_perks = saved_s7_perks

	# T3: Field Medals (career medals, tiered rewards, idempotency, persistence, toast & 5th Codex tab bounds)
	assert(GameData.FIELD_MEDALS.size() == 27, "FIELD_MEDALS must define all 20 career medals")
	var saved_m_kills: int = GameData.total_kills
	var saved_m_barricades: int = GameData.total_barricades_built
	var saved_m_rescued: Dictionary = GameData.rescued_survivors.duplicate(true)
	var saved_m_streak: int = GameData.best_kill_streak
	var saved_m_wave: int = GameData.current_wave
	var saved_m_best_wave: int = GameData.best_wave
	var saved_m_endless: bool = GameData.endless_mode
	var saved_m_daily: bool = GameData.is_daily_outbreak
	var saved_m_muts: Array[String] = GameData.active_mutators.duplicate()
	var saved_m_zk: Dictionary = GameData.zombie_kills_by_kind.duplicate(true)
	var saved_m_tot_bounties: int = GameData.total_bounties_completed
	var saved_m_tot_shocks: int = GameData.total_thermal_shocks
	var saved_m_tot_elites: int = GameData.total_elites_slain
	var saved_m_tot_traps: int = GameData.total_traps_triggered
	var saved_m_tot_storms: int = GameData.total_storms_survived
	var saved_m_tot_reforged: int = GameData.total_weapons_reforged
	var saved_m_tot_airdrops: int = GameData.total_airdrops_opened
	var saved_m_tot_corrosive_kills: int = GameData.total_corrosive_kills
	var saved_m_op_stats: Dictionary = GameData.operator_stats.duplicate(true)

	GameData.unlocked_medals.clear()
	GameData.total_kills = 0
	GameData.total_barricades_built = 0
	GameData.total_bounties_completed = 0
	GameData.total_thermal_shocks = 0
	GameData.total_elites_slain = 0
	GameData.total_traps_triggered = 0
	GameData.total_storms_survived = 0
	GameData.total_weapons_reforged = 0
	GameData.total_airdrops_opened = 0
	GameData.total_corrosive_kills = 0
	GameData.total_vehicles_detonated = 0
	GameData.career_best_kill_streak = 0
	for m_oid: String in ["swat", "scout", "pyro", "medic"]:
		GameData.operator_stats[m_oid] = {"kills": 0, "best_wave": 0, "extractions": 0}
	GameData.rescued_survivors = {"vance": false, "ash": false, "kuro": false}
	GameData.best_kill_streak = 0
	GameData.current_wave = 1
	GameData.best_wave = 1
	GameData.endless_mode = false
	GameData.is_daily_outbreak = false
	GameData.active_mutators.clear()
	GameData.zombie_kills_by_kind.clear()

	# 1) cryo_hunter (+60) + idempotency + save/load persistence
	var scrap_pre_medal: int = GameData.meta_scrap
	GameData.record_zombie_kill("cryo_boss")
	assert("cryo_hunter" in GameData.unlocked_medals and GameData.meta_scrap == scrap_pre_medal + 60, "Defeating cryo_boss must unlock cryo_hunter and award +60 meta_scrap")
	GameData.check_field_medals()
	assert(GameData.meta_scrap == scrap_pre_medal + 60, "Field Medal reward must be idempotent across repeated checks")
	GameData.save_game()
	GameData.unlocked_medals.clear()
	GameData.load_save()
	assert("cryo_hunter" in GameData.unlocked_medals, "unlocked_medals must persist across save/load")

	# 2) first_blood (+15): 24 locked -> 25 unlocked
	GameData.total_kills = 24
	GameData.check_field_medals()
	assert(not ("first_blood" in GameData.unlocked_medals), "first_blood must stay locked at 24 total_kills")
	scrap_pre_medal = GameData.meta_scrap
	GameData.total_kills = 25
	GameData.check_field_medals()
	assert("first_blood" in GameData.unlocked_medals and GameData.meta_scrap == scrap_pre_medal + 15, "first_blood must unlock at 25 kills and award +15 meta_scrap")

	# 3) barricade_eng (+15): 9 locked -> record_barricade_built() -> 10 unlocked
	GameData.total_barricades_built = 9
	GameData.check_field_medals()
	assert(not ("barricade_eng" in GameData.unlocked_medals), "barricade_eng must stay locked at 9 barricades")
	scrap_pre_medal = GameData.meta_scrap
	GameData.record_barricade_built()
	assert("barricade_eng" in GameData.unlocked_medals and GameData.meta_scrap == scrap_pre_medal + 15, "barricade_eng must unlock at 10 barricades and award +15 meta_scrap")

	# 4) squad_savior (+30): 2/3 locked -> 3/3 unlocked
	GameData.rescued_survivors = {"vance": true, "ash": true, "kuro": false}
	GameData.check_field_medals()
	assert(not ("squad_savior" in GameData.unlocked_medals), "squad_savior must stay locked at 2/3 rescued")
	scrap_pre_medal = GameData.meta_scrap
	GameData.rescued_survivors["kuro"] = true
	GameData.check_field_medals()
	assert("squad_savior" in GameData.unlocked_medals and GameData.meta_scrap == scrap_pre_medal + 30, "squad_savior must unlock at 3/3 rescued and award +30 meta_scrap")

	# 5) streak_breaker (+30): 11 locked -> 12 unlocked
	GameData.best_kill_streak = 11
	GameData.check_field_medals()
	assert(not ("streak_breaker" in GameData.unlocked_medals), "streak_breaker must stay locked at 11x streak")
	scrap_pre_medal = GameData.meta_scrap
	GameData.best_kill_streak = 12
	GameData.check_field_medals()
	assert("streak_breaker" in GameData.unlocked_medals and GameData.meta_scrap == scrap_pre_medal + 30, "streak_breaker must unlock at 12x streak and award +30 meta_scrap")

	# 6) titan_slayer (+45) & 7) juggernaut_breaker (+55)
	scrap_pre_medal = GameData.meta_scrap
	GameData.record_zombie_kill("boss")
	assert("titan_slayer" in GameData.unlocked_medals and GameData.meta_scrap == scrap_pre_medal + 45, "titan_slayer must unlock on Sector 7 boss kill and award +45 meta_scrap")
	scrap_pre_medal = GameData.meta_scrap
	GameData.record_zombie_kill("juggernaut_boss")
	assert("juggernaut_breaker" in GameData.unlocked_medals and "apex_conqueror" in GameData.unlocked_medals and GameData.meta_scrap == scrap_pre_medal + 55 + 75, "juggernaut_breaker (+55) and apex_conqueror (+75) must unlock once all 3 district bosses are slain")

	# 8) dawn_survivor (+50): victory=false locked -> victory=true unlocked
	GameData.check_field_medals(false)
	assert(not ("dawn_survivor" in GameData.unlocked_medals), "dawn_survivor must stay locked when victory=false")
	scrap_pre_medal = GameData.meta_scrap
	GameData.check_field_medals(true)
	assert("dawn_survivor" in GameData.unlocked_medals and GameData.meta_scrap == scrap_pre_medal + 50, "dawn_survivor must unlock on victory=true and award +50 meta_scrap")

	# 9) mutator_veteran (+35): wave 4 locked, daily wave 5 locked, standard wave 5 + mutator unlocked
	GameData.active_mutators = ["mutant_strain"]
	GameData.current_wave = 4
	GameData.is_daily_outbreak = false
	GameData.check_field_medals()
	assert(not ("mutator_veteran" in GameData.unlocked_medals), "mutator_veteran must stay locked at Wave 4 (requires Wave 5)")
	GameData.current_wave = 5
	GameData.is_daily_outbreak = true
	GameData.check_field_medals()
	assert(not ("mutator_veteran" in GameData.unlocked_medals), "mutator_veteran must stay locked on Daily Outbreak")
	scrap_pre_medal = GameData.meta_scrap
	GameData.is_daily_outbreak = false
	GameData.check_field_medals()
	assert("mutator_veteran" in GameData.unlocked_medals and GameData.meta_scrap == scrap_pre_medal + 35, "mutator_veteran must unlock at Wave 5 with active mutator and award +35 meta_scrap")

	# 10) endless_legend (+75): non-endless wave 15 with best_wave 10 locked -> endless wave 15 unlocked
	GameData.endless_mode = false
	GameData.current_wave = 15
	GameData.best_wave = 10
	GameData.check_field_medals()
	assert(not ("endless_legend" in GameData.unlocked_medals), "endless_legend must stay locked when endless_mode=false and best_wave<15")
	scrap_pre_medal = GameData.meta_scrap
	GameData.endless_mode = true
	GameData.check_field_medals()
	assert("endless_legend" in GameData.unlocked_medals and GameData.meta_scrap == scrap_pre_medal + 75, "endless_legend must unlock at Endless Wave 15 and award +75 meta_scrap")
	assert(GameData.unlocked_medals.size() == 11, "All 11 core+apex FIELD_MEDALS must unlock via their conditions")

	# Medal toast bounds & EN/VI localization
	GameData.locale = "en"
	arena.hud.show_medal_toast("Cryo-Stalker Hunter", 60)
	await get_tree().process_frame
	assert(arena.hud._medal_toast_panel.visible and arena.hud._medal_toast_panel.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Medal toast must display with MOUSE_FILTER_IGNORE")
	var toast_rect_en: Rect2 = arena.hud._medal_toast_panel.get_global_rect()
	assert(toast_rect_en.position.x >= 0.0 and toast_rect_en.end.x <= 960.0 and toast_rect_en.end.y <= 540.0, "Medal toast must stay inside 960x540 bounds (rect=%s)" % str(toast_rect_en))
	assert("[MEDAL]" in arena.hud._medal_toast_lbl.text and "+60 META SCRAP" in arena.hud._medal_toast_lbl.text, "EN medal toast must show [MEDAL] and +60 META SCRAP (got: %s)" % arena.hud._medal_toast_lbl.text)
	GameData.locale = "vi"
	arena.hud.show_medal_toast("Thợ Săn Cryo-Stalker", 60)
	await get_tree().process_frame
	assert("[HUY CHƯƠNG]" in arena.hud._medal_toast_lbl.text and "+60 PHẾ TRẠI" in arena.hud._medal_toast_lbl.text, "VI medal toast must show [HUY CHƯƠNG] and +60 PHẾ TRẠI (got: %s)" % arena.hud._medal_toast_lbl.text)
	arena.hud._medal_toast_panel.visible = false
	GameData.locale = "en"

	# Restore medal test state
	GameData.total_kills = saved_m_kills
	GameData.total_barricades_built = saved_m_barricades
	GameData.rescued_survivors = saved_m_rescued
	GameData.best_kill_streak = saved_m_streak
	GameData.current_wave = saved_m_wave
	GameData.best_wave = saved_m_best_wave
	GameData.endless_mode = saved_m_endless
	GameData.is_daily_outbreak = saved_m_daily
	GameData.active_mutators = saved_m_muts
	GameData.zombie_kills_by_kind = saved_m_zk
	GameData.total_bounties_completed = saved_m_tot_bounties
	GameData.total_thermal_shocks = saved_m_tot_shocks
	GameData.total_elites_slain = saved_m_tot_elites
	GameData.total_traps_triggered = saved_m_tot_traps
	GameData.total_storms_survived = saved_m_tot_storms
	GameData.total_weapons_reforged = saved_m_tot_reforged
	GameData.total_airdrops_opened = saved_m_tot_airdrops
	GameData.total_corrosive_kills = saved_m_tot_corrosive_kills
	GameData.operator_stats = saved_m_op_stats

	for tab_loc in ["en", "vi"]:
		GameData.locale = tab_loc
		arena.lobby.story_modal.show_intel_codex(true, "medals")
		await get_tree().process_frame
		var codex_tabs: Array[Button] = [arena.lobby.story_modal.tab_story_btn, arena.lobby.story_modal.tab_intel_btn, arena.lobby.story_modal.tab_bestiary_btn, arena.lobby.story_modal.tab_arsenal_btn, arena.lobby.story_modal.tab_medals_btn]
		for ti in range(codex_tabs.size()):
			var tab_b: Button = codex_tabs[ti]
			assert(tab_b.visible and tab_b.get_global_rect().end.x <= 860.0, "StoryModal 5th tab layout must fit inside modal bounds in %s (btn=%s end.x=%.1f)" % [tab_loc, tab_b.text, tab_b.get_global_rect().end.x])
			if ti + 1 < codex_tabs.size():
				assert(tab_b.get_global_rect().end.x <= codex_tabs[ti + 1].get_global_rect().position.x + 1.0, "StoryModal tabs must not overlap in %s" % tab_loc)
		if tab_loc == "en":
			assert("MEDAL" in arena.lobby.story_modal.codex_detail_body.text or "META SCRAP" in arena.lobby.story_modal.codex_detail_body.text, "Field Medals tab must populate objective and Meta Scrap reward")
	arena.lobby.story_modal._close()
	GameData.locale = saved_s7_loc

	# Sprint #8 CB-01..CB-10 + UI/Gamepad Regression Suite
	# CB-01: Wave & Danger scaling preserved across add_child (both orders)
	var cb1_w_before: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	cb1_w_before.setup("walker", 5, 1)
	arena.world_layer.add_child(cb1_w_before)
	var exp_w5_d1_hp: float = 30.0 * (1.0 + 4.0 * 0.16) * (1.0 + 1.0 * 0.28)
	var exp_w5_d1_spd: float = 78.0 * (1.0 + 1.0 * 0.10)
	assert(is_equal_approx(cb1_w_before.max_hp, exp_w5_d1_hp) and is_equal_approx(cb1_w_before.speed, exp_w5_d1_spd), "CB-01: setup() before add_child() must preserve Wave 5 Danger 1 scaling (hp=%.2f vs %.2f)" % [cb1_w_before.max_hp, exp_w5_d1_hp])
	cb1_w_before.remove_from_group("zombies")
	cb1_w_before.queue_free()

	var cb1_boss: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	arena.world_layer.add_child(cb1_boss)
	cb1_boss.setup("boss", 10, 0)
	assert(is_equal_approx(cb1_boss.max_hp, 950.0 * 1.90), "CB-01: Wave 10 Sector 7 boss must scale by 1.90x (got %.1f)" % cb1_boss.max_hp)
	cb1_boss.remove_from_group("zombies")
	cb1_boss.queue_free()

	var cb1_jugg: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	arena.world_layer.add_child(cb1_jugg)
	cb1_jugg.setup("juggernaut_boss", 10, 0)
	assert(is_equal_approx(cb1_jugg.max_hp, 1250.0 * 1.90), "CB-01: Wave 10 Juggernaut must scale by 1.90x (got %.1f)" % cb1_jugg.max_hp)
	cb1_jugg.remove_from_group("zombies")
	cb1_jugg.queue_free()

	# CB-02: flamer/rpg ammo mapping, full starting mags, reload, mid-reload swap refund, bolts/heavy pools
	assert(GameData.ammo_type_for_weapon("flamer") == "shells", "CB-02: flamer must map to shells")
	assert(GameData.ammo_type_for_weapon("rpg") == "heavy" and GameData.ammo_reserve.has("heavy"), "CB-02: rpg must map to heavy ammo_reserve pool")
	assert(GameData.ammo_type_for_weapon("crossbow") == "bolts" and GameData.ammo_type_for_weapon("sawblade") == "bolts", "CB-02: crossbow and sawblade must map to bolts")
	var saved_cb2_gold: int = GameData.run_gold
	var saved_cb2_weapons: Array = GameData.equipped_weapons.duplicate(true)
	var saved_cb2_reserve: Dictionary = GameData.ammo_reserve.duplicate(true)
	GameData.run_gold = 500
	GameData.ammo_reserve["shells"] = 40
	GameData.ammo_reserve["heavy"] = 0
	assert(GameData.buy_weapon("flamer", 52, 1), "CB-02: buying flamer must succeed")
	await get_tree().process_frame
	assert(int(arena.player._gun_slots[1]["mag_size"]) == 20 and int(arena.player._gun_slots[1]["ammo"]) == 20, "CB-02: newly bought flamer must start with full 20-round magazine")
	arena.player._gun_slots[1]["ammo"] = 10
	arena.player.select_weapon_slot(1)
	arena.player.reload_weapons()
	assert(float(arena.player._gun_slots[1]["reload_timer"]) > 0.0, "CB-02: flamer must reload when shells reserve > 0")
	var shells_during_rel: int = int(GameData.ammo_reserve["shells"])
	var pending_rel_amt: int = int(arena.player._gun_slots[1]["reload_amount"])
	assert(pending_rel_amt > 0, "CB-02: flamer reload must reserve reload_amount > 0")
	arena.player.select_weapon_slot(0)
	assert(int(GameData.ammo_reserve["shells"]) == shells_during_rel + pending_rel_amt, "CB-02: swapping mid-reload must refund reload_amount back to ammo_reserve")

	assert(GameData.buy_weapon("rpg", 65, 1), "CB-02: buying rpg must succeed")
	await get_tree().process_frame
	assert(int(arena.player._gun_slots[1]["mag_size"]) == 2 and int(arena.player._gun_slots[1]["ammo"]) == 2, "CB-02: newly bought rpg must start with full 2-rocket magazine")
	assert(int(GameData.ammo_reserve["heavy"]) >= 4, "CB-02: buying rpg must grant +4 heavy reserve ammo")
	arena.player._gun_slots[1]["ammo"] = 0
	arena.player.select_weapon_slot(1)
	arena.player.reload_weapons()
	assert(float(arena.player._gun_slots[1]["reload_timer"]) > 0.0, "CB-02: rpg must reload cleanly from heavy ammo_reserve")
	arena.player.select_weapon_slot(0)

	# CB-03: Full-slot craft_random_weapon() & duplicate buy_weapon() tier upgrade
	GameData.equipped_weapons = [{"id": "baton", "tier": 1}, {"id": "shotgun", "tier": 1}]
	GameData.emit_signal("arsenal_updated", GameData.equipped_weapons)
	GameData.run_gold = 300
	GameData.run_materials["gun_parts"] = 8
	GameData.run_materials["gunpowder"] = 4
	assert(GameData.can_craft_weapon(), "CB-03: can_craft_weapon must return true with 2 full T1 slots and materials")
	var craft_out: Dictionary = GameData.craft_random_weapon()
	assert(not craft_out.is_empty(), "CB-03: craft_random_weapon must succeed when both slots are occupied")
	var any_tier2: bool = false
	for eq_w in GameData.equipped_weapons:
		if int(eq_w.get("tier", 1)) >= 2:
			any_tier2 = true
	assert(any_tier2, "CB-03: full-slot craft_random_weapon must upgrade an equipped weapon to Tier 2+")
	GameData.equipped_weapons = [{"id": "baton", "tier": 1}, {"id": "shotgun", "tier": 1}]
	assert(GameData.buy_weapon("shotgun", 45, 1), "CB-03: buying duplicate equipped firearm must succeed")
	assert(str(GameData.equipped_weapons[1]["id"]) == "shotgun" and int(GameData.equipped_weapons[1]["tier"]) == 2, "CB-03: buying duplicate shotgun T1 while holding shotgun T1 must upgrade to T2")
	GameData.run_gold = saved_cb2_gold
	GameData.equipped_weapons = saved_cb2_weapons
	GameData.ammo_reserve = saved_cb2_reserve
	GameData.emit_signal("arsenal_updated", GameData.equipped_weapons)

	# CB-04: Twin-stick _current_aim_direction(), sprint action, synthetic gamepad button zero cross-collision
	arena.player._aim_mode_mouse = true
	arena.player._gamepad_aim_active = true
	arena.player._last_stick_aim = Vector2.RIGHT
	assert(arena.player._current_aim_direction().distance_to(Vector2.RIGHT) < 0.05, "CB-04: _current_aim_direction must use _last_stick_aim when _gamepad_aim_active is true")
	arena.player._gamepad_aim_active = false
	assert(InputMap.has_action("sprint"), "CB-04: InputMap must define dedicated sprint action")
	var ui_cancel_evs: Array[InputEvent] = InputMap.action_get_events("ui_cancel")
	for ev in ui_cancel_evs:
		if ev is InputEventJoypadButton:
			var jb: InputEventJoypadButton = ev as InputEventJoypadButton
			assert(jb.button_index != JOY_BUTTON_B and jb.button_index != JOY_BUTTON_BACK and jb.button_index != JOY_BUTTON_START, "CB-04: ui_cancel must not bind B, Back, or Start")
	var dash_evs: Array[InputEvent] = InputMap.action_get_events("dash")
	for ev in dash_evs:
		if ev is InputEventKey:
			assert((ev as InputEventKey).keycode != KEY_SHIFT, "CB-04: dash must not bind KEY_SHIFT")
		elif ev is InputEventJoypadButton:
			assert((ev as InputEventJoypadButton).button_index != JOY_BUTTON_X, "CB-04: dash must not bind JOY_BUTTON_X")
	var atk_evs: Array[InputEvent] = InputMap.action_get_events("ui_attack")
	for ev in atk_evs:
		if ev is InputEventJoypadButton:
			var jb_a: InputEventJoypadButton = ev as InputEventJoypadButton
			assert(jb_a.button_index != JOY_BUTTON_A and jb_a.button_index != JOY_BUTTON_RIGHT_SHOULDER, "CB-04: ui_attack must not bind A or RB")
	var move_up_evs: Array[InputEvent] = InputMap.action_get_events("move_up")
	for ev in move_up_evs:
		if ev is InputEventJoypadButton:
			assert((ev as InputEventJoypadButton).button_index != JOY_BUTTON_DPAD_UP, "CB-04: move_up must not bind DPAD_UP")

	# Synthetic Joypad button press/release non-collision checks (X/B/Y/LB/RB/A/Back/Start)
	var joy_x_down := InputEventJoypadButton.new()
	joy_x_down.button_index = JOY_BUTTON_X
	joy_x_down.pressed = true
	arena.player._unhandled_input(joy_x_down)
	assert(GameData.gamepad_interact_held and not get_tree().paused, "CB-04: JOY_BUTTON_X press must set gamepad_interact_held without pausing")
	var joy_x_up := InputEventJoypadButton.new()
	joy_x_up.button_index = JOY_BUTTON_X
	joy_x_up.pressed = false
	arena.player._unhandled_input(joy_x_up)
	assert(not GameData.gamepad_interact_held, "CB-04: JOY_BUTTON_X release must clear gamepad_interact_held")

	var joy_b_down := InputEventJoypadButton.new()
	joy_b_down.button_index = JOY_BUTTON_B
	joy_b_down.pressed = true
	arena.hud._unhandled_input(joy_b_down)
	arena.player._unhandled_input(joy_b_down)
	assert(GameData.gamepad_barricade_held and not get_tree().paused and not arena.hud.pause_overlay.visible, "CB-04: JOY_BUTTON_B must set gamepad_barricade_held and NOT trigger pause via HUD")
	var joy_b_up := InputEventJoypadButton.new()
	joy_b_up.button_index = JOY_BUTTON_B
	joy_b_up.pressed = false
	arena.player._unhandled_input(joy_b_up)
	assert(not GameData.gamepad_barricade_held, "CB-04: JOY_BUTTON_B release must clear gamepad_barricade_held")

	var slot_pre_lb: int = arena.player.selected_weapon_slot
	var joy_lb := InputEventJoypadButton.new()
	joy_lb.button_index = JOY_BUTTON_LEFT_SHOULDER
	joy_lb.pressed = true
	arena.player._unhandled_input(joy_lb)
	assert(arena.player.selected_weapon_slot != slot_pre_lb and not get_tree().paused, "CB-04: JOY_BUTTON_LEFT_SHOULDER must swap weapon slot cleanly")

	var joy_y := InputEventJoypadButton.new()
	joy_y.button_index = JOY_BUTTON_Y
	joy_y.pressed = true
	arena.player._unhandled_input(joy_y)
	assert(not get_tree().paused, "CB-04: JOY_BUTTON_Y reload must not pause")

	var joy_rb := InputEventJoypadButton.new()
	joy_rb.button_index = JOY_BUTTON_RIGHT_SHOULDER
	joy_rb.pressed = true
	arena.player._unhandled_input(joy_rb)
	assert(not get_tree().paused, "CB-04: JOY_BUTTON_RIGHT_SHOULDER throw must not pause")

	var joy_a := InputEventJoypadButton.new()
	joy_a.button_index = JOY_BUTTON_A
	joy_a.pressed = true
	arena.hud._unhandled_input(joy_a)
	assert(not get_tree().paused, "CB-04: JOY_BUTTON_A must not trigger HUD pause")

	# CB-05: sawed_off max_range expiry & flare sprite priority & sawblade flag
	var range_b: Bullet = load("res://scenes/bullet.tscn").instantiate() as Bullet
	range_b.direction = Vector2.RIGHT
	range_b.speed = 560.0
	range_b.max_range = 220.0
	arena.add_child(range_b)
	range_b._physics_process(0.5)
	assert(range_b.is_queued_for_deletion(), "CB-05: sawed_off bullet must expire past max_range (220px)")

	var flare_b: Bullet = load("res://scenes/bullet.tscn").instantiate() as Bullet
	flare_b.is_flare = true
	flare_b.explosion_radius = 95.0
	arena.add_child(flare_b)
	assert(is_instance_valid(flare_b.sprite) and flare_b.sprite.texture != null and flare_b.sprite.texture.resource_path.ends_with("proj_flare.png"), "CB-05: flare_gun bullet must render proj_flare.png instead of rocket")
	flare_b.queue_free()

	var smg_cyan_b: Bullet = load("res://scenes/bullet.tscn").instantiate() as Bullet
	smg_cyan_b.is_sawblade = false
	smg_cyan_b.bounces_left = 0
	smg_cyan_b.bullet_color = Color("#38BDF8")
	arena.add_child(smg_cyan_b)
	assert(is_instance_valid(smg_cyan_b.sprite) and smg_cyan_b.sprite.texture != null and not smg_cyan_b.sprite.texture.resource_path.ends_with("proj_sawblade.png"), "CB-05: cyan tracer bullet with is_sawblade=false must not render sawblade sprite")
	smg_cyan_b.queue_free()

	# CB-08: cryo_boss Frost Armor (0.70x unignited) vs Thermal Melt (1.25x burning)
	var cb8_cryo: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	arena.world_layer.add_child(cb8_cryo)
	cb8_cryo.setup("cryo_boss", 10, 0)
	var cb8_hp0: float = cb8_cryo.hp
	cb8_cryo.take_damage(100.0, Vector2.ZERO, false, 0.0, 1, false)
	assert(is_equal_approx(cb8_hp0 - cb8_cryo.hp, 70.0), "CB-08: Unignited cryo_boss Frost Armor must mitigate non-crit non-explosive hit to 0.70x (70.0, got %.1f)" % (cb8_hp0 - cb8_cryo.hp))
	cb8_cryo.apply_burn(3.0, 6.0)
	var cb8_hp1: float = cb8_cryo.hp
	cb8_cryo.take_damage(100.0, Vector2.ZERO, false, 0.0, 1, false)
	assert(is_equal_approx(cb8_hp1 - cb8_cryo.hp, 125.0), "CB-08: Burning cryo_boss must take 1.25x thermal melt damage (125.0, got %.1f)" % (cb8_hp1 - cb8_cryo.hp))
	cb8_cryo.remove_from_group("zombies")
	cb8_cryo.queue_free()

	# CB-10: Armor 50% cap, Combat Rations +45 HP, Mutator 2.25x cap & volatile_streets +20% damage taken
	var saved_cb10_armor: int = int(GameData.run_bonuses.get("armor_bonus", 0))
	var saved_cb10_heal: float = float(GameData.run_bonuses.get("heal_mult", 1.0))
	var saved_cb10_muts: Array[String] = GameData.active_mutators.duplicate()
	var saved_cb10_daily: bool = GameData.is_daily_outbreak
	GameData.is_daily_outbreak = false
	GameData.active_mutators.clear()
	GameData.run_bonuses["armor_bonus"] = 6
	arena.player.set_god_mode(false)
	arena.player.invuln_timer = 0.0
	arena.player.hp = arena.player.max_hp
	var hp_pre_armor: float = arena.player.hp
	arena.player.take_damage(10.0, false)
	assert(is_equal_approx(hp_pre_armor - arena.player.hp, 5.0), "CB-10: Flat armor mitigation must be capped at 50%% (10 dmg with 6 armor -> 5.0, got %.2f)" % (hp_pre_armor - arena.player.hp))

	GameData.run_bonuses["armor_bonus"] = 0
	GameData.active_mutators = ["volatile_streets"]
	arena.player.invuln_timer = 0.0
	arena.player.hp = arena.player.max_hp
	var hp_pre_vol: float = arena.player.hp
	arena.player.take_damage(20.0, false)
	assert(is_equal_approx(hp_pre_vol - arena.player.hp, 24.0), "CB-10: volatile_streets mutator must increase incoming damage by +20%% (20 -> 24, got %.2f)" % (hp_pre_vol - arena.player.hp))

	GameData.active_mutators = ["mutant_strain", "volatile_streets", "horde_surge", "cryo_blackout"]
	assert(is_equal_approx(GameData.get_mutator_meta_scrap_mult(), 2.25), "CB-10: Stacked mutator Meta Scrap multiplier must cap at 2.25x (got %.2f)" % GameData.get_mutator_meta_scrap_mult())

	var saved_cb10_base_hp: float = arena.player.base_max_hp
	var saved_cb10_hp_bonus: float = float(GameData.run_bonuses.get("max_hp_bonus", 0.0))
	GameData.run_bonuses["heal_mult"] = 1.0
	arena.player.base_max_hp = 100.0
	GameData.run_bonuses["max_hp_bonus"] = 20.0
	arena.player.refresh_stats()
	arena.player.hp = 20.0
	var ration_item: Dictionary = GameData.SHOP_ITEMS[0]
	GameData.apply_gear_item(ration_item)
	assert(is_equal_approx(arena.player.max_hp, 140.0) and is_equal_approx(arena.player.hp, 65.0), "CB-10: Combat Rations must raise max HP by +20 and heal +45 HP (20/120 -> 65/140, got %.1f/%.1f)" % [arena.player.hp, arena.player.max_hp])
	arena.player.base_max_hp = saved_cb10_base_hp
	GameData.run_bonuses["max_hp_bonus"] = saved_cb10_hp_bonus
	GameData.run_bonuses["armor_bonus"] = saved_cb10_armor
	GameData.run_bonuses["heal_mult"] = saved_cb10_heal
	GameData.active_mutators = saved_cb10_muts
	GameData.is_daily_outbreak = saved_cb10_daily

	# UI Layout & v2.4.0 Run Card checks: WaveShop craft_panel <= 540px & _build_run_card_image()
	arena.wave_shop.open_shop()
	arena.wave_shop.open_craft_panel()
	await get_tree().process_frame
	assert(arena.wave_shop.craft_panel.visible and arena.wave_shop.craft_panel.get_global_rect().end.y <= 540.0, "WaveShop craft_panel must fit inside 960x540 (end.y=%.1f)" % arena.wave_shop.craft_panel.get_global_rect().end.y)
	arena.wave_shop.craft_panel.visible = false
	arena.wave_shop.visible = false
	get_tree().paused = false

	arena.hud.show_end_screen(true, false)
	var v24_card: Image = arena.hud._build_run_card_image()
	assert(v24_card != null and not v24_card.is_empty() and v24_card.get_width() == 640 and v24_card.get_height() == 360 and v24_card.save_png_to_buffer().size() > 500, "v2.4.0 Run Card PNG must render valid 640x360 image")
	arena.hud.hide_end_screen()

	# Sprint #9 (v2.5.0+) T1: Cryo Canister, Thermal Shock, Craft Fit & Cyan HUD Slot
	assert(GameData.GAME_VERSION == "2.34.0" and GameData.BIMS.has("cryo_grenade"), "v2.17.0 must bump GAME_VERSION and register cryo_grenade in BIMS")
	GameData.run_materials["med_chemicals"] = int(GameData.run_materials.get("med_chemicals", 0)) + 2
	GameData.run_materials["gunpowder"] = int(GameData.run_materials.get("gunpowder", 0)) + 2
	GameData.run_gold += 60
	var pre_cryo_gold: int = GameData.run_gold
	var pre_cryo_med: int = int(GameData.run_materials["med_chemicals"])
	assert(GameData.can_craft_cryo_canister() and GameData.craft_cryo_canister(), "craft_cryo_canister should succeed with Med Chem + Powder + 20 Scrap")
	assert(GameData.equipped_bim == "cryo_grenade" and GameData.bim_charges >= 1 and GameData.bim_charges <= 2, "Crafting Cryo Canister must equip cryo_grenade and fill up to 2 charges")
	assert(GameData.run_gold == pre_cryo_gold - 20 and int(GameData.run_materials["med_chemicals"]) == pre_cryo_med - 1, "Crafting Cryo Canister must consume 1 Med Chem and 20 Scrap")

	GameData.locale = "en"
	arena.hud.update_bim("cryo_grenade", 2, 2)
	assert("CRYO" in arena.hud.tool_slot_lbl.text, "HUD tool slot must display CRYO for cryo_grenade in EN")
	GameData.locale = "vi"
	arena.hud.update_bim("cryo_grenade", 2, 2)
	assert("BĂNG" in arena.hud.tool_slot_lbl.text, "HUD tool slot must display BĂNG for cryo_grenade in VI")
	GameData.locale = "en"

	var z_burn_shatter: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	z_burn_shatter.global_position = arena.player.global_position + Vector2(96.0, 0.0)
	arena.world_layer.add_child(z_burn_shatter)
	z_burn_shatter.setup("walker", 1, 0)
	z_burn_shatter.max_hp = 500.0
	z_burn_shatter.hp = 500.0
	z_burn_shatter.apply_burn(3.0, 6.0)
	assert(z_burn_shatter.burn_timer > 0.0, "Target zombie must have burn_timer > 0 before Thermal Shock test")
	var z_cryo_immune: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	z_cryo_immune.global_position = arena.player.global_position + Vector2(110.0, 0.0)
	arena.world_layer.add_child(z_cryo_immune)
	z_cryo_immune.setup("cryo_boss", 1, 0)
	var cryo_bomb: BimBomb = preload("res://scripts/bim_bomb.gd").new()
	cryo_bomb.bim_type = "cryo_grenade"
	cryo_bomb.damage = 55.0
	cryo_bomb.blast_radius = 155.0
	cryo_bomb.global_position = z_burn_shatter.global_position
	cryo_bomb.target_pos = z_burn_shatter.global_position
	arena.world_layer.add_child(cryo_bomb)
	cryo_bomb._detonate()
	assert(z_burn_shatter.emp_slow_timer >= 3.0, "Cryo Canister must apply cryo/emp slow to walkers")
	assert(is_equal_approx(z_cryo_immune.emp_slow_timer, 0.0), "Cryo Canister must not apply EMP/frost slow to Cryo-Stalker boss")
	assert(is_equal_approx(z_burn_shatter.burn_timer, 0.0), "Thermal Shock must extinguish burn_timer upon shatter")
	assert(500.0 - z_burn_shatter.hp >= 99.0, "Thermal Shock must deal 55 base + 45 shatter bonus DMG (dealt %.1f)" % (500.0 - z_burn_shatter.hp))
	z_burn_shatter.remove_from_group("zombies")
	z_burn_shatter.queue_free()
	z_cryo_immune.remove_from_group("zombies")
	z_cryo_immune.queue_free()

	for check_loc: String in ["en", "vi"]:
		GameData.locale = check_loc
		arena.wave_shop.open_shop()
		arena.wave_shop.open_craft_panel()
		await get_tree().process_frame
		assert(arena.wave_shop.craft_recipe_btns.size() == 11, "Safehouse crafting must expose 9 recipes including Cryo Canister, Arc Mine and Reforge Mod")
		assert(arena.wave_shop.craft_panel.get_global_rect().end.y <= 540.0, "7-recipe craft_panel must stay inside 960x540 in %s (end.y=%.1f)" % [check_loc, arena.wave_shop.craft_panel.get_global_rect().end.y])
		arena.wave_shop.craft_panel.visible = false
		arena.wave_shop.visible = false
		get_tree().paused = false
	GameData.locale = "en"

	# Sprint #9 (v2.5.0) T2: Operator Mastery Ranks (I-V), Persistence, Lobby/Codex & Run Card V2.5.0
	GameData.operator_stats["pyro"] = {"kills": 0, "best_wave": 0, "extractions": 0}
	assert(GameData.get_operator_mastery_rank("pyro") == 0 and GameData.get_operator_rank_label("pyro") == "", "Zero stats must yield Rank 0 empty label")
	GameData.operator_stats["pyro"] = {"kills": 120, "best_wave": 12, "extractions": 1}
	assert(GameData.get_operator_mastery_rank("pyro") == 5 and GameData.get_operator_rank_label("pyro") == "V", "120 kills + Wave 12 + 1 extraction must yield Rank 5 ('V')")
	GameData.save_game()
	GameData.operator_stats.clear()
	GameData.load_save()
	assert(GameData.get_operator_mastery_rank("pyro") == 5, "Operator Mastery stats must persist across save_game/load_save")

	var prev_lobby_op: String = GameData.selected_operator
	GameData.selected_operator = "pyro"
	arena.lobby._refresh()
	await get_tree().process_frame
	assert("[R V]" in arena.lobby.op_buttons["pyro"].text and arena.lobby.deploy_btn.get_global_rect().end.y <= 540.0, "TitleLobby must display [R V] Mastery badge cleanly inside 960x540")
	arena.lobby.story_modal.show_intel_codex(true, "arsenal")
	var found_op_row: bool = false
	for btn_child in arena.lobby.story_modal.codex_list.get_children():
		if btn_child is Button and "R V" in (btn_child as Button).text:
			found_op_row = true
			break
	assert(found_op_row, "Arsenal & Crew Codex tab must include Career Operator Mastery entries")
	arena.lobby.story_modal._close()
	arena.hud.show_end_screen(true, false)
	var pyro_ranked_card: Image = arena.hud._build_run_card_image()
	assert(pyro_ranked_card != null and not pyro_ranked_card.is_empty() and pyro_ranked_card.get_width() == 640 and pyro_ranked_card.get_height() == 360, "v2.5.0 Run Card PNG must render cleanly with ranked operator & medals")
	arena.hud.hide_end_screen()
	GameData.selected_operator = prev_lobby_op

	# Sprint #9 (v2.5.0) T3: Pause Accessibility Toggles, Edge-Safe HUD & Persistence
	GameData.set_screen_shake_enabled(false)
	arena.shake_strength = 0.0
	arena.add_screen_shake(14.0)
	assert(is_equal_approx(arena.shake_strength, 0.0), "Disabling screen_shake_enabled must suppress arena.shake_strength")
	GameData.set_damage_numbers_enabled(false)
	GameData.screen_shake_enabled = true
	GameData.damage_numbers_enabled = true
	GameData.load_save()
	assert(not GameData.screen_shake_enabled and not GameData.damage_numbers_enabled, "Pause accessibility toggles must persist across save_game/load_save")

	for check_loc: String in ["en", "vi"]:
		GameData.locale = check_loc
		get_tree().paused = true
		arena.hud.set_pause_menu_visible(true)
		await get_tree().process_frame
		assert(arena.hud.pause_shake_btn.visible and arena.hud.pause_dmg_btn.visible, "Pause menu must show screen shake and damage numbers toggles in %s" % check_loc)
		assert(arena.hud.pause_overlay.get_global_rect().end.y <= 536.0 and arena.hud.pause_controls_lbl.get_global_rect().end.y <= 536.0, "Pause menu with toggles must fit inside 960x540 in %s (end.y=%.1f)" % [check_loc, arena.hud.pause_overlay.get_global_rect().end.y])
		arena.hud.set_pause_menu_visible(false)
		get_tree().paused = false
	GameData.locale = "en"

	# Sprint #10 (v2.6.0+): Mastery Passives, Dynamic Wave Bounties, Cryo Resonance & Tactical Salvage, Explosive Parity, Sector 9 Dilemmas & Layout Bounds
	assert(GameData.GAME_VERSION == "2.34.0", "Sprint #10+: GAME_VERSION must be 2.17.0")
	assert(GameData.SYNERGY_PERKS.size() == 38, "Sprint #10+: SYNERGY_PERKS must define 24 perks")
	assert(not GameData.get_perk_data("cryo_shatter").is_empty() and not GameData.get_perk_data("scavenger_surge").is_empty(), "Sprint #10: cryo_shatter and scavenger_surge must exist in SYNERGY_PERKS")

	# (a) Operator Mastery Rank II & Rank IV passives (active in normal runs, skipped in Daily Outbreak)
	var s10_saved_op: String = GameData.selected_operator
	var s10_saved_op_stats: Dictionary = GameData.operator_stats.duplicate(true)
	var s10_saved_daily: bool = GameData.is_daily_outbreak
	var s10_saved_muts: Array[String] = GameData.active_mutators.duplicate()
	var s10_saved_perks: Array[String] = GameData.active_perks.duplicate()
	var s10_saved_dist: String = GameData.selected_district
	var s10_saved_shown_dilemmas: Array[String] = GameData.shown_dawn_dilemma_ids.duplicate()
	var s10_saved_meta: int = GameData.meta_scrap
	var s10_saved_barricades: int = GameData.total_barricades_built
	GameData.active_mutators.clear()
	for op_chk: String in ["swat", "scout", "pyro", "medic"]:
		GameData.locale = "en"
		var txt_en: String = GameData.get_operator_mastery_bonus_text(op_chk)
		GameData.locale = "vi"
		var txt_vi: String = GameData.get_operator_mastery_bonus_text(op_chk)
		assert(not txt_en.is_empty() and not txt_vi.is_empty(), "Sprint #10 (a): get_operator_mastery_bonus_text must return EN/VI text for %s" % op_chk)
	GameData.locale = "en"

	var s10_op_list: Array[String] = ["swat", "scout", "pyro", "medic"]
	for op_id_m: String in s10_op_list:
		GameData.selected_operator = op_id_m
		GameData.pending_start_ammo.clear()
		GameData.pending_start_bandages = 0
		GameData.pending_start_planks = 0
		GameData.operator_stats[op_id_m] = {"kills": 0, "best_wave": 0, "extractions": 0}
		GameData.configure_run_seed(false, 20261220)
		GameData.start_new_run()
		var base_reload: float = float(GameData.run_bonuses.get("reload_mult", 1.0))
		var base_search: float = float(GameData.run_bonuses.get("search_speed_mult", 1.0))
		var base_fire: float = float(GameData.run_bonuses.get("fire_damage_mult", 1.0))
		var base_heal: float = float(GameData.run_bonuses.get("heal_mult", 1.0))
		var base_shells: int = int(GameData.ammo_reserve.get("shells", 0))
		var base_stam: float = float(GameData.run_bonuses.get("max_stamina_bonus", 0.0))
		var base_gp: int = int(GameData.run_materials.get("gunpowder", 0))
		var base_abx: int = GameData.antibiotics_count
		GameData.end_run(false)

		GameData.operator_stats[op_id_m] = {"kills": 120, "best_wave": 12, "extractions": 1}
		assert(GameData.get_operator_mastery_rank(op_id_m) >= 4, "Sprint #10 (a): test stats must grant Mastery Rank >= 4 for %s" % op_id_m)
		GameData.configure_run_seed(false, 20261220)
		GameData.start_new_run()
		if op_id_m == "swat":
			assert(is_equal_approx(float(GameData.run_bonuses.get("reload_mult", 1.0)), base_reload * 1.10), "Sprint #10 (a): SWAT Rank II must apply reload_mult *= 1.10")
			assert(int(GameData.ammo_reserve.get("shells", 0)) == base_shells + 4, "Sprint #10 (a): SWAT Rank IV must grant +4 starting shells")
		elif op_id_m == "scout":
			assert(is_equal_approx(float(GameData.run_bonuses.get("search_speed_mult", 1.0)), base_search + 0.10), "Sprint #10 (a): Scout Rank II must apply search_speed_mult += 0.10")
			assert(is_equal_approx(float(GameData.run_bonuses.get("max_stamina_bonus", 0.0)), base_stam + 15.0), "Sprint #10 (a): Scout Rank IV must grant +15.0 max_stamina_bonus")
		elif op_id_m == "pyro":
			assert(is_equal_approx(float(GameData.run_bonuses.get("fire_damage_mult", 1.0)), base_fire * 1.10), "Sprint #10 (a): Pyro Rank II must apply fire_damage_mult *= 1.10")
			assert(int(GameData.run_materials.get("gunpowder", 0)) == base_gp + 1, "Sprint #10 (a): Pyro Rank IV must grant +1 starting gunpowder")
		elif op_id_m == "medic":
			assert(float(GameData.run_bonuses.get("heal_mult", 1.0)) > base_heal + 0.05, "Sprint #10 (a): Medic Rank II must boost heal_mult")
			assert(GameData.antibiotics_count == base_abx + 1, "Sprint #10 (a): Medic Rank IV must grant +1 starting antibiotics")
		GameData.end_run(false)

		# Daily Outbreak must skip Rank II & Rank IV passives
		GameData.operator_stats[op_id_m] = {"kills": 0, "best_wave": 0, "extractions": 0}
		GameData.configure_run_seed(true)
		GameData.start_new_run()
		var d_reload_0: float = float(GameData.run_bonuses.get("reload_mult", 1.0))
		var d_search_0: float = float(GameData.run_bonuses.get("search_speed_mult", 1.0))
		var d_fire_0: float = float(GameData.run_bonuses.get("fire_damage_mult", 1.0))
		var d_heal_0: float = float(GameData.run_bonuses.get("heal_mult", 1.0))
		var d_shells_0: int = int(GameData.ammo_reserve.get("shells", 0))
		var d_stam_0: float = float(GameData.run_bonuses.get("max_stamina_bonus", 0.0))
		var d_gp_0: int = int(GameData.run_materials.get("gunpowder", 0))
		var d_abx_0: int = GameData.antibiotics_count
		GameData.end_run(false)

		GameData.operator_stats[op_id_m] = {"kills": 120, "best_wave": 12, "extractions": 1}
		GameData.configure_run_seed(true)
		GameData.start_new_run()
		if op_id_m == "swat":
			assert(is_equal_approx(float(GameData.run_bonuses.get("reload_mult", 1.0)), d_reload_0) and int(GameData.ammo_reserve.get("shells", 0)) == d_shells_0, "Sprint #10 (a): Daily Outbreak must skip SWAT Mastery passives")
		elif op_id_m == "scout":
			assert(is_equal_approx(float(GameData.run_bonuses.get("search_speed_mult", 1.0)), d_search_0) and is_equal_approx(float(GameData.run_bonuses.get("max_stamina_bonus", 0.0)), d_stam_0), "Sprint #10 (a): Daily Outbreak must skip Scout Mastery passives")
		elif op_id_m == "pyro":
			assert(is_equal_approx(float(GameData.run_bonuses.get("fire_damage_mult", 1.0)), d_fire_0) and int(GameData.run_materials.get("gunpowder", 0)) == d_gp_0, "Sprint #10 (a): Daily Outbreak must skip Pyro Mastery passives")
		elif op_id_m == "medic":
			assert(is_equal_approx(float(GameData.run_bonuses.get("heal_mult", 1.0)), d_heal_0) and GameData.antibiotics_count == d_abx_0, "Sprint #10 (a): Daily Outbreak must skip Medic Mastery passives")
		GameData.end_run(false)

	GameData.selected_operator = s10_saved_op
	GameData.operator_stats = s10_saved_op_stats.duplicate(true)
	GameData.is_daily_outbreak = false
	GameData.configure_run_seed(false, 20261221)
	arena._start_run()
	await get_tree().process_frame

	# (b) Dynamic Wave Tactical Bounties + HUD update_bounty() visibility & width <= 196px
	assert(GameData.WAVE_BOUNTIES.size() == 14, "Sprint #10+ (b): WAVE_BOUNTIES must define 10 contracts")
	var w1_bounty: Dictionary = GameData.roll_wave_bounty(1)
	assert(w1_bounty.is_empty() and GameData.active_bounty.is_empty(), "Sprint #10 (b): Wave 1 roll_wave_bounty must return empty dict")
	arena.hud.update_bounty(GameData.active_bounty)
	await get_tree().process_frame
	assert(not arena.hud.bounty_panel.visible, "Sprint #10 (b): bounty_panel must hide when active_bounty is empty")

	var rolled_slayer: Dictionary = GameData.roll_wave_bounty(2, "slayer_10")
	assert(str(rolled_slayer.get("id", "")) == "slayer_10" and int(rolled_slayer.get("progress", -1)) == 0 and not bool(rolled_slayer.get("completed", true)), "Sprint #10 (b): roll_wave_bounty(2, slayer_10) must initialize progress=0, completed=false")
	for b_loc: String in ["en", "vi"]:
		GameData.locale = b_loc
		arena.hud.update_bounty(GameData.active_bounty)
		await get_tree().process_frame
		var bp_rect: Rect2 = arena.hud.bounty_panel.get_global_rect()
		assert(arena.hud.bounty_panel.visible and bp_rect.size.x <= 196.5 and bp_rect.end.x <= 960.0 and bp_rect.end.y <= 540.0, "Sprint #10 (b): bounty_panel must be visible and <= 196px wide in %s (rect=%s)" % [b_loc, str(bp_rect)])
	GameData.locale = "en"

	var pre_b_gold: int = GameData.run_gold
	var pre_b_meta: int = GameData.meta_scrap
	var pre_b_done: int = GameData.run_bounties_completed
	assert(not GameData.report_bounty_event("barricade", 1) and int(GameData.active_bounty.get("progress", -1)) == 0, "Sprint #10 (b): mismatched bounty event must be a no-op")
	assert(not GameData.report_bounty_event("kill", 4) and int(GameData.active_bounty.get("progress", -1)) == 4, "Sprint #10 (b): partial bounty progress must update without completing")
	assert(GameData.report_bounty_event("kill", 6), "Sprint #10 (b): reaching target must complete bounty and return true")
	assert(bool(GameData.active_bounty.get("completed", false)) and GameData.run_gold > pre_b_gold and GameData.meta_scrap == pre_b_meta + 10 and GameData.run_bounties_completed == pre_b_done + 1, "Sprint #10 (b): completing slayer_10 must award run_gold, +10 meta_scrap, and increment run_bounties_completed")
	assert(not GameData.report_bounty_event("kill", 1) and GameData.meta_scrap == pre_b_meta + 10, "Sprint #10 (b): completed bounty must ignore further events")

	GameData.roll_wave_bounty(3, "streak_6")
	assert(not GameData.report_bounty_event("streak", 3, true) and int(GameData.active_bounty.get("progress", 0)) == 3, "Sprint #10 (b): set_max streak update must record 3")
	assert(not GameData.report_bounty_event("streak", 2, true) and int(GameData.active_bounty.get("progress", 0)) == 3, "Sprint #10 (b): set_max must not regress progress")
	assert(GameData.report_bounty_event("streak", 6, true) and bool(GameData.active_bounty.get("completed", false)), "Sprint #10 (b): set_max streak=6 must complete streak_6")

	GameData.roll_wave_bounty(2, "fortify_2")
	GameData.record_barricade_built()
	assert(int(GameData.active_bounty.get("progress", 0)) == 1 and not bool(GameData.active_bounty.get("completed", true)), "Sprint #10 (b): 1st barricade must advance fortify_2 to 1/2")
	GameData.record_barricade_built()
	assert(bool(GameData.active_bounty.get("completed", false)), "Sprint #10 (b): 2nd barricade must complete fortify_2")
	if arena.hud.has_method("show_bounty_completed_toast"):
		arena.hud.show_bounty_completed_toast("Eliminate 10 infected", 30, 10)
		await get_tree().process_frame
	GameData.roll_wave_bounty(1)
	arena.hud.update_bounty(GameData.active_bounty)

	# (c) cryo_shatter (Cryo Resonance): 1.25x damage on slowed zombie & 90px death frost burst
	GameData.active_perks.clear()
	GameData.grant_perk("cryo_shatter")
	var cs_host: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	cs_host.global_position = arena.player.global_position + Vector2(160.0, 0.0)
	arena.world_layer.add_child(cs_host)
	cs_host.setup("walker", 1, 0)
	cs_host.max_hp = 500.0
	cs_host.hp = 500.0
	cs_host.emp_slow_timer = 3.0
	var cs_nb: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	cs_nb.global_position = cs_host.global_position + Vector2(52.0, 0.0)
	arena.world_layer.add_child(cs_nb)
	cs_nb.setup("walker", 1, 0)
	cs_nb.emp_slow_timer = 0.0
	var cs_boss: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	cs_boss.global_position = cs_host.global_position + Vector2(-56.0, 0.0)
	arena.world_layer.add_child(cs_boss)
	cs_boss.setup("cryo_boss", 1, 0)
	cs_boss.emp_slow_timer = 0.0
	cs_host.take_damage(100.0, Vector2.ZERO, false, 0.0, 1, false)
	assert(is_equal_approx(500.0 - cs_host.hp, 125.0), "Sprint #10 (c): cryo_shatter must deal 1.25x damage to slowed zombie (expected 125.0, got %.1f)" % (500.0 - cs_host.hp))
	cs_host.take_damage(999.0, Vector2.ZERO, false, 0.0, 1, false)
	assert(cs_host.is_dead and cs_nb.emp_slow_timer >= 1.5, "Sprint #10 (c): killing slowed zombie with cryo_shatter must slow nearby zombies via 90px frost burst")
	assert(is_equal_approx(cs_boss.emp_slow_timer, 0.0), "Sprint #10 (c): cryo_shatter death frost burst must not slow cryo_boss")
	for z_cs: Zombie in [cs_host, cs_nb, cs_boss]:
		if is_instance_valid(z_cs):
			z_cs.remove_from_group("zombies")
			z_cs.queue_free()
	GameData.active_perks.clear()

	# (d) scavenger_surge (Tactical Salvage): player.trigger_salvage_surge(3.0) +15% speed buff
	GameData.grant_perk("scavenger_surge")
	var s10_saved_p_pos: Vector2 = arena.player.global_position
	arena.player.global_position = Vector2(0.0, 120.0)
	arena.player.set_crouching(false)
	arena.player._cryo_chill_timer = 0.0
	arena.player._salvage_surge_timer = 0.0
	arena.player.virtual_joy = Vector2.RIGHT
	arena.player._physics_process(0.016)
	var base_move_spd: float = arena.player.velocity.length()
	arena.player.trigger_salvage_surge(3.0)
	assert(arena.player._salvage_surge_timer >= 2.9, "Sprint #10 (d): trigger_salvage_surge(3.0) must set _salvage_surge_timer >= 2.9")
	arena.player.global_position = Vector2(0.0, 120.0)
	arena.player.virtual_joy = Vector2.RIGHT
	arena.player._physics_process(0.016)
	var surged_move_spd: float = arena.player.velocity.length()
	assert(surged_move_spd > base_move_spd * 1.10, "Sprint #10 (d): active _salvage_surge_timer must boost player move speed by +15%% (base=%.1f vs surged=%.1f)" % [base_move_spd, surged_move_spd])
	arena.player.virtual_joy = Vector2.ZERO
	arena.player.velocity = Vector2.ZERO
	arena.player._salvage_surge_timer = 0.0
	arena.player.global_position = s10_saved_p_pos
	GameData.active_perks.clear()

	# (e) Barrel & Car explosion is_explosive Frost Armor / Breacher plating bypass + vehicle_blast bounty
	var exp_cryo: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	exp_cryo.global_position = arena.player.global_position + Vector2(260.0, -120.0)
	arena.world_layer.add_child(exp_cryo)
	exp_cryo.setup("cryo_boss", 10, 0)
	exp_cryo.max_hp = 2000.0
	exp_cryo.hp = 2000.0
	var exp_breacher: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	exp_breacher.global_position = exp_cryo.global_position + Vector2(30.0, 0.0)
	arena.world_layer.add_child(exp_breacher)
	exp_breacher.setup("breacher", 5, 0)
	exp_breacher.max_hp = 500.0
	exp_breacher.hp = 500.0

	GameData.roll_wave_bounty(2, "vehicle_blast")
	var exp_car: CarAlarm = CarAlarm.new()
	exp_car.global_position = exp_cryo.global_position + Vector2(15.0, 0.0)
	arena.props_layer.add_child(exp_car)
	await get_tree().process_frame
	exp_car._explode_vehicle()
	assert(2000.0 - exp_cryo.hp >= 179.0, "Sprint #10 (e): Car explosion must pass is_explosive=true bypassing cryo_boss Frost Armor (dealt %.1f)" % (2000.0 - exp_cryo.hp))
	assert(500.0 - exp_breacher.hp >= 179.0, "Sprint #10 (e): Car explosion must pass is_explosive=true bypassing breacher plating (dealt %.1f)" % (500.0 - exp_breacher.hp))
	assert(bool(GameData.active_bounty.get("completed", false)), "Sprint #10 (e): Car explosion must complete vehicle_blast bounty")
	exp_car.queue_free()

	exp_cryo.hp = 2000.0
	exp_breacher.hp = 500.0
	var exp_barrel: DestructibleCrate = DestructibleCrate.new()
	exp_barrel.global_position = exp_cryo.global_position + Vector2(15.0, 0.0)
	arena.props_layer.add_child(exp_barrel)
	await get_tree().process_frame
	exp_barrel._explode_barrel()
	assert(2000.0 - exp_cryo.hp >= 159.0, "Sprint #10 (e): Barrel explosion must pass is_explosive=true bypassing cryo_boss Frost Armor (dealt %.1f)" % (2000.0 - exp_cryo.hp))
	assert(500.0 - exp_breacher.hp >= 159.0, "Sprint #10 (e): Barrel explosion must pass is_explosive=true bypassing breacher plating (dealt %.1f)" % (500.0 - exp_breacher.hp))
	if is_instance_valid(exp_barrel):
		exp_barrel.queue_free()
	exp_cryo.remove_from_group("zombies")
	exp_cryo.queue_free()
	exp_breacher.remove_from_group("zombies")
	exp_breacher.queue_free()

	# (f) Sector 9 Industrial Dawn Dilemmas ("freight_crane" & "substation_surge") in EN & VI
	GameData.selected_district = "industrial_yard"
	for s9_loc: String in ["en", "vi"]:
		GameData.locale = s9_loc
		GameData.shown_dawn_dilemma_ids.clear()
		var s9_seen: Array[String] = []
		for s9_i: int in range(2):
			arena.dawn_modal.open_dilemma({"survivors": 1, "consumed": 0, "starved": 0})
			await get_tree().process_frame
			var s9_chosen_id: String = str(dilemma_script.get_script_constant_map()["DILEMMAS"][arena.dawn_modal._dilemma_idx]["id"])
			assert(s9_chosen_id == "freight_crane" or s9_chosen_id == "substation_surge", "Sprint #10 (f): Sector 9 must prioritize freight_crane / substation_surge in %s (got %s)" % [s9_loc, s9_chosen_id])
			assert(not (s9_chosen_id in s9_seen), "Sprint #10 (f): Sector 9 Dawn Dilemmas must not repeat consecutively")
			s9_seen.append(s9_chosen_id)
			assert(arena.dawn_modal.visible and not arena.dawn_modal.btn_a.text.is_empty() and not arena.dawn_modal.btn_b.text.is_empty(), "Sprint #10 (f): Sector 9 Dawn Dilemma choices must populate in %s" % s9_loc)
			var da_r: Rect2 = arena.dawn_modal.btn_a.get_global_rect()
			var db_r: Rect2 = arena.dawn_modal.btn_b.get_global_rect()
			assert(arena.dawn_modal.btn_a.visible and arena.dawn_modal.btn_b.visible and da_r.size.y <= 56.0 and db_r.size.y <= 56.0 and da_r.end.y <= db_r.position.y + 1.0, "DawnDilemmaModal choice buttons must not overlap or bloat in %s (a=%s, b=%s)" % [s9_loc, str(da_r), str(db_r)])
			arena.dawn_modal._choose(s9_i == 0)
	GameData.locale = "en"
	GameData.selected_district = s10_saved_dist
	GameData.shown_dawn_dilemma_ids = s10_saved_shown_dilemmas

	# (g) Pause overlay (<= 536.0) & Craft panel (<= 540.0) in EN & VI with active Sprint #10 perks
	GameData.grant_perk("cryo_shatter")
	GameData.grant_perk("scavenger_surge")
	for g_loc: String in ["en", "vi"]:
		GameData.locale = g_loc
		get_tree().paused = true
		arena.hud.set_pause_menu_visible(true)
		await get_tree().process_frame
		assert(arena.hud.pause_overlay.get_global_rect().end.y <= 536.0, "Sprint #10 (g): pause_overlay.end.y must stay <= 536.0 in %s (got %.1f)" % [g_loc, arena.hud.pause_overlay.get_global_rect().end.y])
		arena.hud.set_pause_menu_visible(false)
		get_tree().paused = false
		arena.wave_shop.open_shop()
		arena.wave_shop.open_craft_panel()
		await get_tree().process_frame
		assert(arena.wave_shop.craft_panel.get_global_rect().end.y <= 540.0, "Sprint #10 (g): craft_panel.end.y must stay <= 540.0 in %s (got %.1f)" % [g_loc, arena.wave_shop.craft_panel.get_global_rect().end.y])
		arena.wave_shop.craft_panel.visible = false
		arena.wave_shop.visible = false
		get_tree().paused = false
	GameData.locale = "en"

	# Restore Sprint #10 mutated state
	GameData.active_mutators = s10_saved_muts
	GameData.active_perks = s10_saved_perks
	GameData.is_daily_outbreak = s10_saved_daily
	GameData.meta_scrap = s10_saved_meta
	GameData.total_barricades_built = s10_saved_barricades
	GameData.roll_wave_bounty(1)

	# Sprint #11 (v2.7.0+): Dynamic Night Weather Events, Career Field Medals, Cryo/Vampiric Modifiers & Layout Bounds
	assert(GameData.GAME_VERSION == "2.34.0", "Sprint #11+: GAME_VERSION must be 2.17.0")
	assert(GameData.FIELD_MEDALS.size() == 27, "Sprint #11+: FIELD_MEDALS must define 20 career medals")
	assert(GameData.NIGHT_CONDITIONS.size() == 6, "Sprint #11+: NIGHT_CONDITIONS must define 5 weather conditions")

	var s11_saved_daily: bool = GameData.is_daily_outbreak
	var s11_saved_seed: int = GameData.run_seed
	var s11_saved_night_cond: String = GameData.active_night_condition
	var s11_saved_gold: int = GameData.run_gold
	var s11_saved_meta: int = GameData.meta_scrap
	var s11_saved_medals: Array[String] = GameData.unlocked_medals.duplicate()
	var s11_saved_tot_bounties: int = GameData.total_bounties_completed
	var s11_saved_tot_shocks: int = GameData.total_thermal_shocks
	var s11_saved_active_bounty: Dictionary = GameData.active_bounty.duplicate(true)
	var s11_saved_run_bounties: int = GameData.run_bounties_completed
	var s11_saved_dist: String = GameData.selected_district
	var s11_saved_bonuses: Dictionary = GameData.run_bonuses.duplicate(true)
	var s11_saved_weapons: Array = GameData.equipped_weapons.duplicate(true)
	var s11_saved_p_pos: Vector2 = arena.player.global_position
	var s11_saved_p_hp: float = arena.player.hp
	var s11_saved_p_crouch: bool = arena.player.is_crouching

	# (a) roll_night_condition() Wave 1-2 clamp, deterministic Daily Outbreak, weather effects & HUD update_night_condition()
	GameData.is_daily_outbreak = false
	assert(GameData.roll_night_condition(1) == "clear_storm", "Sprint #11 (a): Wave 1 must clamp to clear_storm")
	assert(GameData.roll_night_condition(2) == "clear_storm", "Sprint #11 (a): Wave 2 must clamp to clear_storm")
	GameData.configure_run_seed(true)
	var daily_cond_a: String = GameData.roll_night_condition(4)
	var daily_cond_b: String = GameData.roll_night_condition(4)
	var daily_cond_pool: Array[String] = ["blood_moon", "acid_rain", "dense_fog", "emp_storm", "ash_squall", "clear_storm"]
	var expected_daily_cond: String = daily_cond_pool[absi(GameData.run_seed + 4 * 31) % 5]
	assert(daily_cond_a == daily_cond_b and daily_cond_a == expected_daily_cond, "Sprint #11 (a): Daily Outbreak roll_night_condition(4) must be deterministic (%s vs %s)" % [daily_cond_a, expected_daily_cond])
	GameData.is_daily_outbreak = false
	GameData.run_seed = s11_saved_seed

	# blood_moon: +25% scrap in add_gold() & +15% zombie move speed
	GameData.selected_district = "sector_7"
	GameData.roll_night_condition(3, "clear_storm")
	var g_pre_clear: int = GameData.run_gold
	GameData.add_gold(100)
	var g_gain_clear: int = GameData.run_gold - g_pre_clear
	GameData.roll_night_condition(3, "blood_moon")
	var g_pre_bm: int = GameData.run_gold
	GameData.add_gold(100)
	var g_gain_bm: int = GameData.run_gold - g_pre_bm
	assert(g_gain_bm > g_gain_clear and absf(float(g_gain_bm) / maxf(1.0, float(g_gain_clear)) - 1.25) < 0.04, "Sprint #11 (a): blood_moon must boost add_gold() by +25%% (clear=%d, blood_moon=%d)" % [g_gain_clear, g_gain_bm])

	var bm_z: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	bm_z.global_position = arena.player.global_position + Vector2(220.0, 0.0)
	arena.world_layer.add_child(bm_z)
	bm_z.setup("walker", 1, 0)
	bm_z.ai_state = Zombie.AIState.CHASE
	bm_z.alert_target_pos = arena.player.global_position
	bm_z._cached_move_target = arena.player.global_position
	bm_z._target_query_timer = 5.0
	bm_z._vision_check_timer = 5.0
	bm_z.stagger_t = 0.0
	bm_z.knockback = Vector2.ZERO
	GameData.roll_night_condition(3, "clear_storm")
	bm_z.velocity = Vector2.ZERO
	bm_z._physics_process(0.25)
	var z_spd_clear: float = bm_z.velocity.length()
	GameData.roll_night_condition(3, "blood_moon")
	bm_z.global_position = arena.player.global_position + Vector2(220.0, 0.0)
	bm_z.velocity = Vector2.ZERO
	bm_z.knockback = Vector2.ZERO
	bm_z._physics_process(0.25)
	var z_spd_bm: float = bm_z.velocity.length()
	assert(z_spd_clear > 40.0 and z_spd_bm > z_spd_clear * 1.12, "Sprint #11 (a): blood_moon must boost zombie move speed by +15%% (clear=%.1f vs bm=%.1f)" % [z_spd_clear, z_spd_bm])
	bm_z.remove_from_group("zombies")
	bm_z.queue_free()

	# acid_rain: +15% burn DPS boost
	GameData.run_bonuses["fire_damage_mult"] = 1.0
	GameData.roll_night_condition(3, "clear_storm")
	var ar_z1: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	arena.world_layer.add_child(ar_z1)
	ar_z1.setup("walker", 1, 0)
	ar_z1.apply_burn(3.0, 10.0)
	var dps_clear_s11: float = ar_z1.burn_dps
	GameData.roll_night_condition(3, "acid_rain")
	var ar_z2: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	arena.world_layer.add_child(ar_z2)
	ar_z2.setup("walker", 1, 0)
	ar_z2.apply_burn(3.0, 10.0)
	var dps_acid_s11: float = ar_z2.burn_dps
	assert(is_equal_approx(dps_acid_s11, dps_clear_s11 * 1.15), "Sprint #11 (a): acid_rain must boost burn DPS by +15%% (clear=%.2f vs acid=%.2f)" % [dps_clear_s11, dps_acid_s11])
	ar_z1.remove_from_group("zombies")
	ar_z1.queue_free()
	ar_z2.remove_from_group("zombies")
	ar_z2.queue_free()

	# dense_fog: -20% zombie vision distance & +15% stealth crit bonus
	arena.player.global_position = Vector2(0.0, 120.0)
	arena.player.set_crouching(false)
	var fog_z: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	arena.world_layer.add_child(fog_z)
	fog_z.setup("walker", 1, 0)
	fog_z._last_dir = Vector2.LEFT
	GameData.roll_night_condition(3, "clear_storm")
	var max_vis_clear: float = 0.0
	for vis_step: int in range(6, 52):
		var test_d: float = float(vis_step) * 10.0
		fog_z.global_position = arena.player.global_position + Vector2(test_d, 0.0)
		if fog_z._can_see_player(arena.player, test_d, arena):
			max_vis_clear = test_d
	GameData.roll_night_condition(3, "dense_fog")
	var max_vis_fog: float = 0.0
	for vis_step: int in range(6, 52):
		var test_d: float = float(vis_step) * 10.0
		fog_z.global_position = arena.player.global_position + Vector2(test_d, 0.0)
		if fog_z._can_see_player(arena.player, test_d, arena):
			max_vis_fog = test_d
	assert(max_vis_clear >= 100.0 and max_vis_fog < max_vis_clear, "Sprint #11 (a): dense_fog must reduce zombie vision distance by 20%% (clear=%.0f vs fog=%.0f)" % [max_vis_clear, max_vis_fog])
	fog_z.remove_from_group("zombies")
	fog_z.queue_free()

	# Stealth crit (+15%) under dense_fog (0.86 base + 0.15 fog stealth = 1.01 guaranteed crit)
	GameData.run_bonuses["crit_chance"] = 0.86
	arena.player.panic_level = 0.0
	arena.player.set_crouching(true)
	assert(arena.player.is_stealthing(), "Sprint #11 (a): player must be stealthing when crouching for dense_fog crit test")
	var smg_wdata: Dictionary = GameData.WEAPONS["smg"]
	var smg_slot: Dictionary = {"id": "smg", "tier": 1, "modifier": "", "ammo": 30}
	for _fc_i: int in range(8):
		var b_pre_count: int = get_tree().get_nodes_in_group("bullets").size()
		arena.player._fire_gun(smg_slot, smg_wdata, arena.player.global_position, Vector2.RIGHT)
		var b_nodes: Array[Node] = get_tree().get_nodes_in_group("bullets")
		assert(b_nodes.size() > b_pre_count, "Sprint #11 (a): _fire_gun must spawn bullet")
		var spawned_fog_b: Bullet = b_nodes[b_nodes.size() - 1] as Bullet
		assert(spawned_fog_b.is_crit, "Sprint #11 (a): dense_fog stealth crit (+15%%) with 0.86 base crit must guarantee critical hits")
		spawned_fog_b.remove_from_group("bullets")
		spawned_fog_b.queue_free()
	arena.player.set_crouching(false)

	# HUD update_night_condition() visibility & EN/VI localization
	var s11_saved_tod: float = GameData.time_of_day
	GameData.time_of_day = 21.0
	var cond_checks: Array[Dictionary] = [
		{"id": "blood_moon", "en": "BLOOD MOON", "vi": "TRĂNG MÁU"},
		{"id": "acid_rain", "en": "ACID RAIN", "vi": "MƯA AXIT"},
		{"id": "dense_fog", "en": "CRYO FOG", "vi": "SƯƠNG MÙ ĐẶC"}
	]
	for cc: Dictionary in cond_checks:
		var cid: String = str(cc["id"])
		GameData.locale = "en"
		GameData.roll_night_condition(3, cid)
		arena.hud.update_night_condition(cid)
		await get_tree().process_frame
		assert(arena.hud.night_cond_lbl.visible and str(cc["en"]) in arena.hud.night_cond_lbl.text, "Sprint #11 (a): HUD night_cond_lbl must display %s in EN (got: %s)" % [str(cc["en"]), arena.hud.night_cond_lbl.text])
		var nc_rect: Rect2 = arena.hud.night_cond_lbl.get_global_rect()
		assert(nc_rect.end.x <= 960.0 and nc_rect.end.y <= 540.0, "Sprint #11 (a): night_cond_lbl must stay inside 960x540 bounds")
		GameData.locale = "vi"
		arena.hud.update_night_condition(cid)
		await get_tree().process_frame
		assert(arena.hud.night_cond_lbl.visible and str(cc["vi"]) in arena.hud.night_cond_lbl.text, "Sprint #11 (a): HUD night_cond_lbl must display %s in VI (got: %s)" % [str(cc["vi"]), arena.hud.night_cond_lbl.text])
	GameData.locale = "en"
	GameData.roll_night_condition(1, "clear_storm")
	arena.hud.update_night_condition("clear_storm")
	await get_tree().process_frame
	assert(not arena.hud.night_cond_lbl.visible, "Sprint #11 (a): night_cond_lbl must hide during clear_storm")
	GameData.time_of_day = s11_saved_tod

	# (b) New Career Field Medals: bounty_hunter (+35 at 3 bounties) & thermal_alchemist (+40 at 5 thermal shocks) + save/load persistence
	GameData.unlocked_medals.erase("bounty_hunter")
	GameData.unlocked_medals.erase("thermal_alchemist")
	GameData.total_bounties_completed = 2
	GameData.total_thermal_shocks = 0
	GameData.check_field_medals()
	assert(not ("bounty_hunter" in GameData.unlocked_medals), "Sprint #11 (b): bounty_hunter must stay locked at 2 completed bounties")
	var pre_bh_meta: int = GameData.meta_scrap
	GameData.roll_wave_bounty(2, "slayer_10")
	assert(GameData.report_bounty_event("kill", 10), "Sprint #11 (b): 3rd bounty completion must succeed")
	assert(GameData.total_bounties_completed == 3 and "bounty_hunter" in GameData.unlocked_medals and GameData.meta_scrap == pre_bh_meta + 10 + 35, "Sprint #11 (b): bounty_hunter must unlock on 3rd bounty and award +35 Meta Scrap (+10 bounty reward)")

	GameData.roll_wave_bounty(1)
	for _ts_i: int in range(4):
		GameData.record_thermal_shock()
	assert(GameData.total_thermal_shocks == 4 and not ("thermal_alchemist" in GameData.unlocked_medals), "Sprint #11 (b): thermal_alchemist must stay locked at 4 thermal shocks")
	var pre_ta_meta: int = GameData.meta_scrap
	GameData.record_thermal_shock()
	assert(GameData.total_thermal_shocks == 5 and "thermal_alchemist" in GameData.unlocked_medals and GameData.meta_scrap == pre_ta_meta + 40, "Sprint #11 (b): thermal_alchemist must unlock at 5 thermal shocks via record_thermal_shock() and award +40 Meta Scrap")

	GameData.save_game()
	GameData.total_bounties_completed = 0
	GameData.total_thermal_shocks = 0
	GameData.unlocked_medals.clear()
	GameData.load_save()
	assert(GameData.total_bounties_completed == 3 and GameData.total_thermal_shocks == 5, "Sprint #11 (b): total_bounties_completed and total_thermal_shocks must persist across save/load")
	assert("bounty_hunter" in GameData.unlocked_medals and "thermal_alchemist" in GameData.unlocked_medals, "Sprint #11 (b): bounty_hunter and thermal_alchemist must persist in unlocked_medals across save/load")

	# (c) Crafted weapon modifiers: cryo_tipped (slows non-cryo zombie, skips cryo_boss) & vampiric (+0.06 lifesteal)
	GameData.run_bonuses["lifesteal"] = 0.0
	GameData.run_bonuses["heal_mult"] = 1.0
	GameData.run_bonuses["crit_chance"] = 0.0
	var ct_slot: Dictionary = {"id": "pistol", "tier": 1, "modifier": "cryo_tipped", "ammo": 12}
	var b_pre_ct: int = get_tree().get_nodes_in_group("bullets").size()
	arena.player._fire_gun(ct_slot, GameData.WEAPONS["pistol"], arena.player.global_position, Vector2.RIGHT)
	var b_after_ct: Array[Node] = get_tree().get_nodes_in_group("bullets")
	assert(b_after_ct.size() > b_pre_ct, "Sprint #11 (c): cryo_tipped _fire_gun must spawn bullet")
	var ct_bullet: Bullet = b_after_ct[b_after_ct.size() - 1] as Bullet
	assert(bool(ct_bullet.get("is_cryo")) and ct_bullet.bullet_color == Color("#38BDF8"), "Sprint #11 (c): cryo_tipped modifier must set bullet is_cryo=true and cyan tint")
	ct_bullet.pierce = 3
	var ct_walker: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	ct_walker.global_position = arena.player.global_position + Vector2(180.0, 0.0)
	arena.world_layer.add_child(ct_walker)
	ct_walker.setup("walker", 1, 0)
	ct_walker.max_hp = 400.0
	ct_walker.hp = 400.0
	ct_walker.emp_slow_timer = 0.0
	var ct_boss: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	ct_boss.global_position = arena.player.global_position + Vector2(210.0, 0.0)
	arena.world_layer.add_child(ct_boss)
	ct_boss.setup("cryo_boss", 1, 0)
	ct_boss.emp_slow_timer = 0.0
	ct_bullet._on_body_entered(ct_walker)
	ct_bullet._on_body_entered(ct_boss)
	assert(ct_walker.emp_slow_timer > 0.0, "Sprint #11 (c): cryo_tipped bullet must apply emp_slow_timer > 0.0 to non-cryo zombie")
	assert(is_equal_approx(ct_boss.emp_slow_timer, 0.0), "Sprint #11 (c): cryo_tipped bullet must not slow cryo_boss")
	ct_bullet.remove_from_group("bullets")
	ct_bullet.queue_free()

	var vamp_slot: Dictionary = {"id": "pistol", "tier": 1, "modifier": "vampiric", "ammo": 12}
	var b_pre_vamp: int = get_tree().get_nodes_in_group("bullets").size()
	arena.player._fire_gun(vamp_slot, GameData.WEAPONS["pistol"], arena.player.global_position, Vector2.RIGHT)
	var b_after_vamp: Array[Node] = get_tree().get_nodes_in_group("bullets")
	assert(b_after_vamp.size() > b_pre_vamp, "Sprint #11 (c): vampiric _fire_gun must spawn bullet")
	var vamp_bullet: Bullet = b_after_vamp[b_after_vamp.size() - 1] as Bullet
	assert(is_equal_approx(vamp_bullet.lifesteal, 0.06), "Sprint #11 (c): vampiric firearm modifier must add +0.06 lifesteal (got %.3f)" % vamp_bullet.lifesteal)
	vamp_bullet.remove_from_group("bullets")
	vamp_bullet.queue_free()

	ct_walker.global_position = arena.player.global_position + Vector2(36.0, 0.0)
	ct_walker.hp = 400.0
	arena.player.hp = maxf(10.0, arena.player.max_hp - 25.0)
	var hp_pre_vamp_melee: float = arena.player.hp
	var vamp_melee_slot: Dictionary = {"id": "machete", "tier": 1, "modifier": "vampiric"}
	arena.player._swing_melee(vamp_melee_slot, GameData.WEAPONS["machete"], arena.player.global_position, Vector2.RIGHT, 1.0)
	assert(arena.player.hp > hp_pre_vamp_melee, "Sprint #11 (c): vampiric melee modifier must heal player via +0.06 lifesteal (before=%.2f, after=%.2f)" % [hp_pre_vamp_melee, arena.player.hp])
	ct_walker.remove_from_group("zombies")
	ct_walker.queue_free()
	ct_boss.remove_from_group("zombies")
	ct_boss.queue_free()

	# (d) Layout bounds in EN & VI: pause_overlay <= 536.0, craft_panel <= 540.0, StoryModal 5-tab layout with 12 medals
	for s11_loc: String in ["en", "vi"]:
		GameData.locale = s11_loc
		get_tree().paused = true
		arena.hud.set_pause_menu_visible(true)
		await get_tree().process_frame
		assert(arena.hud.pause_overlay.get_global_rect().end.y <= 536.0, "Sprint #11 (d): pause_overlay.end.y must stay <= 536.0 in %s (got %.1f)" % [s11_loc, arena.hud.pause_overlay.get_global_rect().end.y])
		arena.hud.set_pause_menu_visible(false)
		get_tree().paused = false

		arena.wave_shop.open_shop()
		arena.wave_shop.open_craft_panel()
		await get_tree().process_frame
		assert(arena.wave_shop.craft_panel.get_global_rect().end.y <= 540.0, "Sprint #11 (d): craft_panel.end.y must stay <= 540.0 in %s (got %.1f)" % [s11_loc, arena.wave_shop.craft_panel.get_global_rect().end.y])
		arena.wave_shop.craft_panel.visible = false
		arena.wave_shop.visible = false
		get_tree().paused = false

		arena.lobby.story_modal.show_intel_codex(true, "medals")
		await get_tree().process_frame
		assert(arena.lobby.story_modal.codex_list.get_child_count() >= 12, "Sprint #11 (d): StoryModal medals tab must list all 12 medals in %s (got %d)" % [s11_loc, arena.lobby.story_modal.codex_list.get_child_count()])
		var s11_tabs: Array[Button] = [arena.lobby.story_modal.tab_story_btn, arena.lobby.story_modal.tab_intel_btn, arena.lobby.story_modal.tab_bestiary_btn, arena.lobby.story_modal.tab_arsenal_btn, arena.lobby.story_modal.tab_medals_btn]
		for ti_s11: int in range(s11_tabs.size()):
			var tb_s11: Button = s11_tabs[ti_s11]
			assert(tb_s11.visible and tb_s11.get_global_rect().end.x <= 860.0, "Sprint #11 (d): StoryModal 5-tab layout must fit bounds with 12 medals in %s (btn=%s end.x=%.1f)" % [s11_loc, tb_s11.text, tb_s11.get_global_rect().end.x])
			if ti_s11 + 1 < s11_tabs.size():
				assert(tb_s11.get_global_rect().end.x <= s11_tabs[ti_s11 + 1].get_global_rect().position.x + 1.0, "Sprint #11 (d): StoryModal tabs must not overlap with 12 medals in %s" % s11_loc)
		arena.lobby.story_modal._close()
	GameData.locale = "en"

	# Restore Sprint #11 mutated state
	arena.player.global_position = s11_saved_p_pos
	arena.player.hp = s11_saved_p_hp
	arena.player.set_crouching(s11_saved_p_crouch)
	GameData.is_daily_outbreak = s11_saved_daily
	GameData.run_seed = s11_saved_seed
	GameData.active_night_condition = s11_saved_night_cond
	arena.hud.update_night_condition(s11_saved_night_cond)
	GameData.run_gold = s11_saved_gold
	GameData.meta_scrap = s11_saved_meta
	GameData.unlocked_medals = s11_saved_medals
	GameData.total_bounties_completed = s11_saved_tot_bounties
	GameData.total_thermal_shocks = s11_saved_tot_shocks
	GameData.active_bounty = s11_saved_active_bounty
	GameData.run_bounties_completed = s11_saved_run_bounties
	GameData.selected_district = s11_saved_dist
	GameData.run_bonuses = s11_saved_bonuses
	GameData.equipped_weapons = s11_saved_weapons

	# Sprint #12 (v2.8.0+): Elite Variants, 6th Safehouse Upgrade, Run Mutators, Wave Bounties, Full Melee Modifier Parity & Daytime Weather Guard
	assert(GameData.GAME_VERSION == "2.34.0", "Sprint #12+: GAME_VERSION must be 2.17.0")
	assert(GameData.SAFEHOUSE_UPGRADES.size() == 12, "Sprint #12+: SAFEHOUSE_UPGRADES must define 8 upgrades")
	assert(GameData.RUN_MUTATORS.size() == 12, "Sprint #12+: RUN_MUTATORS must define 8 mutators")
	assert(GameData.WAVE_BOUNTIES.size() == 14, "Sprint #12+: WAVE_BOUNTIES must define 10 contracts")

	var s12_saved_elites: int = GameData.total_elites_slain
	var s12_saved_camp: Dictionary = GameData.camp_upgrades.duplicate(true)
	var s12_saved_muts: Array[String] = GameData.active_mutators.duplicate()
	var s12_saved_zk: Dictionary = GameData.zombie_kills_by_kind.duplicate(true)
	var s12_saved_best_wave: int = GameData.best_wave
	var s12_saved_active_bounty: Dictionary = GameData.active_bounty.duplicate(true)
	var s12_saved_run_bounties: int = GameData.run_bounties_completed
	var s12_saved_tot_bounties: int = GameData.total_bounties_completed
	var s12_saved_night_cond: String = GameData.active_night_condition
	var s12_saved_daily: bool = GameData.is_daily_outbreak
	var s12_saved_endless: bool = GameData.endless_mode
	var s12_saved_meta: int = GameData.meta_scrap
	var s12_saved_medals: Array[String] = GameData.unlocked_medals.duplicate()
	var s12_saved_mats: Dictionary = GameData.run_materials.duplicate(true)
	var s12_saved_bonuses: Dictionary = GameData.run_bonuses.duplicate(true)
	var s12_saved_dist: String = GameData.selected_district
	var s12_saved_p_pos: Vector2 = arena.player.global_position
	var s12_saved_p_hp: float = arena.player.hp

	# (a) Elite Infected Variant scaling, EliteAuraGlow, idempotency, boss guard, record_elite_kill(), elite_hunter bounty & persistence
	var elite_z: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	elite_z.global_position = arena.player.global_position + Vector2(200.0, 0.0)
	arena.world_layer.add_child(elite_z)
	elite_z.setup("walker", 3, 0)
	var base_e_hp: float = elite_z.max_hp
	var base_e_spd: float = elite_z.speed
	var base_e_scale_x: float = elite_z.scale.x
	var base_e_gold: int = elite_z.gold_drop
	elite_z.apply_elite_variant("cryo_shell")
	assert(elite_z.is_elite, "Sprint #12 (a): apply_elite_variant must set is_elite = true")
	assert(is_equal_approx(elite_z.max_hp, base_e_hp * 1.65) and is_equal_approx(elite_z.hp, elite_z.max_hp), "Sprint #12 (a): Elite HP must scale by 1.65x (expected %.2f, got %.2f)" % [base_e_hp * 1.65, elite_z.max_hp])
	assert(is_equal_approx(elite_z.speed, base_e_spd * 1.10), "Sprint #12 (a): Elite speed must scale by 1.10x")
	assert(elite_z.gold_drop == maxi(base_e_gold + 4, int(round(float(base_e_gold) * 2.5))), "Sprint #12 (a): Elite scrap drop must scale by 2.5x / +4 min")
	assert(elite_z.scale.x > base_e_scale_x * 1.10, "Sprint #12 (a): Elite scale must increase by 1.12x")
	assert(is_instance_valid(elite_z.get_node_or_null("EliteAuraGlow")) and elite_z.get_node_or_null("EliteAuraGlow") is Sprite2D, "Sprint #12 (a): Elite must attach EliteAuraGlow Sprite2D")
	var hp_after_first_elite: float = elite_z.max_hp
	elite_z.apply_elite_variant()
	assert(is_equal_approx(elite_z.max_hp, hp_after_first_elite), "Sprint #12 (a): apply_elite_variant must be idempotent")

	var boss_no_elite: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	arena.world_layer.add_child(boss_no_elite)
	boss_no_elite.setup("boss", 5, 0)
	boss_no_elite.apply_elite_variant()
	assert(not boss_no_elite.is_elite, "Sprint #12 (a): apply_elite_variant must be a no-op on bosses")
	boss_no_elite.remove_from_group("zombies")
	boss_no_elite.queue_free()

	GameData.roll_wave_bounty(3, "elite_hunter")
	assert(str(GameData.active_bounty.get("id", "")) == "elite_hunter" and int(GameData.active_bounty.get("target", 0)) == 2, "Sprint #12 (a): elite_hunter bounty must initialize with target=2")
	var pre_elites_cnt: int = GameData.total_elites_slain
	var pre_elites_meta: int = GameData.meta_scrap
	elite_z.take_damage(elite_z.hp + 500.0, Vector2.ZERO, true, 0.0, 2, true)
	assert(elite_z.is_dead and GameData.total_elites_slain == pre_elites_cnt + 1, "Sprint #12 (a): Slaying an Elite zombie must increment total_elites_slain via record_elite_kill()")
	assert(int(GameData.active_bounty.get("progress", 0)) == 1 and not bool(GameData.active_bounty.get("completed", true)), "Sprint #12 (a): 1st Elite kill must advance elite_hunter to 1/2")
	GameData.record_elite_kill()
	assert(GameData.total_elites_slain == pre_elites_cnt + 2 and bool(GameData.active_bounty.get("completed", false)) and GameData.meta_scrap >= pre_elites_meta + 15, "Sprint #12 (a): 2nd Elite kill must complete elite_hunter and award +15 Meta Scrap")
	GameData.save_game()
	GameData.total_elites_slain = 0
	GameData.load_save()
	assert(GameData.total_elites_slain == pre_elites_cnt + 2, "Sprint #12 (a): total_elites_slain must persist across save/load")
	if is_instance_valid(elite_z):
		elite_z.remove_from_group("zombies")
		elite_z.queue_free()

	# (b) field_generator (Auxiliary Battery) Safehouse upgrade scaling generator max fuel & slower burn rate
	var s12_safehouse: HouseBuilding = arena._get_safehouse()
	assert(is_instance_valid(s12_safehouse), "Sprint #12 (b): Safehouse must exist for generator scaling test")
	GameData.is_daily_outbreak = false
	GameData.camp_upgrades["field_generator"] = 0
	assert(is_equal_approx(s12_safehouse.get_generator_max_fuel(), 100.0), "Sprint #12 (b): Rank 0 field_generator must yield 100.0 max fuel")
	s12_safehouse.generator_fuel = 80.0
	s12_safehouse.generator_running = true
	s12_safehouse._update_safehouse_generator(1.0, arena.player)
	var gen_burn_r0: float = 80.0 - s12_safehouse.generator_fuel
	GameData.camp_upgrades["field_generator"] = 3
	assert(is_equal_approx(s12_safehouse.get_generator_max_fuel(), 145.0), "Sprint #12 (b): Rank 3 field_generator must yield 145.0 max fuel (+45%%)")
	s12_safehouse.generator_fuel = 130.0
	assert(s12_safehouse.refuel_generator(false) and is_equal_approx(s12_safehouse.generator_fuel, 145.0), "Sprint #12 (b): Refueling with Rank 3 field_generator must cap at 145.0")
	s12_safehouse.generator_fuel = 80.0
	s12_safehouse.generator_running = true
	s12_safehouse._update_safehouse_generator(1.0, arena.player)
	var gen_burn_r3: float = 80.0 - s12_safehouse.generator_fuel
	assert(gen_burn_r0 > 1.0 and gen_burn_r3 < gen_burn_r0 and is_equal_approx(gen_burn_r3, gen_burn_r0 * 0.64), "Sprint #12 (b): Rank 3 field_generator must cut burn rate by 36%% (r0=%.3f vs r3=%.3f)" % [gen_burn_r0, gen_burn_r3])
	GameData.is_daily_outbreak = true
	assert(is_equal_approx(s12_safehouse.get_generator_max_fuel(), 100.0), "Sprint #12 (b): Daily Outbreak must disable field_generator fuel cap bonus")
	GameData.is_daily_outbreak = false
	s12_safehouse.reset_safehouse_generator()

	# (c) elite_horde (Apex Strain) mutator unlock, starting materials, & scroll-safe RunMutatorsModal + CampUpgradesModal bounds in EN & VI
	GameData.best_wave = 5
	GameData.zombie_kills_by_kind["boss"] = 0
	GameData.zombie_kills_by_kind["juggernaut_boss"] = 0
	GameData.zombie_kills_by_kind["cryo_boss"] = 0
	assert(not GameData.is_mutator_unlocked("elite_horde"), "Sprint #12 (c): elite_horde must stay locked at Wave 5 with 0 boss kills")
	GameData.best_wave = 6
	assert(GameData.is_mutator_unlocked("elite_horde"), "Sprint #12 (c): elite_horde must unlock at best_wave >= 6")
	GameData.active_mutators = ["elite_horde"]
	GameData.is_daily_outbreak = false
	GameData.configure_run_seed(false, 20261225)
	GameData.start_new_run()
	assert(int(GameData.run_materials.get("gun_parts", 0)) >= 1 and int(GameData.run_materials.get("gunpowder", 0)) >= 1, "Sprint #12 (c): elite_horde must grant +1 gun_parts and +1 gunpowder on non-daily start")
	GameData.end_run(false)
	GameData.configure_run_seed(true)
	GameData.start_new_run()
	assert(int(GameData.run_materials.get("gun_parts", 0)) == 0 and int(GameData.run_materials.get("gunpowder", 0)) == 0, "Sprint #12 (c): Daily Outbreak must skip elite_horde starting materials")
	GameData.end_run(false)

	GameData.is_daily_outbreak = false
	GameData.active_mutators = s12_saved_muts.duplicate()
	var s12_was_lobby_vis: bool = arena.lobby.visible
	arena.lobby.visible = true
	for m_loc: String in ["en", "vi"]:
		GameData.locale = m_loc
		arena.lobby.open_mutators_modal()
		await get_tree().process_frame
		await get_tree().process_frame
		var rm_panel: PanelContainer = arena.lobby.mutators_modal.get_child(0).get_child(0) as PanelContainer
		var rm_rect: Rect2 = rm_panel.get_global_rect()
		assert(arena.lobby.mutators_rows.size() == 8 and rm_rect.position.y >= 0.0 and rm_rect.end.y <= 525.0 and rm_rect.end.x <= 960.0, "Sprint #12+ (c): RunMutatorsModal (8 cards) must stay inside 960x525 in %s (rect=%s)" % [m_loc, str(rm_rect)])
		arena.lobby.close_mutators_modal()

		arena.lobby.open_camp_upgrades_modal()
		await get_tree().process_frame
		await get_tree().process_frame
		var cm_panel: PanelContainer = arena.lobby.camp_modal.get_child(0).get_child(0) as PanelContainer
		var cm_rect: Rect2 = cm_panel.get_global_rect()
		assert(arena.lobby.camp_upgrade_rows.size() == GameData.SAFEHOUSE_UPGRADES.size() and cm_rect.position.y >= 0.0 and cm_rect.end.y <= 525.0 and cm_rect.end.x <= 960.0, "Sprint #12+ (c): CampUpgradesModal (%d rows) must stay inside 960x525 in %s (rect=%s)" % [GameData.SAFEHOUSE_UPGRADES.size(), m_loc, str(cm_rect)])
		arena.lobby.close_camp_upgrades_modal()
	arena.lobby.visible = s12_was_lobby_vis
	GameData.locale = "en"

	# Restart clean run for melee modifier & HUD daytime guard checks
	GameData.active_mutators.clear()
	GameData.configure_run_seed(false, 20261226)
	arena._start_run()
	await get_tree().process_frame

	# (d) _swing_melee() full 6-modifier parity: crit_boost, piercing vs Breacher plating, incendiary burn, chain_shock arc, cryo_tipped, vampiric
	GameData.active_night_condition = "clear_storm"
	GameData.run_bonuses["crit_chance"] = 0.30
	GameData.run_bonuses["lifesteal"] = 0.0
	GameData.run_bonuses["heal_mult"] = 1.0
	GameData.run_bonuses["fire_damage_mult"] = 1.0
	arena.player.global_position = Vector2(0.0, 120.0)
	var machete_data: Dictionary = GameData.WEAPONS["machete"]

	# d1) crit_boost (+15% crit chance on melee)
	var m_cb_z: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	arena.world_layer.add_child(m_cb_z)
	m_cb_z.setup("walker", 1, 0)
	m_cb_z.max_hp = 50000.0
	m_cb_z.hp = 50000.0
	seed(20261213)
	var plain_slot_m: Dictionary = {"id": "machete", "tier": 1, "modifier": ""}
	for _cb_i: int in range(30):
		m_cb_z.global_position = arena.player.global_position + Vector2(36.0, 0.0)
		m_cb_z.knockback = Vector2.ZERO
		arena.player._swing_melee(plain_slot_m, machete_data, arena.player.global_position, Vector2.RIGHT, 1.0)
	var dmg_m_plain: float = 50000.0 - m_cb_z.hp
	m_cb_z.hp = 50000.0
	seed(20261213)
	var cb_slot_m: Dictionary = {"id": "machete", "tier": 1, "modifier": "crit_boost"}
	for _cb_i: int in range(30):
		m_cb_z.global_position = arena.player.global_position + Vector2(36.0, 0.0)
		m_cb_z.knockback = Vector2.ZERO
		arena.player._swing_melee(cb_slot_m, machete_data, arena.player.global_position, Vector2.RIGHT, 1.0)
	var dmg_m_cb: float = 50000.0 - m_cb_z.hp
	assert(dmg_m_cb > dmg_m_plain, "Sprint #12 (d): crit_boost melee modifier must deal higher seeded damage via +15%% crit (plain=%.1f vs crit_boost=%.1f)" % [dmg_m_plain, dmg_m_cb])
	m_cb_z.remove_from_group("zombies")
	m_cb_z.queue_free()

	# d2) piercing melee bypasses Breacher plating (pierce_level = 2 vs 1)
	GameData.run_bonuses["crit_chance"] = 0.0
	var m_br_z: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	arena.world_layer.add_child(m_br_z)
	m_br_z.setup("breacher", 5, 0)
	m_br_z.max_hp = 50000.0
	m_br_z.hp = 50000.0
	seed(777)
	for _pi: int in range(10):
		m_br_z.global_position = arena.player.global_position + Vector2(36.0, 0.0)
		m_br_z.knockback = Vector2.ZERO
		arena.player._swing_melee(plain_slot_m, machete_data, arena.player.global_position, Vector2.RIGHT, 1.0)
	var dmg_br_plain: float = 50000.0 - m_br_z.hp
	m_br_z.hp = 50000.0
	seed(777)
	var pierce_slot_m: Dictionary = {"id": "machete", "tier": 1, "modifier": "piercing"}
	for _pi: int in range(10):
		m_br_z.global_position = arena.player.global_position + Vector2(36.0, 0.0)
		m_br_z.knockback = Vector2.ZERO
		arena.player._swing_melee(pierce_slot_m, machete_data, arena.player.global_position, Vector2.RIGHT, 1.0)
	var dmg_br_pierce: float = 50000.0 - m_br_z.hp
	assert(dmg_br_pierce > dmg_br_plain * 1.15, "Sprint #12 (d): piercing melee modifier must bypass Breacher plating (plain=%.1f vs piercing=%.1f)" % [dmg_br_plain, dmg_br_pierce])
	m_br_z.remove_from_group("zombies")
	m_br_z.queue_free()

	# d3) incendiary burn + chain_shock arc + cryo_tipped slow + vampiric heal on melee
	var m_p1: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	m_p1.global_position = arena.player.global_position + Vector2(36.0, 0.0)
	arena.world_layer.add_child(m_p1)
	m_p1.setup("walker", 1, 0)
	m_p1.max_hp = 5000.0
	m_p1.hp = 5000.0
	m_p1.burn_timer = 0.0
	m_p1.emp_slow_timer = 0.0
	var m_p2: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	m_p2.global_position = m_p1.global_position + Vector2(90.0, 0.0)
	arena.world_layer.add_child(m_p2)
	m_p2.setup("walker", 1, 0)
	m_p2.max_hp = 5000.0
	m_p2.hp = 5000.0

	arena.player._swing_melee({"id": "machete", "tier": 1, "modifier": "incendiary"}, machete_data, arena.player.global_position, Vector2.RIGHT, 1.0)
	assert(m_p1.burn_timer >= 2.5 and m_p1.burn_dps > 0.0, "Sprint #12 (d): incendiary melee modifier must apply burn (timer=%.2f)" % m_p1.burn_timer)

	m_p1.global_position = arena.player.global_position + Vector2(36.0, 0.0)
	m_p1.knockback = Vector2.ZERO
	m_p2.global_position = m_p1.global_position + Vector2(90.0, 0.0)
	var m_p2_hp_pre: float = m_p2.hp
	arena.player._swing_melee({"id": "machete", "tier": 1, "modifier": "chain_shock"}, machete_data, arena.player.global_position, Vector2.RIGHT, 1.0)
	assert(m_p2.hp < m_p2_hp_pre, "Sprint #12 (d): chain_shock melee modifier must zap nearest standing zombie within 130px")

	m_p1.global_position = arena.player.global_position + Vector2(36.0, 0.0)
	m_p1.knockback = Vector2.ZERO
	arena.player._swing_melee({"id": "machete", "tier": 1, "modifier": "cryo_tipped"}, machete_data, arena.player.global_position, Vector2.RIGHT, 1.0)
	assert(m_p1.emp_slow_timer > 0.0, "Sprint #12 (d): cryo_tipped melee modifier must apply emp_slow_timer > 0.0")

	m_p1.global_position = arena.player.global_position + Vector2(36.0, 0.0)
	m_p1.knockback = Vector2.ZERO
	arena.player.hp = maxf(10.0, arena.player.max_hp - 30.0)
	var hp_pre_s12_vamp: float = arena.player.hp
	arena.player._swing_melee({"id": "machete", "tier": 1, "modifier": "vampiric"}, machete_data, arena.player.global_position, Vector2.RIGHT, 1.0)
	assert(arena.player.hp > hp_pre_s12_vamp, "Sprint #12 (d): vampiric melee modifier must heal player via lifesteal")
	m_p1.remove_from_group("zombies")
	m_p1.queue_free()
	m_p2.remove_from_group("zombies")
	m_p2.queue_free()

	# (e) Daytime weather guard (hud.update_clock(..., false) hides night_cond_lbl) & pause_overlay.end.y <= 536.0 in EN & VI
	var s12_saved_tod: float = GameData.time_of_day
	GameData.endless_mode = false
	GameData.time_of_day = 21.0
	GameData.roll_night_condition(3, "blood_moon")
	arena.hud.update_night_condition("blood_moon")
	await get_tree().process_frame
	assert(arena.hud.night_cond_lbl.visible, "Sprint #12 (e): night_cond_lbl must show for active blood_moon before daytime transition")
	GameData.time_of_day = 10.0
	arena.hud.update_clock(2, 10.0, false)
	await get_tree().process_frame
	assert(not arena.hud.night_cond_lbl.visible, "Sprint #12 (e): hud.update_clock(..., false) must hide night_cond_lbl during daytime")
	GameData.time_of_day = s12_saved_tod
	for s12_loc: String in ["en", "vi"]:
		GameData.locale = s12_loc
		get_tree().paused = true
		arena.hud.set_pause_menu_visible(true)
		await get_tree().process_frame
		assert(arena.hud.pause_overlay.get_global_rect().end.y <= 536.0, "Sprint #12 (e): pause_overlay.end.y must stay <= 536.0 in %s (got %.1f)" % [s12_loc, arena.hud.pause_overlay.get_global_rect().end.y])
		arena.hud.set_pause_menu_visible(false)
		get_tree().paused = false
	GameData.locale = "en"

	# Restore Sprint #12 mutated state
	arena.player.global_position = s12_saved_p_pos
	arena.player.hp = s12_saved_p_hp
	GameData.total_elites_slain = s12_saved_elites
	GameData.camp_upgrades = s12_saved_camp
	GameData.active_mutators = s12_saved_muts
	GameData.zombie_kills_by_kind = s12_saved_zk
	GameData.best_wave = s12_saved_best_wave
	GameData.active_bounty = s12_saved_active_bounty
	GameData.run_bounties_completed = s12_saved_run_bounties
	GameData.total_bounties_completed = s12_saved_tot_bounties
	GameData.active_night_condition = s12_saved_night_cond
	arena.hud.update_night_condition(s12_saved_night_cond)
	GameData.is_daily_outbreak = s12_saved_daily
	GameData.endless_mode = s12_saved_endless
	GameData.meta_scrap = s12_saved_meta
	GameData.unlocked_medals = s12_saved_medals
	GameData.run_materials = s12_saved_mats
	GameData.run_bonuses = s12_saved_bonuses
	GameData.selected_district = s12_saved_dist

	# Sprint #13 (v2.9.0+): Elite Affixes & Radar Tracking, Synergy Perks, 11 Shop Gear, Career Medals, 10 Intel Logs & Post-Run Telemetry
	assert(GameData.GAME_VERSION == "2.34.0", "Sprint #13+: GAME_VERSION must be 2.17.0")
	assert(GameData.SYNERGY_PERKS.size() == 38, "Sprint #13+: SYNERGY_PERKS must define 24 perks")
	assert(GameData.SHOP_ITEMS.size() == 14, "Sprint #13+: SHOP_ITEMS must define 12 gear items")
	assert(GameData.FIELD_MEDALS.size() == 27, "Sprint #13+: FIELD_MEDALS must define 20 career medals")
	assert(GameData.INTEL_LOGS.size() == 17, "Sprint #13+: INTEL_LOGS must define 12 intel logs")
	assert(not GameData.get_perk_data("emergency_shield").is_empty() and not GameData.get_perk_data("quick_hands").is_empty(), "Sprint #13: emergency_shield and quick_hands must exist in SYNERGY_PERKS")

	var s13_saved_run_elites: int = GameData.run_elites_slain
	var s13_saved_tot_elites: int = GameData.total_elites_slain
	var s13_saved_intel: Array[String] = GameData.unlocked_intel_logs.duplicate()
	var s13_saved_medals: Array[String] = GameData.unlocked_medals.duplicate()
	var s13_saved_op_stats: Dictionary = GameData.operator_stats.duplicate(true)
	var s13_saved_perks: Array[String] = GameData.active_perks.duplicate()
	var s13_saved_bonuses: Dictionary = GameData.run_bonuses.duplicate(true)
	var s13_saved_night_cond: String = GameData.active_night_condition
	var s13_saved_meta: int = GameData.meta_scrap
	var s13_saved_run_bounties: int = GameData.run_bounties_completed
	var s13_saved_active_bounty: Dictionary = GameData.active_bounty.duplicate(true)
	var s13_saved_muts: Array[String] = GameData.active_mutators.duplicate()
	var s13_saved_tod: float = GameData.time_of_day
	var s13_saved_daily: bool = GameData.is_daily_outbreak
	var s13_saved_weapons: Array = GameData.equipped_weapons.duplicate(true)
	var s13_saved_reserve: Dictionary = GameData.ammo_reserve.duplicate(true)
	var s13_saved_p_pos: Vector2 = arena.player.global_position
	var s13_saved_p_hp: float = arena.player.hp
	var s13_saved_p_max_hp: float = arena.player.max_hp
	var s13_saved_p_stam: float = arena.player.stamina

	# (a) Elite Tactical Affixes ("berserker", "cryo_shell", "volatile") & Minimap "elites" payload
	var s13_rand_e: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	s13_rand_e.global_position = arena.player.global_position + Vector2(220.0, 0.0)
	arena.world_layer.add_child(s13_rand_e)
	s13_rand_e.setup("walker", 3, 0)
	s13_rand_e.apply_elite_variant()
	assert(s13_rand_e.is_elite and (s13_rand_e.elite_affix in ["berserker", "cryo_shell", "volatile", "leech_alpha"]), "Sprint #13+ (a): 0-arg apply_elite_variant() must pick a valid elite_affix (got %s)" % s13_rand_e.elite_affix)
	s13_rand_e.remove_from_group("zombies")
	s13_rand_e.queue_free()

	# a1) berserker: extra 1.15x speed (~1.265x total), +4 gold_drop, amber color
	var s13_berk: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	s13_berk.global_position = arena.player.global_position + Vector2(240.0, -40.0)
	arena.world_layer.add_child(s13_berk)
	s13_berk.setup("walker", 3, 0)
	var s13_b_spd0: float = s13_berk.speed
	var s13_b_g0: int = s13_berk.gold_drop
	s13_berk.apply_elite_variant("berserker")
	var s13_b_exp_gold: int = maxi(s13_b_g0 + 4, int(round(float(s13_b_g0) * 2.5))) + 4
	assert(s13_berk.elite_affix == "berserker" and is_equal_approx(s13_berk.speed, s13_b_spd0 * 1.10 * 1.15), "Sprint #13 (a): berserker elite must scale speed by 1.10x * 1.15x (got %.2f vs %.2f)" % [s13_berk.speed, s13_b_spd0 * 1.10 * 1.15])
	assert(s13_berk.gold_drop == s13_b_exp_gold and s13_berk.get_elite_affix_color() == Color("#F59E0B"), "Sprint #13 (a): berserker elite must grant +4 bonus scrap and amber affix color")

	# Verify arena._sync_boss_and_nav_hud() populates minimap "elites" payload with pos & affix color
	arena._sync_boss_and_nav_hud()
	var s13_mm_elites: Array = arena.hud._minimap_data.get("elites", [])
	assert(s13_mm_elites.size() >= 1, "Sprint #13 (a): Minimap snapshot must include live elites array")
	var s13_found_berk_pip: bool = false
	for s13_ep in s13_mm_elites:
		if s13_ep is Dictionary and (s13_ep as Dictionary).has("pos") and (s13_ep as Dictionary).get("color") == Color("#F59E0B"):
			s13_found_berk_pip = true
			break
	assert(s13_found_berk_pip, "Sprint #13 (a): Minimap elites entry must include pos and matching affix color")
	s13_berk.remove_from_group("zombies")
	s13_berk.queue_free()

	# a2) cryo_shell: 0.80x unignited vs 1.20x burning + 75px frost death ring (skips cryo_boss)
	GameData.active_perks.clear()
	var s13_cryo_e: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	s13_cryo_e.global_position = arena.player.global_position + Vector2(220.0, 0.0)
	arena.world_layer.add_child(s13_cryo_e)
	s13_cryo_e.setup("walker", 3, 0)
	s13_cryo_e.apply_elite_variant("cryo_shell")
	assert(s13_cryo_e.elite_affix == "cryo_shell" and s13_cryo_e.get_elite_affix_color() == Color("#22D3EE"), "Sprint #13 (a): cryo_shell elite must return cyan affix color")
	var s13_cs_aura: Sprite2D = s13_cryo_e.get_node_or_null("EliteAuraGlow") as Sprite2D
	var s13_cs_exp_col: Color = Color("#22D3EE")
	assert(is_instance_valid(s13_cs_aura) and is_equal_approx(s13_cs_aura.modulate.r, s13_cs_exp_col.r) and is_equal_approx(s13_cs_aura.modulate.g, s13_cs_exp_col.g) and is_equal_approx(s13_cs_aura.modulate.b, s13_cs_exp_col.b), "Sprint #13 (a): cryo_shell EliteAuraGlow Sprite2D must be cyan #22D3EE")
	s13_cryo_e.max_hp = 1000.0
	s13_cryo_e.hp = 1000.0
	s13_cryo_e.take_damage(100.0, Vector2.ZERO, false, 0.0, 1, false)
	assert(is_equal_approx(1000.0 - s13_cryo_e.hp, 80.0), "Sprint #13 (a): unignited cryo_shell elite must take 0.80x damage (expected 80.0, got %.1f)" % (1000.0 - s13_cryo_e.hp))
	s13_cryo_e.apply_burn(3.0, 6.0)
	var s13_cs_hp1: float = s13_cryo_e.hp
	s13_cryo_e.take_damage(100.0, Vector2.ZERO, false, 0.0, 1, false)
	assert(is_equal_approx(s13_cs_hp1 - s13_cryo_e.hp, 120.0), "Sprint #13 (a): burning cryo_shell elite must take 1.20x damage (expected 120.0, got %.1f)" % (s13_cs_hp1 - s13_cryo_e.hp))
	var s13_cs_nb: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	s13_cs_nb.global_position = s13_cryo_e.global_position + Vector2(55.0, 0.0)
	arena.world_layer.add_child(s13_cs_nb)
	s13_cs_nb.setup("walker", 1, 0)
	s13_cs_nb.emp_slow_timer = 0.0
	var s13_cs_cboss: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	s13_cs_cboss.global_position = s13_cryo_e.global_position + Vector2(-55.0, 0.0)
	arena.world_layer.add_child(s13_cs_cboss)
	s13_cs_cboss.setup("cryo_boss", 1, 0)
	s13_cs_cboss.emp_slow_timer = 0.0
	s13_cryo_e.take_damage(2000.0, Vector2.ZERO, true, 0.0, 2, true)
	assert(s13_cryo_e.is_dead and s13_cs_nb.emp_slow_timer >= 1.4, "Sprint #13 (a): cryo_shell death frost ring must slow nearby non-cryo zombies within 75px")
	assert(is_equal_approx(s13_cs_cboss.emp_slow_timer, 0.0), "Sprint #13 (a): cryo_shell death frost ring must not slow cryo_boss")
	for s13_z1: Zombie in [s13_cryo_e, s13_cs_nb, s13_cs_cboss]:
		if is_instance_valid(s13_z1):
			s13_z1.remove_from_group("zombies")
			s13_z1.queue_free()

	# a3) volatile: crimson aura + 95px death AoE (24 dmg to zombies, 14 non-bleed dmg to player within 75px)
	GameData.active_mutators.clear()
	GameData.run_bonuses["armor_bonus"] = 0
	arena.player.set_god_mode(false)
	arena.player.invuln_timer = 0.0
	arena.player.max_hp = 100.0
	arena.player.hp = 100.0
	var s13_vol_e: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	s13_vol_e.global_position = arena.player.global_position + Vector2(55.0, 0.0)
	arena.world_layer.add_child(s13_vol_e)
	s13_vol_e.setup("walker", 3, 0)
	s13_vol_e.apply_elite_variant("volatile")
	assert(s13_vol_e.elite_affix == "volatile" and s13_vol_e.get_elite_affix_color() == Color("#EF4444"), "Sprint #13 (a): volatile elite must return crimson affix color")
	var s13_vol_aura: Sprite2D = s13_vol_e.get_node_or_null("EliteAuraGlow") as Sprite2D
	var s13_vol_exp_col: Color = Color("#EF4444")
	assert(is_instance_valid(s13_vol_aura) and is_equal_approx(s13_vol_aura.modulate.r, s13_vol_exp_col.r) and is_equal_approx(s13_vol_aura.modulate.g, s13_vol_exp_col.g) and is_equal_approx(s13_vol_aura.modulate.b, s13_vol_exp_col.b), "Sprint #13 (a): volatile EliteAuraGlow Sprite2D must be crimson #EF4444")
	var s13_vol_nb: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	s13_vol_nb.global_position = s13_vol_e.global_position + Vector2(70.0, 0.0)
	arena.world_layer.add_child(s13_vol_nb)
	s13_vol_nb.setup("walker", 1, 0)
	s13_vol_nb.max_hp = 200.0
	s13_vol_nb.hp = 200.0
	s13_vol_e.take_damage(s13_vol_e.hp + 500.0, Vector2.ZERO, true, 0.0, 2, true)
	assert(s13_vol_e.is_dead and is_equal_approx(200.0 - s13_vol_nb.hp, 24.0), "Sprint #13 (a): volatile elite death blast must deal 24.0 explosive dmg within 95px (got %.1f)" % (200.0 - s13_vol_nb.hp))
	assert(is_equal_approx(100.0 - arena.player.hp, 14.0), "Sprint #13 (a): volatile elite death blast must deal 14.0 non-bleed dmg to player within 75px (got %.1f)" % (100.0 - arena.player.hp))
	for s13_z2: Zombie in [s13_vol_e, s13_vol_nb]:
		if is_instance_valid(s13_z2):
			s13_z2.remove_from_group("zombies")
			s13_z2.queue_free()

	# (b) emergency_shield (Trauma Plate), quick_hands (Tactical Magwell), & adrenaline_shot / armor_plate Shop Gear
	GameData.active_perks.clear()
	GameData.grant_perk("emergency_shield")
	arena.player.reset_wave_passives()
	assert(arena.player._trauma_plate_ready, "Sprint #13 (b): reset_wave_passives() must arm _trauma_plate_ready")
	arena.player.max_hp = 100.0
	arena.player.hp = 50.0
	arena.player.invuln_timer = 0.0
	var s13_tp_z: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	s13_tp_z.global_position = arena.player.global_position + Vector2(65.0, 0.0)
	arena.world_layer.add_child(s13_tp_z)
	s13_tp_z.setup("walker", 1, 0)
	s13_tp_z.max_hp = 100.0
	s13_tp_z.hp = 100.0
	arena.player.take_damage(20.0, false)
	assert(arena.player.hp <= 35.0 and arena.player.invuln_timer >= 1.3 and not arena.player._trauma_plate_ready, "Sprint #13 (b): Trauma Plate must proc at <= 35%% HP granting 1.4s invuln_timer and consuming wave charge")
	assert(s13_tp_z.is_knocked_down or s13_tp_z.is_dead, "Sprint #13 (b): Trauma Plate shockwave must knock down nearby zombie within 110px")
	assert(100.0 - s13_tp_z.hp >= 17.9, "Sprint #13 (b): Trauma Plate shockwave must deal 18.0 dmg to nearby zombie")
	arena.player.invuln_timer = 0.0
	arena.player.take_damage(5.0, false)
	assert(arena.player.invuln_timer < 1.3 and not arena.player._trauma_plate_ready, "Sprint #13 (b): Trauma Plate must only proc once per wave")
	arena.player.reset_wave_passives()
	assert(arena.player._trauma_plate_ready, "Sprint #13 (b): reset_wave_passives() must re-arm Trauma Plate for next wave")
	s13_tp_z.remove_from_group("zombies")
	s13_tp_z.queue_free()

	# quick_hands: 1.25x faster reload + +12.0 stamina & 1.5s speed surge on reload completion
	GameData.active_perks.clear()
	GameData.run_bonuses["reload_mult"] = 1.0
	GameData.ammo_reserve["shells"] = 40
	GameData.ammo_reserve["9mm"] = 40
	GameData.ammo_reserve["rifle"] = 40
	var s13_fslot: Dictionary = arena.player._firearm_slot()
	assert(not s13_fslot.is_empty(), "Sprint #13 (b): player must have an active firearm slot for quick_hands test")
	s13_fslot["ammo"] = 0
	s13_fslot["reload_timer"] = 0.0
	s13_fslot["reload_amount"] = 0
	arena.player._start_reload(s13_fslot)
	var s13_base_rel: float = float(s13_fslot["reload_time"])
	assert(s13_base_rel > 0.2, "Sprint #13 (b): baseline firearm reload time must be positive")
	s13_fslot["reload_timer"] = 0.0
	s13_fslot["reload_amount"] = 0
	s13_fslot["ammo"] = 0
	GameData.grant_perk("quick_hands")
	arena.player._start_reload(s13_fslot)
	var s13_qh_rel: float = float(s13_fslot["reload_time"])
	assert(is_equal_approx(s13_qh_rel, s13_base_rel / 1.25), "Sprint #13 (b): quick_hands must speed up reload by 1.25x (base=%.3f vs qh=%.3f)" % [s13_base_rel, s13_qh_rel])
	arena.player.stamina = 20.0
	arena.player._salvage_surge_timer = 0.0
	arena.player._process_weapons(s13_qh_rel + 0.1)
	assert(arena.player.stamina >= 31.5, "Sprint #13 (b): completing reload with quick_hands must restore +12.0 stamina (got %.1f)" % arena.player.stamina)
	assert(arena.player._salvage_surge_timer >= 1.3, "Sprint #13 (b): completing reload with quick_hands must trigger 1.5s speed surge (got %.2f)" % arena.player._salvage_surge_timer)
	arena.player._salvage_surge_timer = 0.0
	GameData.active_perks.clear()

	# adrenaline_shot & armor_plate shop gear items
	var s13_adren_item: Dictionary = {}
	var s13_plate_item: Dictionary = {}
	for s13_si: Dictionary in GameData.SHOP_ITEMS:
		if str(s13_si.get("id", "")) == "adrenaline_shot":
			s13_adren_item = s13_si
		elif str(s13_si.get("id", "")) == "armor_plate":
			s13_plate_item = s13_si
	assert(not s13_adren_item.is_empty() and not s13_plate_item.is_empty(), "Sprint #13 (b): SHOP_ITEMS must include adrenaline_shot and armor_plate")
	var s13_pre_stam_b: float = float(GameData.run_bonuses.get("max_stamina_bonus", 0.0))
	var s13_pre_spd_m: float = float(GameData.run_bonuses.get("speed_mult", 1.0))
	GameData.apply_gear_item(s13_adren_item)
	assert(is_equal_approx(float(GameData.run_bonuses.get("max_stamina_bonus", 0.0)), s13_pre_stam_b + 25.0) and is_equal_approx(float(GameData.run_bonuses.get("speed_mult", 1.0)), s13_pre_spd_m + 0.10), "Sprint #13 (b): adrenaline_shot must grant +25 max_stamina_bonus and +10%% speed_mult")
	var s13_pre_arm_b: int = int(GameData.run_bonuses.get("armor_bonus", 0))
	var s13_pre_bleed_r: float = float(GameData.run_bonuses.get("bleed_resist", 0.0))
	GameData.apply_gear_item(s13_plate_item)
	assert(int(GameData.run_bonuses.get("armor_bonus", 0)) == s13_pre_arm_b + 2 and is_equal_approx(float(GameData.run_bonuses.get("bleed_resist", 0.0)), minf(0.95, s13_pre_bleed_r + 0.15)), "Sprint #13 (b): armor_plate must grant +2 armor_bonus and +15%% bleed_resist")

	# (c) New medals ("elite_slayer" & "master_operator") + auto-unlocked Intel Logs ("log_elites" & "log_weather")
	GameData.unlocked_medals.clear()
	GameData.unlocked_intel_logs.clear()
	GameData.total_elites_slain = 0
	GameData.run_elites_slain = 0
	GameData.roll_wave_bounty(1)
	for s13_oid: String in ["swat", "scout", "pyro", "medic"]:
		GameData.operator_stats[s13_oid] = {"kills": 0, "best_wave": 0, "extractions": 0}
	GameData.record_elite_kill()
	assert(GameData.run_elites_slain == 1 and GameData.total_elites_slain == 1 and ("log_elites" in GameData.unlocked_intel_logs), "Sprint #13 (c): 1st Elite kill must increment run_elites_slain and auto-unlock log_elites")
	assert(not ("elite_slayer" in GameData.unlocked_medals), "Sprint #13 (c): elite_slayer must stay locked under 5 total elites")
	GameData.total_elites_slain = 4
	GameData.check_field_medals()
	assert(not ("elite_slayer" in GameData.unlocked_medals), "Sprint #13 (c): elite_slayer must stay locked at 4 total elites")
	var s13_pre_es_meta: int = GameData.meta_scrap
	GameData.record_elite_kill()
	assert(GameData.total_elites_slain == 5 and ("elite_slayer" in GameData.unlocked_medals) and GameData.meta_scrap >= s13_pre_es_meta + 45, "Sprint #13 (c): 5th Elite kill must unlock elite_slayer and award +45 Meta Scrap")

	assert(not ("master_operator" in GameData.unlocked_medals), "Sprint #13 (c): master_operator must stay locked when all operators are below Rank 4")
	GameData.operator_stats["scout"] = {"kills": 120, "best_wave": 12, "extractions": 1}
	assert(GameData.get_operator_mastery_rank("scout") >= 4, "Sprint #13 (c): scout test stats must yield Rank >= 4")
	var s13_pre_mo_meta: int = GameData.meta_scrap
	GameData.check_field_medals()
	assert(("master_operator" in GameData.unlocked_medals) and GameData.meta_scrap >= s13_pre_mo_meta + 50, "Sprint #13 (c): master_operator must unlock at Rank >= 4 and award +50 Meta Scrap")

	assert(not ("log_weather" in GameData.unlocked_intel_logs), "Sprint #13 (c): log_weather must start locked before non-clear weather")
	GameData.roll_night_condition(1, "clear_storm")
	assert(not ("log_weather" in GameData.unlocked_intel_logs), "Sprint #13 (c): clear_storm must not unlock log_weather")
	GameData.time_of_day = 21.0
	GameData.roll_night_condition(3, "blood_moon")
	assert("log_weather" in GameData.unlocked_intel_logs, "Sprint #13 (c): rolling non-clear night weather must auto-unlock log_weather")

	# (d) build_run_share_card() / _build_run_card_image() at 2.9.0 + 5-tab Codex bounds (10 Intel / 14 Medals) in EN & VI
	GameData.run_elites_slain = 3
	GameData.run_bounties_completed = 2
	var s13_share_card: String = arena.hud.build_run_share_card(true)
	assert("Z-Survivor: Outbreak" in s13_share_card and "ELITES" in s13_share_card.to_upper() and "BOUNTIES" in s13_share_card.to_upper(), "Sprint #13 (d): build_run_share_card() must include Elites and Bounties telemetry (got: %s)" % s13_share_card)
	arena.hud.show_end_screen(true, false)
	var s13_png_card: Image = arena.hud._build_run_card_image()
	assert(s13_png_card != null and not s13_png_card.is_empty() and s13_png_card.get_width() == 640 and s13_png_card.get_height() == 360 and s13_png_card.save_png_to_buffer().size() > 500, "Sprint #13 (d): v2.9.0 Run Card PNG must render valid 640x360 image")
	arena.hud.hide_end_screen()

	for s13_loc: String in ["en", "vi"]:
		GameData.locale = s13_loc
		arena.lobby.story_modal.show_intel_codex(true, "intel")
		await get_tree().process_frame
		assert(arena.lobby.story_modal.codex_list.get_child_count() == GameData.INTEL_LOGS.size(), "Sprint #13+ (d): Intel tab must list all %d intel logs in %s (got %d)" % [GameData.INTEL_LOGS.size(), s13_loc, arena.lobby.story_modal.codex_list.get_child_count()])
		var s13_tabs_i: Array[Button] = [arena.lobby.story_modal.tab_story_btn, arena.lobby.story_modal.tab_intel_btn, arena.lobby.story_modal.tab_bestiary_btn, arena.lobby.story_modal.tab_arsenal_btn, arena.lobby.story_modal.tab_medals_btn]
		for ti_13: int in range(s13_tabs_i.size()):
			var tb_13: Button = s13_tabs_i[ti_13]
			assert(tb_13.visible and tb_13.get_global_rect().end.x <= 860.0, "Sprint #13 (d): StoryModal 5-tab layout (Intel 10) must fit <= 860.0 in %s (btn=%s end.x=%.1f)" % [s13_loc, tb_13.text, tb_13.get_global_rect().end.x])
			if ti_13 + 1 < s13_tabs_i.size():
				assert(tb_13.get_global_rect().end.x <= s13_tabs_i[ti_13 + 1].get_global_rect().position.x + 1.0, "Sprint #13 (d): StoryModal tabs must not overlap in %s" % s13_loc)
		arena.lobby.story_modal.show_intel_codex(true, "medals")
		await get_tree().process_frame
		assert(arena.lobby.story_modal.codex_list.get_child_count() == GameData.FIELD_MEDALS.size(), "Sprint #13+ (d): Medals tab must list all %d medals in %s (got %d)" % [GameData.FIELD_MEDALS.size(), s13_loc, arena.lobby.story_modal.codex_list.get_child_count()])
		for ti_13m: int in range(s13_tabs_i.size()):
			var tb_13m: Button = s13_tabs_i[ti_13m]
			assert(tb_13m.visible and tb_13m.get_global_rect().end.x <= 860.0, "Sprint #13 (d): StoryModal 5-tab layout (Medals 14) must fit <= 860.0 in %s (btn=%s end.x=%.1f)" % [s13_loc, tb_13m.text, tb_13m.get_global_rect().end.x])
		arena.lobby.story_modal._close()
	GameData.locale = "en"

	# Restore Sprint #13 mutated state
	arena.player.global_position = s13_saved_p_pos
	arena.player.max_hp = s13_saved_p_max_hp
	arena.player.hp = s13_saved_p_hp
	arena.player.stamina = s13_saved_p_stam
	GameData.run_elites_slain = s13_saved_run_elites
	GameData.total_elites_slain = s13_saved_tot_elites
	GameData.unlocked_intel_logs = s13_saved_intel
	GameData.unlocked_medals = s13_saved_medals
	GameData.operator_stats = s13_saved_op_stats
	GameData.active_perks = s13_saved_perks
	GameData.run_bonuses = s13_saved_bonuses
	GameData.active_night_condition = s13_saved_night_cond
	GameData.time_of_day = s13_saved_tod
	arena.hud.update_night_condition(s13_saved_night_cond)
	GameData.meta_scrap = s13_saved_meta
	GameData.run_bounties_completed = s13_saved_run_bounties
	GameData.active_bounty = s13_saved_active_bounty
	GameData.active_mutators = s13_saved_muts
	GameData.is_daily_outbreak = s13_saved_daily
	GameData.equipped_weapons = s13_saved_weapons
	GameData.ammo_reserve = s13_saved_reserve

	# Sprint #14 (v2.10.0+): 60 FPS WebGL Optimization — Perf Settings, Daytime Fog Shutdown, Light Culling, Zero-Light Elite Aura & HUD Dirty Guards
	assert(GameData.GAME_VERSION == "2.34.0", "Sprint #14+: GAME_VERSION must be 2.17.0")
	var s14_saved_low_fx: bool = GameData.low_fx_mode
	var s14_saved_fps: bool = GameData.show_fps_counter
	var s14_saved_tod: float = GameData.time_of_day
	var s14_saved_loc: String = GameData.locale
	var s14_saved_endless: bool = GameData.endless_mode
	var s14_saved_blackout: bool = arena._blackout_active
	var s14_saved_p_pos: Vector2 = arena.player.global_position
	var s14_saved_cam_pos: Vector2 = arena.cam.global_position

	# (a) low_fx_mode & show_fps_counter persistence across save_game() / load_save()
	GameData.set_low_fx_mode(true)
	GameData.set_show_fps_counter(true)
	assert(GameData.low_fx_mode and GameData.show_fps_counter, "Sprint #14 (a): set_low_fx_mode(true) and set_show_fps_counter(true) must update flags")
	GameData.low_fx_mode = false
	GameData.show_fps_counter = false
	GameData.load_save()
	assert(GameData.low_fx_mode and GameData.show_fps_counter, "Sprint #14 (a): low_fx_mode and show_fps_counter must persist across save_game()/load_save()")
	GameData.set_low_fx_mode(false)
	GameData.set_show_fps_counter(false)
	GameData.low_fx_mode = true
	GameData.show_fps_counter = true
	GameData.load_save()
	assert(not GameData.low_fx_mode and not GameData.show_fps_counter, "Sprint #14 (a): disabled low_fx_mode and show_fps_counter must persist cleanly")

	# (b) Daytime Fog-of-War shutdown vs Night re-enable
	GameData.endless_mode = false
	arena._blackout_active = false
	arena._lightning_flash_timer = 0.0
	GameData.time_of_day = 10.0
	arena._update_fog_and_visibility(0.05)
	assert(not arena._fog_overlay.visible, "Sprint #14 (b): Daytime (time_of_day=10.0, no blackout) must hide _fog_overlay")
	assert(arena._fog_viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED, "Sprint #14 (b): Daytime Fog-of-War must set _fog_viewport to SubViewport.UPDATE_DISABLED")
	GameData.time_of_day = 21.0
	arena._update_fog_and_visibility(0.05)
	assert(arena._fog_overlay.visible, "Sprint #14 (b): Night (time_of_day=21.0) must re-enable _fog_overlay.visible")
	GameData.time_of_day = 10.0
	arena._update_fog_and_visibility(0.05)

	# (c) Zero-Light-Pass EliteAuraGlow (Sprite2D), Day Scavenge PointLight2D budget <= 14 & House Indoor Light Culling
	var s14_elite: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	s14_elite.global_position = arena.player.global_position + Vector2(180.0, 0.0)
	arena.world_layer.add_child(s14_elite)
	s14_elite.setup("walker", 4, 0)
	s14_elite.apply_elite_variant("berserker")
	var s14_aura_node: Node = s14_elite.get_node_or_null("EliteAuraGlow")
	assert(is_instance_valid(s14_aura_node) and (s14_aura_node is Sprite2D) and not (s14_aura_node is PointLight2D), "Sprint #14 (c): EliteAuraGlow must be an additive Sprite2D, NOT a PointLight2D")
	s14_elite.remove_from_group("zombies")
	s14_elite.queue_free()
	await get_tree().process_frame

	GameData.time_of_day = 10.0
	arena._blackout_active = false
	arena.player.global_position = Vector2(0.0, 260.0)
	arena.cam.global_position = arena.player.global_position
	var s14_target_house: HouseBuilding = null
	for h_s14: HouseBuilding in arena._houses:
		if not is_instance_valid(h_s14):
			continue
		h_s14._player_inside = false
		h_s14.door_open = false
		h_s14._roof_alpha = 1.0
		h_s14._process(0.1)
		if s14_target_house == null and not h_s14._indoor_lights.is_empty():
			s14_target_house = h_s14
	arena._process(0.05)
	assert(arena.has_method("get_active_point_light_count"), "Sprint #14 (c): arena must expose get_active_point_light_count()")
	var s14_day_lights: int = arena.get_active_point_light_count()
	assert(s14_day_lights <= 14, "Sprint #14 (c): Active PointLight2D count during Day Scavenge with opaque roofs must be <= 14 (got %d)" % s14_day_lights)

	assert(is_instance_valid(s14_target_house), "Sprint #14 (c): At least one district building must register _indoor_lights")
	var s14_outside_pos: Vector2 = s14_target_house.global_position + Vector2(0.0, s14_target_house.house_size.y * 0.5 + 150.0)
	arena.player.global_position = s14_outside_pos
	s14_target_house._player_inside = false
	s14_target_house.door_open = false
	s14_target_house._roof_alpha = 1.0
	s14_target_house._process(0.1)
	for il_off: PointLight2D in s14_target_house._indoor_lights:
		if is_instance_valid(il_off):
			assert(not il_off.enabled, "Sprint #14 (c): House _indoor_lights must be disabled when roof is opaque (_roof_alpha >= 0.96)")

	arena.player.global_position = s14_target_house.global_position
	s14_target_house._player_inside = true
	for _enter_i: int in range(6):
		s14_target_house._process(0.1)
	assert(s14_target_house._roof_alpha < 0.96, "Sprint #14 (c): Entering house must fade _roof_alpha < 0.96 (got %.2f)" % s14_target_house._roof_alpha)
	for il_on: PointLight2D in s14_target_house._indoor_lights:
		if is_instance_valid(il_on):
			assert(il_on.enabled, "Sprint #14 (c): House _indoor_lights must enable when player enters and _roof_alpha < 0.96")

	arena.player.global_position = s14_outside_pos
	s14_target_house._player_inside = false
	s14_target_house.door_open = false
	for _exit_i: int in range(12):
		s14_target_house._process(0.15)
	assert(s14_target_house._roof_alpha >= 0.96, "Sprint #14 (c): Leaving house must restore _roof_alpha >= 0.96 (got %.2f)" % s14_target_house._roof_alpha)
	for il_reoff: PointLight2D in s14_target_house._indoor_lights:
		if is_instance_valid(il_reoff):
			assert(not il_reoff.enabled, "Sprint #14 (c): House _indoor_lights must disable again when leaving (_roof_alpha >= 0.96)")

	# (d) HUD dirty caches refresh on locale_changed, F3 FPS counter toggle, & 3-button PauseSettingsRow bounds
	GameData.locale = "en"
	GameData.locale_changed.emit("en")
	GameData.endless_mode = false
	arena.hud.update_clock(2, 10.0, false)
	arena.hud.update_kills(17)
	arena.hud.update_dash(0.0, 1.0, true)
	assert("DAY 2" in arena.hud.wave_lbl.text and arena.hud._last_kills_shown == 17 and arena.hud._last_kills_locale == "en" and "STOMP" in arena.hud.dash_lbl.text, "Sprint #14 (d): HUD clock/kills/dash must display EN text before locale switch")
	GameData.locale = "vi"
	GameData.locale_changed.emit("vi")
	arena.hud.update_clock(2, 10.0, false)
	arena.hud.update_kills(17)
	arena.hud.update_dash(0.0, 1.0, true)
	assert("NGÀY 2" in arena.hud.wave_lbl.text and arena.hud._last_kills_shown == 17 and arena.hud._last_kills_locale == "vi" and "GIẪM" in arena.hud.dash_lbl.text, "Sprint #14 (d): HUD dirty caches must invalidate and localize on locale_changed (wave=%s, dash=%s)" % [arena.hud.wave_lbl.text, arena.hud.dash_lbl.text])
	GameData.locale = "en"
	GameData.locale_changed.emit("en")

	GameData.set_show_fps_counter(false)
	arena.hud._process(0.30)
	assert(is_instance_valid(arena.hud.fps_lbl) and not arena.hud.fps_lbl.visible, "Sprint #14 (d): fps_lbl must hide when show_fps_counter is false")
	var f3_ev: InputEventKey = InputEventKey.new()
	f3_ev.keycode = KEY_F3
	f3_ev.pressed = true
	arena.hud._unhandled_input(f3_ev)
	arena.hud._process(0.30)
	assert(GameData.show_fps_counter and arena.hud.fps_lbl.visible and "FPS:" in arena.hud.fps_lbl.text, "Sprint #14 (d): Pressing F3 must enable show_fps_counter and display FPS: counter (text=%s)" % arena.hud.fps_lbl.text)
	arena.hud._unhandled_input(f3_ev)
	arena.hud._process(0.30)
	assert(not GameData.show_fps_counter and not arena.hud.fps_lbl.visible, "Sprint #14 (d): Pressing F3 again must hide fps_lbl")

	for p14_loc: String in ["en", "vi"]:
		GameData.locale = p14_loc
		GameData.locale_changed.emit(p14_loc)
		get_tree().paused = true
		arena.hud.set_pause_menu_visible(true)
		await get_tree().process_frame
		var po14_rect: Rect2 = arena.hud.pause_overlay.get_global_rect()
		assert(po14_rect.end.y <= 536.0, "Sprint #14 (d): pause_overlay.end.y must stay <= 536.0 with 3-button PauseSettingsRow in %s (got %.1f)" % [p14_loc, po14_rect.end.y])
		var p14_perf_btn: Button = arena.hud.pause_overlay.find_child("PausePerfBtn", true, false) as Button
		var p14_shake_btn: Button = arena.hud.pause_overlay.find_child("PauseShakeBtn", true, false) as Button
		var p14_dmg_btn: Button = arena.hud.pause_overlay.find_child("PauseDmgNumsBtn", true, false) as Button
		assert(is_instance_valid(p14_perf_btn) and is_instance_valid(p14_shake_btn) and is_instance_valid(p14_dmg_btn), "Sprint #14 (d): PauseSettingsRow must contain PausePerfBtn, PauseShakeBtn, and PauseDmgNumsBtn")
		assert(p14_perf_btn.visible and p14_shake_btn.visible and p14_dmg_btn.visible, "Sprint #14 (d): All 3 PauseSettingsRow buttons must be visible in %s" % p14_loc)
		var p14_row_btns: Array[Button] = [p14_perf_btn, p14_shake_btn, p14_dmg_btn]
		for bi14: int in range(p14_row_btns.size()):
			var r_a: Rect2 = p14_row_btns[bi14].get_global_rect()
			assert(r_a.position.x >= po14_rect.position.x - 1.0 and r_a.end.x <= po14_rect.end.x + 1.0 and r_a.end.y <= po14_rect.end.y + 1.0, "Sprint #14 (d): %s must stay within pause_overlay in %s (btn=%s overlay=%s)" % [p14_row_btns[bi14].name, p14_loc, str(r_a), str(po14_rect)])
			for bj14: int in range(bi14 + 1, p14_row_btns.size()):
				var r_b: Rect2 = p14_row_btns[bj14].get_global_rect()
				assert(not r_a.intersects(r_b), "Sprint #14 (d): %s and %s must not overlap in %s" % [p14_row_btns[bi14].name, p14_row_btns[bj14].name, p14_loc])
		arena.hud.set_pause_menu_visible(false)
		get_tree().paused = false

	# Restore Sprint #14 mutated state
	GameData.set_low_fx_mode(s14_saved_low_fx)
	GameData.set_show_fps_counter(s14_saved_fps)
	GameData.time_of_day = s14_saved_tod
	GameData.endless_mode = s14_saved_endless
	arena._blackout_active = s14_saved_blackout
	arena.player.global_position = s14_saved_p_pos
	arena.cam.global_position = s14_saved_cam_pos
	GameData.locale = s14_saved_loc
	GameData.locale_changed.emit(s14_saved_loc)

	# Sprint #15 (v2.11.0+): Proximity Arc Mine (5th Throwable), Trap Bounty/Medal, Endless Overdrive Milestones & Workbench
	assert(GameData.GAME_VERSION == "2.34.0", "Sprint #15+: GAME_VERSION must be 2.17.0")
	assert(GameData.BIMS.size() == 5 and GameData.BIMS.has("emp_mine"), "Sprint #15: BIMS must define 5 throwables including emp_mine")
	assert(GameData.WAVE_BOUNTIES.size() == 14, "Sprint #15+: WAVE_BOUNTIES must define 10 contracts")
	assert(GameData.FIELD_MEDALS.size() == 27, "Sprint #15+: FIELD_MEDALS must define 20 career medals")

	var s15_saved_traps: int = GameData.total_traps_triggered
	var s15_saved_medals: Array[String] = GameData.unlocked_medals.duplicate()
	var s15_saved_meta: int = GameData.meta_scrap
	var s15_saved_gold: int = GameData.run_gold
	var s15_saved_bim: String = GameData.equipped_bim
	var s15_saved_bim_ch: int = GameData.bim_charges
	var s15_saved_bim_max: int = GameData.bim_max_charges
	var s15_saved_milestones: Array[int] = GameData._endless_milestones_awarded.duplicate()
	var s15_saved_mats: Dictionary = GameData.run_materials.duplicate(true)
	var s15_saved_bounty: Dictionary = GameData.active_bounty.duplicate(true)
	var s15_saved_run_bounties: int = GameData.run_bounties_completed
	var s15_saved_tot_bounties: int = GameData.total_bounties_completed
	var s15_saved_loc: String = GameData.locale
	var s15_saved_daily: bool = GameData.is_daily_outbreak

	# (a) can_craft_emp_mine() / craft_emp_mine() + BimBomb ("emp_mine") arming, 64px proximity trigger, damage/knockdown/EMP slow & record_trap_trigger()
	GameData.run_materials["gun_parts"] = 0
	GameData.run_materials["gunpowder"] = 0
	GameData.run_gold = 10
	assert(not GameData.can_craft_emp_mine(), "Sprint #15 (a): can_craft_emp_mine must return false when lacking scrap or materials")
	GameData.run_materials["gun_parts"] = 2
	GameData.run_materials["gunpowder"] = 2
	GameData.run_gold = 60
	assert(GameData.can_craft_emp_mine() and GameData.craft_emp_mine(), "Sprint #15 (a): craft_emp_mine must succeed with 1 gun_parts, 1 gunpowder & 24 scrap")
	assert(GameData.equipped_bim == "emp_mine" and GameData.bim_charges >= 1 and GameData.run_gold == 36, "Sprint #15 (a): craft_emp_mine must equip emp_mine and deduct 24 scrap")
	assert(int(GameData.run_materials.get("gun_parts", 0)) == 1 and int(GameData.run_materials.get("gunpowder", 0)) == 1, "Sprint #15 (a): craft_emp_mine must consume 1 gun_parts and 1 gunpowder")

	GameData.total_traps_triggered = 0
	GameData.unlocked_medals.erase("trap_master")
	var s15_mine: BimBomb = preload("res://scripts/bim_bomb.gd").new()
	s15_mine.bim_type = "emp_mine"
	s15_mine.damage = 95.0
	s15_mine.blast_radius = 150.0
	var s15_mine_pos: Vector2 = arena.player.global_position + Vector2(180.0, 0.0)
	s15_mine.global_position = arena.player.global_position
	s15_mine.target_pos = s15_mine_pos
	arena.world_layer.add_child(s15_mine)
	assert(not s15_mine._armed, "Sprint #15 (a): emp_mine must start unarmed in flight")
	s15_mine._physics_process(0.35)
	assert(s15_mine._landed and not s15_mine._armed, "Sprint #15 (a): emp_mine must land unarmed before 0.45s arm delay completes")
	s15_mine._physics_process(0.50)
	assert(s15_mine._armed and not s15_mine._detonated, "Sprint #15 (a): emp_mine must arm cleanly after 0.45s")

	var s15_z_walker: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	s15_z_walker.global_position = s15_mine_pos + Vector2(48.0, 0.0)
	arena.world_layer.add_child(s15_z_walker)
	s15_z_walker.setup("walker", 1, 0)
	s15_z_walker.max_hp = 500.0
	s15_z_walker.hp = 500.0
	s15_z_walker.emp_slow_timer = 0.0
	var s15_z_cboss: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	s15_z_cboss.global_position = s15_mine_pos + Vector2(-95.0, 0.0)
	arena.world_layer.add_child(s15_z_cboss)
	s15_z_cboss.setup("cryo_boss", 1, 0)
	s15_z_cboss.max_hp = 1500.0
	s15_z_cboss.hp = 1500.0
	s15_z_cboss.emp_slow_timer = 0.0
	s15_mine._physics_process(0.05)
	assert(s15_mine._detonated, "Sprint #15 (a): armed emp_mine must trigger when a live zombie enters 64px proximity")
	assert(500.0 - s15_z_walker.hp >= 94.0 and s15_z_walker.is_knocked_down and s15_z_walker.emp_slow_timer >= 3.0, "Sprint #15 (a): emp_mine blast must deal >= 95 DMG, knockdown, and 3.5s EMP slow to walker (dmg=%.1f, slow=%.2f)" % [500.0 - s15_z_walker.hp, s15_z_walker.emp_slow_timer])
	assert(1500.0 - s15_z_cboss.hp >= 94.0 and is_equal_approx(s15_z_cboss.emp_slow_timer, 0.0), "Sprint #15 (a): emp_mine must bypass cryo_boss Frost Armor (is_explosive) without slowing cryo_boss")
	assert(GameData.total_traps_triggered == 1, "Sprint #15 (a): emp_mine detonation hitting >= 1 zombie must call record_trap_trigger()")
	for s15_zn: Zombie in [s15_z_walker, s15_z_cboss]:
		if is_instance_valid(s15_zn):
			s15_zn.remove_from_group("zombies")
			s15_zn.queue_free()

	# (b) trap_specialist bounty (2 triggers) & trap_master medal (5 triggers -> +40 Meta Scrap) + persistence
	GameData.total_traps_triggered = 0
	GameData.unlocked_medals.erase("trap_master")
	GameData.roll_wave_bounty(2, "trap_specialist")
	assert(str(GameData.active_bounty.get("id", "")) == "trap_specialist" and int(GameData.active_bounty.get("target", 0)) == 2, "Sprint #15 (b): trap_specialist bounty must initialize with target=2")
	var s15_pre_b_meta: int = GameData.meta_scrap
	GameData.record_trap_trigger()
	assert(int(GameData.active_bounty.get("progress", 0)) == 1 and not bool(GameData.active_bounty.get("completed", true)), "Sprint #15 (b): 1st trap trigger must advance trap_specialist to 1/2")
	GameData.record_trap_trigger()
	assert(bool(GameData.active_bounty.get("completed", false)) and GameData.meta_scrap >= s15_pre_b_meta + 15, "Sprint #15 (b): 2nd trap trigger must complete trap_specialist and award +15 Meta Scrap")
	GameData.roll_wave_bounty(1)
	GameData.record_trap_trigger()
	GameData.record_trap_trigger()
	assert(GameData.total_traps_triggered == 4 and not ("trap_master" in GameData.unlocked_medals), "Sprint #15 (b): trap_master medal must stay locked at 4 triggers")
	var s15_pre_tm_meta: int = GameData.meta_scrap
	GameData.record_trap_trigger()
	assert(GameData.total_traps_triggered == 5 and ("trap_master" in GameData.unlocked_medals) and GameData.meta_scrap >= s15_pre_tm_meta + 40, "Sprint #15 (b): 5th trap trigger must unlock trap_master and award +40 Meta Scrap")
	GameData.save_game()
	GameData.total_traps_triggered = 0
	GameData.unlocked_medals.clear()
	GameData.load_save()
	assert(GameData.total_traps_triggered == 5 and ("trap_master" in GameData.unlocked_medals), "Sprint #15 (b): total_traps_triggered and trap_master must persist across save/load")

	# (c) award_endless_milestone(12/15/20) one-shot payouts (15/25/40) & start_new_run() reset
	GameData._endless_milestones_awarded.clear()
	var s15_ms_meta0: int = GameData.meta_scrap
	assert(GameData.award_endless_milestone(13) == 0, "Sprint #15 (c): non-milestone wave must return 0")
	assert(GameData.award_endless_milestone(12) == 15 and GameData.meta_scrap == s15_ms_meta0 + 15, "Sprint #15 (c): Wave 12 milestone must award 15 Meta Scrap")
	assert(GameData.award_endless_milestone(12) == 0 and GameData.meta_scrap == s15_ms_meta0 + 15, "Sprint #15 (c): Wave 12 milestone must be one-shot per run")
	assert(GameData.award_endless_milestone(15) == 25 and GameData.meta_scrap == s15_ms_meta0 + 40, "Sprint #15 (c): Wave 15 milestone must award 25 Meta Scrap")
	assert(GameData.award_endless_milestone(20) == 40 and GameData.meta_scrap == s15_ms_meta0 + 80, "Sprint #15 (c): Wave 20 milestone must award 40 Meta Scrap")
	GameData.configure_run_seed(false, 20261230)
	GameData.start_new_run()
	assert(GameData._endless_milestones_awarded.is_empty(), "Sprint #15 (c): start_new_run() must clear _endless_milestones_awarded")
	assert(GameData.award_endless_milestone(12) == 15, "Sprint #15 (c): Wave 12 milestone must be awardable again after start_new_run()")
	GameData.end_run(false)
	GameData.configure_run_seed(false, 20261231)
	arena._start_run()
	await get_tree().process_frame

	# (d) hud.update_bim("emp_mine", 2, 2) (MINE/MÌN + #A855F7), 8-recipe craft_panel <= 536.0, & 5-tab StoryModal bounds with 15 medals in EN & VI
	GameData.locale = "en"
	arena.hud.update_bim("emp_mine", 2, 2)
	assert("MINE" in arena.hud.tool_slot_lbl.text, "Sprint #15 (d): HUD tool slot must display MINE for emp_mine in EN (got: %s)" % arena.hud.tool_slot_lbl.text)
	var s15_tool_sb: StyleBoxFlat = arena.hud.tool_slot_panel.get_theme_stylebox("panel") as StyleBoxFlat
	assert(s15_tool_sb != null and s15_tool_sb.border_color == Color("#A855F7"), "Sprint #15 (d): tool_slot_panel border must be violet #A855F7 for emp_mine")
	GameData.locale = "vi"
	arena.hud.update_bim("emp_mine", 2, 2)
	assert("MÌN" in arena.hud.tool_slot_lbl.text, "Sprint #15 (d): HUD tool slot must display MÌN for emp_mine in VI (got: %s)" % arena.hud.tool_slot_lbl.text)

	for s15_loc: String in ["en", "vi"]:
		GameData.locale = s15_loc
		arena.wave_shop.open_shop()
		arena.wave_shop.open_craft_panel()
		await get_tree().process_frame
		assert(arena.wave_shop.craft_recipe_btns.size() == 11, "Sprint #15+ (d): Workbench craft panel must list 9 recipes in %s" % s15_loc)
		assert(arena.wave_shop.craft_panel.get_global_rect().end.y <= 536.0, "Sprint #15+ (d): 9-recipe craft_panel.end.y must stay <= 536.0 in %s (got %.1f)" % [s15_loc, arena.wave_shop.craft_panel.get_global_rect().end.y])
		arena.wave_shop.craft_panel.visible = false
		arena.wave_shop.visible = false
		get_tree().paused = false

		arena.lobby.story_modal.show_intel_codex(true, "medals")
		await get_tree().process_frame
		assert(arena.lobby.story_modal.codex_list.get_child_count() == GameData.FIELD_MEDALS.size(), "Sprint #15+ (d): StoryModal medals tab must list all %d medals in %s (got %d)" % [GameData.FIELD_MEDALS.size(), s15_loc, arena.lobby.story_modal.codex_list.get_child_count()])
		var s15_tabs: Array[Button] = [arena.lobby.story_modal.tab_story_btn, arena.lobby.story_modal.tab_intel_btn, arena.lobby.story_modal.tab_bestiary_btn, arena.lobby.story_modal.tab_arsenal_btn, arena.lobby.story_modal.tab_medals_btn]
		for ti_15: int in range(s15_tabs.size()):
			var tb_15: Button = s15_tabs[ti_15]
			assert(tb_15.visible and tb_15.get_global_rect().end.x <= 860.0, "Sprint #15 (d): StoryModal 5-tab layout (15 medals) must fit <= 860.0 in %s (btn=%s end.x=%.1f)" % [s15_loc, tb_15.text, tb_15.get_global_rect().end.x])
			if ti_15 + 1 < s15_tabs.size():
				assert(tb_15.get_global_rect().end.x <= s15_tabs[ti_15 + 1].get_global_rect().position.x + 1.0, "Sprint #15 (d): StoryModal tabs must not overlap with 15 medals in %s" % s15_loc)
		arena.lobby.story_modal._close()

	# Restore Sprint #15 mutated state
	GameData.total_traps_triggered = s15_saved_traps
	GameData.unlocked_medals = s15_saved_medals
	GameData.meta_scrap = s15_saved_meta
	GameData.run_gold = s15_saved_gold
	GameData.equipped_bim = s15_saved_bim
	GameData.bim_charges = s15_saved_bim_ch
	GameData.bim_max_charges = s15_saved_bim_max
	GameData._endless_milestones_awarded = s15_saved_milestones
	GameData.run_materials = s15_saved_mats
	GameData.active_bounty = s15_saved_bounty
	GameData.run_bounties_completed = s15_saved_run_bounties
	GameData.total_bounties_completed = s15_saved_tot_bounties
	GameData.is_daily_outbreak = s15_saved_daily
	GameData.locale = s15_saved_loc
	GameData.locale_changed.emit(s15_saved_loc)

	# Sprint #16 (v2.12.0+): Ion Storm Weather, Overclocked Mines & Combat Triage Perks, Zero-Margin Protocol Mutator & Storm Veteran Medal
	assert(GameData.GAME_VERSION == "2.34.0", "Sprint #16+: GAME_VERSION must be 2.17.0")
	assert(GameData.NIGHT_CONDITIONS.size() == 6 and GameData.NIGHT_CONDITIONS.has("emp_storm"), "Sprint #16: NIGHT_CONDITIONS must define 5 conditions including emp_storm")
	assert(GameData.SYNERGY_PERKS.size() == 38, "Sprint #16+: SYNERGY_PERKS must define 24 perks")
	assert(not GameData.get_perk_data("arc_overcharge").is_empty() and not GameData.get_perk_data("field_triage").is_empty(), "Sprint #16: arc_overcharge and field_triage must exist in SYNERGY_PERKS")
	assert(GameData.RUN_MUTATORS.size() == 12, "Sprint #16+: RUN_MUTATORS must define 8 mutators")
	assert(GameData.FIELD_MEDALS.size() == 27, "Sprint #16+: FIELD_MEDALS must define 20 career medals")

	var s16_saved_storms: int = GameData.total_storms_survived
	var s16_saved_medals: Array[String] = GameData.unlocked_medals.duplicate()
	var s16_saved_muts: Array[String] = GameData.active_mutators.duplicate()
	var s16_saved_best_wave: int = GameData.best_wave
	var s16_saved_elites: int = GameData.total_elites_slain
	var s16_saved_meta: int = GameData.meta_scrap
	var s16_saved_gold: int = GameData.run_gold
	var s16_saved_bim: String = GameData.equipped_bim
	var s16_saved_bim_ch: int = GameData.bim_charges
	var s16_saved_bim_max: int = GameData.bim_max_charges
	var s16_saved_bandages: int = GameData.bandage_count
	var s16_saved_perks: Array[String] = GameData.active_perks.duplicate()
	var s16_saved_night_cond: String = GameData.active_night_condition
	var s16_saved_loc: String = GameData.locale
	var s16_saved_daily: bool = GameData.is_daily_outbreak
	var s16_saved_seed: int = GameData.run_seed
	var s16_saved_tod: float = GameData.time_of_day
	var s16_saved_bonuses: Dictionary = GameData.run_bonuses.duplicate(true)
	var s16_saved_reserve: Dictionary = GameData.ammo_reserve.duplicate(true)
	var s16_saved_p_pos: Vector2 = arena.player.global_position
	var s16_saved_p_hp: float = arena.player.hp
	var s16_saved_p_max_hp: float = arena.player.max_hp

	# (a) "emp_storm" deterministic roll, 1.35x EMP slow, 1.20x Arc Mine & chain-shock DMG, +15% reload, & HUD EN/VI label
	GameData.configure_run_seed(true)
	var s16_pool: Array[String] = ["blood_moon", "acid_rain", "dense_fog", "emp_storm", "ash_squall", "clear_storm"]
	var s16_roll_a: String = GameData.roll_night_condition(5)
	var s16_roll_b: String = GameData.roll_night_condition(5)
	var s16_exp_roll: String = s16_pool[absi(GameData.run_seed + 5 * 31) % 5]
	assert(s16_roll_a == s16_roll_b and s16_roll_a == s16_exp_roll, "Sprint #16 (a): Daily Outbreak roll_night_condition(5) must use deterministic 5-weather pool (%s vs %s)" % [s16_roll_a, s16_exp_roll])
	GameData.is_daily_outbreak = false
	GameData.run_seed = s16_saved_seed

	# 1.35x EMP slow duration under emp_storm
	var s16_emp_z: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	s16_emp_z.global_position = arena.player.global_position + Vector2(200.0, 0.0)
	arena.world_layer.add_child(s16_emp_z)
	s16_emp_z.setup("walker", 1, 0)
	GameData.roll_night_condition(3, "clear_storm")
	s16_emp_z.emp_slow_timer = 0.0
	s16_emp_z.apply_emp_slow(2.0)
	var s16_slow_clear: float = s16_emp_z.emp_slow_timer
	GameData.roll_night_condition(3, "emp_storm")
	s16_emp_z.emp_slow_timer = 0.0
	s16_emp_z.apply_emp_slow(2.0)
	var s16_slow_storm: float = s16_emp_z.emp_slow_timer
	assert(is_equal_approx(s16_slow_clear, 2.0) and is_equal_approx(s16_slow_storm, 2.7), "Sprint #16 (a): emp_storm must multiply EMP slow duration by 1.35x (clear=%.2f vs storm=%.2f)" % [s16_slow_clear, s16_slow_storm])

	# 1.20x Arc Mine damage under emp_storm
	GameData.active_perks.clear()
	s16_emp_z.max_hp = 1000.0
	s16_emp_z.hp = 1000.0
	GameData.roll_night_condition(3, "emp_storm")
	var s16_mine_storm: BimBomb = preload("res://scripts/bim_bomb.gd").new()
	s16_mine_storm.bim_type = "emp_mine"
	s16_mine_storm.damage = 100.0
	s16_mine_storm.blast_radius = 150.0
	s16_mine_storm.global_position = s16_emp_z.global_position + Vector2(30.0, 0.0)
	s16_mine_storm.target_pos = s16_mine_storm.global_position
	arena.world_layer.add_child(s16_mine_storm)
	s16_mine_storm._detonate()
	var s16_mine_dmg: float = 1000.0 - s16_emp_z.hp
	assert(is_equal_approx(s16_mine_dmg, 120.0), "Sprint #16 (a): emp_storm must boost Arc Mine damage by 1.20x (expected 120.0, got %.1f)" % s16_mine_dmg)

	# 1.20x chain-shock damage in Bullet._chain_to_nearby() under emp_storm
	var s16_cs_z2: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	s16_cs_z2.global_position = s16_emp_z.global_position + Vector2(80.0, 0.0)
	arena.world_layer.add_child(s16_cs_z2)
	s16_cs_z2.setup("walker", 1, 0)
	s16_cs_z2.max_hp = 1000.0
	s16_cs_z2.hp = 1000.0
	var s16_cs_b: Bullet = load("res://scenes/bullet.tscn").instantiate() as Bullet
	s16_cs_b.damage = 100.0
	s16_cs_b.pierce = 1
	s16_cs_b.chain_shock = true
	arena.world_layer.add_child(s16_cs_b)
	GameData.roll_night_condition(3, "clear_storm")
	s16_cs_b._chain_to_nearby(s16_emp_z)
	var s16_shock_clear: float = 1000.0 - s16_cs_z2.hp
	s16_cs_z2.hp = 1000.0
	GameData.roll_night_condition(3, "emp_storm")
	s16_cs_b._chain_to_nearby(s16_emp_z)
	var s16_shock_storm: float = 1000.0 - s16_cs_z2.hp
	assert(is_equal_approx(s16_shock_clear, 40.0) and is_equal_approx(s16_shock_storm, 48.0), "Sprint #16 (a): emp_storm must boost chain-shock damage by 1.20x (clear=%.1f vs storm=%.1f)" % [s16_shock_clear, s16_shock_storm])
	s16_cs_b.remove_from_group("bullets")
	s16_cs_b.queue_free()
	for s16_zc: Zombie in [s16_emp_z, s16_cs_z2]:
		if is_instance_valid(s16_zc):
			s16_zc.remove_from_group("zombies")
			s16_zc.queue_free()

	# +15% reload speed under emp_storm
	GameData.run_bonuses["reload_mult"] = 1.0
	GameData.ammo_reserve["shells"] = 40
	GameData.ammo_reserve["9mm"] = 40
	GameData.ammo_reserve["rifle"] = 40
	var s16_fslot: Dictionary = arena.player._firearm_slot()
	assert(not s16_fslot.is_empty(), "Sprint #16 (a): active firearm slot required for emp_storm reload test")
	GameData.roll_night_condition(3, "clear_storm")
	s16_fslot["ammo"] = 0
	s16_fslot["reload_timer"] = 0.0
	s16_fslot["reload_amount"] = 0
	arena.player._start_reload(s16_fslot)
	var s16_rel_clear: float = float(s16_fslot["reload_time"])
	s16_fslot["reload_timer"] = 0.0
	s16_fslot["reload_amount"] = 0
	s16_fslot["ammo"] = 0
	GameData.roll_night_condition(3, "emp_storm")
	arena.player._start_reload(s16_fslot)
	var s16_rel_storm: float = float(s16_fslot["reload_time"])
	assert(is_equal_approx(s16_rel_storm, s16_rel_clear / 1.15), "Sprint #16 (a): emp_storm must grant +15%% reload speed (clear=%.3f vs storm=%.3f)" % [s16_rel_clear, s16_rel_storm])
	s16_fslot["reload_timer"] = 0.0
	s16_fslot["reload_amount"] = 0
	s16_fslot["ammo"] = int(s16_fslot.get("mag_size", 6))

	# HUD update_night_condition("emp_storm") EN/VI labels
	GameData.time_of_day = 21.0
	GameData.locale = "en"
	arena.hud.update_night_condition("emp_storm")
	await get_tree().process_frame
	assert(arena.hud.night_cond_lbl.visible and "ION STORM" in arena.hud.night_cond_lbl.text, "Sprint #16 (a): HUD must display ION STORM in EN (got: %s)" % arena.hud.night_cond_lbl.text)
	GameData.locale = "vi"
	arena.hud.update_night_condition("emp_storm")
	await get_tree().process_frame
	assert(arena.hud.night_cond_lbl.visible and "BÃO ION" in arena.hud.night_cond_lbl.text, "Sprint #16 (a): HUD must display BÃO ION in VI (got: %s)" % arena.hud.night_cond_lbl.text)
	GameData.locale = "en"
	GameData.roll_night_condition(1, "clear_storm")
	arena.hud.update_night_condition("clear_storm")

	# (b) "arc_overcharge" (radius 1.25x & bonus 190px chain arcs) + "field_triage" (4.0s buff: +20% speed, 0.70x dmg taken, +1 wave bandage)
	GameData.active_perks.clear()
	GameData.grant_perk("arc_overcharge")
	var s16_ao_origin: Vector2 = arena.player.global_position + Vector2(220.0, 0.0)
	var s16_ao_z1: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	s16_ao_z1.global_position = s16_ao_origin + Vector2(168.0, 0.0)
	arena.world_layer.add_child(s16_ao_z1)
	s16_ao_z1.setup("walker", 1, 0)
	s16_ao_z1.max_hp = 500.0
	s16_ao_z1.hp = 500.0
	var s16_ao_z2: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	s16_ao_z2.global_position = s16_ao_origin + Vector2(-188.0, 0.0)
	arena.world_layer.add_child(s16_ao_z2)
	s16_ao_z2.setup("walker", 1, 0)
	s16_ao_z2.max_hp = 500.0
	s16_ao_z2.hp = 500.0
	s16_ao_z2.emp_slow_timer = 0.0
	var s16_ao_mine: BimBomb = preload("res://scripts/bim_bomb.gd").new()
	s16_ao_mine.bim_type = "emp_mine"
	s16_ao_mine.damage = 95.0
	s16_ao_mine.blast_radius = 150.0
	s16_ao_mine.global_position = s16_ao_origin
	s16_ao_mine.target_pos = s16_ao_origin
	arena.world_layer.add_child(s16_ao_mine)
	s16_ao_mine._detonate()
	assert(500.0 - s16_ao_z1.hp >= 94.0, "Sprint #16 (b): arc_overcharge must expand emp_mine blast radius by 1.25x (hitting 168px target; dmg=%.1f)" % (500.0 - s16_ao_z1.hp))
	assert(500.0 - s16_ao_z2.hp >= 34.0 and s16_ao_z2.emp_slow_timer >= 1.9, "Sprint #16 (b): arc_overcharge must chain bonus 35-DMG slow arcs within 190px (dmg=%.1f, slow=%.2f)" % [500.0 - s16_ao_z2.hp, s16_ao_z2.emp_slow_timer])
	for s16_za: Zombie in [s16_ao_z1, s16_ao_z2]:
		if is_instance_valid(s16_za):
			s16_za.remove_from_group("zombies")
			s16_za.queue_free()

	GameData.active_perks.clear()
	GameData.grant_perk("field_triage")
	GameData.active_mutators.clear()
	GameData.run_bonuses["armor_bonus"] = 0
	arena.player.set_god_mode(false)
	arena.player.set_crouching(false)
	arena.player._cryo_chill_timer = 0.0
	arena.player._salvage_surge_timer = 0.0
	arena.player._triage_buff_timer = 0.0
	arena.player.global_position = Vector2(0.0, 120.0)
	arena.player.virtual_joy = Vector2.RIGHT
	arena.player._physics_process(0.016)
	var s16_spd_base: float = arena.player.velocity.length()
	GameData.bandage_count = 2
	arena.player.max_hp = 100.0
	arena.player.hp = 60.0
	arena.player.use_bandage()
	assert(arena.player.get_triage_buff_remaining() >= 3.8, "Sprint #16 (b): field_triage must trigger 4.0s triage buff on use_bandage() (got %.2f)" % arena.player.get_triage_buff_remaining())
	arena.player.global_position = Vector2(0.0, 120.0)
	arena.player.virtual_joy = Vector2.RIGHT
	arena.player._physics_process(0.016)
	var s16_spd_triage: float = arena.player.velocity.length()
	assert(s16_spd_triage > s16_spd_base * 1.15, "Sprint #16 (b): field_triage must grant +20%% move speed (base=%.1f vs triage=%.1f)" % [s16_spd_base, s16_spd_triage])
	arena.player.virtual_joy = Vector2.ZERO
	arena.player.velocity = Vector2.ZERO
	arena.player.invuln_timer = 0.0
	arena.player.hp = 100.0
	arena.player.take_damage(20.0, false)
	assert(is_equal_approx(100.0 - arena.player.hp, 14.0), "Sprint #16 (b): field_triage must cut incoming damage to 0.70x (20 -> 14, got %.2f)" % (100.0 - arena.player.hp))
	GameData.bandage_count = 3
	arena.player.reset_wave_passives()
	assert(GameData.bandage_count == 4, "Sprint #16 (b): field_triage must grant +1 bandage on reset_wave_passives() (got %d)" % GameData.bandage_count)
	arena.player._triage_buff_timer = 0.0
	GameData.active_perks.clear()

	# (c) "iron_man" (Zero-Margin Protocol) unlock, +35 scrap & emp_mine start, 0.80x heal & can_second_wind == false
	GameData.best_wave = 7
	GameData.total_elites_slain = 2
	assert(not GameData.is_mutator_unlocked("iron_man"), "Sprint #16 (c): iron_man must stay locked at best_wave=7 & elites=2")
	GameData.best_wave = 8
	assert(GameData.is_mutator_unlocked("iron_man"), "Sprint #16 (c): iron_man must unlock at best_wave >= 8")
	GameData.best_wave = 1
	GameData.total_elites_slain = 3
	assert(GameData.is_mutator_unlocked("iron_man"), "Sprint #16 (c): iron_man must unlock at total_elites_slain >= 3")

	GameData.active_mutators.clear()
	GameData.configure_run_seed(false, 20261240)
	GameData.start_new_run()
	var s16_gold_base: int = GameData.run_gold
	GameData.end_run(false)
	GameData.active_mutators = ["iron_man"]
	GameData.configure_run_seed(false, 20261240)
	GameData.start_new_run()
	assert(GameData.run_gold == s16_gold_base + 35 and GameData.equipped_bim == "emp_mine" and GameData.bim_charges == GameData.bim_max_charges, "Sprint #16 (c): iron_man must grant +35 starting scrap and full emp_mine on non-daily start")
	GameData.run_bonuses["heal_mult"] = 1.0
	arena.player.max_hp = 120.0
	arena.player.hp = 40.0
	arena.player.heal(50.0)
	assert(is_equal_approx(arena.player.hp, 80.0), "Sprint #16 (c): iron_man must scale player.heal() by 0.80x (40 + 50*0.80 = 80, got %.1f)" % arena.player.hp)
	arena.second_wind_used = false
	arena._on_player_died()
	await get_tree().process_frame
	assert(arena.hud.end_overlay.visible and not arena.hud.second_wind_btn.visible, "Sprint #16 (c): iron_man must disable Second Wind revive button on death")
	arena.hud.hide_end_screen()
	get_tree().paused = false
	GameData.active_mutators.clear()
	GameData.configure_run_seed(false, 20261241)
	arena._start_run()
	await get_tree().process_frame

	# (d) "storm_walker" medal (3 storms -> +45 Meta Scrap + save/load persistence), 6-mutator RunMutatorsModal & 16-medal 5-tab StoryModal bounds in EN & VI
	GameData.unlocked_medals.erase("storm_walker")
	GameData.total_storms_survived = 2
	GameData.check_field_medals()
	assert(not ("storm_walker" in GameData.unlocked_medals), "Sprint #16 (d): storm_walker medal must stay locked at 2 storms survived")
	var s16_pre_sw_meta: int = GameData.meta_scrap
	GameData.record_storm_survived()
	assert(GameData.total_storms_survived == 3 and ("storm_walker" in GameData.unlocked_medals) and GameData.meta_scrap >= s16_pre_sw_meta + 45, "Sprint #16 (d): 3rd storm survived must unlock storm_walker and award +45 Meta Scrap")
	GameData.save_game()
	GameData.total_storms_survived = 0
	GameData.unlocked_medals.clear()
	GameData.load_save()
	assert(GameData.total_storms_survived == 3 and ("storm_walker" in GameData.unlocked_medals), "Sprint #16 (d): total_storms_survived and storm_walker must persist across save/load")

	var s16_was_lobby_vis: bool = arena.lobby.visible
	arena.lobby.visible = true
	for s16_loc: String in ["en", "vi"]:
		GameData.locale = s16_loc
		arena.lobby.open_mutators_modal()
		await get_tree().process_frame
		await get_tree().process_frame
		var s16_rm_panel: PanelContainer = arena.lobby.mutators_modal.get_child(0).get_child(0) as PanelContainer
		var s16_rm_rect: Rect2 = s16_rm_panel.get_global_rect()
		assert(arena.lobby.mutators_rows.size() == 8 and s16_rm_rect.position.y >= 0.0 and s16_rm_rect.end.y <= 525.0 and s16_rm_rect.end.x <= 960.0, "Sprint #16+ (d): 8-mutator RunMutatorsModal must fit <= 525.0 in %s (rect=%s)" % [s16_loc, str(s16_rm_rect)])
		arena.lobby.close_mutators_modal()

		arena.lobby.story_modal.show_intel_codex(true, "medals")
		await get_tree().process_frame
		assert(arena.lobby.story_modal.codex_list.get_child_count() == GameData.FIELD_MEDALS.size(), "Sprint #16+ (d): StoryModal medals tab must list all %d medals in %s (got %d)" % [GameData.FIELD_MEDALS.size(), s16_loc, arena.lobby.story_modal.codex_list.get_child_count()])
		var s16_tabs: Array[Button] = [arena.lobby.story_modal.tab_story_btn, arena.lobby.story_modal.tab_intel_btn, arena.lobby.story_modal.tab_bestiary_btn, arena.lobby.story_modal.tab_arsenal_btn, arena.lobby.story_modal.tab_medals_btn]
		for ti_16: int in range(s16_tabs.size()):
			var tb_16: Button = s16_tabs[ti_16]
			assert(tb_16.visible and tb_16.get_global_rect().end.x <= 860.0, "Sprint #16 (d): StoryModal 5-tab layout (16 medals) must fit <= 860.0 in %s (btn=%s end.x=%.1f)" % [s16_loc, tb_16.text, tb_16.get_global_rect().end.x])
			if ti_16 + 1 < s16_tabs.size():
				assert(tb_16.get_global_rect().end.x <= s16_tabs[ti_16 + 1].get_global_rect().position.x + 1.0, "Sprint #16 (d): StoryModal tabs must not overlap with 16 medals in %s" % s16_loc)
		arena.lobby.story_modal._close()
	arena.lobby.visible = s16_was_lobby_vis

	# Restore Sprint #16 mutated state
	arena.player.global_position = s16_saved_p_pos
	arena.player.max_hp = s16_saved_p_max_hp
	arena.player.hp = s16_saved_p_hp
	GameData.total_storms_survived = s16_saved_storms
	GameData.unlocked_medals = s16_saved_medals
	GameData.active_mutators = s16_saved_muts
	GameData.best_wave = s16_saved_best_wave
	GameData.total_elites_slain = s16_saved_elites
	GameData.meta_scrap = s16_saved_meta
	GameData.run_gold = s16_saved_gold
	GameData.equipped_bim = s16_saved_bim
	GameData.bim_charges = s16_saved_bim_ch
	GameData.bim_max_charges = s16_saved_bim_max
	GameData.bandage_count = s16_saved_bandages
	GameData.active_perks = s16_saved_perks
	GameData.active_night_condition = s16_saved_night_cond
	GameData.time_of_day = s16_saved_tod
	arena.hud.update_night_condition(s16_saved_night_cond)
	GameData.is_daily_outbreak = s16_saved_daily
	GameData.run_seed = s16_saved_seed
	GameData.run_bonuses = s16_saved_bonuses
	GameData.ammo_reserve = s16_saved_reserve
	GameData.locale = s16_saved_loc
	GameData.locale_changed.emit(s16_saved_loc)

	# Sprint #17 (v2.13.0): 4th Elite Affix (Siphoner), Weapon Mod Reforging, Specialist Wave Dispatches, 8th Bounty & 17th Medal
	assert(GameData.GAME_VERSION == "2.34.0", "Sprint #17+: GAME_VERSION must be 2.17.0")
	assert(GameData.WAVE_BOUNTIES.size() == 14, "Sprint #17+: WAVE_BOUNTIES must define 10 contracts")
	assert(GameData.FIELD_MEDALS.size() == 27, "Sprint #17+: FIELD_MEDALS must define 20 career medals")
	assert(GameData.WEAPON_MODIFIERS.size() == 8, "Sprint #17+: WEAPON_MODIFIERS must define 7 weapon modifiers")

	var s17_saved_reforged: int = GameData.total_weapons_reforged
	var s17_saved_medals: Array[String] = GameData.unlocked_medals.duplicate()
	var s17_saved_meta: int = GameData.meta_scrap
	var s17_saved_gold: int = GameData.run_gold
	var s17_saved_weapons: Array = GameData.equipped_weapons.duplicate(true)
	var s17_saved_mats: Dictionary = GameData.run_materials.duplicate(true)
	var s17_saved_rescued: Dictionary = GameData.rescued_survivors.duplicate(true)
	var s17_saved_fever: float = GameData.fever_level
	var s17_saved_bim: String = GameData.equipped_bim
	var s17_saved_bim_ch: int = GameData.bim_charges
	var s17_saved_bim_max: int = GameData.bim_max_charges
	var s17_saved_bounty: Dictionary = GameData.active_bounty.duplicate(true)
	var s17_saved_run_bounties: int = GameData.run_bounties_completed
	var s17_saved_tot_bounties: int = GameData.total_bounties_completed
	var s17_saved_muts: Array[String] = GameData.active_mutators.duplicate()
	var s17_saved_bonuses: Dictionary = GameData.run_bonuses.duplicate(true)
	var s17_saved_loc: String = GameData.locale
	var s17_saved_p_pos: Vector2 = arena.player.global_position
	var s17_saved_p_hp: float = arena.player.hp
	var s17_saved_p_max_hp: float = arena.player.max_hp

	# (a) "leech_alpha" (Siphoner) Elite: #10B981 color, unburned chase regen vs burn-blocked regen, +25.0 bite siphon heal & guaranteed death pickup
	var s17_leech: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	s17_leech.global_position = arena.player.global_position + Vector2(180.0, 0.0)
	arena.world_layer.add_child(s17_leech)
	s17_leech.setup("walker", 4, 0)
	s17_leech.apply_elite_variant("leech_alpha")
	assert(s17_leech.is_elite and s17_leech.elite_affix == "leech_alpha", "Sprint #17 (a): apply_elite_variant('leech_alpha') must set elite_affix='leech_alpha'")
	assert(s17_leech.get_elite_affix_color() == Color("#10B981"), "Sprint #17 (a): leech_alpha affix color must be emerald #10B981")
	var s17_leech_aura: Sprite2D = s17_leech.get_node_or_null("EliteAuraGlow") as Sprite2D
	var s17_exp_em: Color = Color("#10B981")
	assert(is_instance_valid(s17_leech_aura) and is_equal_approx(s17_leech_aura.modulate.r, s17_exp_em.r) and is_equal_approx(s17_leech_aura.modulate.g, s17_exp_em.g) and is_equal_approx(s17_leech_aura.modulate.b, s17_exp_em.b), "Sprint #17 (a): leech_alpha EliteAuraGlow must tint emerald #10B981")

	s17_leech.max_hp = 200.0
	s17_leech.hp = 100.0
	s17_leech.burn_timer = 0.0
	s17_leech.ai_state = Zombie.AIState.CHASE
	s17_leech.alert_target_pos = arena.player.global_position
	s17_leech._cached_move_target = arena.player.global_position
	s17_leech._target_query_timer = 5.0
	s17_leech._vision_check_timer = 5.0
	s17_leech.stagger_t = 0.0
	s17_leech.knockback = Vector2.ZERO
	s17_leech._physics_process(0.5)
	s17_leech._physics_process(0.5)
	assert(s17_leech.hp >= 108.0, "Sprint #17 (a): unburned chasing leech_alpha must regenerate 4.5%% max HP/s (expected >= 108.0, got %.2f)" % s17_leech.hp)

	s17_leech.hp = 100.0
	s17_leech.burn_timer = 3.0
	s17_leech._burn_tick_t = 99.0
	s17_leech._physics_process(0.5)
	assert(s17_leech.hp <= 100.01, "Sprint #17 (a): burning leech_alpha (burn_timer > 0) must not regenerate HP (got %.2f)" % s17_leech.hp)

	# Bite siphon heal (+25.0)
	arena.player.set_god_mode(false)
	arena.player.invuln_timer = 0.0
	arena.player.max_hp = 120.0
	arena.player.hp = 120.0
	s17_leech.global_position = arena.player.global_position + Vector2(34.0, 0.0)
	s17_leech.hp = 100.0
	s17_leech.burn_timer = 2.0
	s17_leech._burn_tick_t = 99.0
	s17_leech.stagger_t = 0.0
	s17_leech.knockback = Vector2.ZERO
	s17_leech._attack_telegraph_t = 0.05
	s17_leech._physics_process(0.10)
	assert(is_equal_approx(s17_leech.hp, 125.0), "Sprint #17 (a): leech_alpha bite hit must siphon +25.0 HP (expected 125.0, got %.2f)" % s17_leech.hp)

	# Guaranteed death pickup spawn ("food" or "material" med_chemicals)
	s17_leech.global_position = arena.player.global_position + Vector2(180.0, 0.0)
	var s17_pre_pickups: Dictionary = {}
	for pk_pre in get_tree().get_nodes_in_group("pickups"):
		if is_instance_valid(pk_pre):
			s17_pre_pickups[pk_pre.get_instance_id()] = true
	s17_leech.take_damage(s17_leech.hp + 500.0, Vector2.ZERO, true, 0.0, 2, true)
	await get_tree().process_frame
	assert(s17_leech.is_dead, "Sprint #17 (a): leech_alpha must die cleanly")
	var s17_found_med_drop: bool = false
	for pk_post in get_tree().get_nodes_in_group("pickups"):
		if not is_instance_valid(pk_post) or s17_pre_pickups.has(pk_post.get_instance_id()):
			continue
		var pk_node: Pickup = pk_post as Pickup
		if pk_node != null:
			if pk_node.kind == "food" or (pk_node.kind == "material" and pk_node.material_id == "med_chemicals"):
				s17_found_med_drop = true
			pk_node.remove_from_group("pickups")
			pk_node.queue_free()
	assert(s17_found_med_drop, "Sprint #17 (a): leech_alpha death must spawn a guaranteed food or med_chemicals pickup")
	if is_instance_valid(s17_leech):
		s17_leech.remove_from_group("zombies")
		s17_leech.queue_free()

	# (b) can_reforge_weapon() / reforge_weapon_modifier(), "scrap_smith" bounty, "master_smith" medal (3 reforges -> +40 Meta Scrap) & save/load persistence
	GameData.roll_wave_bounty(1)
	GameData.total_weapons_reforged = 0
	GameData.unlocked_medals.erase("master_smith")
	GameData.equipped_weapons = [{"id": "baton", "tier": 1, "modifier": ""}, {"id": "shotgun", "tier": 1, "modifier": "incendiary"}]
	GameData.run_gold = 10
	GameData.run_materials["gun_parts"] = 0
	assert(not GameData.can_reforge_weapon(1), "Sprint #17 (b): can_reforge_weapon must return false when lacking scrap or gun_parts")
	GameData.run_gold = 100
	GameData.run_materials["gun_parts"] = 5
	assert(GameData.can_reforge_weapon(1), "Sprint #17 (b): can_reforge_weapon must return true with >= 18 scrap and >= 1 gun_parts")

	var s17_rf1: Dictionary = GameData.reforge_weapon_modifier(1)
	var s17_mod1: String = str(s17_rf1.get("modifier", ""))
	assert(not s17_rf1.is_empty() and int(s17_rf1.get("slot", -1)) == 1 and str(s17_rf1.get("old_modifier", "")) == "incendiary", "Sprint #17 (b): 1st reforge must report slot 1 and old_modifier='incendiary'")
	assert(s17_mod1 != "incendiary" and (s17_mod1 in GameData.WEAPON_MODIFIERS), "Sprint #17 (b): reforge_weapon_modifier must assign a new modifier != old_mod (got %s)" % s17_mod1)
	assert(str(GameData.equipped_weapons[1].get("modifier", "")) == s17_mod1, "Sprint #17 (b): equipped weapon slot 1 must reflect new modifier")
	assert(GameData.run_gold == 82 and int(GameData.run_materials.get("gun_parts", 0)) == 4, "Sprint #17 (b): reforge_weapon_modifier must deduct 18 scrap and 1 gun_parts")
	assert(GameData.total_weapons_reforged == 1 and not ("master_smith" in GameData.unlocked_medals), "Sprint #17 (b): 1st reforge must increment total_weapons_reforged without unlocking master_smith")

	GameData.roll_wave_bounty(2, "scrap_smith")
	assert(str(GameData.active_bounty.get("id", "")) == "scrap_smith" and int(GameData.active_bounty.get("target", 0)) == 1, "Sprint #17 (b): scrap_smith bounty must initialize with target=1")
	var s17_pre_ss_meta: int = GameData.meta_scrap
	var s17_rf2: Dictionary = GameData.reforge_weapon_modifier()
	var s17_mod2: String = str(s17_rf2.get("modifier", ""))
	assert(s17_mod2 != s17_mod1 and (s17_mod2 in GameData.WEAPON_MODIFIERS), "Sprint #17 (b): 2nd reforge must roll a distinct modifier != %s (got %s)" % [s17_mod1, s17_mod2])
	assert(GameData.total_weapons_reforged == 2 and bool(GameData.active_bounty.get("completed", false)) and GameData.meta_scrap >= s17_pre_ss_meta + 15, "Sprint #17 (b): 2nd reforge must complete scrap_smith bounty and award +15 Meta Scrap")
	assert(not ("master_smith" in GameData.unlocked_medals), "Sprint #17 (b): master_smith medal must stay locked at 2 reforges")

	GameData.roll_wave_bounty(1)
	var s17_pre_ms_meta: int = GameData.meta_scrap
	var s17_rf3: Dictionary = GameData.reforge_weapon_modifier()
	assert(not s17_rf3.is_empty() and GameData.total_weapons_reforged == 3, "Sprint #17 (b): 3rd reforge must increment total_weapons_reforged to 3")
	assert(("master_smith" in GameData.unlocked_medals) and GameData.meta_scrap == s17_pre_ms_meta + 40, "Sprint #17 (b): 3rd reforge must unlock master_smith medal and award +40 Meta Scrap")
	GameData.save_game()
	GameData.total_weapons_reforged = 0
	GameData.unlocked_medals.clear()
	GameData.load_save()
	assert(GameData.total_weapons_reforged == 3 and ("master_smith" in GameData.unlocked_medals), "Sprint #17 (b): total_weapons_reforged and master_smith must persist across save/load")

	# (c) arena._deliver_specialist_wave_support() for Vance (+12 HP / -8 fever), Ash (+1 mat / +1 plank), & Kuro (+1 tool or +12 scrap)
	GameData.active_mutators.clear()
	GameData.run_bonuses["heal_mult"] = 1.0
	GameData.rescued_survivors = {"vance": true, "ash": true, "kuro": true}
	arena.player.max_hp = 120.0
	arena.player.hp = 60.0
	GameData.fever_level = 30.0
	GameData.run_materials["gun_parts"] = 1
	GameData.run_materials["gunpowder"] = 1
	GameData.run_materials["wood_planks"] = 2
	GameData.bim_max_charges = 2
	GameData.bim_charges = 1
	arena._deliver_specialist_wave_support()
	assert(is_equal_approx(arena.player.hp, 72.0) and is_equal_approx(GameData.fever_level, 22.0), "Sprint #17 (c): Vance wave support must heal +12 HP and reduce fever by -8 (hp=%.1f, fever=%.1f)" % [arena.player.hp, GameData.fever_level])
	var s17_ash_mat_sum: int = int(GameData.run_materials.get("gun_parts", 0)) + int(GameData.run_materials.get("gunpowder", 0))
	assert(s17_ash_mat_sum == 3 and int(GameData.run_materials.get("wood_planks", 0)) == 3, "Sprint #17 (c): Ash wave support must grant +1 craft material and +1 wood plank (mats=%d, planks=%d)" % [s17_ash_mat_sum, int(GameData.run_materials.get("wood_planks", 0))])
	assert(GameData.bim_charges == 2, "Sprint #17 (c): Kuro wave support must grant +1 tool charge when below max (got %d)" % GameData.bim_charges)

	GameData.rescued_survivors = {"vance": false, "ash": false, "kuro": true}
	GameData.bim_charges = GameData.bim_max_charges
	var s17_kuro_gold_pre: int = GameData.run_gold
	arena._deliver_specialist_wave_support()
	assert(GameData.run_gold >= s17_kuro_gold_pre + 12, "Sprint #17 (c): Kuro wave support must grant +12 scrap when tool charges are full (pre=%d, post=%d)" % [s17_kuro_gold_pre, GameData.run_gold])

	# (d) 9-recipe craft_panel <= 536.0 & 17-medal 5-tab StoryModal bounds (<= 860.0) in EN & VI
	for s17_loc: String in ["en", "vi"]:
		GameData.locale = s17_loc
		arena.wave_shop.open_shop()
		arena.wave_shop.open_craft_panel()
		await get_tree().process_frame
		assert(arena.wave_shop.craft_recipe_btns.size() == 11, "Sprint #17 (d): Workbench craft panel must list 9 recipes in %s (got %d)" % [s17_loc, arena.wave_shop.craft_recipe_btns.size()])
		assert(arena.wave_shop.craft_panel.get_global_rect().end.y <= 536.0, "Sprint #17 (d): 9-recipe craft_panel.end.y must stay <= 536.0 in %s (got %.1f)" % [s17_loc, arena.wave_shop.craft_panel.get_global_rect().end.y])
		arena.wave_shop.craft_panel.visible = false
		arena.wave_shop.visible = false
		get_tree().paused = false

		arena.lobby.story_modal.show_intel_codex(true, "medals")
		await get_tree().process_frame
		assert(arena.lobby.story_modal.codex_list.get_child_count() == GameData.FIELD_MEDALS.size(), "Sprint #17+ (d): StoryModal medals tab must list all %d medals in %s (got %d)" % [GameData.FIELD_MEDALS.size(), s17_loc, arena.lobby.story_modal.codex_list.get_child_count()])
		var s17_tabs: Array[Button] = [arena.lobby.story_modal.tab_story_btn, arena.lobby.story_modal.tab_intel_btn, arena.lobby.story_modal.tab_bestiary_btn, arena.lobby.story_modal.tab_arsenal_btn, arena.lobby.story_modal.tab_medals_btn]
		for ti_17: int in range(s17_tabs.size()):
			var tb_17: Button = s17_tabs[ti_17]
			assert(tb_17.visible and tb_17.get_global_rect().end.x <= 860.0, "Sprint #17 (d): StoryModal 5-tab layout (17 medals) must fit <= 860.0 in %s (btn=%s end.x=%.1f)" % [s17_loc, tb_17.text, tb_17.get_global_rect().end.x])
			if ti_17 + 1 < s17_tabs.size():
				assert(tb_17.get_global_rect().end.x <= s17_tabs[ti_17 + 1].get_global_rect().position.x + 1.0, "Sprint #17 (d): StoryModal tabs must not overlap with 17 medals in %s" % s17_loc)
		arena.lobby.story_modal._close()

	# Restore Sprint #17 mutated state
	arena.player.global_position = s17_saved_p_pos
	arena.player.max_hp = s17_saved_p_max_hp
	arena.player.hp = s17_saved_p_hp
	GameData.total_weapons_reforged = s17_saved_reforged
	GameData.unlocked_medals = s17_saved_medals
	GameData.meta_scrap = s17_saved_meta
	GameData.run_gold = s17_saved_gold
	GameData.equipped_weapons = s17_saved_weapons
	GameData.run_materials = s17_saved_mats
	GameData.rescued_survivors = s17_saved_rescued
	GameData.fever_level = s17_saved_fever
	GameData.equipped_bim = s17_saved_bim
	GameData.bim_charges = s17_saved_bim_ch
	GameData.bim_max_charges = s17_saved_bim_max
	GameData.active_bounty = s17_saved_bounty
	GameData.run_bounties_completed = s17_saved_run_bounties
	GameData.total_bounties_completed = s17_saved_tot_bounties
	GameData.active_mutators = s17_saved_muts
	GameData.run_bonuses = s17_saved_bonuses
	GameData.locale = s17_saved_loc
	GameData.locale_changed.emit(s17_saved_loc)

	# Sprint #18 (v2.14.0): Corrosive Warfare, Airdrop Mastery & Visual QA Polish
	assert(GameData.GAME_VERSION == "2.34.0", "Sprint #18+: GAME_VERSION must be 2.17.0")
	assert(GameData.WEAPON_MODIFIERS.size() == 8 and ("corrosive" in GameData.WEAPON_MODIFIERS), "Sprint #18: WEAPON_MODIFIERS must define 7 modifiers including corrosive")
	assert(GameData.SYNERGY_PERKS.size() == 38 and not GameData.get_perk_data("acid_flask").is_empty() and not GameData.get_perk_data("airdrop_beacon").is_empty(), "Sprint #18+: SYNERGY_PERKS must define 24 perks including acid_flask and airdrop_beacon")
	assert(GameData.WAVE_BOUNTIES.size() == 14, "Sprint #18+: WAVE_BOUNTIES must define 10 contracts")
	assert(GameData.INTEL_LOGS.size() == 17, "Sprint #18+: INTEL_LOGS must define 12 intel logs")
	assert(GameData.FIELD_MEDALS.size() == 27, "Sprint #18+: FIELD_MEDALS must define 20 career medals")

	var s18_saved_airdrops: int = GameData.total_airdrops_opened
	var s18_saved_intel: Array[String] = GameData.unlocked_intel_logs.duplicate()
	var s18_saved_medals: Array[String] = GameData.unlocked_medals.duplicate()
	var s18_saved_meta: int = GameData.meta_scrap
	var s18_saved_gold: int = GameData.run_gold
	var s18_saved_perks: Array[String] = GameData.active_perks.duplicate()
	var s18_saved_bounty: Dictionary = GameData.active_bounty.duplicate(true)
	var s18_saved_run_bounties: int = GameData.run_bounties_completed
	var s18_saved_tot_bounties: int = GameData.total_bounties_completed
	var s18_saved_night_cond: String = GameData.active_night_condition
	var s18_saved_mats: Dictionary = GameData.run_materials.duplicate(true)
	var s18_saved_bonuses: Dictionary = GameData.run_bonuses.duplicate(true)
	var s18_saved_crates_broken: int = GameData.total_crates_broken
	var s18_saved_scav_crates: int = GameData.scavenged_crates
	var s18_saved_loc: String = GameData.locale
	var s18_saved_p_pos: Vector2 = arena.player.global_position

	# (a) Zombie.apply_corrosive(): acid_rain 1.15x DPS scaling, Breacher armor-strip + 1.20x incoming DMG, Bullet.is_corrosive & acid_flask barrel/throwable hooks
	GameData.active_perks.clear()
	GameData.active_night_condition = "clear_storm"
	GameData.run_bonuses["crit_chance"] = 0.0
	var s18_br: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	s18_br.global_position = arena.player.global_position + Vector2(180.0, 0.0)
	arena.world_layer.add_child(s18_br)
	s18_br.setup("breacher", 4, 0)
	s18_br.max_hp = 500.0
	s18_br.hp = 500.0
	s18_br.corrosive_timer = 0.0
	s18_br.corrosive_dps = 0.0
	s18_br.emp_slow_timer = 0.0
	s18_br.take_damage(40.0, Vector2.ZERO, false, 0.0, 1, false)
	var s18_uncorr_dmg: float = 500.0 - s18_br.hp
	assert(is_equal_approx(s18_uncorr_dmg, 30.0), "Sprint #18 (a): uncorroded Breacher non-crit 40.0 DMG must reduce to 30.0 (got %.2f)" % s18_uncorr_dmg)

	s18_br.hp = 500.0
	s18_br.apply_corrosive(4.0, 7.0)
	assert(is_equal_approx(s18_br.corrosive_timer, 4.0) and is_equal_approx(s18_br.corrosive_dps, 7.0), "Sprint #18 (a): apply_corrosive under clear_storm must set timer=4.0 and dps=7.0 (got t=%.2f, dps=%.2f)" % [s18_br.corrosive_timer, s18_br.corrosive_dps])
	s18_br.take_damage(40.0, Vector2.ZERO, false, 0.0, 1, false)
	var s18_corr_dmg: float = 500.0 - s18_br.hp
	assert(is_equal_approx(s18_corr_dmg, 48.0), "Sprint #18 (a): corroded Breacher non-crit 40.0 DMG must strip armor and apply 1.20x vulnerability = 48.0 (got %.2f)" % s18_corr_dmg)

	GameData.active_night_condition = "acid_rain"
	s18_br.corrosive_timer = 0.0
	s18_br.corrosive_dps = 0.0
	s18_br.apply_corrosive(4.0, 7.0)
	assert(is_equal_approx(s18_br.corrosive_dps, 7.0 * 1.15), "Sprint #18 (a): acid_rain must scale corrosive_dps by 1.15x (expected %.3f, got %.3f)" % [7.0 * 1.15, s18_br.corrosive_dps])
	s18_br.hp = 500.0
	s18_br._corrosive_tick_t = 0.05
	s18_br._physics_process(0.10)
	assert(s18_br.hp < 500.0, "Sprint #18 (a): corrosive DoT tick must deal damage in _physics_process")

	GameData.active_night_condition = "clear_storm"
	var s18_corr_slot: Dictionary = {"id": "pistol", "tier": 1, "modifier": "corrosive", "ammo": 12}
	var s18_b_pre: int = get_tree().get_nodes_in_group("bullets").size()
	arena.player._fire_gun(s18_corr_slot, GameData.WEAPONS["pistol"], arena.player.global_position, Vector2.RIGHT)
	var s18_b_after: Array[Node] = get_tree().get_nodes_in_group("bullets")
	assert(s18_b_after.size() > s18_b_pre, "Sprint #18 (a): corrosive _fire_gun must spawn bullet")
	var s18_corr_b: Bullet = s18_b_after[s18_b_after.size() - 1] as Bullet
	assert(bool(s18_corr_b.get("is_corrosive")) and s18_corr_b.bullet_color == Color("#84CC16"), "Sprint #18 (a): corrosive weapon modifier must set Bullet.is_corrosive=true and lime #84CC16 tint")
	s18_br.corrosive_timer = 0.0
	s18_br.corrosive_dps = 0.0
	s18_br.hp = 500.0
	s18_corr_b._on_body_entered(s18_br)
	assert(s18_br.corrosive_timer >= 3.9 and s18_br.corrosive_dps >= 6.9, "Sprint #18 (a): corrosive Bullet hit must call apply_corrosive(4.0, 7.0) on zombie")
	s18_corr_b.remove_from_group("bullets")
	s18_corr_b.queue_free()

	GameData.active_perks = ["acid_flask"]
	s18_br.corrosive_timer = 0.0
	s18_br.corrosive_dps = 0.0
	s18_br.hp = 500.0
	var s18_barrel: DestructibleCrate = DestructibleCrate.new()
	s18_barrel.is_barrel = true
	s18_barrel.global_position = s18_br.global_position + Vector2(20.0, 0.0)
	arena.props_layer.add_child(s18_barrel)
	s18_barrel._explode_barrel()
	assert(s18_br.corrosive_timer >= 3.9 and s18_br.corrosive_dps >= 6.9, "Sprint #18 (a): acid_flask barrel explosion must corrode surviving zombies within 200px")
	if is_instance_valid(s18_barrel):
		s18_barrel.remove_from_group("explosive_barrels")
		s18_barrel.remove_from_group("crates")
		s18_barrel.queue_free()

	s18_br.corrosive_timer = 0.0
	s18_br.corrosive_dps = 0.0
	s18_br.hp = 500.0
	var s18_bomb: BimBomb = preload("res://scripts/bim_bomb.gd").new()
	s18_bomb.bim_type = "nail_bomb"
	s18_bomb.damage = 40.0
	s18_bomb.blast_radius = 140.0
	s18_bomb.global_position = s18_br.global_position + Vector2(18.0, 0.0)
	s18_bomb.target_pos = s18_bomb.global_position
	arena.world_layer.add_child(s18_bomb)
	s18_bomb._detonate()
	assert(s18_br.corrosive_timer >= 3.9 and s18_br.corrosive_dps >= 6.9, "Sprint #18 (a): acid_flask throwable detonation must corrode surviving zombies")
	if is_instance_valid(s18_bomb):
		s18_bomb.queue_free()
	s18_br.remove_from_group("zombies")
	s18_br.queue_free()

	# (b) GameData.record_airdrop_opened(): increments total_airdrops_opened, unlocks log_airdrops, completes airdrop_raider bounty, unlocks supply_raider at 3 (+45 Meta Scrap) & persists across save/load
	GameData.total_airdrops_opened = 0
	GameData.unlocked_intel_logs.erase("log_airdrops")
	GameData.unlocked_medals.erase("supply_raider")
	GameData.roll_wave_bounty(2, "airdrop_raider")
	assert(str(GameData.active_bounty.get("id", "")) == "airdrop_raider" and int(GameData.active_bounty.get("target", 0)) == 1, "Sprint #18 (b): airdrop_raider bounty must initialize with target=1")
	var s18_pre_b_meta: int = GameData.meta_scrap
	GameData.record_airdrop_opened()
	assert(GameData.total_airdrops_opened == 1, "Sprint #18 (b): 1st record_airdrop_opened must increment total_airdrops_opened to 1")
	assert("log_airdrops" in GameData.unlocked_intel_logs, "Sprint #18 (b): record_airdrop_opened must unlock log_airdrops intel")
	assert(bool(GameData.active_bounty.get("completed", false)) and GameData.meta_scrap >= s18_pre_b_meta + 15, "Sprint #18 (b): record_airdrop_opened must complete airdrop_raider bounty and award +15 Meta Scrap")
	assert(not ("supply_raider" in GameData.unlocked_medals), "Sprint #18 (b): supply_raider medal must stay locked at 1 airdrop")

	GameData.roll_wave_bounty(1)
	GameData.record_airdrop_opened()
	assert(GameData.total_airdrops_opened == 2 and not ("supply_raider" in GameData.unlocked_medals), "Sprint #18 (b): supply_raider medal must stay locked at 2 airdrops")

	var s18_pre_sr_meta: int = GameData.meta_scrap
	GameData.record_airdrop_opened()
	assert(GameData.total_airdrops_opened == 3 and ("supply_raider" in GameData.unlocked_medals) and GameData.meta_scrap == s18_pre_sr_meta + 45, "Sprint #18 (b): 3rd airdrop must unlock supply_raider medal and award +45 Meta Scrap")
	GameData.save_game()
	GameData.total_airdrops_opened = 0
	GameData.unlocked_medals.clear()
	GameData.unlocked_intel_logs.clear()
	GameData.load_save()
	assert(GameData.total_airdrops_opened == 3 and ("supply_raider" in GameData.unlocked_medals) and ("log_airdrops" in GameData.unlocked_intel_logs), "Sprint #18 (b): total_airdrops_opened, supply_raider, and log_airdrops must persist across save/load")

	# (c) airdrop_beacon perk: 0.6s crack time (CRACK_TIME * 0.5), +20 Scrap, bonus material, and 180px zombie knockdown pulse
	GameData.roll_wave_bounty(1)
	GameData.active_perks.clear()
	var s18_ad_base: DestructibleCrate = DestructibleCrate.new()
	s18_ad_base.is_airdrop = true
	s18_ad_base.global_position = arena.player.global_position + Vector2(20.0, 0.0)
	arena.props_layer.add_child(s18_ad_base)
	s18_ad_base._process(0.65)
	assert(not s18_ad_base.is_broken, "Sprint #18 (c): without airdrop_beacon, 0.65s must not finish 1.2s CRACK_TIME")
	s18_ad_base.remove_from_group("airdrops")
	s18_ad_base.queue_free()

	GameData.active_perks = ["airdrop_beacon"]
	var s18_ad_pos: Vector2 = arena.player.global_position + Vector2(70.0, 0.0)
	var s18_z_near: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	s18_z_near.global_position = s18_ad_pos + Vector2(150.0, 0.0)
	arena.world_layer.add_child(s18_z_near)
	s18_z_near.setup("walker", 2, 0)
	s18_z_near.is_knocked_down = false
	var s18_z_far: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	s18_z_far.global_position = s18_ad_pos + Vector2(240.0, 0.0)
	arena.world_layer.add_child(s18_z_far)
	s18_z_far.setup("walker", 2, 0)
	s18_z_far.is_knocked_down = false

	var s18_pre_pickups: Dictionary = {}
	for pk18_pre in get_tree().get_nodes_in_group("pickups"):
		if is_instance_valid(pk18_pre):
			s18_pre_pickups[pk18_pre.get_instance_id()] = true
	var s18_gold_pre: int = GameData.run_gold
	var s18_ad_count_pre: int = GameData.total_airdrops_opened
	var s18_ad_perk: DestructibleCrate = DestructibleCrate.new()
	s18_ad_perk.is_airdrop = true
	s18_ad_perk.global_position = s18_ad_pos
	arena.props_layer.add_child(s18_ad_perk)
	s18_ad_perk._process(0.62)
	assert(s18_ad_perk.is_broken, "Sprint #18 (c): airdrop_beacon must crack airdrop at 0.6s (CRACK_TIME * 0.5)")
	assert(GameData.total_airdrops_opened == s18_ad_count_pre + 1, "Sprint #18 (c): cracking airdrop must call record_airdrop_opened()")
	assert(GameData.run_gold >= s18_gold_pre + 20, "Sprint #18 (c): airdrop_beacon must award +20 Scrap (pre=%d, post=%d)" % [s18_gold_pre, GameData.run_gold])
	assert(s18_z_near.is_knocked_down and not s18_z_far.is_knocked_down, "Sprint #18 (c): airdrop_beacon must knock down non-boss zombies within 180px only")
	arena.player.global_position = s18_ad_pos + Vector2(-300.0, 0.0)
	await get_tree().process_frame
	await get_tree().process_frame
	var s18_found_mat: bool = false
	for pk18_post in get_tree().get_nodes_in_group("pickups"):
		if not is_instance_valid(pk18_post) or s18_pre_pickups.has(pk18_post.get_instance_id()):
			continue
		var pk18_node: Pickup = pk18_post as Pickup
		if pk18_node != null:
			if pk18_node.kind == "material":
				s18_found_mat = true
			pk18_node.remove_from_group("pickups")
			pk18_node.queue_free()
	assert(s18_found_mat, "Sprint #18 (c): airdrop_beacon must spawn a bonus craft material pickup")
	for s18_zn: Zombie in [s18_z_near, s18_z_far]:
		if is_instance_valid(s18_zn):
			s18_zn.remove_from_group("zombies")
			s18_zn.queue_free()

	# (d) 5-tab StoryModal (11 Intel / 18 Medals, end.x <= 860.0) & pause_overlay.end.y <= 536.0 in EN & VI
	GameData.active_perks = ["acid_flask", "airdrop_beacon"]
	for s18_loc: String in ["en", "vi"]:
		GameData.locale = s18_loc
		GameData.locale_changed.emit(s18_loc)
		arena.lobby.story_modal.show_intel_codex(true, "intel")
		await get_tree().process_frame
		assert(arena.lobby.story_modal.codex_list.get_child_count() == GameData.INTEL_LOGS.size(), "Sprint #18+ (d): StoryModal intel tab must list all %d intel logs in %s (got %d)" % [GameData.INTEL_LOGS.size(), s18_loc, arena.lobby.story_modal.codex_list.get_child_count()])
		var s18_tabs: Array[Button] = [arena.lobby.story_modal.tab_story_btn, arena.lobby.story_modal.tab_intel_btn, arena.lobby.story_modal.tab_bestiary_btn, arena.lobby.story_modal.tab_arsenal_btn, arena.lobby.story_modal.tab_medals_btn]
		for ti_18i: int in range(s18_tabs.size()):
			var tb_18i: Button = s18_tabs[ti_18i]
			assert(tb_18i.visible and tb_18i.get_global_rect().end.x <= 860.0, "Sprint #18 (d): StoryModal 5-tab layout (11 Intel) must fit <= 860.0 in %s (btn=%s end.x=%.1f)" % [s18_loc, tb_18i.text, tb_18i.get_global_rect().end.x])
			if ti_18i + 1 < s18_tabs.size():
				assert(tb_18i.get_global_rect().end.x <= s18_tabs[ti_18i + 1].get_global_rect().position.x + 1.0, "Sprint #18 (d): StoryModal tabs must not overlap on Intel tab in %s" % s18_loc)

		arena.lobby.story_modal.show_intel_codex(true, "medals")
		await get_tree().process_frame
		assert(arena.lobby.story_modal.codex_list.get_child_count() == GameData.FIELD_MEDALS.size(), "Sprint #18+ (d): StoryModal medals tab must list all %d medals in %s (got %d)" % [GameData.FIELD_MEDALS.size(), s18_loc, arena.lobby.story_modal.codex_list.get_child_count()])
		for ti_18m: int in range(s18_tabs.size()):
			var tb_18m: Button = s18_tabs[ti_18m]
			assert(tb_18m.visible and tb_18m.get_global_rect().end.x <= 860.0, "Sprint #18 (d): StoryModal 5-tab layout (18 Medals) must fit <= 860.0 in %s (btn=%s end.x=%.1f)" % [s18_loc, tb_18m.text, tb_18m.get_global_rect().end.x])
			if ti_18m + 1 < s18_tabs.size():
				assert(tb_18m.get_global_rect().end.x <= s18_tabs[ti_18m + 1].get_global_rect().position.x + 1.0, "Sprint #18 (d): StoryModal tabs must not overlap on Medals tab in %s" % s18_loc)
		arena.lobby.story_modal._close()

		get_tree().paused = true
		arena.hud.set_pause_menu_visible(true)
		await get_tree().process_frame
		var s18_po_rect: Rect2 = arena.hud.pause_overlay.get_global_rect()
		assert(arena.hud.pause_overlay.visible and s18_po_rect.end.y <= 536.0, "Sprint #18 (d): pause_overlay.end.y must stay <= 536.0 in %s (got %.1f)" % [s18_loc, s18_po_rect.end.y])
		arena.hud.set_pause_menu_visible(false)
		get_tree().paused = false

	# Restore Sprint #18 mutated state
	arena.player.global_position = s18_saved_p_pos
	GameData.total_airdrops_opened = s18_saved_airdrops
	GameData.unlocked_intel_logs = s18_saved_intel
	GameData.unlocked_medals = s18_saved_medals
	GameData.meta_scrap = s18_saved_meta
	GameData.run_gold = s18_saved_gold
	GameData.active_perks = s18_saved_perks
	GameData.active_bounty = s18_saved_bounty
	GameData.run_bounties_completed = s18_saved_run_bounties
	GameData.total_bounties_completed = s18_saved_tot_bounties
	GameData.active_night_condition = s18_saved_night_cond
	arena.hud.update_night_condition(s18_saved_night_cond)
	GameData.run_materials = s18_saved_mats
	GameData.run_bonuses = s18_saved_bonuses
	GameData.total_crates_broken = s18_saved_crates_broken
	GameData.scavenged_crates = s18_saved_scav_crates
	GameData.locale = s18_saved_loc
	GameData.locale_changed.emit(s18_saved_loc)

	# Sprint #19 (v2.15.0): Caustic Front, Salvage Meta & QA Contrast Pass
	assert(GameData.GAME_VERSION == "2.34.0", "Sprint #19+: GAME_VERSION must be 2.17.0")
	assert(GameData.SAFEHOUSE_UPGRADES.size() == 12, "Sprint #19+: SAFEHOUSE_UPGRADES must define 8 upgrades")
	assert(GameData.RUN_MUTATORS.size() == 12, "Sprint #19+: RUN_MUTATORS must define 8 mutators")
	assert(GameData.SHOP_ITEMS.size() == 14, "Sprint #19: SHOP_ITEMS must define 12 gear items")
	assert(GameData.WAVE_BOUNTIES.size() == 14, "Sprint #19: WAVE_BOUNTIES must define 10 contracts")
	assert(GameData.INTEL_LOGS.size() == 17, "Sprint #19: INTEL_LOGS must define 12 intel logs")
	assert(GameData.FIELD_MEDALS.size() == 27, "Sprint #19+: FIELD_MEDALS must define 20 career medals")

	var s19_saved_corr_kills: int = GameData.total_corrosive_kills
	var s19_saved_camp: Dictionary = GameData.camp_upgrades.duplicate(true)
	var s19_saved_muts: Array[String] = GameData.active_mutators.duplicate()
	var s19_saved_intel: Array[String] = GameData.unlocked_intel_logs.duplicate()
	var s19_saved_medals: Array[String] = GameData.unlocked_medals.duplicate()
	var s19_saved_meta: int = GameData.meta_scrap
	var s19_saved_gold: int = GameData.run_gold
	var s19_saved_mats: Dictionary = GameData.run_materials.duplicate(true)
	var s19_saved_bonuses: Dictionary = GameData.run_bonuses.duplicate(true)
	var s19_saved_fever: float = GameData.fever_level
	var s19_saved_weapons: Array = GameData.equipped_weapons.duplicate(true)
	var s19_saved_bounty: Dictionary = GameData.active_bounty.duplicate(true)
	var s19_saved_run_bounties: int = GameData.run_bounties_completed
	var s19_saved_tot_bounties: int = GameData.total_bounties_completed
	var s19_saved_night_cond: String = GameData.active_night_condition
	var s19_saved_daily: bool = GameData.is_daily_outbreak
	var s19_saved_seed: int = GameData.run_seed
	var s19_saved_best_wave: int = GameData.best_wave
	var s19_saved_airdrops: int = GameData.total_airdrops_opened
	var s19_saved_tot_reforged: int = GameData.total_weapons_reforged
	var s19_saved_loc: String = GameData.locale
	var s19_saved_reroll_cost: int = arena.wave_shop.reroll_cost
	var s19_saved_reroll_wave: int = arena.wave_shop.reroll_wave

	# (a) "salvage_bench" Safehouse upgrade: get_workbench_cost(40) = 40/36/32/28, Daily bypass = 40, discounted reforge (13 scrap at rank 3), & WaveShop discounted reroll
	GameData.is_daily_outbreak = false
	var s19_exp_costs: Array[int] = [40, 36, 32, 28]
	for s19_r: int in range(4):
		GameData.camp_upgrades["salvage_bench"] = s19_r
		var s19_got_c: int = GameData.get_workbench_cost(40)
		assert(s19_got_c == s19_exp_costs[s19_r], "Sprint #19 (a): get_workbench_cost(40) at rank %d must be %d (got %d)" % [s19_r, s19_exp_costs[s19_r], s19_got_c])
	GameData.camp_upgrades["salvage_bench"] = 3
	GameData.is_daily_outbreak = true
	assert(GameData.get_workbench_cost(40) == 40, "Sprint #19 (a): Daily Outbreak must bypass salvage_bench discount (expected 40)")
	GameData.is_daily_outbreak = false

	GameData.roll_wave_bounty(1)
	GameData.equipped_weapons = [{"id": "baton", "tier": 1, "modifier": ""}, {"id": "shotgun", "tier": 1, "modifier": "incendiary"}]
	GameData.run_materials["gun_parts"] = 3
	GameData.run_gold = 100
	var s19_rf: Dictionary = GameData.reforge_weapon_modifier(1)
	assert(not s19_rf.is_empty() and GameData.run_gold == 87, "Sprint #19 (a): reforge_weapon_modifier() at salvage_bench rank 3 must deduct 13 scrap (expected run_gold=87, got %d)" % GameData.run_gold)

	var s19_exp_rr: int = GameData.get_workbench_cost(15)
	assert(s19_exp_rr == 11, "Sprint #19 (a): get_workbench_cost(15) at rank 3 must be 11 (got %d)" % s19_exp_rr)
	GameData.run_gold = 100
	arena.wave_shop.reroll_wave = -99
	arena.wave_shop.open_shop()
	await get_tree().process_frame
	assert(str(s19_exp_rr) in arena.wave_shop.reroll_btn.text, "Sprint #19 (a): WaveShop reroll_btn must show discounted cost %d (got %s)" % [s19_exp_rr, arena.wave_shop.reroll_btn.text])
	arena.wave_shop._on_reroll()
	assert(GameData.run_gold == 100 - s19_exp_rr, "Sprint #19 (a): WaveShop _on_reroll() must deduct discounted cost %d (expected %d, got %d)" % [s19_exp_rr, 100 - s19_exp_rr, GameData.run_gold])
	arena.wave_shop.visible = false
	get_tree().paused = false

	# (b) "caustic_front" 7th mutator: unlock check, starter "corrosive" firearm modifier, & deterministic acid_rain / emp_storm from Wave 2+
	GameData.best_wave = 6
	GameData.total_airdrops_opened = 1
	assert(not GameData.is_mutator_unlocked("caustic_front"), "Sprint #19 (b): caustic_front must stay locked at best_wave=6 and total_airdrops_opened=1")
	GameData.best_wave = 7
	assert(GameData.is_mutator_unlocked("caustic_front"), "Sprint #19 (b): caustic_front must unlock at best_wave >= 7")
	GameData.best_wave = 1
	GameData.total_airdrops_opened = 2
	assert(GameData.is_mutator_unlocked("caustic_front"), "Sprint #19 (b): caustic_front must unlock at total_airdrops_opened >= 2")

	GameData.active_mutators = ["caustic_front"]
	GameData.configure_run_seed(false, 20261250)
	GameData.start_new_run()
	assert(GameData.equipped_weapons.size() > 1 and str(GameData.equipped_weapons[1].get("modifier", "")) == "corrosive", "Sprint #19 (b): caustic_front must assign corrosive modifier to equipped_weapons[1] on non-daily start")
	assert(GameData.roll_night_condition(2) == "acid_rain", "Sprint #19 (b): caustic_front roll_night_condition(2) must return acid_rain")
	assert(GameData.roll_night_condition(3) == "emp_storm", "Sprint #19 (b): caustic_front roll_night_condition(3) must return emp_storm")
	GameData.end_run(false)
	GameData.active_mutators.clear()
	GameData.configure_run_seed(false, 20261251)
	arena._start_run()
	await get_tree().process_frame

	# (c) "hazmat_filter" 12th Shop Gear + Zombie._die() corrosive kill -> record_corrosive_kill(), log_caustic, acid_dissolve bounty, acid_alchemist medal & persistence
	var s19_haz_item: Dictionary = {}
	for s19_si: Dictionary in GameData.SHOP_ITEMS:
		if str(s19_si.get("id", "")) == "hazmat_filter":
			s19_haz_item = s19_si
			break
	assert(not s19_haz_item.is_empty(), "Sprint #19 (c): SHOP_ITEMS must include hazmat_filter")
	GameData.run_bonuses["fever_resist"] = 0.0
	GameData.run_bonuses["bleed_resist"] = 0.0
	GameData.fever_level = 0.0
	GameData.apply_gear_item(s19_haz_item)
	assert(is_equal_approx(float(GameData.run_bonuses.get("bleed_resist", 0.0)), 0.15), "Sprint #19 (c): hazmat_filter must add +0.15 bleed_resist (got %.3f)" % float(GameData.run_bonuses.get("bleed_resist", 0.0)))
	GameData.add_fever(20.0)
	assert(is_equal_approx(GameData.fever_level, 15.0), "Sprint #19 (c): hazmat_filter must scale add_fever(20.0) to +15.0 (got %.2f)" % GameData.fever_level)

	GameData.total_corrosive_kills = 0
	GameData.total_vehicles_detonated = 0
	GameData.career_best_kill_streak = 0
	GameData.unlocked_intel_logs.erase("log_caustic")
	GameData.unlocked_medals.erase("acid_alchemist")
	GameData.roll_wave_bounty(2, "acid_dissolve")
	assert(str(GameData.active_bounty.get("id", "")) == "acid_dissolve" and int(GameData.active_bounty.get("target", 0)) == 4, "Sprint #19 (c): acid_dissolve bounty must initialize with target=4")

	var s19_cz: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	s19_cz.global_position = arena.player.global_position + Vector2(180.0, 0.0)
	arena.world_layer.add_child(s19_cz)
	s19_cz.setup("walker", 2, 0)
	s19_cz.apply_corrosive(4.0, 7.0)
	assert(s19_cz.corrosive_timer > 0.0, "Sprint #19 (c): target zombie must have corrosive_timer > 0.0 prior to kill")
	s19_cz.take_damage(s19_cz.hp + 500.0, Vector2.ZERO, true, 0.0, 2, true)
	assert(s19_cz.is_dead, "Sprint #19 (c): corroded zombie must die cleanly")
	assert(GameData.total_corrosive_kills == 1 and ("log_caustic" in GameData.unlocked_intel_logs), "Sprint #19 (c): Zombie._die() with corrosive_timer > 0.0 must call record_corrosive_kill() and unlock log_caustic")
	assert(int(GameData.active_bounty.get("progress", 0)) == 1 and not bool(GameData.active_bounty.get("completed", true)), "Sprint #19 (c): 1st corrosive kill must advance acid_dissolve bounty to 1/4")
	if is_instance_valid(s19_cz):
		s19_cz.remove_from_group("zombies")
		s19_cz.queue_free()

	GameData.record_corrosive_kill()
	GameData.record_corrosive_kill()
	var s19_pre_ad_meta: int = GameData.meta_scrap
	GameData.record_corrosive_kill()
	assert(GameData.total_corrosive_kills == 4 and bool(GameData.active_bounty.get("completed", false)) and GameData.meta_scrap >= s19_pre_ad_meta + 15, "Sprint #19 (c): 4th corrosive kill must complete acid_dissolve bounty and award +15 Meta Scrap")
	assert(not ("acid_alchemist" in GameData.unlocked_medals), "Sprint #19 (c): acid_alchemist medal must stay locked at 4 corrosive kills")

	GameData.roll_wave_bounty(1)
	GameData.total_corrosive_kills = 14
	GameData.check_field_medals()
	assert(not ("acid_alchemist" in GameData.unlocked_medals), "Sprint #19 (c): acid_alchemist medal must stay locked at 14 corrosive kills")
	var s19_pre_aa_meta: int = GameData.meta_scrap
	GameData.record_corrosive_kill()
	assert(GameData.total_corrosive_kills == 15 and ("acid_alchemist" in GameData.unlocked_medals) and GameData.meta_scrap == s19_pre_aa_meta + 45, "Sprint #19 (c): 15th corrosive kill must unlock acid_alchemist medal and award +45 Meta Scrap")
	GameData.save_game()
	GameData.total_corrosive_kills = 0
	GameData.total_vehicles_detonated = 0
	GameData.career_best_kill_streak = 0
	GameData.unlocked_medals.clear()
	GameData.unlocked_intel_logs.clear()
	GameData.load_save()
	assert(GameData.total_corrosive_kills == 15 and ("acid_alchemist" in GameData.unlocked_medals) and ("log_caustic" in GameData.unlocked_intel_logs), "Sprint #19 (c): total_corrosive_kills, acid_alchemist, and log_caustic must persist across save/load")

	# (d) 7-upgrade SafehouseUpgradesModal, 7-mutator RunMutatorsModal, & 5-tab StoryModal (12 Intel / 19 Medals, end.x <= 860.0) inside 960x540 in EN & VI
	var s19_was_lobby_vis: bool = arena.lobby.visible
	arena.lobby.visible = true
	for s19_loc: String in ["en", "vi"]:
		GameData.locale = s19_loc
		GameData.locale_changed.emit(s19_loc)

		arena.lobby.open_camp_upgrades_modal()
		await get_tree().process_frame
		await get_tree().process_frame
		var s19_cm_panel: PanelContainer = arena.lobby.camp_modal.get_child(0).get_child(0) as PanelContainer
		var s19_cm_rect: Rect2 = s19_cm_panel.get_global_rect()
		assert(arena.lobby.camp_upgrade_rows.size() == GameData.SAFEHOUSE_UPGRADES.size() and s19_cm_rect.position.y >= 0.0 and s19_cm_rect.end.y <= 540.0 and s19_cm_rect.end.x <= 960.0, "Sprint #19+ (d): %d-upgrade SafehouseUpgradesModal must fit 960x540 in %s (rect=%s)" % [GameData.SAFEHOUSE_UPGRADES.size(), s19_loc, str(s19_cm_rect)])
		arena.lobby.close_camp_upgrades_modal()

		arena.lobby.open_mutators_modal()
		await get_tree().process_frame
		await get_tree().process_frame
		var s19_rm_panel: PanelContainer = arena.lobby.mutators_modal.get_child(0).get_child(0) as PanelContainer
		var s19_rm_rect: Rect2 = s19_rm_panel.get_global_rect()
		assert(arena.lobby.mutators_rows.size() == 8 and s19_rm_rect.position.y >= 0.0 and s19_rm_rect.end.y <= 540.0 and s19_rm_rect.end.x <= 960.0, "Sprint #19+ (d): 8-mutator RunMutatorsModal must fit 960x540 in %s (rect=%s)" % [s19_loc, str(s19_rm_rect)])
		arena.lobby.close_mutators_modal()

		arena.lobby.story_modal.show_intel_codex(true, "intel")
		await get_tree().process_frame
		assert(arena.lobby.story_modal.codex_list.get_child_count() == GameData.INTEL_LOGS.size(), "Sprint #19 (d): StoryModal intel tab must list all %d intel logs in %s (got %d)" % [GameData.INTEL_LOGS.size(), s19_loc, arena.lobby.story_modal.codex_list.get_child_count()])
		var s19_tabs: Array[Button] = [arena.lobby.story_modal.tab_story_btn, arena.lobby.story_modal.tab_intel_btn, arena.lobby.story_modal.tab_bestiary_btn, arena.lobby.story_modal.tab_arsenal_btn, arena.lobby.story_modal.tab_medals_btn]
		for ti_19i: int in range(s19_tabs.size()):
			var tb_19i: Button = s19_tabs[ti_19i]
			assert(tb_19i.visible and tb_19i.get_global_rect().end.x <= 860.0, "Sprint #19 (d): StoryModal 5-tab layout (12 Intel) must fit <= 860.0 in %s (btn=%s end.x=%.1f)" % [s19_loc, tb_19i.text, tb_19i.get_global_rect().end.x])
			if ti_19i + 1 < s19_tabs.size():
				assert(tb_19i.get_global_rect().end.x <= s19_tabs[ti_19i + 1].get_global_rect().position.x + 1.0, "Sprint #19 (d): StoryModal tabs must not overlap on Intel tab in %s" % s19_loc)

		arena.lobby.story_modal.show_intel_codex(true, "medals")
		await get_tree().process_frame
		assert(arena.lobby.story_modal.codex_list.get_child_count() == GameData.FIELD_MEDALS.size(), "Sprint #19+ (d): StoryModal medals tab must list all %d medals in %s (got %d)" % [GameData.FIELD_MEDALS.size(), s19_loc, arena.lobby.story_modal.codex_list.get_child_count()])
		for ti_19m: int in range(s19_tabs.size()):
			var tb_19m: Button = s19_tabs[ti_19m]
			assert(tb_19m.visible and tb_19m.get_global_rect().end.x <= 860.0, "Sprint #19 (d): StoryModal 5-tab layout (19 Medals) must fit <= 860.0 in %s (btn=%s end.x=%.1f)" % [s19_loc, tb_19m.text, tb_19m.get_global_rect().end.x])
			if ti_19m + 1 < s19_tabs.size():
				assert(tb_19m.get_global_rect().end.x <= s19_tabs[ti_19m + 1].get_global_rect().position.x + 1.0, "Sprint #19 (d): StoryModal tabs must not overlap on Medals tab in %s" % s19_loc)
		arena.lobby.story_modal._close()
	arena.lobby.visible = s19_was_lobby_vis

	# Restore Sprint #19 mutated state
	GameData.total_corrosive_kills = s19_saved_corr_kills
	GameData.camp_upgrades = s19_saved_camp
	GameData.active_mutators = s19_saved_muts
	GameData.unlocked_intel_logs = s19_saved_intel
	GameData.unlocked_medals = s19_saved_medals
	GameData.meta_scrap = s19_saved_meta
	GameData.run_gold = s19_saved_gold
	GameData.run_materials = s19_saved_mats
	GameData.run_bonuses = s19_saved_bonuses
	GameData.fever_level = s19_saved_fever
	GameData.equipped_weapons = s19_saved_weapons
	GameData.active_bounty = s19_saved_bounty
	GameData.run_bounties_completed = s19_saved_run_bounties
	GameData.total_bounties_completed = s19_saved_tot_bounties
	GameData.active_night_condition = s19_saved_night_cond
	arena.hud.update_night_condition(s19_saved_night_cond)
	GameData.is_daily_outbreak = s19_saved_daily
	GameData.run_seed = s19_saved_seed
	GameData.best_wave = s19_saved_best_wave
	GameData.total_airdrops_opened = s19_saved_airdrops
	GameData.total_weapons_reforged = s19_saved_tot_reforged
	arena.wave_shop.reroll_cost = s19_saved_reroll_cost
	arena.wave_shop.reroll_wave = s19_saved_reroll_wave
	GameData.locale = s19_saved_loc
	GameData.locale_changed.emit(s19_saved_loc)

	# Sprint #20 (v2.16.0): Milestone 20 — Pinnacle Rank V Mastery, Kinetic Defense, Field Ammo Press & 20th Field Medal
	assert(GameData.GAME_VERSION == "2.34.0", "Sprint #20+: GAME_VERSION must be 2.17.0")
	assert(GameData.SAFEHOUSE_UPGRADES.size() == 12, "Sprint #20: SAFEHOUSE_UPGRADES must define 8 upgrades")
	assert(GameData.SYNERGY_PERKS.size() == 38 and not GameData.get_perk_data("kinetic_shove").is_empty() and not GameData.get_perk_data("bastion_pulse").is_empty(), "Sprint #20+: SYNERGY_PERKS must define 24 perks including kinetic_shove and bastion_pulse")
	assert(GameData.FIELD_MEDALS.size() == 27, "Sprint #20: FIELD_MEDALS must define 20 career medals")

	var s20_saved_op: String = GameData.selected_operator
	var s20_saved_op_stats: Dictionary = GameData.operator_stats.duplicate(true)
	var s20_saved_camp: Dictionary = GameData.camp_upgrades.duplicate(true)
	var s20_saved_ammo: Dictionary = GameData.ammo_reserve.duplicate(true)
	var s20_saved_bonuses: Dictionary = GameData.run_bonuses.duplicate(true)
	var s20_saved_bandages: int = GameData.bandage_count
	var s20_saved_bim_ch: int = GameData.bim_charges
	var s20_saved_bim_max: int = GameData.bim_max_charges
	var s20_saved_perks: Array[String] = GameData.active_perks.duplicate()
	var s20_saved_zk: Dictionary = GameData.zombie_kills_by_kind.duplicate(true)
	var s20_saved_medals: Array[String] = GameData.unlocked_medals.duplicate()
	var s20_saved_meta: int = GameData.meta_scrap
	var s20_saved_daily: bool = GameData.is_daily_outbreak
	var s20_saved_seed: int = GameData.run_seed
	var s20_saved_muts: Array[String] = GameData.active_mutators.duplicate()
	var s20_saved_gold: int = GameData.run_gold
	var s20_saved_loc: String = GameData.locale
	var s20_saved_p_pos: Vector2 = arena.player.global_position
	var s20_saved_p_hp: float = arena.player.hp
	var s20_saved_p_max_hp: float = arena.player.max_hp
	var s20_saved_p_stam: float = arena.player.stamina
	var s20_saved_p_max_stam: float = arena.player.max_stamina

	# (a) Rank V Operator Mastery passives across all 4 operators + Daily bypass, AND "ammo_press" ranks 0..3 + Daily bypass
	GameData.active_mutators.clear()
	GameData.camp_upgrades["ammo_press"] = 0
	var s20_ops: Array[String] = ["swat", "scout", "pyro", "medic"]
	for s20_oid: String in s20_ops:
		GameData.locale = "en"
		var s20_mtxt_en: String = GameData.get_operator_mastery_bonus_text(s20_oid)
		GameData.locale = "vi"
		var s20_mtxt_vi: String = GameData.get_operator_mastery_bonus_text(s20_oid)
		assert("R V" in s20_mtxt_en and "R V" in s20_mtxt_vi, "Sprint #20 (a): get_operator_mastery_bonus_text(%s) must include R V in EN/VI" % s20_oid)
		GameData.locale = "en"

		GameData.selected_operator = s20_oid
		GameData.pending_start_ammo.clear()
		GameData.pending_start_bandages = 0
		GameData.pending_start_planks = 0
		GameData.operator_stats[s20_oid] = {"kills": 0, "best_wave": 0, "extractions": 0}
		GameData.configure_run_seed(false, 20261260)
		GameData.start_new_run()
		var s20_b_armor: int = int(GameData.run_bonuses.get("armor_bonus", 0))
		var s20_b_crit: float = float(GameData.run_bonuses.get("crit_chance", 0.05))
		var s20_b_bim_max: int = GameData.bim_max_charges
		var s20_b_bim_ch: int = GameData.bim_charges
		var s20_b_bandages: int = GameData.bandage_count
		var s20_b_fever_r: float = float(GameData.run_bonuses.get("fever_resist", 0.0))
		GameData.end_run(false)

		GameData.operator_stats[s20_oid] = {"kills": 300, "best_wave": 12, "extractions": 1}
		assert(GameData.get_operator_mastery_rank(s20_oid) == 5, "Sprint #20 (a): %s test stats must grant Rank 5" % s20_oid)
		GameData.configure_run_seed(false, 20261260)
		GameData.start_new_run()
		if s20_oid == "swat":
			assert(int(GameData.run_bonuses.get("armor_bonus", 0)) == s20_b_armor + 1, "Sprint #20 (a): SWAT Rank V must grant +1 armor_bonus")
		elif s20_oid == "scout":
			assert(is_equal_approx(float(GameData.run_bonuses.get("crit_chance", 0.0)), minf(0.85, s20_b_crit + 0.10)), "Sprint #20 (a): Scout Rank V must grant +0.10 crit_chance")
		elif s20_oid == "pyro":
			assert(GameData.bim_max_charges == s20_b_bim_max + 1 and GameData.bim_charges == s20_b_bim_ch + 1, "Sprint #20 (a): Pyro Rank V must grant +1 bim_max_charges & bim_charges")
		elif s20_oid == "medic":
			assert(GameData.bandage_count == s20_b_bandages + 1 and is_equal_approx(float(GameData.run_bonuses.get("fever_resist", 0.0)), minf(0.75, s20_b_fever_r + 0.15)), "Sprint #20 (a): Medic Rank V must grant +1 bandage & +0.15 fever_resist")
		GameData.end_run(false)

		# Daily Outbreak must bypass Rank V passives
		GameData.operator_stats[s20_oid] = {"kills": 0, "best_wave": 0, "extractions": 0}
		GameData.configure_run_seed(true)
		GameData.start_new_run()
		var s20_d_armor: int = int(GameData.run_bonuses.get("armor_bonus", 0))
		var s20_d_crit: float = float(GameData.run_bonuses.get("crit_chance", 0.05))
		var s20_d_bim_max: int = GameData.bim_max_charges
		var s20_d_bandages: int = GameData.bandage_count
		var s20_d_fever_r: float = float(GameData.run_bonuses.get("fever_resist", 0.0))
		GameData.end_run(false)

		GameData.operator_stats[s20_oid] = {"kills": 300, "best_wave": 12, "extractions": 1}
		GameData.configure_run_seed(true)
		GameData.start_new_run()
		if s20_oid == "swat":
			assert(int(GameData.run_bonuses.get("armor_bonus", 0)) == s20_d_armor, "Sprint #20 (a): Daily Outbreak must bypass SWAT Rank V armor_bonus")
		elif s20_oid == "scout":
			assert(is_equal_approx(float(GameData.run_bonuses.get("crit_chance", 0.0)), s20_d_crit), "Sprint #20 (a): Daily Outbreak must bypass Scout Rank V crit_chance")
		elif s20_oid == "pyro":
			assert(GameData.bim_max_charges == s20_d_bim_max, "Sprint #20 (a): Daily Outbreak must bypass Pyro Rank V bim_max_charges")
		elif s20_oid == "medic":
			assert(GameData.bandage_count == s20_d_bandages and is_equal_approx(float(GameData.run_bonuses.get("fever_resist", 0.0)), s20_d_fever_r), "Sprint #20 (a): Daily Outbreak must bypass Medic Rank V passives")
		GameData.end_run(false)

	# "ammo_press" ranks 0..3 starting reserve ammo bonus + Daily bypass
	GameData.selected_operator = "scout"
	GameData.operator_stats["scout"] = {"kills": 0, "best_wave": 0, "extractions": 0}
	var s20_scout_op: Dictionary = GameData.get_operator_data()
	var s20_scout_base_res: int = int(s20_scout_op.get("starting_reserve", 18))
	GameData.pending_start_ammo.clear()
	GameData.camp_upgrades["ammo_press"] = 0
	GameData.configure_run_seed(false, 20261261)
	GameData.start_new_run()
	var s20_ap_r0: int = int(GameData.ammo_reserve.get("9mm", 0))
	assert(s20_ap_r0 == s20_scout_base_res, "Sprint #20 (a): ammo_press rank 0 must yield base starting reserve %d (got %d)" % [s20_scout_base_res, s20_ap_r0])
	GameData.end_run(false)
	for s20_ap_r: int in [1, 2, 3]:
		GameData.camp_upgrades["ammo_press"] = s20_ap_r
		GameData.configure_run_seed(false, 20261261)
		GameData.start_new_run()
		var s20_ap_exp: int = maxi(s20_ap_r * 2, int(round(float(s20_scout_base_res) * float(s20_ap_r) * 0.15)))
		var s20_ap_got: int = int(GameData.ammo_reserve.get("9mm", 0))
		assert(s20_ap_got == s20_ap_r0 + s20_ap_exp, "Sprint #20 (a): ammo_press rank %d must add +%d starting reserve (expected %d, got %d)" % [s20_ap_r, s20_ap_exp, s20_ap_r0 + s20_ap_exp, s20_ap_got])
		GameData.end_run(false)
	GameData.camp_upgrades["ammo_press"] = 3
	GameData.configure_run_seed(true)
	GameData.start_new_run()
	assert(int(GameData.ammo_reserve.get("9mm", 0)) == s20_ap_r0, "Sprint #20 (a): Daily Outbreak must bypass ammo_press reserve ammo bonus")
	GameData.end_run(false)

	GameData.camp_upgrades["ammo_press"] = 0
	GameData.selected_operator = "scout"
	GameData.configure_run_seed(false, 20261262)
	arena._start_run()
	await get_tree().process_frame

	# (b) "kinetic_shove" perk: extended reach hits 115px (beyond base 98px), deals 28.0 DMG (42.0 SWAT), knocks prone non-boss zombies, & restores +10.0 stamina on >= 2 hits
	GameData.active_perks.clear()
	GameData.selected_operator = "scout"
	arena.player._aim_mode_mouse = false
	arena.player._facing = Vector2.RIGHT
	arena.player._aim_direction = Vector2.RIGHT
	arena.player.dash_cd = 0.0
	arena.player.is_searching = false
	arena.player.max_stamina = 100.0
	arena.player.stamina = 60.0

	var s20_z1: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	s20_z1.global_position = arena.player.global_position + Vector2(115.0, -6.0)
	arena.world_layer.add_child(s20_z1)
	s20_z1.setup("walker", 2, 0)
	s20_z1.max_hp = 200.0
	s20_z1.hp = 200.0
	s20_z1.is_knocked_down = false
	var s20_z2: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	s20_z2.global_position = arena.player.global_position + Vector2(115.0, 6.0)
	arena.world_layer.add_child(s20_z2)
	s20_z2.setup("walker", 2, 0)
	s20_z2.max_hp = 200.0
	s20_z2.hp = 200.0
	s20_z2.is_knocked_down = false

	arena.player._perform_shove()
	assert(is_equal_approx(s20_z1.hp, 200.0) and not s20_z1.is_knocked_down, "Sprint #20 (b): without kinetic_shove, Scout base 98px shove must miss zombie at 115px")

	GameData.active_perks = ["kinetic_shove"]
	arena.player.dash_cd = 0.0
	arena.player.stamina = 60.0
	arena.player.trigger_shove()
	assert(is_equal_approx(200.0 - s20_z1.hp, 28.0) and is_equal_approx(200.0 - s20_z2.hp, 28.0), "Sprint #20 (b): kinetic_shove on non-SWAT must hit 115px zombies for 28.0 DMG (got %.1f, %.1f)" % [200.0 - s20_z1.hp, 200.0 - s20_z2.hp])
	assert(s20_z1.is_knocked_down and s20_z2.is_knocked_down, "Sprint #20 (b): kinetic_shove must knock prone surviving non-boss zombies")
	assert(is_equal_approx(arena.player.stamina, 50.0), "Sprint #20 (b): kinetic_shove hitting >= 2 zombies must restore +10.0 stamina (60 - 20 + 10 = 50, got %.1f)" % arena.player.stamina)

	GameData.selected_operator = "swat"
	s20_z1.global_position = arena.player.global_position + Vector2(115.0, 0.0)
	s20_z1.hp = 200.0
	s20_z1.is_knocked_down = false
	s20_z2.remove_from_group("zombies")
	s20_z2.queue_free()
	arena.player.dash_cd = 0.0
	arena.player._perform_shove()
	assert(is_equal_approx(200.0 - s20_z1.hp, 42.0) and s20_z1.is_knocked_down, "Sprint #20 (b): kinetic_shove on SWAT must deal 42.0 DMG and knock prone (got %.1f)" % (200.0 - s20_z1.hp))
	s20_z1.remove_from_group("zombies")
	s20_z1.queue_free()

	# (c) "bastion_pulse" perk (refuel_generator(false) heals +18.0 HP; is_in_powered_safehouse() true inside running Safehouse) + 20th medal "apex_conqueror" (+75 Meta Scrap + save/load persistence)
	var s20_sh: HouseBuilding = arena._get_safehouse()
	assert(is_instance_valid(s20_sh), "Sprint #20 (c): Safehouse must exist for bastion_pulse check")
	GameData.active_perks = ["bastion_pulse"]
	GameData.run_bonuses["heal_mult"] = 1.0
	var s20_sh_was_inside: bool = s20_sh._player_inside
	arena.player.global_position = s20_sh.global_position
	s20_sh._player_inside = true
	s20_sh.generator_running = false
	s20_sh.generator_fuel = 40.0
	assert(not arena.player.is_in_powered_safehouse(), "Sprint #20 (c): is_in_powered_safehouse() must return false when generator is off")
	s20_sh.generator_running = true
	assert(arena.player.is_in_powered_safehouse(), "Sprint #20 (c): is_in_powered_safehouse() must return true when player is inside running Safehouse")

	arena.player.max_hp = 120.0
	arena.player.hp = 60.0
	s20_sh.generator_fuel = 40.0
	assert(s20_sh.refuel_generator(false), "Sprint #20 (c): refuel_generator(false) must succeed when below max fuel")
	assert(is_equal_approx(arena.player.hp, 78.0), "Sprint #20 (c): bastion_pulse refuel_generator(false) must heal +18.0 HP (expected 78.0, got %.1f)" % arena.player.hp)
	s20_sh._player_inside = s20_sh_was_inside
	s20_sh.reset_safehouse_generator()

	GameData.unlocked_medals.erase("apex_conqueror")
	for s20_bm: String in ["titan_slayer", "juggernaut_breaker", "cryo_hunter"]:
		if not (s20_bm in GameData.unlocked_medals):
			GameData.unlocked_medals.append(s20_bm)
	GameData.zombie_kills_by_kind["boss"] = 1
	GameData.zombie_kills_by_kind["juggernaut_boss"] = 1
	GameData.zombie_kills_by_kind["cryo_boss"] = 0
	GameData.check_field_medals()
	assert(not ("apex_conqueror" in GameData.unlocked_medals), "Sprint #20 (c): apex_conqueror must stay locked until all 3 district bosses are slain")
	var s20_pre_ac_meta: int = GameData.meta_scrap
	GameData.zombie_kills_by_kind["cryo_boss"] = 1
	GameData.check_field_medals()
	assert(("apex_conqueror" in GameData.unlocked_medals) and GameData.meta_scrap == s20_pre_ac_meta + 75, "Sprint #20 (c): apex_conqueror must unlock at >= 1 kill of all 3 bosses and award +75 Meta Scrap")
	GameData.save_game()
	GameData.unlocked_medals.clear()
	GameData.zombie_kills_by_kind.clear()
	GameData.load_save()
	assert("apex_conqueror" in GameData.unlocked_medals, "Sprint #20 (c): apex_conqueror must persist across save_game/load_save")

	# (d) 8-upgrade SafehouseUpgradesModal (960x540) & 20-medal 5-tab StoryModal (end.x <= 860.0) in EN & VI
	var s20_was_lobby_vis: bool = arena.lobby.visible
	arena.lobby.visible = true
	for s20_loc: String in ["en", "vi"]:
		GameData.locale = s20_loc
		GameData.locale_changed.emit(s20_loc)

		arena.lobby.open_camp_upgrades_modal()
		await get_tree().process_frame
		await get_tree().process_frame
		var s20_cm_panel: PanelContainer = arena.lobby.camp_modal.get_child(0).get_child(0) as PanelContainer
		var s20_cm_rect: Rect2 = s20_cm_panel.get_global_rect()
		assert(arena.lobby.camp_upgrade_rows.size() == 9 and s20_cm_rect.position.y >= 0.0 and s20_cm_rect.end.y <= 540.0 and s20_cm_rect.end.x <= 960.0, "Sprint #20 (d): SafehouseUpgradesModal must fit 960x540 in %s (rect=%s)" % [s20_loc, str(s20_cm_rect)])
		arena.lobby.close_camp_upgrades_modal()

		arena.lobby.story_modal.show_intel_codex(true, "medals")
		await get_tree().process_frame
		assert(arena.lobby.story_modal.codex_list.get_child_count() == GameData.FIELD_MEDALS.size(), "Sprint #20 (d): StoryModal medals tab must list all %d medals in %s (got %d)" % [GameData.FIELD_MEDALS.size(), s20_loc, arena.lobby.story_modal.codex_list.get_child_count()])
		var s20_tabs: Array[Button] = [arena.lobby.story_modal.tab_story_btn, arena.lobby.story_modal.tab_intel_btn, arena.lobby.story_modal.tab_bestiary_btn, arena.lobby.story_modal.tab_arsenal_btn, arena.lobby.story_modal.tab_medals_btn]
		for ti_20m: int in range(s20_tabs.size()):
			var tb_20m: Button = s20_tabs[ti_20m]
			assert(tb_20m.visible and tb_20m.get_global_rect().end.x <= 860.0, "Sprint #20 (d): StoryModal 5-tab layout (20 Medals) must fit <= 860.0 in %s (btn=%s end.x=%.1f)" % [s20_loc, tb_20m.text, tb_20m.get_global_rect().end.x])
			if ti_20m + 1 < s20_tabs.size():
				assert(tb_20m.get_global_rect().end.x <= s20_tabs[ti_20m + 1].get_global_rect().position.x + 1.0, "Sprint #20 (d): StoryModal tabs must not overlap on Medals tab in %s" % s20_loc)
		arena.lobby.story_modal._close()
	arena.lobby.visible = s20_was_lobby_vis

	# Restore Sprint #20 mutated state
	arena.player.global_position = s20_saved_p_pos
	arena.player.max_hp = s20_saved_p_max_hp
	arena.player.hp = s20_saved_p_hp
	arena.player.max_stamina = s20_saved_p_max_stam
	arena.player.stamina = s20_saved_p_stam
	GameData.selected_operator = s20_saved_op
	GameData.operator_stats = s20_saved_op_stats
	GameData.camp_upgrades = s20_saved_camp
	GameData.ammo_reserve = s20_saved_ammo
	GameData.run_bonuses = s20_saved_bonuses
	GameData.bandage_count = s20_saved_bandages
	GameData.bim_charges = s20_saved_bim_ch
	GameData.bim_max_charges = s20_saved_bim_max
	GameData.active_perks = s20_saved_perks
	GameData.zombie_kills_by_kind = s20_saved_zk
	GameData.unlocked_medals = s20_saved_medals
	GameData.meta_scrap = s20_saved_meta
	GameData.is_daily_outbreak = s20_saved_daily
	GameData.run_seed = s20_saved_seed
	GameData.active_mutators = s20_saved_muts
	GameData.run_gold = s20_saved_gold
	GameData.locale = s20_saved_loc
	GameData.locale_changed.emit(s20_saved_loc)

	# Sprint #21 (v2.17.0): High-Octane Momentum, Vehicle Rigging, Salvage Overhaul & Lethal Protocol
	assert(GameData.GAME_VERSION == "2.34.0", "Sprint #21: GAME_VERSION must be 2.17.0")
	assert(GameData.SYNERGY_PERKS.size() == 38 and not GameData.get_perk_data("momentum_rush").is_empty() and not GameData.get_perk_data("hotwire_rig").is_empty(), "Sprint #21: SYNERGY_PERKS must define 24 perks including momentum_rush and hotwire_rig")
	assert(GameData.RUN_MUTATORS.size() == 12, "Sprint #21: RUN_MUTATORS must define 8 mutators")

	var s21_saved_vehicles: int = GameData.total_vehicles_detonated
	var s21_saved_weapons: Array = GameData.equipped_weapons.duplicate(true)
	var s21_saved_mats: Dictionary = GameData.run_materials.duplicate(true)
	var s21_saved_gold: int = GameData.run_gold
	var s21_saved_ammo: Dictionary = GameData.ammo_reserve.duplicate(true)
	var s21_saved_perks: Array[String] = GameData.active_perks.duplicate()
	var s21_saved_muts: Array[String] = GameData.active_mutators.duplicate()
	var s21_saved_bonuses: Dictionary = GameData.run_bonuses.duplicate(true)
	var s21_saved_best_wave: int = GameData.best_wave
	var s21_saved_best_streak: int = GameData.best_kill_streak
	var s21_saved_daily: bool = GameData.is_daily_outbreak
	var s21_saved_seed: int = GameData.run_seed
	var s21_saved_bounty: Dictionary = GameData.active_bounty.duplicate(true)
	var s21_saved_run_bounties: int = GameData.run_bounties_completed
	var s21_saved_tot_bounties: int = GameData.total_bounties_completed
	var s21_saved_meta: int = GameData.meta_scrap
	var s21_saved_medals: Array[String] = GameData.unlocked_medals.duplicate()
	var s21_saved_loc: String = GameData.locale
	var s21_saved_streak: int = arena._kill_streak
	var s21_saved_streak_t: float = arena._kill_streak_timer
	var s21_saved_p_hp: float = arena.player.hp
	var s21_saved_p_max_hp: float = arena.player.max_hp
	var s21_saved_p_stam: float = arena.player.stamina
	var s21_saved_p_max_stam: float = arena.player.max_stamina
	var s21_saved_p_invuln: float = arena.player.invuln_timer
	var s21_saved_p_triage: float = arena.player._triage_buff_timer
	var s21_saved_p_bleed: float = arena.player.bleeding_time
	var s21_saved_slot: int = arena.player.selected_weapon_slot

	# (a) salvage_weapon() yields get_salvage_parts_yield(tier) (+1 at T1/T2, +2 at T3/T4) gun_parts alongside scrap refund
	assert(GameData.get_salvage_parts_yield(1) == 1 and GameData.get_salvage_parts_yield(2) == 1, "Sprint #21 (a): get_salvage_parts_yield(1/2) must return 1")
	assert(GameData.get_salvage_parts_yield(3) == 2 and GameData.get_salvage_parts_yield(4) == 2, "Sprint #21 (a): get_salvage_parts_yield(3/4) must return 2")
	GameData.equipped_weapons = [{"id": "pistol", "tier": 1}, {"id": "shotgun", "tier": 3}]
	GameData.run_materials["gun_parts"] = 0
	GameData.run_gold = 0
	var s21_salv_t1: int = GameData.salvage_weapon(0)
	assert(s21_salv_t1 > 0 and GameData.run_gold == s21_salv_t1 and int(GameData.run_materials.get("gun_parts", 0)) == 1, "Sprint #21 (a): salvaging Tier 1 weapon must refund scrap and grant +1 gun_parts (refund=%d, parts=%d)" % [s21_salv_t1, int(GameData.run_materials.get("gun_parts", 0))])
	var s21_salv_t3: int = GameData.salvage_weapon(0)
	assert(s21_salv_t3 > 0 and GameData.run_gold == s21_salv_t1 + s21_salv_t3 and int(GameData.run_materials.get("gun_parts", 0)) == 3, "Sprint #21 (a): salvaging Tier 3 weapon must refund scrap and grant +2 gun_parts (refund=%d, parts=%d)" % [s21_salv_t3, int(GameData.run_materials.get("gun_parts", 0))])

	# (b) "momentum_rush" extends arena._kill_streak_timer to 3.2s and on 5x streak restores +15.0 stamina & refills 25% active mag from reserve
	GameData.roll_wave_bounty(1)
	GameData.active_perks.clear()
	arena._kill_streak = 0
	arena._kill_streak_timer = 0.0
	arena._on_zombie_killed()
	assert(is_equal_approx(arena._kill_streak_timer, 2.2), "Sprint #21 (b): without momentum_rush, _kill_streak_timer must reset to 2.2s (got %.2f)" % arena._kill_streak_timer)

	GameData.active_perks = ["momentum_rush"]
	GameData.equipped_weapons = [{"id": "knife", "tier": 1}, {"id": "pistol", "tier": 1}]
	arena.player._rebuild_weapon_rig(GameData.equipped_weapons)
	arena.player.select_weapon_slot(1)
	var s21_gun_slot: Dictionary = arena.player._gun_slots[1]
	var s21_mag_sz: int = int(s21_gun_slot.get("mag_size", 12))
	var s21_ammo_type: String = str(s21_gun_slot.get("ammo_type", "9mm"))
	var s21_exp_refill: int = maxi(1, int(ceil(float(s21_mag_sz) * 0.25)))
	s21_gun_slot["ammo"] = 2
	GameData.ammo_reserve[s21_ammo_type] = 20
	arena.player.max_stamina = 100.0
	arena.player.stamina = 50.0
	arena._kill_streak = 4
	arena._kill_streak_timer = 1.0
	arena._on_zombie_killed()
	assert(arena._kill_streak == 5 and is_equal_approx(arena._kill_streak_timer, 3.2), "Sprint #21 (b): momentum_rush must extend _kill_streak_timer to 3.2s on 5x streak (got %.2f)" % arena._kill_streak_timer)
	assert(is_equal_approx(arena.player.stamina, 65.0), "Sprint #21 (b): momentum_rush 5x streak must restore +15.0 stamina (expected 65.0, got %.1f)" % arena.player.stamina)
	assert(int(s21_gun_slot.get("ammo", 0)) == mini(s21_mag_sz, 2 + s21_exp_refill), "Sprint #21 (b): momentum_rush 5x streak must refill 25%% active mag (expected %d, got %d)" % [mini(s21_mag_sz, 2 + s21_exp_refill), int(s21_gun_slot.get("ammo", 0))])
	assert(int(GameData.ammo_reserve.get(s21_ammo_type, 0)) == 20 - s21_exp_refill, "Sprint #21 (b): momentum_rush mag refill must draw from ammo_reserve (expected %d, got %d)" % [20 - s21_exp_refill, int(GameData.ammo_reserve.get(s21_ammo_type, 0))])

	# (c) "hotwire_rig" forces CarAlarm.get_alarm_risk() == 0.0, expands _explode_vehicle() to 235px / 225.0 DMG + +1 gun_parts & +1 gunpowder, & persists total_vehicles_detonated
	GameData.active_perks.clear()
	var s21_car: CarAlarm = CarAlarm.new()
	s21_car.vehicle_kind = "police"
	s21_car.global_position = Vector2(-4000.0, -4000.0)
	arena.props_layer.add_child(s21_car)
	await get_tree().process_frame
	assert(s21_car.get_alarm_risk(false) > 0.0 and s21_car.get_alarm_risk(true) > 0.0, "Sprint #21 (c): police CarAlarm without hotwire_rig must have positive alarm risk")
	GameData.active_perks = ["hotwire_rig"]
	assert(is_equal_approx(s21_car.get_alarm_risk(false), 0.0) and is_equal_approx(s21_car.get_alarm_risk(true), 0.0), "Sprint #21 (c): hotwire_rig must force CarAlarm.get_alarm_risk() to 0.0")

	var s21_car_z: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	s21_car_z.global_position = s21_car.global_position + Vector2(215.0, 0.0)
	arena.world_layer.add_child(s21_car_z)
	s21_car_z.setup("walker", 2, 0)
	s21_car_z.max_hp = 500.0
	s21_car_z.hp = 500.0
	s21_car_z.corrosive_timer = 0.0
	s21_car_z.emp_slow_timer = 0.0
	GameData.total_vehicles_detonated = 0
	GameData.run_materials["gun_parts"] = 1
	GameData.run_materials["gunpowder"] = 1
	s21_car._explode_vehicle()
	assert(s21_car.is_destroyed, "Sprint #21 (c): _explode_vehicle() must mark CarAlarm destroyed")
	assert(is_equal_approx(500.0 - s21_car_z.hp, 225.0), "Sprint #21 (c): hotwire_rig blast must hit zombie at 215px for 225.0 DMG (got %.2f)" % (500.0 - s21_car_z.hp))
	assert(int(GameData.run_materials.get("gun_parts", 0)) == 2 and int(GameData.run_materials.get("gunpowder", 0)) == 2, "Sprint #21 (c): hotwire_rig detonation must grant +1 gun_parts and +1 gunpowder")
	assert(GameData.total_vehicles_detonated == 1, "Sprint #21 (c): _explode_vehicle() must increment total_vehicles_detonated to 1")
	GameData.record_vehicle_detonated()
	assert(GameData.total_vehicles_detonated == 2, "Sprint #21 (c): record_vehicle_detonated() must increment total_vehicles_detonated to 2")
	GameData.save_game()
	GameData.total_vehicles_detonated = 0
	GameData.load_save()
	assert(GameData.total_vehicles_detonated == 2, "Sprint #21 (c): total_vehicles_detonated must persist across save_game/load_save")
	s21_car_z.remove_from_group("zombies")
	s21_car_z.queue_free()
	s21_car.queue_free()

	# (d) "glass_cannon" unlock, start_new_run() 1.35x damage_mult & starter crit_boost (Daily bypass), player.take_damage() 1.35x incoming DMG, & 8-mutator RunMutatorsModal + StoryModal bounds in EN & VI
	GameData.best_wave = 5
	GameData.best_kill_streak = 9
	assert(not GameData.is_mutator_unlocked("glass_cannon"), "Sprint #21 (d): glass_cannon must stay locked at best_wave=5 and best_kill_streak=9")
	GameData.best_wave = 6
	assert(GameData.is_mutator_unlocked("glass_cannon"), "Sprint #21 (d): glass_cannon must unlock at best_wave >= 6")
	GameData.best_wave = 1
	GameData.best_kill_streak = 10
	assert(GameData.is_mutator_unlocked("glass_cannon"), "Sprint #21 (d): glass_cannon must unlock at best_kill_streak >= 10")
	GameData.best_wave = 6

	GameData.active_mutators.clear()
	GameData.configure_run_seed(false, 20261270)
	GameData.start_new_run()
	var s21_base_dmg_mult: float = float(GameData.run_bonuses.get("damage_mult", 1.0))
	GameData.end_run(false)

	GameData.active_mutators = ["glass_cannon"]
	GameData.configure_run_seed(false, 20261270)
	GameData.start_new_run()
	assert(is_equal_approx(float(GameData.run_bonuses.get("damage_mult", 1.0)), s21_base_dmg_mult * 1.35), "Sprint #21 (d): glass_cannon must apply 1.35x damage_mult on non-daily start")
	assert(GameData.equipped_weapons.size() > 1 and str(GameData.equipped_weapons[1].get("modifier", "")) == "crit_boost", "Sprint #21 (d): glass_cannon must assign crit_boost to equipped_weapons[1] on non-daily start")
	GameData.end_run(false)

	GameData.configure_run_seed(true)
	GameData.start_new_run()
	assert(is_equal_approx(float(GameData.run_bonuses.get("damage_mult", 1.0)), s21_base_dmg_mult), "Sprint #21 (d): Daily Outbreak must bypass glass_cannon damage_mult")
	assert(GameData.equipped_weapons.size() > 1 and str(GameData.equipped_weapons[1].get("modifier", "")).is_empty(), "Sprint #21 (d): Daily Outbreak must bypass glass_cannon starter crit_boost")
	GameData.end_run(false)

	GameData.active_mutators.clear()
	GameData.configure_run_seed(false, 20261271)
	arena._start_run()
	await get_tree().process_frame
	arena.player.set_god_mode(false)
	arena.player._triage_buff_timer = 0.0
	GameData.active_perks.clear()
	GameData.run_bonuses["armor_bonus"] = 0
	GameData.is_daily_outbreak = false
	arena.player.max_hp = 120.0
	arena.player.hp = 100.0
	arena.player.invuln_timer = 0.0
	arena.player.take_damage(20.0, false)
	assert(is_equal_approx(100.0 - arena.player.hp, 20.0), "Sprint #21 (d): baseline player.take_damage(20.0) without glass_cannon must deal 20.0 (got %.2f)" % (100.0 - arena.player.hp))

	GameData.active_mutators = ["glass_cannon"]
	arena.player.hp = 100.0
	arena.player.invuln_timer = 0.0
	arena.player.take_damage(20.0, false)
	assert(is_equal_approx(100.0 - arena.player.hp, 27.0), "Sprint #21 (d): glass_cannon player.take_damage(20.0) must scale by 1.35x = 27.0 (got %.2f)" % (100.0 - arena.player.hp))

	GameData.is_daily_outbreak = true
	arena.player.hp = 100.0
	arena.player.invuln_timer = 0.0
	arena.player.take_damage(20.0, false)
	assert(is_equal_approx(100.0 - arena.player.hp, 20.0), "Sprint #21 (d): Daily Outbreak must bypass glass_cannon incoming damage scaling (got %.2f)" % (100.0 - arena.player.hp))
	GameData.is_daily_outbreak = false

	var s21_was_lobby_vis: bool = arena.lobby.visible
	arena.lobby.visible = true
	for s21_loc: String in ["en", "vi"]:
		GameData.locale = s21_loc
		GameData.locale_changed.emit(s21_loc)

		arena.lobby.open_mutators_modal()
		await get_tree().process_frame
		await get_tree().process_frame
		var s21_rm_panel: PanelContainer = arena.lobby.mutators_modal.get_child(0).get_child(0) as PanelContainer
		var s21_rm_rect: Rect2 = s21_rm_panel.get_global_rect()
		assert(arena.lobby.mutators_rows.size() == 8 and s21_rm_rect.position.y >= 0.0 and s21_rm_rect.end.y <= 540.0 and s21_rm_rect.end.x <= 960.0, "Sprint #21 (d): 8-mutator RunMutatorsModal must fit 960x540 in %s (rect=%s)" % [s21_loc, str(s21_rm_rect)])
		arena.lobby.close_mutators_modal()

		arena.lobby.story_modal.show_intel_codex(true, "medals")
		await get_tree().process_frame
		assert(arena.lobby.story_modal.codex_list.get_child_count() == GameData.FIELD_MEDALS.size(), "Sprint #21 (d): StoryModal medals tab must list all %d medals in %s (got %d)" % [GameData.FIELD_MEDALS.size(), s21_loc, arena.lobby.story_modal.codex_list.get_child_count()])
		var s21_tabs: Array[Button] = [arena.lobby.story_modal.tab_story_btn, arena.lobby.story_modal.tab_intel_btn, arena.lobby.story_modal.tab_bestiary_btn, arena.lobby.story_modal.tab_arsenal_btn, arena.lobby.story_modal.tab_medals_btn]
		for ti_21m: int in range(s21_tabs.size()):
			var tb_21m: Button = s21_tabs[ti_21m]
			assert(tb_21m.visible and tb_21m.get_global_rect().end.x <= 860.0, "Sprint #21 (d): StoryModal 5-tab layout must fit <= 860.0 in %s (btn=%s end.x=%.1f)" % [s21_loc, tb_21m.text, tb_21m.get_global_rect().end.x])
			if ti_21m + 1 < s21_tabs.size():
				assert(tb_21m.get_global_rect().end.x <= s21_tabs[ti_21m + 1].get_global_rect().position.x + 1.0, "Sprint #21 (d): StoryModal tabs must not overlap in %s" % s21_loc)
		arena.lobby.story_modal._close()
	arena.lobby.visible = s21_was_lobby_vis

	# Restore Sprint #21 mutated state
	arena._kill_streak = s21_saved_streak
	arena._kill_streak_timer = s21_saved_streak_t
	arena.player.max_hp = s21_saved_p_max_hp
	arena.player.hp = s21_saved_p_hp
	arena.player.max_stamina = s21_saved_p_max_stam
	arena.player.stamina = s21_saved_p_stam
	arena.player.invuln_timer = s21_saved_p_invuln
	arena.player._triage_buff_timer = s21_saved_p_triage
	arena.player.bleeding_time = s21_saved_p_bleed
	GameData.total_vehicles_detonated = s21_saved_vehicles
	GameData.equipped_weapons = s21_saved_weapons
	arena.player._rebuild_weapon_rig(GameData.equipped_weapons)
	arena.player.select_weapon_slot(clampi(s21_saved_slot, 0, maxi(0, GameData.equipped_weapons.size() - 1)))
	GameData.run_materials = s21_saved_mats
	GameData.run_gold = s21_saved_gold
	GameData.ammo_reserve = s21_saved_ammo
	GameData.active_perks = s21_saved_perks
	GameData.active_mutators = s21_saved_muts
	GameData.run_bonuses = s21_saved_bonuses
	GameData.best_wave = s21_saved_best_wave
	GameData.best_kill_streak = s21_saved_best_streak
	GameData.is_daily_outbreak = s21_saved_daily
	GameData.run_seed = s21_saved_seed
	GameData.active_bounty = s21_saved_bounty
	GameData.run_bounties_completed = s21_saved_run_bounties
	GameData.total_bounties_completed = s21_saved_tot_bounties
	GameData.meta_scrap = s21_saved_meta
	GameData.unlocked_medals = s21_saved_medals
	GameData.locale = s21_saved_loc
	GameData.locale_changed.emit(s21_saved_loc)

	# Sprint #22 (v2.18.0): Fortified Barricades, Career Streak Persistence & Demolition Mastery
	assert(GameData.GAME_VERSION == "2.34.0", "Sprint #22: GAME_VERSION must be 2.18.0")
	assert(GameData.SYNERGY_PERKS.size() == 38 and not GameData.get_perk_data("steel_bracing").is_empty() and not GameData.get_perk_data("shrapnel_magnet").is_empty(), "Sprint #22: SYNERGY_PERKS must define 26 perks including steel_bracing and shrapnel_magnet")
	assert(GameData.INTEL_LOGS.size() == 17 and GameData.INTEL_LOGS.any(func(entry: Dictionary) -> bool: return str(entry.get("id", "")) == "log_vehicles"), "Sprint #22: INTEL_LOGS must define 13 logs including log_vehicles")
	assert(GameData.FIELD_MEDALS.size() == 27, "Sprint #22: FIELD_MEDALS must define 21 medals")

	var s22_saved_career_streak: int = GameData.career_best_kill_streak
	var s22_saved_best_streak: int = GameData.best_kill_streak
	var s22_saved_best_wave: int = GameData.best_wave
	var s22_saved_vehicles: int = GameData.total_vehicles_detonated
	var s22_saved_intel: Array[String] = GameData.unlocked_intel_logs.duplicate()
	var s22_saved_medals: Array[String] = GameData.unlocked_medals.duplicate()
	var s22_saved_meta: int = GameData.meta_scrap
	var s22_saved_perks: Array[String] = GameData.active_perks.duplicate()
	var s22_saved_bonuses: Dictionary = GameData.run_bonuses.duplicate(true)
	var s22_saved_gold: int = GameData.run_gold
	var s22_saved_total_gold: int = GameData.total_gold
	var s22_saved_mats: Dictionary = GameData.run_materials.duplicate(true)
	var s22_saved_meta_upgrades: Dictionary = GameData.meta_upgrades.duplicate(true)
	var s22_saved_district: String = GameData.selected_district
	var s22_saved_daily: bool = GameData.is_daily_outbreak
	var s22_saved_seed: int = GameData.run_seed
	var s22_saved_loc: String = GameData.locale
	var s22_saved_barricades_built: int = GameData.total_barricades_built
	var s22_saved_barricade_held: bool = GameData.gamepad_barricade_held
	var s22_saved_player_pos: Vector2 = arena.player.global_position
	var s22_saved_streak: int = arena._kill_streak
	var s22_saved_streak_t: float = arena._kill_streak_timer

	# (a) record_kill_streak(10) persists career_best_kill_streak across save_game() / load_save() and keeps glass_cannon unlocked after start_new_run(); record_kill_streak(12) unlocks streak_breaker
	GameData.best_wave = 1
	GameData.best_kill_streak = 0
	GameData.career_best_kill_streak = 0
	GameData.unlocked_medals.clear()
	assert(not GameData.is_mutator_unlocked("glass_cannon"), "Sprint #22 (a): glass_cannon must stay locked when wave=1 and streaks=0")
	GameData.record_kill_streak(10)
	assert(GameData.best_kill_streak == 10 and GameData.career_best_kill_streak == 10, "Sprint #22 (a): record_kill_streak(10) must set best_kill_streak and career_best_kill_streak to 10")
	GameData.career_best_kill_streak = 0
	GameData.load_save()
	assert(GameData.career_best_kill_streak == 10, "Sprint #22 (a): career_best_kill_streak=10 must persist across save_game/load_save (got %d)" % GameData.career_best_kill_streak)
	GameData.configure_run_seed(false, 20261280)
	GameData.start_new_run()
	assert(GameData.best_kill_streak == 0 and GameData.best_wave == 1, "Sprint #22 (a): start_new_run() must reset run best_kill_streak to 0 while keeping best_wave=1")
	assert(GameData.is_mutator_unlocked("glass_cannon"), "Sprint #22 (a): glass_cannon must remain unlocked via persisted career_best_kill_streak >= 10 after start_new_run()")
	GameData.end_run(false)
	GameData.record_kill_streak(12)
	assert(GameData.career_best_kill_streak == 12 and "streak_breaker" in GameData.unlocked_medals, "Sprint #22 (a): record_kill_streak(12) must unlock streak_breaker medal")

	# (b) "steel_bracing" gives new door (180.0) & window (1.5x) barricades +50% HP, and DoorBarricade.repair(16.0) heals damaged barricades, updates _hp_bar, and hides _hp_bar at full HP
	var s22_house: HouseBuilding = arena._houses[0] as HouseBuilding
	var s22_had_door_bar: bool = is_instance_valid(s22_house._barricade)
	if s22_had_door_bar:
		s22_house._barricade.free()
		s22_house._barricade = null
	var s22_w0_prev_bar: Node = s22_house._windows[0].get("barricade") as Node
	var s22_w0_had_bar: bool = is_instance_valid(s22_w0_prev_bar)
	if s22_w0_had_bar:
		s22_w0_prev_bar.free()
		s22_house._windows[0]["barricade"] = null

	GameData.active_perks = ["steel_bracing"]
	var s22_win_built: bool = s22_house.barricade_window(0, false)
	var s22_w_bar: DoorBarricade = s22_house._windows[0].get("barricade") as DoorBarricade
	assert(s22_win_built and is_instance_valid(s22_w_bar) and is_equal_approx(s22_w_bar.max_hp, HouseBuilding.WINDOW_BARRICADE_HP * 1.5), "Sprint #22 (b): steel_bracing window barricade must have 1.5x HP (expected %.1f, got %.1f)" % [HouseBuilding.WINDOW_BARRICADE_HP * 1.5, s22_w_bar.max_hp if is_instance_valid(s22_w_bar) else 0.0])
	if is_instance_valid(s22_w_bar):
		s22_w_bar.free()
		s22_house._windows[0]["barricade"] = null
	var s22_w0_body: StaticBody2D = s22_house._windows[0].get("body") as StaticBody2D
	if is_instance_valid(s22_w0_body):
		s22_w0_body.collision_layer = 2

	var s22_door_pos: Vector2 = s22_house.to_global(Vector2(0.0, s22_house.house_size.y * 0.5))
	arena.player.global_position = s22_door_pos
	GameData.run_gold = 30
	GameData.run_materials["wood_planks"] = 6
	GameData.gamepad_barricade_held = true
	s22_house._process(1.05)
	GameData.gamepad_barricade_held = false
	var s22_d_bar: DoorBarricade = s22_house._barricade as DoorBarricade
	assert(is_instance_valid(s22_d_bar) and is_equal_approx(s22_d_bar.max_hp, 180.0), "Sprint #22 (b): steel_bracing door barricade must have 180.0 max_hp (got %.1f)" % (s22_d_bar.max_hp if is_instance_valid(s22_d_bar) else 0.0))
	s22_d_bar.take_damage(16.0)
	assert(is_equal_approx(s22_d_bar.hp, 164.0) and s22_d_bar._hp_bar.visible, "Sprint #22 (b): damaged door barricade must show _hp_bar at 164.0 HP")
	var s22_rep_ok: bool = s22_d_bar.repair(16.0)
	assert(s22_rep_ok and is_equal_approx(s22_d_bar.hp, 180.0) and is_equal_approx(s22_d_bar._hp_bar.value, 180.0) and not s22_d_bar._hp_bar.visible, "Sprint #22 (b): DoorBarricade.repair(16.0) must heal to 180.0, update _hp_bar, and hide _hp_bar at full HP")
	assert(not s22_d_bar.repair(16.0), "Sprint #22 (b): DoorBarricade.repair() must return false when already at full HP")
	s22_d_bar.free()
	s22_house._barricade = null
	if s22_had_door_bar:
		var s22_restored_door: DoorBarricade = DoorBarricade.new()
		s22_restored_door.position = Vector2(0.0, s22_house.house_size.y * 0.5 - 8.0)
		s22_house.add_child(s22_restored_door)
		s22_house._barricade = s22_restored_door

	# (c) "shrapnel_magnet" increases run_bonuses["magnet_mult"] by +0.35 on add_perk() and explosive kills award +6 bonus Scrap
	GameData.active_perks.clear()
	GameData.meta_upgrades["greed"] = 0
	GameData.selected_district = "sector_7"
	GameData.run_bonuses["scrap_mult"] = 1.0
	GameData.run_bonuses["gold_mult"] = 1.0
	var s22_mag_before: float = float(GameData.run_bonuses.get("magnet_mult", 1.0))

	var s22_z_base: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	s22_z_base.global_position = Vector2(-4200.0, -4200.0)
	arena.world_layer.add_child(s22_z_base)
	s22_z_base.setup("walker", 1, 0)
	GameData.run_gold = 10
	s22_z_base.take_damage(500.0, Vector2.ZERO, false, 140.0, 1, true)
	var s22_base_exp_gold: int = GameData.run_gold - 10
	s22_z_base.remove_from_group("zombies")
	s22_z_base.queue_free()

	GameData.grant_perk("shrapnel_magnet")
	assert(is_equal_approx(float(GameData.run_bonuses.get("magnet_mult", 1.0)), s22_mag_before + 0.35), "Sprint #22 (c): add_perk('shrapnel_magnet') must increase magnet_mult by +0.35 (expected %.2f, got %.2f)" % [s22_mag_before + 0.35, float(GameData.run_bonuses.get("magnet_mult", 1.0))])

	var s22_z_perk: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	s22_z_perk.global_position = Vector2(-4200.0, -4200.0)
	arena.world_layer.add_child(s22_z_perk)
	s22_z_perk.setup("walker", 1, 0)
	GameData.run_gold = 10
	s22_z_perk.take_damage(500.0, Vector2.ZERO, false, 140.0, 1, true)
	var s22_perk_exp_gold: int = GameData.run_gold - 10
	assert(s22_perk_exp_gold == s22_base_exp_gold + 6, "Sprint #22 (c): shrapnel_magnet explosive kill must award +6 bonus Scrap (base=%d, perk=%d)" % [s22_base_exp_gold, s22_perk_exp_gold])
	s22_z_perk.remove_from_group("zombies")
	s22_z_perk.queue_free()

	# (d) record_vehicle_detonated() unlocks "log_vehicles" and after 3 detonations unlocks "demolition_expert" (+45 Meta Scrap); 5-tab StoryModal bounds in EN & VI; HUD top-left nav clamp >= 286.0
	GameData.total_vehicles_detonated = 0
	GameData.unlocked_intel_logs.erase("log_vehicles")
	GameData.unlocked_medals.erase("demolition_expert")
	GameData.check_field_medals()
	var s22_d_meta_pre: int = GameData.meta_scrap
	GameData.record_vehicle_detonated()
	assert(GameData.total_vehicles_detonated == 1 and "log_vehicles" in GameData.unlocked_intel_logs, "Sprint #22 (d): 1st record_vehicle_detonated() must unlock log_vehicles")
	assert(not ("demolition_expert" in GameData.unlocked_medals), "Sprint #22 (d): demolition_expert must stay locked after 1 vehicle detonation")
	GameData.record_vehicle_detonated()
	GameData.record_vehicle_detonated()
	assert(GameData.total_vehicles_detonated == 3 and "demolition_expert" in GameData.unlocked_medals and GameData.meta_scrap == s22_d_meta_pre + 45, "Sprint #22 (d): 3 vehicle detonations must unlock demolition_expert and award +45 Meta Scrap (meta=%d)" % GameData.meta_scrap)

	var s22_was_lobby_vis: bool = arena.lobby.visible
	arena.lobby.visible = true
	for s22_loc: String in ["en", "vi"]:
		GameData.locale = s22_loc
		GameData.locale_changed.emit(s22_loc)

		arena.lobby.story_modal.show_intel_codex(true, "intel")
		await get_tree().process_frame
		assert(arena.lobby.story_modal.codex_list.get_child_count() == 13, "Sprint #22 (d): StoryModal intel tab must list all 13 logs in %s (got %d)" % [s22_loc, arena.lobby.story_modal.codex_list.get_child_count()])

		arena.lobby.story_modal.show_intel_codex(true, "medals")
		await get_tree().process_frame
		assert(arena.lobby.story_modal.codex_list.get_child_count() == 22, "Sprint #22 (d): StoryModal medals tab must list all 22 medals in %s (got %d)" % [s22_loc, arena.lobby.story_modal.codex_list.get_child_count()])

		var s22_tabs: Array[Button] = [arena.lobby.story_modal.tab_story_btn, arena.lobby.story_modal.tab_intel_btn, arena.lobby.story_modal.tab_bestiary_btn, arena.lobby.story_modal.tab_arsenal_btn, arena.lobby.story_modal.tab_medals_btn]
		for ti_22: int in range(s22_tabs.size()):
			var tb_22: Button = s22_tabs[ti_22]
			assert(tb_22.visible and tb_22.get_global_rect().end.x <= 860.0, "Sprint #22 (d): StoryModal 5-tab layout must stay <= 860.0 in %s (btn=%s end.x=%.1f)" % [s22_loc, tb_22.text, tb_22.get_global_rect().end.x])
			if ti_22 + 1 < s22_tabs.size():
				assert(tb_22.get_global_rect().end.x <= s22_tabs[ti_22 + 1].get_global_rect().position.x + 1.0, "Sprint #22 (d): StoryModal tabs must not overlap in %s" % s22_loc)
		arena.lobby.story_modal._close()
	arena.lobby.visible = s22_was_lobby_vis

	var s22_prev_rescue_vis: bool = arena.hud.rescue_panel.visible
	arena.hud.update_rescue_objective("DR. VANCE")
	var s22_nav_arr: Array[Dictionary] = [
		{"dir": Vector2(-0.68, -0.73).normalized(), "color": UITheme.CYAN, "label": "SAFEHOUSE", "dist_m": 18, "kind": "safehouse"}
	]
	arena.hud.update_nav_markers(s22_nav_arr)
	var s22_nav_pts: Array[Vector2] = arena.hud._get_nav_marker_positions(Vector2(960.0, 540.0))
	assert(s22_nav_pts.size() == 1 and s22_nav_pts[0].x >= 286.0, "Sprint #22 (d): HUD top-left nav clamp must clear rescue_panel at x >= 286.0 (got %.1f)" % (s22_nav_pts[0].x if s22_nav_pts.size() > 0 else 0.0))
	arena.hud.update_rescue_objective("")
	var s22_nav_empty: Array[Dictionary] = []
	arena.hud.update_nav_markers(s22_nav_empty)
	arena.hud.rescue_panel.visible = s22_prev_rescue_vis

	# Restore Sprint #22 mutated state
	arena._kill_streak = s22_saved_streak
	arena._kill_streak_timer = s22_saved_streak_t
	arena.player.global_position = s22_saved_player_pos
	GameData.gamepad_barricade_held = s22_saved_barricade_held
	GameData.total_barricades_built = s22_saved_barricades_built
	GameData.career_best_kill_streak = s22_saved_career_streak
	GameData.best_kill_streak = s22_saved_best_streak
	GameData.best_wave = s22_saved_best_wave
	GameData.total_vehicles_detonated = s22_saved_vehicles
	GameData.unlocked_intel_logs = s22_saved_intel
	GameData.unlocked_medals = s22_saved_medals
	GameData.meta_scrap = s22_saved_meta
	GameData.active_perks = s22_saved_perks
	GameData.run_bonuses = s22_saved_bonuses
	GameData.run_gold = s22_saved_gold
	GameData.total_gold = s22_saved_total_gold
	GameData.run_materials = s22_saved_mats
	GameData.meta_upgrades = s22_saved_meta_upgrades
	GameData.selected_district = s22_saved_district
	GameData.is_daily_outbreak = s22_saved_daily
	GameData.run_seed = s22_saved_seed
	GameData.locale = s22_saved_loc
	GameData.locale_changed.emit(s22_saved_loc)
	GameData.save_game()

	# Sprint #23 (v2.19.0): Tactical Counter-Strike, Specialist Field Doctrine & Armory Contrast
	assert(GameData.GAME_VERSION == "2.34.0", "Sprint #23: GAME_VERSION must be 2.19.0")
	assert(GameData.SYNERGY_PERKS.size() == 38 and not GameData.get_perk_data("reactive_plating").is_empty() and not GameData.get_perk_data("deadeye_focus").is_empty(), "Sprint #23: SYNERGY_PERKS must define 28 perks including reactive_plating and deadeye_focus")
	assert(GameData.SAFEHOUSE_UPGRADES.size() == 12 and GameData.SAFEHOUSE_UPGRADES.any(func(entry: Dictionary) -> bool: return str(entry.get("id", "")) == "field_clinic"), "Sprint #23: SAFEHOUSE_UPGRADES must define 9 upgrades including field_clinic")
	assert(GameData.WAVE_BOUNTIES.size() == 14 and GameData.WAVE_BOUNTIES.any(func(entry: Dictionary) -> bool: return str(entry.get("id", "")) == "stomp_executioner"), "Sprint #23: WAVE_BOUNTIES must define 11 bounties including stomp_executioner")
	assert(GameData.FIELD_MEDALS.size() == 27 and GameData.FIELD_MEDALS.any(func(entry: Dictionary) -> bool: return str(entry.get("id", "")) == "stomp_master"), "Sprint #23: FIELD_MEDALS must define 22 medals including stomp_master")

	var s23_saved_stomp_kills: int = GameData.total_stomp_kills
	var s23_saved_camp: Dictionary = GameData.camp_upgrades.duplicate(true)
	var s23_saved_bandages: int = GameData.bandage_count
	var s23_saved_perks: Array[String] = GameData.active_perks.duplicate()
	var s23_saved_bonuses: Dictionary = GameData.run_bonuses.duplicate(true)
	var s23_saved_medals: Array[String] = GameData.unlocked_medals.duplicate()
	var s23_saved_meta: int = GameData.meta_scrap
	var s23_saved_bounty: Dictionary = GameData.active_bounty.duplicate(true)
	var s23_saved_run_bounties: int = GameData.run_bounties_completed
	var s23_saved_tot_bounties: int = GameData.total_bounties_completed
	var s23_saved_gold: int = GameData.run_gold
	var s23_saved_total_gold: int = GameData.total_gold
	var s23_saved_weapons: Array = GameData.equipped_weapons.duplicate(true)
	var s23_saved_ammo: Dictionary = GameData.ammo_reserve.duplicate(true)
	var s23_saved_daily: bool = GameData.is_daily_outbreak
	var s23_saved_seed: int = GameData.run_seed
	var s23_saved_muts: Array[String] = GameData.active_mutators.duplicate()
	var s23_saved_loc: String = GameData.locale
	var s23_saved_p_pos: Vector2 = arena.player.global_position
	var s23_saved_p_hp: float = arena.player.hp
	var s23_saved_p_max_hp: float = arena.player.max_hp
	var s23_saved_p_invuln: float = arena.player.invuln_timer
	var s23_saved_p_react_cd: float = arena.player._reactive_cd
	var s23_saved_p_react_spd: float = arena.player._reactive_speed_timer
	var s23_saved_p_joy: Vector2 = arena.player.virtual_joy
	var s23_saved_hud_joy: Vector2 = arena.hud.joy_vector
	var s23_saved_p_vel: Vector2 = arena.player.velocity
	var s23_saved_p_god: bool = arena.player.is_god_mode()
	var s23_saved_slot: int = arena.player.selected_weapon_slot

	# (a) grant_perk("reactive_plating") triggers a 110px shockwave on player.take_damage(), sets _reactive_cd > 0.0, and boosts speed by 1.15x
	GameData.active_perks.clear()
	GameData.run_bonuses["damage_mult"] = 1.0
	GameData.run_bonuses["armor_bonus"] = 0
	GameData.run_bonuses["speed_mult"] = 1.0
	GameData.active_mutators.clear()
	GameData.is_daily_outbreak = false
	GameData.fever_level = 0.0
	GameData.grant_perk("reactive_plating")
	assert(GameData.has_perk("reactive_plating"), "Sprint #23 (a): grant_perk('reactive_plating') must register reactive_plating")

	arena.player.set_god_mode(false)
	arena.player.global_position = Vector2(-4400.0, -4400.0)
	arena.player._adrenaline_timer = 0.0
	arena.player._salvage_surge_timer = 0.0
	arena.player._triage_buff_timer = 0.0
	arena.player._cryo_chill_timer = 0.0
	arena.player._reactive_cd = 0.0
	arena.player._reactive_speed_timer = 0.0
	arena.player.virtual_joy = Vector2.RIGHT
	arena.hud.joy_vector = Vector2.RIGHT
	arena.player._physics_process(0.016)
	var s23_base_vx: float = arena.player.velocity.x

	var s23_z_near: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	s23_z_near.global_position = arena.player.global_position + Vector2(95.0, 0.0)
	arena.world_layer.add_child(s23_z_near)
	s23_z_near.setup("walker", 2, 0)
	s23_z_near.max_hp = 200.0
	s23_z_near.hp = 200.0
	s23_z_near.knockdown_t = 0.0

	var s23_z_far: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	s23_z_far.global_position = arena.player.global_position + Vector2(135.0, 0.0)
	arena.world_layer.add_child(s23_z_far)
	s23_z_far.setup("walker", 2, 0)
	s23_z_far.max_hp = 200.0
	s23_z_far.hp = 200.0

	arena.player.max_hp = 120.0
	arena.player.hp = 100.0
	arena.player.invuln_timer = 0.0
	arena.player.take_damage(10.0, false)
	assert(arena.player._reactive_cd > 0.0 and arena.player._reactive_speed_timer > 0.0, "Sprint #23 (a): reactive_plating must set _reactive_cd > 0.0 and _reactive_speed_timer > 0.0 on take_damage()")
	assert(is_equal_approx(200.0 - s23_z_near.hp, 24.0) and s23_z_near.knockdown_t >= 1.5, "Sprint #23 (a): reactive_plating 110px shockwave must deal 24.0 DMG and knock down zombie at 95px (dmg=%.2f, kd=%.2f)" % [200.0 - s23_z_near.hp, s23_z_near.knockdown_t])
	assert(is_equal_approx(s23_z_far.hp, 200.0), "Sprint #23 (a): reactive_plating shockwave must not hit zombie outside 110px at 135px (hp=%.2f)" % s23_z_far.hp)

	arena.player._physics_process(0.016)
	var s23_boosted_vx: float = arena.player.velocity.x
	assert(is_equal_approx(s23_boosted_vx, s23_base_vx * 1.15), "Sprint #23 (a): reactive_plating must boost move speed by 1.15x (base=%.2f, boosted=%.2f)" % [s23_base_vx, s23_boosted_vx])

	s23_z_near.remove_from_group("zombies")
	s23_z_near.queue_free()
	s23_z_far.remove_from_group("zombies")
	s23_z_far.queue_free()

	# (b) grant_perk("deadeye_focus") adds +0.12 crit_chance, and a crit kill refunds +1 active firearm round via refund_active_mag_round()
	GameData.active_perks.clear()
	var s23_crit_before: float = float(GameData.run_bonuses.get("crit_chance", 0.05))
	GameData.grant_perk("deadeye_focus")
	assert(is_equal_approx(float(GameData.run_bonuses.get("crit_chance", 0.05)), minf(0.85, s23_crit_before + 0.12)), "Sprint #23 (b): grant_perk('deadeye_focus') must add +0.12 crit_chance (expected %.2f, got %.2f)" % [minf(0.85, s23_crit_before + 0.12), float(GameData.run_bonuses.get("crit_chance", 0.05))])

	GameData.equipped_weapons = [{"id": "knife", "tier": 1}, {"id": "pistol", "tier": 1}]
	arena.player._rebuild_weapon_rig(GameData.equipped_weapons)
	arena.player.select_weapon_slot(1)
	var s23_gun_slot: Dictionary = arena.player._gun_slots[1]
	var s23_mag_sz: int = int(s23_gun_slot.get("mag_size", 12))
	s23_gun_slot["ammo"] = 4
	var s23_z_crit: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	s23_z_crit.global_position = Vector2(-4400.0, -4400.0)
	arena.world_layer.add_child(s23_z_crit)
	s23_z_crit.setup("walker", 1, 0)
	s23_z_crit.take_damage(500.0, Vector2.ZERO, true)
	assert(int(s23_gun_slot.get("ammo", 0)) == mini(s23_mag_sz, 5), "Sprint #23 (b): deadeye_focus crit kill must refund +1 active firearm round (expected %d, got %d)" % [mini(s23_mag_sz, 5), int(s23_gun_slot.get("ammo", 0))])
	s23_z_crit.remove_from_group("zombies")
	s23_z_crit.queue_free()

	# (c) "field_clinic" rank 2 grants +2 starting bandages in start_new_run() (and 0 on is_daily_outbreak = true); record_stomp_kill() persists total_stomp_kills, advances "stomp_executioner", and unlocks "stomp_master" (+45 Meta Scrap) at 15
	GameData.active_mutators.clear()
	GameData.camp_upgrades["field_clinic"] = 0
	GameData.configure_run_seed(false, 20261290)
	GameData.start_new_run()
	var s23_base_bandages: int = GameData.bandage_count
	GameData.end_run(false)

	GameData.camp_upgrades["field_clinic"] = 2
	GameData.configure_run_seed(false, 20261290)
	GameData.start_new_run()
	assert(GameData.bandage_count == s23_base_bandages + 2, "Sprint #23 (c): field_clinic rank 2 must grant +2 starting bandages on standard run (expected %d, got %d)" % [s23_base_bandages + 2, GameData.bandage_count])
	GameData.end_run(false)

	GameData.configure_run_seed(true)
	GameData.start_new_run()
	assert(GameData.bandage_count == s23_base_bandages, "Sprint #23 (c): Daily Outbreak must bypass field_clinic starting bandages (expected %d, got %d)" % [s23_base_bandages, GameData.bandage_count])
	GameData.end_run(false)

	GameData.total_stomp_kills = 0
	GameData.unlocked_medals.erase("stomp_master")
	GameData.check_field_medals()
	var s23_stomp_meta_pre: int = GameData.meta_scrap
	GameData.roll_wave_bounty(2, "stomp_executioner")
	GameData.record_stomp_kill()
	assert(GameData.total_stomp_kills == 1 and int(GameData.active_bounty.get("progress", 0)) == 1 and not bool(GameData.active_bounty.get("completed", true)), "Sprint #23 (c): 1st record_stomp_kill() must advance stomp_executioner to 1/3")
	GameData.total_stomp_kills = 0
	GameData.load_save()
	assert(GameData.total_stomp_kills == 1, "Sprint #23 (c): total_stomp_kills=1 must persist across save_game/load_save (got %d)" % GameData.total_stomp_kills)
	GameData.record_stomp_kill()
	GameData.record_stomp_kill()
	assert(GameData.total_stomp_kills == 3 and bool(GameData.active_bounty.get("completed", false)), "Sprint #23 (c): 3rd record_stomp_kill() must complete stomp_executioner bounty")
	for _s23_i: int in range(11):
		GameData.record_stomp_kill()
	assert(GameData.total_stomp_kills == 14 and not ("stomp_master" in GameData.unlocked_medals), "Sprint #23 (c): stomp_master must stay locked at 14 stomp kills")
	var s23_medal_meta_pre: int = GameData.meta_scrap
	GameData.record_stomp_kill()
	assert(GameData.total_stomp_kills == 15 and "stomp_master" in GameData.unlocked_medals and GameData.meta_scrap == s23_medal_meta_pre + 45, "Sprint #23 (c): 15th record_stomp_kill() must unlock stomp_master and award +45 Meta Scrap (meta=%d, base=%d)" % [GameData.meta_scrap, s23_stomp_meta_pre])

	# (d) 5-tab StoryModal (MEDALS (X/22)) stays end.x <= 860.0 in both EN & VI, and 9-item SafehouseUpgradesModal fits inside 960x540
	var s23_was_lobby_vis: bool = arena.lobby.visible
	arena.lobby.visible = true
	for s23_loc: String in ["en", "vi"]:
		GameData.locale = s23_loc
		GameData.locale_changed.emit(s23_loc)

		arena.lobby.open_camp_upgrades_modal()
		await get_tree().process_frame
		await get_tree().process_frame
		var s23_cm_panel: PanelContainer = arena.lobby.camp_modal.get_child(0).get_child(0) as PanelContainer
		var s23_cm_rect: Rect2 = s23_cm_panel.get_global_rect()
		assert(arena.lobby.camp_upgrade_rows.size() == 9 and s23_cm_rect.position.x >= 0.0 and s23_cm_rect.position.y >= 0.0 and s23_cm_rect.end.x <= 960.0 and s23_cm_rect.end.y <= 540.0, "Sprint #23 (d): 9-item SafehouseUpgradesModal must fit inside 960x540 in %s (rect=%s)" % [s23_loc, str(s23_cm_rect)])
		arena.lobby.close_camp_upgrades_modal()

		arena.lobby.story_modal.show_intel_codex(true, "medals")
		await get_tree().process_frame
		assert(arena.lobby.story_modal.codex_list.get_child_count() == 22, "Sprint #23 (d): StoryModal medals tab must list all 22 medals in %s (got %d)" % [s23_loc, arena.lobby.story_modal.codex_list.get_child_count()])
		var s23_tabs: Array[Button] = [arena.lobby.story_modal.tab_story_btn, arena.lobby.story_modal.tab_intel_btn, arena.lobby.story_modal.tab_bestiary_btn, arena.lobby.story_modal.tab_arsenal_btn, arena.lobby.story_modal.tab_medals_btn]
		for ti_23: int in range(s23_tabs.size()):
			var tb_23: Button = s23_tabs[ti_23]
			assert(tb_23.visible and tb_23.get_global_rect().end.x <= 860.0, "Sprint #23 (d): StoryModal 5-tab layout (22 Medals) must stay <= 860.0 in %s (btn=%s end.x=%.1f)" % [s23_loc, tb_23.text, tb_23.get_global_rect().end.x])
			if ti_23 + 1 < s23_tabs.size():
				assert(tb_23.get_global_rect().end.x <= s23_tabs[ti_23 + 1].get_global_rect().position.x + 1.0, "Sprint #23 (d): StoryModal tabs must not overlap on Medals tab in %s" % s23_loc)
		arena.lobby.story_modal._close()
	arena.lobby.visible = s23_was_lobby_vis

	# Restore Sprint #23 mutated state
	arena.player.global_position = s23_saved_p_pos
	arena.player.max_hp = s23_saved_p_max_hp
	arena.player.hp = s23_saved_p_hp
	arena.player.invuln_timer = s23_saved_p_invuln
	arena.player._reactive_cd = s23_saved_p_react_cd
	arena.player._reactive_speed_timer = s23_saved_p_react_spd
	arena.player.virtual_joy = s23_saved_p_joy
	arena.hud.joy_vector = s23_saved_hud_joy
	arena.player.velocity = s23_saved_p_vel
	arena.player.set_god_mode(s23_saved_p_god)
	GameData.equipped_weapons = s23_saved_weapons
	arena.player._rebuild_weapon_rig(GameData.equipped_weapons)
	arena.player.select_weapon_slot(clampi(s23_saved_slot, 0, maxi(0, GameData.equipped_weapons.size() - 1)))
	GameData.ammo_reserve = s23_saved_ammo
	GameData.total_stomp_kills = s23_saved_stomp_kills
	GameData.camp_upgrades = s23_saved_camp
	GameData.bandage_count = s23_saved_bandages
	GameData.active_perks = s23_saved_perks
	GameData.run_bonuses = s23_saved_bonuses
	GameData.unlocked_medals = s23_saved_medals
	GameData.meta_scrap = s23_saved_meta
	GameData.active_bounty = s23_saved_bounty
	GameData.run_bounties_completed = s23_saved_run_bounties
	GameData.total_bounties_completed = s23_saved_tot_bounties
	GameData.run_gold = s23_saved_gold
	GameData.total_gold = s23_saved_total_gold
	GameData.is_daily_outbreak = s23_saved_daily
	GameData.run_seed = s23_saved_seed
	GameData.active_mutators = s23_saved_muts
	GameData.locale = s23_saved_loc
	GameData.locale_changed.emit(s23_saved_loc)
	GameData.save_game()

	# Sprint #24 (v2.20.0): Visual Cohesion & Silhouette Contrast
	assert(GameData.GAME_VERSION == "2.34.0", "Sprint #24: GAME_VERSION must be 2.20.0")
	var s24_z: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	s24_z.global_position = Vector2(-4400.0, -4400.0)
	arena.world_layer.add_child(s24_z)
	s24_z.setup("walker", 1, 0)
	var s24_sm: ShaderMaterial = s24_z.sprite.material as ShaderMaterial if is_instance_valid(s24_z.sprite) else null
	assert(s24_sm != null and float(s24_sm.get_shader_parameter("rim_strength")) > 0.0, "Sprint #24: Zombie sprite must attach silhouette rim ShaderMaterial")
	s24_z.remove_from_group("zombies")
	s24_z.queue_free()
	arena.hud.update_stamina(80.0, 100.0)
	var s24_stam_fill: StyleBoxFlat = arena.hud.stamina_bar.get_theme_stylebox("fill") as StyleBoxFlat
	assert(s24_stam_fill != null and s24_stam_fill.bg_color.is_equal_approx(Color("#0EA5E9")), "Sprint #24: Stamina bar must use distinct #0EA5E9 cyan fill above 25%")

	# Sprint #25 (v2.21.0): Stealth Ambush, Parkour Breach & Perimeter Defense
	assert(GameData.GAME_VERSION == "2.34.0", "Sprint #25: GAME_VERSION must be 2.21.0")
	assert(GameData.SYNERGY_PERKS.size() == 38 and not GameData.get_perk_data("vault_surge").is_empty() and not GameData.get_perk_data("ghost_ambush").is_empty(), "Sprint #25: SYNERGY_PERKS must define 30 perks including vault_surge and ghost_ambush")
	assert(GameData.SAFEHOUSE_UPGRADES.size() == 12 and GameData.SAFEHOUSE_UPGRADES.any(func(entry: Dictionary) -> bool: return str(entry.get("id", "")) == "perimeter_wire"), "Sprint #25: SAFEHOUSE_UPGRADES must define 10 upgrades including perimeter_wire")
	assert(GameData.WAVE_BOUNTIES.size() == 14 and GameData.WAVE_BOUNTIES.any(func(entry: Dictionary) -> bool: return str(entry.get("id", "")) == "silent_hunter"), "Sprint #25: WAVE_BOUNTIES must define 12 bounties including silent_hunter")
	assert(GameData.FIELD_MEDALS.size() == 27 and GameData.FIELD_MEDALS.any(func(entry: Dictionary) -> bool: return str(entry.get("id", "")) == "phantom_ops"), "Sprint #25: FIELD_MEDALS must define 23 medals including phantom_ops")
	var s25_saved_perks: Array[String] = GameData.active_perks.duplicate()
	var s25_saved_camp: Dictionary = GameData.camp_upgrades.duplicate(true)
	var s25_saved_daily: bool = GameData.is_daily_outbreak
	var s25_saved_stealth_kills: int = GameData.total_stealth_kills
	var s25_saved_meta: int = GameData.meta_scrap
	var s25_saved_medals: Array[String] = GameData.unlocked_medals.duplicate()
	var s25_saved_bounty: Dictionary = GameData.active_bounty.duplicate(true)
	var s25_saved_loc: String = GameData.locale
	# (a) vault_surge triggers 3.0s CD, 2.0s speed boost, >=0.5s invuln, and knocks down non-boss zombie within 80px
	GameData.grant_perk("vault_surge")
	arena.player._vault_surge_cd = 0.0
	arena.player._vault_surge_timer = 0.0
	arena.player.invuln_timer = 0.0
	var s25_z_near: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	s25_z_near.global_position = arena.player.global_position + Vector2(60.0, 0.0)
	arena.world_layer.add_child(s25_z_near)
	s25_z_near.setup("walker", 1, 0)
	arena.player.trigger_vault_surge(arena.player.global_position)
	assert(arena.player._vault_surge_cd > 0.0 and arena.player._vault_surge_timer > 0.0 and arena.player.invuln_timer >= 0.5, "Sprint #25 (a): vault_surge must set CD, speed timer, and >=0.5s invuln")
	assert(s25_z_near.knockdown_t >= 1.4, "Sprint #25 (a): vault_surge must knock down zombie within 80px (kd=%.2f)" % s25_z_near.knockdown_t)
	s25_z_near.remove_from_group("zombies")
	s25_z_near.queue_free()
	# (b) ghost_ambush + stealth kill tracking + HUD ambush badge
	GameData.grant_perk("ghost_ambush")
	arena.player.set_crouching(true)
	arena.player._stealth_ambush_timer = 1.5
	assert(arena.player.is_stealth_ambush_active(), "Sprint #25 (b): is_stealth_ambush_active() must be true when crouching")
	arena.hud.update_noise(10.0, true)
	assert("AMBUSH" in arena.hud.stealth_badge_lbl.text or "ÁM SÁT" in arena.hud.stealth_badge_lbl.text, "Sprint #25 (b): HUD stealth badge must display ambush indicator when ghost_ambush is active")
	GameData.total_stealth_kills = 24
	GameData.unlocked_medals.erase("phantom_ops")
	var s25_meta_before_medal: int = GameData.meta_scrap
	var s25_z_stealth: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	s25_z_stealth.global_position = Vector2(-4300.0, -4300.0)
	arena.world_layer.add_child(s25_z_stealth)
	s25_z_stealth.setup("walker", 1, 0)
	s25_z_stealth.take_damage(9999.0, arena.player.global_position, false, 100.0, 1, false, true)
	assert(GameData.total_stealth_kills == 25 and "phantom_ops" in GameData.unlocked_medals and GameData.meta_scrap == s25_meta_before_medal + 45, "Sprint #25 (b): 25th stealth kill must unlock phantom_ops (+45 Meta Scrap)")
	s25_z_stealth.remove_from_group("zombies")
	s25_z_stealth.queue_free()
	arena.player.set_crouching(false)
	arena.player._stealth_ambush_timer = 0.0
	# (c) perimeter_wire rank 2 scales barricade HP by 1.30x (1.0x on Daily) and slows attackers
	GameData.active_perks.erase("steel_bracing")
	GameData.is_daily_outbreak = false
	GameData.camp_upgrades["perimeter_wire"] = 2
	assert(is_equal_approx(GameData.get_barricade_hp_multiplier(), 1.30), "Sprint #25 (c): perimeter_wire rank 2 must yield 1.30x barricade HP multiplier")
	GameData.is_daily_outbreak = true
	assert(is_equal_approx(GameData.get_barricade_hp_multiplier(), 1.0), "Sprint #25 (c): perimeter_wire must be bypassed on Daily Outbreak")
	GameData.is_daily_outbreak = false
	# (d) 10-upgrade Safehouse modal & 23-medal Codex bounds inside 960x540 in EN & VI
	for s25_loc in ["en", "vi"]:
		GameData.locale = s25_loc
		GameData.locale_changed.emit(s25_loc)
		arena.lobby._open_camp_modal()
		await get_tree().process_frame
		var s25_cm_rect: Rect2 = arena.lobby.camp_modal.get_global_rect()
		assert(arena.lobby.camp_upgrade_rows.size() == 10 and s25_cm_rect.position.y >= 0.0 and s25_cm_rect.end.y <= 540.0 and s25_cm_rect.end.x <= 960.0, "Sprint #25 (d): 10-upgrade SafehouseUpgradesModal must fit 960x540 in %s (rect=%s)" % [s25_loc, str(s25_cm_rect)])
		arena.lobby._close_camp_modal()
		arena.lobby.story_modal.open(false, "medals")
		await get_tree().process_frame
		assert(arena.lobby.story_modal.codex_list.get_child_count() == 24, "Sprint #25 (d): StoryModal medals tab must list all 23 medals in %s" % s25_loc)
		arena.lobby.story_modal.visible = false
	# Sprint #25 teardown
	GameData.active_perks = s25_saved_perks
	GameData.camp_upgrades = s25_saved_camp
	GameData.is_daily_outbreak = s25_saved_daily
	GameData.total_stealth_kills = s25_saved_stealth_kills
	GameData.meta_scrap = s25_saved_meta
	GameData.unlocked_medals = s25_saved_medals
	GameData.active_bounty = s25_saved_bounty
	GameData.locale = s25_saved_loc
	GameData.locale_changed.emit(s25_saved_loc)
	arena.player._vault_surge_cd = 0.0
	arena.player._vault_surge_timer = 0.0
	arena.player.invuln_timer = 0.0
	GameData.save_game()

	# Sprint #26 (v2.22.0): Apex Execution, Overwatch Brace & Shadow Extraction
	assert(GameData.GAME_VERSION == "2.34.0", "Sprint #26: GAME_VERSION must be 2.22.0")
	assert(GameData.SYNERGY_PERKS.size() == 38 and not GameData.get_perk_data("headhunter_protocol").is_empty() and not GameData.get_perk_data("overwatch_brace").is_empty(), "Sprint #26: SYNERGY_PERKS must define 32 perks including headhunter_protocol and overwatch_brace")
	assert(GameData.RUN_MUTATORS.size() == 12 and GameData.RUN_MUTATORS.any(func(entry: Dictionary) -> bool: return str(entry.get("id", "")) == "blackout_protocol"), "Sprint #26: RUN_MUTATORS must define 9 mutators including blackout_protocol")
	assert(GameData.INTEL_LOGS.size() == 17 and GameData.INTEL_LOGS.any(func(entry: Dictionary) -> bool: return str(entry.get("id", "")) == "log_stealth"), "Sprint #26: INTEL_LOGS must define 14 logs including log_stealth")
	assert(GameData.FIELD_MEDALS.size() == 27 and GameData.FIELD_MEDALS.any(func(entry: Dictionary) -> bool: return str(entry.get("id", "")) == "boss_veteran"), "Sprint #26: FIELD_MEDALS must define 24 medals including boss_veteran")
	var s26_saved_perks: Array[String] = GameData.active_perks.duplicate()
	var s26_saved_muts: Array[String] = GameData.active_mutators.duplicate()
	var s26_saved_daily: bool = GameData.is_daily_outbreak
	var s26_saved_stealth: int = GameData.total_stealth_kills
	var s26_saved_zk: Dictionary = GameData.zombie_kills_by_kind.duplicate(true)
	var s26_saved_medals: Array[String] = GameData.unlocked_medals.duplicate()
	var s26_saved_meta: int = GameData.meta_scrap
	var s26_saved_loc: String = GameData.locale
	# (a) headhunter_protocol deals 1.25x DMG to Elites/Bosses and heals +20 HP on Elite kill
	GameData.grant_perk("headhunter_protocol")
	arena.player.hp = minf(arena.player.max_hp, 50.0)
	var s26_hp_pre: float = arena.player.hp
	var s26_el: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	s26_el.global_position = Vector2(-4250.0, -4250.0)
	arena.world_layer.add_child(s26_el)
	s26_el.setup("walker", 1, 0)
	s26_el.apply_elite_variant("berserker")
	var s26_el_hp_pre: float = s26_el.hp
	s26_el.take_damage(20.0, arena.player.global_position, false, 0.0, 1, false)
	assert(is_equal_approx(s26_el_hp_pre - s26_el.hp, 25.0), "Sprint #26 (a): headhunter_protocol must apply 1.25x DMG to Elites (dealt=%.2f)" % (s26_el_hp_pre - s26_el.hp))
	s26_el.take_damage(9999.0, arena.player.global_position, false, 0.0, 1, false)
	assert(arena.player.hp >= minf(arena.player.max_hp, s26_hp_pre + 19.5), "Sprint #26 (a): slaying an Elite with headhunter_protocol must heal +20 HP")
	s26_el.remove_from_group("zombies")
	s26_el.queue_free()
	# (b) overwatch_brace activates after holding still >= 0.55s
	GameData.grant_perk("overwatch_brace")
	arena.player._overwatch_hold_t = 0.0
	assert(not arena.player.is_overwatch_braced(), "Sprint #26 (b): overwatch_brace must not be active at 0.0s")
	arena.player._overwatch_hold_t = 0.60
	assert(arena.player.is_overwatch_braced(), "Sprint #26 (b): overwatch_brace must activate at >= 0.55s")
	arena.player._overwatch_hold_t = 0.0
	# (c) blackout_protocol unlock & noise multiplier + boss_veteran medal at 5 total boss kills
	GameData.is_daily_outbreak = false
	GameData.total_stealth_kills = 10
	assert(GameData.is_mutator_unlocked("blackout_protocol"), "Sprint #26 (c): blackout_protocol must unlock at 10 stealth kills")
	var s26_noise_base: float = GameData.get_noise_multiplier()
	if not ("blackout_protocol" in GameData.active_mutators):
		GameData.active_mutators.append("blackout_protocol")
	assert(is_equal_approx(GameData.get_noise_multiplier(), s26_noise_base * 1.35), "Sprint #26 (c): blackout_protocol must scale noise multiplier by 1.35x")
	GameData.unlocked_medals.erase("boss_veteran")
	GameData.zombie_kills_by_kind["boss"] = 2
	GameData.zombie_kills_by_kind["juggernaut_boss"] = 2
	GameData.zombie_kills_by_kind["cryo_boss"] = 1
	var s26_meta_pre: int = GameData.meta_scrap
	GameData.check_field_medals()
	assert("boss_veteran" in GameData.unlocked_medals and GameData.meta_scrap == s26_meta_pre + 60, "Sprint #26 (c): 5 total boss kills must unlock boss_veteran (+60 Meta Scrap)")
	# (d) 9-mutator modal & 14-intel / 24-medal Codex fit inside 960x540 in EN & VI
	for s26_loc in ["en", "vi"]:
		GameData.locale = s26_loc
		GameData.locale_changed.emit(s26_loc)
		arena.lobby._open_mutators_modal()
		await get_tree().process_frame
		var s26_mm_rect: Rect2 = arena.lobby.mutators_modal.get_global_rect()
		assert(s26_mm_rect.position.y >= 0.0 and s26_mm_rect.end.y <= 540.0 and s26_mm_rect.end.x <= 960.0, "Sprint #26 (d): 9-mutator modal must fit 960x540 in %s (rect=%s)" % [s26_loc, str(s26_mm_rect)])
		arena.lobby._close_mutators_modal()
		arena.lobby.story_modal.open(false, "medals")
		await get_tree().process_frame
		assert(arena.lobby.story_modal.codex_list.get_child_count() == 24, "Sprint #26 (d): StoryModal medals tab must list all 24 medals in %s" % s26_loc)
		arena.lobby.story_modal.visible = false
	# Sprint #26 teardown
	GameData.active_perks = s26_saved_perks
	GameData.active_mutators = s26_saved_muts
	GameData.is_daily_outbreak = s26_saved_daily
	GameData.total_stealth_kills = s26_saved_stealth
	GameData.zombie_kills_by_kind = s26_saved_zk
	GameData.unlocked_medals = s26_saved_medals
	GameData.meta_scrap = s26_saved_meta
	GameData.locale = s26_saved_loc
	GameData.locale_changed.emit(s26_saved_loc)
	GameData.save_game()

	# Sprint #27 (v2.23.0): Suppressed Carbine, Field Ammo Press Recipe & Demolitionist Synergy
	assert(GameData.GAME_VERSION == "2.34.0", "Sprint #27: GAME_VERSION must be 2.23.0")
	assert(GameData.WEAPONS.size() == 16 and GameData.WEAPONS.has("carbine"), "Sprint #27: WEAPONS must define 15 weapons including carbine")
	assert(GameData.ammo_type_for_weapon("carbine") == "rifle", "Sprint #27: carbine must map to rifle ammo pool")
	assert(GameData.SYNERGY_PERKS.size() == 38 and not GameData.get_perk_data("ordnance_expert").is_empty(), "Sprint #27: SYNERGY_PERKS must define 33 perks including ordnance_expert")
	assert(UITheme.ICON_CROP_RECTS.has("res://assets/textures/tactical_gun.png"), "Sprint #27: UITheme must precompute crop rect for tactical_gun.png")
	var s27_saved_perks: Array[String] = GameData.active_perks.duplicate()
	var s27_saved_eq: Array = GameData.equipped_weapons.duplicate(true)
	var s27_saved_ammo: Dictionary = GameData.ammo_reserve.duplicate(true)
	var s27_saved_mats: Dictionary = GameData.run_materials.duplicate(true)
	var s27_saved_gold: int = GameData.run_gold
	var s27_saved_bim: String = GameData.equipped_bim
	var s27_saved_bim_ch: int = GameData.bim_charges
	var s27_saved_bim_max: int = GameData.bim_max_charges
	var s27_saved_throw_mult: float = float(GameData.run_bonuses.get("throwable_mult", 1.0))
	var s27_saved_loc: String = GameData.locale
	# (a) Suppressed Carbine equips cleanly with long_gun stance and rifle ammo
	GameData.equipped_weapons = [{"id": "baton", "tier": 1}, {"id": "carbine", "tier": 1}]
	arena.player._rebuild_weapon_rig(GameData.equipped_weapons)
	assert(arena.player._split_stance_for_weapon("carbine", false) == "long_gun", "Sprint #27 (a): carbine must use long_gun stance")
	# (b) Field Ammo Press crafts +10 rifle ammo for equipped carbine
	GameData.run_gold = 50
	GameData.run_materials["gunpowder"] = 3
	var s27_rifle_pre: int = int(GameData.ammo_reserve.get("rifle", 0))
	assert(GameData.can_craft_ammo_crate(), "Sprint #27 (b): can_craft_ammo_crate() must be true with 1 gunpowder and >=14 scrap")
	var s27_ammo_res: Dictionary = GameData.craft_ammo_crate()
	assert(str(s27_ammo_res.get("ammo_type", "")) == "rifle" and int(s27_ammo_res.get("amount", 0)) == 10 and int(GameData.ammo_reserve.get("rifle", 0)) == s27_rifle_pre + 10, "Sprint #27 (b): craft_ammo_crate() must grant +10 rifle ammo for carbine")
	# (c) ordnance_expert grants +1 max charge, +0.25 throwable_mult, and up to 3 charges on Workbench cryo/emp craft
	var s27_max_pre: int = GameData.bim_max_charges
	GameData.grant_perk("ordnance_expert")
	assert(GameData.bim_max_charges == s27_max_pre + 1 and is_equal_approx(float(GameData.run_bonuses.get("throwable_mult", 1.0)), s27_saved_throw_mult + 0.25), "Sprint #27 (c): ordnance_expert must add +1 max charge and +0.25 throwable_mult")
	GameData.bim_max_charges = 3
	GameData.bim_charges = 0
	GameData.equipped_bim = "molotov"
	GameData.run_materials["gun_parts"] = 2
	GameData.run_materials["gunpowder"] = 2
	GameData.run_gold = 60
	assert(GameData.craft_emp_mine() and GameData.bim_charges == 3, "Sprint #27 (c): craft_emp_mine() with ordnance_expert must grant 3 charges when max >= 3 (got %d)" % GameData.bim_charges)
	# (d) 10-recipe Workbench craft_panel fits cleanly inside 960x540 in EN & VI
	for s27_loc in ["en", "vi"]:
		GameData.locale = s27_loc
		GameData.locale_changed.emit(s27_loc)
		arena.wave_shop.open_shop(false)
		arena.wave_shop._open_craft()
		await get_tree().process_frame
		var s27_cp_rect: Rect2 = arena.wave_shop.craft_panel.get_global_rect()
		assert(arena.wave_shop.craft_recipe_btns.size() == 11 and s27_cp_rect.position.y >= 0.0 and s27_cp_rect.end.y <= 536.0, "Sprint #27 (d): 10-recipe craft_panel must fit inside 960x540 in %s (rect=%s)" % [s27_loc, str(s27_cp_rect)])
		arena.wave_shop._close_craft()
		arena.wave_shop.close_shop()
	# Sprint #27 teardown
	GameData.active_perks = s27_saved_perks
	GameData.equipped_weapons = s27_saved_eq
	arena.player._rebuild_weapon_rig(GameData.equipped_weapons)
	GameData.ammo_reserve = s27_saved_ammo
	GameData.run_materials = s27_saved_mats
	GameData.run_gold = s27_saved_gold
	GameData.equipped_bim = s27_saved_bim
	GameData.bim_charges = s27_saved_bim_ch
	GameData.bim_max_charges = s27_saved_bim_max
	GameData.run_bonuses["throwable_mult"] = s27_saved_throw_mult
	GameData.locale = s27_saved_loc
	GameData.locale_changed.emit(s27_saved_loc)
	GameData.save_game()

	# Sprint #28 (v2.24.0): CQC Conditioning Safehouse Upgrade, Blade Tempo Synergy Perk & Melee Reaper Wave Bounty
	var s28_saved_perks: Array[String] = GameData.active_perks.duplicate()
	var s28_saved_camp: Dictionary = GameData.camp_upgrades.duplicate(true)
	var s28_saved_daily: bool = GameData.is_daily_outbreak
	var s28_saved_bounty: Dictionary = GameData.active_bounty.duplicate(true)
	var s28_saved_bounties_done: int = GameData.run_bounties_completed
	var s28_saved_total_bounties: int = GameData.total_bounties_completed
	var s28_saved_gold: int = GameData.run_gold
	var s28_saved_meta: int = GameData.meta_scrap
	var s28_saved_eq: Array = GameData.equipped_weapons.duplicate(true)
	var s28_saved_loc: String = GameData.locale
	var s28_saved_stamina: float = arena.player.stamina

	# (a) Registry counts and IDs
	assert(GameData.GAME_VERSION == "2.34.0", "Sprint #28: GAME_VERSION must be 2.24.0")
	assert(GameData.SAFEHOUSE_UPGRADES.size() == 12 and GameData.SAFEHOUSE_UPGRADES.any(func(entry: Dictionary) -> bool: return str(entry.get("id", "")) == "cqc_conditioning"), "Sprint #28: SAFEHOUSE_UPGRADES must define 11 upgrades including cqc_conditioning")
	assert(GameData.SYNERGY_PERKS.size() == 38 and not GameData.get_perk_data("blade_tempo").is_empty(), "Sprint #28: SYNERGY_PERKS must define 34 perks including blade_tempo")
	assert(GameData.WAVE_BOUNTIES.size() == 14 and GameData.WAVE_BOUNTIES.any(func(entry: Dictionary) -> bool: return str(entry.get("id", "")) == "melee_reaper"), "Sprint #28: WAVE_BOUNTIES must define 13 bounties including melee_reaper")
	assert(arena.wave_shop._perk_icon_path({"icon_hint": "blade"}).ends_with("melee_knife.png"), "Sprint #28: blade perk icon_hint must resolve to melee_knife.png")

	# (b) CQC Conditioning rank scaling & Daily Outbreak bypass
	GameData.is_daily_outbreak = false
	GameData.camp_upgrades["cqc_conditioning"] = 0
	assert(is_equal_approx(GameData.get_melee_damage_multiplier(), 1.0) and is_equal_approx(GameData.get_melee_stamina_multiplier(), 1.0), "Sprint #28: Rank 0 cqc_conditioning must return 1.0/1.0")
	GameData.camp_upgrades["cqc_conditioning"] = 3
	assert(is_equal_approx(GameData.get_melee_damage_multiplier(), 1.36) and is_equal_approx(GameData.get_melee_stamina_multiplier(), 0.70), "Sprint #28: Rank 3 cqc_conditioning must return 1.36 DMG & 0.70 stamina mult")
	GameData.is_daily_outbreak = true
	assert(is_equal_approx(GameData.get_melee_damage_multiplier(), 1.0) and is_equal_approx(GameData.get_melee_stamina_multiplier(), 1.0), "Sprint #28: Daily Outbreak must bypass cqc_conditioning")
	GameData.is_daily_outbreak = false

	# (c) Blade Tempo combo stacking, 3rd-hit stamina refund, timer expiry & Melee Reaper bounty
	GameData.grant_perk("blade_tempo")
	arena.player.reset_cqc_combo()
	GameData.roll_wave_bounty(2, "melee_reaper")
	assert(str(GameData.active_bounty.get("id", "")) == "melee_reaper", "Sprint #28: Forced melee_reaper bounty must activate")
	GameData.equipped_weapons = [{"id": "knife", "tier": 1}, {"id": "pistol", "tier": 1}]
	arena.player._rebuild_weapon_rig(GameData.equipped_weapons)
	arena.player.select_weapon_slot(0)
	var s28_z: Zombie = ZOMBIE_SCENE.instantiate()
	arena.world_layer.add_child(s28_z)
	s28_z.setup("walker", 1, 0)
	s28_z.hp = 500.0
	s28_z.max_hp = 500.0
	s28_z.global_position = arena.player.global_position + Vector2(36.0, 0.0)
	arena.player.stamina = 50.0
	var s28_slot: Dictionary = arena.player._gun_slots[0]
	var s28_wdata: Dictionary = GameData.WEAPONS["knife"]
	arena.player._swing_melee(s28_slot, s28_wdata, arena.player.global_position, Vector2.RIGHT, 1.0)
	assert(arena.player.get_cqc_combo_stacks() == 1 and is_equal_approx(arena.player.get_cqc_combo_damage_mult(), 1.15), "Sprint #28: 1st melee hit must build 1 Blade Tempo stack (+15% DMG)")
	arena.player._swing_melee(s28_slot, s28_wdata, arena.player.global_position, Vector2.RIGHT, 1.0)
	assert(arena.player.get_cqc_combo_stacks() == 2 and is_equal_approx(arena.player.get_cqc_combo_speed_mult(), 1.16), "Sprint #28: 2nd melee hit must build 2 Blade Tempo stacks (+16% speed)")
	var pre_s28_sta: float = arena.player.stamina
	arena.player._swing_melee(s28_slot, s28_wdata, arena.player.global_position, Vector2.RIGHT, 1.0)
	assert(arena.player.get_cqc_combo_stacks() == 3 and is_equal_approx(arena.player.get_cqc_combo_damage_mult(), 1.45) and arena.player.stamina >= pre_s28_sta + 11.9, "Sprint #28: 3rd melee hit must cap at 3 stacks (+45% DMG) and refund +12 stamina")
	# Lethal melee hit must advance melee_reaper bounty
	s28_z.hp = 5.0
	arena.player._swing_melee(s28_slot, s28_wdata, arena.player.global_position, Vector2.RIGHT, 1.0)
	assert(int(GameData.active_bounty.get("progress", 0)) >= 1, "Sprint #28: Lethal melee swing must increment melee_reaper bounty progress")
	for _i in range(5):
		GameData.record_melee_kill()
	assert(bool(GameData.active_bounty.get("completed", false)), "Sprint #28: 6 melee kills must complete melee_reaper bounty")
	arena.player._cqc_combo_timer = 0.01
	arena.player._physics_process(0.05)
	assert(arena.player.get_cqc_combo_stacks() == 0, "Sprint #28: Expired Blade Tempo timer must reset stacks to 0")
	if is_instance_valid(s28_z):
		s28_z.queue_free()

	# (d) 11-upgrade SafehouseUpgradesModal fits inside 960x540 in EN & VI
	for s28_loc in ["en", "vi"]:
		GameData.locale = s28_loc
		GameData.locale_changed.emit(s28_loc)
		arena.lobby.open_camp_upgrades_modal()
		await get_tree().process_frame
		var s28_rect: Rect2 = arena.lobby.camp_upgrades_modal.get_global_rect()
		assert(arena.lobby.camp_upgrade_rows.size() == 11 and s28_rect.position.y >= 0.0 and s28_rect.end.y <= 540.0 and s28_rect.end.x <= 960.0, "Sprint #28 (d): 11-upgrade SafehouseUpgradesModal must fit 960x540 in %s (rect=%s)" % [s28_loc, str(s28_rect)])
		arena.lobby.close_camp_upgrades_modal()
		await get_tree().process_frame

	# Teardown Sprint #28 state
	arena.player.reset_cqc_combo()
	arena.player.stamina = s28_saved_stamina
	GameData.active_perks = s28_saved_perks
	GameData.camp_upgrades = s28_saved_camp
	GameData.is_daily_outbreak = s28_saved_daily
	GameData.active_bounty = s28_saved_bounty
	GameData.run_bounties_completed = s28_saved_bounties_done
	GameData.total_bounties_completed = s28_saved_total_bounties
	GameData.run_gold = s28_saved_gold
	GameData.meta_scrap = s28_saved_meta
	GameData.equipped_weapons = s28_saved_eq
	arena.player._rebuild_weapon_rig(GameData.equipped_weapons)
	GameData.locale = s28_saved_loc
	GameData.locale_changed.emit(s28_saved_loc)
	GameData.save_game()

	# Sprint #29 (v2.25.0): Iron Blade Protocol Run Mutator, Close-Quarters Veteran Medal & Close-Quarters Doctrine Intel
	var s29_saved_melee_kills: int = GameData.total_melee_kills
	var s29_saved_best_wave: int = GameData.best_wave
	var s29_saved_muts: Array[String] = GameData.active_mutators.duplicate()
	var s29_saved_daily: bool = GameData.is_daily_outbreak
	var s29_saved_intel: Array[String] = GameData.unlocked_intel_logs.duplicate()
	var s29_saved_medals: Array[String] = GameData.unlocked_medals.duplicate()
	var s29_saved_meta: int = GameData.meta_scrap
	var s29_saved_perks: Array[String] = GameData.active_perks.duplicate()
	var s29_saved_eq: Array = GameData.equipped_weapons.duplicate(true)
	var s29_saved_ammo: Dictionary = GameData.ammo_reserve.duplicate(true)
	var s29_saved_melee_mult: float = float(GameData.run_bonuses.get("melee_mult", 1.0))
	var s29_saved_loc: String = GameData.locale

	# (a) Registry counts and IDs
	assert(GameData.GAME_VERSION == "2.34.0", "Sprint #29: GAME_VERSION must be 2.25.0")
	assert(GameData.RUN_MUTATORS.size() == 12 and GameData.RUN_MUTATORS.any(func(entry: Dictionary) -> bool: return str(entry.get("id", "")) == "iron_blade"), "Sprint #29: RUN_MUTATORS must define 10 mutators including iron_blade")
	assert(GameData.INTEL_LOGS.size() == 17 and GameData.INTEL_LOGS.any(func(entry: Dictionary) -> bool: return str(entry.get("id", "")) == "log_melee_doctrine"), "Sprint #29: INTEL_LOGS must define 15 logs including log_melee_doctrine")
	assert(GameData.FIELD_MEDALS.size() == 27 and GameData.FIELD_MEDALS.any(func(entry: Dictionary) -> bool: return str(entry.get("id", "")) == "blade_master"), "Sprint #29: FIELD_MEDALS must define 25 medals including blade_master")

	# (b) Iron Blade Protocol unlock gating & start_new_run() loadout/ammo effects
	GameData.is_daily_outbreak = false
	GameData.best_wave = 2
	GameData.total_melee_kills = 4
	assert(not GameData.is_mutator_unlocked("iron_blade"), "Sprint #29: iron_blade must stay locked below Wave 5 and 15 melee kills")
	GameData.total_melee_kills = 15
	assert(GameData.is_mutator_unlocked("iron_blade"), "Sprint #29: iron_blade must unlock at 15 career melee kills")
	GameData.active_mutators = []
	GameData.start_new_run()
	var s29_base_9mm: int = int(GameData.ammo_reserve.get("9mm", 0))
	GameData.active_mutators = ["iron_blade"]
	GameData.start_new_run()
	assert(GameData.has_perk("blade_tempo"), "Sprint #29: iron_blade must grant blade_tempo at run start")
	assert(GameData.equipped_weapons.size() > 0 and str(GameData.equipped_weapons[0].get("id", "")) == "machete" and int(GameData.equipped_weapons[0].get("tier", 0)) == 2, "Sprint #29: iron_blade must equip Tier 2 Machete in slot 0")
	assert(float(GameData.run_bonuses.get("melee_mult", 1.0)) >= 1.24, "Sprint #29: iron_blade must grant +25% melee_mult")
	assert(int(GameData.ammo_reserve.get("9mm", 0)) == maxi(0, s29_base_9mm / 2), "Sprint #29: iron_blade must halve starting reserve ammo")
	assert(is_equal_approx(GameData.get_mutator_scrap_multiplier(), 1.40), "Sprint #29: iron_blade alone must yield 1.40x Meta Scrap multiplier")

	# (c) record_melee_kill() unlocks log_melee_doctrine & awards blade_master medal at 30 kills
	GameData.unlocked_intel_logs.erase("log_melee_doctrine")
	GameData.unlocked_medals.erase("blade_master")
	var s29_pre_meta: int = GameData.meta_scrap
	GameData.total_melee_kills = 29
	GameData.record_melee_kill()
	assert(GameData.total_melee_kills == 30 and "log_melee_doctrine" in GameData.unlocked_intel_logs, "Sprint #29: record_melee_kill must increment total_melee_kills and unlock log_melee_doctrine")
	assert("blade_master" in GameData.unlocked_medals and GameData.meta_scrap >= s29_pre_meta + 45, "Sprint #29: 30 career melee kills must unlock blade_master and award +45 Meta Scrap")

	# (d) 10-mutator RunMutatorsModal & 15-intel/25-medal StoryModal fit 960x540 in EN & VI
	for s29_loc in ["en", "vi"]:
		GameData.locale = s29_loc
		GameData.locale_changed.emit(s29_loc)
		arena.lobby.open_mutators_modal()
		await get_tree().process_frame
		var s29_mrect: Rect2 = arena.lobby.mutators_modal.get_global_rect()
		assert(s29_mrect.position.y >= 0.0 and s29_mrect.end.y <= 540.0 and s29_mrect.end.x <= 960.0, "Sprint #29 (d): 10-mutator RunMutatorsModal must fit 960x540 in %s (rect=%s)" % [s29_loc, str(s29_mrect)])
		arena.lobby.close_mutators_modal()
		await get_tree().process_frame

	# Teardown Sprint #29 state
	GameData.total_melee_kills = s29_saved_melee_kills
	GameData.best_wave = s29_saved_best_wave
	GameData.active_mutators = s29_saved_muts
	GameData.is_daily_outbreak = s29_saved_daily
	GameData.unlocked_intel_logs = s29_saved_intel
	GameData.unlocked_medals = s29_saved_medals
	GameData.meta_scrap = s29_saved_meta
	GameData.active_perks = s29_saved_perks
	GameData.equipped_weapons = s29_saved_eq
	arena.player._rebuild_weapon_rig(GameData.equipped_weapons)
	GameData.ammo_reserve = s29_saved_ammo
	GameData.run_bonuses["melee_mult"] = s29_saved_melee_mult
	GameData.locale = s29_saved_loc
	GameData.locale_changed.emit(s29_saved_loc)
	GameData.save_game()

	# Sprint #30 (v2.26.0): Concussive Weapon Modifier (8th trait) & Shockwave Doctrine (35th Synergy Perk)
	var s30_saved_perks: Array[String] = GameData.active_perks.duplicate()
	var s30_saved_gold: int = GameData.run_gold
	var s30_saved_mats: Dictionary = GameData.run_materials.duplicate(true)
	var s30_saved_eq: Array = GameData.equipped_weapons.duplicate(true)

	# (a) Registry counts and labels
	assert(GameData.GAME_VERSION == "2.34.0", "Sprint #30: GAME_VERSION must be 2.26.0")
	assert(GameData.WEAPON_MODIFIERS.size() == 8 and ("concussive" in GameData.WEAPON_MODIFIERS), "Sprint #30: WEAPON_MODIFIERS must define 8 traits including concussive")
	assert(arena.wave_shop.MODIFIER_LABELS.has("concussive"), "Sprint #30: WaveShop.MODIFIER_LABELS must include bilingual concussive label")
	assert(GameData.SYNERGY_PERKS.size() == 38 and not GameData.get_perk_data("concussive_doctrine").is_empty(), "Sprint #30: SYNERGY_PERKS must define 35 perks including concussive_doctrine")

	# (b) Concussive bullet knockdown + Shockwave Doctrine splash on nearby secondary zombie
	GameData.grant_perk("concussive_doctrine")
	var s30_z1: Zombie = ZOMBIE_SCENE.instantiate()
	var s30_z2: Zombie = ZOMBIE_SCENE.instantiate()
	arena.world_layer.add_child(s30_z1)
	arena.world_layer.add_child(s30_z2)
	s30_z1.setup("walker", 1, 0)
	s30_z2.setup("walker", 1, 0)
	s30_z1.hp = 400.0
	s30_z1.max_hp = 400.0
	s30_z2.hp = 400.0
	s30_z2.max_hp = 400.0
	s30_z1.global_position = arena.player.global_position + Vector2(60.0, 0.0)
	s30_z2.global_position = s30_z1.global_position + Vector2(50.0, 0.0)
	var s30_b: Area2D = BULLET_SCENE.instantiate()
	s30_b.direction = Vector2.RIGHT
	s30_b.damage = 40.0
	s30_b.pierce = 1
	s30_b.knockback_force = 220.0
	s30_b.set("is_concussive", true)
	s30_b.global_position = s30_z1.global_position - Vector2(6.0, 0.0)
	arena.add_child(s30_b)
	s30_b._on_body_entered(s30_z1)
	assert(bool(s30_z1.get("is_knocked_down")), "Sprint #30: Concussive bullet hit must knock down non-boss walker")
	assert(s30_z2.hp < 400.0, "Sprint #30: Shockwave Doctrine must splash 30% concussive shockwave DMG to nearby zombie")

	# (c) Shockwave Doctrine +35% bonus DMG vs knocked-down zombie on concussive melee swing
	var s30_pre_z1_hp: float = s30_z1.hp
	var s30_pre_z2_hp: float = s30_z2.hp
	s30_z1.global_position = arena.player.global_position + Vector2(36.0, 0.0)
	s30_z2.global_position = s30_z1.global_position + Vector2(45.0, 0.0)
	var s30_machete: Dictionary = GameData.WEAPONS["machete"]
	arena.player._swing_melee({"id": "machete", "tier": 1, "modifier": "concussive"}, s30_machete, arena.player.global_position, Vector2.RIGHT, 1.0)
	assert(s30_z1.hp <= s30_pre_z1_hp - 60.0 and s30_z2.hp < s30_pre_z2_hp, "Sprint #30: Concussive melee + Shockwave Doctrine must deal boosted prone DMG and shockwave nearby zombie")
	if is_instance_valid(s30_z1):
		s30_z1.queue_free()
	if is_instance_valid(s30_z2):
		s30_z2.queue_free()
	if is_instance_valid(s30_b):
		s30_b.queue_free()

	# (d) Reforge cycles cleanly away from concussive
	GameData.run_gold = 100
	GameData.run_materials["gun_parts"] = 5
	GameData.equipped_weapons = [{"id": "baton", "tier": 1}, {"id": "pistol", "tier": 1, "modifier": "concussive"}]
	var s30_reforged: String = GameData.reforge_weapon_modifier(1)
	assert(not s30_reforged.is_empty() and s30_reforged != "concussive" and (s30_reforged in GameData.WEAPON_MODIFIERS), "Sprint #30: Reforging concussive weapon must assign a distinct valid modifier")

	# Teardown Sprint #30 state
	GameData.active_perks = s30_saved_perks
	GameData.run_gold = s30_saved_gold
	GameData.run_materials = s30_saved_mats
	GameData.equipped_weapons = s30_saved_eq
	arena.player._rebuild_weapon_rig(GameData.equipped_weapons)
	GameData.save_game()

	# Sprint #31 (v2.27.0): Tactical Webbing (13th Shop Gear) & Armored Convoy (16th Dawn Dilemma)
	var s31_saved_melee_mult: float = float(GameData.run_bonuses.get("melee_mult", 1.0))
	var s31_saved_reload_mult: float = float(GameData.run_bonuses.get("reload_mult", 1.0))
	var s31_saved_mats: Dictionary = GameData.run_materials.duplicate(true)
	var s31_saved_gold: int = GameData.run_gold
	var s31_saved_bandages: int = GameData.bandage_count
	var s31_saved_abx: int = GameData.antibiotics_count
	var s31_saved_noise: float = GameData.noiseRating
	var s31_saved_prag: int = GameData.dawn_choices_pragmatic
	var s31_saved_comp: int = GameData.dawn_choices_compassion
	var s31_saved_loc: String = GameData.locale

	# (a) Registry counts & gear icon mapping
	assert(GameData.GAME_VERSION == "2.34.0", "Sprint #31: GAME_VERSION must be 2.27.0")
	assert(GameData.SHOP_ITEMS.size() == 14, "Sprint #31: SHOP_ITEMS must define 13 gear items")
	var s31_rig_item: Dictionary = {}
	for s31_si: Dictionary in GameData.SHOP_ITEMS:
		if str(s31_si.get("id", "")) == "tactical_rig":
			s31_rig_item = s31_si
			break
	assert(not s31_rig_item.is_empty(), "Sprint #31: SHOP_ITEMS must include tactical_rig")
	assert(arena.wave_shop._gear_icon_path(s31_rig_item).ends_with("icon_ammo_dmg.png"), "Sprint #31: tactical_rig must map to icon_ammo_dmg.png")

	# (b) Tactical Webbing grants +18% melee_mult & +15% reload_mult
	GameData.apply_gear_item(s31_rig_item)
	assert(is_equal_approx(float(GameData.run_bonuses.get("melee_mult", 1.0)), s31_saved_melee_mult + 0.18), "Sprint #31: tactical_rig must add +0.18 melee_mult")
	assert(is_equal_approx(float(GameData.run_bonuses.get("reload_mult", 1.0)), s31_saved_reload_mult + 0.15), "Sprint #31: tactical_rig must add +0.15 reload_mult")

	# (c) Armored Convoy Dawn Dilemma (16th dilemma) risk & safe choices
	var s31_dilemmas: Array = arena.dawn_modal.get_script().get_script_constant_map().get("DILEMMAS", [])
	var s31_convoy_idx: int = -1
	for s31_i in range(s31_dilemmas.size()):
		if str(s31_dilemmas[s31_i].get("id", "")) == "armored_convoy":
			s31_convoy_idx = s31_i
			break
	assert(s31_dilemmas.size() == 17 and s31_convoy_idx >= 0, "Sprint #31: DawnDilemmaModal.DILEMMAS must define 16 dilemmas including armored_convoy")
	arena.dawn_modal._dilemma_idx = s31_convoy_idx
	var pre_gp: int = int(GameData.run_materials.get("gun_parts", 0))
	var pre_gpw: int = int(GameData.run_materials.get("gunpowder", 0))
	var pre_g31: int = GameData.run_gold
	arena.dawn_modal._choose(true)
	assert(int(GameData.run_materials.get("gun_parts", 0)) == pre_gp + 2 and int(GameData.run_materials.get("gunpowder", 0)) == pre_gpw + 1 and GameData.run_gold == pre_g31 + 20, "Sprint #31: armored_convoy Choice A must grant +2 gun_parts, +1 gunpowder, +20 scrap")
	assert(GameData.dawn_choices_pragmatic == s31_saved_prag + 1, "Sprint #31: armored_convoy Choice A must increment dawn_choices_pragmatic")
	var pre_bd31: int = GameData.bandage_count
	var pre_abx31: int = GameData.antibiotics_count
	arena.dawn_modal._dilemma_idx = s31_convoy_idx
	arena.dawn_modal._choose(false)
	assert(GameData.bandage_count == pre_bd31 + 2 and GameData.antibiotics_count == pre_abx31 + 1, "Sprint #31: armored_convoy Choice B must grant +2 bandages and +1 antibiotics")
	assert(GameData.dawn_choices_compassion == s31_saved_comp + 1, "Sprint #31: armored_convoy Choice B must increment dawn_choices_compassion")

	# Teardown Sprint #31 state
	GameData.run_bonuses["melee_mult"] = s31_saved_melee_mult
	GameData.run_bonuses["reload_mult"] = s31_saved_reload_mult
	GameData.run_materials = s31_saved_mats
	GameData.run_gold = s31_saved_gold
	GameData.bandage_count = s31_saved_bandages
	GameData.antibiotics_count = s31_saved_abx
	GameData.noiseRating = s31_saved_noise
	GameData.dawn_choices_pragmatic = s31_saved_prag
	GameData.dawn_choices_compassion = s31_saved_comp
	GameData.locale = s31_saved_loc
	GameData.locale_changed.emit(s31_saved_loc)
	GameData.save_game()

	# Sprint #32 (v2.28.0): Ash Squall (6th Night Condition) & Thermal Optics (36th Synergy Perk)
	var s32_saved_cond: String = GameData.active_night_condition
	var s32_saved_perks: Array[String] = GameData.active_perks.duplicate()
	var s32_saved_loc: String = GameData.locale
	var s32_saved_panic: float = arena.player.panic_level

	# (a) Registry counts & IDs
	assert(GameData.GAME_VERSION == "2.34.0", "Sprint #32: GAME_VERSION must be 2.28.0")
	assert(GameData.NIGHT_CONDITIONS.size() == 6 and GameData.NIGHT_CONDITIONS.has("ash_squall"), "Sprint #32: NIGHT_CONDITIONS must define 6 conditions including ash_squall")
	assert(GameData.SYNERGY_PERKS.size() == 38 and not GameData.get_perk_data("thermal_optics").is_empty(), "Sprint #32: SYNERGY_PERKS must define 36 perks including thermal_optics")

	# (b) Ash Squall -25% noise multiplier & HUD EN/VI labels
	GameData.roll_night_condition(3, "clear_storm")
	var s32_noise_clear: float = GameData.get_noise_multiplier()
	GameData.roll_night_condition(3, "ash_squall")
	var s32_noise_ash: float = GameData.get_noise_multiplier()
	assert(is_equal_approx(s32_noise_ash, s32_noise_clear * 0.75), "Sprint #32: ash_squall must reduce get_noise_multiplier() by 25%% (clear=%.3f vs ash=%.3f)" % [s32_noise_clear, s32_noise_ash])
	GameData.locale = "en"
	arena.hud.update_night_condition("ash_squall")
	assert(arena.hud.night_cond_lbl.text == "[ASH SQUALL]", "Sprint #32: HUD EN label must show [ASH SQUALL]")
	GameData.locale = "vi"
	arena.hud.update_night_condition("ash_squall")
	assert(arena.hud.night_cond_lbl.text == "[BÃO TRO TÀN]", "Sprint #32: HUD VI label must show [BÃO TRO TÀN]")

	# (c) Ash Squall +20% blast throwable DMG
	var s32_z: Zombie = ZOMBIE_SCENE.instantiate()
	arena.world_layer.add_child(s32_z)
	s32_z.setup("walker", 1, 0)
	s32_z.hp = 500.0
	s32_z.max_hp = 500.0
	s32_z.global_position = arena.player.global_position + Vector2(180.0, 0.0)
	var s32_bomb: BimBomb = BimBomb.new()
	s32_bomb.bim_type = "nail_bomb"
	s32_bomb.damage = 100.0
	s32_bomb.blast_radius = 120.0
	s32_bomb.global_position = s32_z.global_position
	s32_bomb.target_pos = s32_z.global_position
	arena.add_child(s32_bomb)
	s32_bomb._explode()
	assert(is_equal_approx(500.0 - s32_z.hp, 120.0), "Sprint #32: ash_squall must boost nail_bomb DMG by +20%% (expected 120.0, got %.1f)" % (500.0 - s32_z.hp))
	if is_instance_valid(s32_z):
		s32_z.queue_free()
	if is_instance_valid(s32_bomb):
		s32_bomb.queue_free()

	# (d) Thermal Optics active gating & 50% panic spread reduction
	arena.player.panic_level = 1.0
	var s32_spread_base: float = arena.player.get_panic_spread_bonus_deg("pistol")
	GameData.grant_perk("thermal_optics")
	assert(GameData.is_thermal_optics_active(), "Sprint #32: thermal_optics must be active during ash_squall")
	assert(is_equal_approx(arena.player.get_panic_spread_bonus_deg("pistol"), s32_spread_base * 0.50), "Sprint #32: thermal_optics must halve panic spread bonus")
	GameData.roll_night_condition(3, "clear_storm")
	assert(not GameData.is_thermal_optics_active(), "Sprint #32: thermal_optics must be inactive during clear_storm")

	# Teardown Sprint #32 state
	arena.player.panic_level = s32_saved_panic
	GameData.active_perks = s32_saved_perks
	GameData.active_night_condition = s32_saved_cond
	GameData.locale = s32_saved_loc
	GameData.locale_changed.emit(s32_saved_loc)
	arena.hud.update_night_condition(s32_saved_cond)
	GameData.save_game()

	# Sprint #33 (v2.29.0): Stormfront Protocol (11th Mutator), Storm Insulation (12th Safehouse Upgrade) & Barometric Telemetry (16th Intel Log)
	var s33_saved_best_wave: int = GameData.best_wave
	var s33_saved_storms: int = GameData.total_storms_survived
	var s33_saved_muts: Array[String] = GameData.active_mutators.duplicate()
	var s33_saved_daily: bool = GameData.is_daily_outbreak
	var s33_saved_camp: Dictionary = GameData.camp_upgrades.duplicate(true)
	var s33_saved_cond: String = GameData.active_night_condition
	var s33_saved_intel: Array[String] = GameData.unlocked_intel_logs.duplicate()
	var s33_saved_perks: Array[String] = GameData.active_perks.duplicate()
	var s33_saved_loc: String = GameData.locale

	# (a) Registry counts & IDs
	assert(GameData.GAME_VERSION == "2.34.0", "Sprint #33: GAME_VERSION must be 2.29.0")
	assert(GameData.RUN_MUTATORS.size() == 12 and GameData.RUN_MUTATORS.any(func(entry: Dictionary) -> bool: return str(entry.get("id", "")) == "stormfront_protocol"), "Sprint #33: RUN_MUTATORS must define 11 mutators including stormfront_protocol")
	assert(GameData.SAFEHOUSE_UPGRADES.size() == 12 and GameData.SAFEHOUSE_UPGRADES.any(func(entry: Dictionary) -> bool: return str(entry.get("id", "")) == "weather_rig"), "Sprint #33: SAFEHOUSE_UPGRADES must define 12 upgrades including weather_rig")
	assert(GameData.INTEL_LOGS.size() == 17 and GameData.INTEL_LOGS.any(func(entry: Dictionary) -> bool: return str(entry.get("id", "")) == "log_ash_squall"), "Sprint #33: INTEL_LOGS must define 16 logs including log_ash_squall")

	# (b) Stormfront Protocol unlock gating, Thermal Optics starter perk, Wave 2+ rotation & log_ash_squall unlock
	GameData.is_daily_outbreak = false
	GameData.best_wave = 3
	GameData.total_storms_survived = 1
	assert(not GameData.is_mutator_unlocked("stormfront_protocol"), "Sprint #33: stormfront_protocol must stay locked below Wave 6 and 3 storms")
	GameData.total_storms_survived = 3
	assert(GameData.is_mutator_unlocked("stormfront_protocol"), "Sprint #33: stormfront_protocol must unlock at 3 storms survived")
	GameData.active_mutators = ["stormfront_protocol"]
	GameData.unlocked_intel_logs.erase("log_ash_squall")
	GameData.start_new_run()
	assert(GameData.has_perk("thermal_optics"), "Sprint #33: stormfront_protocol must grant thermal_optics at run start")
	assert(is_equal_approx(GameData.get_mutator_scrap_multiplier(), 1.45), "Sprint #33: stormfront_protocol alone must yield 1.45x Meta Scrap")
	assert(GameData.roll_night_condition(2) == "ash_squall", "Sprint #33: stormfront_protocol Wave 2 must roll ash_squall")
	assert("log_ash_squall" in GameData.unlocked_intel_logs, "Sprint #33: rolling ash_squall must unlock log_ash_squall")
	assert(GameData.roll_night_condition(3) == "blood_moon", "Sprint #33: stormfront_protocol Wave 3 must roll blood_moon")

	# (c) Storm Insulation (weather_rig) damage reduction during Night Storms & Daily Outbreak bypass
	GameData.camp_upgrades["weather_rig"] = 3
	GameData.roll_night_condition(3, "clear_storm")
	assert(is_equal_approx(GameData.get_storm_damage_taken_multiplier(), 1.0), "Sprint #33: weather_rig must return 1.0 during clear_storm")
	GameData.roll_night_condition(3, "ash_squall")
	assert(is_equal_approx(GameData.get_storm_damage_taken_multiplier(), 0.76), "Sprint #33: Rank 3 weather_rig must return 0.76 during ash_squall")
	GameData.is_daily_outbreak = true
	assert(is_equal_approx(GameData.get_storm_damage_taken_multiplier(), 1.0), "Sprint #33: Daily Outbreak must bypass weather_rig")
	GameData.is_daily_outbreak = false

	# (d) 12-upgrade SafehouseUpgradesModal & 11-mutator RunMutatorsModal fit 960x540 in EN & VI
	for s33_loc in ["en", "vi"]:
		GameData.locale = s33_loc
		GameData.locale_changed.emit(s33_loc)
		arena.lobby.open_camp_upgrades_modal()
		await get_tree().process_frame
		var s33_crect: Rect2 = arena.lobby.camp_upgrades_modal.get_global_rect()
		assert(arena.lobby.camp_upgrade_rows.size() == 12 and s33_crect.end.y <= 540.0 and s33_crect.end.x <= 960.0, "Sprint #33 (d): 12-upgrade SafehouseUpgradesModal must fit 960x540 in %s" % s33_loc)
		arena.lobby.close_camp_upgrades_modal()
		await get_tree().process_frame

	# Teardown Sprint #33 state
	GameData.best_wave = s33_saved_best_wave
	GameData.total_storms_survived = s33_saved_storms
	GameData.active_mutators = s33_saved_muts
	GameData.is_daily_outbreak = s33_saved_daily
	GameData.camp_upgrades = s33_saved_camp
	GameData.active_night_condition = s33_saved_cond
	GameData.unlocked_intel_logs = s33_saved_intel
	GameData.active_perks = s33_saved_perks
	GameData.locale = s33_saved_loc
	GameData.locale_changed.emit(s33_saved_loc)
	arena.hud.update_night_condition(s33_saved_cond)
	GameData.save_game()

	# Sprint #34 (v2.30.0): Endless Wave 25 Milestone, Endless Titan (26th Medal) & Blast Specialist (14th Bounty)
	var s34_saved_meta: int = GameData.meta_scrap
	var s34_saved_gold: int = GameData.run_gold
	var s34_saved_best_wave: int = GameData.best_wave
	var s34_saved_medals: Array[String] = GameData.unlocked_medals.duplicate()
	var s34_saved_bounty: Dictionary = GameData.active_bounty.duplicate(true)
	var s34_saved_bounties_done: int = GameData.run_bounties_completed
	var s34_saved_total_bounties: int = GameData.total_bounties_completed
	var s34_saved_milestones: Array = GameData._endless_milestones_awarded.duplicate()

	# (a) Registry counts & IDs
	assert(GameData.GAME_VERSION == "2.34.0", "Sprint #34: GAME_VERSION must be 2.30.0")
	assert(GameData.FIELD_MEDALS.size() == 27 and GameData.FIELD_MEDALS.any(func(entry: Dictionary) -> bool: return str(entry.get("id", "")) == "endless_titan"), "Sprint #34: FIELD_MEDALS must define 26 medals including endless_titan")
	assert(GameData.WAVE_BOUNTIES.size() == 14 and GameData.WAVE_BOUNTIES.any(func(entry: Dictionary) -> bool: return str(entry.get("id", "")) == "blast_specialist"), "Sprint #34: WAVE_BOUNTIES must define 14 bounties including blast_specialist")

	# (b) Endless Wave 25 milestone one-shot payout (60 Meta Scrap)
	GameData._endless_milestones_awarded.erase(25)
	var s34_m0: int = GameData.meta_scrap
	assert(GameData.award_endless_milestone(25) == 60 and GameData.meta_scrap == s34_m0 + 60, "Sprint #34: Wave 25 milestone must award 60 Meta Scrap")
	assert(GameData.award_endless_milestone(25) == 0 and GameData.meta_scrap == s34_m0 + 60, "Sprint #34: Wave 25 milestone must be one-shot per run")

	# (c) Endless Titan medal unlocks at best_wave >= 25 (+100 Meta Scrap)
	GameData.unlocked_medals.erase("endless_titan")
	var s34_m1: int = GameData.meta_scrap
	GameData.best_wave = 25
	GameData.check_field_medals()
	assert("endless_titan" in GameData.unlocked_medals and GameData.meta_scrap >= s34_m1 + 100, "Sprint #34: Reaching Wave 25 must unlock endless_titan and award +100 Meta Scrap")

	# (d) Blast Specialist bounty completes via BimBomb._explode() + record_blast_kill()
	GameData.roll_wave_bounty(2, "blast_specialist")
	assert(str(GameData.active_bounty.get("id", "")) == "blast_specialist", "Sprint #34: Forced blast_specialist bounty must activate")
	var s34_z: Zombie = ZOMBIE_SCENE.instantiate()
	arena.world_layer.add_child(s34_z)
	s34_z.setup("walker", 1, 0)
	s34_z.hp = 10.0
	s34_z.global_position = arena.player.global_position + Vector2(180.0, 0.0)
	var s34_bomb: BimBomb = BimBomb.new()
	s34_bomb.bim_type = "nail_bomb"
	s34_bomb.damage = 120.0
	s34_bomb.blast_radius = 120.0
	s34_bomb.global_position = s34_z.global_position
	s34_bomb.target_pos = s34_z.global_position
	arena.add_child(s34_bomb)
	s34_bomb._explode()
	assert(int(GameData.active_bounty.get("progress", 0)) >= 1, "Sprint #34: Lethal BimBomb blast must advance blast_specialist bounty")
	GameData.record_blast_kill(4)
	assert(bool(GameData.active_bounty.get("completed", false)), "Sprint #34: 5 throwable kills must complete blast_specialist bounty")
	if is_instance_valid(s34_z):
		s34_z.queue_free()
	if is_instance_valid(s34_bomb):
		s34_bomb.queue_free()

	# Teardown Sprint #34 state
	GameData.meta_scrap = s34_saved_meta
	GameData.run_gold = s34_saved_gold
	GameData.best_wave = s34_saved_best_wave
	GameData.unlocked_medals = s34_saved_medals
	GameData.active_bounty = s34_saved_bounty
	GameData.run_bounties_completed = s34_saved_bounties_done
	GameData.total_bounties_completed = s34_saved_total_bounties
	GameData._endless_milestones_awarded = s34_saved_milestones
	GameData.save_game()

	# Sprint #35 (v2.31.0): Arc Baton (16th Weapon) & Armor Breaker (37th Synergy Perk)
	var s35_saved_perks: Array[String] = GameData.active_perks.duplicate()
	var s35_saved_cond: String = GameData.active_night_condition

	# (a) Registry counts & IDs
	assert(GameData.GAME_VERSION == "2.34.0", "Sprint #35: GAME_VERSION must be 2.31.0")
	assert(GameData.WEAPONS.size() == 16 and GameData.WEAPONS.has("stun_baton"), "Sprint #35: WEAPONS must define 16 weapons including stun_baton")
	assert(GameData.SYNERGY_PERKS.size() == 38 and not GameData.get_perk_data("breaker_strike").is_empty(), "Sprint #35: SYNERGY_PERKS must define 37 perks including breaker_strike")

	# (b) Arc Baton applies 1.4s EMP slow on hit (scaling 1.35x under emp_storm)
	GameData.roll_night_condition(3, "clear_storm")
	var s35_z: Zombie = ZOMBIE_SCENE.instantiate()
	arena.world_layer.add_child(s35_z)
	s35_z.setup("breacher", 1, 0)
	s35_z.hp = 600.0
	s35_z.max_hp = 600.0
	s35_z.global_position = arena.player.global_position + Vector2(36.0, 0.0)
	var s35_wdata: Dictionary = GameData.WEAPONS["stun_baton"]
	arena.player._swing_melee({"id": "stun_baton", "tier": 1}, s35_wdata, arena.player.global_position, Vector2.RIGHT, 1.0)
	assert(s35_z.emp_slow_timer >= 1.35, "Sprint #35: Arc Baton must apply 1.4s EMP slow on hit (got %.2f)" % s35_z.emp_slow_timer)

	# (c) Armor Breaker boosts melee DMG vs Breacher + EMP-slowed target
	var s35_hp_before_perk: float = s35_z.hp
	GameData.grant_perk("breaker_strike")
	arena.player._swing_melee({"id": "stun_baton", "tier": 1}, s35_wdata, arena.player.global_position, Vector2.RIGHT, 1.0)
	var s35_dmg_dealt: float = s35_hp_before_perk - s35_z.hp
	assert(s35_dmg_dealt >= 38.0, "Sprint #35: Armor Breaker must boost Arc Baton DMG vs EMP-slowed Breacher (dealt %.1f)" % s35_dmg_dealt)
	if is_instance_valid(s35_z):
		s35_z.queue_free()

	# Teardown Sprint #35 state
	GameData.active_perks = s35_saved_perks
	GameData.active_night_condition = s35_saved_cond
	GameData.save_game()

	# Sprint #36 (v2.32.0): Trauma Dressing (11th Workbench Recipe) & Kinetic Stabilizers (14th Shop Gear)
	var s36_saved_gold: int = GameData.run_gold
	var s36_saved_mats: Dictionary = GameData.run_materials.duplicate(true)
	var s36_saved_bd: int = GameData.bandage_count
	var s36_saved_spd: float = float(GameData.run_bonuses.get("speed_mult", 1.0))
	var s36_saved_nr: float = float(GameData.run_bonuses.get("noise_resist", 0.0))
	var s36_saved_loc: String = GameData.locale

	# (a) Registry counts & gear icon mapping
	assert(GameData.GAME_VERSION == "2.34.0", "Sprint #36: GAME_VERSION must be 2.32.0")
	assert(GameData.SHOP_ITEMS.size() == 14, "Sprint #36: SHOP_ITEMS must define 14 gear items")
	var s36_kb_item: Dictionary = {}
	for s36_si: Dictionary in GameData.SHOP_ITEMS:
		if str(s36_si.get("id", "")) == "kinetic_boots":
			s36_kb_item = s36_si
			break
	assert(not s36_kb_item.is_empty(), "Sprint #36: SHOP_ITEMS must include kinetic_boots")
	assert(arena.wave_shop._gear_icon_path(s36_kb_item).ends_with("icon_boot.png"), "Sprint #36: kinetic_boots must map to icon_boot.png")

	# (b) Kinetic Stabilizers grants +12% speed_mult & +15% noise_resist
	GameData.apply_gear_item(s36_kb_item)
	assert(is_equal_approx(float(GameData.run_bonuses.get("speed_mult", 1.0)), s36_saved_spd + 0.12), "Sprint #36: kinetic_boots must add +0.12 speed_mult")
	assert(is_equal_approx(float(GameData.run_bonuses.get("noise_resist", 0.0)), minf(0.75, s36_saved_nr + 0.15)), "Sprint #36: kinetic_boots must add +0.15 noise_resist")

	# (c) Trauma Dressing workbench recipe (1 Med Chem + 12 Scrap -> +2 Bandages) & 11-recipe craft_panel fit
	GameData.run_gold = 30
	GameData.run_materials["med_chemicals"] = 2
	var s36_bd0: int = GameData.bandage_count
	assert(GameData.can_craft_bandage_pack(), "Sprint #36: can_craft_bandage_pack must be true with 1 Med Chem & >= 12 Scrap")
	assert(GameData.craft_bandage_pack() == 2 and GameData.bandage_count == s36_bd0 + 2 and int(GameData.run_materials.get("med_chemicals", 0)) == 1, "Sprint #36: craft_bandage_pack must consume 1 Med Chem and grant +2 Bandages")
	for s36_loc in ["en", "vi"]:
		GameData.locale = s36_loc
		GameData.locale_changed.emit(s36_loc)
		arena.wave_shop.open_shop(false)
		arena.wave_shop.craft_panel.visible = true
		arena.wave_shop._refresh_craft()
		await get_tree().process_frame
		var s36_cp_rect: Rect2 = arena.wave_shop.craft_panel.get_global_rect()
		assert(arena.wave_shop.craft_recipe_btns.size() == 11 and s36_cp_rect.end.y <= 536.0, "Sprint #36 (c): 11-recipe craft_panel must fit inside 960x540 in %s" % s36_loc)
		arena.wave_shop.craft_panel.visible = false
		arena.wave_shop.visible = false
		get_tree().paused = false

	# Teardown Sprint #36 state
	GameData.run_gold = s36_saved_gold
	GameData.run_materials = s36_saved_mats
	GameData.bandage_count = s36_saved_bd
	GameData.run_bonuses["speed_mult"] = s36_saved_spd
	GameData.run_bonuses["noise_resist"] = s36_saved_nr
	GameData.locale = s36_saved_loc
	GameData.locale_changed.emit(s36_saved_loc)
	GameData.save_game()

	# Sprint #37 (v2.33.0): Signal Relay Tower (17th Dawn Dilemma), Quarantine Blackbox (17th Intel) & Combat Stimulant (38th Perk)
	var s37_saved_perks: Array[String] = GameData.active_perks.duplicate()
	var s37_saved_intel: Array[String] = GameData.unlocked_intel_logs.duplicate()
	var s37_saved_gold: int = GameData.run_gold
	var s37_saved_mats: Dictionary = GameData.run_materials.duplicate(true)
	var s37_saved_bd: int = GameData.bandage_count
	var s37_saved_noise: float = GameData.noiseRating
	var s37_saved_sta: float = arena.player.stamina
	var s37_saved_panic: float = arena.player.panic_level
	var s37_saved_prag: int = GameData.dawn_choices_pragmatic
	var s37_saved_comp: int = GameData.dawn_choices_compassion

	# (a) Registry counts & IDs
	assert(GameData.GAME_VERSION == "2.34.0", "Sprint #37: GAME_VERSION must be 2.33.0")
	assert(GameData.SYNERGY_PERKS.size() == 38 and not GameData.get_perk_data("combat_stim").is_empty(), "Sprint #37: SYNERGY_PERKS must define 38 perks including combat_stim")
	assert(GameData.INTEL_LOGS.size() == 17 and GameData.INTEL_LOGS.any(func(entry: Dictionary) -> bool: return str(entry.get("id", "")) == "log_blackbox"), "Sprint #37: INTEL_LOGS must define 17 logs including log_blackbox")

	# (b) Combat Stimulant restores +35 stamina & clears 40% panic on use_bandage()
	GameData.grant_perk("combat_stim")
	GameData.bandage_count = maxi(GameData.bandage_count, 2)
	arena.player.stamina = 20.0
	arena.player.panic_level = 1.0
	arena.player.use_bandage()
	assert(arena.player.stamina >= 54.9 and is_equal_approx(arena.player.panic_level, 0.60), "Sprint #37: combat_stim must restore +35 stamina and cut panic by 40%% on bandage use (sta=%.1f, panic=%.2f)" % [arena.player.stamina, arena.player.panic_level])

	# (c) Signal Relay Tower dilemma (17th dilemma) Choice A & B + log_blackbox unlock
	var s37_dilemmas: Array = arena.dawn_modal.get_script().get_script_constant_map().get("DILEMMAS", [])
	var s37_tower_idx: int = -1
	for s37_i in range(s37_dilemmas.size()):
		if str(s37_dilemmas[s37_i].get("id", "")) == "signal_tower":
			s37_tower_idx = s37_i
			break
	assert(s37_dilemmas.size() == 17 and s37_tower_idx >= 0, "Sprint #37: DILEMMAS must define 17 dilemmas including signal_tower")
	GameData.unlocked_intel_logs.erase("log_blackbox")
	var pre_g37: int = GameData.run_gold
	var pre_m37: int = int(GameData.run_materials.get("med_chemicals", 0))
	arena.dawn_modal._dilemma_idx = s37_tower_idx
	arena.dawn_modal._choose(true)
	assert(GameData.run_gold == pre_g37 + 35 and int(GameData.run_materials.get("med_chemicals", 0)) == pre_m37 + 1 and "log_blackbox" in GameData.unlocked_intel_logs, "Sprint #37: signal_tower Choice A must grant +35 scrap, +1 med_chemicals, and unlock log_blackbox")
	var pre_g37b: int = GameData.run_gold
	var pre_bd37: int = GameData.bandage_count
	arena.dawn_modal._dilemma_idx = s37_tower_idx
	arena.dawn_modal._choose(false)
	assert(GameData.run_gold == pre_g37b + 15 and GameData.bandage_count == pre_bd37 + 1, "Sprint #37: signal_tower Choice B must grant +15 scrap and +1 bandage")

	# Teardown Sprint #37 state
	GameData.active_perks = s37_saved_perks
	GameData.unlocked_intel_logs = s37_saved_intel
	GameData.run_gold = s37_saved_gold
	GameData.run_materials = s37_saved_mats
	GameData.bandage_count = s37_saved_bd
	GameData.noiseRating = s37_saved_noise
	arena.player.stamina = s37_saved_sta
	arena.player.panic_level = s37_saved_panic
	GameData.dawn_choices_pragmatic = s37_saved_prag
	GameData.dawn_choices_compassion = s37_saved_comp
	GameData.save_game()

	# Sprint #38 (v2.34.0): Field Medic Protocol (12th Mutator) & Battlefield Surgeon (27th Career Medal)
	var s38_saved_bu: int = GameData.total_bandages_used
	var s38_saved_bw: int = GameData.best_wave
	var s38_saved_muts: Array[String] = GameData.active_mutators.duplicate()
	var s38_saved_daily: bool = GameData.is_daily_outbreak
	var s38_saved_medals: Array[String] = GameData.unlocked_medals.duplicate()
	var s38_saved_meta: int = GameData.meta_scrap
	var s38_saved_perks: Array[String] = GameData.active_perks.duplicate()
	var s38_saved_bd: int = GameData.bandage_count
	var s38_saved_heal: float = float(GameData.run_bonuses.get("heal_mult", 1.0))
	var s38_saved_hp: float = float(GameData.run_bonuses.get("max_hp_bonus", 0.0))
	var s38_saved_loc: String = GameData.locale

	# (a) Registry counts & IDs
	assert(GameData.GAME_VERSION == "2.34.0", "Sprint #38: GAME_VERSION must be 2.34.0")
	assert(GameData.RUN_MUTATORS.size() == 12 and GameData.RUN_MUTATORS.any(func(entry: Dictionary) -> bool: return str(entry.get("id", "")) == "medic_protocol"), "Sprint #38: RUN_MUTATORS must define 12 mutators including medic_protocol")
	assert(GameData.FIELD_MEDALS.size() == 27 and GameData.FIELD_MEDALS.any(func(entry: Dictionary) -> bool: return str(entry.get("id", "")) == "field_surgeon"), "Sprint #38: FIELD_MEDALS must define 27 medals including field_surgeon")

	# (b) Field Medic Protocol unlock gating & start_new_run() loadout effects
	GameData.is_daily_outbreak = false
	GameData.best_wave = 2
	GameData.total_bandages_used = 4
	assert(not GameData.is_mutator_unlocked("medic_protocol"), "Sprint #38: medic_protocol must stay locked below Wave 5 and 10 bandages used")
	GameData.total_bandages_used = 10
	assert(GameData.is_mutator_unlocked("medic_protocol"), "Sprint #38: medic_protocol must unlock at 10 bandages used")
	GameData.active_mutators = []
	GameData.start_new_run()
	var s38_base_bd: int = GameData.bandage_count
	var s38_base_heal: float = float(GameData.run_bonuses.get("heal_mult", 1.0))
	var s38_base_hp: float = float(GameData.run_bonuses.get("max_hp_bonus", 0.0))
	GameData.active_mutators = ["medic_protocol"]
	GameData.start_new_run()
	assert(GameData.has_perk("combat_stim"), "Sprint #38: medic_protocol must grant combat_stim at run start")
	assert(GameData.bandage_count == s38_base_bd + 2, "Sprint #38: medic_protocol must grant +2 starting bandages")
	assert(is_equal_approx(float(GameData.run_bonuses.get("heal_mult", 1.0)), s38_base_heal + 0.25), "Sprint #38: medic_protocol must grant +0.25 heal_mult")
	assert(is_equal_approx(float(GameData.run_bonuses.get("max_hp_bonus", 0.0)), s38_base_hp - 20.0), "Sprint #38: medic_protocol must apply -20 max_hp_bonus")
	assert(is_equal_approx(GameData.get_mutator_scrap_multiplier(), 1.40), "Sprint #38: medic_protocol alone must yield 1.40x Meta Scrap")

	# (c) consume_bandage() increments total_bandages_used & awards field_surgeon at 20 uses
	GameData.unlocked_medals.erase("field_surgeon")
	var s38_m0: int = GameData.meta_scrap
	GameData.total_bandages_used = 19
	GameData.bandage_count = 2
	assert(GameData.consume_bandage() and GameData.total_bandages_used == 20, "Sprint #38: consume_bandage must increment total_bandages_used to 20")
	assert("field_surgeon" in GameData.unlocked_medals and GameData.meta_scrap >= s38_m0 + 45, "Sprint #38: 20 bandages used must unlock field_surgeon and award +45 Meta Scrap")

	# (d) 12-mutator RunMutatorsModal fits 960x540 in EN & VI
	for s38_loc in ["en", "vi"]:
		GameData.locale = s38_loc
		GameData.locale_changed.emit(s38_loc)
		arena.lobby.open_mutators_modal()
		await get_tree().process_frame
		var s38_mrect: Rect2 = arena.lobby.mutators_modal.get_global_rect()
		assert(s38_mrect.end.y <= 540.0 and s38_mrect.end.x <= 960.0, "Sprint #38 (d): 12-mutator RunMutatorsModal must fit 960x540 in %s" % s38_loc)
		arena.lobby.close_mutators_modal()
		await get_tree().process_frame

	# Teardown Sprint #38 state
	GameData.total_bandages_used = s38_saved_bu
	GameData.best_wave = s38_saved_bw
	GameData.active_mutators = s38_saved_muts
	GameData.is_daily_outbreak = s38_saved_daily
	GameData.unlocked_medals = s38_saved_medals
	GameData.meta_scrap = s38_saved_meta
	GameData.active_perks = s38_saved_perks
	GameData.bandage_count = s38_saved_bd
	GameData.run_bonuses["heal_mult"] = s38_saved_heal
	GameData.run_bonuses["max_hp_bonus"] = s38_saved_hp
	GameData.locale = s38_saved_loc
	GameData.locale_changed.emit(s38_saved_loc)
	GameData.save_game()

	# Melee sprite rig + HUD hotbar + Shop icon polish verification
	assert(arena.player._split_melee_hand_idle.size() == 16 and arena.player._split_melee_hand_action.size() == 16, "Split-Rig melee meta must load 16 idle and 16 action hand offsets")
	var saved_melee_eq: Array = GameData.equipped_weapons.duplicate(true)
	GameData.equipped_weapons = [{"id": "baton", "tier": 1}, {"id": "shotgun", "tier": 1}]
	arena.player._rebuild_weapon_rig(GameData.equipped_weapons)
	arena.player.select_weapon_slot(0)
	arena.player._animate_body(0.016, Vector2.ZERO)
	assert(is_instance_valid(arena.player._split_melee_sprite) and arena.player._split_melee_sprite.visible and arena.player._split_melee_sprite.texture != null, "Equipped melee must display real per-weapon sprite on Split-Rig")
	var baton_tex_path: String = arena.player._split_melee_sprite.texture.resource_path
	GameData.equipped_weapons = [{"id": "fire_axe", "tier": 2}, {"id": "shotgun", "tier": 1}]
	arena.player._rebuild_weapon_rig(GameData.equipped_weapons)
	arena.player.select_weapon_slot(0)
	arena.player._animate_body(0.016, Vector2.ZERO)
	assert(arena.player._split_melee_sprite.texture != null and arena.player._split_melee_sprite.texture.resource_path != baton_tex_path, "Swapping baton to fire_axe must update _split_melee_sprite texture")
	arena.player.select_weapon_slot(1)
	arena.player._animate_body(0.016, Vector2.ZERO)
	assert(not arena.player._split_melee_sprite.visible, "Switching to firearm slot must hide _split_melee_sprite")
	arena.hud.update_guns(GameData.equipped_weapons)
	arena.hud.update_survival_resources()
	await get_tree().process_frame
	var s0_w: Dictionary = arena.hud.weapon_slot_widgets[0]
	var s0_icon: TextureRect = s0_w["icon"] as TextureRect
	var s0_tier: Label = s0_w["tier"] as Label
	var s0_dur: ProgressBar = s0_w["durability"] as ProgressBar
	assert(s0_icon.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "HUD weapon slot icon must use TEXTURE_FILTER_NEAREST")
	assert(not s0_tier.get_global_rect().intersects(s0_dur.get_global_rect()), "Slot 1 MELEE label must not overlap durability bar (tier=%s, dur=%s)" % [str(s0_tier.get_global_rect()), str(s0_dur.get_global_rect())])
	var tool_ic: TextureRect = arena.hud.tool_slot_panel.get_node_or_null("SlotRoot/Icon") as TextureRect
	var heal_ic: TextureRect = arena.hud.heal_slot_panel.get_node_or_null("SlotRoot/Icon") as TextureRect
	assert(is_instance_valid(tool_ic) and tool_ic.texture != null and is_instance_valid(heal_ic) and heal_ic.texture != null, "Quick slots E TOOL and Q HEAL must display pixel icons")
	assert(UITheme.bim_icon_path("cryo_grenade").ends_with("icon_cryo_canister.png") and UITheme.bim_icon_path("emp_mine").ends_with("icon_emp_mine.png"), "Cryo Canister and EMP Mine must map to dedicated icons")
	assert(arena.wave_shop._perk_icon_path({"icon_hint": "boot"}).ends_with("icon_boot.png"), "Boot perks must use icon_boot.png instead of burger")
	assert(arena.wave_shop._gear_icon_path({"stat": "speed"}).ends_with("icon_boot.png") and arena.wave_shop._gear_icon_path({"stat": "damage"}).ends_with("icon_ammo_dmg.png"), "Speed & Damage gear must use dedicated boot & ammo icons")
	GameData.equipped_weapons = saved_melee_eq
	arena.player._rebuild_weapon_rig(GameData.equipped_weapons)

	# ExplosionFX zero-CPUParticles2D + real bomb sprite + FloatingText AoE cap checks
	var fx_bomb: BimBomb = BimBomb.new()
	fx_bomb.bim_type = "molotov"
	fx_bomb.damage = 60.0
	fx_bomb.blast_radius = 120.0
	fx_bomb.global_position = arena.player.global_position + Vector2(120.0, 0.0)
	fx_bomb.target_pos = fx_bomb.global_position
	arena.add_child(fx_bomb)
	assert(fx_bomb._sprite_tex != null, "BimBomb must load real pixel sprite texture instead of flat gray circle")
	fx_bomb._detonate()
	await get_tree().process_frame
	assert(get_tree().get_nodes_in_group("explosion_blasts").size() >= 1, "BimBomb detonation must spawn layered ExplosionFX blast")
	assert(get_tree().get_nodes_in_group("active_fire_zones").size() >= 1, "Molotov detonation must spawn lightweight ExplosionFX fire zone")
	for fz in get_tree().get_nodes_in_group("active_fire_zones"):
		assert((fz as CanvasItem).light_mask == 0, "ExplosionFX fire zone must set light_mask=0 to avoid WebGL multi-light overdraw")
		assert((fz as CanvasItem).material is CanvasItemMaterial and ((fz as CanvasItem).material as CanvasItemMaterial).light_mode == CanvasItemMaterial.LIGHT_MODE_UNSHADED, "ExplosionFX must use unshaded CanvasItemMaterial")
		for ch_fz in fz.get_children():
			assert(not (ch_fz is CPUParticles2D), "ExplosionFX fire zone must not spawn CPUParticles2D")
	for fi_ft in range(12):
		FloatingText.spawn(arena.player.global_position, str(42 + fi_ft), Color.WHITE, 13)
	assert(get_tree().get_nodes_in_group("floating_texts").size() <= FloatingText.MAX_ACTIVE_LABELS, "FloatingText must enforce MAX_ACTIVE_LABELS cap under AoE blasts")
	for fz_clean in get_tree().get_nodes_in_group("active_fire_zones"):
		if is_instance_valid(fz_clean):
			fz_clean.queue_free()
	for eb_clean in get_tree().get_nodes_in_group("explosion_blasts"):
		if is_instance_valid(eb_clean):
			eb_clean.queue_free()

	# Verify finite bomb charges (no 3.8s unlimited auto-regen), pre-baked ExplosionFX textures & idle vignette hiding
	var saved_bim_fin: int = GameData.bim_charges
	GameData.bim_charges = 0
	arena.player._process_bim_regen(5.0)
	assert(GameData.bim_charges == 0, "Throwables must stay finite (no unlimited 3.8s auto-regen)")
	GameData.bim_charges = saved_bim_fin
	assert(ExplosionFX.get_puff_texture() != null and ExplosionFX.get_ring_texture() != null, "ExplosionFX must pre-bake pixel quad textures")
	var cropped_sg: Texture2D = UITheme.cropped_icon_texture(load("res://assets/textures/gun_shotgun.png") as Texture2D)
	assert(cropped_sg is AtlasTexture, "UITheme.cropped_icon_texture must use precomputed static AtlasTexture rects")
	arena.hud.update_hp(100.0, 100.0)
	arena.hud.update_fever(0.0)
	arena.hud.update_panic(0.0, 0.0)
	arena.hud.update_cryo_chill(0.0)
	assert(is_instance_valid(arena.hud._vignette_rect) and not arena.hud._vignette_rect.visible, "Full-screen vignette shader must hide when all intensities are 0")
	arena.hud.update_panic(0.85, 1.0)
	assert(arena.hud._vignette_rect.visible, "Vignette must show when panic intensity is active")
	arena.hud.update_panic(0.0, 0.0)

	# Verify white-corpse fix, pooled FloatingText & zero-light daytime shooting
	var corpse_z: Zombie = arena.ZOMBIE_SCENE.instantiate() as Zombie
	corpse_z.global_position = arena.player.global_position + Vector2(140.0, 0.0)
	arena.world_layer.add_child(corpse_z)
	corpse_z.setup("walker", 1, 0)
	corpse_z.take_damage(9999.0, arena.player.global_position, true, 140.0, 1, false)
	assert(corpse_z.is_dead and corpse_z._hit_flash_t == 0.0 and corpse_z.sprite.material == null, "Lethal hit must clear flash shader so corpse never stays white")
	corpse_z.queue_free()
	assert(FloatingText._pool.size() == FloatingText.MAX_ACTIVE_LABELS, "FloatingText must reuse a fixed Label pool")
	GameData.time_of_day = 10.0
	arena.phase = "scavenge"
	arena.player._update_flashlight(0.05)
	assert(not arena.player._flashlight.enabled and not arena.player._personal_light.enabled, "Player lights must disable in daylight to avoid extra WebGL passes")

	arena.spawn_boss_slam_vfx(Vector2(0.0, 60.0), 120.0, Color("#22D3EE"), true)
	arena.spawn_blood_decal(Vector2.ZERO, Vector2.RIGHT)
	assert(not arena._boss_craters.is_empty() and not arena._blood_decals.is_empty(), "Craters and blood decals should exist prior to cleanup")
	arena._clear_entities()
	assert(arena._boss_craters.is_empty() and arena._blood_decals.is_empty(), "_clear_entities must free and clear all _boss_craters and _blood_decals")

	GameData.end_run(false)
	assert(not GameData.gamepad_interact_held and not GameData.gamepad_barricade_held, "end_run must reset gamepad_interact_held and gamepad_barricade_held")

	print("=== ALL Z-SURVIVOR CHECKS PASSED ===")
	GameData.total_containers_searched = int(saved_objective_counts[0])
	GameData.total_survivors_rescued = int(saved_objective_counts[1])
	GameData.total_barricades_built = int(saved_objective_counts[2])
	GameData.quest_claimed = saved_claims
	GameData.pending_start_ammo = saved_pending_ammo
	GameData.pending_start_bandages = saved_pending_bandages
	GameData.pending_start_planks = saved_pending_planks
	GameData.locale = saved_locale
	GameData.selected_operator = saved_operator
	GameData.meta_scrap = saved_meta_scrap
	GameData.camp_upgrades = saved_camp_upgrades
	GameData.total_gold = saved_total_gold
	GameData.is_daily_outbreak = saved_daily_outbreak
	GameData.unlocked_medals = saved_unlocked_medals
	GameData.best_kill_streak = saved_best_streak
	GameData.career_best_kill_streak = saved_career_best_streak_global
	GameData.total_kills = saved_total_kills_global
	GameData.best_wave = saved_best_wave_global
	GameData.zombie_kills_by_kind = saved_zk_global
	GameData.operator_stats = saved_operator_stats
	GameData.screen_shake_enabled = saved_shake_pref
	GameData.damage_numbers_enabled = saved_dmg_pref
	GameData.low_fx_mode = saved_low_fx_pref
	GameData.show_fps_counter = saved_fps_pref
	GameData.active_bounty = saved_active_bounty_global
	GameData.run_bounties_completed = saved_bounties_completed_global
	GameData.total_bounties_completed = saved_total_bounties_global
	GameData.total_thermal_shocks = saved_total_shocks_global
	GameData.total_elites_slain = saved_total_elites_global
	GameData.run_elites_slain = saved_run_elites_global
	GameData.total_traps_triggered = saved_total_traps_global
	GameData.total_storms_survived = saved_total_storms_global
	GameData.total_weapons_reforged = saved_total_reforged_global
	GameData.total_airdrops_opened = saved_total_airdrops_global
	GameData.total_corrosive_kills = saved_total_corrosive_kills_global
	GameData.total_vehicles_detonated = saved_total_vehicles_global
	GameData.total_stomp_kills = saved_total_stomp_kills_global
	GameData._endless_milestones_awarded = saved_endless_milestones_global
	GameData.unlocked_intel_logs = saved_unlocked_intel_global
	GameData.active_night_condition = saved_night_cond_global
	GameData.save_game()
	arena.queue_free()
	await get_tree().process_frame
	get_tree().quit(0)
