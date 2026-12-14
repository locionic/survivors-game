class_name DestructibleCrate
extends StaticBody2D

## Destructible supply crate, explosive hazard barrel, or proximity-cracked Military Airdrop.
## Supports themed building loot: "police", "clinic", "diner", "hardware", "safehouse", "airdrop", "street".

@export var is_barrel: bool = false
@export var is_airdrop: bool = false
@export var is_flare_airdrop: bool = false
@export var loot_theme: String = "street"
var hp: float = 16.0
var is_broken: bool = false
var _crack_progress: float = 0.0
var _last_drawn_crack: float = -1.0
var _flare_light: PointLight2D = null
const CRACK_TIME: float = 1.2

const PICKUP_SCENE: PackedScene = preload("res://scenes/pickup.tscn")
@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")

func _ready() -> void:
	add_child(UITheme.make_ground_shadow(Vector2(17.0, 8.0) if not is_barrel else Vector2(13.0, 7.0), 7.0, 0.3))
	if is_airdrop:
		add_to_group("airdrops")
		loot_theme = "airdrop"
		collision_layer = 0
	else:
		add_to_group("crates")
	if sprite:
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if is_airdrop and ResourceLoader.exists("res://assets/textures/airdrop_crate.png"):
			sprite.texture = UITheme.load_lit_texture("res://assets/textures/airdrop_crate.png")
			sprite.scale = Vector2(0.75, 0.75)
		elif is_barrel and ResourceLoader.exists("res://assets/textures/explosive_barrel.png"):
			sprite.texture = UITheme.load_lit_texture("res://assets/textures/explosive_barrel.png")
			sprite.scale = Vector2(0.65, 0.65)
		elif ResourceLoader.exists("res://assets/textures/loot_crate.png"):
			sprite.texture = UITheme.load_lit_texture("res://assets/textures/loot_crate.png")
			sprite.scale = Vector2(0.65, 0.65)
	if is_barrel:
		add_to_group("explosive_barrels")
	if is_flare_airdrop:
		_attach_flare_beacon()

func _attach_flare_beacon() -> void:
	var flare_light: PointLight2D = PointLight2D.new()
	flare_light.name = "FlareBeaconLight"
	flare_light.color = Color("#FB7185")
	flare_light.energy = 0.85
	flare_light.height = 36.0
	flare_light.texture = UITheme.radial_light_texture()
	flare_light.texture_scale = 2.8
	add_child(flare_light)
	_flare_light = flare_light
	var tw: Tween = flare_light.create_tween().set_loops()
	tw.tween_property(flare_light, "energy", 0.45, 0.35).set_trans(Tween.TRANS_SINE)
	tw.tween_property(flare_light, "energy", 0.95, 0.35).set_trans(Tween.TRANS_SINE)

	var sparks := CPUParticles2D.new()
	sparks.amount = 14
	sparks.lifetime = 0.9
	sparks.direction = Vector2(0, -1)
	sparks.spread = 28.0
	sparks.initial_velocity_min = 24.0
	sparks.initial_velocity_max = 58.0
	sparks.gravity = Vector2(0, -12)
	sparks.scale_amount_min = 2.5
	sparks.scale_amount_max = 4.5
	sparks.color = Color("#FB7185")
	add_child(sparks)

func _process(delta: float) -> void:
	if not is_airdrop or is_broken:
		return
	var pl: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if is_instance_valid(_flare_light):
		var flare_on: bool = is_visible_in_tree() and is_instance_valid(pl) and pl.global_position.distance_squared_to(global_position) <= 600.0 * 600.0
		_flare_light.enabled = flare_on
	var eff_crack_time: float = CRACK_TIME * (0.5 if GameData.has_perk("airdrop_beacon") else 1.0)
	if is_instance_valid(pl) and pl.global_position.distance_to(global_position) <= 78.0:
		_crack_progress = minf(eff_crack_time, _crack_progress + delta)
		if _crack_progress >= eff_crack_time:
			SoundFX.play("powerup", 0.08, 0.0)
			_shatter()
			return
	else:
		_crack_progress = maxf(0.0, _crack_progress - delta * 0.5)
	if not is_equal_approx(_crack_progress, _last_drawn_crack):
		_last_drawn_crack = _crack_progress
		queue_redraw()

func _draw() -> void:
	if not is_airdrop or is_broken:
		return
	draw_circle(Vector2.ZERO, 76.0, Color(0.13, 0.77, 0.37, 0.10))
	draw_arc(Vector2.ZERO, 76.0, 0.0, TAU, 28, Color(0.13, 0.77, 0.37, 0.55), 2.0)
	if _crack_progress > 0.01:
		var eff_crack_time: float = CRACK_TIME * (0.5 if GameData.has_perk("airdrop_beacon") else 1.0)
		var pct: float = clampf(_crack_progress / maxf(0.01, eff_crack_time), 0.0, 1.0)
		draw_arc(Vector2.ZERO, 44.0, -PI * 0.5, -PI * 0.5 + TAU * pct, 28, Color("#FACC15"), 5.0)

func take_damage(amount: float) -> void:
	if is_broken or is_airdrop:
		return
	hp -= amount
	if sprite:
		sprite.modulate = Color(2.0, 2.0, 2.0)
		var tw := create_tween()
		tw.tween_property(sprite, "modulate", Color.WHITE, 0.08)
	if hp <= 0.0:
		_shatter()

func _shatter() -> void:
	if is_broken:
		return
	is_broken = true
	GameData.total_crates_broken += 1
	if not is_barrel:
		GameData.scavenged_crates += 1
	if is_barrel:
		_explode_barrel()
	else:
		SoundFX.play("hit", 0.15, -5.0)
		_drop_loot()
	if is_airdrop:
		if GameData.has_method("record_airdrop_opened"):
			GameData.call("record_airdrop_opened")
		if GameData.has_perk("airdrop_beacon"):
			GameData.add_gold(20)
			var beacon_mats: Array[String] = ["gun_parts", "gunpowder", "med_chemicals", "food_rations"]
			var b_mat: String = beacon_mats[randi() % beacon_mats.size()]
			_spawn_pickup("material", 1.0, {"material_id": b_mat}, Vector2(randf_range(-18.0, 18.0), randf_range(-14.0, 14.0)))
			if get_tree():
				for z in get_tree().get_nodes_in_group("zombies"):
					if is_instance_valid(z) and not bool(z.get("is_dead")) and not bool(z.get("is_boss")) and z is Node2D and (z as Node2D).global_position.distance_to(global_position) <= 180.0:
						if z.has_method("apply_knockdown"):
							z.apply_knockdown(global_position, 2.0)
			FloatingText.spawn(global_position + Vector2(0.0, -34.0), GameData.t("BEACON PULSE! +20 SCRAP", "XUNG TIẾP TẾ! +20 PHẾ"), Color("#22D3EE"), 14)
	if GameData.has_perk("scavenger_surge"):
		var pl: Node = get_tree().get_first_node_in_group("player") if get_tree() else null
		if is_instance_valid(pl) and pl.has_method("trigger_salvage_surge"):
			pl.call("trigger_salvage_surge", 3.0)
		if randf() < 0.25:
			var bonus_mats: Array[String] = ["gun_parts", "gunpowder", "med_chemicals", "food_rations"]
			var mat_id: String = bonus_mats[randi() % bonus_mats.size()]
			_spawn_pickup("material", 1.0, {"material_id": mat_id}, Vector2(randf_range(-16.0, 16.0), randf_range(-14.0, 14.0)))
	queue_free()

func _explode_barrel() -> void:
	SoundFX.play("explosion", 0.10, -1.0)
	var arena := get_tree().current_scene
	if arena and arena.has_method("emit_noise"):
		arena.emit_noise(global_position, 920.0, 4)
	if arena and arena.has_method("add_screen_shake"):
		arena.add_screen_shake(14.0)
	var kills_before := GameData.run_kills
	var fx := CPUParticles2D.new()
	fx.emitting = true
	fx.one_shot = true
	fx.explosiveness = 1.0
	fx.amount = 24
	fx.lifetime = 0.45
	fx.spread = 180.0
	fx.initial_velocity_min = 70.0
	fx.initial_velocity_max = 180.0
	fx.scale_amount_min = 4.0
	fx.scale_amount_max = 9.0
	fx.color = Color("#EF4444")
	fx.global_position = global_position
	if get_tree() and get_tree().current_scene:
		get_tree().current_scene.add_child(fx)
		get_tree().create_timer(0.55).timeout.connect(fx.queue_free)

	for z in get_tree().get_nodes_in_group("zombies"):
		if is_instance_valid(z) and z.global_position.distance_to(global_position) <= 200.0:
			if z.has_method("take_damage"):
				z.take_damage(160.0, global_position, true, 200.0, 1, true)
			if GameData.has_perk("acid_flask") and is_instance_valid(z) and not bool(z.get("is_dead")) and z.has_method("apply_corrosive"):
				z.apply_corrosive(4.0, 7.0)
	for c in get_tree().get_nodes_in_group("crates"):
		if is_instance_valid(c) and c != self and c.global_position.distance_to(global_position) <= 170.0:
			if c.has_method("take_damage"):
				c.take_damage(30.0)
	for car in get_tree().get_nodes_in_group("cars"):
		if is_instance_valid(car) and car.global_position.distance_to(global_position) <= 170.0 and car.has_method("take_damage"):
			car.take_damage(140.0, global_position)
	if GameData.has_perk("chain_barrel") and arena and arena.has_method("spawn_napalm_pools"):
		arena.spawn_napalm_pools(global_position, 3, 4.5)
	if GameData.run_kills - kills_before >= 2 and arena and arena.has_method("trigger_hitstop"):
		arena.trigger_hitstop()

func _spawn_pickup(p_kind: String, p_val: float, extra: Dictionary = {}, offset: Vector2 = Vector2.ZERO) -> void:
	var scene := get_tree().current_scene
	if not scene:
		return
	var p: Pickup = PICKUP_SCENE.instantiate() as Pickup
	p.setup(p_kind, p_val, extra)
	p.global_position = global_position + offset
	scene.call_deferred("add_child", p)

func _drop_loot() -> void:
	match loot_theme:
		"police":
			var guns := ["shotgun", "rifle", "smg"]
			_spawn_pickup("weapon", 1.0, {"weapon_id": guns[randi() % guns.size()], "tier": 1}, Vector2(-12, 0))
			_spawn_pickup("material", 1.0, {"material_id": "gun_parts"}, Vector2(randf_range(-22, 22), randf_range(-12, 12)))
			if randf() < 0.65:
				_spawn_pickup("gear", 1.0, {"gear": GameData.SHOP_ITEMS[1 if randf() < 0.5 else 3]}, Vector2(14, 6))
		"clinic":
			_spawn_pickup("food", 35.0, {}, Vector2(-10, 0))
			_spawn_pickup("material", 1.0, {"material_id": "med_chemicals"}, Vector2(randf_range(-22, 22), randf_range(-12, 12)))
			if randf() < 0.65:
				_spawn_pickup("antibiotics", 1.0, {}, Vector2(12, 4))
			elif randf() < 0.6:
				_spawn_pickup("gear", 1.0, {"gear": GameData.SHOP_ITEMS[6 if randf() < 0.5 else 0]}, Vector2(12, 4))
		"hardware":
			var heavy: Array[String] = ["shotgun", "rifle", "crossbow"]
			_spawn_pickup("material", 1.0, {"material_id": "gun_parts"}, Vector2(randf_range(-24, 24), randf_range(-18, 18)))
			_spawn_pickup("material", 1.0, {"material_id": "gunpowder"}, Vector2(randf_range(-24, 24), randf_range(-18, 18)))
			var hw_bims: Array[String] = ["molotov", "nail_bomb", "firecracker", "cryo_grenade", "emp_mine"]
			var hw_bim_id: String = "emp_mine" if (GameData.selected_district == "industrial_yard" and randf() < 0.45) else hw_bims[randi() % hw_bims.size()]
			_spawn_pickup("bim", 1.0, {"bim_id": hw_bim_id, "bim_upgrade": randf() < 0.35}, Vector2(-20, 0))
			if randf() < 0.55:
				_spawn_pickup("weapon", 1.0, {"weapon_id": heavy[randi() % heavy.size()], "tier": 1}, Vector2(24, 0))
		"power":
			_spawn_pickup("material", 1.0, {"material_id": "gun_parts"}, Vector2(randf_range(-22.0, 22.0), randf_range(-12.0, 12.0)))
			var power_mine_chance: float = 0.55 if GameData.selected_district == "industrial_yard" else 0.35
			if randf() < power_mine_chance:
				_spawn_pickup("bim", 1.0, {"bim_id": "emp_mine", "bim_upgrade": randf() < 0.40}, Vector2(-18.0, 4.0))
			else:
				_spawn_pickup("ammo", 5.0, {"ammo_type": "shells" if randf() < 0.5 else "rifle"}, Vector2(-18.0, 4.0))
			for _i in range(2):
				_spawn_pickup("gold", 8.0, {}, Vector2(randf_range(-16.0, 16.0), randf_range(-14.0, 14.0)))
		"cryo", "lab":
			_spawn_pickup("material", 1.0, {"material_id": "med_chemicals"}, Vector2(randf_range(-22.0, 22.0), randf_range(-12.0, 12.0)))
			if randf() < 0.55:
				_spawn_pickup("antibiotics", 1.0, {}, Vector2(14.0, 4.0))
			if randf() < 0.50:
				_spawn_pickup("bim", 1.0, {"bim_id": "cryo_grenade", "bim_upgrade": randf() < 0.35}, Vector2(-18.0, 4.0))
			else:
				var lab_ammo: String = "heavy" if randf() < 0.40 else "bolts"
				var lab_amt: float = 2.0 if lab_ammo == "heavy" else 4.0
				_spawn_pickup("ammo", lab_amt, {"ammo_type": lab_ammo}, Vector2(-18.0, 4.0))
		"diner":
			_spawn_pickup("food", 35.0, {}, Vector2(-10, 0))
			_spawn_pickup("material", 1.0, {"material_id": "food_rations"}, Vector2(randf_range(-22, 22), randf_range(-12, 12)))
			if randf() < 0.6:
				_spawn_pickup("gear", 1.0, {"gear": GameData.SHOP_ITEMS[4]}, Vector2(12, 6))
		"safehouse":
			_spawn_pickup("food", 30.0, {}, Vector2(-12, 0))
			if randf() < 0.5:
				_spawn_pickup("material", 1.0, {"material_id": "gun_parts"})
			for _i in range(3):
				_spawn_pickup("gold", 8.0, {}, Vector2(randf_range(-16, 16), randf_range(-16, 16)))
		"airdrop":
			if is_flare_airdrop:
				for _i in range(4):
					_spawn_pickup("gold", 10.0, {}, Vector2(randf_range(-20, 20), randf_range(-16, 16)))
				_spawn_pickup("ammo", 6.0, {"ammo_type": "shells" if randf() < 0.5 else "bolts"}, Vector2(18, -8))
				var wildcards := GameData.get_airdrop_wildcard_ids()
				if not wildcards.is_empty() and randf() < 0.70:
					_spawn_pickup("weapon", 1.0, {"weapon_id": wildcards[randi() % wildcards.size()], "tier": 2}, Vector2(-16, 0))
				else:
					var all_guns := GameData.WEAPONS.keys()
					_spawn_pickup("weapon", 1.0, {"weapon_id": all_guns[randi() % all_guns.size()], "tier": 2}, Vector2(-16, 0))
			else:
				var all_guns := GameData.WEAPONS.keys()
				_spawn_pickup("weapon", 1.0, {"weapon_id": all_guns[randi() % all_guns.size()], "tier": 2}, Vector2(-14, 0))
				_spawn_pickup("gear", 1.0, {"gear": GameData.SHOP_ITEMS[randi() % GameData.SHOP_ITEMS.size()]}, Vector2(16, 4))
				var ad_bims: Array[String] = ["molotov", "nail_bomb", "firecracker", "cryo_grenade", "emp_mine"]
				_spawn_pickup("bim", 1.0, {"bim_id": ad_bims[randi() % ad_bims.size()], "bim_upgrade": true}, Vector2(0, 16))
		_:
			var roll := randf()
			if roll < 0.42:
				_spawn_pickup("food", 30.0)
			elif roll < 0.72:
				for _i in range(3):
					_spawn_pickup("gold", 6.0, {}, Vector2(randf_range(-16, 16), randf_range(-16, 16)))
			elif roll < 0.78:
				var wkeys := GameData.get_shop_weapon_ids()
				_spawn_pickup("weapon", 1.0, {"weapon_id": wkeys[randi() % wkeys.size()], "tier": 1})
			elif roll < 0.83:
				_spawn_pickup("material", 1.0, {"material_id": ["gun_parts", "gunpowder", "med_chemicals", "food_rations"][randi() % 4]})
			elif roll < 0.88:
				_spawn_pickup("bim", 1.0, {"bim_id": GameData.equipped_bim, "bim_upgrade": false})
			else:
				_spawn_pickup("planks", 1.0, {}, Vector2(randf_range(-12, 12), randf_range(-10, 10)))
