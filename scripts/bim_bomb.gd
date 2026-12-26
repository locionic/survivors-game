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
var _spin_angle: float = 0.0
var _arc_h: float = 0.0
var _sprite_tex: Texture2D = null
var _redraw_t: float = 0.0

func _ready() -> void:
	z_index = 8
	light_mask = 0
	material = ExplosionFX._get_unshaded_material()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	start_pos = global_position
	var icon_path: String = UITheme.bim_icon_path(bim_type)
	if ResourceLoader.exists(icon_path):
		_sprite_tex = load(icon_path) as Texture2D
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
			_arc_h = 0.0
			_landed = true
			global_position = target_pos
			if bim_type == "firecracker" or bim_type == "molotov" or bim_type == "cryo_grenade":
				_detonate()
				return
			elif bim_type == "emp_mine":
				_spin_angle = 0.0
				SoundFX.play("click", 0.05, -6.0)
		else:
			_arc_h = sin(_flight_t * PI) * 44.0
			global_position = start_pos.lerp(target_pos, _flight_t) + Vector2(0, -_arc_h)
			_spin_angle += 11.0 * delta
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
				return
	_redraw_t += delta
	var step: float = 0.033 if not _landed else 0.083
	if _redraw_t >= step:
		_redraw_t = 0.0
		queue_redraw()

func _draw() -> void:
	var led_col: Color = Color("#FACC15")
	match bim_type:
		"nail_bomb": led_col = Color("#EF4444")
		"firecracker": led_col = Color("#FACC15")
		"molotov": led_col = Color("#F97316")
		"cryo_grenade": led_col = Color("#22D3EE")
		"emp_mine": led_col = Color("#A855F7")

	var ring_tex: Texture2D = ExplosionFX.get_ring_texture()
	# Blast radius / proximity indicator on landing / timer (batched quad — zero draw_arc tessellation)
	if _landed and bim_type == "nail_bomb":
		var pulse: float = 0.30 + 0.25 * absf(sin(_fuse * 14.0))
		var draw_r: float = blast_radius * (1.25 if GameData.has_perk("arc_overcharge") else 1.0)
		draw_texture_rect(ring_tex, Rect2(-draw_r, -draw_r, draw_r * 2.0, draw_r * 2.0), false, Color(1.0, 0.25, 0.25, pulse))
	elif _landed and bim_type == "emp_mine":
		if _armed:
			var ring_a: float = 0.24 + 0.16 * absf(sin(_blink_t * 6.0))
			draw_texture_rect(ring_tex, Rect2(-64.0, -64.0, 128.0, 128.0), false, Color(0.66, 0.33, 0.97, ring_a))
			if sin(_blink_t * 14.0) < 0.0:
				led_col = Color("#581C87")
		else:
			var arm_r: float = lerpf(10.0, 26.0, 1.0 - clampf(_arm_timer / 0.45, 0.0, 1.0))
			draw_texture_rect(ring_tex, Rect2(-arm_r, -arm_r, arm_r * 2.0, arm_r * 2.0), false, Color(0.66, 0.33, 0.97, 0.58))
	elif not _landed:
		var local_target: Vector2 = to_local(target_pos)
		draw_texture_rect(ring_tex, Rect2(local_target.x - 20.0, local_target.y - 20.0, 40.0, 40.0), false, Color(led_col.r, led_col.g, led_col.b, 0.50))
		var sh_scale: float = clampf(1.0 - _arc_h / 90.0, 0.45, 1.0)
		var sh_r: float = 9.0 * sh_scale
		draw_texture_rect(ExplosionFX.get_puff_texture(), Rect2(-sh_r, _arc_h + 4.0 - sh_r * 0.6, sh_r * 2.0, sh_r * 1.2), false, Color(0.0, 0.0, 0.0, 0.35 * sh_scale))

	# Real pixel throwable sprite (spinning in flight) + subtle status glow
	if _sprite_tex != null:
		draw_set_transform(Vector2.ZERO, _spin_angle, Vector2.ONE)
		var sz: Vector2 = Vector2(24.0, 24.0)
		draw_texture_rect(_sprite_tex, Rect2(-sz * 0.5, sz), false, Color.WHITE)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if _landed and bim_type == "emp_mine":
			draw_rect(Rect2(-2.5, -2.5, 5.0, 5.0), led_col)
	else:
		draw_rect(Rect2(-7.0, -7.0, 14.0, 14.0), Color("#334155"))
		draw_rect(Rect2(-3.0, -3.0, 6.0, 6.0), led_col)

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
	var is_ash_squall: bool = cond_var != null and str(cond_var) == "ash_squall"
	var eff_damage: float = damage * (1.20 if ((bim_type == "emp_mine" and is_emp_storm) or ((bim_type == "molotov" or bim_type == "nail_bomb") and is_ash_squall)) else 1.0)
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
						_apply_bleed(z, eff_damage)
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
	var blast_kills: int = maxi(0, GameData.run_kills - kills_before)
	if blast_kills > 0:
		GameData.record_blast_kill(blast_kills)
	if blast_kills >= 2 and scene and scene.has_method("trigger_hitstop"):
		scene.trigger_hitstop()

	if scene:
		# Crisp layered pixel-art blast VFX (single _draw call, zero CPUParticles2D stall)
		var blast_style: String = "emp" if bim_type == "emp_mine" else ("cryo" if bim_type == "cryo_grenade" else ("molotov" if bim_type == "molotov" else "fire"))
		ExplosionFX.spawn_blast(scene, global_position, eff_radius, blast_style)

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
	ExplosionFX.spawn_decoy_fx(scene, global_position, 4.5)

func _apply_bleed(zombie: Node, src_damage: float) -> void:
	if not is_instance_valid(zombie) or bool(zombie.get("is_dead")):
		return
	if zombie.has_method("apply_bleed"):
		zombie.apply_bleed(2.2, maxf(6.0, src_damage * 0.18))

func _spawn_napalm_zone(scene: Node) -> void:
	var burn_dps: float = maxf(12.0, damage * 0.40)
	var tick_dmg: float = damage * 0.28
	ExplosionFX.spawn_fire_zone(scene, global_position, blast_radius * 0.85, 3.2, tick_dmg, burn_dps, "napalm_pools")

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
