class_name ExplosionFX
extends Node2D

## Batched sprite-quad pixel-art explosion, fire zone & decoy VFX (zero CPUParticles2D, zero draw_circle tessellation, unshaded).

var fx_mode: String = "blast"
var fx_style: String = "fire"
var fx_radius: float = 120.0
var fx_duration: float = 0.44
var _age: float = 0.0
var _tick_accum: float = 0.0
var _redraw_accum: float = 0.0
var _tick_damage: float = 0.0
var _burn_dps: float = 0.0
var _puffs: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _flames: Array[Dictionary] = []
var _decoy_tex: Texture2D = null
var _owner_scene: Node = null

const MAX_ACTIVE_BLASTS: int = 5
const MAX_ACTIVE_FIRE_ZONES: int = 5

static var _unshaded_mat: CanvasItemMaterial = null
static var _tex_puff: Texture2D = null
static var _tex_ring: Texture2D = null
static var _tex_flame: Texture2D = null
static var _tex_pool: Texture2D = null

static func _get_unshaded_material() -> CanvasItemMaterial:
	if _unshaded_mat == null:
		_unshaded_mat = CanvasItemMaterial.new()
		_unshaded_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _unshaded_mat

static func ensure_textures() -> void:
	if _tex_puff != null:
		return
	# 1. 32x32 crisp pixel-art cloud/fireball puff (white core -> gray body -> dark rim, tintable via modulate)
	var puff_img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	puff_img.fill(Color(0, 0, 0, 0))
	for y in range(32):
		for x in range(32):
			var dx: float = (float(x) - 15.5) / 14.0
			var dy: float = (float(y) - 15.5) / 14.0
			var d: float = sqrt(dx * dx + dy * dy)
			var bump: float = 0.08 * sin(atan2(dy, dx) * 5.0 + 0.6)
			if d <= 0.94 + bump:
				if d >= 0.80 + bump:
					puff_img.set_pixel(x, y, Color(0.18, 0.18, 0.22, 0.92))
				elif d >= 0.48:
					puff_img.set_pixel(x, y, Color(0.84, 0.84, 0.88, 0.96))
				else:
					puff_img.set_pixel(x, y, Color(1.0, 1.0, 1.0, 1.0))
	_tex_puff = ImageTexture.create_from_image(puff_img)

	# 2. 64x64 crisp double-pixel shockwave ring
	var ring_img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	ring_img.fill(Color(0, 0, 0, 0))
	for y in range(64):
		for x in range(64):
			var dx: float = (float(x) - 31.5) / 30.0
			var dy: float = (float(y) - 31.5) / 30.0
			var d: float = sqrt(dx * dx + dy * dy)
			if d >= 0.86 and d <= 0.98:
				var edge_a: float = 1.0 - absf(d - 0.92) / 0.065
				ring_img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(edge_a, 0.0, 1.0)))
	_tex_ring = ImageTexture.create_from_image(ring_img)

	# 3. 16x24 pixel flame tongue sprite (white/bright inner core, tintable outer)
	var fl_img := Image.create(16, 24, false, Image.FORMAT_RGBA8)
	fl_img.fill(Color(0, 0, 0, 0))
	for y in range(24):
		var t_y: float = float(y) / 23.0  # 0 = top tip, 1 = bottom base
		var half_w: float = sin(clampf(t_y * 1.15, 0.0, 1.0) * PI * 0.82) * 6.5
		for x in range(16):
			var dx: float = absf(float(x) - 7.5)
			if dx <= half_w and t_y >= 0.08:
				if dx <= half_w * 0.48 and t_y >= 0.36 and t_y <= 0.90:
					fl_img.set_pixel(x, y, Color(1.0, 0.98, 0.72, 1.0))
				else:
					fl_img.set_pixel(x, y, Color(1.0, 0.56, 0.16, 0.92))
	_tex_flame = ImageTexture.create_from_image(fl_img)

	# 4. 64x64 soft scorched/glowing ground pool disc
	var pool_img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	pool_img.fill(Color(0, 0, 0, 0))
	for y in range(64):
		for x in range(64):
			var dx: float = (float(x) - 31.5) / 30.0
			var dy: float = (float(y) - 31.5) / 30.0
			var d: float = sqrt(dx * dx + dy * dy)
			if d <= 0.96:
				var a: float = clampf((0.96 - d) * 3.0, 0.0, 1.0) * 0.78
				var rim: bool = d >= 0.84
				pool_img.set_pixel(x, y, Color(0.95, 0.38, 0.10, a * 0.65) if rim else Color(0.14, 0.05, 0.02, a))
	_tex_pool = ImageTexture.create_from_image(pool_img)

static func get_ring_texture() -> Texture2D:
	ensure_textures()
	return _tex_ring

static func get_puff_texture() -> Texture2D:
	ensure_textures()
	return _tex_puff

func _ready() -> void:
	ensure_textures()
	light_mask = 0
	material = _get_unshaded_material()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	queue_redraw()

static func _target_layer(scene: Node, ground: bool) -> Node:
	if not is_instance_valid(scene):
		return null
	if ground:
		var props: Node = scene.get("props_layer") as Node
		if is_instance_valid(props):
			return props
	var world: Node = scene.get("world_layer") as Node
	if is_instance_valid(world):
		return world
	return scene

static func _is_low_fx() -> bool:
	return GameData.get("low_fx_mode") == true

static func spawn_blast(scene: Node, world_pos: Vector2, radius: float, style: String = "fire") -> ExplosionFX:
	if not is_instance_valid(scene):
		return null
	ensure_textures()
	var tree: SceneTree = scene.get_tree()
	if tree:
		var existing: Array = tree.get_nodes_in_group("explosion_blasts")
		while existing.size() >= MAX_ACTIVE_BLASTS:
			var oldest: Node = existing.pop_front() as Node
			if is_instance_valid(oldest):
				oldest.remove_from_group("explosion_blasts")
				oldest.queue_free()
	var fx := ExplosionFX.new()
	fx.name = "ExplosionBlast"
	fx.add_to_group("explosion_blasts")
	fx.fx_mode = "blast"
	fx.fx_style = style
	fx.fx_radius = maxf(48.0, radius)
	fx.fx_duration = 0.34 if _is_low_fx() else 0.42
	fx.global_position = world_pos
	fx.z_index = 12
	fx._init_blast_particles()
	var parent: Node = _target_layer(scene, false)
	if is_instance_valid(parent):
		parent.add_child(fx)
	return fx

static func spawn_fire_zone(scene: Node, world_pos: Vector2, radius: float, duration: float, tick_dmg: float, burn_dps: float, group_name: String = "napalm_pools") -> ExplosionFX:
	if not is_instance_valid(scene):
		return null
	ensure_textures()
	var tree: SceneTree = scene.get_tree()
	if tree:
		var existing: Array = tree.get_nodes_in_group("active_fire_zones")
		while existing.size() >= MAX_ACTIVE_FIRE_ZONES:
			var oldest: Node = existing.pop_front() as Node
			if is_instance_valid(oldest):
				oldest.remove_from_group("active_fire_zones")
				oldest.queue_free()
	var zone := ExplosionFX.new()
	zone.name = "FireZoneFX"
	zone.add_to_group("active_fire_zones")
	if not group_name.is_empty():
		zone.add_to_group(group_name)
	zone.fx_mode = "fire_zone"
	zone.fx_style = "molotov"
	zone.fx_radius = maxf(36.0, radius)
	zone.fx_duration = maxf(0.6, duration)
	zone._tick_damage = tick_dmg
	zone._burn_dps = burn_dps
	zone._owner_scene = scene
	zone.global_position = world_pos
	zone.z_index = -2
	zone._init_fire_tongues()
	var parent: Node = _target_layer(scene, true)
	if is_instance_valid(parent):
		parent.add_child(zone)
	return zone

static func spawn_decoy_fx(scene: Node, world_pos: Vector2, duration: float = 4.5) -> ExplosionFX:
	if not is_instance_valid(scene):
		return null
	ensure_textures()
	var decoy := ExplosionFX.new()
	decoy.name = "FirecrackerDecoy"
	decoy.add_to_group("noise_decoys")
	decoy.add_to_group("decoys")
	decoy.fx_mode = "decoy"
	decoy.fx_style = "decoy"
	decoy.fx_radius = 220.0
	decoy.fx_duration = maxf(0.5, duration)
	decoy._owner_scene = scene
	decoy.global_position = world_pos
	decoy.z_index = 4
	if ResourceLoader.exists("res://assets/textures/firecracker.png"):
		decoy._decoy_tex = load("res://assets/textures/firecracker.png") as Texture2D
	decoy._init_decoy_sparks()
	if "active_decoys" in scene and scene.active_decoys is Array:
		scene.active_decoys.append(decoy)
	var parent: Node = _target_layer(scene, false)
	if is_instance_valid(parent):
		parent.add_child(decoy)
	return decoy

func _init_blast_particles() -> void:
	var low: bool = _is_low_fx()
	var puff_count: int = 4 if low else 6
	var spark_count: int = 5 if low else 8
	_puffs.clear()
	_sparks.clear()
	_puffs.append({
		"dir": Vector2.ZERO,
		"dist": 0.0,
		"base_r": fx_radius * 0.34,
		"max_r": fx_radius * 0.52,
		"delay": 0.0,
		"life": 0.32,
		"smoke": false
	})
	for i in range(puff_count):
		var a: float = (TAU / float(puff_count)) * float(i) + randf_range(-0.22, 0.22)
		_puffs.append({
			"dir": Vector2.from_angle(a),
			"dist": fx_radius * randf_range(0.26, 0.62),
			"base_r": fx_radius * randf_range(0.16, 0.24),
			"max_r": fx_radius * randf_range(0.28, 0.42),
			"delay": randf_range(0.01, 0.06),
			"life": randf_range(0.26, 0.38),
			"smoke": (i % 2 == 1)
		})
	for j in range(spark_count):
		var a2: float = (TAU / float(spark_count)) * float(j) + randf_range(-0.18, 0.18)
		_sparks.append({
			"dir": Vector2.from_angle(a2),
			"speed": fx_radius * randf_range(1.2, 2.2),
			"len": randf_range(5.0, 11.0),
			"w": randf_range(2.0, 3.0),
			"life": randf_range(0.18, 0.34)
		})

func _init_fire_tongues() -> void:
	var low: bool = _is_low_fx()
	var count: int = 5 if low else 9
	_flames.clear()
	for i in range(count):
		var a: float = (TAU / float(count)) * float(i) + randf_range(-0.25, 0.25)
		var r_frac: float = 0.0 if i == 0 else randf_range(0.20, 0.76)
		_flames.append({
			"pos": Vector2.from_angle(a) * (fx_radius * r_frac),
			"phase": randf_range(0.0, TAU),
			"speed": randf_range(7.5, 12.5),
			"size": randf_range(12.0, 19.0)
		})

func _init_decoy_sparks() -> void:
	_sparks.clear()
	for i in range(8):
		var a: float = (TAU / 8.0) * float(i) + randf_range(-0.2, 0.2)
		_sparks.append({
			"dir": Vector2.from_angle(a),
			"phase": randf_range(0.0, 1.0),
			"dist": randf_range(16.0, 34.0)
		})

func _process(delta: float) -> void:
	_age += delta
	if fx_mode == "fire_zone":
		_tick_accum += delta
		if _tick_accum >= 0.5:
			_tick_accum -= 0.5
			_apply_fire_zone_tick()
	if _age >= fx_duration:
		if fx_mode == "decoy" and is_instance_valid(_owner_scene) and "active_decoys" in _owner_scene and _owner_scene.active_decoys is Array:
			_owner_scene.active_decoys.erase(self)
		queue_free()
		return
	_redraw_accum += delta
	var redraw_step: float = 0.033 if fx_mode == "blast" else 0.083
	if _redraw_accum >= redraw_step:
		_redraw_accum = 0.0
		queue_redraw()

func _apply_fire_zone_tick() -> void:
	var tree: SceneTree = get_tree()
	if not tree or (_tick_damage <= 0.0 and _burn_dps <= 0.0):
		return
	var hit_r_sq: float = (fx_radius * 1.08) * (fx_radius * 1.08)
	for z in tree.get_nodes_in_group("zombies"):
		if not is_instance_valid(z) or bool(z.get("is_dead")) or not (z is Node2D):
			continue
		if (z as Node2D).global_position.distance_squared_to(global_position) <= hit_r_sq:
			if _burn_dps > 0.0 and z.has_method("apply_burn"):
				z.apply_burn(3.0, _burn_dps)
			if _tick_damage > 0.0 and z.has_method("take_damage"):
				z.take_damage(_tick_damage, global_position, false, 0.0, 99, true)

func _palette() -> Dictionary:
	match fx_style:
		"cryo":
			return {
				"core": Color("#F0F9FF"),
				"mid": Color("#22D3EE"),
				"outer": Color("#0284C7"),
				"smoke": Color("#0F2940"),
				"ring": Color("#67E8F9"),
				"spark": Color("#BAE6FD")
			}
		"emp":
			return {
				"core": Color("#FAF5FF"),
				"mid": Color("#C084FC"),
				"outer": Color("#7E22CE"),
				"smoke": Color("#1E1B4B"),
				"ring": Color("#A855F7"),
				"spark": Color("#38BDF8")
			}
		"toxic":
			return {
				"core": Color("#ECFCCB"),
				"mid": Color("#84CC16"),
				"outer": Color("#3F6212"),
				"smoke": Color("#1A2E05"),
				"ring": Color("#A3E635"),
				"spark": Color("#D9F99D")
			}
		"molotov":
			return {
				"core": Color("#FEF9C3"),
				"mid": Color("#FB923C"),
				"outer": Color("#EA580C"),
				"smoke": Color("#291711"),
				"ring": Color("#F97316"),
				"spark": Color("#FDE047")
			}
		_:
			return {
				"core": Color("#FFFBEB"),
				"mid": Color("#F59E0B"),
				"outer": Color("#DC2626"),
				"smoke": Color("#1F2937"),
				"ring": Color("#FB923C"),
				"spark": Color("#FEF08A")
			}

func _draw() -> void:
	if _tex_puff == null:
		ensure_textures()
	if fx_mode == "blast":
		_draw_blast()
	elif fx_mode == "fire_zone":
		_draw_fire_zone()
	elif fx_mode == "decoy":
		_draw_decoy()

func _draw_blast() -> void:
	var pal: Dictionary = _palette()
	var core_col: Color = pal["core"] as Color
	var mid_col: Color = pal["mid"] as Color
	var outer_col: Color = pal["outer"] as Color
	var smoke_col: Color = pal["smoke"] as Color
	var ring_col: Color = pal["ring"] as Color
	var spark_col: Color = pal["spark"] as Color

	# 1. Expanding pixel shockwave ring (1 batched textured quad)
	var ring_t: float = clampf(_age / 0.24, 0.0, 1.0)
	if ring_t < 1.0:
		var ease_r: float = 1.0 - pow(1.0 - ring_t, 3.0)
		var cur_r: float = maxf(12.0, fx_radius * (0.20 + 0.88 * ease_r))
		draw_texture_rect(_tex_ring, Rect2(-cur_r, -cur_r, cur_r * 2.0, cur_r * 2.0), false, Color(ring_col.r, ring_col.g, ring_col.b, (1.0 - ring_t) * 0.92))

	# 2. Billowing pixel fireball & smoke puffs (batched textured quads)
	for puff in _puffs:
		var delay: float = float(puff["delay"])
		var life: float = float(puff["life"])
		if _age < delay:
			continue
		var pt: float = clampf((_age - delay) / maxf(0.01, life), 0.0, 1.0)
		if pt >= 1.0:
			continue
		var ease_p: float = 1.0 - pow(1.0 - pt, 2.2)
		var pos: Vector2 = (puff["dir"] as Vector2) * (float(puff["dist"]) * ease_p) + Vector2(0.0, -8.0 * pt)
		var rad: float = lerpf(float(puff["base_r"]), float(puff["max_r"]), ease_p) * (1.0 - 0.24 * maxf(0.0, pt - 0.55))
		var alpha: float = clampf((1.0 - pt) * 1.35, 0.0, 0.95)
		var is_smoke: bool = bool(puff["smoke"])
		var col: Color = (mid_col if pt < 0.30 and not is_smoke else outer_col).lerp(smoke_col, clampf(pt * (1.45 if is_smoke else 1.15), 0.0, 1.0))
		col.a = alpha * (0.82 if is_smoke else 0.92)
		draw_texture_rect(_tex_puff, Rect2(pos.x - rad, pos.y - rad, rad * 2.0, rad * 2.0), false, col)

	# 3. Initial white-hot flash core (first 90ms)
	if _age < 0.09:
		var ft: float = 1.0 - (_age / 0.09)
		var fr: float = fx_radius * (0.44 * ft + 0.16)
		draw_texture_rect(_tex_puff, Rect2(-fr, -fr, fr * 2.0, fr * 2.0), false, Color(core_col.r, core_col.g, core_col.b, ft * 0.95))

	# 4. Crisp shrapnel / ember streaks
	for sp in _sparks:
		var slife: float = float(sp["life"])
		if _age >= slife:
			continue
		var st: float = _age / slife
		var drag: float = 1.0 - pow(1.0 - st, 2.0)
		var dir: Vector2 = sp["dir"] as Vector2
		var head: Vector2 = dir * (float(sp["speed"]) * slife * 0.72 * drag) + Vector2(0.0, 6.0 * st * st)
		var tail: Vector2 = head - dir * (float(sp["len"]) * (1.0 - st * 0.65))
		draw_line(tail, head, Color(spark_col.r, spark_col.g, spark_col.b, (1.0 - st) * 0.95), float(sp["w"]))

func _draw_fire_zone() -> void:
	var fade_in: float = clampf(_age / 0.18, 0.0, 1.0)
	var fade_out: float = clampf((fx_duration - _age) / 0.45, 0.0, 1.0)
	var alpha: float = fade_in * fade_out
	if alpha <= 0.01:
		return
	var pr: float = fx_radius * 0.92
	draw_texture_rect(_tex_pool, Rect2(-pr, -pr, pr * 2.0, pr * 2.0), false, Color(1.0, 1.0, 1.0, alpha))

	# Flickering pixel flame sprites (batched quads)
	for fl in _flames:
		var base_p: Vector2 = fl["pos"] as Vector2
		var ph: float = float(fl["phase"]) + _age * float(fl["speed"])
		var flick: float = 0.76 + 0.24 * sin(ph)
		var fw: float = float(fl["size"]) * flick
		var fh: float = fw * 1.45
		var sway: float = cos(ph * 0.7) * 2.0
		draw_texture_rect(_tex_flame, Rect2(base_p.x - fw * 0.5 + sway, base_p.y - fh, fw, fh), false, Color(1.0, 1.0, 1.0, 0.92 * alpha))

func _draw_decoy() -> void:
	var fade: float = clampf((fx_duration - _age) / 0.35, 0.0, 1.0)
	var pulse_t: float = fmod(_age, 0.72) / 0.72
	var ring_r: float = lerpf(18.0, fx_radius, 1.0 - pow(1.0 - pulse_t, 2.0))
	draw_texture_rect(_tex_ring, Rect2(-ring_r, -ring_r, ring_r * 2.0, ring_r * 2.0), false, Color(0.98, 0.75, 0.15, (1.0 - pulse_t) * 0.58 * fade))

	var flash_on: bool = sin(_age * 26.0) >= 0.0
	if _decoy_tex != null:
		var sz: Vector2 = Vector2(24.0, 24.0)
		var mod: Color = Color(1.25, 1.15, 0.85, fade) if flash_on else Color(0.95, 0.75, 0.75, fade)
		draw_texture_rect(_decoy_tex, Rect2(-sz * 0.5, sz), false, mod)
	else:
		draw_rect(Rect2(-7.0, -4.0, 14.0, 8.0), Color("#FACC15" if flash_on else "#EF4444"))

	for sp in _sparks:
		var st: float = fmod(_age * 3.0 + float(sp["phase"]), 1.0)
		var dir: Vector2 = sp["dir"] as Vector2
		var p1: Vector2 = dir * (4.0 + float(sp["dist"]) * st)
		var p0: Vector2 = p1 - dir * 5.0
		draw_line(p0, p1, Color(1.0, 0.88, 0.25, (1.0 - st) * 0.90 * fade), 2.0)
