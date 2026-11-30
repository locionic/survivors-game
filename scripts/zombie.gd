class_name Zombie
extends CharacterBody2D

## Zombie enemy with 5 archetypes: walker, runner, bloater, spitter, boss.
## Includes doorway steering, Spitter acid projectiles, Bloater death burst, Bio-Titan slam/charge, and shared hit-flash shader.

@export var kind: String = "walker"
var max_hp: float = 32.0
var hp: float = 32.0
var speed: float = 78.0
var contact_dmg: float = 10.0
var xp_drop: float = 10.0
var gold_drop: int = 3
var is_boss: bool = false
var is_dead: bool = false

var knockback: Vector2 = Vector2.ZERO
var _dmg_cd: float = 0.0
var _spit_cd: float = 2.0
var _boss_cd: float = 3.2
var _boss_charge_t: float = 0.0
var _boss_charge_dir: Vector2 = Vector2.ZERO
var _boss_slamming: bool = false
var _anim_t: float = randf() * TAU
var _death_direction: Vector2 = Vector2.UP
var _barricade_attack_cd: float = 0.0
var _visibility_timer: float = 0.0
var _sound_ripple_timer: float = 0.0
var _target_query_timer: float = 0.0
var _cached_decoy: Node2D
var _cached_move_target: Vector2 = Vector2.ZERO
var _lured_to_decoy: bool = false
var _stuck_pos: Vector2 = Vector2.ZERO
var _stuck_timer: float = 0.0
var _stuck_nudge_timer: float = 0.0
var _stuck_side: float = 1.0
var _door_attack_house: Node2D = null
var stagger_t: float = 0.0
var is_grabbing: bool = false
var _breath_phase: float = randf() * TAU
var _step_phase: float = randf() * TAU
var _prev_step_sin: float = 0.0
var _squash_scale: Vector2 = Vector2.ONE
var _hit_lean_angle: float = 0.0
var _hit_jitter_t: float = 0.0
var _attack_telegraph_t: float = 0.0
var _attack_lunge_t: float = 0.0
var _shadow_node: Polygon2D
var _walk_sheet: Texture2D = null
var _walk_hframes: int = 1
var _hit_sheet: Texture2D = null
var _hit_sheet_timer: float = 0.0
var _last_dir: Vector2 = Vector2.DOWN
var _attack_anim_t: float = 0.0
var _boss_facing_right: bool = true

const MAX_CORPSES: int = 25
static var _corpse_pool: Array[Node2D] = []
static var _hit_shader: Shader = null

const PICKUP_SCENE: PackedScene = preload("res://scenes/pickup.tscn")
@onready var visual_pivot: Node2D = get_node_or_null("VisualPivot")
@onready var sprite: AnimatedSprite2D = get_node_or_null("VisualPivot/AnimatedSprite2D")

func _ready() -> void:
	add_to_group("zombies")
	if not sprite:
		sprite = get_node_or_null("AnimatedSprite2D")
	collision_mask |= 4
	_visibility_timer = randf_range(0.0, 0.16)
	_sound_ripple_timer = randf_range(2.0, 5.0)
	_shadow_node = UITheme.make_ground_shadow(Vector2(16.0, 6.5) * (1.55 if is_boss else 1.0), 14.0, 0.42)
	add_child(_shadow_node)
	_configure_kind()

func setup(z_kind: String, wave_num: int, danger: int) -> void:
	kind = z_kind
	_configure_kind()
	var wave_mult := 1.0 + float(wave_num - 1) * 0.22
	var danger_mult := 1.0 + float(danger) * 0.35
	max_hp *= wave_mult * danger_mult
	hp = max_hp
	speed *= 1.0 + float(danger) * 0.12

func _configure_kind() -> void:
	var sf_id := "custom_zombie"
	var tint := Color.WHITE
	scale = Vector2.ONE
	match kind:
		"walker":
			max_hp = 30.0; speed = 78.0; contact_dmg = 10.0; xp_drop = 10.0; gold_drop = 3
		"runner":
			max_hp = 18.0; speed = 148.0; contact_dmg = 8.0; xp_drop = 12.0; gold_drop = 4
			tint = Color(1.12, 0.78, 0.75)
		"bloater":
			max_hp = 68.0; speed = 58.0; contact_dmg = 16.0; xp_drop = 22.0; gold_drop = 7
			scale = Vector2(1.2, 1.2)
			tint = Color(0.84, 1.15, 0.78)
		"spitter":
			max_hp = 42.0; speed = 68.0; contact_dmg = 12.0; xp_drop = 18.0; gold_drop = 6
			tint = Color(0.78, 1.08, 1.05)
		"boss":
			is_boss = true
			max_hp = 950.0; speed = 92.0; contact_dmg = 24.0; xp_drop = 120.0; gold_drop = 45
			sf_id = "night_boss"
	hp = max_hp
	if sprite:
		_apply_zombie_spriteframes(sprite, sf_id, tint)

func _apply_zombie_spriteframes(sp: AnimatedSprite2D, sf_id: String, tint: Color = Color.WHITE) -> void:
	if sf_id == "night_boss":
		var boss_sf_path := "res://assets/textures/custom/night_boss_spriteframes.tres"
		if ResourceLoader.exists(boss_sf_path):
			sp.sprite_frames = load(boss_sf_path) as SpriteFrames
			sp.scale = Vector2(1.65, 1.65)
			sp.position = Vector2(0.0, -50.0)
			sp.flip_h = false
			sp.modulate = Color.WHITE
			sp.play("walk_right")
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		return
	var sf_path := "res://assets/textures/custom/custom_zombie_spriteframes.tres"
	if not ResourceLoader.exists(sf_path):
		sf_path = "res://assets/textures/chars/walker/walker_spriteframes.tres"
	if ResourceLoader.exists(sf_path):
		sp.sprite_frames = load(sf_path) as SpriteFrames
		var is_custom := sf_path.ends_with("custom_zombie_spriteframes.tres")
		sp.scale = Vector2.ONE if is_custom else Vector2(2.0, 2.0)
		sp.position = Vector2(0.0, -30.0 if is_custom else -24.0)
		sp.flip_h = false
		sp.modulate = tint
		sp.play("walk_down" if is_custom else "idle_down")
		if is_custom:
			sp.pause()
			sp.frame = 0
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _physics_process(delta: float) -> void:
	if is_dead:
		return
	_dmg_cd = maxf(0.0, _dmg_cd - delta)
	_barricade_attack_cd = maxf(0.0, _barricade_attack_cd - delta)
	stagger_t = maxf(0.0, stagger_t - delta)
	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if not is_instance_valid(player):
		return
	_visibility_timer -= delta
	if _visibility_timer <= 0.0:
		_visibility_timer = 0.16
		var screen_position: Vector2 = get_viewport().get_canvas_transform() * global_position
		var on_screen := Rect2(Vector2.ZERO, get_viewport_rect().size).grow(48.0).has_point(screen_position)
		visible = on_screen and player.is_world_position_visible(global_position) if player.has_method("is_world_position_visible") else on_screen
	if not visible:
		_sound_ripple_timer -= delta
		if _sound_ripple_timer <= 0.0 and global_position.distance_to(player.global_position) < 520.0:
			_sound_ripple_timer = randf_range(3.0, 6.0)
			var hud := get_tree().get_first_node_in_group("game_hud")
			if is_instance_valid(hud) and hud.has_method("add_sound_ripple"):
				hud.add_sound_ripple(global_position, UITheme.AMBER if kind != "spitter" else UITheme.CRIMSON)

	var to_p: Vector2 = player.global_position - global_position
	var distance_squared := to_p.length_squared()
	var dist: float = sqrt(distance_squared)
	var mid_attack := _boss_slamming or _boss_charge_t > 0.0 or _dmg_cd > 0.35

	# Check active Firecracker Decoy within 240px BEFORE defaulting to player!
	if not mid_attack:
		var active_decoy := _nearest_noise_decoy()
		if is_instance_valid(active_decoy):
			if not _lured_to_decoy:
				_lured_to_decoy = true
				FloatingText.spawn(global_position + Vector2(0, -24), "!", UITheme.AMBER, 15)
			_cached_decoy = active_decoy
			_cached_move_target = _get_steered_target(active_decoy.global_position)
		else:
			_lured_to_decoy = false
			_cached_decoy = null
			_target_query_timer -= delta
			if distance_squared <= 170.0 * 170.0 or _target_query_timer <= 0.0:
				_target_query_timer = 0.08 if distance_squared <= 320.0 * 320.0 else 0.25
				_cached_move_target = _get_steered_target(player.global_position)
	else:
		_cached_move_target = _get_steered_target(player.global_position)

	var to_target: Vector2 = _cached_move_target - global_position
	var decoy_dist := to_target.length()
	var dir: Vector2 = to_target.normalized() if decoy_dist > 1.0 else Vector2.ZERO
	var arena := get_tree().current_scene
	if arena and arena.has_method("get_zombie_separation") and not (is_instance_valid(_cached_decoy) and decoy_dist < 28.0):
		var sep: Vector2 = arena.get_zombie_separation(global_position, self)
		if sep.length() > 0.55:
			sep = sep.normalized() * 0.55
		for h in get_tree().get_nodes_in_group("houses"):
			if is_instance_valid(h) and h.has_method("get_door_center") and global_position.distance_to(h.get_door_center()) <= 48.0:
				sep *= 0.5
				break
		dir = (dir + sep).normalized()

	var aggro_radius := 460.0 * (1.25 if GameData.noiseRating > 50.0 else 1.0)
	if not is_instance_valid(_cached_decoy) and dist > aggro_radius:
		velocity = velocity.move_toward(knockback, 540.0 * delta)
		knockback = knockback.move_toward(Vector2.ZERO, 600.0 * delta)
		move_and_slide()
		return

	var desired_vel := Vector2.ZERO
	if stagger_t > 0.0:
		is_grabbing = false
		desired_vel = knockback
	elif is_instance_valid(_cached_decoy) and decoy_dist < 28.0:
		is_grabbing = false
		desired_vel = knockback
	elif is_instance_valid(_door_attack_house) and global_position.distance_to(_door_attack_house.get_door_center()) <= 46.0:
		is_grabbing = false
		desired_vel = knockback * 0.2
		if _barricade_attack_cd <= 0.0 and _door_attack_house.has_method("take_door_damage"):
			_door_attack_house.take_door_damage(24.0)
			_barricade_attack_cd = 0.55
	elif is_boss:
		_process_boss_attacks(delta, player, to_p, dist)
		if _boss_slamming:
			desired_vel = knockback * 0.25
		elif _boss_charge_t > 0.0:
			_boss_charge_t -= delta
			desired_vel = _boss_charge_dir * (speed * 2.7)
		else:
			desired_vel = dir * speed + knockback
	elif kind == "spitter" and dist < 240.0:
		desired_vel = knockback
		_spit_cd -= delta
		if _spit_cd <= 0.0:
			_spit_cd = 2.4
			_fire_spit_projectile(player.global_position)
	else:
		if kind == "spitter":
			_spit_cd = maxf(0.0, _spit_cd - delta)
		desired_vel = dir * speed + knockback

	# Stuck detector: nudge tangent slide & force waypoint recompute if stalled < 4px over 0.4s
	if _stuck_nudge_timer > 0.0:
		_stuck_nudge_timer = maxf(0.0, _stuck_nudge_timer - delta)
		if dir.length_squared() > 0.01 and not is_instance_valid(_door_attack_house):
			desired_vel = dir.rotated(PI * 0.42 * _stuck_side) * speed + knockback
	elif desired_vel.length() > 12.0 and stagger_t <= 0.0 and not is_instance_valid(_door_attack_house):
		_stuck_timer += delta
		if _stuck_timer >= 0.4:
			if global_position.distance_to(_stuck_pos) < 4.0:
				_stuck_side = -_stuck_side
				_stuck_nudge_timer = 0.3
				_target_query_timer = 0.0
			_stuck_pos = global_position
			_stuck_timer = 0.0
	else:
		_stuck_pos = global_position
		_stuck_timer = 0.0

	velocity = velocity.move_toward(desired_vel, 540.0 * delta)
	knockback = knockback.move_toward(Vector2.ZERO, 600.0 * delta)
	move_and_slide()
	if _barricade_attack_cd <= 0.0:
		for i in range(get_slide_collision_count()):
			var collider := get_slide_collision(i).get_collider()
			if is_instance_valid(collider) and collider.is_in_group("barricades"):
				collider.take_damage(24.0)
				_barricade_attack_cd = 0.55
				break

	if dir.length_squared() > 0.01:
		_last_dir = dir
	_animate_zombie(delta, dir)

	is_grabbing = (not is_boss and stagger_t <= 0.0 and dist < 28.0 and not is_instance_valid(_cached_decoy))
	if _attack_telegraph_t > 0.0:
		_attack_telegraph_t -= delta
		if _attack_telegraph_t <= 0.0:
			_attack_lunge_t = 0.10
			_attack_anim_t = 0.26
			_dmg_cd = 0.5
			if dist < (46.0 if is_boss else 28.0) and stagger_t <= 0.0 and player.has_method("take_damage"):
				SoundFX.play("zombie_bite", 0.10, -7.0)
				player.take_damage(contact_dmg)
	elif dist < (42.0 if is_boss else 26.0) and stagger_t <= 0.0 and _dmg_cd <= 0.0:
		_attack_telegraph_t = 0.14
		if randf() < 0.45:
			SoundFX.play("zombie_attack", 0.12, -8.0)

func _dir_suffix(v: Vector2) -> String:
	if absf(v.x) > absf(v.y):
		return "right" if v.x >= 0.0 else "left"
	return "down" if v.y >= 0.0 else "up"

func _animate_zombie(delta: float, dir: Vector2) -> void:
	_anim_t += delta
	_hit_sheet_timer = maxf(0.0, _hit_sheet_timer - delta)
	_attack_anim_t = maxf(0.0, _attack_anim_t - delta)
	if not sprite:
		return
	var spd := velocity.length()
	_squash_scale = _squash_scale.lerp(Vector2.ONE, clampf(12.0 * delta, 0.0, 1.0))
	_hit_lean_angle = lerpf(_hit_lean_angle, 0.0, clampf(14.0 * delta, 0.0, 1.0))
	if _hit_jitter_t > 0.0:
		_hit_jitter_t = maxf(0.0, _hit_jitter_t - delta)
	if _attack_lunge_t > 0.0:
		_attack_lunge_t = maxf(0.0, _attack_lunge_t - delta)

	var hop := 0.0
	var tilt := 0.0
	var lunge_off := Vector2.ZERO
	if _attack_telegraph_t > 0.0:
		lunge_off = -dir * 3.0
		tilt = -0.06 * signf(dir.x if absf(dir.x) > 0.05 else 1.0)
	elif _attack_lunge_t > 0.0:
		lunge_off = dir * 5.0
		tilt = 0.08 * signf(dir.x if absf(dir.x) > 0.05 else 1.0)

	if spd < 10.0:
		var breath_amp := 0.03 if kind == "bloater" else 0.015
		var breath := sin(_anim_t * (2.2 if kind == "bloater" else 2.8) + _breath_phase)
		if is_instance_valid(visual_pivot):
			visual_pivot.scale = Vector2(1.0 - breath * breath_amp * 0.6, 1.0 + breath * breath_amp) * _squash_scale
			visual_pivot.rotation = lerpf(visual_pivot.rotation, tilt, clampf(10.0 * delta, 0.0, 1.0))
			visual_pivot.position = Vector2(0.0, 16.0) + lunge_off
	else:
		var cadence := 7.0 if is_boss else (14.0 if kind == "runner" else (5.5 if kind == "bloater" else 11.0))
		_step_phase += delta * maxf(4.5, spd / cadence)
		var s := sin(_step_phase)
		if is_boss:
			hop = absf(s) * 2.4
			tilt += s * 0.04
			if _prev_step_sin * s <= 0.0:
				_squash_scale = Vector2(1.06, 0.94)
		elif kind == "runner":
			hop = absf(sin(_step_phase * 1.35)) * 1.6
			tilt += s * 0.03
			if _prev_step_sin * s <= 0.0:
				_squash_scale = Vector2(1.04, 0.96)
				_spawn_runner_dust()
		elif kind == "bloater":
			hop = absf(s) * 1.0
			tilt += sin(_step_phase * 0.7) * 0.04
			var swell := sin(_anim_t * 3.0 + _breath_phase) * 0.03
			_squash_scale = Vector2(1.0 - swell, 1.0 + swell)
		else:
			hop = absf(s) * 1.2
			tilt += s * 0.03
		_prev_step_sin = s
		if is_instance_valid(visual_pivot):
			var jitter := Vector2(randf_range(-2.0, 2.0), randf_range(-1.0, 1.0)) if _hit_jitter_t > 0.0 else Vector2.ZERO
			visual_pivot.position = Vector2(0.0, 16.0 - hop) + lunge_off + jitter
			visual_pivot.rotation = tilt + _hit_lean_angle
			visual_pivot.scale = _squash_scale
	if sprite.sprite_frames != null:
		if is_boss:
			if absf(velocity.x) > 6.0:
				_boss_facing_right = velocity.x >= 0.0
			var boss_anim := "walk_right" if _boss_facing_right else "walk_left"
			if sprite.sprite_frames.has_animation(boss_anim) and sprite.animation != boss_anim:
				sprite.play(boss_anim)
			if spd < 10.0 and sprite.is_playing():
				sprite.pause()
			elif spd >= 10.0 and not sprite.is_playing():
				sprite.play(boss_anim)
		else:
			var dir_str := _dir_suffix(_last_dir)
			var walk_anim := "walk_%s" % dir_str
			var state_name := "idle"
			if _hit_sheet_timer > 0.0:
				state_name = "hurt"
			elif _attack_anim_t > 0.0 or _attack_lunge_t > 0.0:
				state_name = "attack"
			elif spd >= 10.0:
				state_name = "walk"
			var anim_name := "%s_%s" % [state_name, dir_str]
			if sprite.sprite_frames.has_animation(anim_name):
				if sprite.animation != anim_name or not sprite.is_playing():
					sprite.play(anim_name)
			elif sprite.sprite_frames.has_animation(walk_anim):
				if sprite.animation != walk_anim:
					sprite.play(walk_anim)
				if spd >= 10.0 or _attack_lunge_t > 0.0 or _attack_anim_t > 0.0:
					if not sprite.is_playing():
						sprite.play(walk_anim)
				else:
					sprite.pause()
					sprite.frame = 0

	if is_instance_valid(_shadow_node):
		_shadow_node.scale = Vector2.ONE * clampf(1.0 - hop * 0.04, 0.78, 1.0)

func _spawn_runner_dust() -> void:
	var scene := get_tree().current_scene
	if not scene or get_tree().get_nodes_in_group("dust_puffs").size() >= 24:
		return
	var puff := Polygon2D.new()
	puff.add_to_group("dust_puffs")
	puff.polygon = PackedVector2Array([Vector2(-3, -2), Vector2(0, -3), Vector2(3, -2), Vector2(2, 1), Vector2(-2, 1)])
	puff.color = Color(0.58, 0.56, 0.52, 0.32)
	puff.global_position = global_position + Vector2(randf_range(-3.0, 3.0), 14.0)
	puff.z_index = -3
	scene.add_child(puff)
	var tw := puff.create_tween()
	tw.tween_property(puff, "scale", Vector2(1.5, 1.3), 0.2)
	tw.parallel().tween_property(puff, "modulate:a", 0.0, 0.2)
	tw.tween_callback(puff.queue_free)

func apply_shove(from_pos: Vector2) -> void:
	is_grabbing = false
	stagger_t = 0.90
	var push := (global_position - from_pos).normalized() * (90.0 if is_boss else 260.0)
	knockback += push
	var away := (global_position - from_pos).normalized() if from_pos != global_position else Vector2.RIGHT
	FloatingText.spawn(global_position + away * 28.0 + Vector2(0, -14), GameData.t("STAGGER", "CHOÁNG"), UITheme.CYAN, 11)

func _nearest_noise_decoy() -> Node2D:
	var nearest: Node2D = null
	var nearest_distance := INF
	for grp in ["decoys", "noise_decoys"]:
		for decoy in get_tree().get_nodes_in_group(grp):
			if not is_instance_valid(decoy):
				continue
			var max_r: float = float(decoy.get("lure_radius")) if "lure_radius" in decoy else 240.0
			var distance := global_position.distance_squared_to(decoy.global_position)
			if distance <= max_r * max_r and distance < nearest_distance:
				nearest = decoy
				nearest_distance = distance
	return nearest

func _get_steered_target(raw_target: Vector2) -> Vector2:
	_door_attack_house = null
	for h in get_tree().get_nodes_in_group("houses"):
		if not is_instance_valid(h) or not h.has_method("get_interior_rect"):
			continue
		var rect: Rect2 = h.get_interior_rect()
		var door_pt: Vector2 = h.get_door_center()
		var out_pt: Vector2 = h.get_outside_approach_point()
		var in_pt: Vector2 = h.get_inside_approach_point()
		var passable: bool = h.is_door_passable()
		var zombie_inside := rect.grow(-8.0).has_point(global_position)
		var target_inside := rect.grow(-4.0).has_point(raw_target)

		if target_inside and not zombie_inside:
			if not passable and global_position.distance_to(door_pt) <= 46.0:
				_door_attack_house = h
				return door_pt
			if absf(global_position.x - door_pt.x) <= 40.0 and global_position.y >= door_pt.y - 10.0 and global_position.y <= out_pt.y + 24.0:
				return in_pt if passable else door_pt
			var side_x := (rect.position.x - 26.0) if global_position.x < h.global_position.x else (rect.end.x + 26.0)
			if global_position.y < rect.end.y - 4.0 and global_position.x > rect.position.x - 20.0 and global_position.x < rect.end.x + 20.0 and absf(global_position.x - side_x) > 18.0:
				return Vector2(side_x, global_position.y)
			if global_position.y < out_pt.y - 10.0:
				return Vector2(side_x, out_pt.y)
			return out_pt

		if zombie_inside and not target_inside:
			if global_position.y < in_pt.y - 8.0 and absf(global_position.x - in_pt.x) > 22.0:
				return in_pt
			if not passable:
				_door_attack_house = h
				return door_pt
			if global_position.y < out_pt.y - 6.0:
				return out_pt
			return raw_target

		if not zombie_inside and not target_inside and _segment_intersects_rect(global_position, raw_target, rect.grow(12.0)):
			var pad := rect.grow(24.0)
			var corners: Array[Vector2] = [
				pad.position,
				Vector2(pad.end.x, pad.position.y),
				Vector2(pad.position.x, pad.end.y),
				pad.end
			]
			var best_corner: Vector2 = corners[0]
			var best_score: float = INF
			for c: Vector2 in corners:
				var score: float = global_position.distance_to(c) + c.distance_to(raw_target)
				if score < best_score:
					best_score = score
					best_corner = c
			return best_corner

	return raw_target

func _segment_intersects_rect(a: Vector2, b: Vector2, r: Rect2) -> bool:
	if r.has_point(a) or r.has_point(b):
		return true
	var top_l := r.position
	var top_r := Vector2(r.end.x, r.position.y)
	var bot_l := Vector2(r.position.x, r.end.y)
	var bot_r := r.end
	return (
		Geometry2D.segment_intersects_segment(a, b, top_l, top_r) != null
		or Geometry2D.segment_intersects_segment(a, b, top_r, bot_r) != null
		or Geometry2D.segment_intersects_segment(a, b, bot_r, bot_l) != null
		or Geometry2D.segment_intersects_segment(a, b, bot_l, top_l) != null
	)

func _fire_spit_projectile(target_pos: Vector2) -> void:
	var scene := get_tree().current_scene
	if not scene:
		return
	var glob := Area2D.new()
	glob.collision_layer = 0
	glob.collision_mask = 1
	glob.global_position = global_position
	glob.z_index = 6

	var cs := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = 10.0
	cs.shape = sh
	glob.add_child(cs)

	var sp := Sprite2D.new()
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists("res://assets/textures/toxic_glob.png"):
		sp.texture = load("res://assets/textures/toxic_glob.png")
		sp.scale = Vector2(1.4, 1.4)
	glob.add_child(sp)
	scene.add_child(glob)

	var dir := (target_pos - global_position).normalized()
	var dmg := contact_dmg
	glob.body_entered.connect(func(b: Node2D):
		if b.is_in_group("player") and b.has_method("take_damage"):
			b.take_damage(dmg)
			_spawn_toxic_puddle(glob.global_position)
			glob.queue_free()
	)
	var tw := glob.create_tween()
	tw.tween_property(glob, "global_position", global_position + dir * 240.0, 0.82)
	tw.tween_callback(func():
		if is_instance_valid(glob):
			_spawn_toxic_puddle(glob.global_position)
			glob.queue_free()
	)

func _spawn_toxic_puddle(pos: Vector2) -> void:
	var scene := get_tree().current_scene
	if not scene:
		return
	var puddle := Node2D.new()
	puddle.global_position = pos
	puddle.z_index = -3
	var sp := Sprite2D.new()
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists("res://assets/textures/toxic_bile_puddle.png"):
		sp.texture = load("res://assets/textures/toxic_bile_puddle.png")
		sp.scale = Vector2(1.3, 1.3)
	sp.modulate = Color(1.0, 1.0, 1.0, 0.85)
	puddle.add_child(sp)
	scene.add_child(puddle)

	for i in range(5):
		scene.get_tree().create_timer(0.65 * float(i + 1)).timeout.connect(func():
			if not is_instance_valid(puddle):
				return
			var p := get_tree().get_first_node_in_group("player")
			if is_instance_valid(p) and p.global_position.distance_to(puddle.global_position) < 34.0:
				if p.has_method("take_damage"):
					p.take_damage(6.0)
		)
	var tw := puddle.create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(puddle, "modulate:a", 0.0, 0.5)
	tw.tween_callback(puddle.queue_free)

func _process_boss_attacks(delta: float, player: Node2D, to_p: Vector2, dist: float) -> void:
	if _boss_slamming or _boss_charge_t > 0.0:
		return
	_boss_cd -= delta
	if _boss_cd > 0.0:
		return
	_boss_cd = 3.6
	if dist < 145.0:
		_boss_slamming = true
		var slam_pos := global_position
		var ring := Polygon2D.new()
		var pts := PackedVector2Array()
		for i in range(24):
			pts.append(Vector2.from_angle((TAU / 24.0) * float(i)) * 120.0)
		ring.polygon = pts
		ring.color = Color(0.94, 0.27, 0.27, 0.38)
		ring.global_position = slam_pos
		ring.z_index = -2
		get_tree().current_scene.add_child(ring)
		var tw := ring.create_tween()
		tw.tween_property(ring, "color:a", 0.72, 0.75)
		tw.tween_callback(func():
			if is_instance_valid(ring):
				ring.queue_free()
			_boss_slamming = false
			if is_dead:
				return
			SoundFX.play("explosion", 0.08, 0.0)
			var arena := get_tree().current_scene
			if arena and arena.has_method("add_screen_shake"):
				arena.add_screen_shake(12.0)
			if is_instance_valid(player) and player.global_position.distance_to(slam_pos) <= 125.0:
				if player.has_method("take_damage"):
					player.take_damage(30.0)
		)
	else:
		_boss_charge_dir = to_p.normalized() if dist > 1.0 else Vector2.RIGHT
		_boss_charge_t = 0.55
		SoundFX.play("zombie_groan", 0.1, 0.0)

func take_damage(amount: float, from_pos: Vector2 = Vector2.ZERO, is_crit: bool = false, knockback_force: float = 140.0) -> void:
	if is_dead:
		return
	hp -= amount
	if from_pos != Vector2.ZERO:
		_death_direction = (global_position - from_pos).normalized()
		var push := _death_direction * (35.0 if is_boss else knockback_force)
		knockback += push
		var arena := get_tree().current_scene
		if arena and arena.has_method("spawn_blood_decal"):
			arena.spawn_blood_decal(global_position, _death_direction)
	_squash_scale = Vector2(0.86, 1.15)
	_hit_lean_angle = (0.28 if _death_direction.x >= 0.0 else -0.28)
	_hit_jitter_t = 0.08
	_hit_sheet_timer = 0.22
	var hit_arena := get_tree().current_scene
	if hit_arena and hit_arena.has_method("trigger_hitstop"):
		hit_arena.trigger_hitstop(0.035)
	if sprite:
		if _hit_shader == null:
			_hit_shader = Shader.new()
			_hit_shader.code = "shader_type canvas_item;\nuniform float flash : hint_range(0.0, 1.0) = 0.0;\nvoid fragment() { vec4 c = texture(TEXTURE, UV); COLOR = vec4(mix(c.rgb, vec3(1.0, 0.94, 0.94), flash), c.a); }"
		if not (sprite.material is ShaderMaterial):
			var sm := ShaderMaterial.new()
			sm.shader = _hit_shader
			sprite.material = sm
		(sprite.material as ShaderMaterial).set_shader_parameter("flash", 1.0)
		var tw := create_tween()
		tw.tween_method(func(v: float): if is_instance_valid(sprite): (sprite.material as ShaderMaterial).set_shader_parameter("flash", v), 1.0, 0.0, 0.06)
	FloatingText.spawn(global_position + Vector2(0, -14), str(int(round(amount))) + ("!" if is_crit else ""), UITheme.AMBER if is_crit else Color.WHITE, 16 if is_crit else 13)
	_spawn_hit_sparks(from_pos, is_crit)
	if hp > 0.0 and randf() < 0.30:
		SoundFX.play("zombie_hurt", 0.12, -9.0)
	if hp <= 0.0:
		_die()

func _spawn_hit_sparks(from_pos: Vector2, is_crit: bool) -> void:
	var scene := get_tree().current_scene
	if not scene or get_tree().get_nodes_in_group("hit_sparks").size() >= 40:
		return
	var away := (global_position - from_pos).normalized() if from_pos != Vector2.ZERO else Vector2.UP
	var count := 4 if is_crit else 2
	for _i in range(count):
		var p := ColorRect.new()
		p.add_to_group("hit_sparks")
		p.size = Vector2(4, 4) if is_crit else Vector2(3, 3)
		p.color = Color("#EF4444") if randf() < 0.7 else Color("#84CC16")
		p.global_position = global_position
		p.z_index = 4
		scene.add_child(p)
		var vel := away.rotated(randf_range(-0.7, 0.7)) * randf_range(24.0, 62.0)
		var tw := p.create_tween()
		tw.tween_property(p, "global_position", global_position + vel, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(p, "modulate:a", 0.0, 0.22)
		tw.tween_callback(p.queue_free)

func _die() -> void:
	if is_dead:
		return
	is_dead = true
	var arena := get_tree().current_scene
	if arena and arena.has_method("_on_zombie_killed"):
		arena._on_zombie_killed()
	GameData.run_kills += 1
	GameData.total_kills += 1
	if randf() < 0.45:
		SoundFX.play("zombie_death", 0.14, -6.0)

	var scene := get_tree().current_scene
	if scene:
		if get_tree().get_nodes_in_group("blood_splats").size() < 35:
			var splat := Polygon2D.new()
			splat.add_to_group("blood_splats")
			splat.polygon = PackedVector2Array([
				Vector2(-10, -4), Vector2(-3, -11), Vector2(8, -7),
				Vector2(12, 3), Vector2(3, 10), Vector2(-9, 7)
			])
			splat.color = Color(0.28, 0.55, 0.18, 0.55) if kind == "bloater" else Color(0.55, 0.07, 0.09, 0.52)
			splat.global_position = global_position
			splat.rotation = randf() * TAU
			splat.scale = Vector2(1.8, 1.8) if is_boss else Vector2(randf_range(0.75, 1.25), randf_range(0.75, 1.25))
			splat.z_index = -3
			scene.add_child(splat)
			var stw := splat.create_tween()
			stw.tween_interval(4.5)
			stw.tween_property(splat, "modulate:a", 0.0, 1.5)
			stw.tween_callback(splat.queue_free)

		if kind == "bloater":
			_spawn_toxic_puddle(global_position)
			var pl := get_tree().get_first_node_in_group("player")
			if is_instance_valid(pl) and pl.global_position.distance_to(global_position) <= 115.0:
				if pl.has_method("take_damage"):
					pl.take_damage(20.0)
			var ring := Polygon2D.new()
			var rpts := PackedVector2Array()
			for i in range(18):
				rpts.append(Vector2.from_angle((TAU / 18.0) * float(i)) * 110.0)
			ring.polygon = rpts
			ring.color = Color(0.52, 0.80, 0.09, 0.48)
			ring.global_position = global_position
			ring.scale = Vector2(0.2, 0.2)
			ring.z_index = 5
			scene.add_child(ring)
			var rtw := ring.create_tween()
			rtw.tween_property(ring, "scale", Vector2(1.0, 1.0), 0.16)
			rtw.parallel().tween_property(ring, "modulate:a", 0.0, 0.22)
			rtw.tween_callback(ring.queue_free)

		GameData.add_gold(gold_drop)

		if is_boss or kind == "bloater" or kind == "spitter":
			if randf() < (0.65 if is_boss else 0.28):
				var material := PICKUP_SCENE.instantiate() as Pickup
				var material_ids := ["gun_parts", "gunpowder", "med_chemicals", "food_rations"]
				material.setup("material", 1.0, {"material_id": material_ids[randi() % material_ids.size()]})
				material.global_position = global_position + Vector2(randf_range(-18, 18), randf_range(-12, 12))
				scene.call_deferred("add_child", material)

		if randf() < (0.025 if not is_boss else 0.45):
			var ammo := PICKUP_SCENE.instantiate() as Pickup
			var ammo_type: String = ["9mm", "shells", "rifle"][randi() % 3]
			var amount := randi_range(2, 5) if ammo_type == "shells" else randi_range(4, 8)
			ammo.setup("ammo", amount, {"ammo_type": ammo_type})
			ammo.global_position = global_position + Vector2(10, 6)
			scene.call_deferred("add_child", ammo)

	if kind == "bloater" or is_boss:
		SoundFX.play("explosion", 0.1, -3.0)
		if scene and scene.has_method("add_screen_shake"):
			scene.add_screen_shake(12.0 if is_boss else 5.0)

	set_physics_process(false)
	collision_layer = 0
	collision_mask = 0
	is_grabbing = false
	z_index = -2
	var collision := get_node_or_null("CollisionShape2D")
	if collision:
		collision.set_deferred("disabled", true)

	_corpse_pool = _corpse_pool.filter(func(c): return is_instance_valid(c))
	_corpse_pool.append(self)
	while _corpse_pool.size() > MAX_CORPSES:
		var oldest := _corpse_pool.pop_front() as Node2D
		if is_instance_valid(oldest) and oldest != self:
			oldest.queue_free()

	var pivot_target: Node2D = visual_pivot if is_instance_valid(visual_pivot) else self
	var slide_dist := randf_range(8.0, 14.0)
	var death_tween := create_tween()
	var death_anim := "death_%s" % _dir_suffix(_last_dir)
	var has_death_anim := sprite != null and sprite.sprite_frames != null and sprite.sprite_frames.has_animation(death_anim)
	if is_boss or not has_death_anim:
		var collapse_angle := (1.48 if is_boss else 1.42) * (1.0 if _death_direction.x >= 0.0 else -1.0)
		if sprite:
			sprite.pause()
		if is_boss:
			_spawn_boss_death_burst()
		else:
			_spawn_zombie_death_burst()
		var extra_slide := 8.0 if is_boss else 4.0
		death_tween.tween_property(pivot_target, "rotation", collapse_angle, 0.34 if is_boss else 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		death_tween.parallel().tween_property(self, "global_position", global_position + _death_direction * (slide_dist + extra_slide), 0.34 if is_boss else 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		death_tween.parallel().tween_property(self, "modulate", Color(0.55, 0.50, 0.50, 0.90), 0.34 if is_boss else 0.28)
	else:
		pivot_target.rotation = 0.0
		sprite.sprite_frames.set_animation_loop(death_anim, false)
		sprite.play(death_anim)
		death_tween.tween_property(self, "global_position", global_position + _death_direction * slide_dist, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		death_tween.parallel().tween_property(self, "modulate", Color(0.55, 0.50, 0.50, 0.90), 0.28)
	death_tween.tween_interval(4.5)
	death_tween.tween_property(self, "modulate:a", 0.0, 0.8)
	death_tween.tween_callback(queue_free)

func _spawn_zombie_death_burst() -> void:
	var scene := get_tree().current_scene
	if not scene:
		return
	for _i in range(6):
		var puff := Polygon2D.new()
		puff.polygon = PackedVector2Array([Vector2(-3, -2), Vector2(0, -3), Vector2(3, -2), Vector2(2, 2), Vector2(-2, 2)])
		puff.color = Color("#DC2626") if randf() < 0.65 else Color("#64748B")
		puff.global_position = global_position + Vector2(randf_range(-6.0, 6.0), randf_range(-10.0, 4.0))
		puff.z_index = 4
		scene.add_child(puff)
		var vel := _death_direction * randf_range(14.0, 38.0) + Vector2(randf_range(-16.0, 16.0), randf_range(-18.0, 8.0))
		var tw := puff.create_tween()
		tw.tween_property(puff, "global_position", puff.global_position + vel, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(puff, "modulate:a", 0.0, 0.26)
		tw.tween_callback(puff.queue_free)

func _spawn_boss_death_burst() -> void:
	var scene := get_tree().current_scene
	if not scene:
		return
	for _i in range(10):
		var puff := Polygon2D.new()
		puff.polygon = PackedVector2Array([Vector2(-4, -3), Vector2(0, -5), Vector2(4, -3), Vector2(3, 3), Vector2(-3, 3)])
		puff.color = Color("#FB923C") if randf() < 0.55 else Color("#64748B")
		puff.global_position = global_position + Vector2(randf_range(-10.0, 10.0), randf_range(-16.0, 6.0))
		puff.z_index = 6
		scene.add_child(puff)
		var vel := Vector2.from_angle(randf() * TAU) * randf_range(26.0, 64.0) + Vector2(0.0, -18.0)
		var tw := puff.create_tween()
		tw.tween_property(puff, "global_position", puff.global_position + vel, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(puff, "scale", Vector2(1.8, 1.8), 0.42)
		tw.parallel().tween_property(puff, "modulate:a", 0.0, 0.42)
		tw.tween_callback(puff.queue_free)
