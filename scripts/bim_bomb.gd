class_name BimBomb
extends Node2D

## Grounded throwables: Molotov fire zone, nail-bomb shrapnel, firecracker decoy, Cryo Canister, and Proximity Arc Mine.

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
var _armed: bool = false
var _arm_timer: float = 0.45
var _mine_lifetime: float = 18.0
var _blink_t: float = 0.0

func _ready() -> void:
	z_index = 8
	start_pos = global_position
	if bim_type == "firecracker":
		_flight_dur = 0.30
		_fuse = 0.0
	elif bim_type == "nail_bomb":
		_flight_dur = 0.34
		_fuse = 0.25
	elif bim_type == "molotov" or bim_type == "cryo_grenade":
		_flight_dur = 0.34
		_fuse = 0.0
	elif bim_type == "emp_mine":
		_flight_dur = 0.28
		_fuse = 0.0
		_armed = false
		_arm_timer = 0.45
		_mine_lifetime = 18.0

func _physics_process(delta: float) -> void:
	if _detonated:
		return

	if not _landed:
		_flight_t += delta / _flight_dur
		if _flight_t >= 1.0:
			_flight_t = 1.0
			_landed = true
			global_position = target_pos
			if bim_type == "firecracker" or bim_type == "molotov" or bim_type == "cryo_grenade":
				_detonate()
				return
			elif bim_type == "emp_mine":
				rotation = 0.0
				SoundFX.play("click", 0.05, -6.0)
		else:
			var arc_h: float = sin(_flight_t * PI) * 44.0
			global_position = start_pos.lerp(target_pos, _flight_t) + Vector2(0, -arc_h)
			rotation += 10.0 * delta
	else:
		if bim_type == "emp_mine":
			_blink_t += delta
			if not _armed:
				_arm_timer -= delta
				if _arm_timer <= 0.0:
					_arm_timer = 0.0
					_armed = true
			else:
				_mine_lifetime -= delta
				var triggered: bool = _mine_lifetime <= 0.0
				if not triggered and get_tree():
					for z in get_tree().get_nodes_in_group("zombies"):
						if is_instance_valid(z) and not bool(z.get("is_dead")) and z is Node2D:
							if (z as Node2D).global_position.distance_to(global_position) <= 64.0:
								triggered = true
								break
				if triggered:
					_detonate()
					return
		else:
			_fuse -= delta
			if _fuse <= 0.0:
				_detonate()
	queue_redraw()

func _draw() -> void:
	var led_col: Color = Color("#FACC15")
	match bim_type:
		"nail_bomb": led_col = Color("#EF4444")
		"firecracker": led_col = Color("#FACC15")
		"molotov": led_col = Color("#F97316")
		"cryo_grenade": led_col = Color("#22D3EE")
		"emp_mine": led_col = Color("#A855F7")

	# Blast radius / proximity indicator on landing / timer
	if _landed and bim_type == "nail_bomb":
		var pulse: float = 0.25 + 0.2 * absf(sin(_fuse * 14.0))
		var draw_r: float = blast_radius * (1.25 if GameData.has_perk("arc_overcharge") else 1.0)
		draw_arc(Vector2.ZERO, draw_r, 0.0, TAU, 36, Color(1.0, 0.25, 0.25, pulse), 2.5)
	elif _landed and bim_type == "emp_mine":
		if _armed:
			var ring_a: float = 0.20 + 0.14 * absf(sin(_blink_t * 6.0))
			draw_arc(Vector2.ZERO, 64.0, 0.0, TAU, 32, Color(0.66, 0.33, 0.97, ring_a), 1.8)
			if sin(_blink_t * 14.0) < 0.0:
				led_col = Color("#581C87")
		else:
			var arm_pct: float = 1.0 - clampf(_arm_timer / 0.45, 0.0, 1.0)
			draw_arc(Vector2.ZERO, 24.0, -PI * 0.5, -PI * 0.5 + TAU * arm_pct, 20, Color(0.66, 0.33, 0.97, 0.55), 2.0)
	elif not _landed:
		# Landing target ring
		var local_target: Vector2 = to_local(target_pos)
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

	var scene: Node = get_tree().current_scene if get_tree() else null
	if bim_type == "firecracker":
		_spawn_firecracker_decoy(scene)
		if scene and scene.has_method("emit_noise"):
			scene.emit_noise(global_position, 320.0, 3)
		queue_free()
		return
	if scene and scene.has_method("emit_noise"):
		scene.emit_noise(global_position, 880.0 if bim_type == "nail_bomb" else (620.0 if bim_type == "emp_mine" else 560.0), 4)
	if scene and scene.has_method("add_screen_shake"):
		scene.add_screen_shake(9.0)

	# Damage all zombies & crates in effective blast radius
	var has_overcharge: bool = GameData.has_perk("arc_overcharge")
	var eff_radius: float = blast_radius * (1.25 if (has_overcharge and (bim_type == "emp_mine" or bim_type == "nail_bomb")) else 1.0)
	var cond_var: Variant = GameData.get("active_night_condition")
	var is_emp_storm: bool = cond_var != null and str(cond_var) == "emp_storm"
	var eff_damage: float = damage * (1.20 if (bim_type == "emp_mine" and is_emp_storm) else 1.0)
	var kills_before: int = GameData.run_kills
	var shatter_popups: int = 0
	var emp_hits: int = 0
	var emp_arc_targets: Array[Vector2] = []
	var emp_hit_ids: Dictionary = {}
	for z in get_tree().get_nodes_in_group("zombies"):
		if is_instance_valid(z) and not bool(z.get("is_dead")) and z is Node2D and (z as Node2D).global_position.distance_to(global_position) <= eff_radius:
			if z.has_method("take_damage"):
				if bim_type == "emp_mine":
					var z_pos: Vector2 = (z as Node2D).global_position
					emp_hit_ids[z.get_instance_id()] = true
					z.take_damage(eff_damage, global_position, true, 140.0, 99, true)
					emp_hits += 1
					if emp_arc_targets.size() < 3:
						emp_arc_targets.append(z_pos)
					if is_instance_valid(z) and not bool(z.get("is_dead")):
						if not bool(z.get("is_boss")) and z.has_method("apply_knockdown"):
							z.apply_knockdown(global_position, 1.8)
						if str(z.get("kind")) != "cryo_boss" and z.has_method("apply_emp_slow"):
							z.apply_emp_slow(3.5)
				else:
					var was_burning: bool = bim_type == "cryo_grenade" and z.get("burn_timer") != null and float(z.get("burn_timer")) > 0.0
					z.take_damage(eff_damage, global_position, true, 140.0, 1, true)
					if bim_type == "nail_bomb":
						_apply_bleed(z, scene)
					elif bim_type == "cryo_grenade":
						if was_burning:
							if GameData.has_method("record_thermal_shock"):
								GameData.call("record_thermal_shock")
							elif GameData.has_method("report_bounty_event"):
								GameData.call("report_bounty_event", "thermal_shock", 1)
						if is_instance_valid(z) and not bool(z.get("is_dead")):
							if str(z.get("kind")) != "cryo_boss" and z.has_method("apply_emp_slow"):
								z.apply_emp_slow(3.5)
							if was_burning:
								var shatter_bonus: float = 45.0 * float(GameData.run_bonuses.get("throwable_mult", 1.0))
								z.set("burn_timer", 0.0)
								z.take_damage(shatter_bonus, global_position, true, 140.0, 99, true)
								if shatter_popups < 3:
									shatter_popups += 1
									FloatingText.spawn((z as Node2D).global_position + Vector2(0.0, -34.0), GameData.t("SHATTER!", "VỠ BĂNG!"), Color("#22D3EE"), 15)
				if GameData.has_perk("acid_flask") and is_instance_valid(z) and not bool(z.get("is_dead")) and z.has_method("apply_corrosive"):
					z.apply_corrosive(4.0, 7.0)

	var overcharge_arc_targets: Array[Vector2] = []
	if bim_type == "emp_mine" and emp_hits >= 1:
		if GameData.has_method("record_trap_trigger"):
			GameData.call("record_trap_trigger")
		elif GameData.has_method("report_bounty_event"):
			GameData.call("report_bounty_event", "trap_trigger", 1)
		FloatingText.spawn(global_position + Vector2(0.0, -34.0), GameData.t("EMP TRAP!", "BẪY EMP!"), Color("#A855F7"), 15)
		if has_overcharge:
			var unhit_candidates: Array[Node2D] = []
			var other_candidates: Array[Node2D] = []
			for z_oc in get_tree().get_nodes_in_group("zombies"):
				if is_instance_valid(z_oc) and not bool(z_oc.get("is_dead")) and z_oc is Node2D and z_oc.has_method("take_damage"):
					var z2d: Node2D = z_oc as Node2D
					if z2d.global_position.distance_to(global_position) <= 190.0:
						if not emp_hit_ids.has(z_oc.get_instance_id()):
							unhit_candidates.append(z2d)
						else:
							other_candidates.append(z2d)
			var arc_pool: Array[Node2D] = []
			arc_pool.append_array(unhit_candidates)
			arc_pool.append_array(other_candidates)
			var chain_dmg: float = 35.0 * (1.20 if is_emp_storm else 1.0)
			for ci in range(mini(2, arc_pool.size())):
				var tz: Node2D = arc_pool[ci]
				if is_instance_valid(tz) and not bool(tz.get("is_dead")):
					var tz_pos: Vector2 = tz.global_position
					tz.take_damage(chain_dmg, global_position, false, 60.0, 99, true)
					if is_instance_valid(tz) and not bool(tz.get("is_dead")) and str(tz.get("kind")) != "cryo_boss" and tz.has_method("apply_emp_slow"):
						tz.apply_emp_slow(2.0)
					overcharge_arc_targets.append(tz_pos)
			if randf() < 0.25 and GameData.bim_charges < GameData.bim_max_charges:
				GameData.bim_charges = mini(GameData.bim_max_charges, GameData.bim_charges + 1)
				GameData.emit_signal("bim_updated", GameData.equipped_bim, GameData.bim_charges, GameData.bim_max_charges)
				FloatingText.spawn(global_position + Vector2(0.0, -52.0), GameData.t("+1 MINE REFUND!", "+1 HOÀN MÌN!"), Color("#C084FC"), 13)

	for c in get_tree().get_nodes_in_group("crates"):
		if is_instance_valid(c) and c is Node2D and (c as Node2D).global_position.distance_to(global_position) <= eff_radius:
			if c.has_method("take_damage"):
				c.take_damage(eff_damage)
	if GameData.run_kills - kills_before >= 2 and scene and scene.has_method("trigger_hitstop"):
		scene.trigger_hitstop()

	if scene:
		# Scorch decal + expanding shockwave ring
		var ring: Polygon2D = Polygon2D.new()
		var pts: PackedVector2Array = PackedVector2Array()
		for i in range(24):
			var a: float = (TAU / 24.0) * float(i)
			pts.append(Vector2.from_angle(a) * eff_radius)
		ring.polygon = pts
		if bim_type == "emp_mine":
			ring.color = Color(0.66, 0.33, 0.97, 0.60)
		elif bim_type == "cryo_grenade":
			ring.color = Color(0.13, 0.83, 0.93, 0.58)
		else:
			ring.color = Color(1.0, 0.45, 0.12, 0.55)
		ring.global_position = global_position
		ring.scale = Vector2(0.2, 0.2)
		ring.z_index = 9
		scene.add_child(ring)
		var tw: Tween = ring.create_tween()
		tw.tween_property(ring, "scale", Vector2(1.0, 1.0), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(ring, "modulate:a", 0.0, 0.25)
		tw.tween_callback(ring.queue_free)

		if bim_type == "emp_mine":
			for arc_pos: Vector2 in emp_arc_targets:
				var arc: Line2D = Line2D.new()
				arc.width = 2.6
				arc.default_color = Color("#C084FC")
				arc.z_index = 10
				var p0: Vector2 = global_position + Vector2(0.0, -8.0)
				var p2: Vector2 = arc_pos + Vector2(0.0, -14.0)
				var d_vec: Vector2 = p2 - p0
				var perp: Vector2 = Vector2(-d_vec.y, d_vec.x).normalized() if d_vec.length_squared() > 1.0 else Vector2.UP
				var p1: Vector2 = p0.lerp(p2, 0.5) + perp * randf_range(-12.0, 12.0)
				arc.add_point(p0)
				arc.add_point(p1)
				arc.add_point(p2)
				scene.add_child(arc)
				var atw: Tween = arc.create_tween()
				atw.tween_property(arc, "modulate:a", 0.0, 0.20)
				atw.tween_callback(arc.queue_free)
			for oc_pos: Vector2 in overcharge_arc_targets:
				var oc_arc: Line2D = Line2D.new()
				oc_arc.width = 2.2
				oc_arc.default_color = Color("#38BDF8")
				oc_arc.z_index = 10
				var q0: Vector2 = global_position + Vector2(0.0, -8.0)
				var q2: Vector2 = oc_pos + Vector2(0.0, -14.0)
				var qd: Vector2 = q2 - q0
				var qperp: Vector2 = Vector2(-qd.y, qd.x).normalized() if qd.length_squared() > 1.0 else Vector2.UP
				var q1: Vector2 = q0.lerp(q2, 0.5) + qperp * randf_range(-14.0, 14.0)
				oc_arc.add_point(q0)
				oc_arc.add_point(q1)
				oc_arc.add_point(q2)
				scene.add_child(oc_arc)
				var ocatw: Tween = oc_arc.create_tween()
				ocatw.tween_property(oc_arc, "modulate:a", 0.0, 0.22)
				ocatw.tween_callback(oc_arc.queue_free)
		elif bim_type == "molotov":
			_spawn_napalm_zone(scene)
		elif bim_type == "cryo_grenade":
			_spawn_cryo_zone(scene)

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
				zombie.take_damage(damage * 0.12, global_position, false, 140.0, 99, true)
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
						z.take_damage(damage * 0.28, zone.global_position, false, 140.0, 99, true)
		)
	var tw := zone.create_tween()
	tw.tween_interval(2.8)
	tw.tween_property(zone, "modulate:a", 0.0, 0.4)
	tw.tween_callback(zone.queue_free)

func _spawn_cryo_zone(scene: Node) -> void:
	var zone := Node2D.new()
	zone.global_position = global_position
	zone.z_index = -2
	var frost_path: String = "res://assets/textures/env/decal_cryo_frost.png"
	if ResourceLoader.exists(frost_path):
		var decal := Sprite2D.new()
		decal.texture = UITheme.load_lit_texture(frost_path)
		decal.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var tex_sz: float = maxf(1.0, float(decal.texture.get_width())) if decal.texture else 64.0
		var target_scale: float = (blast_radius * 1.45) / tex_sz
		decal.scale = Vector2(target_scale, target_scale)
		decal.modulate = Color(0.78, 0.96, 1.0, 0.72)
		zone.add_child(decal)
	else:
		var frost := Polygon2D.new()
		var fpts := PackedVector2Array()
		for i in range(20):
			var a := (TAU / 20.0) * float(i)
			fpts.append(Vector2.from_angle(a) * (blast_radius * 0.78))
		frost.polygon = fpts
		frost.color = Color(0.13, 0.83, 0.93, 0.36)
		zone.add_child(frost)
	scene.add_child(zone)
	var tw := zone.create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(zone, "modulate:a", 0.0, 0.5)
	tw.tween_callback(zone.queue_free)
