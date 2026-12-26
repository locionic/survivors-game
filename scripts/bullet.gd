class_name Bullet
extends Area2D

## High-velocity visible projectile: glowing tracer round, buckshot, flame, or explosive RPG rocket.

var direction: Vector2 = Vector2.RIGHT
var speed: float = 640.0
var damage: float = 20.0
var pierce: int = 1
var is_crit: bool = false
var is_stealth_shot: bool = false
var explosion_radius: float = 0.0
var lifesteal: float = 0.0
var knockback_force: float = 140.0
var chain_shock: bool = false
var bullet_color: Color = Color("#FACC15")
var is_flame: bool = false
var is_incendiary: bool = false
var is_flare: bool = false
var is_sawblade: bool = false
var is_cryo: bool = false
var is_corrosive: bool = false
var is_concussive: bool = false
var max_range: float = 500.0
var bounces_left: int = 0
var _hit_ids: Dictionary = {}
var _age: float = 0.0
var _traveled: float = 0.0
var _bounces_used: int = 0
var _trail: Line2D = null
var _flare_detonated: bool = false
var _using_pixel_sprite: bool = false
var _max_lifetime: float = 1.8

static var _fx_textures: Dictionary = {}
static var _shared_trail_curve: Curve = null
static var _shared_trail_grads: Dictionary = {}

@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")

static func _get_fx_texture(key: String, path: String) -> Texture2D:
	if _fx_textures.has(key):
		return _fx_textures[key] as Texture2D
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		_fx_textures[key] = tex
		return tex
	return null

func _ready() -> void:
	add_to_group("bullets")
	z_index = 6
	light_mask = 0
	material = ExplosionFX._get_unshaded_material()
	body_entered.connect(_on_body_entered)
	_max_lifetime = 2.4 if bounces_left > 0 else 1.8

	# Crisp pixel-aligned tracer trail (shared Curve/Gradient, unshaded, skipped in Fast FX mode)
	if not GameData.low_fx_mode:
		_trail = Line2D.new()
		_trail.top_level = true
		_trail.z_index = 5
		_trail.light_mask = 0
		_trail.material = ExplosionFX._get_unshaded_material()
		_trail.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_trail.width = 5.0 if explosion_radius > 0.0 else (6.5 if is_flame else (3.0 if is_crit else 2.2))
		if _shared_trail_curve == null:
			_shared_trail_curve = Curve.new()
			_shared_trail_curve.add_point(Vector2(0.0, 0.20))
			_shared_trail_curve.add_point(Vector2(1.0, 1.0))
		_trail.width_curve = _shared_trail_curve
		var trail_col := Color("#FB923C") if (is_incendiary and not is_flame) else bullet_color
		var col_key: String = trail_col.to_html(false)
		if not _shared_trail_grads.has(col_key):
			var grad := Gradient.new()
			grad.colors = PackedColorArray([Color(trail_col.r, trail_col.g, trail_col.b, 0.0), Color(trail_col.r, trail_col.g, trail_col.b, 0.85)])
			grad.offsets = PackedFloat32Array([0.0, 1.0])
			_shared_trail_grads[col_key] = grad
		_trail.gradient = _shared_trail_grads[col_key] as Gradient
		_trail.add_point(global_position)
		_trail.add_point(global_position)
		add_child(_trail)

	_setup_pixel_projectile_sprite()
	if is_flare:
		add_to_group("flare_lights")
		var f_light := PointLight2D.new()
		f_light.color = Color("#FB7185")
		f_light.energy = 0.85
		f_light.height = 36.0
		f_light.texture = UITheme.radial_light_texture()
		f_light.texture_scale = 2.4
		add_child(f_light)
	if not _using_pixel_sprite:
		queue_redraw()

func _setup_pixel_projectile_sprite() -> void:
	if not is_instance_valid(sprite):
		return
	sprite.light_mask = 0
	sprite.material = ExplosionFX._get_unshaded_material()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var tex: Texture2D = null
	if is_flare:
		tex = _get_fx_texture("flare", "res://assets/textures/fx/proj_flare.png")
		sprite.modulate = Color.WHITE
		sprite.scale = Vector2(1.05, 1.05)
	elif explosion_radius > 0.0:
		tex = _get_fx_texture("rocket", "res://assets/textures/fx/proj_rocket.png")
		sprite.modulate = Color.WHITE
		sprite.scale = Vector2(1.05, 1.05)
	elif is_flame:
		tex = _get_fx_texture("flame", "res://assets/textures/fx/proj_flame.png")
		sprite.modulate = Color(1.0, 0.94, 0.86, 0.92)
		sprite.scale = Vector2(0.7, 0.7)
	elif is_sawblade:
		tex = _get_fx_texture("sawblade", "res://assets/textures/fx/proj_sawblade.png")
		sprite.modulate = Color.WHITE
		sprite.scale = Vector2(1.0, 1.0)
	else:
		tex = _get_fx_texture("tracer", "res://assets/textures/fx/proj_tracer.png")
		sprite.modulate = bullet_color.lightened(0.32)
		sprite.scale = Vector2(1.25, 1.15) if is_crit else Vector2(1.0, 0.95)
	if tex != null:
		sprite.texture = tex
		sprite.visible = true
		_using_pixel_sprite = true
	else:
		sprite.visible = false
		_using_pixel_sprite = false

func _draw() -> void:
	if _using_pixel_sprite:
		return
	if is_flare:
		draw_circle(Vector2.ZERO, 8.5, Color(1.0, 0.35, 0.45, 0.45))
		draw_circle(Vector2.ZERO, 4.5, Color("#FFF1F2"))
	elif explosion_radius > 0.0:
		# RPG Rocket warhead + exhaust glow
		draw_circle(Vector2(-8, 0), 6.0, Color(1.0, 0.45, 0.1, 0.85))
		draw_rect(Rect2(-6, -3.5, 14, 7), Color("#94A3B8"))
		draw_polygon(PackedVector2Array([Vector2(8, -4), Vector2(15, 0), Vector2(8, 4)]), PackedColorArray([Color("#EF4444"), Color("#EF4444"), Color("#EF4444")]))
	elif is_flame:
		# Expanding napalm fireball
		var r: float = lerpf(6.0, 15.0, clampf(_age * 2.2, 0.0, 1.0))
		var alpha: float = clampf(1.0 - _age * 1.6, 0.15, 0.9)
		draw_circle(Vector2.ZERO, r, Color(bullet_color.r, bullet_color.g, bullet_color.b, alpha * 0.45))
		draw_circle(Vector2.ZERO, r * 0.55, Color(1.0, 0.92, 0.55, alpha))
	elif is_sawblade:
		var spin: float = _age * 22.0
		draw_circle(Vector2.ZERO, 7.5, Color("#94A3B8"))
		for ti in range(6):
			var ang: float = spin + float(ti) * (TAU / 6.0)
			draw_line(Vector2.from_angle(ang) * 5.0, Vector2.from_angle(ang) * 10.5, Color("#E2E8F0"), 2.2, true)
		draw_circle(Vector2.ZERO, 3.0, Color("#38BDF8"))
	else:
		# High-visibility ballistic tracer bolt (outer glow + bright hot core)
		var len_px := 16.0 if is_crit else 12.0
		var wid_px := 5.0 if is_crit else 3.6
		draw_line(Vector2(-len_px, 0), Vector2(4, 0), Color(bullet_color.r, bullet_color.g, bullet_color.b, 0.55), wid_px * 1.9, true)
		draw_line(Vector2(-len_px * 0.75, 0), Vector2(5, 0), Color("#FFFBEB"), wid_px * 0.85, true)
		draw_circle(Vector2(5, 0), wid_px * 0.65, Color.WHITE)

func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= _max_lifetime:
		queue_free()
		return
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
	if bounces_left > 0:
		var bounced := false
		var space := get_world_2d().direct_space_state if get_world_2d() else null
		if space:
			var rq := PhysicsRayQueryParameters2D.create(previous_position, next_position)
			rq.collision_mask = 2
			rq.collide_with_areas = false
			rq.collide_with_bodies = true
			var rhit := space.intersect_ray(rq)
			if not rhit.is_empty() and rhit.get("collider") is StaticBody2D:
				var normal: Vector2 = rhit.get("normal", -direction).normalized()
				if normal.length_squared() > 0.01:
					direction = direction.bounce(normal).normalized()
					next_position = Vector2(rhit["position"]) + normal * 3.0
					bounced = true
		if not bounced:
			var arena_node: Node = get_tree().current_scene if get_tree() else null
			var bounds: Rect2 = Rect2(Vector2(-1756.0, -1006.0), Vector2(3512.0, 1812.0))
			if is_instance_valid(arena_node) and arena_node.has_method("get_playable_rect"):
				bounds = arena_node.get_playable_rect()
			elif is_instance_valid(arena_node) and arena_node.get("ARENA_PLAYABLE_RECT") is Rect2:
				bounds = arena_node.get("ARENA_PLAYABLE_RECT") as Rect2
			if next_position.x < bounds.position.x or next_position.x > bounds.end.x:
				direction.x = -direction.x
				next_position.x = clampf(next_position.x, bounds.position.x + 2.0, bounds.end.x - 2.0)
				bounced = true
			elif next_position.y < bounds.position.y or next_position.y > bounds.end.y:
				direction.y = -direction.y
				next_position.y = clampf(next_position.y, bounds.position.y + 2.0, bounds.end.y - 2.0)
				bounced = true
		if bounced:
			_apply_ricochet_bounce()
			if bounces_left < 0:
				queue_free()
				return
	_traveled += previous_position.distance_to(next_position)
	global_position = next_position
	var effective_max_range: float = max_range * (1.0 + 0.35 * float(_bounces_used))
	if max_range > 0.0 and _traveled >= effective_max_range:
		if is_flare:
			_detonate_flare()
		queue_free()
		return
	if is_sawblade:
		if _using_pixel_sprite and is_instance_valid(sprite):
			sprite.rotation = _age * 22.0
		else:
			queue_redraw()
	if is_instance_valid(_trail):
		_trail.add_point(global_position)
		if _trail.get_point_count() > 6:
			_trail.remove_point(0)
	if is_flare:
		if _using_pixel_sprite and is_instance_valid(sprite):
			var fp := 0.95 + 0.18 * sin(_age * 24.0)
			sprite.scale = Vector2(fp, fp)
		else:
			queue_redraw()
		if _age >= 0.85:
			_detonate_flare()
			queue_free()
	elif is_flame:
		if _using_pixel_sprite and is_instance_valid(sprite):
			var fs := lerpf(0.65, 1.45, clampf(_age * 2.2, 0.0, 1.0))
			sprite.scale = Vector2(fs, fs)
			sprite.rotation = _age * 6.0
			sprite.modulate.a = clampf(1.0 - _age * 1.5, 0.15, 0.95)
		else:
			queue_redraw()
		if _age > 0.65:
			queue_free()

func _on_body_entered(body: Node2D) -> void:
	if not is_instance_valid(body):
		return
	var bid := body.get_instance_id()
	if _hit_ids.has(bid):
		return
	_hit_ids[bid] = true

	if body.is_in_group("cars"):
		if body.has_method("trigger_alarm") and not bool(body.get("is_destroyed")):
			body.trigger_alarm()
		if body.has_method("take_damage") and not bool(body.get("is_destroyed")):
			var car_dmg := damage * (2.0 if (is_incendiary or explosion_radius > 0.0) else 1.0)
			body.take_damage(car_dmg, global_position)
			var arena_car := get_tree().current_scene
			if arena_car and arena_car.has_method("spawn_impact_sparks"):
				arena_car.spawn_impact_sparks(global_position, direction, Color("#FDE68A"), 4)
			if is_flare:
				_detonate_flare()
				queue_free()
			elif explosion_radius > 0.0:
				_explode()
				queue_free()
			else:
				_consume_pierce()
		return

	if body.is_in_group("barricades") and body.has_method("take_damage"):
		if bool(body.get("shootable")):
			body.take_damage(damage * (2.0 if is_incendiary else 1.0))
			_consume_pierce()
		return

	if body.is_in_group("crates") and body.has_method("take_damage"):
		var crate_dmg := damage * (2.0 if (is_incendiary and bool(body.get("is_barrel"))) else 1.0)
		body.take_damage(crate_dmg)
		_consume_pierce()
		return

	if body.is_in_group("house_windows"):
		var meta: Dictionary = body.get_meta("house_window", {})
		var house: Node = meta.get("house")
		var win_idx: int = int(meta.get("index", -1))
		if is_instance_valid(house) and house.has_method("get_window_approach_points"):
			var info: Dictionary = house.get_window_approach_points(win_idx)
			var st := str(info.get("state", ""))
			var barricaded := bool(info.get("barricaded", false))
			if not barricaded and (st == "open" or st == "broken" or st == "cleared"):
				return
			if not barricaded and st == "closed" and house.has_method("damage_window"):
				house.damage_window(win_idx, maxf(damage, 40.0), global_position)
				return

	if body is StaticBody2D:
		if bounces_left > 0:
			SoundFX.play_wall_impact(true)
			_apply_ricochet_bounce(-direction)
			if bounces_left < 0:
				queue_free()
			return
		SoundFX.play_wall_impact(false)
		var arena_hit := get_tree().current_scene
		if arena_hit and arena_hit.has_method("spawn_impact_sparks"):
			arena_hit.spawn_impact_sparks(global_position, direction, Color("#FDE68A"), 4)
		if is_flare:
			_detonate_flare()
		elif explosion_radius > 0.0:
			_explode()
		queue_free()
		return

	if body.is_in_group("zombies") and body.has_method("take_damage"):
		if is_flare:
			_detonate_flare()
			queue_free()
			return
		if explosion_radius > 0.0:
			_explode()
			queue_free()
			return
		var hit_dmg: float = damage
		if bool(body.get("is_knocked_down")) and GameData.has_perk("concussive_doctrine"):
			hit_dmg *= 1.35
		body.take_damage(hit_dmg, global_position, is_crit, knockback_force, pierce, explosion_radius > 0.0, is_stealth_shot)
		if not is_flame:
			SoundFX.play("hit", 0.10, -4.5 if is_crit else -6.5, 1.14 if is_crit else 1.0)
		if is_flame and body.has_method("apply_burn"):
			body.apply_burn(3.0, maxf(10.0, damage * 0.55))
		elif is_incendiary and body.has_method("apply_burn"):
			body.apply_burn(3.0, 6.0)
		if is_cryo and str(body.get("kind")) != "cryo_boss" and body.has_method("apply_emp_slow"):
			body.apply_emp_slow(1.6)
		if is_corrosive and body.has_method("apply_corrosive"):
			body.apply_corrosive(4.0, 7.0)
		if is_concussive:
			if not bool(body.get("is_dead")) and not bool(body.get("is_knocked_down")) and body.has_method("apply_knockdown"):
				body.apply_knockdown(global_position, 1.4)
			if GameData.has_perk("concussive_doctrine"):
				_concussive_shockwave(body, hit_dmg)
		var arena_z: Node = get_tree().current_scene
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
	var cond_var: Variant = GameData.get("active_night_condition")
	var shock_mult: float = 1.20 if (cond_var != null and str(cond_var) == "emp_storm") else 1.0
	for zombie in get_tree().get_nodes_in_group("zombies"):
		if zombie == primary or not is_instance_valid(zombie):
			continue
		if zombie.global_position.distance_squared_to(primary.global_position) <= 150.0 * 150.0 and zombie.has_method("take_damage"):
			zombie.take_damage(damage * 0.4 * shock_mult, primary.global_position, false, 30.0, pierce, false)

func _concussive_shockwave(primary: Node2D, base_dmg: float) -> void:
	is_concussive = false
	for zombie in get_tree().get_nodes_in_group("zombies"):
		if zombie == primary or not is_instance_valid(zombie) or bool(zombie.get("is_dead")):
			continue
		if zombie.global_position.distance_squared_to(primary.global_position) <= 90.0 * 90.0 and zombie.has_method("take_damage"):
			zombie.take_damage(base_dmg * 0.30, primary.global_position, false, 160.0, 1, false)

func _consume_pierce() -> void:
	pierce -= 1
	if pierce <= 0:
		queue_free()

func _apply_ricochet_bounce(fallback_normal: Vector2 = Vector2.ZERO) -> void:
	bounces_left -= 1
	_bounces_used += 1
	if fallback_normal.length_squared() > 0.01:
		direction = direction.bounce(fallback_normal.normalized()).normalized()
	rotation = direction.angle()
	_hit_ids.clear()
	var arena_hit := get_tree().current_scene
	if arena_hit and arena_hit.has_method("spawn_impact_sparks"):
		arena_hit.spawn_impact_sparks(global_position, direction, Color("#38BDF8"), 4)

func _detonate_flare() -> void:
	if _flare_detonated:
		return
	_flare_detonated = true
	var radius := maxf(80.0, explosion_radius)
	var arena_scene := get_tree().current_scene if get_tree() else null
	if is_instance_valid(arena_scene) and arena_scene.has_method("emit_noise"):
		arena_scene.emit_noise(global_position, 520.0, 3)
	for z in get_tree().get_nodes_in_group("zombies"):
		if is_instance_valid(z) and z.global_position.distance_to(global_position) <= radius:
			if z.has_method("apply_burn"):
				z.apply_burn(3.5, 16.0)
			if z.has_method("take_damage"):
				z.take_damage(damage, global_position, is_crit, 80.0, pierce, true)
	if is_instance_valid(arena_scene):
		var flare_pool := Node2D.new()
		flare_pool.global_position = global_position
		flare_pool.add_to_group("flare_lights")
		var glow := PointLight2D.new()
		glow.color = Color("#FB7185")
		glow.energy = 0.9
		glow.height = 28.0
		glow.texture = UITheme.radial_light_texture()
		glow.texture_scale = 2.8
		flare_pool.add_child(glow)
		arena_scene.add_child(flare_pool)
		var tw := flare_pool.create_tween()
		tw.tween_interval(2.0)
		tw.tween_property(glow, "energy", 0.0, 0.5)
		tw.tween_callback(flare_pool.queue_free)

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
				z.take_damage(damage, global_position, is_crit, 180.0, pierce, true)
	var crates := get_tree().get_nodes_in_group("crates")
	for c in crates:
		if is_instance_valid(c) and c.global_position.distance_to(global_position) <= explosion_radius:
			if c.has_method("take_damage"):
				c.take_damage(damage)
	for car in get_tree().get_nodes_in_group("cars"):
		if is_instance_valid(car) and car.global_position.distance_to(global_position) <= explosion_radius:
			if car.has_method("take_damage"):
				car.take_damage(damage * 2.0, global_position)
	var arena := get_tree().current_scene
	if arena:
		if arena.has_method("trigger_hitstop"):
			arena.trigger_hitstop(0.032 if GameData.run_kills - kills_before >= 2 else 0.025)
		if arena.has_method("add_camera_recoil") and is_instance_valid(arena.get("player")):
			var kick_dir: Vector2 = (arena.player.global_position - global_position).normalized()
			arena.add_camera_recoil(kick_dir * 8.0)
		if arena.has_method("add_screen_shake"):
			arena.add_screen_shake(7.5)

	if is_instance_valid(arena):
		ExplosionFX.spawn_blast(arena, global_position, explosion_radius, "fire")