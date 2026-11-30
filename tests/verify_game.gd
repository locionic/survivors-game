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
	arena._start_run()
	await get_tree().process_frame

	assert(GameData.is_run_active, "A new run should start")
	assert(GameData.equipped_weapons.size() == 2, "Loadout should contain exactly two weapons")
	assert(GameData.equipped_weapons[0]["id"] in ["knife", "machete", "fire_axe"], "Slot 1 should be melee")
	assert(GameData.equipped_weapons[1]["id"] in ["pistol", "smg", "shotgun", "rifle", "crossbow"], "Slot 2 should be a firearm")
	assert(arena.hud.weapon_slot_widgets.size() == 2, "HUD should show two weapon slots")
	assert(arena.hud.stamina_bar != null and arena.hud.noise_bar != null, "HUD should expose stamina and noise")
	assert(arena.hud.combo_box == null or not arena.hud.combo_box.visible, "Arcade combo should not be shown")

	var pause_button: Button = arena.hud.find_child("PauseButton", true, false)
	assert(is_instance_valid(pause_button), "Pause control should exist")
	assert(pause_button.get_global_rect().end.x <= 950.0, "Pause button should stay within the right HUD margin")
	assert(GameData.ammo_reserve["9mm"] == 0, "Ammunition should start scarce")
	var firearm: Dictionary = arena.player._gun_slots[1]
	assert(int(firearm["ammo"]) == int(firearm["mag_size"]), "Starter firearm should have one loaded magazine")
	var ammo_before := int(firearm["ammo"])
	arena.player._process_weapons(0.01)
	assert(int(firearm["ammo"]) == ammo_before, "Firearms should not auto-fire")
	firearm["ammo"] = 0
	GameData.add_ammo(str(firearm["ammo_type"]), 4)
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

	GameData.add_wood_planks(3)
	var scrap_before := GameData.run_gold
	assert(GameData.consume_barricade_resources(), "Barricades should consume planks and Scrap")
	assert(GameData.run_gold == scrap_before - 15, "Barricading should cost 15 Scrap")
	assert(int(GameData.run_materials["wood_planks"]) == 0, "Barricading should consume three planks")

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

	print("=== ALL Z-SURVIVOR CHECKS PASSED ===")
	arena.queue_free()
	await get_tree().process_frame
	get_tree().quit(0)
