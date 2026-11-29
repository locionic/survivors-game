class_name HouseBuilding
extends Node2D

## Enterable survivor house/shelter with solid walls, doorway chokepoint, interior floor, and Project Zomboid-style roof fade.

@export var house_size: Vector2 = Vector2(280, 220)
@export var house_label: String = "SAFEHOUSE"
@export var loot_hint: String = "WORKBENCH & SCRAP"
@export var roof_color: Color = Color("#2B2623")
@export var floor_color: Color = Color("#2C241E")

var _roof_node: Node2D
var _roof_alpha: float = 1.0
var _player_inside: bool = false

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
	if not _roof_node:
		return
	var target_a := 0.12 if _player_inside else 0.96
	_roof_alpha = lerpf(_roof_alpha, target_a, clampf(10.0 * delta, 0.0, 1.0))
	_roof_node.modulate.a = _roof_alpha

func is_player_inside() -> bool:
	return _player_inside
