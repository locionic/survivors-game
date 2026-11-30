class_name Pickup
extends Area2D

## Collectible world item. Combat ammunition and medical supplies remain physical and non-magnetizable.

@export_enum("xp", "gold", "food", "magnet", "weapon", "gear", "bim", "material", "ammo", "bandage", "planks") var kind: String = "xp"
@export var value: float = 10.0
@export var pickup_lock_time: float = 0.0

var weapon_id: String = "pistol"
var weapon_tier: int = 1
var weapon_modifier: String = ""
var gear_item: Dictionary = {}
var bim_id: String = "molotov"
var bim_upgrade: bool = false
var material_id: String = "gun_parts"
var ammo_type: String = "9mm"

var target_player: Node2D = null
var pull_speed: float = 140.0
var _bob: float = 0.0
var _near_lbl: Label = null
var _swap_ready: bool = false

@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")

func _ready() -> void:
	add_to_group("pickups")
	if kind == "xp" or kind == "gold":
		add_to_group("magnetizable")
	body_entered.connect(_on_body_entered)
	_apply_visual()
	_bob = randf() * TAU
	_enforce_pickup_cap()

func setup(p_kind: String, p_val: float = 10.0, extra: Dictionary = {}) -> void:
	kind = p_kind
	value = p_val
	if extra.has("weapon_id"):
		weapon_id = str(extra["weapon_id"])
	if extra.has("tier"):
		weapon_tier = int(extra["tier"])
	if extra.has("modifier"):
		weapon_modifier = str(extra["modifier"])
	if extra.has("gear"):
		gear_item = extra["gear"]
	if extra.has("bim_id"):
		bim_id = str(extra["bim_id"])
	if extra.has("bim_upgrade"):
		bim_upgrade = bool(extra["bim_upgrade"])
	if extra.has("material_id"):
		material_id = str(extra["material_id"])
	if extra.has("ammo_type"):
		ammo_type = str(extra["ammo_type"])
	if kind == "xp" or kind == "gold":
		add_to_group("magnetizable")
	else:
		remove_from_group("magnetizable")
	_apply_visual()
	queue_redraw()

func _apply_visual() -> void:
	if not sprite:
		return
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	match kind:
		"xp":
			sprite.texture = load("res://assets/textures/bio_vial.png")
			sprite.scale = Vector2(0.6, 0.6)
		"gold":
			sprite.texture = load("res://assets/textures/coin.png")
			sprite.scale = Vector2(0.45, 0.45)
		"food":
			var path := "res://assets/textures/food_burger.png" if randf() < 0.6 else "res://assets/textures/medkit_food.png"
			sprite.texture = load(path)
			sprite.scale = Vector2(0.6, 0.6)
		"magnet":
			sprite.texture = load("res://assets/textures/super_magnet.png")
			sprite.scale = Vector2(0.6, 0.6)
		"weapon":
			var wdata: Dictionary = GameData.WEAPONS.get(weapon_id, GameData.WEAPONS["pistol"])
			var weapon_texture: String = str(wdata.get("texture", "res://assets/textures/gun_pistol.png"))
			sprite.texture = load(weapon_texture) if ResourceLoader.exists(weapon_texture) else load("res://assets/textures/gun_pistol.png")
			sprite.scale = Vector2(0.6, 0.6)
		"material":
			sprite.texture = load("res://assets/textures/tactical_gun.png")
			sprite.scale = Vector2(0.5, 0.5)
		"gear":
			var texture_path := "medkit_food.png"
			match gear_item.get("stat", ""):
				"armor":
					texture_path = "riot_shield.png"
				"hp":
					texture_path = "medkit_food.png"
				"lifesteal":
					texture_path = "bio_vial.png"
				"magnet":
					texture_path = "super_magnet.png"
				"damage", "fire_rate", "crit":
					texture_path = "tactical_gun.png"
				"speed":
					texture_path = "food_burger.png"
			sprite.texture = load("res://assets/textures/" + texture_path)
			sprite.scale = Vector2(0.55, 0.55)
		"bim":
			var throwable_texture := "molotov.png" if bim_id == "molotov" else "frag_grenade.png"
			sprite.texture = load("res://assets/textures/" + throwable_texture)
			sprite.scale = Vector2(0.6, 0.6)
		"ammo":
			sprite.texture = load("res://assets/textures/tactical_gun.png")
			sprite.scale = Vector2(0.5, 0.5)
		"bandage":
			sprite.texture = load("res://assets/textures/medkit_food.png")
			sprite.scale = Vector2(0.5, 0.5)
		"planks":
			sprite.texture = load("res://assets/textures/wood_floor.png")
			sprite.scale = Vector2(0.42, 0.42)

func _draw() -> void:
	if kind == "weapon" or kind == "gear" or kind == "bim" or kind == "material" or kind == "ammo" or kind == "bandage" or kind == "planks":
		var col := UITheme.CYAN
		if kind == "weapon":
			col = UITheme.TIER_COLORS[clampi(weapon_tier - 1, 0, 3)]
		elif kind == "bim":
			col = UITheme.CRIMSON
		draw_circle(Vector2(0, 6), 16.0, Color(col.r, col.g, col.b, 0.18))
		draw_arc(Vector2(0, 6), 16.0, 0.0, TAU, 20, Color(col.r, col.g, col.b, 0.65), 1.8)
		draw_rect(Rect2(-5, -48, 10, 52), Color(col.r, col.g, col.b, 0.16))

func start_pull(p: Node2D) -> void:
	if kind == "xp" or kind == "gold":
		target_player = p

func _enforce_pickup_cap() -> void:
	var pickups := get_tree().get_nodes_in_group("pickups")
	if pickups.size() <= 40:
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var nearest_currency: Pickup
	var nearest_distance := INF
	for node in pickups:
		if node == self or not node is Pickup:
			continue
		var candidate := node as Pickup
		if candidate.kind != "gold" and candidate.kind != "xp":
			continue
		var distance := global_position.distance_squared_to(candidate.global_position)
		if distance < nearest_distance:
			nearest_currency = candidate
			nearest_distance = distance
	if is_instance_valid(nearest_currency) and is_instance_valid(player):
		nearest_currency.remove_from_group("pickups")
		nearest_currency.remove_from_group("magnetizable")
		nearest_currency._collect(player)
	elif kind == "gold" or kind == "xp":
		if is_instance_valid(player):
			remove_from_group("pickups")
			remove_from_group("magnetizable")
			_collect(player)
		else:
			queue_free()
	else:
		queue_free()

func _process(delta: float) -> void:
	pickup_lock_time = maxf(0.0, pickup_lock_time - delta)
	_bob += delta * 5.0
	if is_instance_valid(target_player):
		pull_speed += 1100.0 * delta
		global_position = global_position.move_toward(target_player.global_position, pull_speed * delta)
		if global_position.distance_to(target_player.global_position) < 20.0:
			_collect(target_player)
	elif sprite:
		sprite.position.y = sin(_bob) * 3.0

	if kind == "weapon" or kind == "gear" or kind == "bim" or kind == "material" or kind == "ammo" or kind == "bandage" or kind == "planks":
		var pl: Node2D = get_tree().get_first_node_in_group("player") as Node2D
		var near: bool = is_instance_valid(pl) and pl.global_position.distance_to(global_position) < 95.0
		_update_near_label(near and _is_closest_label_pickup(pl, 95.0) and _near_label_fits_viewport())
		_swap_ready = (
			kind == "weapon"
			and is_instance_valid(pl)
			and pl.global_position.distance_to(global_position) < 42.0
			and GameData.loot_weapon_would_full(weapon_id, weapon_tier)
		)

func _is_closest_label_pickup(player: Node2D, max_distance: float) -> bool:
	var distance := player.global_position.distance_to(global_position)
	if distance > max_distance:
		return false
	for candidate in get_tree().get_nodes_in_group("pickups"):
		if candidate == self or not candidate is Pickup:
			continue
		var other := candidate as Pickup
		if other.kind != "weapon" and other.kind != "gear" and other.kind != "bim" and other.kind != "material" and other.kind != "ammo" and other.kind != "bandage" and other.kind != "planks":
			continue
		var other_distance := player.global_position.distance_to(other.global_position)
		if other_distance < distance or (is_equal_approx(other_distance, distance) and other.get_instance_id() < get_instance_id()):
			return false
	return true

func _near_label_fits_viewport() -> bool:
	var label_position := get_global_transform_with_canvas().origin + Vector2(-75.0, -46.0)
	var label_rect := Rect2(label_position, Vector2(150.0, 20.0))
	return get_viewport().get_visible_rect().encloses(label_rect)

func _update_near_label(show: bool) -> void:
	if not show:
		if _near_lbl:
			_near_lbl.visible = false
		return
	if not _near_lbl:
		_near_lbl = Label.new()
		_near_lbl.position = Vector2(-75, -46)
		_near_lbl.size = Vector2(150, 20)
		_near_lbl.custom_minimum_size = _near_lbl.size
		_near_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_near_lbl.add_theme_font_size_override("font_size", 11)
		_near_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
		_near_lbl.add_theme_constant_override("outline_size", 3)
		_near_lbl.z_index = 20
		add_child(_near_lbl)
	_near_lbl.visible = true
	if kind == "weapon":
		var wdata: Dictionary = GameData.WEAPONS.get(weapon_id, GameData.WEAPONS["pistol"])
		var wname := GameData.t(wdata["name_en"], wdata["name_vi"])
		if GameData.equipped_weapons.size() >= GameData.MAX_WEAPON_SLOTS and GameData.loot_weapon_would_full(weapon_id, weapon_tier):
			_near_lbl.text = "[F] SWAP %s T%d" % [wname, weapon_tier]
			_near_lbl.add_theme_color_override("font_color", UITheme.AMBER)
		else:
			_near_lbl.text = "%s T%d" % [wname, weapon_tier]
			_near_lbl.add_theme_color_override("font_color", UITheme.TIER_COLORS[clampi(weapon_tier - 1, 0, 3)])
	elif kind == "gear":
		_near_lbl.text = GameData.t(gear_item.get("name_en", "GEAR"), gear_item.get("name_vi", "TRANG BỊ"))
		_near_lbl.add_theme_color_override("font_color", UITheme.CYAN)
	elif kind == "bim":
		var bdata: Dictionary = GameData.BIMS.get(bim_id, GameData.BIMS["molotov"])
		_near_lbl.text = GameData.t(bdata["name_en"], bdata["name_vi"])
		_near_lbl.add_theme_color_override("font_color", UITheme.CRIMSON)
	elif kind == "material":
		_near_lbl.text = _material_name(material_id)
		_near_lbl.add_theme_color_override("font_color", UITheme.GREEN)
	elif kind == "ammo":
		_near_lbl.text = GameData.t("%s AMMO x%d" % [ammo_type.to_upper(), int(value)], "ĐẠN %s x%d" % [ammo_type.to_upper(), int(value)])
		_near_lbl.add_theme_color_override("font_color", UITheme.AMBER)
	elif kind == "bandage":
		_near_lbl.text = GameData.t("BANDAGE", "BĂNG GẠC")
		_near_lbl.add_theme_color_override("font_color", UITheme.GREEN)
	elif kind == "planks":
		_near_lbl.text = GameData.t("WOOD PLANKS x%d" % int(value), "VÁN GỖ x%d" % int(value))
		_near_lbl.add_theme_color_override("font_color", UITheme.AMBER)

func _material_name(id: String) -> String:
	var names := {
		"gun_parts": ["GUN PARTS", "LINH KIỆN SÚNG"],
		"gunpowder": ["GUNPOWDER", "THUỐC SÚNG"],
		"med_chemicals": ["MED CHEMICALS", "HÓA CHẤT Y TẾ"],
		"food_rations": ["FOOD RATIONS", "KHẨU PHẦN ĂN"]
	}
	var localized: Array = names.get(id, ["MATERIAL", "VẬT LIỆU"])
	return GameData.t(str(localized[0]), str(localized[1]))

func _unhandled_input(event: InputEvent) -> void:
	if _swap_ready and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F:
		get_viewport().set_input_as_handled()
		var refund := GameData.swap_lowest_weapon(weapon_id, weapon_tier)
		if refund >= 0:
			SoundFX.play("shop_buy", 0.08, -2.0)
			var wdata: Dictionary = GameData.WEAPONS.get(weapon_id, GameData.WEAPONS["pistol"])
			FloatingText.spawn(global_position, "SWAPPED: %s T%d" % [GameData.t(wdata["name_en"], wdata["name_vi"]), weapon_tier], UITheme.AMBER, 15)
			FloatingText.spawn(global_position + Vector2(0, -18), "+%d SCRAP" % refund, UITheme.AMBER, 13)
			queue_free()

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_collect(body)

func _collect(player: Node2D) -> void:
	if pickup_lock_time > 0.0:
		return
	match kind:
		"xp":
			SoundFX.play("gem", 0.12, -8.0)
			if player.has_method("gain_xp"):
				player.gain_xp(value)
		"gold":
			SoundFX.play("coin", 0.10, -6.0)
			GameData.add_gold(int(value))
			FloatingText.spawn(global_position, "+%d SCRAP" % int(value), UITheme.AMBER, 13)
		"food":
			SoundFX.play("powerup", 0.05, -2.0)
			var heal_val := value + (10.0 if GameData.quest_claimed.get("maya", false) else 0.0)
			if player.has_method("heal"):
				player.heal(heal_val)
			if player.has_method("restore_stamina"):
				player.restore_stamina(30.0)
			FloatingText.spawn(global_position, "+%d HP" % int(heal_val), UITheme.GREEN, 16)
		"magnet":
			SoundFX.play("powerup", 0.05, -2.0)
			for p in get_tree().get_nodes_in_group("magnetizable"):
				if is_instance_valid(p) and p.has_method("start_pull"):
					p.start_pull(player)
			FloatingText.spawn(global_position, "MAGNET!", UITheme.CYAN, 15)
		"weapon":
			var res := GameData.loot_weapon(weapon_id, weapon_tier, weapon_modifier)
			var wdata: Dictionary = GameData.WEAPONS.get(weapon_id, GameData.WEAPONS["pistol"])
			var wname := GameData.t(wdata["name_en"], wdata["name_vi"])
			if res == 1:
				SoundFX.play("shop_buy", 0.08, -2.0)
				FloatingText.spawn(global_position, "+ %s T%d" % [wname, weapon_tier], UITheme.AMBER, 16)
				queue_free()
			elif res == 2:
				SoundFX.play("level_up", 0.05, -1.0)
				FloatingText.spawn(global_position, "MERGED %s T%d!" % [wname, weapon_tier + 1], UITheme.CYAN, 17)
				queue_free()
			return
		"gear":
			if not gear_item.is_empty():
				GameData.apply_gear_item(gear_item)
				SoundFX.play("powerup", 0.08, -2.0)
				FloatingText.spawn(global_position, GameData.t(gear_item.get("name_en", "GEAR"), gear_item.get("name_vi", "TRANG BỊ")), UITheme.CYAN, 15)
		"bim":
			if bim_upgrade:
				GameData.equipped_bim = bim_id
				GameData.bim_max_charges += 1
				GameData.bim_charges = GameData.bim_max_charges
			else:
				GameData.bim_charges = mini(GameData.bim_max_charges, GameData.bim_charges + 1)
			GameData.emit_signal("bim_updated", GameData.equipped_bim, GameData.bim_charges, GameData.bim_max_charges)
			SoundFX.play("powerup", 0.08, -2.0)
			FloatingText.spawn(global_position, GameData.t("+1 THROWABLE", "+1 VẬT NÉM"), UITheme.CRIMSON, 15)
		"material":
			GameData.add_craft_material(material_id, maxi(1, int(value)))
			FloatingText.spawn(global_position, "+%d %s" % [maxi(1, int(value)), _material_name(material_id)], UITheme.GREEN, 14)
		"ammo":
			GameData.add_ammo(ammo_type, int(value))
			FloatingText.spawn(global_position, GameData.t("+%d %s AMMO" % [int(value), ammo_type.to_upper()], "+%d ĐẠN %s" % [int(value), ammo_type.to_upper()]), UITheme.AMBER, 14)
		"bandage":
			GameData.add_bandages(maxi(1, int(value)))
			FloatingText.spawn(global_position, GameData.t("+%d BANDAGE" % maxi(1, int(value)), "+%d BĂNG GẠC" % maxi(1, int(value))), UITheme.GREEN, 14)
		"planks":
			GameData.add_wood_planks(maxi(1, int(value)))
			FloatingText.spawn(global_position, GameData.t("+%d WOOD PLANKS" % maxi(1, int(value)), "+%d VÁN GỖ" % maxi(1, int(value))), UITheme.AMBER, 14)
	queue_free()
