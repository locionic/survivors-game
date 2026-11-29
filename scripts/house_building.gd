class_name HouseBuilding
extends Node2D

## Enterable survivor house/shelter with solid walls, doorway chokepoint, interior floor, and Project Zomboid-style roof fade.

signal workbench_requested

const BARRICADE_SCRIPT: Script = preload("res://scripts/door_barricade.gd")

@export var house_size: Vector2 = Vector2(280, 220)
@export var house_label: String = "SAFEHOUSE"
@export var loot_hint: String = "WORKBENCH & SCRAP"
@export var roof_color: Color = Color("#2B2623")
@export var floor_color: Color = Color("#2C241E")

var _roof_node: Node2D
var _roof_alpha: float = 1.0
var _player_inside: bool = false
var workbench_enabled: bool = false
var _door_prompt: Label
var _bench_prompt: Label
var _barricade: StaticBody2D
var _workbench_position: Vector2 = Vector2(-55.0, 24.0)

func _ready() -> void:
	add_to_group("houses")
	_build_house()

func _build_house() -> void:
	var hw := house_size.x * 0.5
	var hh := house_size.y * 0.5
	var wall_t := 16.0
	var door_w := 68.0

	# Interior wooden/tile floor
	if ResourceLoader.exists("res://assets/textures/wood_floor.png"):
		var floor_sp := Sprite2D.new()
		floor_sp.texture = load("res://assets/textures/wood_floor.png")
		floor_sp.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		floor_sp.region_enabled = true
		floor_sp.region_rect = Rect2(0, 0, house_size.x, house_size.y)
		floor_sp.modulate = Color(0.88, 0.82, 0.76)
		floor_sp.z_index = -6
		add_child(floor_sp)
	else:
		var floor_rect := ColorRect.new()
		floor_rect.position = Vector2(-hw, -hh)
		floor_rect.size = house_size
		floor_rect.color = floor_color
		floor_rect.z_index = -6
		add_child(floor_rect)

	# Subtle floorboard planks
	for y in range(int(-hh) + 22, int(hh), 24):
		var plank := ColorRect.new()
		plank.position = Vector2(-hw + 8, float(y))
		plank.size = Vector2(house_size.x - 16, 2)
		plank.color = floor_color.darkened(0.25)
		plank.z_index = -5
		add_child(plank)

	# Interior furniture props (table/bed/counter) for environmental storytelling
	var table := ColorRect.new()
	table.position = Vector2(-hw + 26, -hh + 26)
	table.size = Vector2(54, 28)
	table.color = Color("#4A3728")
	table.z_index = -4
	add_child(table)

	if house_label == "SAFEHOUSE":
		_add_workbench()

	var interior_light := PointLight2D.new()
	interior_light.texture = UITheme.radial_light_texture()
	interior_light.color = Color("#FFB86B")
	interior_light.energy = 0.55
	interior_light.texture_scale = 1.9
	interior_light.z_index = -2
	add_child(interior_light)

	# Solid Walls with South Doorway Chokepoint
	# North Wall
	_add_wall(Vector2(0, -hh), Vector2(house_size.x, wall_t))
	# West Wall
	_add_wall(Vector2(-hw, 0), Vector2(wall_t, house_size.y))
	# East Wall
	_add_wall(Vector2(hw, 0), Vector2(wall_t, house_size.y))
	# South Wall (left & right of doorway)
	var side_w := (house_size.x - door_w) * 0.5
	_add_wall(Vector2(-hw + side_w * 0.5, hh), Vector2(side_w, wall_t))
	_add_wall(Vector2(hw - side_w * 0.5, hh), Vector2(side_w, wall_t))

	# Interior Trigger Area for Roof-Fade
	var area := Area2D.new()
	area.collision_layer = 0
	area.collision_mask = 1 # Player layer
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = house_size - Vector2(20, 20)
	cs.shape = rect
	area.add_child(cs)
	area.body_entered.connect(func(b):
		if b.is_in_group("player"):
			_player_inside = true
	)
	area.body_exited.connect(func(b):
		if b.is_in_group("player"):
			_player_inside = false
	)
	add_child(area)

	# Roof Layer (fades out smoothly when player enters)
	_roof_node = Node2D.new()
	_roof_node.z_index = 12
	add_child(_roof_node)

	if ResourceLoader.exists("res://assets/textures/house_roof.png"):
		var roof_sp := Sprite2D.new()
		roof_sp.texture = load("res://assets/textures/house_roof.png")
		roof_sp.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		roof_sp.region_enabled = true
		roof_sp.region_rect = Rect2(0, 0, house_size.x + 12, house_size.y + 12)
		roof_sp.modulate = roof_color.lightened(0.45)
		_roof_node.add_child(roof_sp)
	else:
		var roof_rect := ColorRect.new()
		roof_rect.position = Vector2(-hw - 6, -hh - 6)
		roof_rect.size = house_size + Vector2(12, 12)
		roof_rect.color = roof_color
		_roof_node.add_child(roof_rect)

	var ridge := ColorRect.new()
	ridge.position = Vector2(-hw - 6, -4)
	ridge.size = Vector2(house_size.x + 12, 8)
	ridge.color = roof_color.darkened(0.32)
	_roof_node.add_child(ridge)

	var lbl := Label.new()
	lbl.text = "%s\n• %s •" % [house_label, loot_hint]
	lbl.position = Vector2(-110, -22)
	lbl.custom_minimum_size = Vector2(220, 44)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color(0.92, 0.88, 0.78, 0.82))
	_roof_node.add_child(lbl)

	_door_prompt = _make_prompt("[G] BARRICADE DOOR (15 SCRAP)", Vector2(-120.0, hh + 15.0))
	_door_prompt.visible = false
	add_child(_door_prompt)

	if house_label == "SAFEHOUSE":
		_bench_prompt = _make_prompt("[F] OPEN WORKBENCH", _workbench_position + Vector2(-95.0, -35.0))
		_bench_prompt.visible = false
		add_child(_bench_prompt)

func _add_workbench() -> void:
	var station := Node2D.new()
	station.position = _workbench_position
	station.z_index = 1
	add_child(station)

	var glow := Polygon2D.new()
	var points := PackedVector2Array()
	for i in range(20):
		points.append(Vector2.from_angle(TAU * float(i) / 20.0) * 28.0)
	glow.polygon = points
	glow.color = Color(0.18, 0.74, 0.42, 0.16)
	station.add_child(glow)

	var bench := ColorRect.new()
	bench.position = Vector2(-24.0, -10.0)
	bench.size = Vector2(48.0, 20.0)
	bench.color = Color("#5A4631")
	station.add_child(bench)

	var light := PointLight2D.new()
	light.texture = UITheme.radial_light_texture()
	light.color = Color("#8AFFB0")
	light.energy = 0.7
	light.texture_scale = 1.2
	station.add_child(light)

func _make_prompt(text: String, prompt_position: Vector2) -> Label:
	var prompt := Label.new()
	prompt.text = text
	prompt.position = prompt_position
	prompt.custom_minimum_size = Vector2(240.0, 24.0)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size", 12)
	prompt.add_theme_color_override("font_color", UITheme.AMBER)
	prompt.add_theme_color_override("font_outline_color", Color.BLACK)
	prompt.add_theme_constant_override("outline_size", 4)
	prompt.z_index = 24
	return prompt

func set_workbench_enabled(enabled: bool) -> void:
	workbench_enabled = enabled

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if not is_instance_valid(player):
		return
	var door_position := to_global(Vector2(0.0, house_size.y * 0.5))
	if event.keycode == KEY_G and player.global_position.distance_to(door_position) <= 58.0 and not is_instance_valid(_barricade):
		if GameData.run_gold < 15:
			return
		GameData.run_gold -= 15
		GameData.emit_signal("gold_updated", GameData.total_gold, GameData.run_gold)
		_barricade = BARRICADE_SCRIPT.new() as StaticBody2D
		_barricade.position = Vector2(0.0, house_size.y * 0.5 - 8.0)
		add_child(_barricade)
		SoundFX.play("shop_buy", 0.06, -6.0)
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_F and house_label == "SAFEHOUSE" and workbench_enabled and player.global_position.distance_to(to_global(_workbench_position)) <= 64.0:
		emit_signal("workbench_requested")
		get_viewport().set_input_as_handled()

func _add_wall(center: Vector2, sz: Vector2) -> void:
	var body := StaticBody2D.new()
	body.position = center
	body.collision_layer = 2 # Blocks player & zombies & bullets
	body.collision_mask = 0
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = sz
	cs.shape = shape
	body.add_child(cs)

	var vis := ColorRect.new()
	vis.position = -sz * 0.5
	vis.size = sz
	vis.color = Color("#475569")
	vis.z_index = 2
	body.add_child(vis)
	add_child(body)

func _process(delta: float) -> void:
	if _roof_node:
		var target_a := 0.12 if _player_inside else 0.96
		_roof_alpha = lerpf(_roof_alpha, target_a, clampf(10.0 * delta, 0.0, 1.0))
		_roof_node.modulate.a = _roof_alpha

	var player := get_tree().get_first_node_in_group("player") as Node2D
	if not is_instance_valid(player):
		if _door_prompt:
			_door_prompt.visible = false
		if _bench_prompt:
			_bench_prompt.visible = false
		return
	if _door_prompt:
		var door_position := to_global(Vector2(0.0, house_size.y * 0.5))
		_door_prompt.visible = (
			not is_instance_valid(_barricade)
			and GameData.run_gold >= 15
			and player.global_position.distance_to(door_position) <= 58.0
		)
	if _bench_prompt:
		_bench_prompt.visible = workbench_enabled and player.global_position.distance_to(to_global(_workbench_position)) <= 64.0

func is_player_inside() -> bool:
	return _player_inside
