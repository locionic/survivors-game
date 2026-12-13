class_name SearchableContainer
extends Node2D

const SEARCH_TIME := 1.2

var loot_theme: String = "street"
var display_name: String = "SUPPLY CACHE"
var linked_vehicle: Node = null
var _progress := 0.0
var _searched := false
var _prompt: WorldInteractionPrompt
var _sprite: Sprite2D = null
var _fallback_lid: ColorRect = null

func setup(theme: String, name: String, vehicle: Node = null) -> void:
	loot_theme = theme
	display_name = name
	linked_vehicle = vehicle

func _ready() -> void:
	add_to_group("searchable_containers")
	z_index = 2
	_build_visual()
	queue_redraw()

func _sprite_key() -> String:
	match loot_theme:
		"police", "police_car":
			return "police"
		"clinic", "ambulance", "cryo":
			return "clinic"
		"diner":
			return "diner"
		"lab":
			return "police"
		"hardware", "warehouse", "power":
			return "hardware"
		_:
			return "street"

func _build_visual() -> void:
	var shadow := UITheme.make_ground_shadow(Vector2(17.0, 6.0), 11.0, 0.36)
	shadow.z_index = -1
	add_child(shadow)

	var closed_path := "res://assets/textures/env/container_%s_closed.png" % _sprite_key()
	if ResourceLoader.exists(closed_path):
		_sprite = Sprite2D.new()
		_sprite.name = "ContainerSprite"
		_sprite.texture = UITheme.load_lit_texture(closed_path)
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sprite.z_index = 1
		add_child(_sprite)
	else:
		var base := ColorRect.new()
		base.position = Vector2(-14, -10)
		base.size = Vector2(28, 20)
		base.color = _theme_color()
		base.z_index = 0
		add_child(base)

		_fallback_lid = ColorRect.new()
		_fallback_lid.position = Vector2(-16, -13)
		_fallback_lid.size = Vector2(32, 6)
		_fallback_lid.color = _theme_color().lightened(0.28)
		_fallback_lid.z_index = 1
		add_child(_fallback_lid)

		var latch := ColorRect.new()
		latch.position = Vector2(-2, -3)
		latch.size = Vector2(4, 7)
		latch.color = Color("#CBD5E1")
		latch.z_index = 2
		add_child(latch)

	var ik_init: String = GameData.prompt_key("interact")
	_prompt = WorldInteractionPrompt.new()
	_prompt.position = Vector2(0, -44)
	_prompt.configure(GameData.t("[%s] SEARCH %s" % [ik_init, display_name], "[%s] LỤC SOÁT %s" % [ik_init, _localized_name()]), 230.0)
	_prompt.visible = false
	add_child(_prompt)

func _apply_searched_visual() -> void:
	var open_path := "res://assets/textures/env/container_%s_open.png" % _sprite_key()
	if is_instance_valid(_sprite):
		if ResourceLoader.exists(open_path):
			_sprite.texture = UITheme.load_lit_texture(open_path)
		_sprite.modulate = Color(0.74, 0.76, 0.80, 0.92)
	elif is_instance_valid(_fallback_lid):
		_fallback_lid.position.y -= 5.0
		modulate = Color(0.72, 0.74, 0.78, 0.90)

func _theme_color() -> Color:
	match loot_theme:
		"police", "police_car":
			return Color("#475569")
		"clinic", "ambulance", "cryo":
			return Color("#4B7663")
		"diner":
			return Color("#8A533C")
		"lab":
			return Color("#22D3EE")
		"hardware":
			return Color("#59616B")
		"car":
			return Color("#45515F")
		_:
			return Color("#8A6844")

func _process(delta: float) -> void:
	if _searched:
		return
	var player := get_tree().get_first_node_in_group("player") as Player
	if not is_instance_valid(player):
		_prompt.visible = false
		return
	var nearest: SearchableContainer
	var nearest_distance := 64.0
	for node in get_tree().get_nodes_in_group("searchable_containers"):
		if not node is SearchableContainer:
			continue
		var candidate := node as SearchableContainer
		var distance := player.global_position.distance_to(candidate.global_position)
		if distance < nearest_distance:
			nearest = candidate
			nearest_distance = distance
	if nearest != self:
		_prompt.visible = false
		return

	var rescue_blocking := false
	for node in get_tree().get_nodes_in_group("survivors"):
		if is_instance_valid(node) and str(node.get("state")) == SurvivorRescue.STATE_TRAPPED:
			var bar = node.get("barricade")
			if (not is_instance_valid(bar) or float(bar.get("hp")) <= 0.0) and player.global_position.distance_to(node.global_position) <= 68.0:
				rescue_blocking = true
				break
	_prompt.visible = not rescue_blocking and _label_fits_viewport()
	if not rescue_blocking and GameData.is_interact_held():
		if _progress > 0.0 and not player.is_searching:
			_progress = 0.0
		player.set_searching(true)
		var search_speed := float(GameData.run_bonuses.get("search_speed_mult", 1.0))
		_progress = minf(1.0, _progress + delta * search_speed / SEARCH_TIME)
		_prompt.set_prompt(GameData.t("SEARCHING...", "ĐANG LỤC SOÁT..."), UITheme.TEXT)
		queue_redraw()
		if _progress >= 1.0:
			player.set_searching(false)
			_searched = true
			_progress = 0.0
			_prompt.visible = false
			_apply_searched_visual()
			queue_redraw()
			_grant_supplies()
			if GameData.has_perk("scavenger_surge"):
				if is_instance_valid(player) and player.has_method("trigger_salvage_surge"):
					player.trigger_salvage_surge(3.0)
				if randf() < 0.25:
					var salvage_mats: Array[String] = ["gun_parts", "gunpowder", "med_chemicals", "food_rations"]
					var bonus_mat: String = salvage_mats[randi() % salvage_mats.size()]
					GameData.add_craft_material(bonus_mat, 1)
					FloatingText.spawn(global_position + Vector2(0, -26), GameData.t("+1 BONUS SALVAGE", "+1 NGUYÊN LIỆU THÊM"), Color("#2DD4BF"), 13)
			if is_instance_valid(linked_vehicle) and linked_vehicle.has_method("on_trunk_pried"):
				linked_vehicle.on_trunk_pried(player.is_stealthing())
	else:
		player.set_searching(false)
		_progress = 0.0
		_prompt.set_prompt(_idle_prompt_text(player))
		queue_redraw()

func _idle_prompt_text(player: Player) -> String:
	var ik: String = GameData.prompt_key("interact")
	var ck: String = GameData.prompt_key("crouch")
	if is_instance_valid(linked_vehicle) and linked_vehicle.has_method("get_alarm_risk"):
		var is_stealth: bool = is_instance_valid(player) and player.is_stealthing()
		var risk: float = float(linked_vehicle.get_alarm_risk(is_stealth))
		if risk > 0.0:
			var pct: int = int(round(risk * 100.0))
			if is_stealth:
				return GameData.t("[%s] PRY %s (%d%% ALARM)" % [ik, display_name, pct], "[%s] CẠY %s (%d%% CÒI)" % [ik, _localized_name(), pct])
			return GameData.t("[%s] PRY %s (%d%% • %s:QUIET)" % [ik, display_name, pct, ck], "[%s] CẠY %s (%d%% • %s:ÊM)" % [ik, _localized_name(), pct, ck])
	return GameData.t("[%s] SEARCH %s" % [ik, display_name], "[%s] LỤC SOÁT %s" % [ik, _localized_name()])

func _localized_name() -> String:
	var names := {
		"POLICE LOCKER": "TỦ ĐỒ CẢNH SÁT",
		"CLINIC CABINET": "TỦ THUỐC",
		"DINER COUNTER": "QUẦY ĂN",
		"HARDWARE CACHE": "KHO ĐỒ NGHỀ",
		"CAR TRUNK": "CỐP XE",
		"CRUISER TRUNK": "CỐP XE CẢNH SÁT",
		"AMBULANCE BAY": "KHOANG XE CỨU THƯƠNG",
		"SUPPLY CRATE": "THÙNG TIẾP TẾ"
	}
	return str(names.get(display_name, display_name))

func _label_fits_viewport() -> bool:
	return _prompt.fits_viewport()

func _grant_supplies() -> void:
	GameData.record_container_searched()
	_unlock_landmark_intel()
	match loot_theme:
		"police":
			var ammo_type := _ammo_type_for_current_firearm()
			var rounds := _scavenge_rounds(randi_range(5, 10) if ammo_type != "shells" else randi_range(2, 5))
			GameData.add_ammo(ammo_type, rounds)
			if randf() < 0.18:
				GameData.add_wood_planks(1)
			_show_find(GameData.t("+%d %s AMMO" % [rounds, ammo_type.to_upper()], "+%d ĐẠN %s" % [rounds, ammo_type.to_upper()]))
		"clinic":
			GameData.add_bandages(1)
			_show_find(GameData.t("+1 BANDAGE", "+1 BĂNG GẠC"))
		"cryo":
			GameData.add_antibiotics(1)
			GameData.add_craft_material("med_chemicals", 1)
			_show_find(GameData.t("ANTIBIOTICS + CHEMS", "KHÁNG SINH + HÓA CHẤT"))
		"lab":
			var ammo_type := _ammo_type_for_current_firearm()
			var rounds := _scavenge_rounds(randi_range(6, 11) if ammo_type != "shells" else randi_range(3, 6))
			GameData.add_ammo(ammo_type, rounds)
			GameData.add_craft_material("gun_parts", 1)
			GameData.add_gold(8)
			_show_find(GameData.t("+%d %s + TECH PARTS" % [rounds, ammo_type.to_upper()], "+%d ĐẠN %s + LINH KIỆN" % [rounds, ammo_type.to_upper()]))
		"diner":
			GameData.add_craft_material("food_rations", 1)
			var player := get_tree().get_first_node_in_group("player") as Player
			if is_instance_valid(player):
				player.heal(24.0)
				player.restore_stamina(35.0)
			_show_find(GameData.t("FOOD RATIONS", "KHẨU PHẦN ĂN"))
		"hardware":
			GameData.add_wood_planks(randi_range(1, 2))
			GameData.add_craft_material("gunpowder", 1)
			_show_find(GameData.t("PLANKS + GUNPOWDER", "VÁN GỖ + THUỐC SÚNG"))
		"safehouse":
			GameData.add_wood_planks(1)
			GameData.add_gold(8)
			_show_find(GameData.t("PLANKS + 8 SCRAP", "VÁN GỖ + 8 PHẾ LIỆU"))
		"police_car":
			var ammo_type := _ammo_type_for_current_firearm()
			var rounds := _scavenge_rounds(randi_range(8, 14) if ammo_type != "shells" else randi_range(4, 7))
			GameData.add_ammo(ammo_type, rounds)
			GameData.add_craft_material("gun_parts", 1)
			GameData.add_gold(10)
			_show_find(GameData.t("+%d %s + GUN PARTS" % [rounds, ammo_type.to_upper()], "+%d ĐẠN %s + PHỤ TÙNG" % [rounds, ammo_type.to_upper()]))
		"ambulance":
			GameData.add_bandages(1)
			GameData.add_antibiotics(1)
			GameData.add_craft_material("med_chemicals", 1)
			_show_find(GameData.t("BANDAGE + ANTIBIOTICS", "BĂNG GẠC + KHÁNG SINH"))
		"car":
			if randf() < 0.5:
				var ammo_type := _ammo_type_for_current_firearm()
				GameData.add_ammo(ammo_type, _scavenge_rounds(randi_range(3, 6)))
				_show_find(GameData.t("%s AMMO" % ammo_type.to_upper(), "ĐẠN %s" % ammo_type.to_upper()))
			else:
				GameData.add_gold(12)
				if randf() < 0.35:
					GameData.add_wood_planks(1)
					_show_find(GameData.t("+12 SCRAP + PLANK", "+12 PHẾ LIỆU + VÁN"))
				else:
					_show_find(GameData.t("+12 SCRAP", "+12 PHẾ LIỆU"))
		_:
			var ammo_type := _ammo_type_for_current_firearm()
			GameData.add_ammo(ammo_type, _scavenge_rounds(6))
			GameData.add_wood_planks(1)
			_show_find(GameData.t("AMMO + WOOD PLANKS", "ĐẠN + VÁN GỖ"))
	SoundFX.play("shop_buy", 0.06, -7.0)

func _scavenge_rounds(rounds: int) -> int:
	var multiplier := float(GameData.run_bonuses.get("ammo_scavenge_mult", 1.0))
	return maxi(1, int(round(float(rounds) * multiplier)))

func _unlock_landmark_intel() -> void:
	var n := get_parent()
	while n:
		if n.has_method("on_story_container_searched"):
			n.on_story_container_searched()
			break
		n = n.get_parent()
	var theme_to_log := {
		"safehouse": "log_safehouse",
		"clinic": "log_clinic",
		"police": "log_police",
		"hardware": "log_hardware",
		"warehouse": "log_warehouse",
		"power": "log_power",
		"cryo": "log_cryo",
		"lab": "log_lab",
	}
	var log_id := str(theme_to_log.get(loot_theme, ""))
	if log_id.is_empty() or not GameData.unlock_intel_log(log_id):
		return
	for entry in GameData.INTEL_LOGS:
		if str(entry.get("id", "")) == log_id:
			n = get_parent()
			while n:
				if n.has_method("show_intel_log_dispatch"):
					n.show_intel_log_dispatch(entry)
					break
				n = n.get_parent()
			break

func _ammo_type_for_current_firearm() -> String:
	var player := get_tree().get_first_node_in_group("player") as Player
	if is_instance_valid(player) and player._gun_slots.size() > 1:
		return str(player._gun_slots[1].get("ammo_type", "9mm"))
	return "9mm"

func _show_find(text: String) -> void:
	FloatingText.spawn(global_position, text, UITheme.GREEN, 14)

func _draw() -> void:
	draw_arc(Vector2(0, 20), 28.0, 0.0, TAU, 24, Color("#0B111B"), 2.0)
	if _progress > 0.0:
		draw_arc(Vector2(0, 20), 28.0, -PI * 0.5, -PI * 0.5 + TAU * _progress, 24, UITheme.CYAN, 3.0)
