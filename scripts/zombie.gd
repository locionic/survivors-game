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
var is_elite: bool = false
var elite_affix: String = ""
var is_dead: bool = false

var knockback: Vector2 = Vector2.ZERO
var _dmg_cd: float = 0.0
var _spit_cd: float = 2.0
var _boss_cd: float = 3.2
var _boss_charge_t: float = 0.0
var _boss_charge_windup: float = 0.0
var _boss_charge_pending_dur: float = 0.0
var _boss_charge_dir: Vector2 = Vector2.ZERO
var _boss_charge_line: Line2D = null
var _boss_slamming: bool = false
var _setup_applied: bool = false
var _applied_wave: int = 1
var _applied_danger: int = 0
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
var _window_attack_ref: Dictionary = {}
var _window_climb_t: float = 0.0
var _window_climb_start: Vector2 = Vector2.ZERO
var _window_climb_end: Vector2 = Vector2.ZERO
var _window_climb_center: Vector2 = Vector2.ZERO
var _window_climb_body: PhysicsBody2D = null
var stagger_t: float = 0.0
var is_grabbing: bool = false
var is_knocked_down: bool = false
var knockdown_t: float = 0.0
var standup_t: float = 0.0
var _prone_dir: float = 1.0
var _shove_buildup: int = 0
var _shove_buildup_t: float = 0.0
var _prone_collision_player: PhysicsBody2D = null
var _breath_phase: float = randf() * TAU
var _step_phase: float = randf() * TAU
var _prev_step_sin: float = 0.0
var _squash_scale: Vector2 = Vector2.ONE
var _hit_lean_angle: float = 0.0
var _hit_jitter_t: float = 0.0
var _in_dot_tick: bool = false
var _hit_flash_t: float = 0.0
static var _dot_particle_frame_id: int = -1
static var _dot_particle_frame_count: int = 0
var _attack_telegraph_t: float = 0.0
var _attack_lunge_t: float = 0.0
var _shadow_node: Polygon2D
var _walk_sheet: Texture2D = null
var _walk_hframes: int = 1
var _hit_sheet: Texture2D = null
var _hit_sheet_timer: float = 0.0
var _last_dir: Vector2 = Vector2.DOWN
var _last_facing_left: bool = false
var _attack_anim_t: float = 0.0
var _boss_facing_right: bool = true
var _screamer_telegraph: float = 0.0
var _screamer_pending_shriek: bool = false
var _screamer_shriek_cd: float = 0.0

enum AIState { IDLE, WANDER, INVESTIGATE, CHASE }
var ai_state: int = AIState.IDLE
var investigate_pos: Vector2 = Vector2.ZERO
var alert_target_pos: Vector2 = Vector2.ZERO
var _patrol_origin: Vector2 = Vector2.ZERO
var _wander_target: Vector2 = Vector2.ZERO
var _wander_wait: float = 0.0
var _investigate_timer: float = 0.0
var _lost_los_timer: float = 0.0
var _vision_check_timer: float = 0.0
var _can_see_player_cached: bool = false
var _noise_priority: int = 0
var _noise_lock_t: float = 0.0
var _dir_switch_hold: float = 0.0
var _facing_dir_str: String = "down"
var _vis_alpha: float = 0.0
var _target_visible: bool = false
var _alert_jolt_t: float = 0.0
var _alert_snarl_cd: float = 0.0
var is_sleeper: bool = false
var sleeper_house: HouseBuilding = null
var burn_timer: float = 0.0
var burn_dps: float = 0.0
var _cryo_melt_callout_ms: int = -2000
var _frost_armor_callout_ms: int = -2000
var _burn_tick_t: float = 0.0
var bleed_timer: float = 0.0
var bleed_dps: float = 4.0
var _bleed_tick_t: float = 0.0
var corrosive_timer: float = 0.0
var corrosive_dps: float = 0.0
var _corrosive_tick_t: float = 0.0
var _corrosive_callout_ms: int = -2000
var emp_slow_timer: float = 0.0
var _corpse_chain_depth: int = 0
var _killed_by_explosive: bool = false
var _killed_by_crit: bool = false
var _killed_by_stealth: bool = false
static var _wildfire_spreading: bool = false
static var _detonating_corpse: bool = false
static var _cryo_bursting: bool = false
static var _corpse_chain_window_ms: int = 0
static var _corpse_chain_bursts: int = 0

const MAX_CORPSES: int = 25
static var _corpse_pool: Array[Node2D] = []
static var _hit_shader: Shader = null
static var _elite_add_mat: CanvasItemMaterial = null

const PICKUP_SCENE: PackedScene = preload("res://scenes/pickup.tscn")
@onready var visual_pivot: Node2D = get_node_or_null("VisualPivot")
@onready var sprite: AnimatedSprite2D = get_node_or_null("VisualPivot/AnimatedSprite2D")

func _ready() -> void:
	add_to_group("zombies")
	if not sprite:
		sprite = get_node_or_null("AnimatedSprite2D")
	collision_mask |= 4
	_visibility_timer = randf_range(0.01, 0.10)
	_vision_check_timer = randf_range(0.02, 0.14)
	_target_query_timer = randf_range(0.02, 0.24)
	_sound_ripple_timer = randf_range(2.0, 5.0)
	_patrol_origin = global_position
	_last_dir = Vector2.from_angle(randf() * TAU)
	_facing_dir_str = _dir_suffix(_last_dir)
	ai_state = AIState.IDLE if randf() < 0.45 else AIState.WANDER
	_wander_wait = randf_range(0.6, 2.2)
	_wander_target = _pick_wander_point()
	var shadow_alpha: float = 0.52 if GameData.selected_district == "quarantine_lab" else 0.44
	_shadow_node = UITheme.make_ground_shadow(Vector2(16.0, 6.5), 14.0, shadow_alpha)
	add_child(_shadow_node)
	if _setup_applied:
		_shadow_node.scale = Vector2(1.55, 1.55) if is_boss else Vector2.ONE
		if sprite:
			_apply_zombie_spriteframes(sprite, _get_spriteframes_id())
			if is_elite:
				sprite.modulate = _get_elite_sprite_tint()
				var existing_ready_aura: Node = get_node_or_null("EliteAuraGlow")
				if existing_ready_aura is Sprite2D:
					var ready_col: Color = get_elite_affix_color()
					(existing_ready_aura as Sprite2D).modulate = Color(ready_col.r, ready_col.g, ready_col.b, 0.44)
	else:
		_configure_kind()
	var arena: Node = get_tree().current_scene if get_tree() else null
	if is_instance_valid(arena) and arena.has_method("is_world_point_visible_to_player"):
		_target_visible = arena.is_world_point_visible_to_player(global_position)
		_vis_alpha = 1.0 if _target_visible else 0.0
		modulate.a = _vis_alpha
		visible = _vis_alpha > 0.01

func setup(z_kind: String, wave_num: int, danger: int) -> void:
	kind = z_kind
	_applied_wave = maxi(1, wave_num)
	_applied_danger = maxi(0, danger)
	_configure_kind()
	var wave_mult: float = 1.0 + float(_applied_wave - 1) * (0.10 if is_boss else 0.16)
	var danger_mult: float = 1.0 + float(_applied_danger) * (0.25 if is_boss else 0.28)
	max_hp *= wave_mult * danger_mult
	hp = max_hp
	speed *= 1.0 + float(_applied_danger) * 0.10
	_setup_applied = true

func get_elite_affix_color() -> Color:
	match elite_affix:
		"cryo_shell":
			return Color("#22D3EE")
		"volatile":
			return Color("#EF4444")
		"leech_alpha":
			return Color("#10B981")
		_:
			return Color("#F59E0B")

func _get_elite_sprite_tint() -> Color:
	match elite_affix:
		"cryo_shell":
			return Color(0.86, 1.08, 1.24)
		"volatile":
			return Color(1.22, 0.84, 0.84)
		"leech_alpha":
			return Color(0.84, 1.20, 0.96)
		_:
			return Color(1.18, 1.04, 0.78)

func apply_elite_variant(forced_affix: String = "") -> void:
	if is_boss or is_elite:
		return
	is_elite = true
	var affixes: Array[String] = ["berserker", "cryo_shell", "volatile", "leech_alpha"]
	if forced_affix in affixes:
		elite_affix = forced_affix
	else:
		elite_affix = affixes[randi() % affixes.size()]
	max_hp *= 1.65
	hp = max_hp
	speed *= 1.10
	gold_drop = maxi(gold_drop + 4, int(round(float(gold_drop) * 2.5)))
	scale *= 1.12
	if elite_affix == "berserker":
		speed *= 1.15
		gold_drop += 4
	var existing_aura: Node = get_node_or_null("EliteAuraGlow")
	if is_instance_valid(existing_aura):
		existing_aura.queue_free()
	if _elite_add_mat == null:
		_elite_add_mat = CanvasItemMaterial.new()
		_elite_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var elite_glow: Sprite2D = Sprite2D.new()
	elite_glow.name = "EliteAuraGlow"
	elite_glow.texture = UITheme.radial_light_texture()
	elite_glow.material = _elite_add_mat
	var affix_col: Color = get_elite_affix_color()
	elite_glow.modulate = Color(affix_col.r, affix_col.g, affix_col.b, 0.44)
	elite_glow.scale = Vector2(0.85, 0.85)
	elite_glow.z_index = -1
	elite_glow.position = Vector2(0.0, -18.0)
	add_child(elite_glow)
	if is_instance_valid(sprite):
		sprite.modulate = _get_elite_sprite_tint()
		_apply_silhouette_material()

func _get_spriteframes_id() -> String:
	match kind:
		"breacher":
			return "zombie_breacher" if ResourceLoader.exists("res://assets/textures/custom/zombie_breacher_spriteframes.tres") else "zombie_bloater"
		"screamer":
			return "zombie_screamer" if ResourceLoader.exists("res://assets/textures/custom/zombie_screamer_spriteframes.tres") else "zombie_runner"
		"cryo_boss":
			return "cryo_boss" if ResourceLoader.exists("res://assets/textures/custom/cryo_boss_spriteframes.tres") else "night_boss"
		"juggernaut_boss":
			return "juggernaut_boss" if ResourceLoader.exists("res://assets/textures/custom/juggernaut_boss_spriteframes.tres") else "night_boss"
		"alpha", "boss":
			return "night_boss"
		_:
			return "zombie_%s" % kind

func _configure_kind() -> void:
	var sf_id: String = _get_spriteframes_id()
	scale = Vector2.ONE
	is_boss = false
	is_elite = false
	elite_affix = ""
	var old_elite_aura: Node = get_node_or_null("EliteAuraGlow")
	if is_instance_valid(old_elite_aura):
		old_elite_aura.queue_free()
	match kind:
		"walker":
			max_hp = 30.0; speed = 78.0; contact_dmg = 10.0; xp_drop = 10.0; gold_drop = 3
		"runner":
			max_hp = 18.0; speed = 148.0; contact_dmg = 8.0; xp_drop = 12.0; gold_drop = 4
		"bloater":
			max_hp = 68.0; speed = 58.0; contact_dmg = 16.0; xp_drop = 22.0; gold_drop = 7
		"spitter":
			max_hp = 42.0; speed = 68.0; contact_dmg = 12.0; xp_drop = 18.0; gold_drop = 6
		"breacher":
			max_hp = 150.0; speed = 52.0; contact_dmg = 18.0; xp_drop = 28.0; gold_drop = 9
		"screamer":
			max_hp = 22.0; speed = 118.0; contact_dmg = 7.0; xp_drop = 16.0; gold_drop = 6
		"cryo_boss":
			is_boss = true
			max_hp = 1150.0; speed = 98.0; contact_dmg = 28.0; xp_drop = 140.0; gold_drop = 52
		"juggernaut_boss":
			is_boss = true
			max_hp = 1250.0; speed = 72.0; contact_dmg = 32.0; xp_drop = 150.0; gold_drop = 55
		"alpha":
			is_boss = true
			max_hp = 260.0; speed = 104.0; contact_dmg = 16.0; xp_drop = 65.0; gold_drop = 30
		"boss":
			is_boss = true
			max_hp = 950.0; speed = 92.0; contact_dmg = 24.0; xp_drop = 120.0; gold_drop = 45
	hp = max_hp
	if is_instance_valid(_shadow_node):
		_shadow_node.scale = Vector2(1.55, 1.55) if is_boss else Vector2.ONE
	if sprite:
		_apply_zombie_spriteframes(sprite, sf_id)

func _apply_zombie_spriteframes(sp: AnimatedSprite2D, sf_id: String) -> void:
	if sf_id in ["night_boss", "juggernaut_boss", "cryo_boss"]:
		var boss_sf_path := "res://assets/textures/custom/%s_spriteframes.tres" % sf_id
		if not ResourceLoader.exists(boss_sf_path):
			boss_sf_path = "res://assets/textures/custom/night_boss_spriteframes.tres"
		if not ResourceLoader.exists(boss_sf_path):
			boss_sf_path = "res://assets/textures/custom/zombie_bloater_spriteframes.tres"
		if not ResourceLoader.exists(boss_sf_path):
			sp.visible = true
			return
		sp.sprite_frames = load(boss_sf_path) as SpriteFrames
		sp.modulate = Color.WHITE
		var existing_glow := get_node_or_null("BossBioGlow")
		if is_instance_valid(existing_glow):
			existing_glow.queue_free()
		var boss_glow := PointLight2D.new()
		boss_glow.name = "BossBioGlow"
		boss_glow.texture = UITheme.radial_light_texture()
		boss_glow.texture_scale = 1.45
		boss_glow.color = Color("#22D3EE") if kind == "cryo_boss" else (Color("#F97316") if kind == "juggernaut_boss" else Color("#4ADE80"))
		boss_glow.energy = 0.52
		boss_glow.blend_mode = Light2D.BLEND_MODE_ADD
		boss_glow.range_z_min = -20
		boss_glow.range_z_max = 250
		boss_glow.position = Vector2(0.0, -22.0)
		add_child(boss_glow)
		# Boss atlases already bake 128x128px geometry (2x standard zombie grids); crisp ~1.05x scaling preserves clean texels.
		sp.scale = Vector2(0.86, 0.86) if kind == "alpha" else (Vector2(1.08, 1.08) if kind == "juggernaut_boss" else (Vector2(1.06, 1.06) if kind == "cryo_boss" else Vector2(1.04, 1.04)))
		sp.position = Vector2(0.0, -32.0 if kind == "alpha" else -42.0)
		sp.flip_h = false
		sp.visible = true
		sp.play("walk_right")
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_apply_silhouette_material()
		return
	var sf_path := "res://assets/textures/custom/%s_spriteframes.tres" % sf_id
	if not ResourceLoader.exists(sf_path):
		push_error("Missing custom zombie SpriteFrames resource: %s" % sf_path)
		sp.visible = false
		return
	sp.sprite_frames = load(sf_path) as SpriteFrames
	sp.scale = Vector2.ONE
	sp.position = Vector2(0.0, -30.0)
	sp.flip_h = false
	var has_v2 := sp.sprite_frames != null and sp.sprite_frames.has_animation("attack_right")
	if has_v2:
		sp.modulate = Color.WHITE
		if kind == "breacher":
			sp.scale = Vector2(1.28, 1.28)
			sp.position = Vector2(0.0, -38.4)
		elif kind in ["walker", "runner"]:
			sp.scale = Vector2(1.06, 1.06)
			sp.position = Vector2(0.0, -31.8)
		else:
			sp.scale = Vector2.ONE
			sp.position = Vector2(0.0, -30.0)
	elif kind == "runner":
		sp.modulate = Color(1.55, 1.34, 1.36, 1.0)
		sp.scale = Vector2(1.06, 1.06)
		sp.position = Vector2(0.0, -31.8)
	elif kind == "screamer":
		sp.modulate = Color(1.52, 0.72, 0.78, 1.0)
	elif kind == "breacher":
		sp.modulate = Color(0.86, 0.98, 1.34, 1.0)
		sp.scale = Vector2(1.28, 1.28)
	elif kind == "spitter":
		sp.modulate = Color(1.12, 1.48, 0.94, 1.0)
	elif kind == "bloater":
		sp.modulate = Color(1.26, 1.34, 0.88, 1.0)
	else:
		sp.modulate = Color(1.24, 1.24, 1.28, 1.0)
		sp.scale = Vector2(1.06, 1.06)
		sp.position = Vector2(0.0, -31.8)
	sp.visible = true
	sp.play("walk_down")
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_apply_silhouette_material()

static func _get_hit_shader() -> Shader:
	if _hit_shader == null:
		_hit_shader = Shader.new()
		_hit_shader.code = """shader_type canvas_item;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 rim_color : source_color = vec4(0.82, 0.88, 0.96, 0.55);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.45;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (c.a > 0.15) {
		COLOR = vec4(mix(c.rgb, vec3(1.0, 0.94, 0.94), flash), c.a);
	} else if (rim_strength > 0.01) {
		float a1 = texture(TEXTURE, UV + vec2(TEXTURE_PIXEL_SIZE.x, 0.0)).a;
		float a2 = texture(TEXTURE, UV - vec2(TEXTURE_PIXEL_SIZE.x, 0.0)).a;
		float a3 = texture(TEXTURE, UV + vec2(0.0, TEXTURE_PIXEL_SIZE.y)).a;
		float a4 = texture(TEXTURE, UV - vec2(0.0, TEXTURE_PIXEL_SIZE.y)).a;
		if (max(max(a1, a2), max(a3, a4)) > 0.35) {
			COLOR = vec4(rim_color.rgb, rim_color.a * rim_strength);
		} else {
			COLOR = vec4(0.0);
		}
	} else {
		COLOR = vec4(0.0);
	}
}
"""
	return _hit_shader

func _apply_silhouette_material() -> void:
	if not is_instance_valid(sprite):
		return
	var shader: Shader = _get_hit_shader()
	var sm: ShaderMaterial = null
	var prev_flash: float = 0.0
	if sprite.material is ShaderMaterial:
		sm = sprite.material as ShaderMaterial
		var prev_val: Variant = sm.get_shader_parameter("flash")
		if prev_val is float or prev_val is int:
			prev_flash = float(prev_val)
		if sm.shader != shader:
			sm.shader = shader
	else:
		sm = ShaderMaterial.new()
		sm.shader = shader
		sprite.material = sm
	var rim_col: Color = Color("#CBD5E1", 0.58)
	var rim_str: float = 0.48
	if kind == "cryo_boss":
		rim_col = Color("#67E8F9", 0.88)
		rim_str = 0.85
	elif kind == "juggernaut_boss":
		rim_col = Color("#FB923C", 0.88)
		rim_str = 0.85
	elif kind == "boss" or kind == "alpha":
		rim_col = Color("#F43F5E", 0.88)
		rim_str = 0.85
	elif not elite_affix.is_empty():
		var affix_col: Color = get_elite_affix_color()
		rim_col = Color(affix_col.r, affix_col.g, affix_col.b, 0.80)
		rim_str = 0.78
	elif GameData.selected_district == "quarantine_lab":
		rim_col = Color("#FDE68A", 0.72)
		rim_str = 0.65
	if GameData.low_fx_mode:
		rim_str *= 0.5
	sm.set_shader_parameter("flash", prev_flash)
	sm.set_shader_parameter("rim_color", rim_col)
	sm.set_shader_parameter("rim_strength", rim_str)

func _pick_wander_point() -> Vector2:
	return _patrol_origin + Vector2.from_angle(randf() * TAU) * randf_range(38.0, 140.0)

func set_horde_sector_alert(player_pos: Vector2) -> void:
	## Biases night horde and boss spawns to hunt the player's current sector via INVESTIGATE.
	var sector := player_pos + Vector2.from_angle(randf() * TAU) * randf_range(0.0, 88.0)
	enter_investigate(sector, 2, 22.0 if is_boss else 14.0, false)

func set_dormant_sleeper(house: HouseBuilding = null) -> void:
	is_sleeper = true
	sleeper_house = house
	ai_state = AIState.IDLE
	velocity = Vector2.ZERO
	if is_instance_valid(visual_pivot):
		visual_pivot.scale = Vector2(1.06, 0.72)

func wake_sleeper(target_pos: Vector2 = Vector2.ZERO) -> void:
	if not is_sleeper or is_dead:
		return
	is_sleeper = false
	if is_instance_valid(visual_pivot):
		visual_pivot.scale = Vector2.ONE
	var p := get_tree().get_first_node_in_group("player") as Node2D
	var chase_pos := target_pos if target_pos != Vector2.ZERO else (p.global_position if is_instance_valid(p) else global_position)
	var lunge_dir := (chase_pos - global_position).normalized()
	if lunge_dir.length_squared() > 0.01:
		velocity = lunge_dir * speed * 1.85
	_alert_jolt_t = 0.25
	SoundFX.play("sleeper_wake", 0.08, -3.0)
	enter_chase(chase_pos, true)
	if visible:
		FloatingText.spawn(global_position + Vector2(0, -34), GameData.t("AMBUSH!", "PHỤC KÍCH!"), UITheme.CRIMSON, 18)

func enter_investigate(pos: Vector2, priority: int = 1, duration: float = 5.5, show_telegraph: bool = true) -> void:
	## Transitions the zombie to investigate a noise or last-seen coordinate with an amber telegraph.
	if is_dead:
		return
	var changed := ai_state != AIState.INVESTIGATE
	ai_state = AIState.INVESTIGATE
	investigate_pos = pos
	alert_target_pos = pos
	_investigate_timer = duration
	_noise_priority = priority
	_noise_lock_t = 0.45
	_target_query_timer = 0.0
	if changed and show_telegraph and visible:
		FloatingText.spawn(global_position + Vector2(0, -28), "?", UITheme.AMBER, 16)

func enter_chase(target_pos: Vector2, show_telegraph: bool = true) -> void:
	## Engages active pursuit with red alert telegraph and snarl vocalization.
	if is_dead:
		return
	var changed := ai_state != AIState.CHASE
	ai_state = AIState.CHASE
	alert_target_pos = target_pos
	_lost_los_timer = 0.0
	_can_see_player_cached = true
	if changed:
		_target_query_timer = 0.0
		_alert_jolt_t = 0.16
		_squash_scale = Vector2(0.88, 1.14)
		if show_telegraph:
			if visible:
				FloatingText.spawn(global_position + Vector2(0, -30), "!", UITheme.CRIMSON, 18)
			if _alert_snarl_cd <= 0.0:
				_alert_snarl_cd = 1.6
				SoundFX.play("zombie_groan", 0.14, -7.0)

func hear_noise(noise_pos: Vector2, radius: float, priority: int = 1) -> void:
	## Processes an audible event with closed-wall muffling and priority arbitration.
	if is_dead:
		return
	var raw_dist := global_position.distance_to(noise_pos)
	if is_sleeper:
		if raw_dist <= radius and (priority >= 2 or raw_dist <= 220.0):
			wake_sleeper(noise_pos)
		return
	if priority < 4:
		var arena := get_tree().current_scene if get_tree() else null
		if is_instance_valid(arena) and arena.has_method("has_unobstructed_sight"):
			if not arena.has_unobstructed_sight(global_position, noise_pos) and raw_dist * 1.45 > radius:
				return
	if ai_state == AIState.CHASE:
		if priority >= 2:
			alert_target_pos = noise_pos
		return
	if ai_state == AIState.INVESTIGATE and _noise_lock_t > 0.0 and priority < _noise_priority:
		return
	enter_investigate(noise_pos, priority, 10.0 if priority >= 3 else (7.0 if priority >= 2 else 5.0), true)

func _get_active_night_condition() -> String:
	var cond_val: Variant = GameData.get("active_night_condition")
	return str(cond_val) if cond_val != null else "clear_storm"

func _can_see_player(player: Node2D, dist: float, arena: Node) -> bool:
	## Checks unobstructed zombie vision cone (~210px, 65 deg half-angle; ~120px vs crouched/dark player) or 45px bump radius.
	if not is_instance_valid(player):
		return false
	var has_los: bool = true
	if is_instance_valid(arena) and arena.has_method("has_unobstructed_sight"):
		has_los = arena.has_unobstructed_sight(global_position, player.global_position)
	else:
		var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(global_position, player.global_position, 16)
		has_los = get_world_2d().direct_space_state.intersect_ray(q).is_empty()
	if not has_los:
		return false
	var fog_mult: float = 0.80 if _get_active_night_condition() == "dense_fog" else 1.0
	if dist <= 45.0 * fog_mult:
		return true
	var stealthing: bool = player.has_method("is_stealthing") and player.is_stealthing()
	var effective_range: float = 120.0 if stealthing else 210.0
	if GameData.is_night_time() and not stealthing:
		var lit_by_barrel: bool = false
		for barrel in get_tree().get_nodes_in_group("burning_barrels"):
			if is_instance_valid(barrel) and (barrel as Node2D).global_position.distance_to(player.global_position) <= 160.0:
				lit_by_barrel = true
				break
		if not lit_by_barrel:
			effective_range = 155.0
	effective_range *= fog_mult
	if dist > effective_range or dist <= 0.001:
		return false
	var forward: Vector2 = _last_dir.normalized() if _last_dir.length_squared() > 0.01 else Vector2.DOWN
	var to_player: Vector2 = (player.global_position - global_position) / dist
	return forward.dot(to_player) >= cos(deg_to_rad(65.0))

func _physics_process(delta: float) -> void:
	if is_dead:
		return
	z_index = clampi(int(global_position.y * 0.05) + 100, 1, 240)
	_dmg_cd = maxf(0.0, _dmg_cd - delta)
	_barricade_attack_cd = maxf(0.0, _barricade_attack_cd - delta)
	_screamer_shriek_cd = maxf(0.0, _screamer_shriek_cd - delta)
	_noise_lock_t = maxf(0.0, _noise_lock_t - delta)
	_alert_jolt_t = maxf(0.0, _alert_jolt_t - delta)
	_alert_snarl_cd = maxf(0.0, _alert_snarl_cd - delta)
	stagger_t = maxf(0.0, stagger_t - delta)
	if _shove_buildup_t > 0.0:
		_shove_buildup_t = maxf(0.0, _shove_buildup_t - delta)
		if _shove_buildup_t <= 0.0:
			_shove_buildup = 0
	if _hit_flash_t > 0.0:
		_hit_flash_t = maxf(0.0, _hit_flash_t - delta)
		if is_instance_valid(sprite) and sprite.material is ShaderMaterial:
			(sprite.material as ShaderMaterial).set_shader_parameter("flash", clampf(_hit_flash_t / 0.06, 0.0, 1.0))
	if burn_timer > 0.0:
		burn_timer = maxf(0.0, burn_timer - delta)
		_burn_tick_t -= delta
		if _burn_tick_t <= 0.0:
			_burn_tick_t = 0.5
			_spawn_dot_particle(Color("#FB923C"))
			_in_dot_tick = true
			take_damage(maxf(2.0, burn_dps * 0.5), global_position, false, 0.0, 99, true)
			_in_dot_tick = false
			if is_dead:
				return
	if bleed_timer > 0.0:
		bleed_timer = maxf(0.0, bleed_timer - delta)
		_bleed_tick_t -= delta
		if _bleed_tick_t <= 0.0:
			_bleed_tick_t = 0.5
			_spawn_dot_particle(Color("#DC2626"))
			_in_dot_tick = true
			take_damage(maxf(1.5, bleed_dps * 0.5), global_position, false, 0.0, 99, true)
			_in_dot_tick = false
			if is_dead:
				return
	if corrosive_timer > 0.0:
		corrosive_timer = maxf(0.0, corrosive_timer - delta)
		_corrosive_tick_t -= delta
		if _corrosive_tick_t <= 0.0:
			_corrosive_tick_t = 0.5
			_spawn_dot_particle(Color("#84CC16"))
			_in_dot_tick = true
			take_damage(maxf(2.0, corrosive_dps * 0.5), global_position, false, 0.0, 99, true)
			_in_dot_tick = false
			if is_dead:
				return
	if emp_slow_timer > 0.0:
		emp_slow_timer = maxf(0.0, emp_slow_timer - delta)
	if is_elite and elite_affix == "leech_alpha" and not is_dead and hp < max_hp and burn_timer <= 0.0 and ai_state == AIState.CHASE:
		hp = minf(max_hp, hp + max_hp * 0.045 * delta)
	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if not is_instance_valid(player):
		return
	var arena := get_tree().current_scene
	_visibility_timer -= delta
	if _visibility_timer <= 0.0:
		_visibility_timer = 0.08
		var screen_position: Vector2 = get_viewport().get_canvas_transform() * global_position
		var on_screen := Rect2(Vector2.ZERO, get_viewport_rect().size).grow(48.0).has_point(screen_position)
		if is_instance_valid(arena) and arena.has_method("is_world_point_visible_to_player"):
			_target_visible = on_screen and arena.is_world_point_visible_to_player(global_position)
		elif player.has_method("is_world_position_visible"):
			_target_visible = on_screen and player.is_world_position_visible(global_position)
		else:
			_target_visible = on_screen
	_vis_alpha = move_toward(_vis_alpha, 1.0 if _target_visible else 0.0, delta / 0.12)
	if _vis_alpha <= 0.02 and not _target_visible:
		_vis_alpha = 0.0
		modulate.a = 0.0
		visible = false
	else:
		modulate.a = _vis_alpha * (0.76 if is_sleeper else 1.0)
		visible = _vis_alpha > 0.02
	if is_instance_valid(sprite):
		sprite.visible = visible
	if is_instance_valid(_shadow_node):
		_shadow_node.visible = visible
	if is_sleeper:
		var dist_to_player := global_position.distance_to(player.global_position)
		if dist_to_player <= 68.0 and _can_see_player(player, dist_to_player, arena):
			wake_sleeper(player.global_position)
		else:
			velocity = Vector2.ZERO
			if visible:
				_animate_zombie(delta, Vector2.ZERO)
			return
	if not visible:
		_sound_ripple_timer -= delta
		if _sound_ripple_timer <= 0.0 and global_position.distance_to(player.global_position) < 520.0:
			_sound_ripple_timer = randf_range(3.0, 6.0)
			var hud := get_tree().get_first_node_in_group("game_hud")
			if is_instance_valid(hud) and hud.has_method("add_sound_ripple"):
				hud.add_sound_ripple(global_position, UITheme.AMBER if kind != "spitter" else UITheme.CRIMSON)
			if global_position.distance_to(player.global_position) < 340.0:
				SoundFX.play("zombie_step", 0.10, -14.0, 0.78 if (is_boss or kind == "breacher") else 1.0)

	var to_p: Vector2 = player.global_position - global_position
	var distance_squared := to_p.length_squared()
	var dist: float = sqrt(distance_squared)
	if _window_climb_t > 0.0:
		is_grabbing = false
		_attack_telegraph_t = 0.0
		_window_climb_t = maxf(0.0, _window_climb_t - delta)
		var frac := 1.0 - (_window_climb_t / 0.65)
		global_position = _window_climb_start.lerp(_window_climb_end, clampf(frac, 0.0, 1.0))
		if visible:
			_animate_zombie(delta, (_window_climb_end - _window_climb_start).normalized())
		if _window_climb_t <= 0.0:
			if is_instance_valid(_window_climb_body):
				remove_collision_exception_with(_window_climb_body)
			_window_climb_body = null
			apply_knockdown(_window_climb_center, 1.35)
		return
	if is_knocked_down:
		is_grabbing = false
		_attack_telegraph_t = 0.0
		_screamer_pending_shriek = false
		_set_prone_player_pass_through(true)
		z_index = maxi(1, z_index - 12)
		if dist < 34.0:
			knockdown_t = maxf(knockdown_t, 0.35)
		else:
			knockdown_t = maxf(0.0, knockdown_t - delta)
		velocity = velocity.move_toward(knockback, 620.0 * delta)
		knockback = knockback.move_toward(Vector2.ZERO, 900.0 * delta)
		move_and_slide()
		if knockdown_t <= 0.0:
			is_knocked_down = false
			standup_t = 0.45
			_set_prone_player_pass_through(false)
		if visible or is_knocked_down:
			_animate_zombie(delta, Vector2.ZERO)
		return
	if standup_t > 0.0:
		standup_t = maxf(0.0, standup_t - delta)
		is_grabbing = false
		_attack_telegraph_t = 0.0
		_screamer_pending_shriek = false
		velocity = velocity.move_toward(knockback * 0.2, 540.0 * delta)
		knockback = knockback.move_toward(Vector2.ZERO, 700.0 * delta)
		move_and_slide()
		if visible:
			_animate_zombie(delta, Vector2.ZERO)
		return
	var mid_attack: bool = _boss_slamming or _boss_charge_windup > 0.0 or _boss_charge_t > 0.0 or _dmg_cd > 0.35
	if kind == "screamer" and _screamer_pending_shriek:
		_screamer_telegraph = maxf(0.0, _screamer_telegraph - delta)
		if _screamer_telegraph <= 0.0:
			_screamer_pending_shriek = false
			_screamer_shriek_cd = 8.0
			_trigger_screamer_shriek(player, arena)

	# Check active Firecracker Decoy or CarAlarm before awareness AI.
	var active_decoy := _nearest_noise_decoy() if not mid_attack else null
	if is_instance_valid(active_decoy):
		if not _lured_to_decoy:
			_lured_to_decoy = true
			FloatingText.spawn(global_position + Vector2(0, -24), "!", UITheme.AMBER, 15)
		_cached_decoy = active_decoy
		_cached_move_target = _get_steered_target(active_decoy.global_position)
	else:
		_lured_to_decoy = false
		_cached_decoy = null
		_vision_check_timer -= delta
		if _vision_check_timer <= 0.0:
			_vision_check_timer = 0.12
			_can_see_player_cached = _can_see_player(player, dist, arena)
			if _can_see_player_cached:
				enter_chase(player.global_position)
				if kind == "screamer" and _screamer_shriek_cd <= 0.0 and _screamer_telegraph <= 0.0:
					_screamer_telegraph = 0.85
					_screamer_pending_shriek = true
					FloatingText.spawn(global_position + Vector2(0, -34), "!", UITheme.CRIMSON, 18)
		if _can_see_player_cached:
			_lost_los_timer = 0.0
			alert_target_pos = player.global_position
		elif ai_state == AIState.CHASE:
			_lost_los_timer += delta
			if _lost_los_timer >= 6.0:
				enter_investigate(alert_target_pos, 1, 4.0, true)
				_lost_los_timer = 0.0

		if ai_state == AIState.CHASE:
			_target_query_timer -= delta
			var goal_pos := player.global_position if _can_see_player_cached else alert_target_pos
			if _target_query_timer <= 0.0 or global_position.distance_squared_to(_cached_move_target) <= 28.0 * 28.0:
				_target_query_timer = 0.12 if distance_squared <= 220.0 * 220.0 else 0.28
				_cached_move_target = _get_steered_target(goal_pos)
		elif ai_state == AIState.INVESTIGATE:
			_investigate_timer -= delta
			_target_query_timer -= delta
			if _target_query_timer <= 0.0 or global_position.distance_squared_to(_cached_move_target) <= 28.0 * 28.0:
				_target_query_timer = 0.12 if global_position.distance_squared_to(investigate_pos) <= 220.0 * 220.0 else 0.24
				_cached_move_target = _get_steered_target(investigate_pos)
			if (global_position.distance_to(investigate_pos) <= 24.0 and not is_instance_valid(_door_attack_house)) or _investigate_timer <= 0.0:
				_patrol_origin = global_position
				ai_state = AIState.WANDER
				_wander_target = _pick_wander_point()
		elif ai_state == AIState.WANDER:
			_target_query_timer -= delta
			if _target_query_timer <= 0.0:
				_target_query_timer = 0.28
				_cached_move_target = _get_steered_target(_wander_target)
			if global_position.distance_to(_wander_target) <= 20.0:
				ai_state = AIState.IDLE
				_wander_wait = randf_range(1.2, 3.0)
		else:
			_wander_wait -= delta
			if _wander_wait <= 0.0:
				_wander_target = _pick_wander_point()
				ai_state = AIState.WANDER

	var to_target: Vector2 = _cached_move_target - global_position
	var decoy_dist := to_target.length()
	var dir: Vector2 = to_target.normalized() if decoy_dist > 1.0 else Vector2.ZERO
	if not is_instance_valid(_cached_decoy) and ai_state == AIState.IDLE:
		dir = Vector2.ZERO
	elif not is_instance_valid(_cached_decoy) and (ai_state == AIState.WANDER or ai_state == AIState.INVESTIGATE):
		pass
	if arena and arena.has_method("get_zombie_separation") and dir.length_squared() > 0.01 and not (is_instance_valid(_cached_decoy) and decoy_dist < 28.0):
		var sep: Vector2 = arena.get_zombie_separation(global_position, self)
		if sep.length_squared() > 0.0001:
			if sep.length() > 0.55:
				sep = sep.normalized() * 0.55
			dir = (dir + sep).normalized()
	if is_instance_valid(player) and stagger_t <= 0.0:
		var p_off := global_position - player.global_position
		var p_dist := p_off.length()
		if p_dist < 24.0 and p_dist > 0.01:
			dir = (p_off / p_dist) * 1.2

	var move_speed: float = speed * (0.55 if emp_slow_timer > 0.0 else 1.0)
	if not is_instance_valid(_cached_decoy):
		if ai_state == AIState.IDLE:
			move_speed = 0.0
		elif ai_state == AIState.WANDER:
			move_speed = speed * 0.38
		elif ai_state == AIState.INVESTIGATE:
			move_speed = speed * (0.92 if _noise_priority >= 3 else 0.80)
	if _get_active_night_condition() == "blood_moon":
		move_speed *= 1.15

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
			if kind == "breacher" or kind == "juggernaut_boss":
				SoundFX.play("barricade_smash", 0.14, -6.0)
				if is_instance_valid(arena):
					if arena.has_method("trigger_hitstop"):
						arena.trigger_hitstop(0.026 if kind == "breacher" else 0.034)
					if arena.has_method("add_camera_recoil"):
						var smash_dir: Vector2 = (_door_attack_house.get_door_center() - global_position).normalized()
						arena.add_camera_recoil(smash_dir * (6.5 if kind == "breacher" else 10.0))
					if arena.has_method("add_screen_shake"):
						arena.add_screen_shake(4.5 if kind == "breacher" else 7.5)
			_door_attack_house.take_door_damage(85.0 if kind == "juggernaut_boss" else (52.0 if kind == "breacher" else 24.0), self)
			_barricade_attack_cd = 0.75
	elif not _window_attack_ref.is_empty():
		var wh: Node2D = _window_attack_ref.get("house")
		var widx: int = int(_window_attack_ref.get("index", -1))
		if is_instance_valid(wh) and wh.has_method("get_window_approach_points"):
			var winfo: Dictionary = wh.get_window_approach_points(widx)
			var w_center: Vector2 = winfo.get("center", global_position)
			var w_passable: bool = bool(winfo.get("passable", false))
			var d_win := global_position.distance_to(w_center)
			if w_passable and not is_boss and d_win <= 34.0:
				var wrect: Rect2 = wh.get_interior_rect()
				var z_inside := wrect.has_point(global_position)
				_window_climb_start = global_position
				_window_climb_end = winfo["outside"] if z_inside else winfo["inside"]
				_window_climb_center = w_center
				_window_climb_t = 0.65
				var wins: Array = wh.get_windows()
				if widx >= 0 and widx < wins.size():
					var wb: PhysicsBody2D = wins[widx].get("body")
					if is_instance_valid(wb):
						add_collision_exception_with(wb)
						_window_climb_body = wb
				_window_attack_ref = {}
				is_grabbing = false
				desired_vel = Vector2.ZERO
			elif not w_passable and d_win <= 42.0:
				is_grabbing = false
				desired_vel = knockback * 0.2
				if _barricade_attack_cd <= 0.0 and wh.has_method("damage_window"):
					if kind == "breacher" or kind == "juggernaut_boss":
						SoundFX.play("barricade_smash", 0.14, -6.0)
						if is_instance_valid(arena):
							if arena.has_method("trigger_hitstop"):
								arena.trigger_hitstop(0.026 if kind == "breacher" else 0.034)
							if arena.has_method("add_camera_recoil"):
								var w_smash_dir: Vector2 = (w_center - global_position).normalized()
								arena.add_camera_recoil(w_smash_dir * (6.5 if kind == "breacher" else 10.0))
							if arena.has_method("add_screen_shake"):
								arena.add_screen_shake(4.5 if kind == "breacher" else 7.5)
					wh.damage_window(widx, 85.0 if kind == "juggernaut_boss" else (52.0 if kind == "breacher" else 24.0), global_position, self)
					_barricade_attack_cd = 0.75
			else:
				desired_vel = dir * move_speed + knockback
		else:
			_window_attack_ref = {}
			desired_vel = dir * move_speed + knockback
	elif is_boss and ai_state == AIState.CHASE:
		_process_boss_attacks(delta, player, to_p, dist)
		if _boss_slamming:
			desired_vel = knockback * 0.25
		elif _boss_charge_windup > 0.0:
			_boss_charge_windup = maxf(0.0, _boss_charge_windup - delta)
			desired_vel = knockback * 0.15
			if _boss_charge_windup <= 0.0:
				if is_instance_valid(_boss_charge_line):
					_boss_charge_line.queue_free()
				_boss_charge_line = null
				_boss_charge_t = _boss_charge_pending_dur
				if kind == "juggernaut_boss":
					SoundFX.play("juggernaut_charge", 0.10, -4.0)
				elif kind == "cryo_boss":
					SoundFX.play("zombie_groan", 0.10, -2.0, 1.18)
				else:
					SoundFX.play("zombie_groan", 0.1, 0.0)
		elif _boss_charge_t > 0.0:
			_boss_charge_t -= delta
			var charge_mult: float = 2.25 if kind == "alpha" else 2.45
			desired_vel = _boss_charge_dir * (speed * charge_mult)
		else:
			desired_vel = dir * move_speed + knockback
	elif kind == "spitter" and ai_state == AIState.CHASE and dist < 240.0 and _can_see_player_cached:
		desired_vel = knockback
		_spit_cd -= delta
		if _spit_cd <= 0.0:
			_spit_cd = 2.4
			_fire_spit_projectile(player.global_position)
	else:
		if kind == "spitter":
			_spit_cd = maxf(0.0, _spit_cd - delta)
		desired_vel = dir * move_speed + knockback

	# Stuck detector: nudge tangent slide & force waypoint recompute if stalled < 4px over 0.4s
	if _stuck_nudge_timer > 0.0:
		_stuck_nudge_timer = maxf(0.0, _stuck_nudge_timer - delta)
		if dir.length_squared() > 0.01 and not is_instance_valid(_door_attack_house) and _window_attack_ref.is_empty():
			desired_vel = dir.rotated(PI * 0.42 * _stuck_side) * speed + knockback
	elif desired_vel.length() > 12.0 and stagger_t <= 0.0 and not is_instance_valid(_door_attack_house) and _window_attack_ref.is_empty():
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
	var min_p_sep := 42.0 if is_boss else 26.0
	var p_delta := global_position - player.global_position
	var p_len_sq := p_delta.length_squared()
	if p_len_sq > 0.001 and p_len_sq < min_p_sep * min_p_sep:
		var p_len := sqrt(p_len_sq)
		global_position += (p_delta / p_len) * ((min_p_sep - p_len) * 0.35)
	if _barricade_attack_cd <= 0.0:
		for i in range(get_slide_collision_count()):
			var collider := get_slide_collision(i).get_collider()
			if is_instance_valid(collider) and collider.is_in_group("barricades"):
				if (kind == "breacher" or kind == "juggernaut_boss") and is_instance_valid(arena):
					SoundFX.play("barricade_smash", 0.14, -6.0)
					if arena.has_method("trigger_hitstop"):
						arena.trigger_hitstop(0.026 if kind == "breacher" else 0.034)
					if arena.has_method("add_camera_recoil"):
						var smash_dir: Vector2 = (collider.global_position - global_position).normalized()
						arena.add_camera_recoil(smash_dir * (6.5 if kind == "breacher" else 10.0))
					if arena.has_method("add_screen_shake"):
						arena.add_screen_shake(4.5 if kind == "breacher" else 7.5)
				collider.take_damage(85.0 if kind == "juggernaut_boss" else (52.0 if kind == "breacher" else 24.0), self)
				_barricade_attack_cd = 0.75
				break

	if dir.length_squared() > 0.01:
		_last_dir = dir
	if visible:
		_animate_zombie(delta, dir)

	is_grabbing = (not is_boss and stagger_t <= 0.0 and dist < 36.0 and not is_instance_valid(_cached_decoy))
	if _attack_telegraph_t > 0.0:
		_attack_telegraph_t -= delta
		if _attack_telegraph_t <= 0.0:
			_attack_lunge_t = 0.10
			_attack_anim_t = 0.26
			_dmg_cd = 0.5
			if dist < (60.0 if is_boss else 40.0) and stagger_t <= 0.0 and player.has_method("take_damage"):
				SoundFX.play("zombie_bite", 0.10, -7.0)
				player.take_damage(contact_dmg)
				if is_elite and elite_affix == "leech_alpha" and not is_dead:
					hp = minf(max_hp, hp + 25.0)
					FloatingText.spawn(global_position + Vector2(0.0, -34.0), GameData.t("SIPHON!", "HÚT MÁU!"), Color("#10B981"), 13)
	elif dist < (54.0 if is_boss else 36.0) and stagger_t <= 0.0 and _dmg_cd <= 0.0:
		_attack_telegraph_t = 0.14
		if randf() < 0.45:
			SoundFX.play("zombie_attack", 0.12, -8.0)

func _trigger_screamer_shriek(player: Node2D, arena: Node) -> void:
	var ring := Polygon2D.new()
	ring.polygon = PackedVector2Array([
		Vector2(-12, 0), Vector2(0, -12), Vector2(12, 0), Vector2(0, 12)
	])
	ring.color = Color(0.95, 0.16, 0.16, 0.55)
	ring.global_position = global_position
	ring.z_index = 4
	get_tree().current_scene.add_child(ring)
	var tween := ring.create_tween()
	tween.tween_property(ring, "scale", Vector2(44.0, 44.0), 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(ring, "color:a", 0.0, 0.55)
	tween.tween_callback(ring.queue_free)
	SoundFX.play("screamer_shriek", 0.12, -3.0)
	if is_instance_valid(player) and player.has_method("add_panic_spike") and global_position.distance_to(player.global_position) <= 520.0:
		player.add_panic_spike(0.30)
	if is_instance_valid(arena) and arena.has_method("emit_noise"):
		arena.emit_noise(global_position, 520.0, 4)
	for other in get_tree().get_nodes_in_group("zombies"):
		if not is_instance_valid(other) or other == self or other.get("is_dead"):
			continue
		if global_position.distance_to(other.global_position) <= 520.0 and other.has_method("enter_chase"):
			other.enter_chase(player.global_position)

func _dir_suffix(v: Vector2) -> String:
	if absf(v.x) > absf(v.y):
		return "right" if v.x >= 0.0 else "left"
	return "down" if v.y >= 0.0 else "up"

func _resolve_dir_str(v: Vector2, delta: float) -> String:
	## Applies orthogonal facing hysteresis (~0.08s) so diagonal pathing never flickers directions.
	_dir_switch_hold = maxf(0.0, _dir_switch_hold - delta)
	var candidate := _dir_suffix(v)
	if candidate == _facing_dir_str:
		return _facing_dir_str
	var same_axis := (candidate in ["left", "right"] and _facing_dir_str in ["left", "right"]) or (candidate in ["up", "down"] and _facing_dir_str in ["up", "down"])
	if same_axis:
		_facing_dir_str = candidate
		return _facing_dir_str
	if _dir_switch_hold > 0.0 or absf(absf(v.x) - absf(v.y)) < 0.14:
		return _facing_dir_str
	_facing_dir_str = candidate
	_dir_switch_hold = 0.08
	return _facing_dir_str

func _is_single_pose_frames(sf: SpriteFrames) -> bool:
	if sf == null:
		return false
	if not sf.has_animation("walk_left") or not sf.has_animation("walk_right"):
		return true
	return sf.get_frame_texture("walk_left", 0) == sf.get_frame_texture("walk_right", 0)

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
	var breath := 0.0
	var lunge_off := Vector2.ZERO
	var screamer_swell := Vector2.ONE
	var screamer_tremble := Vector2.ZERO
	if kind == "screamer" and _screamer_pending_shriek and _screamer_telegraph > 0.0:
		var tel_frac := 1.0 - clampf(_screamer_telegraph / 0.85, 0.0, 1.0)
		var pulse := 1.0 + 0.12 * tel_frac + sin(_anim_t * 28.0) * 0.04
		screamer_swell = Vector2(pulse, pulse)
		screamer_tremble = Vector2(randf_range(-1.8, 1.8), randf_range(-1.2, 1.2))
	if _attack_telegraph_t > 0.0:
		lunge_off = -dir * 3.0
		tilt = -0.06 * signf(dir.x if absf(dir.x) > 0.05 else 1.0)
	elif _attack_lunge_t > 0.0:
		lunge_off = dir * 5.0
		tilt = 0.08 * signf(dir.x if absf(dir.x) > 0.05 else 1.0)
	elif _alert_jolt_t > 0.0:
		hop = 3.0 * (_alert_jolt_t / 0.16)

	var moving := spd >= 10.0 and not is_sleeper and not is_knocked_down and standup_t <= 0.0
	if is_sleeper:
		breath = sin(_anim_t * 1.4 + _breath_phase)
		if is_instance_valid(visual_pivot):
			visual_pivot.scale = Vector2(1.08 - breath * 0.015, 0.72 + breath * 0.015)
			visual_pivot.rotation = deg_to_rad(6.0)
			visual_pivot.position = Vector2(0.0, 20.0)
	elif is_knocked_down:
		if is_instance_valid(visual_pivot):
			var jitter := Vector2(randf_range(-2.0, 2.0), randf_range(-1.0, 1.0)) if _hit_jitter_t > 0.0 else Vector2.ZERO
			var has_prone_anim := sprite.sprite_frames != null and sprite.sprite_frames.has_animation("prone_right")
			if has_prone_anim:
				visual_pivot.rotation = lerpf(visual_pivot.rotation, _prone_dir * 0.28, clampf(16.0 * delta, 0.0, 1.0))
				visual_pivot.scale = Vector2(1.04, 0.96) * _squash_scale
				visual_pivot.position = Vector2(0.0, 14.0) + jitter
			else:
				visual_pivot.rotation = lerpf(visual_pivot.rotation, _prone_dir * 1.38, clampf(16.0 * delta, 0.0, 1.0))
				visual_pivot.scale = Vector2(1.06, 0.84) * _squash_scale
				visual_pivot.position = Vector2(0.0, 22.0) + jitter
	elif standup_t > 0.0:
		var rise_frac := clampf(1.0 - standup_t / 0.45, 0.0, 1.0)
		if is_instance_valid(visual_pivot):
			visual_pivot.rotation = lerpf(_prone_dir * 1.38, 0.0, rise_frac)
			visual_pivot.scale = Vector2(lerpf(1.06, 1.0, rise_frac), lerpf(0.84, 1.0, rise_frac)) * _squash_scale
			visual_pivot.position = Vector2(0.0, lerpf(22.0, 16.0, rise_frac))
	elif not moving:
		var breath_amp := 0.036 if kind == "bloater" else 0.025
		breath = sin(_anim_t * (2.2 if kind == "bloater" else 2.6) + _breath_phase)
		if is_instance_valid(visual_pivot):
			var jitter := Vector2(randf_range(-2.0, 2.0), randf_range(-1.0, 1.0)) if _hit_jitter_t > 0.0 else Vector2.ZERO
			visual_pivot.scale = Vector2(1.0 - breath * breath_amp * 0.6, 1.0 + breath * breath_amp) * _squash_scale * screamer_swell
			visual_pivot.rotation = lerpf(visual_pivot.rotation, tilt, clampf(10.0 * delta, 0.0, 1.0)) + _hit_lean_angle
			visual_pivot.position = Vector2(0.0, 16.0 - hop) + lunge_off + jitter + screamer_tremble
	else:
		var cadence := 7.0 if (is_boss or kind == "breacher") else (14.0 if kind == "runner" else (5.5 if kind == "bloater" else 11.0))
		_step_phase += delta * maxf(4.5, spd / cadence)
		var s := sin(_step_phase)
		if is_boss or kind == "breacher":
			hop = maxf(hop, absf(s) * (2.8 if is_boss else 2.4))
			tilt += s * deg_to_rad(4.5)
			if _prev_step_sin * s <= 0.0:
				_squash_scale = Vector2(1.10, 0.90)
		elif kind == "runner":
			hop = maxf(hop, absf(sin(_step_phase * 1.35)) * 2.4)
			var forward_lean := deg_to_rad(6.5) * signf(velocity.x if absf(velocity.x) > 4.0 else 1.0)
			tilt += forward_lean + s * deg_to_rad(5.5)
			if _prev_step_sin * s <= 0.0:
				_squash_scale = Vector2(1.06, 0.94)
				_spawn_runner_dust()
		elif kind == "bloater":
			hop = maxf(hop, absf(s) * 1.2)
			tilt += sin(_step_phase * 0.7) * deg_to_rad(4.5)
			var swell := sin(_anim_t * 3.0 + _breath_phase) * 0.035
			_squash_scale = Vector2(1.0 - swell, 1.0 + swell)
		else:
			hop = maxf(hop, absf(s) * 1.7)
			tilt += s * deg_to_rad(5.0)
			if _prev_step_sin * s <= 0.0:
				_squash_scale = Vector2(1.06, 0.94)
		_prev_step_sin = s
		if is_instance_valid(visual_pivot):
			var jitter := Vector2(randf_range(-2.0, 2.0), randf_range(-1.0, 1.0)) if _hit_jitter_t > 0.0 else Vector2.ZERO
			visual_pivot.position = Vector2(0.0, 16.0 - hop) + lunge_off + jitter + screamer_tremble
			visual_pivot.rotation = tilt + _hit_lean_angle
			visual_pivot.scale = _squash_scale * screamer_swell
	if is_instance_valid(_shadow_node):
		var shadow_base := 1.06 if is_sleeper else 1.0
		_shadow_node.scale = Vector2.ONE * shadow_base * clampf(1.0 - hop * 0.05, 0.75, 1.08)
	if sprite.sprite_frames != null:
		if _is_single_pose_frames(sprite.sprite_frames):
			var flip_dir := velocity.x if absf(velocity.x) > 4.0 else dir.x
			if absf(flip_dir) > 0.08:
				_last_facing_left = flip_dir < -0.08
			sprite.flip_h = _last_facing_left
		else:
			sprite.flip_h = false
		if is_knocked_down and sprite.sprite_frames.has_animation("prone_right"):
			var prone_anim := "prone_right" if _prone_dir >= 0.0 else "prone_left"
			sprite.speed_scale = 1.0
			if sprite.animation != prone_anim or not sprite.is_playing():
				sprite.play(prone_anim)
		elif is_boss and not sprite.sprite_frames.has_animation("walk_down"):
			if absf(velocity.x) > 6.0:
				_boss_facing_right = velocity.x >= 0.0
			var boss_anim := "walk_right" if _boss_facing_right else "walk_left"
			sprite.speed_scale = clampf(spd / maxf(1.0, speed), 0.75, 1.45) if moving else 1.0
			if sprite.sprite_frames.has_animation(boss_anim) and sprite.animation != boss_anim:
				sprite.play(boss_anim)
			if not moving:
				if sprite.is_playing():
					sprite.pause()
				sprite.frame = mini(1, sprite.sprite_frames.get_frame_count(boss_anim) - 1)
			elif not sprite.is_playing():
				sprite.play(boss_anim)
		else:
			var intent_dir := dir if dir.length_squared() > 0.01 else _last_dir
			var dir_str := _resolve_dir_str(intent_dir, delta)
			var walk_anim := "walk_%s" % dir_str
			var state_name := "idle"
			if _hit_sheet_timer > 0.0:
				state_name = "hurt"
			elif _attack_anim_t > 0.0 or _attack_lunge_t > 0.0:
				state_name = "attack"
			elif moving:
				state_name = "walk"
			sprite.speed_scale = clampf(spd / maxf(1.0, speed), 0.55, 1.65) if (moving and state_name == "walk") else 1.0
			var anim_name := "%s_%s" % [state_name, dir_str]
			if sprite.sprite_frames.has_animation(anim_name):
				if sprite.animation != anim_name or not sprite.is_playing():
					sprite.play(anim_name)
			elif sprite.sprite_frames.has_animation(walk_anim):
				if sprite.animation != walk_anim:
					sprite.play(walk_anim)
				if moving or _attack_lunge_t > 0.0 or _attack_anim_t > 0.0:
					if not sprite.is_playing():
						sprite.play(walk_anim)
				else:
					sprite.pause()
					sprite.frame = mini(1, sprite.sprite_frames.get_frame_count(walk_anim) - 1)

	if is_instance_valid(_shadow_node):
		if is_knocked_down:
			_shadow_node.scale = Vector2(1.22, 0.85)
		else:
			var shadow_mod := (1.0 - hop * 0.04) if moving else (1.0 - breath * 0.04)
			_shadow_node.scale = Vector2.ONE * clampf(shadow_mod, 0.78, 1.08)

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

func apply_burn(duration: float, dps: float) -> void:
	if is_dead:
		return
	var fire_mult: float = float(GameData.run_bonuses.get("fire_damage_mult", 1.0))
	if _get_active_night_condition() == "acid_rain":
		fire_mult *= 1.15
	if kind == "cryo_boss":
		fire_mult *= 1.75
		var now_ms: int = Time.get_ticks_msec()
		if now_ms - _cryo_melt_callout_ms >= 900:
			_cryo_melt_callout_ms = now_ms
			FloatingText.spawn(global_position + Vector2(0.0, -44.0), GameData.t("MELT!", "TAN BĂNG!"), UITheme.AMBER, 14)
	burn_timer = maxf(burn_timer, duration)
	burn_dps = maxf(burn_dps, dps * fire_mult)
	if _burn_tick_t <= 0.0:
		_burn_tick_t = 0.35

func apply_bleed(duration: float, dps: float = 4.0) -> void:
	if is_dead:
		return
	bleed_timer = maxf(bleed_timer, duration)
	bleed_dps = maxf(bleed_dps, dps)
	if _bleed_tick_t <= 0.0:
		_bleed_tick_t = 0.35

func apply_corrosive(duration: float, dps: float = 7.0) -> void:
	if is_dead:
		return
	var acid_mult: float = 1.15 if _get_active_night_condition() == "acid_rain" else 1.0
	corrosive_timer = maxf(corrosive_timer, duration)
	corrosive_dps = maxf(corrosive_dps, dps * acid_mult)
	if _corrosive_tick_t <= 0.0:
		_corrosive_tick_t = 0.35
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - _corrosive_callout_ms >= 900:
		_corrosive_callout_ms = now_ms
		FloatingText.spawn(global_position + Vector2(0.0, -40.0), GameData.t("CORRODE!", "ĂN MÒN!"), Color("#84CC16"), 13)

func apply_emp_slow(duration: float) -> void:
	if is_dead:
		return
	var eff_dur: float = duration * (1.35 if _get_active_night_condition() == "emp_storm" else 1.0)
	emp_slow_timer = maxf(emp_slow_timer, eff_dur)

func _spawn_dot_particle(col: Color) -> void:
	if not visible or GameData.low_fx_mode:
		return
	var cur_f: int = Engine.get_process_frames()
	if cur_f != _dot_particle_frame_id:
		_dot_particle_frame_id = cur_f
		_dot_particle_frame_count = 0
	if _dot_particle_frame_count >= 3:
		return
	_dot_particle_frame_count += 1
	var scene := get_tree().current_scene if get_tree() else null
	if not scene:
		return
	var dot := ColorRect.new()
	dot.size = Vector2(3.0, 3.0)
	dot.color = col
	dot.global_position = global_position + Vector2(randf_range(-8.0, 8.0), randf_range(-18.0, -4.0))
	dot.z_index = z_index + 2
	scene.add_child(dot)
	var tw := dot.create_tween()
	tw.tween_property(dot, "global_position:y", dot.global_position.y - 10.0, 0.25)
	tw.parallel().tween_property(dot, "modulate:a", 0.0, 0.28)
	tw.tween_callback(dot.queue_free)

func _set_prone_player_pass_through(enabled: bool) -> void:
	if enabled:
		var player_body := get_tree().get_first_node_in_group("player") as PhysicsBody2D if get_tree() else null
		if is_instance_valid(player_body) and _prone_collision_player != player_body:
			if is_instance_valid(_prone_collision_player):
				remove_collision_exception_with(_prone_collision_player)
				_prone_collision_player.remove_collision_exception_with(self)
			add_collision_exception_with(player_body)
			player_body.add_collision_exception_with(self)
			_prone_collision_player = player_body
	else:
		if is_instance_valid(_prone_collision_player):
			remove_collision_exception_with(_prone_collision_player)
			_prone_collision_player.remove_collision_exception_with(self)
		_prone_collision_player = null

func apply_knockdown(from_pos: Vector2, duration: float = 2.8) -> bool:
	if is_dead or is_boss:
		return false
	if is_sleeper:
		is_sleeper = false
	is_knocked_down = true
	standup_t = 0.0
	knockdown_t = maxf(knockdown_t, duration)
	is_grabbing = false
	_attack_telegraph_t = 0.0
	_screamer_pending_shriek = false
	_shove_buildup = 0
	_shove_buildup_t = 0.0
	var away := (global_position - from_pos).normalized() if from_pos != global_position else Vector2.RIGHT
	_prone_dir = 1.0 if away.x >= 0.0 else -1.0
	_squash_scale = Vector2(1.18, 0.80)
	_set_prone_player_pass_through(true)
	FloatingText.spawn(global_position + away * 18.0 + Vector2(0, -18), GameData.t("KNOCKDOWN!", "GỤC NGÃ!"), UITheme.AMBER, 12)
	return true

func apply_shove(from_pos: Vector2, force_mult: float = 1.0) -> void:
	var was_grabbing := is_grabbing
	var was_staggered := stagger_t > 0.0
	is_grabbing = false
	stagger_t = (0.35 if kind == "breacher" else 0.90) * clampf(force_mult, 1.0, 2.0)
	var away := (global_position - from_pos).normalized() if from_pos != global_position else Vector2.RIGHT
	var push := away * (90.0 if is_boss else (70.0 if kind == "breacher" else 260.0)) * force_mult
	knockback += push
	if not is_boss:
		_shove_buildup += 1
		_shove_buildup_t = 3.0
		var is_heavy := (kind == "breacher" or kind == "bloater")
		var prone_dur := 2.2 if (is_heavy or kind == "runner") else 3.0
		if is_knocked_down:
			knockdown_t = maxf(knockdown_t, prone_dur)
			return
		var should_knock := false
		if is_heavy:
			should_knock = _shove_buildup >= 2 or force_mult >= 1.5
		else:
			should_knock = was_grabbing or was_staggered or force_mult >= 1.5 or _shove_buildup >= 2 or randf() < 0.65
		if should_knock and apply_knockdown(from_pos, prone_dur):
			return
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
	_window_attack_ref = {}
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

		if (target_inside and not zombie_inside) or (zombie_inside and not target_inside):
			var door_barricaded: bool = is_instance_valid(h.get("_barricade"))
			var best_entry := {
				"is_window": false,
				"win_idx": -1,
				"center": door_pt,
				"outside": out_pt,
				"inside": in_pt,
				"passable": passable,
				"score": global_position.distance_to(door_pt) + (0.0 if passable else (150.0 if door_barricaded else 85.0)),
			}
			if not is_boss and h.has_method("get_windows") and h.has_method("get_window_approach_points"):
				var wins: Array = h.get_windows()
				for wi in range(wins.size()):
					var winfo: Dictionary = h.get_window_approach_points(wi)
					if winfo.is_empty():
						continue
					var w_pass: bool = bool(winfo.get("passable", false))
					var w_bar: bool = bool(winfo.get("barricaded", false))
					var w_center: Vector2 = winfo["center"]
					var w_pen := 0.0 if w_pass else (220.0 if w_bar else (195.0 if passable else 85.0))
					var w_score := global_position.distance_to(w_center) + w_pen
					if w_score < float(best_entry["score"]):
						best_entry = {
							"is_window": true,
							"win_idx": wi,
							"center": w_center,
							"outside": winfo["outside"],
							"inside": winfo["inside"],
							"passable": w_pass,
							"score": w_score,
						}
			if bool(best_entry["is_window"]):
				var wc: Vector2 = best_entry["center"]
				var wout: Vector2 = best_entry["outside"]
				var win_in: Vector2 = best_entry["inside"]
				var wpass: bool = bool(best_entry["passable"])
				var widx: int = int(best_entry["win_idx"])
				if (not wpass and global_position.distance_to(wc) <= 44.0) or (wpass and global_position.distance_to(wc) <= 40.0):
					_window_attack_ref = {"house": h, "index": widx}
					return wc
				if zombie_inside and not target_inside:
					return wc if global_position.distance_to(win_in) <= 18.0 else win_in
				var on_west: bool = wout.x < (h as Node2D).global_position.x
				var side_clear: bool = (global_position.x <= rect.position.x - 32.0) if on_west else (global_position.x >= rect.end.x + 32.0)
				if (global_position.y < rect.position.y - 4.0 or global_position.y > rect.end.y + 4.0) and not side_clear:
					return Vector2(wout.x, rect.position.y - 40.0 if global_position.y < rect.position.y else rect.end.y + 40.0)
				return wc if global_position.distance_to(wout) <= 18.0 else wout

		if target_inside and not zombie_inside:
			if not passable and global_position.distance_to(door_pt) <= 46.0:
				_door_attack_house = h
				return door_pt
			if absf(global_position.x - door_pt.x) <= 40.0 and global_position.y >= door_pt.y - 10.0 and global_position.y <= out_pt.y + 24.0:
				return in_pt if passable else door_pt
			var side_x := (rect.position.x - 38.0) if global_position.x < h.global_position.x else (rect.end.x + 38.0)
			if global_position.y < rect.end.y - 4.0 and global_position.x > rect.position.x - 32.0 and global_position.x < rect.end.x + 32.0 and absf(global_position.x - side_x) > 10.0:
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
			var pad := rect.grow(26.0)
			var corners: Array[Vector2] = [
				pad.position,
				Vector2(pad.end.x, pad.position.y),
				pad.end,
				Vector2(pad.position.x, pad.end.y)
			]
			var best_corner: Vector2 = corners[0]
			var best_score: float = INF
			for c: Vector2 in corners:
				var d_self: float = global_position.distance_to(c)
				if d_self < 24.0:
					continue
				var seg_blocked: bool = _segment_intersects_rect(global_position, c, rect.grow(8.0))
				var score: float = d_self + c.distance_to(raw_target) + (1000.0 if seg_blocked else 0.0)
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
	_squash_scale = Vector2(0.84, 1.18)
	_attack_lunge_t = 0.10
	_attack_anim_t = 0.22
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
					p.take_damage(6.0, false)
		)
	var tw := puddle.create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(puddle, "modulate:a", 0.0, 0.5)
	tw.tween_callback(puddle.queue_free)

func _trigger_boss_slam(player: Node2D, slam_radius: float, dmg: float, ring_col: Color, hit_barricades: bool, chill_target: bool, windup_dur: float = 0.80, spawn_puddles: bool = false) -> void:
	_boss_slamming = true
	var slam_pos: Vector2 = global_position
	var arena: Node = get_tree().current_scene
	var outer_ring: Line2D = Line2D.new()
	outer_ring.width = 3.0
	outer_ring.default_color = Color(ring_col.r, ring_col.g, ring_col.b, 0.92)
	outer_ring.closed = true
	for i in range(36):
		outer_ring.add_point(Vector2.from_angle((TAU / 36.0) * float(i)) * slam_radius)
	outer_ring.global_position = slam_pos
	outer_ring.z_index = -2
	arena.add_child(outer_ring)

	var fill_disk: Polygon2D = Polygon2D.new()
	var fpts: PackedVector2Array = PackedVector2Array()
	for i in range(32):
		fpts.append(Vector2.from_angle((TAU / 32.0) * float(i)) * slam_radius)
	fill_disk.polygon = fpts
	fill_disk.color = Color(ring_col.r, ring_col.g, ring_col.b, 0.28)
	fill_disk.scale = Vector2(0.15, 0.15)
	fill_disk.global_position = slam_pos
	fill_disk.z_index = -2
	arena.add_child(fill_disk)

	var dur: float = maxf(0.45, windup_dur)
	var tw: Tween = fill_disk.create_tween()
	tw.tween_property(fill_disk, "scale", Vector2.ONE, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(fill_disk, "color:a", 0.56, dur)
	tw.tween_callback(func():
		if is_instance_valid(outer_ring):
			outer_ring.queue_free()
		if is_instance_valid(fill_disk):
			fill_disk.queue_free()
		_boss_slamming = false
		if is_dead:
			return
		SoundFX.play("explosion", 0.14, -1.5 if hit_barricades else -3.0)
		if is_instance_valid(arena):
			if arena.has_method("add_screen_shake"):
				arena.add_screen_shake(15.0 if hit_barricades else 12.0)
			if arena.has_method("spawn_boss_slam_vfx"):
				arena.spawn_boss_slam_vfx(slam_pos, slam_radius, ring_col, kind == "cryo_boss")
		if spawn_puddles:
			var base_ang: float = randf() * TAU
			_spawn_toxic_puddle(slam_pos + Vector2.from_angle(base_ang) * 65.0)
			_spawn_toxic_puddle(slam_pos + Vector2.from_angle(base_ang + PI) * 65.0)
		if is_instance_valid(player) and player.global_position.distance_to(slam_pos) <= slam_radius + 5.0:
			if player.has_method("take_damage"):
				player.take_damage(dmg)
			if chill_target:
				if player.has_method("apply_cryo_chill"):
					player.apply_cryo_chill(1.8)
				FloatingText.spawn(player.global_position + Vector2(0.0, -34.0), GameData.t("CRYO CHILL!", "LẠNH CÓNG!"), Color("#22D3EE"), 13)
		if hit_barricades:
			for barricade in get_tree().get_nodes_in_group("barricades"):
				if is_instance_valid(barricade) and barricade.global_position.distance_to(slam_pos) <= slam_radius + 5.0 and barricade.has_method("take_damage"):
					barricade.take_damage(85.0)
	)

func _start_boss_charge(dir: Vector2, charge_dur: float, lane_col: Color) -> void:
	_boss_charge_dir = dir.normalized() if dir.length_squared() > 0.01 else Vector2.RIGHT
	_boss_charge_windup = 0.45
	_boss_charge_pending_dur = charge_dur
	if is_instance_valid(_boss_charge_line):
		_boss_charge_line.queue_free()
	var lane: Line2D = Line2D.new()
	lane.width = 24.0
	lane.default_color = Color(lane_col.r, lane_col.g, lane_col.b, 0.30)
	lane.z_index = -2
	lane.add_point(Vector2.ZERO)
	lane.add_point(_boss_charge_dir * 260.0)
	add_child(lane)
	_boss_charge_line = lane
	var ltw: Tween = lane.create_tween()
	ltw.tween_property(lane, "default_color:a", 0.68, 0.45)

func _process_boss_attacks(delta: float, player: Node2D, to_p: Vector2, dist: float) -> void:
	if _boss_slamming or _boss_charge_windup > 0.0 or _boss_charge_t > 0.0:
		if _boss_charge_t > 0.0 and Engine.get_process_frames() % 4 == 0:
			var arena: Node = get_tree().current_scene
			if arena and arena.has_method("spawn_impact_sparks"):
				var trail_col: Color = Color("#22D3EE") if kind == "cryo_boss" else (Color("#F97316") if kind == "juggernaut_boss" else Color("#4ADE80"))
				arena.spawn_impact_sparks(global_position, _boss_charge_dir, trail_col, 2)
		return
	_boss_cd -= delta
	if _boss_cd > 0.0:
		return
	var phase2: bool = hp <= max_hp * 0.5
	if kind == "juggernaut_boss":
		_boss_cd = 3.8
		if dist < 175.0:
			_trigger_boss_slam(player, 165.0, 42.0, Color("#F97316"), true, false, 0.95, false)
			return
		_start_boss_charge(to_p if dist > 1.0 else Vector2.RIGHT, 0.78, Color("#F97316"))
		return
	if kind == "cryo_boss":
		_boss_cd = 3.6
		if dist < 160.0:
			_trigger_boss_slam(player, 150.0, 34.0, Color("#22D3EE"), false, true, 0.86, false)
			return
		_start_boss_charge(to_p if dist > 1.0 else Vector2.RIGHT, 0.68, Color("#22D3EE"))
		return
	if kind == "alpha":
		_boss_cd = 4.0
		if dist < 130.0:
			_trigger_boss_slam(player, 115.0, 20.0, Color("#EF4444"), false, false, 0.72, false)
		else:
			_start_boss_charge(to_p if dist > 1.0 else Vector2.RIGHT, 0.50, Color("#EF4444"))
		return
	# Sector 7 Apex Bio-Titan ("boss")
	_boss_cd = 3.0 if phase2 else 3.5
	if dist < 150.0:
		_trigger_boss_slam(player, 140.0, 32.0, Color("#4ADE80"), false, false, 0.80, phase2)
	else:
		_start_boss_charge(to_p if dist > 1.0 else Vector2.RIGHT, 0.55, Color("#4ADE80"))

func take_stomp_damage(amount: float, from_pos: Vector2, is_crit: bool = false) -> void:
	if is_dead:
		return
	take_damage(amount, from_pos, is_crit, 0.0, 2, false)
	if not is_dead:
		_squash_scale = Vector2(1.24, 0.72)
		knockdown_t = maxf(knockdown_t, 0.90)

func take_damage(amount: float, from_pos: Vector2 = Vector2.ZERO, is_crit: bool = false, knockback_force: float = 140.0, pierce_level: int = 1, is_explosive: bool = false, is_stealth: bool = false) -> void:
	if is_dead:
		return
	if kind == "cryo_boss":
		if burn_timer > 0.0:
			amount *= 1.25
		elif not is_crit and not is_explosive and corrosive_timer <= 0.0:
			amount *= 0.70
			var now_ms: int = Time.get_ticks_msec()
			if now_ms - _frost_armor_callout_ms >= 1200:
				_frost_armor_callout_ms = now_ms
				FloatingText.spawn(global_position + Vector2(0.0, -44.0), GameData.t("FROST ARMOR", "GIÁP BĂNG"), Color("#67E8F9"), 12)
	elif kind == "breacher":
		if pierce_level <= 1 and not is_crit and not is_explosive and corrosive_timer <= 0.0:
			amount *= 0.75
	elif kind == "juggernaut_boss":
		if hp <= max_hp * 0.5 and pierce_level <= 1 and not is_explosive and corrosive_timer <= 0.0:
			amount *= 0.80
	if is_elite and elite_affix == "cryo_shell":
		if burn_timer > 0.0:
			amount *= 1.20
		elif not is_crit and not is_explosive and corrosive_timer <= 0.0:
			amount *= 0.80
	if emp_slow_timer > 0.0 and GameData.has_perk("cryo_shatter"):
		amount *= 1.25
	if corrosive_timer > 0.0:
		amount *= 1.20
	if (is_elite or is_boss) and GameData.has_perk("headhunter_protocol"):
		amount *= 1.25
	hp -= amount
	if from_pos != Vector2.ZERO:
		_death_direction = (global_position - from_pos).normalized()
		var kb_cap: float = 35.0 if is_boss else (55.0 if kind == "breacher" else knockback_force)
		var push: Vector2 = _death_direction * kb_cap
		knockback += push
		var arena: Node = get_tree().current_scene
		if arena and arena.has_method("spawn_blood_decal"):
			arena.spawn_blood_decal(global_position, _death_direction)
	_squash_scale = Vector2(0.86, 1.15)
	_hit_lean_angle = (0.28 if _death_direction.x >= 0.0 else -0.28)
	_hit_jitter_t = 0.08
	_hit_sheet_timer = 0.22
	if from_pos != Vector2.ZERO and ai_state != AIState.CHASE:
		if is_sleeper:
			wake_sleeper(from_pos)
		else:
			enter_investigate(from_pos, 3, 6.0, false)
	if (is_crit or hp <= 0.0) and not _in_dot_tick and not is_explosive:
		var hit_arena: Node = get_tree().current_scene
		if hit_arena and hit_arena.has_method("trigger_hitstop"):
			hit_arena.trigger_hitstop(0.022)
	if sprite:
		if not (sprite.material is ShaderMaterial) or (sprite.material as ShaderMaterial).shader != _get_hit_shader():
			_apply_silhouette_material()
		(sprite.material as ShaderMaterial).set_shader_parameter("flash", 1.0)
		_hit_flash_t = 0.06
	if GameData.damage_numbers_enabled:
		FloatingText.spawn(global_position + Vector2(0, -14), str(int(round(amount))) + ("!" if is_crit else ""), UITheme.AMBER if is_crit else Color.WHITE, 16 if is_crit else 13)
	_spawn_hit_sparks(from_pos, is_crit)
	if hp > 0.0 and randf() < 0.30:
		SoundFX.play("zombie_hurt", 0.12, -9.0)
	_killed_by_explosive = is_explosive
	_killed_by_crit = is_crit
	_killed_by_stealth = is_stealth
	if hp <= 0.0:
		_die()

static var _spark_frame_id: int = -1
static var _spark_frame_calls: int = 0
static var _death_burst_frame_id: int = -1

func _spawn_hit_sparks(from_pos: Vector2, is_crit: bool) -> void:
	if GameData.low_fx_mode:
		return
	var scene := get_tree().current_scene
	if not scene or get_tree().get_nodes_in_group("hit_sparks").size() >= 20:
		return
	var cur_f: int = Engine.get_process_frames()
	if cur_f != _spark_frame_id:
		_spark_frame_id = cur_f
		_spark_frame_calls = 0
	if _spark_frame_calls >= 2:
		return
	_spark_frame_calls += 1
	var away := (global_position - from_pos).normalized() if from_pos != Vector2.ZERO else Vector2.UP
	var count := 3 if is_crit else 2
	var unshaded: CanvasItemMaterial = ExplosionFX._get_unshaded_material()
	for _i in range(count):
		var p := ColorRect.new()
		p.add_to_group("hit_sparks")
		p.light_mask = 0
		p.material = unshaded
		p.size = Vector2(4, 4) if is_crit else Vector2(3, 3)
		p.color = Color("#EF4444") if randf() < 0.7 else Color("#84CC16")
		p.global_position = global_position
		p.z_index = 4
		scene.add_child(p)
		var vel := away.rotated(randf_range(-0.7, 0.7)) * randf_range(24.0, 62.0)
		var tw := p.create_tween()
		tw.tween_property(p, "global_position", global_position + vel, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(p, "modulate:a", 0.0, 0.18)
		tw.tween_callback(p.queue_free)

func _trigger_corpse_detonation(was_burning: bool, was_bleeding: bool, src_burn_dps: float, src_bleed_dps: float, chain_depth: int) -> void:
	if _detonating_corpse:
		return
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - _corpse_chain_window_ms >= 1000:
		_corpse_chain_window_ms = now_ms
		_corpse_chain_bursts = 0
	if chain_depth > 0 and _corpse_chain_bursts >= 4:
		return
	_corpse_chain_bursts += 1
	_detonating_corpse = true
	var blast_dmg: float = 32.0 * float(GameData.run_bonuses.get("damage_mult", 1.0))
	var next_depth: int = chain_depth + 1
	var tree: SceneTree = get_tree()
	if tree:
		for other in tree.get_nodes_in_group("zombies"):
			if other == self or not is_instance_valid(other) or bool(other.get("is_dead")):
				continue
			var other_z: Node2D = other as Node2D
			if other_z.global_position.distance_to(global_position) <= 95.0:
				if other.get("_corpse_chain_depth") != null:
					other.set("_corpse_chain_depth", maxi(int(other.get("_corpse_chain_depth")), next_depth))
				if was_burning and other.has_method("apply_burn"):
					other.apply_burn(2.5, maxf(6.0, src_burn_dps))
				if was_bleeding and other.has_method("apply_bleed"):
					other.apply_bleed(3.0, maxf(4.0, src_bleed_dps))
				if other.has_method("take_damage"):
					other.take_damage(blast_dmg, global_position, false, 160.0, 1, true)
	var d_scene: Node = tree.current_scene if tree else null
	if is_instance_valid(d_scene):
		ExplosionFX.spawn_blast(d_scene, global_position, 95.0, "molotov" if was_burning else "fire")
		if d_scene.has_method("add_screen_shake"):
			d_scene.add_screen_shake(4.0)
	SoundFX.play("explosion", 0.08, -7.0, 1.35)
	FloatingText.spawn(global_position + Vector2(0, -24), GameData.t("VOLATILE BLOOD!", "MÁU NỔ!"), UITheme.CRIMSON, 13)
	_detonating_corpse = false

func _die() -> void:
	if is_dead:
		return
	is_dead = true
	if _killed_by_explosive and GameData.has_perk("shrapnel_magnet"):
		GameData.add_gold(6)
		FloatingText.spawn(global_position + Vector2(0.0, -34.0), GameData.t("+6 SCRAP", "+6 PHẾ"), UITheme.AMBER, 12)
	if _killed_by_crit and GameData.has_perk("deadeye_focus"):
		var d_tree: SceneTree = get_tree()
		var p_node: Node = d_tree.get_first_node_in_group("player") if d_tree else null
		if is_instance_valid(p_node) and p_node.has_method("refund_active_mag_round"):
			p_node.call("refund_active_mag_round")
		FloatingText.spawn(global_position + Vector2(0.0, -28.0), "+1 AMMO", Color("#FACC15"), 11)
	if _killed_by_stealth:
		GameData.record_stealth_kill()
		if GameData.has_perk("ghost_ambush"):
			FloatingText.spawn(global_position + Vector2(0.0, -30.0), GameData.t("AMBUSH!", "ÁM SÁT!"), Color("#38BDF8"), 11)
	if (is_elite or is_boss) and GameData.has_perk("headhunter_protocol"):
		var hh_tree: SceneTree = get_tree()
		var hh_player: Node = hh_tree.get_first_node_in_group("player") if hh_tree else null
		if is_instance_valid(hh_player):
			if hh_player.has_method("heal"):
				hh_player.call("heal", 20.0)
			if hh_player.has_method("restore_stamina"):
				hh_player.call("restore_stamina", 25.0)
			if hh_player.has_method("refill_active_magazine"):
				hh_player.call("refill_active_magazine", 0.5)
		FloatingText.spawn(global_position + Vector2(0.0, -40.0), GameData.t("APEX KILL! +20 HP", "HẠ ĐẦU ĐÀN! +20 MÁU"), Color("#38BDF8"), 13)
	_boss_charge_windup = 0.0
	_boss_charge_t = 0.0
	if is_instance_valid(_boss_charge_line):
		_boss_charge_line.queue_free()
	_boss_charge_line = null
	# Pyro Passive: Wildfire Ignition — burning zombies erupt & spread flames on death
	if burn_timer > 0.0 and GameData.selected_operator == "pyro" and not _wildfire_spreading:
		_wildfire_spreading = true
		var spread_count: int = 0
		for other in get_tree().get_nodes_in_group("zombies"):
			if other == self or not is_instance_valid(other) or bool(other.get("is_dead")):
				continue
			if (other as Node2D).global_position.distance_to(global_position) <= 85.0:
				if other.has_method("apply_burn"):
					other.apply_burn(2.6, maxf(10.0, burn_dps * 0.85))
				if other.has_method("take_damage"):
					other.take_damage(12.0 * float(GameData.run_bonuses.get("fire_damage_mult", 1.0)), global_position, false, 40.0, 1, true)
				spread_count += 1
				if spread_count >= 4:
					break
		if spread_count > 0:
			FloatingText.spawn(global_position + Vector2(0, -24), GameData.t("WILDFIRE!", "CHÁY LAN!"), Color("#FB923C"), 13)
		_wildfire_spreading = false
	if GameData.has_perk("corpse_detonation") and (burn_timer > 0.0 or bleed_timer > 0.0):
		var was_burning: bool = burn_timer > 0.0
		var was_bleeding: bool = bleed_timer > 0.0
		var snap_burn: float = burn_dps
		var snap_bleed: float = bleed_dps
		if _corpse_chain_depth == 0 and not _detonating_corpse:
			_trigger_corpse_detonation(was_burning, was_bleeding, snap_burn, snap_bleed, 0)
		elif _corpse_chain_depth == 1:
			var tree_ref: SceneTree = get_tree()
			if tree_ref:
				tree_ref.create_timer(0.08).timeout.connect(func():
					if is_instance_valid(self):
						_trigger_corpse_detonation(was_burning, was_bleeding, snap_burn, snap_bleed, 1)
				)
	if GameData.has_perk("cryo_shatter") and emp_slow_timer > 0.0 and not _cryo_bursting:
		_cryo_bursting = true
		var frost_hits: int = 0
		var f_tree: SceneTree = get_tree()
		if f_tree:
			for other in f_tree.get_nodes_in_group("zombies"):
				if other == self or not is_instance_valid(other) or bool(other.get("is_dead")):
					continue
				if str(other.get("kind")) == "cryo_boss":
					continue
				var other_node: Node2D = other as Node2D
				if other_node.global_position.distance_to(global_position) <= 90.0:
					if other.has_method("apply_emp_slow"):
						other.apply_emp_slow(2.0)
					frost_hits += 1
		var f_scene: Node = f_tree.current_scene if f_tree else null
		if is_instance_valid(f_scene):
			var frost_ring: Polygon2D = Polygon2D.new()
			var fpts: PackedVector2Array = PackedVector2Array()
			for fi in range(18):
				fpts.append(Vector2.from_angle((TAU / 18.0) * float(fi)) * 90.0)
			frost_ring.polygon = fpts
			frost_ring.color = Color(0.13, 0.83, 0.93, 0.48)
			frost_ring.global_position = global_position
			frost_ring.scale = Vector2(0.2, 0.2)
			frost_ring.z_index = 6
			f_scene.add_child(frost_ring)
			var frtw: Tween = frost_ring.create_tween()
			frtw.tween_property(frost_ring, "scale", Vector2.ONE, 0.18)
			frtw.parallel().tween_property(frost_ring, "modulate:a", 0.0, 0.24)
			frtw.tween_callback(frost_ring.queue_free)
		if frost_hits > 0:
			FloatingText.spawn(global_position + Vector2(0.0, -24.0), GameData.t("FROST BURST!", "BÙNG BĂNG!"), Color("#22D3EE"), 13)
		_cryo_bursting = false
	if is_boss:
		AdManager.notify_happytime()
	var arena: Node = get_tree().current_scene
	if is_boss and arena and arena.has_method("trigger_boss_kill_cam"):
		arena.trigger_boss_kill_cam(global_position)
	if arena and arena.has_method("_on_zombie_killed"):
		arena._on_zombie_killed()
	GameData.run_kills += 1
	GameData.total_kills += 1
	GameData.record_zombie_kill(kind)
	if GameData.has_method("report_bounty_event"):
		GameData.call("report_bounty_event", "kill", 1)
	if corrosive_timer > 0.0:
		if GameData.has_method("record_corrosive_kill"):
			GameData.call("record_corrosive_kill")
		if not GameData.is_daily_outbreak and GameData.has_mutator("caustic_front") and is_instance_valid(arena):
			var acid_ring: Polygon2D = Polygon2D.new()
			var apts: PackedVector2Array = PackedVector2Array()
			for ai in range(16):
				apts.append(Vector2.from_angle((TAU / 16.0) * float(ai)) * 44.0)
			acid_ring.polygon = apts
			acid_ring.color = Color(0.52, 0.80, 0.09, 0.52)
			acid_ring.global_position = global_position
			acid_ring.scale = Vector2(0.25, 0.25)
			acid_ring.z_index = 6
			arena.add_child(acid_ring)
			var artw: Tween = acid_ring.create_tween()
			artw.tween_property(acid_ring, "scale", Vector2.ONE, 0.24)
			artw.parallel().tween_property(acid_ring, "modulate:a", 0.0, 0.24)
			artw.tween_callback(acid_ring.queue_free)
	if is_elite:
		var elite_aura: Node = get_node_or_null("EliteAuraGlow")
		if is_instance_valid(elite_aura):
			elite_aura.queue_free()
		if GameData.has_method("record_elite_kill"):
			GameData.call("record_elite_kill")
		FloatingText.spawn(global_position + Vector2(0.0, -34.0), GameData.t("ELITE DOWN!", "HẠ TINH ANH!"), UITheme.AMBER, 15)
		var e_tree: SceneTree = get_tree()
		var e_scene: Node = e_tree.current_scene if e_tree else null
		if elite_affix == "cryo_shell":
			if e_tree:
				for other_c in e_tree.get_nodes_in_group("zombies"):
					if other_c == self or not is_instance_valid(other_c) or bool(other_c.get("is_dead")):
						continue
					if str(other_c.get("kind")) == "cryo_boss":
						continue
					var oc_node: Node2D = other_c as Node2D
					if is_instance_valid(oc_node) and oc_node.global_position.distance_to(global_position) <= 75.0:
						if other_c.has_method("apply_emp_slow"):
							other_c.apply_emp_slow(1.5)
			if is_instance_valid(e_scene):
				var c_ring: Polygon2D = Polygon2D.new()
				var cpts: PackedVector2Array = PackedVector2Array()
				for ci in range(18):
					cpts.append(Vector2.from_angle((TAU / 18.0) * float(ci)) * 75.0)
				c_ring.polygon = cpts
				c_ring.color = Color(0.13, 0.83, 0.93, 0.52)
				c_ring.global_position = global_position
				c_ring.scale = Vector2(0.2, 0.2)
				c_ring.z_index = 6
				e_scene.add_child(c_ring)
				var crtw: Tween = c_ring.create_tween()
				crtw.tween_property(c_ring, "scale", Vector2.ONE, 0.18)
				crtw.parallel().tween_property(c_ring, "modulate:a", 0.0, 0.24)
				crtw.tween_callback(c_ring.queue_free)
		elif elite_affix == "volatile":
			if e_tree:
				for other_v in e_tree.get_nodes_in_group("zombies"):
					if other_v == self or not is_instance_valid(other_v) or bool(other_v.get("is_dead")):
						continue
					var ov_node: Node2D = other_v as Node2D
					if is_instance_valid(ov_node) and ov_node.global_position.distance_to(global_position) <= 95.0:
						if other_v.has_method("take_damage"):
							other_v.take_damage(24.0, global_position, false, 140.0, 1, true)
				var v_pl: Node = e_tree.get_first_node_in_group("player")
				if is_instance_valid(v_pl) and v_pl is Node2D and (v_pl as Node2D).global_position.distance_to(global_position) <= 75.0:
					if v_pl.has_method("take_damage"):
						v_pl.take_damage(14.0, false)
			if is_instance_valid(e_scene):
				ExplosionFX.spawn_blast(e_scene, global_position, 95.0, "fire")
				if e_scene.has_method("add_screen_shake"):
					e_scene.add_screen_shake(5.0)
			SoundFX.play("explosion", 0.10, -5.0, 1.2)
			FloatingText.spawn(global_position + Vector2(0.0, -50.0), GameData.t("VOLATILE ELITE!", "TINH ANH NỔ!"), UITheme.CRIMSON, 14)
	if randf() < 0.45:
		SoundFX.play("zombie_death", 0.14, -6.0)

	var scene := get_tree().current_scene
	if scene:
		if get_tree().get_nodes_in_group("blood_splats").size() < 24:
			var splat := Polygon2D.new()
			splat.add_to_group("blood_splats")
			splat.light_mask = 0
			splat.material = ExplosionFX._get_unshaded_material()
			splat.polygon = PackedVector2Array([
				Vector2(-10, -4), Vector2(-3, -11), Vector2(8, -7),
				Vector2(12, 3), Vector2(3, 10), Vector2(-9, 7)
			])
			splat.color = Color(0.14, 0.72, 0.88, 0.56) if kind == "cryo_boss" else (Color(0.28, 0.55, 0.18, 0.55) if kind == "bloater" else Color(0.55, 0.07, 0.09, 0.52))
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
			ExplosionFX.spawn_blast(scene, global_position, 110.0, "toxic")

		GameData.add_gold(gold_drop)

		if is_boss or kind == "bloater" or kind == "spitter":
			if randf() < (0.65 if is_boss else 0.28):
				var material: Pickup = PICKUP_SCENE.instantiate() as Pickup
				var material_ids: Array[String] = ["gun_parts", "gunpowder", "med_chemicals", "food_rations"]
				material.setup("material", 1.0, {"material_id": material_ids[randi() % material_ids.size()]})
				material.global_position = global_position + Vector2(randf_range(-18, 18), randf_range(-12, 12))
				scene.call_deferred("add_child", material)
		if is_elite and randf() < 0.45:
			var elite_mat: Pickup = PICKUP_SCENE.instantiate() as Pickup
			var elite_mat_ids: Array[String] = ["gun_parts", "gunpowder", "med_chemicals", "food_rations"]
			elite_mat.setup("material", 1.0, {"material_id": elite_mat_ids[randi() % elite_mat_ids.size()]})
			elite_mat.global_position = global_position + Vector2(randf_range(-16.0, 16.0), randf_range(-12.0, 12.0))
			scene.call_deferred("add_child", elite_mat)
		if is_elite and elite_affix == "leech_alpha":
			var leech_drop: Pickup = PICKUP_SCENE.instantiate() as Pickup
			if randf() < 0.50:
				leech_drop.setup("food", 25.0, {})
			else:
				leech_drop.setup("material", 1.0, {"material_id": "med_chemicals"})
			leech_drop.global_position = global_position + Vector2(randf_range(-14.0, 14.0), randf_range(-10.0, 10.0))
			scene.call_deferred("add_child", leech_drop)

		if randf() < (0.025 if not is_boss else 0.45):
			var ammo: Pickup = PICKUP_SCENE.instantiate() as Pickup
			var player_ammo_type: String = ""
			for w_entry in GameData.equipped_weapons:
				if w_entry is Dictionary:
					var wid: String = str((w_entry as Dictionary).get("id", ""))
					var atype: String = GameData.ammo_type_for_weapon(wid)
					if not atype.is_empty():
						player_ammo_type = atype
						break
			var fallback_pool: Array[String] = ["9mm", "shells", "rifle", "bolts"]
			if is_boss or kind == "bloater":
				fallback_pool.append("heavy")
			var ammo_type: String = player_ammo_type if (not player_ammo_type.is_empty() and randf() < 0.60) else fallback_pool[randi() % fallback_pool.size()]
			var amount: int = (randi_range(1, 2) if is_boss else 1) if ammo_type == "heavy" else (randi_range(2, 4) if ammo_type == "bolts" else (randi_range(2, 5) if ammo_type == "shells" else randi_range(4, 8)))
			ammo.setup("ammo", amount, {"ammo_type": ammo_type})
			ammo.global_position = global_position + Vector2(10, 6)
			scene.call_deferred("add_child", ammo)

	if kind == "bloater" or is_boss:
		SoundFX.play("explosion", 0.1, -3.0)
		if scene and scene.has_method("emit_noise"):
			scene.emit_noise(global_position, 880.0, 4)
		if scene and scene.has_method("add_screen_shake"):
			scene.add_screen_shake(12.0 if is_boss else 5.0)

	_hit_flash_t = 0.0
	if is_instance_valid(sprite):
		if sprite.material is ShaderMaterial:
			(sprite.material as ShaderMaterial).set_shader_parameter("flash", 0.0)
			(sprite.material as ShaderMaterial).set_shader_parameter("rim_strength", 0.0)
		sprite.material = null
	set_physics_process(false)
	_set_prone_player_pass_through(false)
	var was_prone := is_knocked_down
	is_knocked_down = false
	knockdown_t = 0.0
	standup_t = 0.0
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
	var slide_dist := 0.0 if was_prone else randf_range(8.0, 14.0)
	var death_tween := create_tween()
	var death_anim := "death_%s" % _dir_suffix(_last_dir)
	var has_death_anim := sprite != null and sprite.sprite_frames != null and sprite.sprite_frames.has_animation(death_anim)
	if is_boss or was_prone or not has_death_anim:
		var collapse_dir := _prone_dir if was_prone else (1.0 if _death_direction.x >= 0.0 else -1.0)
		var collapse_angle := (1.48 if is_boss else 1.42) * collapse_dir
		if sprite:
			sprite.pause()
		if is_boss:
			_spawn_boss_death_burst()
		else:
			_spawn_zombie_death_burst()
		var extra_slide := 0.0 if was_prone else (8.0 if is_boss else 4.0)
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
	if GameData.low_fx_mode:
		return
	var cur_f: int = Engine.get_process_frames()
	if cur_f == _death_burst_frame_id:
		return
	_death_burst_frame_id = cur_f
	var scene := get_tree().current_scene
	if not scene:
		return
	var unshaded: CanvasItemMaterial = ExplosionFX._get_unshaded_material()
	for _i in range(3):
		var puff := Polygon2D.new()
		puff.light_mask = 0
		puff.material = unshaded
		puff.polygon = PackedVector2Array([Vector2(-3, -2), Vector2(0, -3), Vector2(3, -2), Vector2(2, 2), Vector2(-2, 2)])
		puff.color = Color("#DC2626") if randf() < 0.65 else Color("#64748B")
		puff.global_position = global_position + Vector2(randf_range(-6.0, 6.0), randf_range(-10.0, 4.0))
		puff.z_index = 4
		scene.add_child(puff)
		var vel := _death_direction * randf_range(14.0, 38.0) + Vector2(randf_range(-16.0, 16.0), randf_range(-18.0, 8.0))
		var tw := puff.create_tween()
		tw.tween_property(puff, "global_position", puff.global_position + vel, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(puff, "modulate:a", 0.0, 0.24)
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
