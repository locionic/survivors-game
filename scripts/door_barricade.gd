class_name DoorBarricade
extends StaticBody2D

signal destroyed

var hp: float = 120.0
var max_hp: float = 120.0
var shootable: bool = false
var _is_vertical: bool = false
var _length_px: float = 68.0
var _collision: CollisionShape2D
var _visual: Node2D
var _sprite: Sprite2D = null
var _stage_textures: Dictionary = {}
var _current_stage: int = 3
var _hp_bar: ProgressBar
var _planks: Array[ColorRect] = []

func configure(custom_hp: float = 120.0, vertical: bool = false, length_px: float = 68.0) -> void:
	max_hp = maxf(1.0, custom_hp)
	hp = max_hp
	_is_vertical = vertical
	_length_px = length_px
	if is_node_ready():
		_apply_configuration()

func _apply_configuration() -> void:
	rotation = PI * 0.5 if _is_vertical else 0.0
	var scale_x := _length_px / 68.0
	if is_instance_valid(_collision) and _collision.shape is RectangleShape2D:
		(_collision.shape as RectangleShape2D).size = Vector2(_length_px, 16.0)
	if is_instance_valid(_sprite):
		_sprite.scale.x = scale_x
	elif is_instance_valid(_visual):
		_visual.scale.x = scale_x
		for plank in _planks:
			if is_instance_valid(plank):
				plank.scale.x = scale_x
				plank.position.x = -33.0 * scale_x
	if is_instance_valid(_hp_bar):
		_hp_bar.max_value = max_hp
		_hp_bar.value = hp
		if _is_vertical:
			_hp_bar.rotation = -PI * 0.5
			_hp_bar.position = Vector2(-38.0, 32.0)
		else:
			_hp_bar.rotation = 0.0
			_hp_bar.position = Vector2(-32.0, -20.0)

func _ready() -> void:
	add_to_group("barricades")
	collision_layer = 4
	collision_mask = 0
	_collision = CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(_length_px, 16.0)
	_collision.shape = shape
	add_child(_collision)

	for st in [1, 2, 3]:
		var tex_path := "res://assets/textures/env/barricade_stage_%d.png" % st
		if ResourceLoader.exists(tex_path):
			_stage_textures[st] = UITheme.load_lit_texture(tex_path)

	if _stage_textures.has(3):
		_sprite = Sprite2D.new()
		_sprite.name = "BarricadeSprite"
		_sprite.texture = _stage_textures[3]
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sprite.z_index = 2
		add_child(_sprite)
		_visual = _sprite
	else:
		var poly := Polygon2D.new()
		poly.polygon = PackedVector2Array([
			Vector2(-34, -9), Vector2(34, -9), Vector2(34, 9), Vector2(-34, 9)
		])
		poly.color = Color("#9C6638")
		poly.z_index = 2
		add_child(poly)
		_visual = poly
		for plank_y in [-5.0, 0.0, 5.0]:
			var plank := ColorRect.new()
			plank.position = Vector2(-33.0, plank_y)
			plank.size = Vector2(66.0, 2.0)
			plank.color = Color("#D99B5E")
			plank.z_index = 3
			add_child(plank)
			_planks.append(plank)

	_hp_bar = ProgressBar.new()
	_hp_bar.position = Vector2(-32.0, -20.0)
	_hp_bar.size = Vector2(64.0, 5.0)
	_hp_bar.custom_minimum_size = _hp_bar.size
	_hp_bar.max_value = max_hp
	_hp_bar.value = hp
	_hp_bar.show_percentage = false
	_hp_bar.visible = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = UITheme.GREEN
	fill.set_corner_radius_all(2)
	_hp_bar.add_theme_stylebox_override("fill", fill)
	var background := StyleBoxFlat.new()
	background.bg_color = Color("#111827")
	background.set_corner_radius_all(2)
	_hp_bar.add_theme_stylebox_override("background", background)
	add_child(_hp_bar)
	_apply_configuration()

func _sync_damage_stage() -> void:
	var ratio := clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
	var stage := 3 if ratio > 0.66 else (2 if ratio > 0.33 else 1)
	_current_stage = stage
	if is_instance_valid(_sprite) and _stage_textures.has(stage):
		_sprite.texture = _stage_textures[stage]
	elif _planks.size() >= 3:
		_planks[0].visible = ratio > 0.66
		_planks[1].visible = ratio > 0.33
		_planks[2].visible = ratio > 0.0

func repair(amount: float) -> bool:
	if hp <= 0.0 or hp >= max_hp or amount <= 0.0:
		return false
	hp = minf(max_hp, hp + amount)
	if is_instance_valid(_hp_bar):
		_hp_bar.value = hp
		_hp_bar.visible = hp < max_hp
	_sync_damage_stage()
	return true

func take_damage(amount: float, attacker: Node = null) -> void:
	if hp <= 0.0:
		return
	hp -= amount
	if is_instance_valid(attacker) and not bool(attacker.get("is_dead")):
		if GameData.get_active_safehouse_rank("perimeter_wire") > 0 and attacker.has_method("apply_emp_slow"):
			attacker.apply_emp_slow(1.5)
		if GameData.has_perk("barricade_thorns"):
			if attacker.has_method("apply_bleed"):
				attacker.apply_bleed(4.0, 8.0)
			if attacker.has_method("take_damage"):
				attacker.take_damage(36.0, global_position, false, 60.0, 2, false)
			FloatingText.spawn(global_position + Vector2(0, -24), GameData.t("THORNS!", "GAI NHỌN!"), UITheme.AMBER, 12)
	if is_instance_valid(_hp_bar):
		_hp_bar.value = maxf(0.0, hp)
		_hp_bar.visible = true
	_sync_damage_stage()
	SoundFX.play("hit", 0.08, -6.0)
	if _visual:
		_visual.modulate = Color(1.7, 0.75, 0.5)
		_visual.position = Vector2(randf_range(-2.5, 2.5), randf_range(-1.5, 1.5))
		var flash := create_tween()
		flash.tween_property(_visual, "modulate", Color.WHITE, 0.1)
		flash.parallel().tween_property(_visual, "position", Vector2.ZERO, 0.1)
	var arena := get_tree().current_scene
	if arena and arena.has_method("spawn_wood_splinters"):
		arena.spawn_wood_splinters(global_position, Vector2.DOWN, 6)
	_spawn_hit_sparks()
	if hp <= 0.0:
		collision_layer = 0
		if arena and arena.has_method("spawn_wood_splinters"):
			arena.spawn_wood_splinters(global_position, Vector2.DOWN, 14)
		SoundFX.play("barricade_smash", 0.10, -5.0)
		if GameData.has_perk("shatter_shrapnel"):
			for z in get_tree().get_nodes_in_group("zombies"):
				if is_instance_valid(z) and not z.get("is_dead") and (z as Node2D).global_position.distance_to(global_position) <= 115.0:
					if z.has_method("apply_bleed"):
						z.apply_bleed(4.0, 4.0)
					if z.has_method("take_damage"):
						z.take_damage(45.0, global_position, true, 220.0)
			if randf() < 0.50:
				GameData.add_wood_planks(1)
				FloatingText.spawn(global_position + Vector2(0, -44), GameData.t("+1 PLANK SALVAGED", "+1 VÁN THU HỒI"), UITheme.AMBER, 12)
			FloatingText.spawn(global_position + Vector2(0, -28), GameData.t("RAZOR SHRAPNEL!", "MẢNH VỠ SẮC!"), UITheme.CYAN, 13)
		emit_signal("destroyed")
		queue_free()

func _spawn_hit_sparks() -> void:
	for _i in range(4):
		var spark := ColorRect.new()
		spark.size = Vector2(3.0, 3.0)
		spark.color = Color("#FFD166")
		spark.z_index = 4
		spark.position = Vector2(randf_range(-24.0, 24.0), randf_range(-5.0, 5.0))
		add_child(spark)
		var velocity := Vector2.from_angle(randf_range(-PI, 0.0)) * randf_range(12.0, 28.0)
		var tween := spark.create_tween()
		tween.tween_property(spark, "position", spark.position + velocity, 0.14)
		tween.parallel().tween_property(spark, "modulate:a", 0.0, 0.14)
		tween.tween_callback(spark.queue_free)
