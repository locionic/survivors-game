class_name SurvivorRescue
extends Node2D

var survivor_id: String = ""
var survivor_name: String = ""
var building_name: String = ""
var camp_position: Vector2 = Vector2.ZERO
var state: String = "trapped"
var hp: float = 100.0
var _damage_cooldown: float = 0.0
var barricade: DoorBarricade
var prompt: Label
var portrait: Polygon2D
var _follow_offset: Vector2 = Vector2(-24.0, 18.0)

func setup(id: String, display_name: String, building: String, spawn_position: Vector2, safehouse_pad: Vector2) -> void:
	survivor_id = id
	survivor_name = display_name
	building_name = building
	position = spawn_position
	camp_position = safehouse_pad

func _ready() -> void:
	add_to_group("survivors")
	z_index = 5
	barricade = DoorBarricade.new()
	barricade.position = Vector2(0.0, 34.0)
	barricade.shootable = true
	add_child(barricade)

	portrait = Polygon2D.new()
	portrait.polygon = PackedVector2Array([
		Vector2(-9, -15), Vector2(9, -15), Vector2(12, -4),
		Vector2(8, 12), Vector2(-8, 12), Vector2(-12, -4)
	])
	portrait.color = Color("#CBD5E1")
	add_child(portrait)
	var head := Polygon2D.new()
	head.polygon = PackedVector2Array([Vector2(-6, -23), Vector2(6, -23), Vector2(7, -15), Vector2(-7, -15)])
	head.color = Color("#D6A878")
	add_child(head)

	prompt = Label.new()
	prompt.position = Vector2(-82, -48)
	prompt.custom_minimum_size = Vector2(164, 20)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size", 11)
	prompt.add_theme_color_override("font_color", UITheme.AMBER)
	prompt.add_theme_color_override("font_outline_color", Color.BLACK)
	prompt.add_theme_constant_override("outline_size", 3)
	add_child(prompt)
	_refresh_prompt()

func is_active_rescue() -> bool:
	return state != "camp"

func get_rescue_label() -> String:
	var names := {
		"vance": ["RESCUE: DR. VANCE", "GIẢI CỨU: BS. VANCE"],
		"ash": ["RESCUE: ASH", "GIẢI CỨU: ASH"],
		"kuro": ["RESCUE: KURO", "GIẢI CỨU: KURO"]
	}
	var localized: Array = names.get(survivor_id, ["RESCUE", "GIẢI CỨU"])
	return GameData.t(str(localized[0]), str(localized[1]))

func get_marker_position() -> Vector2:
	return camp_position if state == "following" else global_position

func get_marker_label() -> String:
	return GameData.t("SAFEHOUSE", "NHÀ AN TOÀN") if state == "following" else get_rescue_label()

func _process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if not is_instance_valid(player) or state == "camp":
		return
	if state == "following":
		global_position = global_position.lerp(player.global_position + _follow_offset, clampf(delta * 3.5, 0.0, 1.0))
		_damage_cooldown = maxf(0.0, _damage_cooldown - delta)
		if _damage_cooldown <= 0.0:
			for zombie in get_tree().get_nodes_in_group("zombies"):
				if is_instance_valid(zombie) and zombie.global_position.distance_to(global_position) < 24.0:
					hp = maxf(0.0, hp - 15.0)
					_damage_cooldown = 0.8
					if hp <= 0.0:
						state = "downed"
						prompt.visible = true
					break
		if state == "downed":
			return
		if global_position.distance_to(camp_position) < 52.0:
			state = "camp"
			GameData.rescue_survivor(survivor_id)
			portrait.color = UITheme.GREEN
			FloatingText.spawn(camp_position, GameData.t("%s SAFE — CAMP BUFF ACTIVE" % survivor_name, "%s AN TOÀN — KÍCH HOẠT HỖ TRỢ" % survivor_name), UITheme.GREEN, 16)
			prompt.visible = false
		else:
			prompt.visible = false
		return

	var barricade_broken := not is_instance_valid(barricade) or barricade.hp <= 0.0
	var close := player.global_position.distance_to(global_position) <= 68.0
	prompt.visible = barricade_broken and close
	if prompt.visible:
		_refresh_prompt()

func _unhandled_input(event: InputEvent) -> void:
	if (state != "trapped" and state != "downed") or not event is InputEventKey or not event.pressed or event.echo or event.keycode != KEY_F:
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if not is_instance_valid(player) or player.global_position.distance_to(global_position) > 68.0:
		return
	if state == "trapped" and is_instance_valid(barricade) and barricade.hp > 0.0:
		return
	state = "following"
	if hp <= 0.0:
		hp = 35.0
	portrait.color = Color("#86EFAC")
	prompt.visible = false
	get_viewport().set_input_as_handled()
	FloatingText.spawn(global_position, GameData.t("%s FOUND — ESCORT TO SAFEHOUSE" % survivor_name, "ĐÃ TÌM THẤY %s — HỘ TỐNG VỀ NHÀ AN TOÀN" % survivor_name), UITheme.CYAN, 16)

func _refresh_prompt() -> void:
	if not is_instance_valid(prompt):
		return
	prompt.text = GameData.t("[F] HELP %s" % survivor_name.to_upper(), "[F] CỨU %s" % survivor_name.to_upper()) if state == "downed" else GameData.t("[F] FREE %s" % survivor_name.to_upper(), "[F] GIẢI CỨU %s" % survivor_name.to_upper())

func _draw() -> void:
	if state == "following" or state == "downed":
		draw_rect(Rect2(-13, -34, 26, 4), Color("#1F2937"))
		draw_rect(Rect2(-12, -33, 24.0 * hp / 100.0, 2), UITheme.GREEN if hp > 35.0 else UITheme.CRIMSON)
