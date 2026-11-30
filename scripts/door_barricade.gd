class_name DoorBarricade
extends StaticBody2D

var hp: float = 120.0
var shootable: bool = false
var _visual: Polygon2D

func _ready() -> void:
	add_to_group("barricades")
	collision_layer = 4
	collision_mask = 0
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(68.0, 16.0)
	collision.shape = shape
	add_child(collision)

	_visual = Polygon2D.new()
	_visual.polygon = PackedVector2Array([
		Vector2(-34, -9), Vector2(34, -9), Vector2(34, 9), Vector2(-34, 9)
	])
	_visual.color = Color("#80502B")
	_visual.z_index = 2
	add_child(_visual)
	for plank_y in [-5.0, 0.0, 5.0]:
		var plank := ColorRect.new()
		plank.position = Vector2(-33.0, plank_y)
		plank.size = Vector2(66.0, 2.0)
		plank.color = Color("#B27B46")
		plank.z_index = 3
		add_child(plank)

func take_damage(amount: float) -> void:
	if hp <= 0.0:
		return
	hp -= amount
	SoundFX.play("hit", 0.05, -7.0)
	if _visual:
		_visual.modulate = Color(1.7, 0.75, 0.5)
		var flash := create_tween()
		flash.tween_property(_visual, "modulate", Color.WHITE, 0.1)
	_spawn_hit_sparks()
	if hp <= 0.0:
		collision_layer = 0
		SoundFX.play("explosion", 0.08, -8.0)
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
