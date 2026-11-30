extends Node

func _ready() -> void:
	get_tree().create_timer(30.0).timeout.connect(func(): get_tree().quit(1))
	print("=== Z-SURVIVOR SURVIVAL VERIFICATION START ===")
	get_viewport().size = Vector2i(960, 540)
	var main_scene := load("res://scenes/main.tscn") as PackedScene
	assert(main_scene != null, "Main scene should load")
	var arena := main_scene.instantiate()
	add_child(arena)
	await get_tree().process_frame
	var saved_locale := GameData.locale
	var saved_operator := GameData.selected_operator
	var saved_pending_ammo: Dictionary = GameData.pending_start_ammo.duplicate(true)
	var saved_pending_bandages := GameData.pending_start_bandages
	var saved_pending_planks := GameData.pending_start_planks
	GameData.locale = "en"
	arena.lobby._refresh()
	await get_tree().process_frame
	assert(arena.lobby.subtitle_lbl.text == "1 MELEE + 1 GUN • SCAVENGE TO SURVIVE • ENDURE 10 NIGHTS", "Lobby subtitle should describe the survival loop")
	assert(arena.lobby.subtitle_lbl.get_global_rect().end.x <= 960.0, "Survival subtitle should fit the viewport")
	assert(arena.lobby.best_lbl.get_global_rect().end.x <= 960.0 and arena.lobby.gold_lbl.get_global_rect().end.x <= 960.0, "Survival header stats should fit the viewport")
	assert(arena.lobby.best_lbl.text.contains("BEST NIGHT:") and arena.lobby.best_lbl.text.contains("RESCUED:"), "Lobby header should show survival stats")
	assert(arena.lobby.gold_lbl.text.begins_with("SCRAP:"), "Lobby currency should be labeled Scrap")
	assert(arena.lobby.meta_buttons.has("ammo_scavenge") and arena.lobby.meta_buttons.has("stamina"), "Armory should replace arcade upgrades with ammo and stamina")
	assert(not arena.lobby.meta_buttons.has("magnet") and not arena.lobby.meta_buttons.has("damage"), "Arcade armory upgrades should be removed")
	assert(arena.lobby.npc_tabs.size() == 3, "Lobby should offer all three survival field objectives")
	assert(arena.lobby.npc_claim_btn.disabled, "Incomplete field objective should not be claimable")
	assert(GameData.CAMP_NPCS[0]["goal"] == 12 and GameData.CAMP_NPCS[0]["reward_badge_3_en"] == "+1 Bandage", "Radio objective should reward container searching supplies")
	assert(GameData.CAMP_NPCS[1]["goal"] == 3 and GameData.CAMP_NPCS[2]["goal"] == 6, "Broadcast and shelter objectives should track rescues and barricades")
	var saved_objective_counts := [
		GameData.total_containers_searched,
		GameData.total_survivors_rescued,
		GameData.total_barricades_built
	]
	var saved_claims := GameData.quest_claimed.duplicate(true)
	GameData.total_containers_searched = 0
	GameData.total_survivors_rescued = 0
	GameData.total_barricades_built = 0
	for objective_id in ["vanguard_radio", "broadcast", "shelter"]:
		GameData.quest_claimed[objective_id] = false
	arena.lobby.selected_npc_idx = 0
	arena.lobby._refresh()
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
	arena.lobby.selected_npc_idx = 0

	var expected_loadouts := {
		"swat": ["Tactical Baton", "Pump Shotgun", "(6/12)"],
		"scout": ["Combat Knife", "9mm Pistol", "(12/18)"],
		"pyro": ["Fire Axe", "Sawed-Off Shotgun", "(4/10)"],
		"medic": ["Machete", "9mm Pistol", "(10/15)"]
	}
	for operator_id in expected_loadouts:
		GameData.selected_operator = operator_id
		arena.lobby._refresh()
		var expected: Array = expected_loadouts[operator_id]
		assert(arena.lobby.op_weapon_lbl.text.contains(expected[0]) and arena.lobby.op_weapon_lbl.text.contains(expected[1]) and arena.lobby.op_weapon_lbl.text.contains(expected[2]), "%s should display its melee and limited-ammo firearm" % operator_id)
		assert(arena.lobby.op_stats_lbl.text == GameData.OPERATORS[operator_id]["desc_en"], "%s should display its survival bonuses" % operator_id)
	GameData.locale = "vi"
	arena.lobby._refresh()
	assert(arena.lobby.subtitle_lbl.text.contains("LỤC SOÁT"), "Lobby survival copy should localize to Vietnamese")
	assert(arena.lobby.best_lbl.text.contains("ĐÊM CAO NHẤT:") and arena.lobby.gold_lbl.text.begins_with("PHẾ LIỆU:"), "Survival header stats should localize to Vietnamese")
	assert(arena.lobby.meta_buttons["ammo_scavenge"]["title"].text == "Đạn Lục Soát +15%", "Survival upgrades should localize to Vietnamese")
	arena.lobby.selected_npc_idx = 0
	arena.lobby._refresh()
	assert(arena.lobby.npc_quest_lbl.text.begins_with("LỤC SOÁT THÙNG:"), "Field objectives should localize to Vietnamese")
	for operator_id in expected_loadouts:
		GameData.selected_operator = operator_id
		arena.lobby._refresh()
		var op_data: Dictionary = GameData.OPERATORS[operator_id]
		var melee_data: Dictionary = GameData.WEAPONS[op_data["starter_melee"]]
		var firearm_data: Dictionary = GameData.WEAPONS[op_data["starter_weapon"]]
		assert(arena.lobby.op_stats_lbl.text == op_data["desc_vi"], "%s bonuses should localize to Vietnamese" % operator_id)
		assert(arena.lobby.op_weapon_lbl.text.contains(melee_data["name_vi"]) and arena.lobby.op_weapon_lbl.text.contains(firearm_data["name_vi"]), "%s loadout should localize to Vietnamese" % operator_id)
		assert(arena.lobby.op_weapon_lbl.get_global_rect().end.x <= 960.0, "Localized loadout copy should fit the viewport")
	GameData.locale = saved_locale
	GameData.selected_operator = saved_operator
	GameData.pending_start_ammo = saved_pending_ammo
	GameData.pending_start_bandages = saved_pending_bandages
	GameData.pending_start_planks = saved_pending_planks
	arena.lobby._refresh()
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
	assert(arena.hud.weapon_slot_widgets.size() == 2, "HUD should show two weapon slots")
	assert(arena.hud.stamina_bar != null and arena.hud.noise_bar != null, "HUD should expose stamina and noise")
	assert(arena.hud.combo_box == null or not arena.hud.combo_box.visible, "Arcade combo should not be shown")
	assert(("PLANKS: %d" % int(GameData.run_materials["wood_planks"])) in arena.hud.planks_lbl.text and "FOOD:" in arena.hud.planks_lbl.text and "SCRAP:" in arena.hud.planks_lbl.text, "Resource HUD should show FOOD, PLANKS, and SCRAP")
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
	arena._update_fog_and_visibility(0.2)
	assert(arena._fog_overlay.visible, "Fog overlay should activate during a run")
	assert(get_tree().get_nodes_in_group("searchable_containers").size() >= 5, "Buildings should contain searchable loot")
	assert(get_tree().get_nodes_in_group("survivors").size() == 3, "Three live survivor rescues should spawn")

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
	assert("PLANKS: 3" in arena.hud.planks_lbl.text, "Plank counter should update when supplies are collected")
	var scrap_before := GameData.run_gold
	assert(GameData.consume_barricade_resources(), "Barricades should consume planks and Scrap")
	assert(GameData.run_gold == scrap_before - 15, "Barricading should cost 15 Scrap")
	assert(int(GameData.run_materials["wood_planks"]) == 0, "Barricading should consume three planks")
	assert("PLANKS: 0" in arena.hud.planks_lbl.text, "Plank counter should update when barricades consume supplies")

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
	GameData.save_game()
	arena.queue_free()
	await get_tree().process_frame
	get_tree().quit(0)
