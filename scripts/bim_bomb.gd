class_name BimBomb
extends Node2D

## Grounded throwables: Molotov fire zone, nail-bomb shrapnel, and a silent firecracker decoy.

var bim_type: String = "molotov"
var target_pos: Vector2 = Vector2.ZERO
var start_pos: Vector2 = Vector2.ZERO
var damage: float = 85.0
var blast_radius: float = 125.0

var _flight_t: float = 0.0
var _flight_dur: float = 0.36
var _landed: bool = false
var _fuse: float = 1.4
var _detonated: bool = false

func _ready() -> void:
	z_index = 8
	start_pos = global_position
	if bim_type == "firecracker":
		_flight_dur = 0.30
		_fuse = 0.0
	elif bim_type == "nail_bomb":
		_flight_dur = 0.34
		_fuse = 0.25
	elif bim_type == "molotov":
		_flight_dur = 0.34
		_fuse = 0.0

func _physics_process(delta: float) -> void:
	if _detonated:
		return

	if not _landed:
		_flight_t += delta / _flight_dur
		if _flight_t >= 1.0:
			_flight_t = 1.0
			_landed = true
			global_position = target_pos
			if bim_type == "firecracker" or bim_type == "molotov":
				_detonate()
				return
		else:
			var arc_h := sin(_flight_t * PI) * 44.0
			global_position = start_pos.lerp(target_pos, _flight_t) + Vector2(0, -arc_h)
			rotation += 10.0 * delta
	else:
		_fuse -= delta
		if _fuse <= 0.0:
			_detonate()
	queue_redraw()

func _draw() -> void:
	var led_col := Color("#FACC15")
	match bim_type:
		"nail_bomb": led_col = Color("#EF4444")
		"firecracker": led_col = Color("#FACC15")
		"molotov": led_col = Color("#F97316")

	# Blast radius indicator on landing / timer
	if _landed and bim_type == "nail_bomb":
		var pulse := 0.25 + 0.2 * absf(sin(_fuse * 14.0))
		draw_arc(Vector2.ZERO, blast_radius, 0.0, TAU, 36, Color(1.0, 0.25, 0.25, pulse), 2.5)
	elif not _landed:
		# Landing target ring
		var local_target := to_local(target_pos)
		draw_arc(local_target, 20.0, 0.0, TAU, 20, Color(led_col.r, led_col.g, led_col.b, 0.45), 2.0)

	# Metallic BIM sphere + glowing core LED
	draw_circle(Vector2.ZERO, 9.0, Color("#334155"))
	draw_arc(Vector2.ZERO, 9.0, 0.0, TAU, 16, Color("#94A3B8"), 1.8)
	draw_circle(Vector2.ZERO, 4.2, led_col)

func _detonate() -> void:
	if _detonated:
		return
	_detonated = true
	if bim_type != "firecracker":
		SoundFX.play("explosion", 0.08, 0.0)

	var scene := get_tree().current_scene
	if bim_type == "firecracker":
		_spawn_firecracker_decoy(scene)
		if scene and scene.has_method("emit_noise"):
			scene.emit_noise(global_position, 320.0, 3)
		queue_free()
		return
	if scene and scene.has_method("emit_noise"):
		scene.emit_noise(global_position, 880.0 if bim_type == "nail_bomb" else 560.0, 4)
	if scene and scene.has_method("add_screen_shake"):
		scene.add_screen_shake(9.0)

	# Damage all zombies & crates in blast_radius
	var kills_before := GameData.run_kills
	for z in get_tree().get_nodes_in_group("zombies"):
		if is_instance_valid(z) and z.global_position.distance_to(global_position) <= blast_radius:
			if z.has_method("take_damage"):
				z.take_damage(damage, global_position, true)
				if bim_type == "nail_bomb":
					_apply_bleed(z, scene)

	for c in get_tree().get_nodes_in_group("crates"):
		if is_instance_valid(c) and c.global_position.distance_to(global_position) <= blast_radius:
			if c.has_method("take_damage"):
				c.take_damage(damage)
	if GameData.run_kills - kills_before >= 2 and scene and scene.has_method("trigger_hitstop"):
		scene.trigger_hitstop()

	if scene:
		# Scorch decal + expanding shockwave ring
		var ring := Polygon2D.new()
		var pts := PackedVector2Array()
		for i in range(24):
			var a := (TAU / 24.0) * float(i)
			pts.append(Vector2.from_angle(a) * blast_radius)
		ring.polygon = pts
		ring.color = Color(1.0, 0.45, 0.12, 0.55)
		ring.global_position = global_position
		ring.scale = Vector2(0.2, 0.2)
		ring.z_index = 9
		scene.add_child(ring)
		var tw := ring.create_tween()
		tw.tween_property(ring, "scale", Vector2(1.0, 1.0), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(ring, "modulate:a", 0.0, 0.25)
		tw.tween_callback(ring.queue_free)

		if bim_type == "molotov":
			_spawn_napalm_zone(scene)

	queue_free()

func _spawn_firecracker_decoy(scene: Node) -> void:
	if not is_instance_valid(scene):
		return
	var decoy := Node2D.new()
	decoy.name = "FirecrackerDecoy"
	decoy.global_position = global_position
	decoy.z_index = 4
	decoy.add_to_group("noise_decoys")
	decoy.add_to_group("decoys")
	if "active_decoys" in scene and scene.active_decoys is Array:
		scene.active_decoys.append(decoy)

	# Blinking red/amber firecracker body
	var body := Polygon2D.new()
	body.polygon = PackedVector2Array([Vector2(-8, -5), Vector2(8, -5), Vector2(8, 5), Vector2(-8, 5)])
	body.color = Color("#EF4444")
	decoy.add_child(body)

	var core := Polygon2D.new()
	var cpts := PackedVector2Array()
	for i in range(16):
		cpts.append(Vector2.from_angle(TAU * float(i) / 16.0) * 6.0)
	core.polygon = cpts
	core.color = Color("#FACC15")
	decoy.add_child(core)

	# Expanding pulsing sound-wave ring (~220px lure zone)
	var wave_ring := Polygon2D.new()
	var wpts := PackedVector2Array()
	for i in range(32):
		wpts.append(Vector2.from_angle(TAU * float(i) / 32.0) * 220.0)
	wave_ring.polygon = wpts
	wave_ring.color = Color(0.98, 0.75, 0.15, 0.22)
	wave_ring.scale = Vector2(0.1, 0.1)
	wave_ring.z_index = -1
	decoy.add_child(wave_ring)

	# Rapid spark particles
	var sparks := CPUParticles2D.new()
	sparks.emitting = true
	sparks.amount = 18
	sparks.lifetime = 0.32
	sparks.spread = 180.0
	sparks.initial_velocity_min = 35.0
	sparks.initial_velocity_max = 85.0
	sparks.scale_amount_min = 2.0
	sparks.scale_amount_max = 4.0
	sparks.color = Color("#FACC15")
	decoy.add_child(sparks)

	scene.add_child(decoy)

	var blink := decoy.create_tween().set_loops(18)
	blink.tween_property(body, "color", Color("#FACC15"), 0.12)
	blink.tween_property(body, "color", Color("#EF4444"), 0.12)

	var pulse := decoy.create_tween().set_loops(6)
	pulse.tween_property(wave_ring, "scale", Vector2(1.0, 1.0), 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	pulse.parallel().tween_property(wave_ring, "color:a", 0.02, 0.72)
	pulse.tween_callback(func():
		if is_instance_valid(wave_ring):
			wave_ring.scale = Vector2(0.1, 0.1)
			wave_ring.color.a = 0.24
	)

	scene.get_tree().create_timer(4.5).timeout.connect(func():
		if is_instance_valid(scene) and "active_decoys" in scene and scene.active_decoys is Array:
			scene.active_decoys.erase(decoy)
		if is_instance_valid(decoy):
			decoy.queue_free()
	)

func _apply_bleed(zombie: Node, scene: Node) -> void:
	for tick in range(3):
		var timer := scene.get_tree().create_timer(0.65 * float(tick + 1))
		timer.timeout.connect(func():
			if is_instance_valid(zombie) and zombie.has_method("take_damage"):
				zombie.take_damage(damage * 0.12, global_position, false)
		)

func _spawn_napalm_zone(scene: Node) -> void:
	var zone := Node2D.new()
	zone.global_position = global_position
	zone.z_index = -2
	var scorch := Polygon2D.new()
	var spts := PackedVector2Array()
	for i in range(20):
		var a := (TAU / 20.0) * float(i)
		spts.append(Vector2.from_angle(a) * (blast_radius * 0.78))
	scorch.polygon = spts
	scorch.color = Color(0.12, 0.05, 0.03, 0.45)
	zone.add_child(scorch)

	var flames := CPUParticles2D.new()
	flames.amount = 28
	flames.lifetime = 0.55
	flames.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	flames.emission_sphere_radius = blast_radius * 0.65
	flames.direction = Vector2.UP
	flames.spread = 35.0
	flames.gravity = Vector2(0, -40)
	flames.initial_velocity_min = 12.0
	flames.initial_velocity_max = 32.0
	flames.scale_amount_min = 3.5
	flames.scale_amount_max = 6.5
	flames.color = Color("#FB923C")
	flames.z_index = 2
	zone.add_child(flames)
	scene.add_child(zone)

	# Burn ticks for 3.0s
	for _t in range(6):
		var timer := scene.get_tree().create_timer(0.5 * float(_t + 1))
		timer.timeout.connect(func():
			if not is_instance_valid(zone):
				return
			for z in scene.get_tree().get_nodes_in_group("zombies"):
				if is_instance_valid(z) and z.global_position.distance_to(zone.global_position) <= blast_radius * 0.85:
					if z.has_method("apply_burn"):
						z.apply_burn(3.0, maxf(12.0, damage * 0.40))
					if z.has_method("take_damage"):
						z.take_damage(damage * 0.28, zone.global_position, false)
		)
	var tw := zone.create_tween()
	tw.tween_interval(2.8)
	tw.tween_property(zone, "modulate:a", 0.0, 0.4)
	tw.tween_callback(zone.queue_free)
