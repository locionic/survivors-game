class_name SearchableContainer
extends Node2D

const SEARCH_TIME := 1.2

var loot_theme: String = "street"
var display_name: String = "SUPPLY CACHE"
var _progress := 0.0
var _searched := false
var _prompt: Label

func setup(theme: String, name: String) -> void:
	loot_theme = theme
	display_name = name

func _ready() -> void:
	add_to_group("searchable_containers")
	z_index = 2
	_build_visual()
	queue_redraw()

func _build_visual() -> void:
	var base := ColorRect.new()
	base.position = Vector2(-14, -10)
	base.size = Vector2(28, 20)
	base.color = _theme_color()
	base.z_index = 0
	add_child(base)

	var lid := ColorRect.new()
	lid.position = Vector2(-16, -13)
	lid.size = Vector2(32, 6)
	lid.color = _theme_color().lightened(0.28)
	lid.z_index = 1
	add_child(lid)

	var latch := ColorRect.new()
	latch.position = Vector2(-2, -3)
	latch.size = Vector2(4, 7)
	latch.color = Color("#CBD5E1")
	latch.z_index = 2
	add_child(latch)

	_prompt = Label.new()
	_prompt.position = Vector2(-105, -54)
	_prompt.size = Vector2(210, 20)
	_prompt.custom_minimum_size = _prompt.size
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_font_size_override("font_size", 11)
	_prompt.add_theme_color_override("font_color", UITheme.AMBER)
	_prompt.add_theme_color_override("font_outline_color", Color.BLACK)
	_prompt.add_theme_constant_override("outline_size", 3)
	_prompt.visible = false
	add_child(_prompt)

func _theme_color() -> Color:
	match loot_theme:
		"police":
			return Color("#475569")
		"clinic":
			return Color("#4B7663")
		"diner":
			return Color("#8A533C")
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
	if not is_instance_valid(player) or not player.is_world_position_visible(global_position):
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

	_prompt.visible = _label_fits_viewport()
	if Input.is_key_pressed(KEY_F):
		if _progress > 0.0 and not player.is_searching:
			_progress = 0.0
		player.set_searching(true)
		var search_speed := float(GameData.run_bonuses.get("search_speed_mult", 1.0))
		_progress = minf(1.0, _progress + delta * search_speed / SEARCH_TIME)
		_prompt.text = GameData.t("SEARCHING...", "ĐANG LỤC SOÁT...")
		_prompt.add_theme_color_override("font_color", UITheme.CYAN)
		queue_redraw()
		if _progress >= 1.0:
			player.set_searching(false)
			_searched = true
			_progress = 0.0
			_prompt.text = GameData.t("EMPTY", "ĐÃ LỤC SOÁT")
			_prompt.add_theme_color_override("font_color", UITheme.MUTED)
			_grant_supplies()
	else:
		player.set_searching(false)
		_progress = 0.0
		_prompt.text = GameData.t("[F] SEARCH %s" % display_name, "[F] LỤC SOÁT %s" % _localized_name())
		_prompt.add_theme_color_override("font_color", UITheme.AMBER)
		queue_redraw()

func _localized_name() -> String:
	var names := {
		"POLICE LOCKER": "TỦ ĐỒ CẢNH SÁT",
		"CLINIC CABINET": "TỦ THUỐC",
		"DINER COUNTER": "QUẦY ĂN",
		"HARDWARE CACHE": "KHO ĐỒ NGHỀ",
		"CAR TRUNK": "CỐP XE",
		"SUPPLY CRATE": "THÙNG TIẾP TẾ"
	}
	return str(names.get(display_name, display_name))

func _label_fits_viewport() -> bool:
	var screen_pos := get_global_transform_with_canvas().origin + _prompt.position
	return get_viewport().get_visible_rect().encloses(Rect2(screen_pos, _prompt.size))

func _grant_supplies() -> void:
	GameData.record_container_searched()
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
		"car":
			if randf() < 0.5:
				var ammo_type := _ammo_type_for_current_firearm()
				GameData.add_ammo(ammo_type, _scavenge_rounds(randi_range(3, 6)))
				_show_find(GameData.t("%s AMMO" % ammo_type.to_upper(), "ĐẠN %s" % ammo_type.to_upper()))
			else:
				GameData.add_gold(12)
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
