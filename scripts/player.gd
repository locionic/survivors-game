class_name Player
extends CharacterBody2D

## Survivor player with Brotato-style 6-gun orbiting/aiming rig, dash, XP/leveling, and vitals.

signal hp_changed(cur: float, max_hp: float)
signal xp_changed(cur: float, req: float, lvl: int)
signal leveled_up(new_lvl: int)
signal aim_mode_changed(mouse_aim: bool)
signal died
signal weapon_status_changed(slots: Array)

var base_max_hp: float = 100.0
var max_hp: float = 100.0
var hp: float = 100.0
var base_speed: float = 225.0

var level: int = 1
var xp: float = 0.0
var xp_req: float = 35.0

var invuln_timer: float = 0.0
var dash_timer: float = 0.0
var dash_cd: float = 0.0
var dash_dir: Vector2 = Vector2.RIGHT
var _facing: Vector2 = Vector2.RIGHT
var virtual_joy: Vector2 = Vector2.ZERO
var _anim_time: float = 0.0
var _personal_light: PointLight2D
var _flashlight: PointLight2D
var _aim_mode_mouse: bool = true
var _reload_bar: ProgressBar

var _gun_slots: Array[Dictionary] = [] # { "id": String, "tier": int, "sprite": Sprite2D, "cd": float, "recoil": float }

const BULLET_SCENE: PackedScene = preload("res://scenes/bullet.tscn")
const BIM_SCENE: PackedScene = preload("res://scenes/bim_bomb.tscn")
const PICKUP_SCENE: PackedScene = preload("res://scenes/pickup.tscn")
var _bim_regen_t: float = 0.0
var _hp_regen_t: float = 0.0
var _radar_t: float = 1.0
var _dash_ghost_t: float = 0.0
static var _hit_shader: Shader = null
@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")
@onready var magnet_area: Area2D = get_node_or_null("MagnetArea")
@onready var weapon_rig: Node2D = get_node_or_null("WeaponRig")

func _ready() -> void:
	add_to_group("player")
	add_child(UITheme.make_ground_shadow(Vector2(15.0, 7.0), 8.0, 0.36))
	_aim_mode_mouse = not OS.has_feature("mobile")
	if magnet_area:
		magnet_area.area_entered.connect(_on_magnet_entered)
	if GameData:
		GameData.arsenal_updated.connect(_rebuild_weapon_rig)
		GameData.stats_updated.connect(refresh_stats)
	_attach_flashlight()
	_create_reload_bar()
	apply_operator()

const HIT_FLASH_CODE: String = "shader_type canvas_item;\nuniform float flash : hint_range(0.0, 1.0) = 0.0;\nvoid fragment() { vec4 c = texture(TEXTURE, UV); COLOR = vec4(mix(c.rgb, vec3(1.0), flash), c.a); }"

func _attach_flashlight() -> void:
	_personal_light = PointLight2D.new()
	_personal_light.energy = 0.7
	_personal_light.color = Color("#FDE68A")
	_personal_light.texture = UITheme.radial_light_texture()
	_personal_light.texture_scale = 1.55
	add_child(_personal_light)

	_flashlight = PointLight2D.new()
	_flashlight.energy = 1.8
	_flashlight.color = Color("#FFF1C2")
	_flashlight.texture = UITheme.cone_light_texture()
	_flashlight.texture_scale = 3.2
	add_child(_flashlight)

func _update_flashlight(delta: float) -> void:
	if not is_instance_valid(_flashlight):
		return
	var movement_aim := not _aim_mode_mouse or OS.has_feature("mobile") or virtual_joy.length() > 0.1 or not Input.get_connected_joypads().is_empty()
	var aim_dir := _facing
	if not movement_aim:
		var mouse_dir := get_global_mouse_position() - global_position
		if mouse_dir.length_squared() > 16.0:
			aim_dir = mouse_dir.normalized()
	_flashlight.rotation = lerp_angle(_flashlight.rotation, aim_dir.angle(), clampf(10.0 * delta, 0.0, 1.0))

func _create_reload_bar() -> void:
	_reload_bar = ProgressBar.new()
	_reload_bar.position = Vector2(-20.0, -37.0)
	_reload_bar.size = Vector2(40.0, 5.0)
	_reload_bar.custom_minimum_size = Vector2(40.0, 5.0)
	_reload_bar.max_value = 1.0
	_reload_bar.show_percentage = false
	_reload_bar.visible = false
	_reload_bar.z_index = 12
	var fill := StyleBoxFlat.new()
	fill.bg_color = UITheme.AMBER
	fill.set_corner_radius_all(2)
	_reload_bar.add_theme_stylebox_override("fill", fill)
	var background := StyleBoxFlat.new()
	background.bg_color = Color(0.02, 0.03, 0.04, 0.8)
	background.set_corner_radius_all(2)
	_reload_bar.add_theme_stylebox_override("background", background)
	add_child(_reload_bar)

func toggle_aim_mode() -> void:
	_aim_mode_mouse = not _aim_mode_mouse
	emit_signal("aim_mode_changed", _aim_mode_mouse)

func is_mouse_aim_enabled() -> bool:
	return _aim_mode_mouse

func apply_operator() -> void:
	var op := GameData.get_operator_data()
	if sprite and ResourceLoader.exists(op["texture"]):
		sprite.texture = load(op["texture"])
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	refresh_stats()
	hp = max_hp
	emit_signal("hp_changed", hp, max_hp)
	emit_signal("xp_changed", xp, xp_req, level)
	_rebuild_weapon_rig(GameData.equipped_weapons)

func refresh_stats() -> void:
	var old_max := max_hp
	max_hp = base_max_hp + float(GameData.run_bonuses.get("max_hp_bonus", 0.0))
	if max_hp > old_max:
		hp = minf(max_hp, hp + (max_hp - old_max))
	else:
		hp = minf(hp, max_hp)
	emit_signal("hp_changed", hp, max_hp)

	if magnet_area:
		var shape := magnet_area.get_node_or_null("CollisionShape2D")
		if shape and shape.shape is CircleShape2D:
			shape.shape.radius = 125.0 * float(GameData.run_bonuses.get("magnet_mult", 1.0))

func _rebuild_weapon_rig(weapons: Array) -> void:
	if not weapon_rig:
		return
	for c in weapon_rig.get_children():
		c.queue_free()
	_gun_slots.clear()

	for i in range(weapons.size()):
		var w: Dictionary = weapons[i]
		var wdata: Dictionary = GameData.WEAPONS.get(w["id"], GameData.WEAPONS["pistol"])
		var sp := Sprite2D.new()
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if ResourceLoader.exists(wdata["texture"]):
			sp.texture = load(wdata["texture"])
		var tier := int(w.get("tier", 1))
		var base_sc := 0.46 if (sp.texture and sp.texture.get_width() >= 60) else 1.2
		var tier_sc := base_sc * (1.0 + 0.08 * float(tier - 1))
		sp.scale = Vector2(tier_sc, tier_sc)
		sp.modulate = UITheme.TIER_COLORS[clampi(tier - 1, 0, 3)].lerp(Color.WHITE, 0.48)
		weapon_rig.add_child(sp)
		_gun_slots.append({
			"id": w["id"],
			"tier": int(w.get("tier", 1)),
			"modifier": str(w.get("modifier", "")),
			"sprite": sp,
			"cd": randf_range(0.05, 0.2),
			"recoil": 0.0,
			"mag_size": int(wdata.get("mag_size", 12)),
			"ammo": int(wdata.get("mag_size", 12)),
			"reload_time": float(wdata.get("reload_time", 1.0)),
			"base_reload_time": float(wdata.get("reload_time", 1.0)),
			"reload_timer": 0.0
		})

func _physics_process(delta: float) -> void:
	if hp <= 0.0:
		return
	invuln_timer = maxf(0.0, invuln_timer - delta)
	dash_cd = maxf(0.0, dash_cd - delta)
	_hp_regen_t += delta
	if _hp_regen_t >= 1.0:
		_hp_regen_t -= 1.0
		var regen := float(GameData.run_bonuses.get("hp_regen", 0.0))
		if float(GameData.run_bonuses.get("hp_regen_inside", 0.0)) > 0.0:
			for house in get_tree().get_nodes_in_group("houses"):
				if house.has_method("is_player_inside") and house.is_player_inside():
					regen += float(GameData.run_bonuses["hp_regen_inside"])
					break
		if regen > 0.0:
			heal(regen)

	# Movement input (Keyboard + Virtual Joystick)
	var move_vec := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if virtual_joy.length() > 0.1:
		move_vec = virtual_joy

	if move_vec.length() > 0.05:
		_facing = move_vec.normalized()
		if sprite:
			sprite.flip_h = _facing.x < 0.0

	if (Input.is_action_just_pressed("dash") or Input.is_action_just_pressed("ui_accept")) and dash_cd <= 0.0:
		dash_timer = 0.20
		dash_cd = 1.8
		invuln_timer = 0.30
		dash_dir = _facing
		SoundFX.play("powerup", 0.2, -6.0)
		_spawn_dash_shockwave()
	if dash_timer > 0.0 and sprite and sprite.texture:
		_dash_ghost_t -= delta
		if _dash_ghost_t <= 0.0:
			_dash_ghost_t = 0.04
			var ghost := Sprite2D.new()
			ghost.texture = sprite.texture
			ghost.flip_h = sprite.flip_h
			ghost.scale = sprite.scale
			ghost.global_position = global_position
			ghost.modulate = Color(0.22, 0.74, 0.97, 0.45)
			ghost.z_index = 1
			get_tree().current_scene.add_child(ghost)
			var gtw := ghost.create_tween()
			gtw.tween_property(ghost, "modulate:a", 0.0, 0.16)
			gtw.tween_callback(ghost.queue_free)

	var spd := base_speed * float(GameData.run_bonuses.get("speed_mult", 1.0))
	if dash_timer > 0.0:
		dash_timer -= delta
		velocity = dash_dir * spd * 2.5
	else:
		velocity = move_vec * spd

	move_and_slide()
	_animate_body(delta, move_vec)
	_update_flashlight(delta)
	_process_weapons(delta)
	_process_bim_and_radar(delta)

func _process_bim_and_radar(delta: float) -> void:
	if GameData.bim_charges < GameData.bim_max_charges:
		_bim_regen_t += delta
		if _bim_regen_t >= 3.8:
			_bim_regen_t = 0.0
			GameData.bim_charges += 1
			GameData.emit_signal("bim_updated", GameData.equipped_bim, GameData.bim_charges, GameData.bim_max_charges)
	_radar_t -= delta
	if _radar_t <= 0.0:
		_radar_t = 6.0
		_emit_sonar_pulse()

func _emit_sonar_pulse() -> void:
	var ring := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(28):
		var a := (TAU / 28.0) * float(i)
		pts.append(Vector2.from_angle(a) * 260.0)
	ring.polygon = pts
	ring.color = Color(0.13, 0.77, 0.37, 0.14)
	ring.global_position = global_position
	ring.scale = Vector2(0.1, 0.1)
	ring.z_index = -4
	get_tree().current_scene.add_child(ring)
	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector2(1.0, 1.0), 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ring, "modulate:a", 0.0, 0.75)
	tw.tween_callback(ring.queue_free)

func throw_bim(aim_world_pos: Vector2 = Vector2.INF) -> void:
	if GameData.bim_charges <= 0 or hp <= 0.0:
		return
	GameData.bim_charges -= 1
	GameData.total_bims_thrown += 1
	GameData.emit_signal("bim_updated", GameData.equipped_bim, GameData.bim_charges, GameData.bim_max_charges)

	var target_pos := aim_world_pos
	if target_pos == Vector2.INF:
		var zombies := get_tree().get_nodes_in_group("zombies")
		var nearest := _find_nearest_target(zombies, [], 380.0)
		target_pos = nearest.global_position if is_instance_valid(nearest) else (global_position + _facing * 170.0)
	else:
		var delta_p := target_pos - global_position
		if delta_p.length() > 280.0:
			target_pos = global_position + delta_p.normalized() * 280.0

	var bdata: Dictionary = GameData.BIMS.get(GameData.equipped_bim, GameData.BIMS["molotov"])
	var bim: BimBomb = BIM_SCENE.instantiate() as BimBomb
	bim.bim_type = GameData.equipped_bim
	bim.damage = float(bdata["damage"]) * float(GameData.run_bonuses.get("throwable_mult", 1.0))
	bim.blast_radius = float(bdata["radius"])
	bim.global_position = global_position
	bim.target_pos = target_pos
	get_tree().current_scene.add_child(bim)
	GameData.add_noise(float(bdata.get("noise_rating", 0.0)))
	if GameData.equipped_bim != "firecracker":
		SoundFX.play("powerup", 0.15, -4.0)

func _unhandled_input(event: InputEvent) -> void:
	if not GameData.is_run_active or get_tree().paused:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_E:
			throw_bim(get_global_mouse_position())
		elif event.keycode == KEY_TAB:
			toggle_aim_mode()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_R:
			_reload_all()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		throw_bim(get_global_mouse_position())

func _animate_body(delta: float, move_vec: Vector2) -> void:
	_anim_time += delta
	if not sprite:
		return
	var moving := move_vec.length() > 0.05 or dash_timer > 0.0
	var base := 0.72 if (sprite.texture and sprite.texture.get_width() >= 60) else 1.0
	if moving:
		var s := sin(_anim_time * 15.0)
		sprite.position.y = -absf(s) * 4.5
		sprite.rotation = s * 0.09
		sprite.scale = Vector2(base * (1.0 + absf(s) * 0.08), base * (1.0 - absf(s) * 0.08))
	else:
		sprite.position.y = sin(_anim_time * 3.5) * 1.5
		sprite.rotation = lerpf(sprite.rotation, 0.0, 12.0 * delta)
		sprite.scale = sprite.scale.lerp(Vector2(base, base), 12.0 * delta)

func _process_weapons(delta: float) -> void:
	var n := _gun_slots.size()
	if n == 0:
		if _reload_bar:
			_reload_bar.visible = false
		emit_signal("weapon_status_changed", [])
		return
	var zombies := get_tree().get_nodes_in_group("zombies")
	var crates := get_tree().get_nodes_in_group("crates")
	var fire_mult := float(GameData.run_bonuses.get("fire_rate_mult", 1.0))
	var reload_visible := false
	var reload_progress := 0.0

	for i in range(n):
		var slot: Dictionary = _gun_slots[i]
		var wdata: Dictionary = GameData.WEAPONS[slot["id"]]
		var angle_pos := (TAU / float(n)) * float(i)
		var mount_offset := Vector2(cos(angle_pos), sin(angle_pos)) * 22.0

		var aim_dir := _facing
		var can_fire := false
		if _aim_mode_mouse:
			var cursor_delta := get_global_mouse_position() - (global_position + mount_offset)
			if cursor_delta.length_squared() > 16.0:
				aim_dir = cursor_delta.normalized()
				can_fire = cursor_delta.length() <= float(wdata["range"])
		else:
			var target := _find_nearest_target(zombies, crates, float(wdata["range"]))
			if is_instance_valid(target):
				aim_dir = (global_position + mount_offset).direction_to(target.global_position)
				can_fire = true

		slot["recoil"] = maxf(0.0, float(slot["recoil"]) - 35.0 * delta)
		var sp: Sprite2D = slot["sprite"]
		if is_instance_valid(sp):
			sp.position = mount_offset - aim_dir * float(slot["recoil"])
			sp.rotation = aim_dir.angle()
			sp.flip_v = aim_dir.x < 0.0

		slot["cd"] = float(slot["cd"]) - delta
		if float(slot["reload_timer"]) > 0.0:
			slot["reload_timer"] = maxf(0.0, float(slot["reload_timer"]) - delta)
			if float(slot["reload_timer"]) <= 0.0:
				slot["ammo"] = int(slot["mag_size"])
			else:
				reload_visible = true
				reload_progress = maxf(reload_progress, 1.0 - float(slot["reload_timer"]) / float(slot["reload_time"]))
			continue
		if int(slot["ammo"]) <= 0:
			_start_reload(slot)
			reload_visible = true
			reload_progress = 0.0
			continue
		if float(slot["cd"]) <= 0.0 and can_fire:
			_fire_gun(slot, wdata, global_position + mount_offset, aim_dir)
			slot["cd"] = maxf(0.08, float(wdata["cooldown"]) / (fire_mult * (1.0 + 0.12 * float(slot["tier"] - 1))))
	if _reload_bar:
		_reload_bar.visible = reload_visible
		_reload_bar.value = reload_progress
	var status: Array[Dictionary] = []
	for slot in _gun_slots:
		var wdata: Dictionary = GameData.WEAPONS[slot["id"]]
		status.append({
			"cooldown": maxf(0.0, float(slot["cd"])),
			"reload": float(slot["reload_timer"]),
			"reload_time": float(slot["reload_time"]),
			"fire_time": float(wdata["cooldown"])
		})
	emit_signal("weapon_status_changed", status)

func _start_reload(slot: Dictionary) -> void:
	if int(slot["ammo"]) >= int(slot["mag_size"]) or float(slot["reload_timer"]) > 0.0:
		return
	slot["reload_time"] = float(slot.get("base_reload_time", slot["reload_time"])) / maxf(0.1, float(GameData.run_bonuses.get("reload_mult", 1.0)))
	slot["reload_timer"] = float(slot["reload_time"])

func _reload_all() -> void:
	for slot in _gun_slots:
		_start_reload(slot)
	SoundFX.play("shop_buy", 0.08, -8.0)

func _find_nearest_target(zombies: Array, crates: Array, max_range: float) -> Node2D:
	var best: Node2D = null
	var best_d2 := max_range * max_range
	for z in zombies:
		if is_instance_valid(z) and not z.get("is_dead"):
			var d2 := global_position.distance_squared_to(z.global_position)
			if d2 < best_d2:
				best_d2 = d2
				best = z
	if best:
		return best
	# Also shoot crates if no zombie is closer!
	for c in crates:
		if is_instance_valid(c) and not c.get("is_broken"):
			var d2 := global_position.distance_squared_to(c.global_position)
			if d2 < best_d2:
				best_d2 = d2
				best = c
	return best

func _fire_gun(slot: Dictionary, wdata: Dictionary, muzzle_pos: Vector2, dir: Vector2) -> void:
	slot["recoil"] = 9.0
	slot["ammo"] = maxi(0, int(slot["ammo"]) - 1)

	var wid: String = slot["id"]
	var modifier := str(slot.get("modifier", ""))
	var melee_mult := float(GameData.run_bonuses.get("melee_mult", 1.0))
	if str(wdata.get("mode", "")) == "melee":
		_swing_melee(wdata, muzzle_pos, dir, melee_mult)
		return
	if float(wdata.get("noise_rating", 0.0)) > 0.0:
		GameData.add_noise(float(wdata["noise_rating"]))
		SoundFX.play(wdata["sfx"], 0.12, -7.0)
	if wid == "shotgun" or wid == "rpg":
		var arena := get_tree().current_scene
		if arena and arena.has_method("add_screen_shake"):
			arena.add_screen_shake(2.2 if wid == "shotgun" else 3.4)
	var barrel_tip := muzzle_pos + dir * 16.0
	_spawn_muzzle_flash(barrel_tip, dir, wdata["bullet_color"])
	if wid != "flamer" and wid != "rpg":
		_spawn_shell_casing(muzzle_pos, dir)

	var tier_mult := pow(1.45, float(slot["tier"] - 1))
	var modifier_damage := 1.15 if modifier == "crit_boost" else 1.0
	var dmg := float(wdata["damage"]) * tier_mult * float(GameData.run_bonuses.get("damage_mult", 1.0)) * float(GameData.run_bonuses.get("firearm_damage_mult", 1.0)) * modifier_damage
	var pellets := int(wdata["pellets"]) + int(GameData.run_bonuses.get("extra_projectiles", 0))
	var spread := deg_to_rad(float(wdata["spread_deg"]))
	var crit_chance := float(GameData.run_bonuses.get("crit_chance", 0.05)) + float(wdata.get("crit_bonus", 0.0)) + (0.15 if modifier == "crit_boost" else 0.0)
	var lifesteal := float(GameData.run_bonuses.get("lifesteal", 0.0))

	for p_idx in range(pellets):
		var b := BULLET_SCENE.instantiate()
		var offset_ang := randf_range(-spread * 0.5, spread * 0.5)
		var b_dir := dir.rotated(offset_ang)
		var is_crit := randf() < crit_chance
		b.direction = b_dir
		b.speed = float(wdata["speed"])
		b.damage = dmg * (1.75 if is_crit else 1.0)
		b.pierce = int(wdata["pierce"]) + (2 if modifier == "piercing" else 0)
		b.is_crit = is_crit
		b.is_flame = wid == "flamer" or modifier == "incendiary"
		b.chain_shock = modifier == "chain_shock"
		b.explosion_radius = float(wdata["explosion_radius"])
		b.lifesteal = lifesteal
		b.knockback_force = 260.0 if wid == "shotgun" else 140.0
		b.bullet_color = wdata["bullet_color"]
		b.global_position = barrel_tip
		b.rotation = b_dir.angle()
		get_tree().current_scene.add_child(b)

func _swing_melee(wdata: Dictionary, _muzzle_pos: Vector2, direction: Vector2, damage_mult: float) -> void:
	var radius := float(wdata.get("range", 72.0))
	var half_arc := deg_to_rad(float(wdata.get("melee_arc", 70.0)) * 0.5)
	var is_axe := str(wdata.get("id", "")) == "fire_axe"
	var arena := get_tree().current_scene
	if arena and arena.has_method("add_screen_shake") and is_axe:
		arena.add_screen_shake(2.0)
	_spawn_slash_arc(direction, radius, half_arc, Color(wdata.get("bullet_color", Color.WHITE)))
	for zombie in get_tree().get_nodes_in_group("zombies"):
		if not is_instance_valid(zombie) or zombie.get("is_dead"):
			continue
		var offset: Vector2 = zombie.global_position - global_position
		if offset.length() > radius or absf(wrapf(offset.angle() - direction.angle(), -PI, PI)) > half_arc:
			continue
		var damage := float(wdata["damage"]) * damage_mult * float(GameData.run_bonuses.get("damage_mult", 1.0))
		if zombie.has_method("take_damage"):
			zombie.take_damage(damage, global_position, randf() < 0.12, 340.0 if is_axe else (220.0 if str(wdata["id"]) == "machete" else 100.0))
	for barricade in get_tree().get_nodes_in_group("barricades"):
		if is_instance_valid(barricade) and barricade.global_position.distance_to(global_position) <= radius and barricade.has_method("take_damage"):
			barricade.take_damage(float(wdata["damage"]) * damage_mult)
	SoundFX.play("hit", 0.06, -6.0)

func _spawn_slash_arc(direction: Vector2, radius: float, half_arc: float, color: Color) -> void:
	var arc := Node2D.new()
	arc.global_position = global_position
	arc.rotation = direction.angle()
	arc.z_index = 9
	var fan := Polygon2D.new()
	var points := PackedVector2Array([Vector2.ZERO])
	for i in range(13):
		var angle := -half_arc + (2.0 * half_arc * float(i) / 12.0)
		points.append(Vector2.from_angle(angle) * radius)
	fan.polygon = points
	fan.color = Color(color.r, color.g, color.b, 0.42)
	arc.add_child(fan)
	get_tree().current_scene.add_child(arc)
	var tween := arc.create_tween()
	tween.tween_property(arc, "scale", Vector2(1.16, 1.16), 0.13)
	tween.parallel().tween_property(arc, "modulate:a", 0.0, 0.17)
	tween.tween_callback(arc.queue_free)

func drop_weapon_slot(index: int) -> void:
	var dropped := GameData.drop_weapon(index)
	if dropped.is_empty():
		return
	var pickup: Pickup = PICKUP_SCENE.instantiate() as Pickup
	pickup.setup("weapon", 1.0, {
		"weapon_id": str(dropped["id"]),
		"tier": int(dropped.get("tier", 1)),
		"modifier": str(dropped.get("modifier", ""))
	})
	pickup.pickup_lock_time = 1.5
	pickup.global_position = global_position + _facing * 28.0
	get_tree().current_scene.add_child(pickup)
	FloatingText.spawn(global_position, "WEAPON DROPPED", UITheme.AMBER, 13)

func _spawn_muzzle_flash(pos: Vector2, dir: Vector2, col: Color) -> void:
	var flash := Polygon2D.new()
	flash.polygon = PackedVector2Array([
		Vector2(0, -4), Vector2(14, 0), Vector2(0, 4), Vector2(-3, 0)
	])
	flash.color = Color(1.0, 0.96, 0.7, 0.95).lerp(col, 0.35)
	flash.global_position = pos
	flash.rotation = dir.angle()
	flash.z_index = 7
	get_tree().current_scene.add_child(flash)
	var tw := flash.create_tween()
	tw.tween_property(flash, "scale", Vector2(1.5, 1.5), 0.03)
	tw.parallel().tween_property(flash, "modulate:a", 0.0, 0.07)
	tw.tween_callback(flash.queue_free)

func _spawn_shell_casing(pos: Vector2, dir: Vector2) -> void:
	var shell := ColorRect.new()
	shell.size = Vector2(4, 2)
	shell.color = Color("#FBBF24")
	shell.global_position = pos
	shell.z_index = 4
	get_tree().current_scene.add_child(shell)
	var eject := dir.rotated(PI * 0.5 * (1.0 if randf() > 0.5 else -1.0)) * randf_range(16.0, 28.0) + Vector2(0, randf_range(-10.0, 10.0))
	var tw := shell.create_tween()
	tw.tween_property(shell, "global_position", pos + eject, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(shell, "rotation", randf_range(-4.0, 4.0), 0.24)
	tw.parallel().tween_property(shell, "modulate:a", 0.0, 0.28)
	tw.tween_callback(shell.queue_free)

func _spawn_dash_shockwave() -> void:
	for z in get_tree().get_nodes_in_group("zombies"):
		if is_instance_valid(z) and z.global_position.distance_to(global_position) < 95.0:
			if z.has_method("take_damage"):
				z.take_damage(12.0, global_position, false)

func take_damage(amount: float) -> void:
	if invuln_timer > 0.0 or hp <= 0.0:
		return
	var armor := int(GameData.run_bonuses.get("armor_bonus", 0))
	var final_dmg := maxf(1.0, amount - float(armor))
	hp = maxf(0.0, hp - final_dmg)
	invuln_timer = 0.35
	SoundFX.play("hurt", 0.1, -3.0)
	emit_signal("hp_changed", hp, max_hp)
	if sprite:
		if _hit_shader == null:
			_hit_shader = Shader.new()
			_hit_shader.code = HIT_FLASH_CODE
		if not (sprite.material is ShaderMaterial):
			var sm := ShaderMaterial.new()
			sm.shader = _hit_shader
			sprite.material = sm
		(sprite.material as ShaderMaterial).set_shader_parameter("flash", 1.0)
		var tw := create_tween()
		tw.tween_method(func(v: float): if is_instance_valid(sprite): (sprite.material as ShaderMaterial).set_shader_parameter("flash", v), 1.0, 0.0, 0.14)
	if hp <= 0.0:
		emit_signal("died")

func heal(amount: float) -> void:
	hp = minf(max_hp, hp + amount * float(GameData.run_bonuses.get("heal_mult", 1.0)))
	emit_signal("hp_changed", hp, max_hp)

func gain_xp(amount: float) -> void:
	xp += amount
	while xp >= xp_req:
		xp -= xp_req
		level += 1
		GameData.scavenged_levels += 1
		xp_req = floorf(xp_req * 1.28 + 15.0)
		GameData.run_bonuses["damage_mult"] += 0.05
		GameData.run_bonuses["max_hp_bonus"] += 5.0
		refresh_stats()
		heal(10.0)
		SoundFX.play("level_up", 0.05, -2.0)
		FloatingText.spawn(global_position + Vector2(0, -34), GameData.t("RANK UP! LV %d", "THĂNG CẤP! LV %d") % level, UITheme.AMBER, 18)
		emit_signal("leveled_up", level)
	emit_signal("xp_changed", xp, xp_req, level)

func _on_magnet_entered(area: Area2D) -> void:
	if area.is_in_group("magnetizable") and area.has_method("start_pull"):
		area.start_pull(self)
