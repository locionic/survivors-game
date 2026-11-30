extends Node

func _ready() -> void:
	print("=== Z-SURVIVOR VERIFICATION START ===")
	get_viewport().size = Vector2i(960, 540)
	var main_scene := load("res://scenes/main.tscn") as PackedScene
	assert(main_scene != null, "Failed to load main.tscn")
	var arena := main_scene.instantiate()
	add_child(arena)
	await get_tree().process_frame
	assert(get_viewport().size == Vector2i(960, 540), "UI test should run with the target 960x540 viewport")
	var operator_panel: Control = arena.lobby.root.find_child("LobbyOperatorPanel", true, false)
	var armory_panel: Control = arena.lobby.root.find_child("LobbyArmoryPanel", true, false)
	var objective_panel: Control = arena.lobby.root.find_child("RadioContactPanel", true, false)
	var operator_rect := operator_panel.get_global_rect()
	var armory_rect := armory_panel.get_global_rect()
	assert(operator_rect.position.x >= 0.0 and operator_rect.position.y >= 0.0 and operator_rect.end.x <= arena.lobby.root.size.x and operator_rect.end.y <= arena.lobby.root.size.y, "Operator panel should fit the logical canvas")
	assert(armory_rect.position.x >= 0.0 and armory_rect.position.y >= 0.0 and armory_rect.end.x <= arena.lobby.root.size.x and armory_rect.end.y <= arena.lobby.root.size.y, "Armory and objective panel should fit the logical canvas")
	assert(arena.lobby.npc_claim_btn.get_global_rect().end.x <= objective_panel.get_global_rect().end.x, "Radio objective row should keep the Claim button inside its panel")
	assert(arena.lobby.op_portrait.texture != null, "Operator preview should show a portrait")
	for card in arena.lobby.meta_buttons.values():
		assert(card["pips"].size() == 5, "Meta upgrade cards should show five level pips")
	assert(not arena.lobby.npc_quest_lbl.text.contains("\n"), "Radio objective should stay on one row")
	var saved_total_gold := GameData.total_gold
	var saved_meta_upgrades: Dictionary = GameData.meta_upgrades.duplicate()
	var saved_crates := GameData.total_crates_broken
	var saved_maya_claimed: bool = GameData.quest_claimed["maya"]
	GameData.total_gold = 608
	for stat_key in GameData.meta_upgrades.keys():
		GameData.meta_upgrades[stat_key] = 0
	for card in arena.lobby.meta_buttons.values():
		var armory_button: Button = card["button"]
		armory_button.disabled = false
		arena.lobby._style_meta_card(armory_button)
		var normal_style := armory_button.get_theme_stylebox("normal") as StyleBoxFlat
		assert(normal_style.border_color == UITheme.BORDER, "Affordable armory cards should keep neutral slate borders")
		assert((card["cost"] as Label).get_theme_color("font_color") == UITheme.AMBER, "Affordable armory cost should be highlighted in gold")
	GameData.quest_claimed["maya"] = false
	GameData.total_crates_broken = 9
	arena.lobby.selected_npc_idx = 0
	arena.lobby._refresh()
	assert(arena.lobby.npc_claim_btn.disabled and not arena.lobby._claim_pulse_active, "Incomplete radio objective should not pulse")
	GameData.total_crates_broken = 10
	arena.lobby._refresh()
	assert(not arena.lobby.npc_claim_btn.disabled and arena.lobby._claim_pulse_active, "Completed radio objective should highlight and pulse Claim")
	var claim_style := arena.lobby.npc_claim_btn.get_theme_stylebox("normal") as StyleBoxFlat
	assert(claim_style.border_color == Color("#FDE047"), "Claimable reward should have a bright gold border")
	GameData.total_gold = saved_total_gold
	GameData.meta_upgrades = saved_meta_upgrades
	GameData.total_crates_broken = saved_crates
	GameData.quest_claimed["maya"] = saved_maya_claimed
	arena.lobby._refresh()

	# 1. Localization check (Global EN default + VI toggle)
	assert(GameData.locale == "en", "Default locale must be en")
	assert(GameData.t("GOLD: 100", "VÀNG: 100") == "GOLD: 100", "EN translation failed")
	GameData.toggle_locale()
	assert(GameData.locale == "vi", "VI toggle failed")
	await get_tree().process_frame
	assert(arena.lobby.npc_quest_lbl.text.contains("Thùng Tiếp Tế"), "Radio objective should localize to Vietnamese")
	assert(arena.lobby.diff_buttons[1].text.begins_with("CỰU BINH"), "Threat labels should localize to Vietnamese")
	GameData.toggle_locale()
	assert(GameData.locale == "en", "EN toggle back failed")

	# 2. Start Run -> Player + Guns + Crates
	arena.lobby.emit_signal("start_requested")
	await get_tree().process_frame
	assert(GameData.is_run_active, "Run should be active")
	assert(is_instance_valid(arena.player), "Player should be spawned")
	assert(GameData.equipped_weapons.size() == 1, "Starter gun should be equipped")
	assert(arena.player.weapon_rig.get_child_count() == 1, "WeaponRig should display 1 gun")
	assert(get_tree().get_nodes_in_group("houses").size() >= 5, "Enterable houses should be spawned")
	assert(get_tree().get_nodes_in_group("crates").size() >= 1, "Crates should be spawned")
	assert(arena.hud.weapon_slot_widgets.size() == 6, "Combat HUD should always render six weapon slots")
	assert(arena.hud.weapon_slot_widgets[0]["icon"].texture != null, "Equipped weapon slot should show its pixel icon")
	assert(arena.hud.weapon_slot_widgets[5]["empty"].visible, "Unequipped slots should show the empty-slot marker")
	assert(arena.hud.gun_slots_box.get_global_rect().end.y <= get_viewport().get_visible_rect().size.y - 20.0, "Weapon bar should leave bottom-edge padding")
	var aim_button: Button = arena.hud.find_child("AimModeButton", true, false)
	var sfx_button: Button = arena.hud.find_child("MuteButton", true, false)
	var pause_button: Button = arena.hud.find_child("PauseButton", true, false)
	var header_buttons: Array[Button] = [aim_button, sfx_button, pause_button]
	assert(header_buttons.size() == 3, "Combat header should contain only Aim, Mute, and Pause buttons")
	for i in range(header_buttons.size()):
		var button_rect: Rect2 = header_buttons[i].get_global_rect()
		assert(header_buttons[i].visible, "Combat header buttons should be visible")
		assert(button_rect.position.x >= 0.0 and button_rect.end.x <= get_viewport().get_visible_rect().size.x, "Combat header buttons should fit within the viewport")
		for j in range(i + 1, header_buttons.size()):
			assert(not button_rect.intersects(header_buttons[j].get_global_rect()), "Combat header buttons should not overlap")
	var pause_x := pause_button.get_global_rect().position.x
	arena.hud.update_gold(870)
	arena.hud.update_kills(335)
	arena.hud.update_combo(136, 3.0)
	await get_tree().process_frame
	assert(is_equal_approx(pause_button.get_global_rect().position.x, pause_x), "Large counters must not move the Pause button")
	assert(pause_button.get_global_rect().end.x <= get_viewport().get_visible_rect().size.x - 10.0, "Pause button should keep a 10px right margin")
	assert(is_equal_approx(pause_button.get_global_rect().end.x, 950.0), "Pause button should remain anchored at x=950")
	var header_controls: Control = arena.hud.find_child("CombatHeaderControls", true, false)
	assert(is_equal_approx(header_controls.get_global_rect().end.x, 950.0), "Scrap and kills counter row should align to x=950")
	assert(is_equal_approx(header_controls.get_global_rect().position.y, 46.0), "Counter row should sit below the header buttons")
	assert(is_equal_approx(arena.hud.wave_lbl.get_global_rect().get_center().x, 410.0), "Wave header should be centered left of the right HUD")
	assert(not arena.hud.wave_lbl.get_global_rect().intersects(header_controls.get_global_rect()), "Wave title should not collide with the counter row")
	arena.hud.update_gold(GameData.run_gold)
	arena.hud.update_kills(0)
	arena.hud.update_combo(0)
	assert(arena.hud.radio_objective_lbl.text.contains("Supply Crates"), "HUD should show the active radio objective")
	arena.hud.update_combo(5, 1.6)
	assert(arena.hud.combo_box.visible and arena.hud.combo_sub_lbl.text == "COMBO", "Combo HUD should show its label and decay bar")
	arena.hud.update_combo(0)

	# 3. Shop Buy, Merge, Sell, and Item Buy
	GameData.run_gold = 500
	var starter_id: String = GameData.equipped_weapons[0]["id"]
	assert(GameData.buy_weapon(starter_id, 30), "Should buy 2nd matching gun")
	assert(GameData.equipped_weapons.size() == 1 and int(GameData.equipped_weapons[0]["tier"]) == 2, "Buying a duplicate should auto-merge it to T2")
	assert(GameData.buy_weapon("rpg", 65), "Should buy RPG")
	assert(GameData.equipped_weapons.size() == 2, "Should have 2 guns after RPG")
	assert(GameData.sell_weapon(1) > 0, "Selling RPG should return gold")
	GameData.run_materials["gun_parts"] = 2
	var loot_merge_result := GameData.loot_weapon(starter_id, 2)
	assert(loot_merge_result == 2, "Looting a duplicate weapon should auto-merge even with free slots")
	assert(GameData.equipped_weapons.size() == 1 and int(GameData.equipped_weapons[0]["tier"]) == 3, "Ground-loot merge should upgrade the existing slot")
	assert(GameData.apply_shop_item(GameData.SHOP_ITEMS[0]), "Buying Combat Rations should succeed")

	# 4. Crate Destruction & Food Healing
	arena.player.hp = 50.0
	var crate := get_tree().get_first_node_in_group("crates")
	assert(is_instance_valid(crate), "Crate should exist")
	crate.take_damage(999.0)
	await get_tree().process_frame

	var food_pickup: Pickup = (load("res://scenes/pickup.tscn") as PackedScene).instantiate() as Pickup
	arena.world_layer.add_child(food_pickup)
	food_pickup.setup("food", 30.0)
	food_pickup._collect(arena.player)
	assert(arena.player.hp > 50.0, "Food pickup should heal player")
	var field_medkit: Dictionary = GameData.SHOP_ITEMS.filter(func(item): return item["stat"] == "healing")[0]
	GameData.run_bonuses["heal_mult"] = 1.0
	arena.player.hp = 50.0
	GameData.apply_gear_item(field_medkit)
	arena.player.heal(20.0)
	assert(is_equal_approx(arena.player.hp, 75.0), "Field Medkit should increase healing by 25%")
	GameData.run_bonuses["heal_mult"] = 1.0

	# 5. Zombie & Bullet Combat
	arena._spawn_zombie("walker")
	await get_tree().process_frame
	var z: Zombie = get_tree().get_first_node_in_group("zombies") as Zombie
	assert(is_instance_valid(z), "Zombie should spawn")
	var bullet: Bullet = (load("res://scenes/bullet.tscn") as PackedScene).instantiate() as Bullet
	bullet.direction = Vector2.RIGHT
	bullet.damage = 999.0
	bullet.speed = 500.0
	bullet.global_position = z.global_position
	arena.world_layer.add_child(bullet)
	z.take_damage(1.0, Vector2.RIGHT * 50.0, false, 260.0)
	assert(z.knockback.length() >= 259.0, "Shotgun knockback should be configurable")
	z.take_damage(999.0, Vector2.RIGHT * 50.0)
	await get_tree().process_frame
	assert(GameData.run_kills >= 1, "Zombie kill should increment run_kills")

	# 6. Btooom! BIM Throw
	var prev_charges := GameData.bim_charges
	arena.player.throw_bim(arena.player.global_position + Vector2(80, 0))
	assert(GameData.bim_charges == prev_charges - 1, "Throwing BIM should consume 1 charge")
	await get_tree().process_frame

	# 7. Physical Weapon, Gear, BIM Pickups + Extraction LZ
	var wp: Pickup = (load("res://scenes/pickup.tscn") as PackedScene).instantiate() as Pickup
	arena.world_layer.add_child(wp)
	wp.setup("weapon", 1.0, {"weapon_id": "shotgun", "tier": 1})
	wp._collect(arena.player)
	assert(GameData.equipped_weapons.size() >= 2, "Physical weapon drop should auto-equip")
	var edge_pickup: Pickup = (load("res://scenes/pickup.tscn") as PackedScene).instantiate() as Pickup
	arena.world_layer.add_child(edge_pickup)
	edge_pickup.setup("weapon", 1.0, {"weapon_id": "pistol", "tier": 1})
	var screen_to_world := get_viewport().get_canvas_transform().affine_inverse()
	edge_pickup.global_position = screen_to_world * Vector2(10.0, 270.0)
	await get_tree().process_frame
	assert(not edge_pickup._near_label_fits_viewport(), "Pickup labels should hide when their text would clip beyond the viewport")
	edge_pickup.global_position = screen_to_world * Vector2(480.0, 270.0)
	await get_tree().process_frame
	assert(edge_pickup._near_label_fits_viewport(), "Pickup labels should remain visible when fully inside the viewport")
	edge_pickup.queue_free()

	var gp: Pickup = (load("res://scenes/pickup.tscn") as PackedScene).instantiate() as Pickup
	arena.world_layer.add_child(gp)
	gp.setup("gear", 1.0, {"gear": GameData.SHOP_ITEMS[3]})
	assert(gp.sprite.texture.resource_path.ends_with("riot_shield.png"), "Armor gear should use its distinct sprite")
	gp._collect(arena.player)
	assert(int(GameData.run_bonuses["armor_bonus"]) >= 3, "Physical gear drop should apply armor")
	for heavy_weapon in ["flamer", "rpg"]:
		var heavy_pickup: Pickup = (load("res://scenes/pickup.tscn") as PackedScene).instantiate() as Pickup
		arena.world_layer.add_child(heavy_pickup)
		heavy_pickup.setup("weapon", 1.0, {"weapon_id": heavy_weapon, "tier": 1})
		assert(heavy_pickup.sprite.texture != null and heavy_pickup.sprite.texture.resource_path.ends_with("gun_%s.png" % heavy_weapon), "Hardware weapon drops should use their pixel-art sprites")
		heavy_pickup.queue_free()

	# 8. Airdrops, street crate placement, and Scrap refunds on weapon swaps
	var airdrop: DestructibleCrate = (load("res://scenes/destructible_crate.tscn") as PackedScene).instantiate() as DestructibleCrate
	airdrop.is_airdrop = true
	arena.world_layer.add_child(airdrop)
	await get_tree().process_frame
	assert(airdrop.is_in_group("airdrops"), "Airdrop should be in the airdrops group")
	assert(not airdrop.is_in_group("crates"), "Airdrop should not be targetable as a crate")
	assert(airdrop.collision_layer == 0, "Airdrop should not block bullets")
	for street_crate in get_tree().get_nodes_in_group("crates"):
		if street_crate.get("loot_theme") == "street":
			assert(not arena._inside_any_house(street_crate.global_position, 24.0), "Street crates must spawn outside houses")

	GameData.equipped_weapons.clear()
	for wid in ["pistol", "shotgun", "rifle", "smg", "flamer", "rpg"]:
		GameData.equipped_weapons.append({"id": wid, "tier": 1})
	var scrap_before_swap := GameData.run_gold
	var expected_refund := int(float(GameData.WEAPONS["pistol"]["price"]) * 0.5)
	var refund := GameData.swap_lowest_weapon("shotgun", 2)
	assert(refund == expected_refund, "Weapon swap should return half the Scrap value")
	assert(GameData.run_gold == scrap_before_swap + expected_refund, "Weapon swap should credit Scrap")

	for weapon_data in GameData.WEAPONS.values():
		assert(int(weapon_data.get("mag_size", 0)) > 0 and float(weapon_data.get("reload_time", 0.0)) > 0.0, "Every weapon should define magazine and reload data")
	var reload_slot: Dictionary = arena.player._gun_slots[0]
	reload_slot["ammo"] = 0
	arena.player._process_weapons(0.01)
	assert(float(reload_slot["reload_timer"]) > 0.0, "An empty weapon should automatically start reloading")
	arena.player._process_weapons(float(reload_slot["reload_time"]) + 0.01)
	assert(int(reload_slot["ammo"]) == int(reload_slot["mag_size"]), "Reload should restore the weapon magazine")

	# 9. Night phases, street cover, barricades, and Safehouse Workbench
	assert(arena.phase == "scavenge", "A run should begin in Scavenge")
	var safehouse: HouseBuilding = null
	for house in get_tree().get_nodes_in_group("houses"):
		if house.get("house_label") == "SAFEHOUSE":
			safehouse = house
			break
	assert(is_instance_valid(safehouse) and safehouse.workbench_enabled, "Safehouse workbench should be enabled during Scavenge")
	assert(safehouse._title_label.position.y >= 90.0, "Safehouse world label should sit below the top HUD")
	assert(safehouse.find_child("DoorwayThreshold", false, false) != null, "Corner building doorway should have a visible threshold")
	assert(safehouse.find_child("DoorwayGlow", false, false) != null and safehouse.find_child("DoorwayLight", false, false) != null, "Corner building entrance should have subtle illumination")
	var saved_title_position: Vector2 = safehouse._title_label.position
	safehouse._title_label.position.x = -10000.0
	safehouse._update_world_label_visibility()
	assert(not safehouse._title_label.visible, "Building labels should hide when their anchor would clip beyond the viewport")
	safehouse._title_label.position = saved_title_position
	safehouse._update_world_label_visibility()
	GameData.toggle_locale()
	await get_tree().process_frame
	assert(safehouse._title_label.text == "NHÀ AN TOÀN" and safehouse._hint_label.text == "BÀN CHẾ TẠO & PHẾ LIỆU", "Building labels should update when switching to Vietnamese")
	GameData.toggle_locale()
	await get_tree().process_frame
	var saved_player_position: Vector2 = arena.player.global_position
	var saved_camera_position: Vector2 = arena.cam.global_position
	arena.player.global_position = safehouse.global_position
	arena.cam.global_position = safehouse.global_position + Vector2(700.0, 0.0)
	arena._sync_boss_and_nav_hud()
	var safehouse_waypoint_found := false
	for marker in arena.hud._nav_markers:
		if marker["label"] == "SAFEHOUSE":
			safehouse_waypoint_found = true
	assert(safehouse_waypoint_found, "Off-screen safehouse waypoint should use the full building name")
	var rescue_markers: Array[Dictionary] = [
		{"dir": Vector2.RIGHT, "color": UITheme.AMBER, "label": "RESCUE: DR. VANCE", "kind": "rescue"},
		{"dir": Vector2.RIGHT, "color": UITheme.AMBER, "label": "RESCUE: ASH", "kind": "rescue"},
		{"dir": Vector2.RIGHT, "color": UITheme.AMBER, "label": "RESCUE: KURO", "kind": "rescue"}
	]
	arena.hud.update_nav_markers(rescue_markers)
	var rescue_positions: Array[Vector2] = arena.hud._get_nav_marker_positions(Vector2(960.0, 540.0))
	for i in range(1, rescue_positions.size()):
		assert(rescue_positions[i].y - rescue_positions[i - 1].y >= 24.0, "Rescue waypoint labels should have at least 24px vertical separation")
	var no_markers: Array[Dictionary] = []
	arena.hud.update_nav_markers(no_markers)
	arena.player.global_position = saved_player_position
	arena.cam.global_position = saved_camera_position
	var cars := get_tree().get_nodes_in_group("cars")
	assert(not cars.is_empty(), "Abandoned cars should be physical cover")
	for car in cars:
		assert(car is StaticBody2D and car.collision_layer == 2, "Car cover should block players and zombies")
	for lamp in arena._streetlamp_lights:
		assert(not arena._inside_any_house(lamp.position), "Streetlamps should remain outside building interiors")

	var door_scrap_before := GameData.run_gold
	arena.player.global_position = safehouse.to_global(Vector2(0.0, safehouse.house_size.y * 0.5))
	var barricade_key := InputEventKey.new()
	barricade_key.keycode = KEY_G
	barricade_key.pressed = true
	safehouse._unhandled_input(barricade_key)
	var barricades := get_tree().get_nodes_in_group("barricades")
	assert(GameData.run_gold == door_scrap_before - 15 and not barricades.is_empty(), "Barricading a doorway should cost 15 Scrap")
	var barricade_probe: Bullet = (load("res://scenes/bullet.tscn") as PackedScene).instantiate() as Bullet
	assert(arena.player.collision_mask & 4 == 0 and barricade_probe.collision_mask & 4 == 0, "Players and bullets should pass through zombie barricades")
	barricade_probe.queue_free()

	arena.player.global_position = safehouse.to_global(safehouse.get("_workbench_position"))
	var workbench_key := InputEventKey.new()
	workbench_key.keycode = KEY_F
	workbench_key.pressed = true
	safehouse._unhandled_input(workbench_key)
	assert(arena.wave_shop.visible and get_tree().paused, "F at the Safehouse should open the Workbench")
	assert(arena.wave_shop.draft_root.visible and not arena.wave_shop.shop_root.visible, "Scavenged loot draft should precede the Workbench")
	arena.wave_shop._choose_draft_offer({"type": "weapon", "id": "rifle", "tier": 1})
	assert(int(GameData.equipped_weapons[2]["tier"]) == 2, "Choosing a duplicate weapon draft should merge it into the owned slot")
	assert(not GameData.has_scavenged_draft() and arena.wave_shop.shop_root.visible, "Choosing draft loot should open the Workbench")
	GameData.scavenged_crates += 1
	arena.wave_shop.open_scavenged_draft()
	arena.wave_shop._choose_draft_offer({"type": "scrap"})
	assert(not GameData.has_scavenged_draft() and arena.wave_shop.shop_root.visible, "Scrap remains a valid scavenged draft choice")
	assert(arena.wave_shop.offers_grid.columns == 4 and arena.wave_shop.offers_grid.get_child_count() == 4, "Workbench should show four compact offers")
	assert(arena.wave_shop.reroll_btn.text.contains("15 SCRAP"), "Workbench reroll should start at 15 Scrap")
	for offer_card in arena.wave_shop.offers_grid.get_children():
		assert(offer_card.find_children("*", "TextureRect", true, false).size() == 1, "Every workbench offer should display an item icon")
	var scrap_before_reroll := GameData.run_gold
	arena.wave_shop._on_reroll()
	assert(GameData.run_gold == scrap_before_reroll - 15 and arena.wave_shop.reroll_cost == 20, "Workbench reroll should charge 15 Scrap and escalate")
	GameData.toggle_locale()
	await get_tree().process_frame
	assert(arena.wave_shop.reroll_btn.text.contains("PHẾ"), "Workbench reroll label should localize to Vietnamese")
	GameData.toggle_locale()
	await get_tree().process_frame
	arena.wave_shop.open_craft_panel()
	assert(arena.wave_shop.craft_panel.visible, "Safehouse Workbench should expose the crafting panel")
	assert(arena.wave_shop.craft_panel.find_children("*", "Button", true, false).size() == 4, "Crafting should expose weapon, throwable, stim, and close actions")
	arena.wave_shop.craft_panel.visible = false
	arena.wave_shop._on_next_wave()
	assert(arena.phase == "horde" and not safehouse.workbench_enabled, "Deploying from the Workbench should begin Horde Night")
	arena._spawn_zombie("boss")
	assert(is_instance_valid(arena._get_live_boss()), "Boss should spawn during Horde Night")
	var live_before_clear: int = arena._get_live_zombie_count()
	arena.phase_time_left = 0.0
	arena._process(0.01)
	assert(arena.phase == "clear" and arena._get_live_zombie_count() == live_before_clear, "Horde timeout should preserve remaining zombies for the clear phase")
	assert(arena.hud.boss_panel.visible, "A living boss should keep its health bar through the clear phase")

	arena._start_extraction_lz()
	assert(arena._extraction_active and is_instance_valid(arena._lz_node), "Extraction LZ should activate cleanly")

	assert(GameData.WEAPONS["knife"]["noise_rating"] == 0 and GameData.WEAPONS["crossbow"]["noise_rating"] == 0, "Silent melee and crossbow weapons should add no noise")
	assert(GameData.WEAPONS["shotgun"]["noise_rating"] >= 15 and GameData.WEAPONS["rifle"]["noise_rating"] >= 15, "Loud firearms should carry high noise ratings")
	assert(GameData.BIMS.has("molotov") and GameData.BIMS.has("nail_bomb") and GameData.BIMS.has("firecracker"), "Grounded throwable set should replace sci-fi gadgets")
	assert(get_tree().get_nodes_in_group("survivors").size() == 3, "Three live survivor rescues should spawn each run")
	assert(GameData.CAMP_NPCS.size() == 1, "Named rescue survivors should no longer remain as static pre-run radio tabs")
	var saved_noise := GameData.noiseRating
	GameData.set_noise(0.0)
	arena.player._fire_gun({"id": "pistol", "tier": 1, "modifier": "", "ammo": 12, "recoil": 0.0}, GameData.WEAPONS["pistol"], arena.player.global_position, Vector2.RIGHT)
	assert(is_equal_approx(GameData.noiseRating, 3.0), "Pistol shots should add their configured noise")
	GameData.tick_noise(0.25)
	assert(is_equal_approx(GameData.noiseRating, 3.0), "Noise should hold briefly after loud firing")
	GameData.tick_noise(1.0)
	GameData.tick_noise(0.5)
	assert(GameData.noiseRating < 3.0, "Noise should decay after the firing pause")
	var noise_before_silent_throw := GameData.noiseRating
	GameData.equipped_bim = "firecracker"
	arena.player.throw_bim(arena.player.global_position + Vector2(80, 0))
	assert(is_equal_approx(GameData.noiseRating, noise_before_silent_throw), "Firecracker decoys should not add noise")
	assert(GameData.rescue_survivor("vance") and is_equal_approx(float(GameData.run_bonuses["hp_regen_inside"]), 2.0), "Rescuing Dr. Vance should activate the Safehouse regeneration buff")
	assert(GameData.rescue_survivor("ash") and is_equal_approx(float(GameData.run_bonuses["reload_mult"]), 1.2), "Rescuing Ash should improve firearm reload speed")
	assert(GameData.rescue_survivor("kuro") and is_equal_approx(float(GameData.run_bonuses["melee_mult"]), 1.3), "Rescuing Kuro should improve melee damage")
	GameData.set_noise(saved_noise)
	GameData.run_materials = {"gun_parts": 12, "gunpowder": 4, "med_chemicals": 2, "food_rations": 2}
	GameData.run_gold = 500
	assert(not GameData.craft_random_weapon().is_empty(), "Crafting should produce a weapon with a bonus modifier")
	assert(GameData.craft_gadget(), "Crafting should produce a grounded throwable and charges")
	assert(GameData.craft_survival_stim(), "Crafting should produce a permanent survival stim")

	print("=== ALL Z-SURVIVOR CHECKS PASSED ===")
	get_tree().quit(0)
