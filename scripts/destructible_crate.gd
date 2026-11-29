class_name DestructibleCrate
extends StaticBody2D

## Destructible military crate or explosive hazard barrel.
## Crates drop Food (Burgers/Medkits), Gold, XP Bio-Vials, or Magnets when shot.

@export var is_barrel: bool = false
var hp: float = 16.0
var is_broken: bool = false

const PICKUP_SCENE: PackedScene = preload("res://scenes/pickup.tscn")
@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")

func _ready() -> void:
	add_to_group("crates")
	if sprite:
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if is_barrel and ResourceLoader.exists("res://assets/textures/explosive_barrel.png"):
			sprite.texture = load("res://assets/textures/explosive_barrel.png")
		elif ResourceLoader.exists("res://assets/textures/loot_crate.png"):
			sprite.texture = load("res://assets/textures/loot_crate.png")

func take_damage(amount: float) -> void:
	if is_broken:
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
	if is_barrel:
		_explode_barrel()
	else:
		SoundFX.play("hit", 0.15, -5.0)
		_drop_loot()
	queue_free()

func _explode_barrel() -> void:
	SoundFX.play("explosion", 0.10, -1.0)
	var arena := get_tree().current_scene
	if arena and arena.has_method("add_screen_shake"):
		arena.add_screen_shake(14.0)
	var fx := CPUParticles2D.new()
	fx.emitting = true
	fx.one_shot = true
	fx.explosiveness = 1.0
	fx.amount = 24
	fx.lifetime = 0.45
	fx.spread = 180.0
	fx.initial_velocity_min = 100.0
	fx.initial_velocity_max = 260.0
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
				z.take_damage(160.0, global_position, true)
	for c in get_tree().get_nodes_in_group("crates"):
		if is_instance_valid(c) and c != self and c.global_position.distance_to(global_position) <= 170.0:
			if c.has_method("take_damage"):
				c.take_damage(30.0)

func _drop_loot() -> void:
	var scene := get_tree().current_scene
	if not scene:
		return
	var roll := randf()
	if roll < 0.50:
		var p := PICKUP_SCENE.instantiate()
		p.setup("food", 30.0)
		p.global_position = global_position
		scene.call_deferred("add_child", p)
	elif roll < 0.85:
		for i in range(3):
			var c := PICKUP_SCENE.instantiate()
			c.setup("gold", 6.0)
			c.global_position = global_position + Vector2(randf_range(-16, 16), randf_range(-16, 16))
			scene.call_deferred("add_child", c)
	elif roll < 0.94:
		for i in range(3):
			var x := PICKUP_SCENE.instantiate()
			x.setup("xp", 12.0)
			x.global_position = global_position + Vector2(randf_range(-16, 16), randf_range(-16, 16))
			scene.call_deferred("add_child", x)
	else:
		var m := PICKUP_SCENE.instantiate()
		m.setup("magnet", 1.0)
		m.global_position = global_position
		scene.call_deferred("add_child", m)
