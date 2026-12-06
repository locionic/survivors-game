class_name Bullet
extends Area2D

## High-velocity visible projectile: glowing tracer round, buckshot, flame, or explosive RPG rocket.

var direction: Vector2 = Vector2.RIGHT
var speed: float = 640.0
var damage: float = 20.0
var pierce: int = 1
var is_crit: bool = false
var explosion_radius: float = 0.0
var lifesteal: float = 0.0
var knockback_force: float = 140.0
var chain_shock: bool = false
var bullet_color: Color = Color("#FACC15")
var is_flame: bool = false
var _hit_ids: Dictionary = {}
var _age: float = 0.0
var _trail: Line2D = null

@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")

func _ready() -> void:
	add_to_group("bullets")
	z_index = 6
	body_entered.connect(_on_body_entered)

	# Build visible glowing tracer trail so every shot is unmistakable
	_trail = Line2D.new()
	_trail.top_level = true
	_trail.z_index = 5
	_trail.width = 7.0 if explosion_radius > 0.0 else (10.0 if is_flame else 4.0)
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(bullet_color.r, bullet_color.g, bullet_color.b, 0.0), bullet_color])
	grad.offsets = PackedFloat32Array([0.0, 1.0])
	_trail.gradient = grad
	_trail.add_point(global_position)
	_trail.add_point(global_position)
	add_child(_trail)

	if sprite:
		sprite.visible = false
	queue_redraw()
	get_tree().create_timer(1.8).timeout.connect(queue_free)

func _draw() -> void:
	if explosion_radius > 0.0:
		# RPG Rocket warhead + exhaust glow
		draw_circle(Vector2(-8, 0), 6.0, Color(1.0, 0.45, 0.1, 0.85))
		draw_rect(Rect2(-6, -3.5, 14, 7), Color("#94A3B8"))
		draw_polygon(PackedVector2Array([Vector2(8, -4), Vector2(15, 0), Vector2(8, 4)]), PackedColorArray([Color("#EF4444"), Color("#EF4444"), Color("#EF4444")]))
	elif is_flame:
		# Expanding napalm fireball
		var r := lerpf(6.0, 15.0, clampf(_age * 2.2, 0.0, 1.0))
		var alpha := clampf(1.0 - _age * 1.6, 0.15, 0.9)
		draw_circle(Vector2.ZERO, r, Color(bullet_color.r, bullet_color.g, bullet_color.b, alpha * 0.45))
		draw_circle(Vector2.ZERO, r * 0.55, Color(1.0, 0.92, 0.55, alpha))
	else:
		# High-visibility ballistic tracer bolt (outer glow + bright hot core)
		var len_px := 16.0 if is_crit else 12.0
		var wid_px := 5.0 if is_crit else 3.6
		draw_line(Vector2(-len_px, 0), Vector2(4, 0), Color(bullet_color.r, bullet_color.g, bullet_color.b, 0.55), wid_px * 1.9, true)
		draw_line(Vector2(-len_px * 0.75, 0), Vector2(5, 0), Color("#FFFBEB"), wid_px * 0.85, true)
		draw_circle(Vector2(5, 0), wid_px * 0.65, Color.WHITE)

func _physics_process(delta: float) -> void:
	_age += delta
	var previous_position := global_position
	var next_position := previous_position + direction * speed * delta
	for barricade in get_tree().get_nodes_in_group("barricades"):
		if not is_instance_valid(barricade) or not bool(barricade.get("shootable")):
			continue
		var barricade_id: int = barricade.get_instance_id()
		if _hit_ids.has(barricade_id):
			continue
		var closest := Geometry2D.get_closest_point_to_segment(barricade.global_position, previous_position, next_position)
		if closest.distance_to(barricade.global_position) <= 16.0 and barricade.has_method("take_damage"):
			_hit_ids[barricade_id] = true
			barricade.take_damage(damage)
			_consume_pierce()
			if pierce <= 0:
				return
			break
	global_position = next_position
	if is_instance_valid(_trail):
		_trail.add_point(global_position)
		if _trail.get_point_count() > 6:
			_trail.remove_point(0)
	if is_flame:
		queue_redraw()
		if _age > 0.65:
			queue_free()

func _on_body_entered(body: Node2D) -> void:
	if not is_instance_valid(body):
		return
	if body.is_in_group("cars"):
		if body.has_method("trigger_alarm"):
			body.trigger_alarm()
		return
	var bid := body.get_instance_id()
	if _hit_ids.has(bid):
		return
	_hit_ids[bid] = true

	if body.is_in_group("barricades") and body.has_method("take_damage"):
		if bool(body.get("shootable")):
			body.take_damage(damage)
			_consume_pierce()
		return

	if body.is_in_group("crates") and body.has_method("take_damage"):
		body.take_damage(damage)
		_consume_pierce()
		return

	if body is StaticBody2D:
		var arena_hit := get_tree().current_scene
		if arena_hit and arena_hit.has_method("spawn_impact_sparks"):
			arena_hit.spawn_impact_sparks(global_position, direction, Color("#FDE68A"), 4)
		if explosion_radius > 0.0:
			_explode()
		queue_free()
		return

	if body.is_in_group("zombies") and body.has_method("take_damage"):
		if explosion_radius > 0.0:
			_explode()
			queue_free()
			return
		body.take_damage(damage, global_position, is_crit, knockback_force)
		var arena_z := get_tree().current_scene
		if arena_z:
			if arena_z.has_method("spawn_impact_sparks"):
				arena_z.spawn_impact_sparks(global_position, direction, Color("#FEF08A") if is_crit else bullet_color, 4 if is_crit else 2)
			if is_crit or knockback_force >= 250.0:
				if arena_z.has_method("trigger_hitstop"):
					arena_z.trigger_hitstop(0.024)
				if arena_z.has_method("add_camera_recoil"):
					arena_z.add_camera_recoil(direction * 3.0)
		if chain_shock:
			_chain_to_nearby(body)
		if lifesteal > 0.0:
			var p := get_tree().get_first_node_in_group("player")
			if is_instance_valid(p) and p.has_method("heal"):
				p.heal(damage * lifesteal)
		_consume_pierce()
		return
	if body is StaticBody2D:
		if explosion_radius > 0.0:
			_explode()
		queue_free()

func _chain_to_nearby(primary: Node2D) -> void:
	chain_shock = false
	for zombie in get_tree().get_nodes_in_group("zombies"):
		if zombie == primary or not is_instance_valid(zombie):
			continue
		if zombie.global_position.distance_squared_to(primary.global_position) <= 150.0 * 150.0 and zombie.has_method("take_damage"):
			zombie.take_damage(damage * 0.4, primary.global_position, false, 30.0)

func _consume_pierce() -> void:
	pierce -= 1
	if pierce <= 0:
		queue_free()

func _explode() -> void:
	SoundFX.play("explosion", 0.1, -2.0)
	var arena_scene := get_tree().current_scene if get_tree() else null
	if is_instance_valid(arena_scene) and arena_scene.has_method("emit_noise"):
		arena_scene.emit_noise(global_position, 880.0, 4)
	var kills_before := GameData.run_kills
	var zombies := get_tree().get_nodes_in_group("zombies")
	for z in zombies:
		if is_instance_valid(z) and z.global_position.distance_to(global_position) <= explosion_radius:
			if z.has_method("take_damage"):
				z.take_damage(damage, global_position, is_crit)
	var crates := get_tree().get_nodes_in_group("crates")
	for c in crates:
		if is_instance_valid(c) and c.global_position.distance_to(global_position) <= explosion_radius:
			if c.has_method("take_damage"):
				c.take_damage(damage)
	var arena := get_tree().current_scene
	if arena:
		if arena.has_method("trigger_hitstop"):
			arena.trigger_hitstop(0.032 if GameData.run_kills - kills_before >= 2 else 0.025)
		if arena.has_method("add_camera_recoil") and is_instance_valid(arena.get("player")):
			var kick_dir: Vector2 = (arena.player.global_position - global_position).normalized()
			arena.add_camera_recoil(kick_dir * 8.0)
		if arena.has_method("add_screen_shake"):
			arena.add_screen_shake(7.5)

	# Lightweight Polygon2D shockwave ring (zero runtime Image/Texture allocation)
	var ring := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(20):
		pts.append(Vector2.from_angle((TAU / 20.0) * float(i)) * explosion_radius)
	ring.polygon = pts
	ring.color = Color(1.0, 0.45, 0.15, 0.65)
	ring.global_position = global_position
	ring.scale = Vector2(0.2, 0.2)
	ring.z_index = 10
	get_tree().current_scene.add_child(ring)
	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector2(1.0, 1.0), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ring, "modulate:a", 0.0, 0.25)
	tw.tween_callback(ring.queue_free)
