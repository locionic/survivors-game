extends Node

func _ready() -> void:
	print("=== Z-SURVIVOR VERIFICATION START ===")
	var main_scene := load("res://scenes/main.tscn") as PackedScene
	assert(main_scene != null, "Failed to load main.tscn")
	var arena := main_scene.instantiate()
	add_child(arena)
	await get_tree().process_frame

	# 1. Localization check (Global EN default + VI toggle)
	assert(GameData.locale == "en", "Default locale must be en")
	assert(GameData.t("GOLD: 100", "VÀNG: 100") == "GOLD: 100", "EN translation failed")
	GameData.toggle_locale()
	assert(GameData.locale == "vi", "VI toggle failed")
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

	# 3. Shop Buy, Merge, Sell, and Item Buy
	GameData.run_gold = 500
	var starter_id: String = GameData.equipped_weapons[0]["id"]
	assert(GameData.buy_weapon(starter_id, 30), "Should buy 2nd matching gun")
	assert(GameData.equipped_weapons.size() == 2, "Should have 2 guns")
	assert(GameData.can_merge_weapon(starter_id, 1), "Should be able to merge two T1 guns")
	assert(GameData.merge_weapons(starter_id, 1), "Merge should succeed")
	assert(GameData.equipped_weapons.size() == 1 and int(GameData.equipped_weapons[0]["tier"]) == 2, "Merged gun should be T2")
	assert(GameData.buy_weapon("rpg", 65), "Should buy RPG")
	assert(GameData.equipped_weapons.size() == 2, "Should have 2 guns after RPG")
	assert(GameData.sell_weapon(1) > 0, "Selling RPG should return gold")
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

	var gp: Pickup = (load("res://scenes/pickup.tscn") as PackedScene).instantiate() as Pickup
	arena.world_layer.add_child(gp)
	gp.setup("gear", 1.0, {"gear": GameData.SHOP_ITEMS[3]})
	assert(gp.sprite.texture.resource_path.ends_with("riot_shield.png"), "Armor gear should use its distinct sprite")
	gp._collect(arena.player)
	assert(int(GameData.run_bonuses["armor_bonus"]) >= 3, "Physical gear drop should apply armor")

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

	arena._start_extraction_lz()
	assert(arena._extraction_active and is_instance_valid(arena._lz_node), "Extraction LZ should activate cleanly")

	print("=== ALL Z-SURVIVOR CHECKS PASSED ===")
	get_tree().quit(0)
