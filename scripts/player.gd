class_name Player
extends CharacterBody2D

## Survivor player with a fixed melee/firearm loadout, physical ammunition, and survival vitals.

signal hp_changed(cur: float, max_hp: float)
signal stamina_changed(cur: float, max_stamina: float)
signal survival_state_changed(bleeding: bool, ammo: int, reserve: int, durability: float)
signal xp_changed(cur: float, req: float, lvl: int)
signal leveled_up(new_lvl: int)
signal aim_mode_changed(mouse_aim: bool)
signal died
signal active_weapon_changed(slot_index: int)
signal weapon_status_changed(slots: Array)
signal panic_changed(level: float, pulse: float)
signal cryo_chill_changed(intensity: float)
signal ammo_updated(cur: int, mag_size: int)

var base_max_hp: float = 100.0
var max_hp: float = 100.0
var hp: float = 100.0
var base_speed: float = 155.0
var base_max_stamina: float = 100.0
var max_stamina: float = 100.0
var stamina: float = 100.0
var melee_durability: float = 100.0
var bleeding_time: float = 0.0
var is_searching: bool = false
var selected_weapon_slot: int = 0
var panic_level: float = 0.0
var _panic_spike: float = 0.0
var _heartbeat_phase: float = 0.0
var _heartbeat_dub_t: float = 0.0
var _heartbeat_dub_pending: bool = false
var _heartbeat_pulse: float = 0.0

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
var _breath_phase: float = randf() * TAU
var _step_phase: float = 0.0
var _prev_step_sin: float = 0.0
var _squash_scale: Vector2 = Vector2.ONE
var _lunge_offset: Vector2 = Vector2.ZERO
var _gun_recoil_offset: float = 0.0
var _gun_recoil_tilt: float = 0.0
var _melee_swing_dir: float = 1.0
var _melee_swing_offset: float = 0.0
var _melee_animating: bool = false
var _stomp_anim_t: float = 0.0
var _walk_sheet: Texture2D = null
var _walk_hframes: int = 1
var _melee_sheet: Texture2D = null
var _loot_sheet: Texture2D = null
var _melee_sheet_timer: float = 0.0
var _loot_sheet_timer: float = 0.0
var _attack_anim_t: float = 0.0
var _hurt_anim_t: float = 0.0
var _shadow_node: Polygon2D
var _personal_light: PointLight2D
var _flashlight: PointLight2D
var _aim_mode_mouse: bool = true
var _reload_bar: Control
var _reload_fill_rect: ColorRect
var is_crouching: bool = false
var is_sprinting_now: bool = false
var god_mode: bool = false # Debug-only invulnerability (strictly gated by OS.is_debug_build())
var _dir_switch_hold: float = 0.0
var _facing_dir_str: String = "down"
var _step_noise_t: float = 0.0
var _noise_rings: Array[Dictionary] = []
var _noise_ring_tex: Texture2D = null
var _was_drawing_overlay: bool = false
var _base_sprite_modulate: Color = Color.WHITE
var _last_facing_left: bool = false
var _current_hop: float = 0.0
var _equip_draw_tilt: float = 0.0
var _back_holster_sprite: Sprite2D = null
var _holster_base_scale: Vector2 = Vector2.ONE
var _split_rig_active: bool = false
var _split_legs_sprite: Sprite2D = null
var _split_upper_sprite: Sprite2D = null
var _split_melee_sprite: Sprite2D = null
var _split_melee_wid: String = ""
var _split_stance_textures: Dictionary = {}
var _split_muzzle_offsets: Dictionary = {}
var _split_melee_hand_idle: Array[Vector2] = []
var _split_melee_hand_action: Array[Vector2] = []
var _split_leg_phase: float = 1.0
var _split_draw_pop: float = 0.0
var _adrenaline_timer: float = 0.0
var _salvage_surge_timer: float = 0.0
var _vamp_stomp_cd: float = 0.0
var _trauma_plate_ready: bool = true
var _triage_buff_timer: float = 0.0
var _reactive_cd: float = 0.0
var _reactive_speed_timer: float = 0.0
var _vault_surge_cd: float = 0.0
var _vault_surge_timer: float = 0.0
var _stealth_ambush_timer: float = 0.0
var _overwatch_hold_t: float = 0.0
var _cqc_combo_stacks: int = 0
var _cqc_combo_hits: int = 0
var _cqc_combo_timer: float = 0.0
var _cryo_chill_timer: float = 0.0
var _cryo_chill_last_emitted: float = -1.0
var _panic_scan_t: float = 0.0
var _cached_nearby_standing: int = 0
var _cached_grab_count: int = 0
var _cached_boss_near: bool = false
var _cached_in_safehouse: bool = false
var _last_emitted_panic: float = -1.0
var _last_emitted_pulse: float = -1.0
var _gamepad_aim_active: bool = false
var _last_stick_aim: Vector2 = Vector2.RIGHT
var _split_current_stance: String = ""

const SPLIT_RIG_SCALE: Vector2 = Vector2(1.04, 1.04)
const SPLIT_RIG_BASE_POS: Vector2 = Vector2(0.0, -27.5)

var _gun_slots: Array[Dictionary] = [] # { "id": String, "tier": int, "sprite": Sprite2D, "cd": float, "recoil": float }

const BULLET_SCENE: PackedScene = preload("res://scenes/bullet.tscn")
const BIM_SCENE: PackedScene = preload("res://scenes/bim_bomb.tscn")
const PICKUP_SCENE: PackedScene = preload("res://scenes/pickup.tscn")
const OPERATOR_OUTLINE_SHADER: Shader = preload("res://assets/shaders/operator_outline.gdshader")
const HERO_SPRITE_SCALE: Vector2 = Vector2(0.90, 0.90)
var _bim_regen_t: float = 0.0
var _hp_regen_t: float = 0.0
var _dash_ghost_t: float = 0.0
var _bleed_tick: float = 0.0
var _aim_direction: Vector2 = Vector2.RIGHT
var _aim_left_facing: bool = false
var _dry_fire_lock: float = 0.0
var _qa_visual_enabled: bool = false
var _qa_visual_timer: float = 0.0
static var _hit_shader: Shader = null
@onready var visual_pivot: Node2D = get_node_or_null("VisualPivot")
@onready var sprite: AnimatedSprite2D = get_node_or_null("VisualPivot/AnimatedSprite2D")
@onready var magnet_area: Area2D = get_node_or_null("MagnetArea")
@onready var weapon_rig: Node2D = get_node_or_null("WeaponRig")

func _ready() -> void:
	add_to_group("player")
	if OS.has_feature("web"):
		_qa_visual_enabled = bool(JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('qa_visual') === '1'"))
	if not sprite:
		sprite = get_node_or_null("AnimatedSprite2D")
	_shadow_node = UITheme.make_ground_shadow(Vector2(18.0, 7.0), 14.0, 0.56)
	_shadow_node.position = Vector2(0.0, 14.0)
	_shadow_node.z_index = -1
	add_child(_shadow_node)
	var rim := Sprite2D.new()
	rim.name = "PlayerRimGlow"
	rim.texture = UITheme.radial_light_texture()
	rim.scale = Vector2(0.70, 0.80)
	rim.modulate = Color(0.72, 0.88, 1.0, 0.24)
	rim.position = Vector2(0.0, -14.0)
	var rim_mat := CanvasItemMaterial.new()
	rim_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	rim.material = rim_mat
	rim.z_index = -1
	add_child(rim)
	_aim_mode_mouse = not OS.has_feature("mobile")
	if magnet_area:
		magnet_area.area_entered.connect(_on_magnet_entered)
	if GameData:
		GameData.arsenal_updated.connect(_rebuild_weapon_rig)
		GameData.stats_updated.connect(refresh_stats)
	_attach_flashlight()
	_create_reload_bar()
	stamina = max_stamina
	apply_operator()

const HIT_FLASH_CODE: String = "shader_type canvas_item;\nuniform float flash : hint_range(0.0, 1.0) = 0.0;\nvoid fragment() { vec4 c = texture(TEXTURE, UV); COLOR = vec4(mix(c.rgb, vec3(1.0), flash), c.a); }"

func _attach_flashlight() -> void:
	_personal_light = PointLight2D.new()
	_personal_light.position = Vector2(0.0, -14.0)
	_personal_light.energy = 0.36
	_personal_light.height = 56.0
	_personal_light.color = Color("#FDE68A")
	_personal_light.texture = UITheme.radial_light_texture()
	_personal_light.texture_scale = 1.85
	add_child(_personal_light)

	_flashlight = PointLight2D.new()
	_flashlight.position = Vector2(0.0, -14.0)
	_flashlight.energy = 0.66
	_flashlight.height = 44.0
	_flashlight.color = Color("#FFF4CF")
	_flashlight.texture = UITheme.cone_light_texture()
	_flashlight.texture_scale = 3.90
	add_child(_flashlight)

func add_panic_spike(amount: float) -> void:
	if is_god_mode():
		return
	var gain_mult := 0.80 if GameData.selected_operator == "swat" else 1.0
	_panic_spike = clampf(_panic_spike + amount * gain_mult, 0.0, 1.0)

func reset_panic() -> void:
	panic_level = 0.0
	_panic_spike = 0.0
	_heartbeat_phase = 0.0
	_heartbeat_dub_t = 0.0
	_heartbeat_dub_pending = false
	_heartbeat_pulse = 0.0
	emit_signal("panic_changed", 0.0, 0.0)

func get_panic_spread_bonus_deg(wid: String = "") -> float:
	var bonus := panic_level * 14.0
	if wid == "shotgun" or wid == "sawed_off" or wid == "flamer":
		bonus *= 0.55
	if is_stealthing():
		bonus *= 0.65
	if is_overwatch_braced():
		bonus *= 0.60
	if GameData.has_perk("thermal_optics"):
		bonus *= 0.50
	return bonus

func _update_panic(delta: float) -> void:
	if is_god_mode():
		panic_level = move_toward(panic_level, 0.0, 2.0 * delta)
		_panic_spike = 0.0
		_heartbeat_phase = 0.0
		_heartbeat_dub_pending = false
		_heartbeat_dub_t = 0.0
		_heartbeat_pulse = move_toward(_heartbeat_pulse, 0.0, 4.5 * delta)
		if absf(panic_level - _last_emitted_panic) >= 0.01 or absf(_heartbeat_pulse - _last_emitted_pulse) >= 0.02:
			_last_emitted_panic = panic_level
			_last_emitted_pulse = _heartbeat_pulse
			emit_signal("panic_changed", panic_level, _heartbeat_pulse)
		return
	_panic_scan_t -= delta
	if _panic_scan_t <= 0.0:
		_panic_scan_t = 0.10
		var nearby_standing := 0
		var grab_count := 0
		var boss_near := false
		var tree := get_tree()
		if tree:
			for z in tree.get_nodes_in_group("zombies"):
				if not is_instance_valid(z) or bool(z.get("is_dead")) or bool(z.get("is_knocked_down")) or bool(z.get("is_sleeper")):
					continue
				if bool(z.get("is_grabbing")):
					grab_count += 1
				var d_sq: float = global_position.distance_squared_to((z as Node2D).global_position)
				if d_sq <= 155.0 * 155.0:
					nearby_standing += 1
				if bool(z.get("is_boss")) and d_sq <= 240.0 * 240.0:
					boss_near = true
			var in_sh := false
			for h in tree.get_nodes_in_group("houses"):
				if is_instance_valid(h) and h.has_method("is_safehouse") and h.is_safehouse() and h.has_method("is_player_inside") and h.is_player_inside():
					in_sh = true
					break
			_cached_in_safehouse = in_sh
		_cached_nearby_standing = nearby_standing
		_cached_grab_count = grab_count
		_cached_boss_near = boss_near
	var target_panic := clampf(
		maxf(0.0, float(_cached_nearby_standing - 1)) * 0.18 + float(_cached_grab_count) * 0.48 + (0.35 if _cached_boss_near else 0.0) + _panic_spike,
		0.0,
		1.0
	)
	_panic_spike = move_toward(_panic_spike, 0.0, 0.35 * delta)
	if target_panic > panic_level:
		var rise_rate := 1.6 * (0.80 if GameData.selected_operator == "swat" else 1.0)
		panic_level = move_toward(panic_level, target_panic, rise_rate * delta)
	else:
		var decay_rate := 0.38 if _cached_in_safehouse else 0.22
		panic_level = move_toward(panic_level, target_panic, decay_rate * delta)
	if panic_level >= 0.30:
		var beat_interval := lerpf(0.83, 0.41, clampf((panic_level - 0.30) / 0.70, 0.0, 1.0))
		_heartbeat_phase += delta
		if _heartbeat_phase >= beat_interval:
			_heartbeat_phase = fmod(_heartbeat_phase, beat_interval)
			_heartbeat_pulse = 1.0
			_heartbeat_dub_pending = true
			_heartbeat_dub_t = beat_interval * 0.28
			SoundFX.play_heartbeat(panic_level, false)
		if _heartbeat_dub_pending:
			_heartbeat_dub_t -= delta
			if _heartbeat_dub_t <= 0.0:
				_heartbeat_dub_pending = false
				_heartbeat_pulse = maxf(_heartbeat_pulse, 0.72)
				SoundFX.play_heartbeat(panic_level * 0.85, true)
	else:
		_heartbeat_phase = 0.0
		_heartbeat_dub_pending = false
		_heartbeat_dub_t = 0.0
	_heartbeat_pulse = move_toward(_heartbeat_pulse, 0.0, 4.5 * delta)
	if absf(panic_level - _last_emitted_panic) >= 0.01 or absf(_heartbeat_pulse - _last_emitted_pulse) >= 0.02:
		_last_emitted_panic = panic_level
		_last_emitted_pulse = _heartbeat_pulse
		emit_signal("panic_changed", panic_level, _heartbeat_pulse)

func get_flashlight_target_scale() -> float:
	var is_night := GameData.is_night_time()
	var vision_mult := float(GameData.run_bonuses.get("vision_range_mult", 1.0))
	var panic_scale := lerpf(1.0, 0.82, clampf(panic_level, 0.0, 1.0))
	return ((260.0 / (128.0 * 0.92)) if is_night else (460.0 / (128.0 * 0.92))) * vision_mult * panic_scale

func _update_flashlight(delta: float) -> void:
	if not is_instance_valid(_flashlight):
		return
	var stick_aim: Vector2 = Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down", 0.20)
	if stick_aim.length() > 0.01:
		_gamepad_aim_active = true
		_last_stick_aim = stick_aim.normalized()
		GameData.set_input_mode("gamepad")
	var aim_dir := _facing
	if _gamepad_aim_active:
		aim_dir = _last_stick_aim
	elif _aim_mode_mouse and not OS.has_feature("mobile") and virtual_joy.length() <= 0.1:
		var beam_origin := global_position + Vector2(0.0, -7.5)
		var mouse_dir := get_global_mouse_position() - beam_origin
		if mouse_dir.length_squared() > 16.0:
			aim_dir = mouse_dir.normalized()
	_aim_direction = aim_dir.normalized()
	if _aim_direction.x < -0.10:
		_aim_left_facing = true
	elif _aim_direction.x > 0.10:
		_aim_left_facing = false
	var tremor_ang := 0.0
	if panic_level > 0.45:
		var t_ms_tremor := float(Time.get_ticks_msec())
		var p_frac := clampf((panic_level - 0.45) / 0.55, 0.0, 1.0)
		tremor_ang = sin(t_ms_tremor * 0.021) * cos(t_ms_tremor * 0.013) * deg_to_rad(2.5) * p_frac
	_flashlight.rotation = lerp_angle(_flashlight.rotation, _aim_direction.angle() + tremor_ang, clampf(24.0 * delta, 0.0, 1.0))
	var is_night := GameData.is_night_time()
	var target_cone_scale := get_flashlight_target_scale()
	_flashlight.texture_scale = lerpf(_flashlight.texture_scale, target_cone_scale, clampf(10.0 * delta, 0.0, 1.0))
	_flashlight.enabled = is_night
	var base_energy := 0.68 if is_night else 0.0
	if (hp < max_hp * 0.30 or panic_level > 0.70) and is_night:
		var t_ms := float(Time.get_ticks_msec())
		var flicker_depth := 0.28 if hp < max_hp * 0.30 else 0.14 * clampf((panic_level - 0.70) / 0.30, 0.0, 1.0)
		_flashlight.energy = base_energy * ((1.0 - flicker_depth) + flicker_depth * absf(sin(t_ms * 0.032) * cos(t_ms * 0.019)))
	else:
		_flashlight.energy = base_energy
	if is_instance_valid(_personal_light):
		_personal_light.enabled = is_night
		_personal_light.energy = 0.50 if is_night else 0.0
	_gun_recoil_offset = lerpf(_gun_recoil_offset, 0.0, clampf(18.0 * delta, 0.0, 1.0))
	_gun_recoil_tilt = lerpf(_gun_recoil_tilt, 0.0, clampf(18.0 * delta, 0.0, 1.0))
	var firearm := _firearm_slot()
	var is_reloading := not firearm.is_empty() and float(firearm.get("reload_timer", 0.0)) > 0.0
	if is_instance_valid(weapon_rig):
		z_index = clampi(int(global_position.y * 0.05) + 100, 1, 240)
		var active_wid := ""
		if selected_weapon_slot >= 0 and selected_weapon_slot < _gun_slots.size():
			active_wid = str(_gun_slots[selected_weapon_slot].get("id", ""))
		weapon_rig.visible = (not _split_rig_active) and (selected_weapon_slot == 0 or active_wid != "")
		var aiming_left := _aim_left_facing
		weapon_rig.z_index = -1 if _aim_direction.y < -0.25 else 2
		var reload_tilt := (0.24 if not aiming_left else -0.24) if is_reloading else 0.0
		var reload_dip := sin(float(Time.get_ticks_msec()) * 0.015) * 2.5 if is_reloading else 0.0
		var walk_bob := absf(sin(_step_phase)) * 1.5 if velocity.length() >= 10.0 else 0.0
		var crouch_dip := 4.5 if is_stealthing() else 0.0
		var body_y_off := -_current_hop - walk_bob + crouch_dip
		weapon_rig.rotation = _aim_direction.angle() + _melee_swing_offset + (_gun_recoil_tilt + _equip_draw_tilt) * (-1.0 if aiming_left else 1.0) + reload_tilt
		# Smooth elliptical 360° chest orbit (zero teleports across cardinal boundaries)
		var chest_center := Vector2(0.0, -7.5)
		var rig_orbit := Vector2(_aim_direction.x * 4.5, _aim_direction.y * 3.0)
		weapon_rig.position = chest_center + rig_orbit + _lunge_offset - _aim_direction * _gun_recoil_offset + Vector2(0.0, reload_dip + body_y_off)
		for slot in _gun_slots:
			var sp: Sprite2D = slot.get("sprite")
			if is_instance_valid(sp):
				sp.flip_v = aiming_left
				if bool(slot.get("is_melee", false)):
					sp.offset = Vector2(18.0, 18.0) if aiming_left else Vector2(18.0, -18.0)
					sp.rotation = -0.62 if aiming_left else 0.62
				_sync_grip_hands_flip(sp, aiming_left, bool(slot.get("is_melee", false)))
				_sync_weapon_arms(slot, aiming_left, body_y_off)

func _create_reload_bar() -> void:
	_reload_bar = Control.new()
	_reload_bar.position = Vector2(-20.0, -34.0)
	_reload_bar.size = Vector2(40.0, 4.0)
	_reload_bar.visible = false
	_reload_bar.z_index = 12
	var bg := ColorRect.new()
	bg.size = Vector2(40.0, 4.0)
	bg.color = Color(0.02, 0.03, 0.04, 0.85)
	_reload_bar.add_child(bg)
	_reload_fill_rect = ColorRect.new()
	_reload_fill_rect.size = Vector2(0.0, 4.0)
	_reload_fill_rect.color = UITheme.AMBER
	_reload_bar.add_child(_reload_fill_rect)
	add_child(_reload_bar)

func toggle_aim_mode() -> void:
	_aim_mode_mouse = not _aim_mode_mouse
	emit_signal("aim_mode_changed", _aim_mode_mouse)

func is_mouse_aim_enabled() -> bool:
	return _aim_mode_mouse

func get_aim_direction() -> Vector2:
	return _aim_direction

func apply_operator() -> void:
	var op := GameData.get_operator_data()
	if sprite:
		_apply_survivor_spriteframes(sprite, op)
	_setup_split_rig(GameData.selected_operator)
	refresh_stats()
	hp = max_hp
	if is_instance_valid(_flashlight):
		_flashlight.texture_scale = get_flashlight_target_scale()
	emit_signal("hp_changed", hp, max_hp)
	emit_signal("xp_changed", xp, xp_req, level)
	_rebuild_weapon_rig(GameData.equipped_weapons)

func is_split_rig_active() -> bool:
	return _split_rig_active

func _split_stance_for_weapon(weapon_id: String, is_melee: bool) -> String:
	if is_melee or weapon_id in ["knife", "baton", "stun_baton", "machete", "fire_axe"]:
		return "melee"
	if weapon_id in ["pistol", "flare_gun"]:
		return "pistol"
	if weapon_id in ["flamer", "rpg", "sawblade"]:
		return "heavy"
	return "long_gun"

func _split_angle_index(dir: Vector2) -> int:
	var d := dir if dir.length_squared() > 0.0001 else Vector2.RIGHT
	var ang := wrapf(d.angle(), 0.0, TAU)
	return int(round(ang / (TAU / 16.0))) % 16

func _setup_split_rig(op_id: String) -> void:
	var legs_path := "res://assets/textures/custom/rig_%s_legs.png" % op_id
	var meta_path := "res://assets/textures/custom/rig_%s_meta.json" % op_id
	var has_split := ResourceLoader.exists(legs_path) and FileAccess.file_exists(meta_path)
	if not has_split:
		_split_rig_active = false
		_split_stance_textures.clear()
		_split_muzzle_offsets.clear()
		_split_melee_hand_idle.clear()
		_split_melee_hand_action.clear()
		_split_melee_wid = ""
		_split_current_stance = ""
		if is_instance_valid(_split_legs_sprite):
			_split_legs_sprite.visible = false
		if is_instance_valid(_split_upper_sprite):
			_split_upper_sprite.visible = false
		if is_instance_valid(_split_melee_sprite):
			_split_melee_sprite.visible = false
		if is_instance_valid(sprite):
			sprite.visible = true
		return

	var meta_raw := FileAccess.get_file_as_string(meta_path)
	var parsed: Variant = JSON.parse_string(meta_raw)
	if not (parsed is Dictionary):
		_split_rig_active = false
		return
	var meta: Dictionary = parsed as Dictionary
	var stances_dict: Dictionary = meta.get("stances", {})
	_split_stance_textures.clear()
	_split_muzzle_offsets.clear()
	_split_melee_hand_idle.clear()
	_split_melee_hand_action.clear()
	_split_melee_wid = ""
	for st_key in stances_dict.keys():
		var st_entry: Dictionary = stances_dict[st_key]
		var st_sheet := str(st_entry.get("sheet", ""))
		if ResourceLoader.exists(st_sheet):
			_split_stance_textures[str(st_key)] = load(st_sheet) as Texture2D
		var raw_muzzles: Array = st_entry.get("muzzle_offsets", [])
		var vec_muzzles: Array[Vector2] = []
		for pt in raw_muzzles:
			if pt is Array and pt.size() >= 2:
				vec_muzzles.append(Vector2(float(pt[0]), float(pt[1])))
		_split_muzzle_offsets[str(st_key)] = vec_muzzles
		if str(st_key) == "melee":
			for pt_i in st_entry.get("hand_offsets_idle", []):
				if pt_i is Array and pt_i.size() >= 2:
					_split_melee_hand_idle.append(Vector2(float(pt_i[0]), float(pt_i[1])))
			for pt_a in st_entry.get("hand_offsets_action", []):
				if pt_a is Array and pt_a.size() >= 2:
					_split_melee_hand_action.append(Vector2(float(pt_a[0]), float(pt_a[1])))

	if _split_stance_textures.is_empty():
		_split_rig_active = false
		return

	var parent_node: Node2D = visual_pivot if is_instance_valid(visual_pivot) else self
	if not is_instance_valid(_split_legs_sprite):
		_split_legs_sprite = Sprite2D.new()
		_split_legs_sprite.name = "SplitRigLegs"
		_split_legs_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_split_legs_sprite.hframes = 4
		_split_legs_sprite.vframes = 4
		_split_legs_sprite.z_index = 0
		parent_node.add_child(_split_legs_sprite)
	_split_legs_sprite.texture = load(legs_path) as Texture2D
	_split_legs_sprite.scale = SPLIT_RIG_SCALE
	_split_legs_sprite.position = SPLIT_RIG_BASE_POS
	_split_legs_sprite.frame_coords = Vector2i(1, 1)
	_split_legs_sprite.modulate = Color.WHITE
	_split_legs_sprite.visible = true

	if not is_instance_valid(_split_upper_sprite):
		_split_upper_sprite = Sprite2D.new()
		_split_upper_sprite.name = "SplitRigUpper"
		_split_upper_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_split_upper_sprite.hframes = 16
		_split_upper_sprite.vframes = 2
		_split_upper_sprite.z_index = 1
		parent_node.add_child(_split_upper_sprite)
	_split_upper_sprite.scale = SPLIT_RIG_SCALE
	_split_upper_sprite.position = SPLIT_RIG_BASE_POS
	_split_upper_sprite.modulate = Color.WHITE
	_split_upper_sprite.visible = true

	if not is_instance_valid(_split_melee_sprite):
		_split_melee_sprite = Sprite2D.new()
		_split_melee_sprite.name = "SplitRigMeleeWeapon"
		_split_melee_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_split_melee_sprite.z_index = 2
		parent_node.add_child(_split_melee_sprite)
	_split_melee_sprite.visible = false
	_split_melee_wid = ""

	_split_current_stance = ""
	_split_leg_phase = 1.0
	_split_rig_active = true
	if is_instance_valid(sprite):
		sprite.visible = false
	if is_instance_valid(weapon_rig):
		weapon_rig.visible = false
	if is_instance_valid(_back_holster_sprite):
		_back_holster_sprite.visible = false

func _update_split_rig(delta: float, moving: bool, spd: float, backpedaling: bool, target_tint: Color) -> void:
	if not _split_rig_active or not is_instance_valid(_split_legs_sprite) or not is_instance_valid(_split_upper_sprite):
		return
	_split_draw_pop = maxf(0.0, _split_draw_pop - delta * 6.0)
	_split_legs_sprite.visible = true
	_split_upper_sprite.visible = true
	if is_instance_valid(sprite):
		sprite.visible = false
	if is_instance_valid(weapon_rig):
		weapon_rig.visible = false
	if is_instance_valid(_back_holster_sprite):
		_back_holster_sprite.visible = false

	# 1. Legs follow movement direction (or aim direction when idle / backpedaling)
	var leg_vec := _aim_direction if (not moving or backpedaling or velocity.length_squared() < 16.0) else velocity.normalized()
	var leg_dir := _dir_suffix(leg_vec)
	var leg_row := 1
	match leg_dir:
		"right":
			leg_row = 0
		"down":
			leg_row = 1
		"left":
			leg_row = 2
		"up":
			leg_row = 3
	if moving:
		var walk_fps := 9.2 * clampf(spd / maxf(1.0, base_speed), 0.75, 1.35)
		_split_leg_phase += delta * walk_fps * (-0.85 if backpedaling else 1.0)
		var leg_col := posmod(int(floor(_split_leg_phase)), 4)
		_split_legs_sprite.frame_coords = Vector2i(leg_col, leg_row)
	else:
		_split_leg_phase = 1.0
		_split_legs_sprite.frame_coords = Vector2i(1, leg_row)
	if _stomp_anim_t > 0.0:
		_split_legs_sprite.frame_coords = Vector2i(2, leg_row)

	# 2. Armed upper torso selects stance sheet + exact 16-angle column + ready/action row
	var active_wid := "pistol"
	var active_melee := false
	if selected_weapon_slot >= 0 and selected_weapon_slot < _gun_slots.size():
		var slot: Dictionary = _gun_slots[selected_weapon_slot]
		active_wid = str(slot.get("id", "pistol"))
		active_melee = bool(slot.get("is_melee", false))
	var stance := _split_stance_for_weapon(active_wid, active_melee)
	if stance != _split_current_stance and _split_stance_textures.has(stance):
		_split_upper_sprite.texture = _split_stance_textures[stance] as Texture2D
		_split_current_stance = stance
	elif _split_upper_sprite.texture == null and _split_stance_textures.has("long_gun"):
		_split_upper_sprite.texture = _split_stance_textures["long_gun"] as Texture2D
		_split_current_stance = "long_gun"

	var angle_col := _split_angle_index(_aim_direction)
	var action_row := 0
	if active_melee:
		if _melee_sheet_timer > 0.08 or (_melee_animating and absf(_melee_swing_offset) > 0.45):
			action_row = 1
	else:
		if _gun_recoil_offset > 1.2 or _attack_anim_t > 0.11:
			action_row = 1
	_split_upper_sprite.frame_coords = Vector2i(angle_col, action_row)

	var firearm := _firearm_slot()
	var is_reloading := not firearm.is_empty() and float(firearm.get("reload_timer", 0.0)) > 0.0
	var reload_dip := sin(float(Time.get_ticks_msec()) * 0.015) * 2.2 if is_reloading else 0.0
	var stomp_dip := 3.0 if _stomp_anim_t > 0.0 else 0.0
	var pop_scale := 1.0 + _split_draw_pop * 0.10
	_split_upper_sprite.position = SPLIT_RIG_BASE_POS + Vector2(0.0, reload_dip + stomp_dip)
	_split_upper_sprite.scale = SPLIT_RIG_SCALE * Vector2(pop_scale, pop_scale)

	var cur_mod := _split_legs_sprite.modulate.lerp(target_tint, clampf(12.0 * delta, 0.0, 1.0))
	_split_legs_sprite.modulate = cur_mod
	_split_upper_sprite.modulate = cur_mod

	# 3. Real per-weapon melee sprite anchored to the 3D-projected right fist with live swing sweep
	if is_instance_valid(_split_melee_sprite):
		if active_melee:
			if _split_melee_wid != active_wid or _split_melee_sprite.texture == null:
				_split_melee_wid = active_wid
				var mw: Dictionary = GameData.WEAPONS.get(active_wid, {}) as Dictionary
				var mtex_path: String = str(mw.get("texture", ""))
				_split_melee_sprite.texture = (load(mtex_path) as Texture2D) if ResourceLoader.exists(mtex_path) else null
			var hand_pt: Vector2 = Vector2(_aim_direction.x * 8.0, _aim_direction.y * 5.0 - 2.0)
			if action_row == 1 and angle_col < _split_melee_hand_action.size():
				hand_pt = _split_melee_hand_action[angle_col]
			elif angle_col < _split_melee_hand_idle.size():
				hand_pt = _split_melee_hand_idle[angle_col]
			_split_melee_sprite.position = _split_upper_sprite.position + hand_pt * _split_upper_sprite.scale
			var aim_left: bool = _aim_left_facing
			_split_melee_sprite.flip_v = aim_left
			_split_melee_sprite.offset = Vector2(20.5, 20.5) if aim_left else Vector2(20.5, -20.5)
			var guard_rot: float = (_aim_direction.angle() - (PI * 0.25) + 0.55) if aim_left else (_aim_direction.angle() + (PI * 0.25) - 0.55)
			_split_melee_sprite.rotation = guard_rot + _melee_swing_offset
			var melee_sc: float = 0.62 if active_wid == "fire_axe" else (0.54 if active_wid == "machete" else (0.38 if active_wid == "knife" else 0.48))
			_split_melee_sprite.scale = Vector2(melee_sc, melee_sc) * pop_scale
			_split_melee_sprite.z_index = 0 if (_aim_direction.y < -0.45 and action_row == 0) else 2
			_split_melee_sprite.modulate = cur_mod
			_split_melee_sprite.visible = (_split_melee_sprite.texture != null)
		else:
			_split_melee_sprite.visible = false

func _apply_survivor_spriteframes(sp: AnimatedSprite2D, op: Dictionary) -> void:
	var sprite_id := str(op.get("sprite_id", ""))
	var sf_path := "res://assets/textures/custom/hero_%s_spriteframes.tres" % sprite_id
	if not ResourceLoader.exists(sf_path):
		push_error("Missing custom hero SpriteFrames resource: %s" % sf_path)
		sp.visible = false
		return
	sp.sprite_frames = load(sf_path) as SpriteFrames
	sp.scale = HERO_SPRITE_SCALE
	sp.position = Vector2(0.0, -27.0)
	sp.flip_h = false
	_base_sprite_modulate = Color.WHITE
	sp.modulate = _base_sprite_modulate
	sp.speed_scale = 1.0
	sp.visible = true
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var outline_mat := ShaderMaterial.new()
	outline_mat.shader = OPERATOR_OUTLINE_SHADER
	sp.material = outline_mat
	sp.play("walk_down")

func refresh_stats() -> void:
	var old_max := max_hp
	var old_max_stamina := max_stamina
	max_hp = base_max_hp + float(GameData.run_bonuses.get("max_hp_bonus", 0.0))
	if max_hp > old_max:
		hp = minf(max_hp, hp + (max_hp - old_max))
	else:
		hp = minf(hp, max_hp)
	emit_signal("hp_changed", hp, max_hp)
	max_stamina = base_max_stamina + float(GameData.run_bonuses.get("max_stamina_bonus", 0.0))
	if max_stamina > old_max_stamina:
		stamina = minf(max_stamina, stamina + max_stamina - old_max_stamina)
	else:
		stamina = minf(stamina, max_stamina)
	emit_signal("stamina_changed", stamina, max_stamina)

	if magnet_area:
		var shape := magnet_area.get_node_or_null("CollisionShape2D")
		if shape and shape.shape is CircleShape2D:
			shape.shape.radius = 125.0 * float(GameData.run_bonuses.get("magnet_mult", 1.0))

func _weapon_target_length(weapon_id: String) -> float:
	if weapon_id in ["pistol", "knife", "baton", "flare_gun"]:
		return 26.0
	if weapon_id in ["smg", "sawed_off", "machete"]:
		return 32.0
	if weapon_id in ["shotgun", "rifle", "carbine", "crossbow", "flamer", "rpg", "sawblade", "fire_axe"]:
		return 38.0
	return 32.0

func _normalized_weapon_scale(tex: Texture2D, weapon_id: String) -> Vector2:
	var tex_size := tex.get_size() if tex else Vector2(16.0, 16.0)
	var max_dim := maxf(1.0, maxf(tex_size.x, tex_size.y))
	var target_len := minf(_weapon_target_length(weapon_id), 42.0)
	var s := target_len / max_dim
	return Vector2(s, s)

var _glove_grip_tex: Texture2D = null

func _get_glove_grip_texture() -> Texture2D:
	if _glove_grip_tex != null:
		return _glove_grip_tex
	var img := Image.create(6, 6, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(6):
		for x in range(6):
			if (x == 0 or x == 5) and (y == 0 or y == 5):
				continue
			if x == 0 or x == 5 or y == 0 or y == 5:
				img.set_pixel(x, y, Color("#0c1016"))
			elif (x == 2 or x == 3) and y == 1:
				img.set_pixel(x, y, Color("#4b5563"))
			elif y == 4:
				img.set_pixel(x, y, Color("#1c2128"))
			else:
				img.set_pixel(x, y, Color("#2c3440"))
	_glove_grip_tex = ImageTexture.create_from_image(img)
	return _glove_grip_tex

func _operator_sleeve_colors() -> Dictionary:
	match GameData.selected_operator:
		"scout":
			return {"sleeve": Color("#43593e"), "cuff": Color("#62805b")}
		"pyro":
			return {"sleeve": Color("#463932"), "cuff": Color("#d96b27")}
		"medic":
			return {"sleeve": Color("#d4dfe9"), "cuff": Color("#2e98a4")}
		_:
			return {"sleeve": Color("#2c3d59"), "cuff": Color("#47628a")}

func _weapon_mount_config(weapon_id: String, is_melee: bool) -> Dictionary:
	if is_melee:
		return {"pos": Vector2(5.5, 0.5), "offset_frac": 0.0}
	if weapon_id in ["pistol", "flare_gun"]:
		return {"pos": Vector2(7.5, -0.5), "offset_frac": 0.16}
	if weapon_id in ["smg", "sawed_off"]:
		return {"pos": Vector2(7.0, 0.0), "offset_frac": 0.10}
	return {"pos": Vector2(6.5, 0.0), "offset_frac": 0.08}

func _weapon_grip_points(weapon_id: String, is_melee: bool) -> Array[Vector2]:
	if is_melee:
		# Melee sprite offset places handle directly at local (0, 0) wrist pivot
		if weapon_id == "fire_axe":
			return [Vector2(0.0, 0.0), Vector2(8.0, -8.0)]
		return [Vector2(0.0, 0.0)]
	match weapon_id:
		"pistol":
			return [Vector2(-19.0, 12.0)]
		"flare_gun":
			return [Vector2(-20.0, 12.0)]
		"smg":
			return [Vector2(-4.0, 12.0), Vector2(8.0, 6.0)]
		"shotgun":
			return [Vector2(-18.0, 3.0), Vector2(9.0, 0.0)]
		"sawed_off":
			return [Vector2(-20.0, 6.0), Vector2(6.0, 0.0)]
		"rifle":
			return [Vector2(-11.0, 4.0), Vector2(10.0, 1.0)]
		"flamer":
			return [Vector2(-7.0, 9.0), Vector2(8.0, 5.0)]
		"rpg":
			return [Vector2(-6.0, 5.0), Vector2(12.0, 2.0)]
		"sawblade":
			return [Vector2(-18.0, 9.0), Vector2(7.0, 4.0)]
		"crossbow":
			return [Vector2(-13.0, 8.0), Vector2(8.0, 4.0)]
		_:
			return [Vector2(-14.0, 8.0)]

func _attach_grip_hands(weapon_sprite: Sprite2D, weapon_id: String, is_melee: bool) -> Array[Sprite2D]:
	var hands: Array[Sprite2D] = []
	if not is_instance_valid(weapon_sprite):
		return hands
	var grip_tex := _get_glove_grip_texture()
	var points := _weapon_grip_points(weapon_id, is_melee)
	var inv_x := 1.0 / maxf(0.1, weapon_sprite.scale.x)
	var inv_y := 1.0 / maxf(0.1, weapon_sprite.scale.y)
	for idx in range(points.size()):
		var pt := points[idx]
		var hand := Sprite2D.new()
		hand.name = "GripHand_%d" % idx
		hand.texture = grip_tex
		hand.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		hand.position = Vector2(pt.x, pt.y) if is_melee else Vector2(pt.x + weapon_sprite.offset.x, pt.y)
		var hand_mult := 1.05 if idx == 0 else 0.92
		hand.scale = Vector2(inv_x * hand_mult, inv_y * hand_mult)
		hand.z_index = 2
		hand.set_meta("is_grip_hand", true)
		hand.set_meta("grip_base_y", pt.y)
		weapon_sprite.add_child(hand)
		hands.append(hand)
	return hands

func _create_arm_segments(hand_count: int) -> Array[Node2D]:
	var arms: Array[Node2D] = []
	if not is_instance_valid(weapon_rig):
		return arms
	var cols := _operator_sleeve_colors()
	var sleeve_col: Color = cols["sleeve"]
	var cuff_col: Color = cols["cuff"]
	for idx in range(hand_count):
		var arm_node := Node2D.new()
		arm_node.name = "ArmSleeve_%d" % idx
		arm_node.z_index = 1 if idx == 0 else -1
		var outline_poly := Polygon2D.new()
		outline_poly.name = "Outline"
		outline_poly.color = Color("#111318")
		arm_node.add_child(outline_poly)
		var fill_poly := Polygon2D.new()
		fill_poly.name = "Fill"
		fill_poly.color = sleeve_col if idx == 0 else sleeve_col.darkened(0.22)
		arm_node.add_child(fill_poly)
		var cuff_poly := Polygon2D.new()
		cuff_poly.name = "Cuff"
		cuff_poly.color = cuff_col if idx == 0 else cuff_col.darkened(0.18)
		arm_node.add_child(cuff_poly)
		weapon_rig.add_child(arm_node)
		arms.append(arm_node)
	return arms

func _update_arm_polygon(arm_node: Node2D, p_start: Vector2, p_end: Vector2, half_w: float) -> void:
	if not is_instance_valid(arm_node):
		return
	var diff := p_end - p_start
	var length := diff.length()
	if length < 0.5:
		arm_node.visible = false
		return
	var dir := diff / length
	var perp := Vector2(-dir.y, dir.x)
	var ow := half_w + 1.0
	var s_out := p_start - dir * 1.0
	var e_out := p_end + dir * 0.5
	var outline_poly := arm_node.get_node_or_null("Outline") as Polygon2D
	if outline_poly:
		outline_poly.polygon = PackedVector2Array([
			s_out + perp * ow, e_out + perp * ow, e_out - perp * ow, s_out - perp * ow
		])
	var fill_poly := arm_node.get_node_or_null("Fill") as Polygon2D
	if fill_poly:
		fill_poly.polygon = PackedVector2Array([
			p_start + perp * half_w, p_end + perp * half_w, p_end - perp * half_w, p_start - perp * half_w
		])
	var cuff_poly := arm_node.get_node_or_null("Cuff") as Polygon2D
	if cuff_poly:
		var cuff_start := p_end - dir * minf(2.6, length * 0.45)
		cuff_poly.polygon = PackedVector2Array([
			cuff_start + perp * half_w, p_end + perp * half_w, p_end - perp * half_w, cuff_start - perp * half_w
		])

func _sync_weapon_arms(slot: Dictionary, aiming_left: bool, body_y_off: float = 0.0) -> void:
	var sp: Sprite2D = slot.get("sprite")
	var hands: Array = slot.get("grip_hands", [])
	var arms: Array = slot.get("arms", [])
	if not is_instance_valid(sp) or not is_instance_valid(weapon_rig):
		return
	var rig_inv := weapon_rig.transform.affine_inverse()
	var sh_y := -9.5 + body_y_off
	var two_handed := hands.size() >= 2
	var spread_side := -1.0 if aiming_left else 1.0
	for idx in range(mini(hands.size(), arms.size())):
		var arm_node := arms[idx] as Node2D
		var hand_sp := hands[idx] as Sprite2D
		if not is_instance_valid(arm_node) or not is_instance_valid(hand_sp):
			continue
		arm_node.visible = sp.visible
		if not sp.visible:
			continue
		# Pin shoulders to the character's torso in player-local space so sleeves stay attached through 360°
		var shoulder_player: Vector2
		if not two_handed:
			var sx := clampf(_aim_direction.x * 4.5, -4.5, 4.5)
			shoulder_player = Vector2(sx, sh_y)
		elif idx == 0:
			var sx_rear := lerpf(-2.4 * spread_side, -4.6 * signf(_aim_direction.x), absf(_aim_direction.x)) if absf(_aim_direction.x) > 0.01 else -2.4 * spread_side
			shoulder_player = Vector2(sx_rear, sh_y + 0.4)
		else:
			var sx_front := lerpf(2.4 * spread_side, 4.6 * signf(_aim_direction.x), absf(_aim_direction.x)) if absf(_aim_direction.x) > 0.01 else 2.4 * spread_side
			shoulder_player = Vector2(sx_front, sh_y - 0.3)
		var shoulder_pt: Vector2 = rig_inv * shoulder_player
		var hand_pt: Vector2 = sp.transform * hand_sp.position
		_update_arm_polygon(arm_node, shoulder_pt, hand_pt, 2.3 if idx == 0 else 2.0)

func _sync_grip_hands_flip(weapon_sprite: Sprite2D, flipped_v: bool, is_melee: bool = false) -> void:
	for child in weapon_sprite.get_children():
		if child is Sprite2D and child.get_meta("is_grip_hand", false):
			var base_y := float(child.get_meta("grip_base_y", 0.0))
			child.position.y = -base_y if flipped_v else base_y
			child.flip_v = flipped_v
			if is_melee and base_y == 0.0:
				child.position = Vector2.ZERO

func _rebuild_weapon_rig(weapons: Array) -> void:
	if not weapon_rig:
		return
	weapon_rig.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var old_slots: Dictionary = {}
	for slot in _gun_slots:
		old_slots[str(slot["id"])] = slot
	for c in weapon_rig.get_children():
		c.queue_free()
	_gun_slots.clear()

	for i in range(mini(weapons.size(), GameData.MAX_WEAPON_SLOTS)):
		var w: Dictionary = weapons[i]
		if w.is_empty():
			continue
		var wdata: Dictionary = GameData.WEAPONS.get(w["id"], GameData.WEAPONS["pistol"])
		var sp := Sprite2D.new()
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if ResourceLoader.exists(wdata["texture"]):
			sp.texture = load(wdata["texture"])
		sp.scale = _normalized_weapon_scale(sp.texture, str(w["id"]))
		var tex_size := sp.texture.get_size() if sp.texture else Vector2(16.0, 16.0)
		var is_melee_tex := str(wdata.get("mode", "")) == "melee"
		var mount_cfg := _weapon_mount_config(str(w["id"]), is_melee_tex)
		sp.offset = Vector2(18.0, -18.0) if is_melee_tex else Vector2(tex_size.x * float(mount_cfg["offset_frac"]), 0.0)
		sp.modulate = Color.WHITE
		sp.position = mount_cfg["pos"] as Vector2
		if is_melee_tex:
			sp.rotation = 0.62
		var grip_hands := _attach_grip_hands(sp, str(w["id"]), is_melee_tex)
		weapon_rig.add_child(sp)
		var arm_nodes := _create_arm_segments(grip_hands.size())
		var old_slot: Dictionary = old_slots.get(str(w["id"]), {})
		var mag_size := int(wdata.get("mag_size", 12))
		var is_melee := str(wdata.get("mode", "ranged")) == "melee"
		var ammo: int = int(old_slot.get("ammo", mini(mag_size, GameData.starting_magazine_rounds) if (str(w["id"]) == GameData.starting_firearm and old_slots.is_empty()) else mag_size))
		_gun_slots.append({
			"id": w["id"],
			"tier": int(w.get("tier", 1)),
			"modifier": str(w.get("modifier", "")),
			"sprite": sp,
			"grip_hands": grip_hands,
			"arms": arm_nodes,
			"base_scale": sp.scale,
			"mount_pos": sp.position,
			"cd": 0.0,
			"recoil": 0.0,
			"is_melee": is_melee,
			"durability": float(old_slot.get("durability", 100.0)) if is_melee else 0.0,
			"ammo_type": GameData.ammo_type_for_weapon(str(w["id"])),
			"mag_size": mag_size,
			"ammo": ammo,
			"reload_time": float(wdata.get("reload_time", 1.0)),
			"base_reload_time": float(wdata.get("reload_time", 1.0)),
			"reload_timer": 0.0,
			"reload_amount": 0
		})
	_update_weapon_visibility()
	_update_back_holster()
	if _split_rig_active:
		_update_split_rig(0.0, velocity.length() >= 10.0, velocity.length(), false, _base_sprite_modulate)

func _physics_process(delta: float) -> void:
	if hp <= 0.0:
		return
	invuln_timer = maxf(0.0, invuln_timer - delta)
	dash_cd = maxf(0.0, dash_cd - delta)
	_dry_fire_lock = maxf(0.0, _dry_fire_lock - delta)
	_adrenaline_timer = maxf(0.0, _adrenaline_timer - delta)
	_salvage_surge_timer = maxf(0.0, _salvage_surge_timer - delta)
	_reactive_cd = maxf(0.0, _reactive_cd - delta)
	_reactive_speed_timer = maxf(0.0, _reactive_speed_timer - delta)
	_vault_surge_cd = maxf(0.0, _vault_surge_cd - delta)
	_vault_surge_timer = maxf(0.0, _vault_surge_timer - delta)
	if _cqc_combo_timer > 0.0:
		_cqc_combo_timer = maxf(0.0, _cqc_combo_timer - delta)
		if _cqc_combo_timer <= 0.0:
			_cqc_combo_stacks = 0
			_cqc_combo_hits = 0
	if is_stealthing():
		_stealth_ambush_timer = 1.5
	else:
		_stealth_ambush_timer = maxf(0.0, _stealth_ambush_timer - delta)
	if GameData.has_perk("overwatch_brace") and velocity.length() < 15.0:
		_overwatch_hold_t = minf(2.0, _overwatch_hold_t + delta)
	else:
		_overwatch_hold_t = 0.0
	_vamp_stomp_cd = maxf(0.0, _vamp_stomp_cd - delta)
	_triage_buff_timer = maxf(0.0, _triage_buff_timer - delta)
	var prev_chill := _cryo_chill_timer
	_cryo_chill_timer = maxf(0.0, _cryo_chill_timer - delta)
	if prev_chill > 0.0:
		_emit_cryo_chill_if_changed()
	_hp_regen_t += delta
	if _hp_regen_t >= 1.0:
		_hp_regen_t -= 1.0
		var regen := float(GameData.run_bonuses.get("hp_regen", 0.0))
		if float(GameData.run_bonuses.get("hp_regen_inside", 0.0)) > 0.0:
			for house in get_tree().get_nodes_in_group("houses"):
				if house.has_method("is_player_inside") and house.is_player_inside():
					regen += float(GameData.run_bonuses["hp_regen_inside"])
					break
		if GameData.has_perk("bastion_pulse") and is_in_powered_safehouse():
			regen += 1.5
		if regen > 0.0:
			heal(regen)
	if bleeding_time > 0.0:
		bleeding_time = maxf(0.0, bleeding_time - delta)
		_bleed_tick += delta
		if _bleed_tick >= 1.0:
			_bleed_tick -= 1.0
			take_damage(2.0, false)
	else:
		_bleed_tick = 0.0

	# Movement input (Keyboard + Virtual Joystick)
	var move_vec := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if virtual_joy.length() > 0.1:
		move_vec = virtual_joy
	if is_searching:
		move_vec = Vector2.ZERO
	var gp_sprint: bool = false
	for pad_id in Input.get_connected_joypads():
		if Input.get_joy_axis(pad_id, JOY_AXIS_TRIGGER_LEFT) > 0.25:
			gp_sprint = true
			GameData.set_input_mode("gamepad")
			break
	var sprinting: bool = not is_searching and move_vec.length() > 0.05 and (Input.is_action_pressed("sprint") or Input.is_key_pressed(KEY_SHIFT) or gp_sprint) and stamina > 0.0
	if sprinting and is_crouching:
		set_crouching(false)
	is_sprinting_now = sprinting
	var stamina_before: float = stamina
	var stam_regen_mult: float = float(GameData.run_bonuses.get("stamina_regen_mult", 1.0))
	if sprinting:
		stamina = maxf(0.0, stamina - 18.0 * delta)
	else:
		stamina = minf(max_stamina, stamina + (9.0 if move_vec.length() > 0.05 else 16.0) * stam_regen_mult * delta)
	if not is_equal_approx(stamina_before, stamina):
		emit_signal("stamina_changed", stamina, max_stamina)

	if move_vec.length() > 0.05:
		_facing = move_vec.normalized()
	if sprite and sprite.sprite_frames == null:
		if _aim_mode_mouse and virtual_joy.length() <= 0.1 and Input.get_connected_joypads().is_empty():
			var dx := get_global_mouse_position().x - global_position.x
			if absf(dx) > 6.0:
				sprite.flip_h = dx < 0.0
		elif absf(move_vec.x) > 0.05:
			sprite.flip_h = move_vec.x < 0.0

	if Input.is_action_just_pressed("dash"):
		trigger_shove()

	var grab_count: int = _cached_grab_count
	var blackout_slow: float = 1.0
	if not GameData.is_daily_outbreak and GameData.has_mutator("cryo_blackout"):
		var cur_scene: Node = get_tree().current_scene
		var blackout_host: Node = cur_scene if (is_instance_valid(cur_scene) and cur_scene.get("_blackout_active") != null) else (get_parent().get_parent() if is_instance_valid(get_parent()) else null)
		if is_instance_valid(blackout_host) and blackout_host.get("_blackout_active") == true:
			blackout_slow = 0.90
	var spd: float = base_speed * float(GameData.run_bonuses.get("speed_mult", 1.0)) * GameData.get_fever_speed_mult() * (1.25 if _adrenaline_timer > 0.0 else 1.0) * (1.15 if _salvage_surge_timer > 0.0 else 1.0) * (1.20 if _triage_buff_timer > 0.0 else 1.0) * (1.15 if _reactive_speed_timer > 0.0 else 1.0) * (1.30 if _vault_surge_timer > 0.0 else 1.0) * (0.74 if _cryo_chill_timer > 0.0 else 1.0) * blackout_slow
	if grab_count > 0:
		spd *= pow(0.55, mini(grab_count, 3))
	elif sprinting:
		spd *= 1.45
	elif is_stealthing():
		spd *= 0.55
	elif stamina <= 0.0:
		spd *= 0.72
	velocity = move_vec * spd

	if GameData.fever_level >= 25.0 and not is_god_mode():
		var fever_drain: float = 2.5 if (GameData.has_perk("fever_mutation") and GameData.fever_level >= 75.0) else 1.2
		hp = maxf(1.0, hp - fever_drain * delta)
		emit_signal("hp_changed", hp, max_hp)

	move_and_slide()
	if move_vec.length() > 0.05 and not is_searching:
		_step_noise_t -= delta
		if _step_noise_t <= 0.0:
			var arena_node := get_tree().current_scene
			var move_noise_mult := float(GameData.run_bonuses.get("move_noise_mult", 1.0))
			var indoors_now := _is_player_indoors()
			if sprinting:
				var sprint_mult := 0.5 if GameData.selected_operator == "scout" else 1.0
				_step_noise_t = 0.24
				GameData.add_noise(1.2 * move_noise_mult * sprint_mult)
				if arena_node and arena_node.has_method("emit_noise"):
					arena_node.emit_noise(global_position, 190.0 * move_noise_mult * sprint_mult, 1 if GameData.selected_operator == "scout" else 2)
				_spawn_noise_ring(46.0 * move_noise_mult * sprint_mult, Color(1.0, 0.76, 0.32, 0.36))
				SoundFX.play_player_step(true, false, indoors_now)
			elif is_stealthing():
				_step_noise_t = 0.46
				if arena_node and arena_node.has_method("emit_noise"):
					arena_node.emit_noise(global_position, 45.0 * move_noise_mult, 0)
				SoundFX.play_player_step(false, true, indoors_now)
			else:
				_step_noise_t = 0.34
				if arena_node and arena_node.has_method("emit_noise"):
					arena_node.emit_noise(global_position, 130.0 * move_noise_mult, 1)
				SoundFX.play_player_step(false, false, indoors_now)
	else:
		_step_noise_t = 0.06

	for i in range(_noise_rings.size() - 1, -1, -1):
		_noise_rings[i]["age"] = float(_noise_rings[i]["age"]) + delta
		if float(_noise_rings[i]["age"]) >= float(_noise_rings[i]["duration"]):
			_noise_rings.remove_at(i)

	if sprinting and GameData.selected_operator != "scout":
		for ci in range(get_slide_collision_count()):
			var col := get_slide_collision(ci).get_collider()
			if is_instance_valid(col) and col.has_method("trigger_alarm"):
				col.trigger_alarm()
	_update_panic(delta)
	_update_flashlight(delta)
	_animate_body(delta, move_vec)
	_process_weapons(delta)
	_process_bim_regen(delta)
	var firearm: Dictionary = _firearm_slot()
	var needs_draw: bool = (not _noise_rings.is_empty()) or (not firearm.is_empty() and float(firearm.get("reload_timer", 0.0)) > 0.0)
	if needs_draw or _was_drawing_overlay:
		queue_redraw()
	_was_drawing_overlay = needs_draw

func _draw() -> void:
	if _noise_ring_tex == null and ResourceLoader.exists("res://assets/textures/fx/fx_noise_ring.png"):
		_noise_ring_tex = load("res://assets/textures/fx/fx_noise_ring.png") as Texture2D
	for ring in _noise_rings:
		var progress := clampf(float(ring["age"]) / maxf(0.01, float(ring["duration"])), 0.0, 1.0)
		var r := lerpf(10.0, float(ring["max_radius"]), progress)
		var col: Color = ring["color"]
		col.a *= (1.0 - progress)
		var center: Vector2 = ring["world_pos"] - global_position + Vector2(0.0, 12.0)
		if _noise_ring_tex != null:
			draw_texture_rect(_noise_ring_tex, Rect2(center - Vector2(r, r), Vector2(r * 2.0, r * 2.0)), false, col)
		else:
			draw_arc(center, r, 0.0, TAU, 28, col, 1.5)
	var firearm := _firearm_slot()
	if not firearm.is_empty() and float(firearm.get("reload_timer", 0.0)) > 0.0:
		var total_rt := maxf(0.1, float(firearm.get("reload_time", 1.0)))
		var pct := clampf(1.0 - float(firearm["reload_timer"]) / total_rt, 0.0, 1.0)
		draw_rect(Rect2(-18, -32, 36, 5), Color("#0F172A"))
		draw_rect(Rect2(-17, -31, 34.0 * pct, 3), UITheme.AMBER)

func _process_bim_regen(_delta: float) -> void:
	# Throwables are finite consumables replenished via Workbench crafting, crates, Wave Shop, and Kuro dispatches.
	pass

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
	var fire_bonus := float(GameData.run_bonuses.get("fire_damage_mult", 1.0)) if GameData.equipped_bim == "molotov" else 1.0
	bim.damage = float(bdata["damage"]) * float(GameData.run_bonuses.get("throwable_mult", 1.0)) * fire_bonus
	bim.blast_radius = float(bdata["radius"])
	bim.global_position = global_position
	bim.target_pos = target_pos
	get_tree().current_scene.add_child(bim)
	_lunge_offset = (target_pos - global_position).normalized() * 5.0
	_squash_scale = Vector2(1.08, 0.92)
	GameData.add_noise(float(bdata.get("noise_rating", 0.0)))
	if GameData.equipped_bim != "firecracker":
		SoundFX.play("powerup", 0.15, -4.0)

func _unhandled_input(event: InputEvent) -> void:
	if not GameData.is_run_active or get_tree().paused:
		return
	if event is InputEventMouseMotion and (event as InputEventMouseMotion).relative.length() > 6.0:
		_gamepad_aim_active = false
		GameData.set_input_mode("kbm")
		return
	if event is InputEventJoypadMotion:
		if absf((event as InputEventJoypadMotion).axis_value) > 0.30:
			GameData.set_input_mode("gamepad")
		return
	if event is InputEventJoypadButton:
		var jb: InputEventJoypadButton = event as InputEventJoypadButton
		GameData.set_input_mode("gamepad")
		match jb.button_index:
			JOY_BUTTON_X:
				GameData.gamepad_interact_held = jb.pressed
				if jb.pressed:
					var arena_node: Node = get_tree().current_scene
					if is_instance_valid(arena_node) and arena_node.has_method("_on_touch_interact_pressed"):
						arena_node._on_touch_interact_pressed()
				get_viewport().set_input_as_handled()
			JOY_BUTTON_B:
				GameData.gamepad_barricade_held = jb.pressed
				get_viewport().set_input_as_handled()
			JOY_BUTTON_Y:
				if jb.pressed:
					_reload_all()
				get_viewport().set_input_as_handled()
			JOY_BUTTON_LEFT_SHOULDER:
				if jb.pressed and _gun_slots.size() > 1:
					select_weapon_slot(1 if selected_weapon_slot == 0 else 0)
				get_viewport().set_input_as_handled()
			JOY_BUTTON_RIGHT_SHOULDER:
				if jb.pressed:
					throw_bim(global_position + _aim_direction * 180.0)
				get_viewport().set_input_as_handled()
			JOY_BUTTON_LEFT_STICK:
				if jb.pressed:
					set_crouching(not is_crouching)
				get_viewport().set_input_as_handled()
			JOY_BUTTON_DPAD_UP:
				if jb.pressed:
					use_bandage()
				get_viewport().set_input_as_handled()
			JOY_BUTTON_DPAD_DOWN:
				if jb.pressed:
					if GameData.use_antibiotics():
						_trigger_field_triage_buff()
						_spawn_item_use_fx(Color("#38BDF8"))
						SoundFX.play("powerup", 0.05, -2.0)
						FloatingText.spawn(global_position + Vector2(0, -34), GameData.t("FEVER CURED!", "ĐÃ KHỎI SỐT!"), UITheme.GREEN, 16)
				get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed:
		GameData.set_input_mode("kbm")
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if _gun_slots.size() > 1:
				select_weapon_slot(1 if selected_weapon_slot == 0 else 0)
				get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.echo:
		GameData.set_input_mode("kbm")
		if event.keycode == KEY_1:
			select_weapon_slot(0)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_2:
			select_weapon_slot(1)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_X:
			if _gun_slots.size() > 1:
				select_weapon_slot(1 if selected_weapon_slot == 0 else 0)
				get_viewport().set_input_as_handled()
		elif event.keycode == KEY_E:
			throw_bim(get_global_mouse_position())
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_Q:
			use_bandage()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_H:
			if GameData.use_antibiotics():
				_trigger_field_triage_buff()
				_spawn_item_use_fx(Color("#38BDF8"))
				SoundFX.play("powerup", 0.05, -2.0)
				FloatingText.spawn(global_position + Vector2(0, -34), GameData.t("FEVER CURED!", "ĐÃ KHỎI SỐT!"), UITheme.GREEN, 16)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_TAB:
			toggle_aim_mode()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_R:
			_reload_all()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_CTRL or (event.keycode == KEY_C and not _is_inside_active_safehouse_workbench()):
			set_crouching(not is_crouching)
			get_viewport().set_input_as_handled()
		elif OS.is_debug_build() and event.keycode == KEY_F9:
			set_god_mode(not is_god_mode())
			FloatingText.spawn(global_position + Vector2(0, -56), "GOD MODE: ON" if is_god_mode() else "GOD MODE: OFF", UITheme.AMBER, 15)
			get_viewport().set_input_as_handled()

func is_god_mode() -> bool:
	return god_mode and OS.is_debug_build()

func set_god_mode(enabled: bool) -> void:
	god_mode = enabled and OS.is_debug_build()
	if god_mode:
		hp = max_hp
		stamina = max_stamina
		bleeding_time = 0.0
		_bleed_tick = 0.0
		GameData.fever_level = 0.0
		emit_signal("hp_changed", hp, max_hp)
		emit_signal("stamina_changed", stamina, max_stamina)
		_emit_survival_state()

func is_stealthing() -> bool:
	## Returns true while crouched/stealth-moving and not searching a container.
	return is_crouching and not is_searching

func is_stealth_ambush_active() -> bool:
	return is_stealthing() or _stealth_ambush_timer > 0.0

func is_overwatch_braced() -> bool:
	return GameData.has_perk("overwatch_brace") and _overwatch_hold_t >= 0.55

func get_cqc_combo_stacks() -> int:
	if not GameData.has_perk("blade_tempo") or _cqc_combo_timer <= 0.0:
		return 0
	return _cqc_combo_stacks

func get_cqc_combo_damage_mult() -> float:
	return 1.0 + 0.15 * float(get_cqc_combo_stacks())

func get_cqc_combo_speed_mult() -> float:
	return 1.0 + 0.08 * float(get_cqc_combo_stacks())

func reset_cqc_combo() -> void:
	_cqc_combo_stacks = 0
	_cqc_combo_hits = 0
	_cqc_combo_timer = 0.0

func trigger_vault_surge(landing_pos: Vector2) -> void:
	if not GameData.has_perk("vault_surge") or _vault_surge_cd > 0.0:
		return
	_vault_surge_cd = 3.0
	_vault_surge_timer = 2.0
	invuln_timer = maxf(invuln_timer, 0.5)
	var v_tree: SceneTree = get_tree()
	if v_tree:
		for z_node in v_tree.get_nodes_in_group("zombies"):
			if not is_instance_valid(z_node) or bool(z_node.get("is_dead")):
				continue
			var zb: Node2D = z_node as Node2D
			if is_instance_valid(zb) and zb.global_position.distance_to(landing_pos) <= 80.0:
				if not bool(zb.get("is_boss")) and zb.has_method("apply_knockdown"):
					zb.apply_knockdown(landing_pos, 1.5)
	_spawn_shockwave_ring(landing_pos, 80.0, Color("#38BDF8"))
	SoundFX.play("shove", 0.08, -3.5, 1.15)
	FloatingText.spawn(landing_pos + Vector2(0.0, -32.0), GameData.t("PARKOUR BREACH!", "VƯỢT RÀO XUNG KÍCH!"), Color("#38BDF8"), 12)

func set_crouching(active: bool) -> void:
	## Toggles crouched stealth stance and syncs the HUD stealth indicator.
	is_crouching = active
	var hud := get_tree().get_first_node_in_group("game_hud")
	if is_instance_valid(hud) and hud.has_method("update_noise"):
		hud.update_noise(GameData.noiseRating, is_stealthing())

func _is_player_indoors() -> bool:
	var tree := get_tree()
	if tree == null:
		return false
	for h in tree.get_nodes_in_group("houses"):
		if is_instance_valid(h) and h.has_method("is_player_inside") and h.is_player_inside():
			return true
	return false

func _is_inside_active_safehouse_workbench() -> bool:
	for h in get_tree().get_nodes_in_group("houses"):
		if is_instance_valid(h) and str(h.get("house_label")) == "SAFEHOUSE" and bool(h.get("workbench_enabled")):
			if h.has_method("is_player_inside") and h.is_player_inside():
				return true
	return false

func _spawn_noise_ring(max_radius: float, col: Color, duration: float = 0.36) -> void:
	## Adds a subtle expanding world-space acoustic ring around footsteps/gunshots.
	if _noise_rings.size() >= 6:
		_noise_rings.pop_front()
	_noise_rings.append({
		"world_pos": global_position,
		"age": 0.0,
		"duration": duration,
		"max_radius": max_radius,
		"color": col
	})

func _dir_suffix(v: Vector2) -> String:
	if absf(v.x) > absf(v.y):
		return "right" if v.x >= 0.0 else "left"
	return "down" if v.y >= 0.0 else "up"

func _resolve_facing_dir_str(face_vec: Vector2, delta: float) -> String:
	## Picks walk facing with orthogonal axis hysteresis (~0.08s) so diagonal aim/move never flickers.
	_dir_switch_hold = maxf(0.0, _dir_switch_hold - delta)
	var candidate := _dir_suffix(face_vec)
	if candidate == _facing_dir_str:
		return _facing_dir_str
	var same_axis := (candidate in ["left", "right"] and _facing_dir_str in ["left", "right"]) or (candidate in ["up", "down"] and _facing_dir_str in ["up", "down"])
	if same_axis:
		_facing_dir_str = candidate
		return _facing_dir_str
	if _dir_switch_hold > 0.0 or absf(absf(face_vec.x) - absf(face_vec.y)) < 0.14:
		return _facing_dir_str
	_facing_dir_str = candidate
	_dir_switch_hold = 0.08
	return _facing_dir_str

func _has_distinct_multi_frame_walk(sf: SpriteFrames) -> bool:
	if sf == null or not sf.has_animation("walk_down") or sf.get_frame_count("walk_down") <= 1:
		return false
	return sf.get_frame_texture("walk_down", 0) != sf.get_frame_texture("walk_down", 1)

func _is_single_pose_frames(sf: SpriteFrames) -> bool:
	if sf == null:
		return false
	if not sf.has_animation("walk_left") or not sf.has_animation("walk_right"):
		return true
	return sf.get_frame_texture("walk_left", 0) == sf.get_frame_texture("walk_right", 0)

func _animate_body(delta: float, move_vec: Vector2) -> void:
	_anim_time += delta
	_melee_sheet_timer = maxf(0.0, _melee_sheet_timer - delta)
	_loot_sheet_timer = maxf(0.0, _loot_sheet_timer - delta)
	_attack_anim_t = maxf(0.0, _attack_anim_t - delta)
	_hurt_anim_t = maxf(0.0, _hurt_anim_t - delta)
	_stomp_anim_t = maxf(0.0, _stomp_anim_t - delta)
	if not sprite:
		return
	var spd := velocity.length()
	if spd < 10.0 and move_vec.length() > 0.05:
		spd = move_vec.length() * base_speed * (0.55 if is_stealthing() else 1.0)
	_lunge_offset = _lunge_offset.lerp(Vector2.ZERO, clampf(16.0 * delta, 0.0, 1.0))
	_squash_scale = _squash_scale.lerp(Vector2.ONE, clampf(14.0 * delta, 0.0, 1.0))
	var stealth_active := is_stealthing()
	var stance_scale := Vector2(1.06, 0.88) if stealth_active else Vector2.ONE
	var stance_y := 3.5 if stealth_active else 0.0
	var target_tint := Color(0.76, 0.84, 0.94, 0.88) if stealth_active else _base_sprite_modulate
	if _cryo_chill_timer > 0.0:
		target_tint = Color(0.74, 0.94, 1.0, 0.88 if stealth_active else 1.0)
	if _hurt_anim_t > 0.0:
		var flash_f: float = clampf(_hurt_anim_t / 0.14, 0.0, 1.0)
		target_tint = target_tint.lerp(Color(2.2, 0.85, 0.85, target_tint.a), flash_f)
	sprite.modulate = sprite.modulate.lerp(target_tint, clampf(22.0 * delta, 0.0, 1.0))

	var hop := 0.0
	var breath := 0.0
	var hurt_frac := clampf(_hurt_anim_t / 0.18, 0.0, 1.0)
	var hurt_jitter := Vector2(randf_range(-1.5, 1.5), randf_range(-1.5, 1.5)) * hurt_frac if _hurt_anim_t > 0.0 else Vector2.ZERO
	var hurt_tilt := (-0.10 if _aim_direction.x >= 0.0 else 0.10) * hurt_frac if _hurt_anim_t > 0.0 else 0.0
	var melee_lean := _melee_swing_offset * 0.14 if _melee_animating else 0.0
	var recoil_frac := clampf(_gun_recoil_offset / 6.0, 0.0, 1.0)
	var recoil_kick := (-0.07 * recoil_frac * (1.0 if _aim_direction.x >= 0.0 else -1.0)) if _gun_recoil_offset > 0.5 else 0.0
	var recoil_offset := (-_aim_direction.normalized() * (3.0 * recoil_frac)) if _gun_recoil_offset > 0.5 else Vector2.ZERO
	var moving := spd >= 10.0 and not is_searching
	if is_searching:
		if is_instance_valid(visual_pivot):
			visual_pivot.position = Vector2(0.0, 17.5) + _lunge_offset + hurt_jitter
			visual_pivot.rotation = sin(_anim_time * 12.0) * 0.06 + hurt_tilt
			visual_pivot.scale = Vector2(1.04, 0.92) * _squash_scale
	elif not moving:
		breath = sin(_anim_time * 2.5 + _breath_phase)
		var b_scale := Vector2(1.0 - breath * 0.018, 1.0 + breath * 0.03)
		if is_instance_valid(visual_pivot):
			visual_pivot.position = Vector2(0.0, 16.0 + stance_y) + _lunge_offset + recoil_offset + hurt_jitter
			visual_pivot.rotation = lerpf(visual_pivot.rotation, melee_lean + recoil_kick + hurt_tilt, clampf(14.0 * delta, 0.0, 1.0))
			visual_pivot.scale = b_scale * stance_scale * _squash_scale
	else:
		_step_phase += delta * maxf(6.2, spd / 12.5)
		var s := sin(_step_phase)
		var base_hop := 1.4 if (stealth_active or _has_distinct_multi_frame_walk(sprite.sprite_frames)) else 3.0
		hop = absf(s) * base_hop
		if _prev_step_sin * s <= 0.0:
			_squash_scale = Vector2(1.09, 0.91)
			if is_sprinting_now and not stealth_active and spd > base_speed * 1.15:
				_spawn_dust_puff()
		_prev_step_sin = s
		var peak_stretch := Vector2(0.96, 1.05) if (absf(s) > 0.72 and not stealth_active) else Vector2.ONE
		var lean_dir := clampf(velocity.x / maxf(1.0, base_speed), -1.0, 1.0)
		if is_instance_valid(visual_pivot):
			visual_pivot.position = Vector2(0.0, 16.0 + stance_y - hop) + _lunge_offset + recoil_offset + hurt_jitter
			visual_pivot.rotation = (s * deg_to_rad(6.0) + lean_dir * deg_to_rad(5.0)) * (0.5 if stealth_active else 1.0) + melee_lean + recoil_kick + hurt_tilt
			visual_pivot.scale = stance_scale * peak_stretch * _squash_scale
	_current_hop = hop
	if sprite.sprite_frames != null:
		var use_aim_facing := is_mouse_aim_enabled() and virtual_joy.length() <= 0.1 and Input.get_connected_joypads().is_empty()
		var face_vec := _aim_direction if (use_aim_facing and _aim_direction.length_squared() > 0.01) else (_facing if _facing.length_squared() > 0.01 else _aim_direction)
		if absf(face_vec.x) > 0.08:
			_last_facing_left = face_vec.x < -0.08
		if _is_single_pose_frames(sprite.sprite_frames):
			sprite.flip_h = _last_facing_left
		else:
			sprite.flip_h = false
		_sync_back_holster_facing()
		var dir_str := _resolve_facing_dir_str(face_vec, delta)
		var walk_anim := "walk_%s" % dir_str
		var idle_anim := "idle_%s" % dir_str
		var state_name := "walk" if moving else "idle"
		if _hurt_anim_t > 0.0 and sprite.sprite_frames.has_animation("hurt_%s" % dir_str):
			state_name = "hurt"
		elif (_attack_anim_t > 0.0 or _melee_sheet_timer > 0.0) and sprite.sprite_frames.has_animation("attack_%s" % dir_str):
			state_name = "attack"
		var backpedaling := moving and state_name == "walk" and velocity.length_squared() > 100.0 and velocity.normalized().dot(_aim_direction.normalized()) < -0.25
		if moving and state_name == "walk" and is_sprinting_now and not backpedaling and not stealth_active and sprite.sprite_frames.has_animation("run_%s" % dir_str):
			state_name = "run"
		if moving and state_name in ["walk", "run"]:
			var ref_speed := base_speed * 1.30 if state_name == "run" else base_speed
			var walk_rate := clampf(spd / maxf(1.0, ref_speed), 0.75, 1.20)
			sprite.speed_scale = -walk_rate * 0.85 if backpedaling else walk_rate
		else:
			sprite.speed_scale = 1.0
		var anim_name := "%s_%s" % [state_name, dir_str]
		if sprite.sprite_frames.has_animation(anim_name):
			if sprite.animation != anim_name or not sprite.is_playing():
				sprite.play(anim_name)
		elif not moving and sprite.sprite_frames.has_animation(idle_anim):
			if sprite.animation != idle_anim or not sprite.is_playing():
				sprite.play(idle_anim)
		elif sprite.sprite_frames.has_animation(walk_anim):
			if sprite.animation != walk_anim:
				sprite.play(walk_anim)
			if moving:
				if not sprite.is_playing():
					sprite.play(walk_anim)
			else:
				sprite.pause()
				sprite.frame = mini(1, sprite.sprite_frames.get_frame_count(walk_anim) - 1)
	_update_split_rig(delta, moving, spd, moving and velocity.length_squared() > 100.0 and velocity.normalized().dot(_aim_direction.normalized()) < -0.25, target_tint)
	_publish_visual_qa_state(delta)
	if is_instance_valid(_shadow_node):
		var shadow_base := 0.88 if stealth_active else 1.0
		var shadow_mod := (1.0 - hop * 0.055) if moving else (1.0 - breath * 0.04)
		_shadow_node.scale = Vector2.ONE * shadow_base * clampf(shadow_mod, 0.76, 1.08)

func _publish_visual_qa_state(delta: float) -> void:
	if not _qa_visual_enabled or not is_instance_valid(sprite) or sprite.sprite_frames == null:
		return
	_qa_visual_timer -= delta
	if _qa_visual_timer > 0.0:
		return
	_qa_visual_timer = 0.1
	var screen_position: Vector2 = get_viewport().get_canvas_transform() * global_position
	var state := {
		"animation": sprite.animation,
		"frame": sprite.frame,
		"fps": sprite.sprite_frames.get_animation_speed(sprite.animation),
		"playing": sprite.is_playing(),
		"moving": velocity.length() > 10.0,
		"visible": sprite.visible,
		"screen_position": [screen_position.x, screen_position.y],
		"resource": sprite.sprite_frames.resource_path
	}
	JavaScriptBridge.eval("window.__zSurvivorPlayer = " + JSON.stringify(state))

func _spawn_dust_puff() -> void:
	var scene := get_tree().current_scene
	if not scene or get_tree().get_nodes_in_group("dust_puffs").size() >= 24:
		return
	var puff := Polygon2D.new()
	puff.add_to_group("dust_puffs")
	puff.polygon = PackedVector2Array([Vector2(-4, -2), Vector2(0, -4), Vector2(4, -2), Vector2(3, 2), Vector2(-3, 2)])
	puff.color = Color(0.62, 0.60, 0.56, 0.36)
	puff.global_position = global_position + Vector2(randf_range(-4.0, 4.0), 14.0)
	puff.z_index = -3
	scene.add_child(puff)
	var tw := puff.create_tween()
	tw.tween_property(puff, "scale", Vector2(1.6, 1.4), 0.22)
	tw.parallel().tween_property(puff, "modulate:a", 0.0, 0.22)
	tw.tween_callback(puff.queue_free)

func _process_weapons(delta: float) -> void:
	if _gun_slots.is_empty():
		if _reload_bar:
			_reload_bar.visible = false
		emit_signal("weapon_status_changed", [])
		return
	for slot in _gun_slots:
		slot["cd"] = maxf(0.0, float(slot["cd"]) - delta)
		if float(slot["reload_timer"]) > 0.0:
			slot["reload_timer"] = maxf(0.0, float(slot["reload_timer"]) - delta)
			if float(slot["reload_timer"]) <= 0.0:
				slot["ammo"] = mini(int(slot["mag_size"]), int(slot["ammo"]) + int(slot["reload_amount"]))
				slot["reload_amount"] = 0
				if GameData.has_perk("quick_hands"):
					restore_stamina(12.0)
					trigger_salvage_surge(1.5)

	if Input.is_action_pressed("ui_attack") and not is_searching:
		_attack_selected_weapon()
	var firearm := _firearm_slot()
	if is_instance_valid(_reload_bar) and not firearm.is_empty():
		_reload_bar.visible = float(firearm["reload_timer"]) > 0.0
		if is_instance_valid(_reload_fill_rect):
			var ratio := clampf(1.0 - float(firearm["reload_timer"]) / maxf(0.01, float(firearm["reload_time"])), 0.0, 1.0)
			_reload_fill_rect.size.x = 40.0 * ratio
	var status: Array[Dictionary] = []
	for slot in _gun_slots:
		status.append({
			"cooldown": maxf(0.0, float(slot["cd"])),
			"reload": float(slot["reload_timer"]),
			"reload_time": float(slot["reload_time"]),
			"fire_time": float(GameData.WEAPONS[slot["id"]]["cooldown"])
		})
	emit_signal("weapon_status_changed", status)
	_emit_survival_state()

func _attack_selected_weapon() -> void:
	if selected_weapon_slot < 0 or selected_weapon_slot >= _gun_slots.size():
		return
	var slot: Dictionary = _gun_slots[selected_weapon_slot]
	if float(slot["cd"]) > 0.0:
		return
	if bool(slot["is_melee"]):
		var wid_melee: String = str(slot["id"])
		var base_stamina_cost: float = 15.0 if wid_melee == "fire_axe" else (12.0 if wid_melee == "machete" else 8.0)
		var stamina_cost: float = base_stamina_cost * GameData.get_melee_stamina_multiplier()
		if float(slot["durability"]) <= 0.0:
			FloatingText.spawn(global_position + Vector2(0, -40), GameData.t("WEAPON BROKEN", "VŨ KHÍ HỎNG"), UITheme.CRIMSON, 14)
			return
		if stamina >= stamina_cost:
			stamina -= stamina_cost
		var wdata: Dictionary = GameData.WEAPONS[wid_melee]
		var stamina_mult: float = 0.45 if stamina <= 0.0 else 1.0
		var ash_melee_mult: float = 1.20 if GameData.active_night_condition == "ash_squall" else 1.0
		var thermal_melee_mult: float = 1.15 if GameData.is_thermal_optics_active() else 1.0
		var cqc_dmg_mult: float = GameData.get_melee_damage_multiplier() * get_cqc_combo_damage_mult() * ash_melee_mult * thermal_melee_mult
		_swing_melee(slot, wdata, global_position, _current_aim_direction(), float(GameData.run_bonuses.get("melee_mult", 1.0)) * stamina_mult * cqc_dmg_mult)
		slot["durability"] = maxf(0.0, float(slot["durability"]) - (1.5 if wid_melee == "fire_axe" else 1.0))
		melee_durability = float(slot["durability"])
		var swing_rate_mult: float = clampf(float(GameData.run_bonuses.get("fire_rate_mult", 1.0)) * get_cqc_combo_speed_mult(), 0.75, 2.15)
		slot["cd"] = float(wdata["cooldown"]) / swing_rate_mult
		emit_signal("stamina_changed", stamina, max_stamina)
		_emit_survival_state()
		return

	if float(slot["reload_timer"]) > 0.0:
		return
	if int(slot["ammo"]) <= 0:
		var reserve_avail: int = int(GameData.ammo_reserve.get(str(slot.get("ammo_type", "")), 0))
		if reserve_avail > 0:
			_start_reload(slot)
			return
		if _dry_fire_lock <= 0.0:
			SoundFX.play("empty_click", 0.04, -7.0)
			FloatingText.spawn(global_position + Vector2(0, -40), GameData.t("NO AMMO", "HẾT ĐẠN"), UITheme.AMBER, 15)
			_dry_fire_lock = 0.6
		return
	var wdata: Dictionary = GameData.WEAPONS[str(slot["id"])]
	var direction: Vector2 = _current_aim_direction()
	_fire_gun(slot, wdata, global_position + direction * 13.0, direction)
	var brace_cd_mult: float = 0.80 if is_overwatch_braced() else 1.0
	slot["cd"] = (float(wdata["cooldown"]) / maxf(0.1, float(GameData.run_bonuses.get("fire_rate_mult", 1.0)))) * brace_cd_mult

func _current_aim_direction() -> Vector2:
	if _gamepad_aim_active:
		var base_dir: Vector2 = _last_stick_aim.normalized() if _last_stick_aim.length_squared() > 0.001 else _facing
		var max_range: float = 420.0
		if selected_weapon_slot >= 0 and selected_weapon_slot < _gun_slots.size():
			var wid: String = str(_gun_slots[selected_weapon_slot].get("id", ""))
			max_range = float(GameData.WEAPONS.get(wid, {}).get("range", 420.0))
		var assist_cos: float = cos(deg_to_rad(7.0))
		var best_target_dir: Vector2 = Vector2.ZERO
		var best_dist_sq: float = max_range * max_range
		var tree: SceneTree = get_tree()
		if tree:
			for z in tree.get_nodes_in_group("zombies"):
				if not is_instance_valid(z) or bool(z.get("is_dead")) or bool(z.get("is_knocked_down")) or bool(z.get("is_sleeper")):
					continue
				var to_z: Vector2 = (z as Node2D).global_position - global_position
				var d2: float = to_z.length_squared()
				if d2 > 16.0 and d2 < best_dist_sq:
					var z_dir: Vector2 = to_z / sqrt(d2)
					if base_dir.dot(z_dir) >= assist_cos:
						best_dist_sq = d2
						best_target_dir = z_dir
		if best_target_dir != Vector2.ZERO:
			var assisted_ang: float = lerp_angle(base_dir.angle(), best_target_dir.angle(), 0.45)
			return Vector2.from_angle(assisted_ang)
		return base_dir
	if _aim_mode_mouse and not OS.has_feature("mobile"):
		var mouse_direction: Vector2 = get_global_mouse_position() - global_position
		if mouse_direction.length_squared() > 16.0:
			return mouse_direction.normalized()
	return _aim_direction if _aim_direction.length_squared() > 0.01 else _facing

func _start_reload(slot: Dictionary) -> void:
	if bool(slot.get("is_melee", false)) or int(slot["ammo"]) >= int(slot["mag_size"]) or float(slot["reload_timer"]) > 0.0:
		return
	var ammo_type := str(slot["ammo_type"])
	var available := int(GameData.ammo_reserve.get(ammo_type, 0))
	var amount := mini(int(slot["mag_size"]) - int(slot["ammo"]), available)
	if amount <= 0:
		SoundFX.play("empty_click", 0.04, -7.0)
		FloatingText.spawn(global_position + Vector2(0, -40), GameData.t("NO AMMO", "HẾT ĐẠN"), UITheme.AMBER, 15)
		return
	var reload_mult: float = maxf(0.1, float(GameData.run_bonuses.get("reload_mult", 1.0)))
	if GameData.has_perk("quick_hands"):
		reload_mult *= 1.25
	if GameData.active_night_condition == "emp_storm":
		reload_mult *= 1.15
	slot["reload_time"] = float(slot.get("base_reload_time", slot["reload_time"])) / reload_mult
	slot["reload_timer"] = float(slot["reload_time"])
	slot["reload_amount"] = amount
	GameData.ammo_reserve[ammo_type] = available - amount
	GameData.emit_signal("survival_resources_updated")
	SoundFX.play("reload", 0.05, -6.0)
	_spawn_spent_magazine()

func _spawn_spent_magazine() -> void:
	var scene := get_tree().current_scene
	if not scene:
		return
	var mag := ColorRect.new()
	mag.size = Vector2(4.0, 6.0)
	mag.pivot_offset = Vector2(2.0, 3.0)
	mag.color = Color("#334155")
	mag.global_position = global_position + Vector2(-4.0 if (is_instance_valid(sprite) and sprite.flip_h) else 4.0, -4.0)
	mag.z_index = 6
	scene.add_child(mag)
	var side := -1.0 if _aim_direction.x >= 0.0 else 1.0
	var drop_x := mag.global_position.x + side * randf_range(6.0, 12.0)
	var floor_y := global_position.y + randf_range(10.0, 15.0)
	var tw := mag.create_tween()
	tw.tween_property(mag, "global_position", Vector2(drop_x, floor_y), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(mag, "rotation", randf_range(3.5, 6.5) * side, 0.22)
	tw.tween_property(mag, "global_position:y", floor_y - 3.5, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mag, "global_position:y", floor_y, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(mag, "modulate:a", 0.0, 0.14)
	tw.tween_callback(mag.queue_free)

func _reload_all() -> void:
	var firearm := _firearm_slot()
	if not firearm.is_empty():
		_start_reload(firearm)

func _firearm_slot() -> Dictionary:
	for slot in _gun_slots:
		if not bool(slot.get("is_melee", false)):
			return slot
	return {}

func select_weapon_slot(slot_index: int) -> void:
	if slot_index < 0 or slot_index >= _gun_slots.size() or slot_index == selected_weapon_slot:
		return
	for slot in _gun_slots:
		if float(slot.get("reload_timer", 0.0)) > 0.0:
			var refund_amt: int = int(slot.get("reload_amount", 0))
			if refund_amt > 0:
				GameData.add_ammo(str(slot.get("ammo_type", "")), refund_amt)
			slot["reload_timer"] = 0.0
			slot["reload_amount"] = 0
	if is_instance_valid(_reload_bar):
		_reload_bar.visible = false
	selected_weapon_slot = slot_index
	_update_weapon_visibility()
	_update_back_holster()
	var active_sp: Sprite2D = _gun_slots[slot_index].get("sprite")
	var base_sc: Vector2 = _gun_slots[slot_index].get("base_scale", Vector2.ONE)
	var target_mount: Vector2 = _gun_slots[slot_index].get("mount_pos", Vector2(4.5, 0.0))
	if is_instance_valid(active_sp):
		active_sp.scale = base_sc * 0.72
		active_sp.position = Vector2(1.5, target_mount.y)
		var tw := active_sp.create_tween()
		tw.tween_property(active_sp, "scale", base_sc * 1.12, 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(active_sp, "position", target_mount, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(active_sp, "scale", base_sc, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_equip_draw_tilt = deg_to_rad(-18.0)
	_split_draw_pop = 1.0
	var tilt_tw := create_tween()
	tilt_tw.tween_property(self, "_equip_draw_tilt", 0.0, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_update_back_holster(true)
	if _split_rig_active:
		_update_split_rig(0.0, velocity.length() >= 10.0, velocity.length(), false, _base_sprite_modulate)
	SoundFX.play("click", 0.08, -4.0)
	emit_signal("active_weapon_changed", slot_index)
	_emit_survival_state()

func _ensure_back_holster_sprite() -> void:
	if is_instance_valid(_back_holster_sprite):
		return
	var parent_node: Node2D = visual_pivot if is_instance_valid(visual_pivot) else self
	_back_holster_sprite = Sprite2D.new()
	_back_holster_sprite.name = "BackHolsterWeapon"
	_back_holster_sprite.z_index = -1
	_back_holster_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_back_holster_sprite.modulate = Color(0.82, 0.85, 0.90, 0.95)
	_back_holster_sprite.visible = false
	parent_node.add_child(_back_holster_sprite)

func _sync_back_holster_facing() -> void:
	if not is_instance_valid(_back_holster_sprite):
		return
	var facing_left := _last_facing_left
	_back_holster_sprite.flip_h = facing_left
	_back_holster_sprite.position = Vector2(5.0 if facing_left else -5.0, -24.0)
	_back_holster_sprite.rotation = deg_to_rad(-128.0) if facing_left else deg_to_rad(-52.0)

func _update_back_holster(flash_holster: bool = false) -> void:
	_ensure_back_holster_sprite()
	if _gun_slots.size() <= 1:
		_back_holster_sprite.visible = false
		return
	var inactive_idx := 1 if selected_weapon_slot == 0 else 0
	var inactive_sp: Sprite2D = _gun_slots[inactive_idx].get("sprite")
	if not is_instance_valid(inactive_sp) or inactive_sp.texture == null:
		_back_holster_sprite.visible = false
		return
	var base_sc: Vector2 = _gun_slots[inactive_idx].get("base_scale", inactive_sp.scale)
	_holster_base_scale = base_sc * 0.78
	_back_holster_sprite.texture = inactive_sp.texture
	_back_holster_sprite.scale = _holster_base_scale
	_back_holster_sprite.visible = not _split_rig_active
	_sync_back_holster_facing()
	if flash_holster and not _split_rig_active:
		_back_holster_sprite.modulate = Color(1.35, 1.35, 1.40, 1.0)
		_back_holster_sprite.scale = _holster_base_scale * 1.15
		var tw := _back_holster_sprite.create_tween()
		tw.tween_property(_back_holster_sprite, "modulate", Color(0.82, 0.85, 0.90, 0.95), 0.14)
		tw.parallel().tween_property(_back_holster_sprite, "scale", _holster_base_scale, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _update_weapon_visibility() -> void:
	var aiming_left := _aim_left_facing
	var body_y_off := -_current_hop + (4.5 if is_stealthing() else 0.0)
	for i in range(_gun_slots.size()):
		var slot: Dictionary = _gun_slots[i]
		var active := (i == selected_weapon_slot)
		var weapon_sprite: Sprite2D = slot["sprite"]
		weapon_sprite.visible = active
		for arm_node in slot.get("arms", []):
			if is_instance_valid(arm_node):
				(arm_node as Node2D).visible = active
		if active:
			_sync_weapon_arms(slot, aiming_left, body_y_off)

func set_searching(searching: bool) -> void:
	is_searching = searching
	if searching:
		velocity = Vector2.ZERO

func _emit_survival_state() -> void:
	var firearm := _firearm_slot()
	emit_signal(
		"survival_state_changed",
		bleeding_time > 0.0,
		int(firearm.get("ammo", 0)),
		int(GameData.ammo_reserve.get(str(firearm.get("ammo_type", "")), 0)),
		melee_durability
	)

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

func _get_weapon_muzzle_global_pos(weapon_id: String, dir: Vector2) -> Vector2:
	var d := dir.normalized() if dir.length_squared() > 0.0001 else Vector2.RIGHT
	if _split_rig_active and is_instance_valid(_split_upper_sprite):
		var st := _split_stance_for_weapon(weapon_id, false)
		var muzzles: Array = _split_muzzle_offsets.get(st, [])
		if muzzles.size() == 16:
			var idx := _split_angle_index(d)
			var local_off: Vector2 = muzzles[idx]
			return _split_upper_sprite.to_global(local_off)
	var origin := weapon_rig.global_position if is_instance_valid(weapon_rig) else (global_position + Vector2(0.0, -7.5))
	var forward_reach := _weapon_target_length(weapon_id) * 0.56 + 4.0
	var lateral_off := 0.0
	if selected_weapon_slot >= 0 and selected_weapon_slot < _gun_slots.size():
		var slot: Dictionary = _gun_slots[selected_weapon_slot]
		if str(slot.get("id", "")) == weapon_id and not bool(slot.get("is_melee", false)):
			var sp: Sprite2D = slot.get("sprite")
			var base_sc: Vector2 = slot.get("base_scale", Vector2.ONE)
			var mount_pos: Vector2 = slot.get("mount_pos", Vector2(6.5, 0.0))
			if is_instance_valid(sp) and sp.texture != null:
				var tex_w := sp.texture.get_size().x
				forward_reach = mount_pos.x + (tex_w * 0.44 + sp.offset.x) * base_sc.x
				var barrel_y := -4.0 if weapon_id in ["pistol", "flare_gun", "smg"] else -2.0
				if _aim_left_facing:
					barrel_y = -barrel_y
				lateral_off = mount_pos.y + barrel_y * base_sc.y
	var perp := Vector2(-d.y, d.x)
	return origin + d * forward_reach + perp * lateral_off

func _fire_gun(slot: Dictionary, wdata: Dictionary, muzzle_pos: Vector2, dir: Vector2) -> void:
	slot["recoil"] = 9.0
	slot["ammo"] = maxi(0, int(slot["ammo"]) - 1)
	GameData.bullets_fired += 1

	var wid: String = slot["id"]
	var modifier := str(slot.get("modifier", ""))
	var melee_mult := float(GameData.run_bonuses.get("melee_mult", 1.0))
	_attack_anim_t = 0.22
	if str(wdata.get("mode", "")) == "melee":
		_swing_melee(slot, wdata, muzzle_pos, dir, melee_mult)
		return
	_gun_recoil_offset = 6.0 if (wid == "shotgun" or wid == "sawed_off" or wid == "rpg") else 4.2
	_gun_recoil_tilt = -0.22 if (wid == "shotgun" or wid == "sawed_off") else -0.15
	_lunge_offset = -dir * (4.5 if (wid == "shotgun" or wid == "sawed_off" or wid == "rpg") else 2.2)
	var noise_val := float(wdata.get("noise_rating", 0.0))
	var fire_pitch := 1.0
	match wid:
		"sawed_off":
			fire_pitch = 1.12
		"flare_gun":
			fire_pitch = 1.24
		"carbine":
			fire_pitch = 1.28
	if noise_val > 0.0:
		GameData.add_noise(noise_val)
		SoundFX.play(wdata["sfx"], 0.10, -7.0, fire_pitch)
	else:
		SoundFX.play(wdata["sfx"], 0.06, -12.0, fire_pitch)
	var gun_noise_radius := 0.0
	match wid:
		"shotgun", "sawed_off", "rpg":
			gun_noise_radius = 680.0
		"rifle":
			gun_noise_radius = 620.0
		"smg":
			gun_noise_radius = 540.0
		"pistol", "flamer":
			gun_noise_radius = 480.0
		"carbine":
			gun_noise_radius = 190.0
		_:
			gun_noise_radius = noise_val * 24.0
	var stealth_ambush: bool = is_stealth_ambush_active()
	var ghost_ambush_active: bool = stealth_ambush and GameData.has_perk("ghost_ambush")
	var arena := get_tree().current_scene
	if gun_noise_radius > 0.0:
		gun_noise_radius *= GameData.get_noise_multiplier() * (0.50 if ghost_ambush_active else 1.0)
		if arena and arena.has_method("emit_noise"):
			arena.emit_noise(global_position, gun_noise_radius, 3)
		_spawn_noise_ring(76.0, Color(1.0, 0.56, 0.24, 0.45), 0.34)
	if arena:
		if arena.has_method("add_camera_recoil"):
			var kick_px := 7.0 if (wid == "shotgun" or wid == "sawed_off" or wid == "rpg") else 3.2
			arena.add_camera_recoil(-dir * kick_px)
		if wid == "shotgun" or wid == "sawed_off" or wid == "rpg":
			if arena.has_method("add_screen_shake"):
				arena.add_screen_shake(2.4 if wid == "shotgun" else (2.8 if wid == "sawed_off" else 3.6))
			if arena.has_method("trigger_hitstop"):
				arena.trigger_hitstop(0.030)
	var barrel_tip := _get_weapon_muzzle_global_pos(wid, dir)
	_spawn_muzzle_flash(barrel_tip, dir, wdata["bullet_color"])
	if wid != "flamer" and wid != "rpg" and wid != "crossbow":
		var breech_pos := (weapon_rig.global_position if is_instance_valid(weapon_rig) else muzzle_pos) + dir * 4.0
		_spawn_shell_casing(breech_pos, dir, wid == "shotgun" or wid == "sawed_off")

	var tier_mult := pow(1.45, float(slot["tier"] - 1))
	var modifier_damage := 1.15 if modifier == "crit_boost" else 1.0
	var dmg := float(wdata["damage"]) * tier_mult * float(GameData.run_bonuses.get("damage_mult", 1.0)) * float(GameData.run_bonuses.get("firearm_damage_mult", 1.0)) * GameData.get_fever_damage_mult() * modifier_damage
	if wid == "flamer" or modifier == "incendiary":
		dmg *= float(GameData.run_bonuses.get("fire_damage_mult", 1.0))
	if GameData.has_perk("bastion_pulse") and is_in_powered_safehouse():
		dmg *= 1.15
	if ghost_ambush_active:
		dmg *= 1.35
	if GameData.is_thermal_optics_active():
		dmg *= 1.15
	var pellets := int(wdata["pellets"]) + int(GameData.run_bonuses.get("extra_projectiles", 0))
	var spread := deg_to_rad(float(wdata["spread_deg"]) + get_panic_spread_bonus_deg(wid)) * (0.60 if is_overwatch_braced() else 1.0)
	var night_crit_bonus: float = (0.15 if (GameData.active_night_condition == "blood_moon" or (GameData.active_night_condition == "dense_fog" and is_stealthing())) else 0.0) + (0.15 if GameData.is_thermal_optics_active() else 0.0)
	var crit_chance: float = maxf(0.02, float(GameData.run_bonuses.get("crit_chance", 0.05)) + float(wdata.get("crit_bonus", 0.0)) + (0.15 if modifier == "crit_boost" else 0.0) + (0.15 if ghost_ambush_active else 0.0) + night_crit_bonus - panic_level * 0.08)
	var lifesteal: float = float(GameData.run_bonuses.get("lifesteal", 0.0)) + (0.06 if modifier == "vampiric" else 0.0)

	for p_idx in range(pellets):
		var b := BULLET_SCENE.instantiate()
		var offset_ang := randf_range(-spread * 0.5, spread * 0.5)
		var b_dir := dir.rotated(offset_ang)
		var is_crit := randf() < crit_chance
		b.direction = b_dir
		var b_spd: float = float(wdata["speed"])
		if GameData.has_perk("deadeye_focus"):
			b_spd *= 1.20
		b.speed = b_spd
		b.max_range = float(wdata.get("range", 500.0))
		b.damage = dmg * (1.75 if is_crit else 1.0)
		b.pierce = int(wdata["pierce"]) + (2 if modifier == "piercing" else 0)
		b.is_crit = is_crit
		b.is_stealth_shot = stealth_ambush
		b.is_flame = wid == "flamer" or modifier == "incendiary"
		b.is_incendiary = GameData.has_perk("incendiary_rounds")
		b.is_flare = bool(wdata.get("is_flare", false))
		b.is_sawblade = bool(wdata.get("is_sawblade", false))
		b.bounces_left = int(wdata.get("ricochet_bounces", 0)) + (1 if GameData.has_perk("ricochet_slugs") else 0)
		b.chain_shock = modifier == "chain_shock"
		b.explosion_radius = float(wdata["explosion_radius"])
		b.lifesteal = lifesteal
		b.knockback_force = (260.0 if wid == "shotgun" or wid == "sawed_off" else 140.0) * (1.55 if modifier == "concussive" else 1.0)
		if modifier == "cryo_tipped":
			b.set("is_cryo", true)
			b.bullet_color = Color("#38BDF8")
		elif modifier == "corrosive":
			b.set("is_corrosive", true)
			b.bullet_color = Color("#84CC16")
		elif modifier == "concussive":
			b.set("is_concussive", true)
			b.bullet_color = Color("#F59E0B")
		else:
			b.bullet_color = wdata["bullet_color"]
		b.global_position = barrel_tip
		b.rotation = b_dir.angle()
		get_tree().current_scene.add_child(b)

func _swing_melee(slot: Dictionary, wdata: Dictionary, _muzzle_pos: Vector2, direction: Vector2, damage_mult: float) -> void:
	var radius: float = float(wdata.get("range", 72.0))
	var half_arc: float = deg_to_rad(float(wdata.get("melee_arc", 70.0)) * 0.5)
	var wid_str: String = str(wdata.get("id", ""))
	var is_axe: bool = wid_str == "fire_axe"
	var tier_mult: float = pow(1.35, float(maxi(1, int(slot.get("tier", 1))) - 1))
	var modifier: String = str(slot.get("modifier", ""))
	var stealth_ambush: bool = is_stealth_ambush_active()
	var ghost_ambush_active: bool = stealth_ambush and GameData.has_perk("ghost_ambush")
	var night_crit_bonus: float = (0.15 if (GameData.active_night_condition == "blood_moon" or (GameData.active_night_condition == "dense_fog" and is_stealthing())) else 0.0) + (0.15 if GameData.is_thermal_optics_active() else 0.0)
	var melee_crit_chance: float = clampf(float(GameData.run_bonuses.get("crit_chance", 0.05)) + 0.07 + night_crit_bonus + (0.15 if modifier == "crit_boost" else 0.0) + (0.15 if ghost_ambush_active else 0.0), 0.05, 0.95)
	var lifesteal: float = float(GameData.run_bonuses.get("lifesteal", 0.0)) + (0.06 if modifier == "vampiric" else 0.0)
	var pierce_lvl: int = (2 if modifier == "piercing" else 1) + (2 if GameData.has_perk("breaker_strike") else 0)
	_lunge_offset = direction * 6.5
	_squash_scale = Vector2(1.08, 0.92)
	var arena: Node = get_tree().current_scene
	if arena and arena.has_method("emit_noise"):
		var melee_noise_r: float = 130.0 if is_axe else (95.0 if wid_str == "machete" else (55.0 if wid_str == "knife" else 75.0))
		var melee_noise_p: int = 2 if is_axe else 1
		arena.emit_noise(global_position, melee_noise_r * GameData.get_noise_multiplier() * (0.50 if ghost_ambush_active else 1.0), melee_noise_p)
	if arena and arena.has_method("add_screen_shake") and is_axe:
		arena.add_screen_shake(2.0)
	_play_melee_swing_anim()
	_spawn_slash_arc(direction, radius, half_arc, Color(wdata.get("bullet_color", Color.WHITE)))
	var melee_killed: bool = false
	var hit_zombie_count: int = 0
	var hit_crit: bool = false
	var hit_surface_count: int = 0
	for zombie in get_tree().get_nodes_in_group("zombies"):
		if not is_instance_valid(zombie) or zombie.get("is_dead"):
			continue
		var offset: Vector2 = zombie.global_position - global_position
		if offset.length() > radius or absf(wrapf(offset.angle() - direction.angle(), -PI, PI)) > half_arc:
			continue
		var target_prone: bool = bool(zombie.get("is_knocked_down"))
		var prone_doctrine_mult: float = 1.35 if (target_prone and GameData.has_perk("concussive_doctrine")) else 1.0
		var breaker_mult: float = 1.0
		if GameData.has_perk("breaker_strike"):
			var z_kind: String = str(zombie.get("kind"))
			if bool(zombie.get("is_elite")) or bool(zombie.get("is_boss")) or z_kind == "breacher":
				breaker_mult *= 1.30
			if float(zombie.get("emp_slow_timer")) > 0.0:
				breaker_mult *= 1.20
		var damage: float = float(wdata["damage"]) * tier_mult * damage_mult * float(GameData.run_bonuses.get("damage_mult", 1.0)) * GameData.get_fever_damage_mult() * (1.45 if target_prone else 1.0) * prone_doctrine_mult * breaker_mult * (1.35 if ghost_ambush_active else 1.0)
		var is_crit: bool = randf() < melee_crit_chance
		var kb_force: float = (20.0 if target_prone else (340.0 if is_axe else (220.0 if wid_str == "machete" else 100.0))) * (1.50 if modifier == "concussive" else 1.0)
		if zombie.has_method("take_damage"):
			hit_zombie_count += 1
			if is_crit:
				hit_crit = true
			var dealt_dmg: float = damage * (1.5 if is_crit else 1.0)
			zombie.take_damage(dealt_dmg, global_position, is_crit, kb_force, pierce_lvl, false, stealth_ambush)
			if (modifier == "cryo_tipped" or wid_str == "stun_baton") and not bool(zombie.get("is_dead")) and str(zombie.get("kind")) != "cryo_boss" and zombie.has_method("apply_emp_slow"):
				zombie.apply_emp_slow(1.6 if modifier == "cryo_tipped" else 1.4)
			if modifier == "incendiary" and not bool(zombie.get("is_dead")) and zombie.has_method("apply_burn"):
				zombie.apply_burn(3.0, 6.0)
			if modifier == "corrosive" and not bool(zombie.get("is_dead")) and zombie.has_method("apply_corrosive"):
				zombie.apply_corrosive(4.0, 7.0)
			if modifier == "concussive":
				if not bool(zombie.get("is_dead")) and not target_prone and zombie.has_method("apply_knockdown"):
					zombie.apply_knockdown(global_position, 1.8)
				if GameData.has_perk("concussive_doctrine"):
					for sw_node in get_tree().get_nodes_in_group("zombies"):
						if sw_node == zombie or not is_instance_valid(sw_node) or bool(sw_node.get("is_dead")):
							continue
						if sw_node.global_position.distance_squared_to(zombie.global_position) <= 90.0 * 90.0 and sw_node.has_method("take_damage"):
							sw_node.take_damage(dealt_dmg * 0.30, zombie.global_position, false, 160.0, 1, false)
							if bool(sw_node.get("is_dead")):
								melee_killed = true
								GameData.record_melee_kill()
			if modifier == "chain_shock":
				var shock_target: Node2D = null
				var best_shock_d: float = 130.0
				for other_node in get_tree().get_nodes_in_group("zombies"):
					if other_node == zombie or not is_instance_valid(other_node):
						continue
					if bool(other_node.get("is_dead")) or bool(other_node.get("is_knocked_down")):
						continue
					var other_z: Node2D = other_node as Node2D
					if not is_instance_valid(other_z):
						continue
					var d_shock: float = zombie.global_position.distance_to(other_z.global_position)
					if d_shock <= best_shock_d:
						best_shock_d = d_shock
						shock_target = other_z
				if is_instance_valid(shock_target) and shock_target.has_method("take_damage"):
					shock_target.take_damage(dealt_dmg * 0.40, zombie.global_position, false, 30.0)
					_spawn_chain_shock_arc(zombie.global_position, shock_target.global_position)
					if bool(shock_target.get("is_dead")):
						melee_killed = true
						GameData.record_melee_kill()
			if lifesteal > 0.0:
				heal(dealt_dmg * lifesteal)
			if zombie.get("is_dead"):
				melee_killed = true
				GameData.record_melee_kill()
			var fever_knock := GameData.has_perk("fever_mutation") and GameData.fever_level >= 50.0
			if not zombie.get("is_dead") and not target_prone and (is_axe or is_crit or fever_knock) and zombie.has_method("apply_knockdown"):
				zombie.apply_knockdown(global_position, 2.2)
			_spawn_melee_hit_slash(zombie.global_position, direction)
			if arena:
				if arena.has_method("spawn_impact_sparks"):
					arena.spawn_impact_sparks(zombie.global_position, direction, Color("#FEF08A") if is_crit else Color("#FCA5A5"), 5 if is_crit else 3)
				if is_crit or is_axe:
					if arena.has_method("trigger_hitstop"):
						arena.trigger_hitstop(0.032 if is_crit else 0.024)
					if arena.has_method("add_camera_recoil"):
						arena.add_camera_recoil(direction * (6.0 if is_crit else 3.5))
					if arena.has_method("add_screen_shake") and is_crit:
						arena.add_screen_shake(2.6)
	if hit_zombie_count > 0 and GameData.has_perk("blade_tempo"):
		_cqc_combo_stacks = mini(3, _cqc_combo_stacks + 1)
		_cqc_combo_hits += 1
		_cqc_combo_timer = 3.5
		if _cqc_combo_hits % 3 == 0:
			stamina = minf(max_stamina, stamina + 12.0)
			emit_signal("stamina_changed", stamina, max_stamina)
			FloatingText.spawn(global_position + Vector2(0.0, -48.0), GameData.t("TEMPO x3! +12 STA", "NHỊP ĐAO x3! +12 TL"), UITheme.CYAN, 14)
	if melee_killed and GameData.has_perk("adrenaline_reload"):
		refill_active_magazine(0.5)
		trigger_adrenaline_surge(2.5)
	for barricade in get_tree().get_nodes_in_group("barricades"):
		if is_instance_valid(barricade) and barricade.global_position.distance_to(global_position) <= radius and barricade.has_method("take_damage"):
			hit_surface_count += 1
			barricade.take_damage(float(wdata["damage"]) * damage_mult)
			if arena and arena.has_method("spawn_wood_splinters"):
				arena.spawn_wood_splinters(barricade.global_position, direction, 5)
	for win_body in get_tree().get_nodes_in_group("house_windows"):
		if not is_instance_valid(win_body):
			continue
		var w_offset: Vector2 = win_body.global_position - global_position
		if w_offset.length() > radius or absf(wrapf(w_offset.angle() - direction.angle(), -PI, PI)) > half_arc:
			continue
		var meta: Dictionary = win_body.get_meta("house_window", {})
		var house: Node = meta.get("house")
		var win_idx: int = int(meta.get("index", -1))
		if is_instance_valid(house):
			if house.has_method("get_window_approach_points"):
				var winfo: Dictionary = house.get_window_approach_points(win_idx)
				if not bool(winfo.get("barricaded", false)) and str(winfo.get("state", "")) == "broken" and house.has_method("clear_window_glass"):
					hit_surface_count += 1
					house.clear_window_glass(win_idx)
					continue
			if house.has_method("damage_window"):
				hit_surface_count += 1
				house.damage_window(win_idx, float(wdata["damage"]) * damage_mult, global_position)
	var melee_pitch: float = 0.78 if is_axe else (1.18 if wid_str == "knife" else (0.94 if wid_str == "machete" else 1.04))
	SoundFX.play("melee_swing", 0.08, -7.0 if hit_zombie_count > 0 else -5.5, melee_pitch)
	if hit_zombie_count > 0:
		var hit_pitch := 0.78 if is_axe else (1.22 if wid_str == "knife" else (1.08 if wid_str == "machete" else 0.96))
		if hit_crit:
			hit_pitch *= 1.12
		SoundFX.play("hit", 0.08, -2.5 if (is_axe or hit_crit) else -4.0, hit_pitch)
	elif hit_surface_count > 0:
		SoundFX.play("barricade_smash", 0.10, -7.0, 1.24 if is_axe else 1.38)

func _spawn_chain_shock_arc(from_pos: Vector2, to_pos: Vector2) -> void:
	var scene: Node = get_tree().current_scene
	if not is_instance_valid(scene):
		return
	var p0: Vector2 = from_pos + Vector2(0.0, -14.0)
	var p2: Vector2 = to_pos + Vector2(0.0, -14.0)
	var delta_v: Vector2 = p2 - p0
	var perp: Vector2 = Vector2(-delta_v.y, delta_v.x).normalized() if delta_v.length_squared() > 1.0 else Vector2.UP
	var p1: Vector2 = p0.lerp(p2, 0.5) + perp * randf_range(-10.0, 10.0)
	var arc_line: Line2D = Line2D.new()
	arc_line.width = 2.5
	arc_line.default_color = Color("#38BDF8")
	arc_line.add_point(p0)
	arc_line.add_point(p1)
	arc_line.add_point(p2)
	arc_line.z_index = z_index + 8
	scene.add_child(arc_line)
	var tw: Tween = arc_line.create_tween()
	tw.tween_property(arc_line, "modulate:a", 0.0, 0.16)
	tw.tween_callback(arc_line.queue_free)

func _play_melee_swing_anim() -> void:
	_melee_swing_dir = -_melee_swing_dir
	var swing_sign := _melee_swing_dir
	_melee_animating = true
	_melee_sheet_timer = 0.24
	var tw := create_tween()
	tw.tween_property(self, "_melee_swing_offset", -0.55 * swing_sign, 0.045).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_melee_swing_offset", 1.80 * swing_sign, 0.070).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_melee_swing_offset", 0.0, 0.140).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func(): _melee_animating = false)

func _spawn_slash_arc(direction: Vector2, radius: float, half_arc: float, color: Color) -> void:
	var arc := Node2D.new()
	arc.global_position = global_position + direction.normalized() * 8.0
	arc.rotation = direction.angle()
	arc.z_index = z_index + 8
	var fan := Polygon2D.new()
	var outer_r := maxf(24.0, radius * 0.86 - 8.0)
	var inner_r := maxf(12.0, outer_r - 12.0)
	var points := PackedVector2Array()
	for i in range(13):
		var angle := -half_arc + (2.0 * half_arc * float(i) / 12.0)
		points.append(Vector2.from_angle(angle) * outer_r)
	for i in range(12, -1, -1):
		var t := float(i) / 12.0
		var angle := -half_arc + (2.0 * half_arc * t)
		var taper := sin(t * PI)
		var r := lerpf(outer_r, inner_r, taper)
		points.append(Vector2.from_angle(angle) * r)
	fan.polygon = points
	fan.color = Color(color.r, color.g, color.b, 0.56)
	arc.add_child(fan)
	var rim := Line2D.new()
	rim.width = 3.0
	rim.default_color = Color(1.0, 0.98, 0.88, 0.94)
	for i in range(13):
		var angle := -half_arc + (2.0 * half_arc * float(i) / 12.0)
		rim.add_point(Vector2.from_angle(angle) * outer_r)
	arc.add_child(rim)
	get_tree().current_scene.add_child(arc)
	arc.scale = Vector2(0.92, 0.92)
	var tween := arc.create_tween()
	tween.tween_property(arc, "scale", Vector2(1.0, 1.0), 0.11)
	tween.parallel().tween_property(arc, "modulate:a", 0.0, 0.14)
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
	# Unshaded sprite/polygon flash (zero per-shot PointLight2D allocation to avoid WebGL light-pass stalls).
	var unshaded: CanvasItemMaterial = ExplosionFX._get_unshaded_material()
	var flash := Polygon2D.new()
	flash.light_mask = 0
	flash.material = unshaded
	flash.polygon = PackedVector2Array([
		Vector2(0, -6), Vector2(18, 0), Vector2(0, 6), Vector2(-3.5, 0)
	])
	flash.color = Color(1.0, 0.96, 0.7, 0.98).lerp(col, 0.30)
	flash.global_position = pos
	flash.rotation = dir.angle()
	flash.z_index = z_index + 8
	var core := Polygon2D.new()
	core.light_mask = 0
	core.material = unshaded
	core.polygon = PackedVector2Array([
		Vector2(0, -2.2), Vector2(9, 0), Vector2(0, 2.2), Vector2(-1.5, 0)
	])
	core.color = Color(1.0, 1.0, 0.94, 0.98)
	flash.add_child(core)
	get_tree().current_scene.add_child(flash)
	var tw := flash.create_tween()
	tw.tween_property(flash, "scale", Vector2(1.45, 1.45), 0.020)
	tw.parallel().tween_property(flash, "modulate:a", 0.0, 0.055)
	tw.tween_callback(flash.queue_free)
	for _i in range(3):
		var spark := ColorRect.new()
		spark.size = Vector2(4.0, 1.5)
		spark.color = Color("#FDE68A").lerp(col, 0.25)
		spark.global_position = pos
		spark.rotation = dir.angle() + randf_range(-0.45, 0.45)
		spark.z_index = z_index + 8
		get_tree().current_scene.add_child(spark)
		var vel := dir.rotated(randf_range(-0.45, 0.45)) * randf_range(16.0, 30.0)
		var stw := spark.create_tween()
		stw.tween_property(spark, "global_position", pos + vel, 0.08)
		stw.parallel().tween_property(spark, "modulate:a", 0.0, 0.09)
		stw.tween_callback(spark.queue_free)

func _spawn_shell_casing(pos: Vector2, dir: Vector2, is_shotgun: bool = false) -> void:
	var arena := get_tree().current_scene
	if arena and arena.has_method("spawn_shell_casing"):
		arena.spawn_shell_casing(pos, dir, is_shotgun)
		return
	var shell := ColorRect.new()
	shell.size = Vector2(4 if is_shotgun else 3, 2)
	shell.color = Color("#EF4444") if is_shotgun else Color("#FACC15")
	shell.global_position = pos
	shell.z_index = z_index + 2
	get_tree().current_scene.add_child(shell)
	var eject := dir.rotated(PI * 0.5 * (1.0 if randf() > 0.5 else -1.0)) * randf_range(16.0, 28.0) + Vector2(0, randf_range(-10.0, 10.0))
	var tw := shell.create_tween()
	tw.tween_property(shell, "global_position", pos + eject, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(shell, "rotation", randf_range(-4.0, 4.0), 0.24)
	tw.parallel().tween_property(shell, "modulate:a", 0.0, 0.28)
	tw.tween_callback(shell.queue_free)

func refill_active_magazine(fraction: float = 0.5) -> void:
	for s_idx in [selected_weapon_slot, 1]:
		if s_idx >= 0 and s_idx < _gun_slots.size():
			var slot: Dictionary = _gun_slots[s_idx]
			if not bool(slot.get("is_melee", true)) and int(slot.get("mag_size", 0)) > 0:
				var mag_sz: int = int(slot["mag_size"])
				var cur_ammo: int = int(slot.get("ammo", 0))
				var missing: int = maxi(0, mag_sz - cur_ammo)
				if missing <= 0:
					return
				var ammo_type: String = str(slot.get("ammo_type", ""))
				var available: int = int(GameData.ammo_reserve.get(ammo_type, 0))
				var desired: int = mini(missing, maxi(1, int(ceil(float(mag_sz) * fraction))))
				var added: int = 0
				if available > 0:
					added = mini(desired, available)
					GameData.ammo_reserve[ammo_type] = available - added
					GameData.emit_signal("survival_resources_updated")
				else:
					var wid_s: String = str(slot.get("id", ""))
					var fallback_amt: int = 1 if (wid_s == "rpg" or wid_s == "flare_gun") else maxi(1, int(floor(float(mag_sz) * 0.25)))
					added = mini(missing, fallback_amt)
				slot["ammo"] = mini(mag_sz, cur_ammo + added)
				_emit_survival_state()
				return

func refund_active_mag_round() -> void:
	for s_idx in [selected_weapon_slot, 1]:
		if s_idx >= 0 and s_idx < _gun_slots.size():
			var slot: Dictionary = _gun_slots[s_idx]
			if not bool(slot.get("is_melee", true)) and int(slot.get("mag_size", 0)) > 0:
				var mag_sz: int = int(slot["mag_size"])
				var cur_ammo: int = int(slot.get("ammo", 0))
				if cur_ammo < mag_sz:
					var next_ammo: int = mini(mag_sz, cur_ammo + 1)
					slot["ammo"] = next_ammo
					_emit_survival_state()
					emit_signal("ammo_updated", next_ammo, mag_sz)
				return

func trigger_adrenaline_surge(duration: float = 2.5) -> void:
	_adrenaline_timer = maxf(_adrenaline_timer, duration)
	FloatingText.spawn(global_position + Vector2(0, -34), GameData.t("COMBAT SURGE!", "XUNG KÍCH!"), UITheme.CYAN, 13)

func trigger_salvage_surge(duration: float = 3.0) -> void:
	var was_inactive: bool = _salvage_surge_timer <= 0.0
	_salvage_surge_timer = maxf(_salvage_surge_timer, duration)
	if was_inactive:
		FloatingText.spawn(global_position + Vector2(0, -34), GameData.t("SALVAGE SURGE!", "TĂNG TỐC!"), Color("#2DD4BF"), 13)

func apply_cryo_chill(duration: float = 1.8) -> void:
	_cryo_chill_timer = maxf(_cryo_chill_timer, duration)
	_emit_cryo_chill_if_changed(true)

func _emit_cryo_chill_if_changed(force: bool = false) -> void:
	var norm: float = clampf(_cryo_chill_timer / 1.8, 0.0, 1.0)
	if force or absf(norm - _cryo_chill_last_emitted) >= 0.02 or (norm == 0.0 and _cryo_chill_last_emitted != 0.0):
		_cryo_chill_last_emitted = norm
		cryo_chill_changed.emit(norm)

func _get_grabbing_zombie_count() -> int:
	var count := 0
	for z in get_tree().get_nodes_in_group("zombies"):
		if is_instance_valid(z) and z.get("is_grabbing"):
			count += 1
	return count

func reload_weapons() -> void:
	_reload_all()

func toggle_crouch() -> void:
	set_crouching(not is_crouching)

func get_stomp_target() -> Zombie:
	var tree := get_tree()
	if not tree:
		return null
	var zombies := tree.get_nodes_in_group("zombies")
	for z in zombies:
		if not is_instance_valid(z) or z.get("is_dead"):
			continue
		if not bool(z.get("is_knocked_down")):
			if bool(z.get("is_grabbing")) or global_position.distance_to((z as Node2D).global_position) <= 42.0:
				return null
	var aim_dir := get_aim_direction()
	var best: Zombie = null
	var best_dist := 58.0
	for z in zombies:
		if not (z is Zombie) or not is_instance_valid(z):
			continue
		var zb := z as Zombie
		if zb.is_dead or not zb.is_knocked_down:
			continue
		var to_z: Vector2 = zb.global_position - global_position
		var d: float = to_z.length()
		if d <= best_dist and (d < 34.0 or to_z.normalized().dot(aim_dir) > 0.0):
			best = zb
			best_dist = d
	return best

func trigger_shove() -> void:
	if dash_cd > 0.0 or is_searching:
		return
	var stomp_target := get_stomp_target()
	if is_instance_valid(stomp_target) and stamina >= 14.0:
		stamina -= 14.0
		dash_cd = 0.42
		_perform_stomp(stomp_target)
		emit_signal("stamina_changed", stamina, max_stamina)
	elif stamina >= 20.0:
		stamina -= 20.0
		dash_cd = 0.65
		_perform_shove()
		emit_signal("stamina_changed", stamina, max_stamina)

func _perform_stomp(target: Zombie) -> void:
	var is_swat := GameData.selected_operator == "swat"
	var base_dmg := 58.0 if is_swat else 42.0
	var dmg := base_dmg * float(GameData.run_bonuses.get("damage_mult", 1.0)) * GameData.get_fever_damage_mult()
	var is_crit := target.hp <= target.max_hp * 0.55
	if is_crit:
		dmg *= 1.5
	_stomp_anim_t = 0.18
	_squash_scale = Vector2(1.18, 0.80)
	_lunge_offset = (target.global_position - global_position).limit_length(5.0)
	var stomp_pos := target.global_position
	var was_alive := not target.is_dead
	if target.has_method("take_stomp_damage"):
		target.take_stomp_damage(dmg, global_position, is_crit)
	elif target.has_method("take_damage"):
		target.take_damage(dmg, global_position, is_crit, 0.0)
	var stomp_killed := was_alive and (not is_instance_valid(target) or target.is_dead)
	SoundFX.play("stomp", 0.08, -2.5)
	var arena := get_tree().current_scene
	if arena:
		if arena.has_method("trigger_hitstop"):
			arena.trigger_hitstop(0.036)
		if arena.has_method("add_screen_shake"):
			arena.add_screen_shake(2.4)
	_spawn_stomp_ring(stomp_pos)
	if GameData.has_perk("shockwave_stomp"):
		var wave_dmg: float = 22.0 * float(GameData.run_bonuses.get("damage_mult", 1.0)) * GameData.get_fever_damage_mult()
		var wave_candidates: Array[Dictionary] = []
		for other in get_tree().get_nodes_in_group("zombies"):
			if other == target or not is_instance_valid(other) or other.get("is_dead"):
				continue
			var d_other: float = (other as Node2D).global_position.distance_to(stomp_pos)
			if d_other <= 115.0:
				wave_candidates.append({"node": other, "dist": d_other})
		wave_candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["dist"]) < float(b["dist"])
		)
		var knocked_count: int = 0
		for entry in wave_candidates:
			var other: Node = entry["node"] as Node
			if not is_instance_valid(other) or other.get("is_dead"):
				continue
			if other.has_method("take_damage"):
				other.take_damage(wave_dmg, stomp_pos, false, 180.0)
				if other.get("is_dead"):
					stomp_killed = true
			if knocked_count < 3 and not other.get("is_dead") and not bool(other.get("is_knocked_down")) and other.has_method("apply_knockdown"):
				if other.apply_knockdown(stomp_pos, 2.2):
					knocked_count += 1
		_spawn_shockwave_ring(stomp_pos, 115.0, Color(0.98, 0.72, 0.22, 0.75))
		if arena and arena.has_method("add_screen_shake"):
			arena.add_screen_shake(3.5)
	if stomp_killed:
		var arena_scene: Node = get_tree().current_scene
		if is_instance_valid(arena_scene) and arena_scene.has_method("_on_stomp_killed"):
			arena_scene.call("_on_stomp_killed")
		elif GameData.has_method("record_stomp_kill"):
			GameData.call("record_stomp_kill")
		if GameData.has_perk("executioner_boot") and _vamp_stomp_cd <= 0.0:
			_vamp_stomp_cd = 1.5
			heal(6.0)
			restore_stamina(16.0)
			panic_level = maxf(0.0, panic_level * 0.5)
			emit_signal("panic_changed", panic_level, _heartbeat_pulse)
			FloatingText.spawn(global_position + Vector2(0, -44), GameData.t("VAMPIRIC STOMP!", "ỦNG HÚT HUYẾT!"), UITheme.GREEN, 13)
		if GameData.has_perk("adrenaline_reload"):
			refill_active_magazine(0.5)
			trigger_adrenaline_surge(2.5)
	FloatingText.spawn(stomp_pos + Vector2(0, -28), GameData.t("STOMP!", "GIẪM!"), UITheme.AMBER, 14)

func _spawn_shockwave_ring(pos: Vector2, max_radius: float, col: Color) -> void:
	var scene := get_tree().current_scene
	if not scene:
		return
	var ring := Line2D.new()
	ring.width = 4.0
	ring.default_color = col
	ring.closed = true
	var pts := PackedVector2Array()
	for i in range(20):
		pts.append(Vector2.from_angle((TAU / 20.0) * float(i)) * max_radius)
	ring.points = pts
	ring.global_position = pos
	ring.scale = Vector2(0.18, 0.18)
	ring.z_index = maxi(1, z_index)
	scene.add_child(ring)
	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ring, "modulate:a", 0.0, 0.24)
	tw.tween_callback(ring.queue_free)

func _spawn_stomp_ring(pos: Vector2) -> void:
	var scene := get_tree().current_scene
	if not scene:
		return
	var ring := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(12):
		var a := TAU * float(i) / 12.0
		pts.append(Vector2(cos(a) * 18.0, sin(a) * 11.0))
	ring.polygon = pts
	ring.color = Color(0.96, 0.72, 0.35, 0.68)
	ring.global_position = pos + Vector2(0.0, 10.0)
	ring.scale = Vector2(0.35, 0.35)
	ring.z_index = maxi(1, z_index - 1)
	scene.add_child(ring)
	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector2(1.35, 1.35), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ring, "modulate:a", 0.0, 0.18)
	tw.tween_callback(ring.queue_free)

func is_in_powered_safehouse() -> bool:
	if not get_tree():
		return false
	for house in get_tree().get_nodes_in_group("houses"):
		if is_instance_valid(house) and house.has_method("is_player_inside") and bool(house.call("is_player_inside")) and house.has_method("is_generator_powered") and bool(house.call("is_generator_powered")):
			return true
	return false

func _perform_shove() -> void:
	# Tactical Shove: 0 Noise, knocks back & staggers zombies in front, breaks grabs
	# SWAT Passive: Heavy Bash Shove — wider reach (124px), 1.6x knockback/stagger, 14 bash damage
	var is_swat: bool = GameData.selected_operator == "swat"
	var has_ram: bool = GameData.has_perk("kinetic_shove")
	var shove_range: float = (124.0 if is_swat else 98.0) + (28.0 if has_ram else 0.0)
	var force_mult: float = (1.6 if is_swat else 1.0) * (1.25 if has_ram else 1.0)
	SoundFX.play("shove", 0.10, -3.5 if is_swat else -4.5, 0.88 if is_swat else 1.0)
	var shove_dir: Vector2 = get_aim_direction()
	_lunge_offset = shove_dir * (8.5 if is_swat else 6.0)
	_spawn_shove_arc(shove_dir)
	var shoved: int = 0
	var broke_grab: bool = false
	for z in get_tree().get_nodes_in_group("zombies"):
		if not is_instance_valid(z) or bool(z.get("is_dead")):
			continue
		var to_z: Vector2 = z.global_position - global_position
		var d: float = to_z.length()
		if d <= shove_range and (d < 36.0 or to_z.normalized().dot(shove_dir) > 0.15):
			if bool(z.get("is_grabbing")):
				broke_grab = true
			if z.has_method("apply_shove"):
				z.apply_shove(global_position, force_mult)
			if has_ram:
				if z.has_method("take_damage"):
					z.take_damage(42.0 if is_swat else 28.0, global_position, false, 200.0, 2, false)
				if is_instance_valid(z) and not bool(z.get("is_dead")) and not bool(z.get("is_boss")) and z.has_method("apply_knockdown"):
					z.apply_knockdown(global_position, 1.8)
			elif is_swat and z.has_method("take_damage"):
				z.take_damage(14.0, global_position, false, 180.0)
			shoved += 1
	if has_ram and shoved >= 2:
		restore_stamina(10.0)
	var arena: Node = get_tree().current_scene
	if (broke_grab or ((is_swat or has_ram) and shoved > 0)) and is_instance_valid(arena) and arena.has_method("trigger_hitstop"):
		arena.trigger_hitstop(0.038)
	var shove_txt: String = GameData.t("BREACH RAM!", "HÚC XUNG LỰC!") if has_ram else (GameData.t("HEAVY SHOVE!", "HÚC MẠNH!") if is_swat else GameData.t("SHOVE!", "ĐẨY LÙI!"))
	FloatingText.spawn(global_position + Vector2(0, -54), shove_txt, Color("#38BDF8") if has_ram else UITheme.CYAN, 14)

func _spawn_shove_arc(direction: Vector2) -> void:
	var scene := get_tree().current_scene
	if not scene:
		return
	var arc := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(9):
		var a := -0.75 + 1.5 * float(i) / 8.0
		pts.append(Vector2.from_angle(a) * 34.0)
	for i in range(8, -1, -1):
		var a := -0.75 + 1.5 * float(i) / 8.0
		pts.append(Vector2.from_angle(a) * 24.0)
	arc.polygon = pts
	arc.color = Color(0.95, 0.98, 1.0, 0.72)
	arc.global_position = global_position + direction * 6.0
	arc.rotation = direction.angle()
	arc.z_index = z_index + 8
	scene.add_child(arc)
	var tw := arc.create_tween()
	tw.tween_property(arc, "scale", Vector2(1.45, 1.25), 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(arc, "modulate:a", 0.0, 0.14)
	tw.tween_callback(arc.queue_free)

func _spawn_dash_shockwave() -> void:
	for z in get_tree().get_nodes_in_group("zombies"):
		if is_instance_valid(z) and z.global_position.distance_to(global_position) < 95.0:
			if z.has_method("take_damage"):
				z.take_damage(12.0, global_position, false)

func get_triage_buff_remaining() -> float:
	return _triage_buff_timer

func _trigger_field_triage_buff() -> void:
	if GameData.has_perk("field_triage"):
		_triage_buff_timer = 4.0
		FloatingText.spawn(global_position + Vector2(0.0, -48.0), GameData.t("TRIAGE!", "SƠ CỨU!"), Color("#2DD4BF"), 14)

func reset_wave_passives() -> void:
	_trauma_plate_ready = true
	if GameData.has_perk("field_triage"):
		GameData.bandage_count = mini(6, GameData.bandage_count + 1)
		GameData.emit_signal("survival_resources_updated")

func take_damage(amount: float, can_bleed: bool = true) -> void:
	if is_god_mode():
		return
	if invuln_timer > 0.0 or hp <= 0.0:
		return
	var incoming: float = amount
	if not GameData.is_daily_outbreak and GameData.has_mutator("volatile_streets"):
		incoming *= 1.20
	if not GameData.is_daily_outbreak and GameData.has_mutator("glass_cannon"):
		incoming *= 1.35
	if not GameData.is_daily_outbreak and GameData.has_mutator("stormfront_protocol"):
		incoming *= 1.15
	incoming *= GameData.get_storm_damage_taken_multiplier()
	if GameData.has_perk("fever_mutation") and GameData.fever_level >= 75.0:
		incoming *= 1.15
	if _triage_buff_timer > 0.0:
		incoming *= 0.70
	var armor: int = int(GameData.run_bonuses.get("armor_bonus", 0))
	var final_dmg: float = maxf(1.0, maxf(incoming * 0.50, incoming - float(armor)))
	hp = maxf(0.0, hp - final_dmg)
	invuln_timer = 0.35
	if amount > 0.0 and GameData.has_perk("reactive_plating") and _reactive_cd <= 0.0:
		_reactive_cd = 3.5
		_reactive_speed_timer = 1.8
		var reactive_dmg: float = 24.0 * float(GameData.run_bonuses.get("damage_mult", 1.0))
		var r_tree: SceneTree = get_tree()
		if r_tree:
			for z_node in r_tree.get_nodes_in_group("zombies"):
				if not is_instance_valid(z_node) or bool(z_node.get("is_dead")):
					continue
				var zb: Node2D = z_node as Node2D
				if is_instance_valid(zb) and zb.global_position.distance_to(global_position) <= 110.0:
					if zb.has_method("take_damage"):
						zb.take_damage(reactive_dmg, global_position, false, 200.0, 99, false)
					if not bool(zb.get("is_dead")) and not bool(zb.get("is_boss")) and zb.has_method("apply_knockdown"):
						zb.apply_knockdown(global_position, 1.6)
		_spawn_shockwave_ring(global_position, 110.0, Color("#38BDF8"))
		SoundFX.play("shove", 0.08, -2.0, 0.92)
		FloatingText.spawn(global_position + Vector2(0.0, -36.0), GameData.t("REACTIVE BLAST!", "GIÁP PHẢN XUNG!"), Color("#38BDF8"), 12)
	if _trauma_plate_ready and GameData.has_perk("emergency_shield") and hp > 0.0 and hp <= max_hp * 0.35:
		_trauma_plate_ready = false
		invuln_timer = maxf(invuln_timer, 1.4)
		var tree: SceneTree = get_tree()
		if tree:
			for z_node in tree.get_nodes_in_group("zombies"):
				if not is_instance_valid(z_node) or bool(z_node.get("is_dead")):
					continue
				var zb: Node2D = z_node as Node2D
				if is_instance_valid(zb) and zb.global_position.distance_to(global_position) <= 110.0:
					if zb.has_method("take_damage"):
						zb.take_damage(18.0, global_position, false, 200.0)
					if not bool(zb.get("is_dead")) and zb.has_method("apply_knockdown"):
						zb.apply_knockdown(global_position, 2.0)
		_spawn_shockwave_ring(global_position, 110.0, Color("#38BDF8"))
		SoundFX.play("shove", 0.08, -2.0, 0.85)
		var shield_arena: Node = get_tree().current_scene
		if is_instance_valid(shield_arena) and shield_arena.has_method("add_screen_shake"):
			shield_arena.add_screen_shake(3.5)
		FloatingText.spawn(global_position + Vector2(0.0, -48.0), GameData.t("TRAUMA PLATE!", "GIÁP KHẨN CẤP!"), UITheme.CYAN, 15)
	is_searching = false
	add_panic_spike(0.25)
	var bleed_chance := 0.22 * (1.0 - clampf(float(GameData.run_bonuses.get("bleed_resist", 0.0)), 0.0, 1.0))
	if can_bleed and bleeding_time <= 0.0 and randf() < bleed_chance:
		bleeding_time = 8.0
		FloatingText.spawn(global_position + Vector2(0, -44), GameData.t("BLEEDING", "ĐANG CHẢY MÁU"), UITheme.CRIMSON, 15)
	if can_bleed and randf() < 0.20:
		GameData.add_fever(22.0)
		FloatingText.spawn(global_position + Vector2(0, -56), GameData.t("FEVER +22%", "SỐT NHIỄM +22%"), UITheme.AMBER, 13)
	_emit_survival_state()
	SoundFX.play("hurt", 0.1, -3.0)
	emit_signal("hp_changed", hp, max_hp)
	_hurt_anim_t = 0.18
	_squash_scale = Vector2(1.14, 0.86)
	# Tint-based hit flash avoids lazy WebGL GLSL shader compilation & per-hit Tween stalls.
	if _split_rig_active:
		if is_instance_valid(_split_legs_sprite):
			_split_legs_sprite.modulate = Color(2.2, 0.85, 0.85, 1.0)
		if is_instance_valid(_split_upper_sprite):
			_split_upper_sprite.modulate = Color(2.2, 0.85, 0.85, 1.0)
	elif is_instance_valid(sprite):
		sprite.modulate = Color(2.2, 0.85, 0.85, 1.0)
	if hp <= 0.0:
		emit_signal("died")

func heal(amount: float) -> void:
	var eff_amount: float = amount
	if not GameData.is_daily_outbreak and GameData.has_mutator("iron_man"):
		eff_amount *= 0.80
	hp = minf(max_hp, hp + eff_amount * float(GameData.run_bonuses.get("heal_mult", 1.0)))
	emit_signal("hp_changed", hp, max_hp)

func restore_stamina(amount: float) -> void:
	stamina = minf(max_stamina, stamina + amount)
	emit_signal("stamina_changed", stamina, max_stamina)

func use_bandage() -> void:
	if not GameData.consume_bandage():
		FloatingText.spawn(global_position + Vector2(0, -40), GameData.t("NO BANDAGES", "HẾT BĂNG GẠC"), UITheme.AMBER, 14)
		return
	bleeding_time = 0.0
	_bleed_tick = 0.0
	heal(18.0)
	_trigger_field_triage_buff()
	if GameData.has_perk("combat_stim"):
		stamina = minf(max_stamina, stamina + 35.0)
		panic_level = maxf(0.0, panic_level * 0.60)
		refill_active_magazine(0.35)
		emit_signal("stamina_changed", stamina, max_stamina)
		FloatingText.spawn(global_position + Vector2(0.0, -52.0), GameData.t("COMBAT STIM!", "HUYẾT THANH!"), UITheme.CYAN, 13)
	if GameData.selected_operator == "medic":
		if GameData.fever_level > 0.0:
			GameData.add_fever(-15.0)
		for s in get_tree().get_nodes_in_group("survivors"):
			if is_instance_valid(s) and str(s.get("state")) == SurvivorRescue.STATE_FOLLOWING:
				if (s as Node2D).global_position.distance_to(global_position) <= 160.0:
					s.set("hp", minf(100.0, float(s.get("hp")) + 30.0))
					FloatingText.spawn((s as Node2D).global_position + Vector2(0, -28), "+30 HP", UITheme.GREEN, 12)
	_spawn_item_use_fx(Color("#22C55E"))
	_emit_survival_state()
	SoundFX.play("powerup", 0.04, -5.0)

func play_loot_anim() -> void:
	_squash_scale = Vector2(0.90, 1.12)
	_loot_sheet_timer = 0.32

func _spawn_item_use_fx(col: Color) -> void:
	_squash_scale = Vector2(0.92, 1.10)
	var scene := get_tree().current_scene
	if not scene:
		return
	var ring := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(16):
		pts.append(Vector2.from_angle(TAU * float(i) / 16.0) * 16.0)
	ring.polygon = pts
	ring.color = Color(col.r, col.g, col.b, 0.45)
	ring.global_position = global_position + Vector2(0, 6)
	ring.z_index = 9
	scene.add_child(ring)
	var tw := ring.create_tween()
	tw.tween_property(ring, "global_position", global_position + Vector2(0, -18), 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ring, "scale", Vector2(1.4, 1.4), 0.30)
	tw.parallel().tween_property(ring, "modulate:a", 0.0, 0.30)
	tw.tween_callback(ring.queue_free)

func _spawn_melee_hit_slash(hit_pos: Vector2, dir: Vector2) -> void:
	var scene := get_tree().current_scene
	if not scene:
		return
	var line := Line2D.new()
	line.width = 3.5
	line.default_color = Color(1.0, 0.96, 0.85, 0.95)
	var perp := dir.rotated(PI * 0.5).normalized()
	line.add_point(hit_pos - perp * 14.0)
	line.add_point(hit_pos + perp * 14.0)
	line.z_index = 10
	scene.add_child(line)
	var tw := line.create_tween()
	tw.tween_property(line, "scale", Vector2(1.25, 1.25), 0.12)
	tw.parallel().tween_property(line, "modulate:a", 0.0, 0.14)
	tw.tween_callback(line.queue_free)

func is_world_position_visible(world_position: Vector2) -> bool:
	var arena := get_tree().current_scene if get_tree() else null
	if is_instance_valid(arena) and arena.has_method("is_world_point_visible_to_player"):
		return arena.is_world_point_visible_to_player(world_position)
	var offset := world_position - global_position
	var distance := offset.length()
	if distance <= 180.0:
		return true
	var max_range := 420.0 if GameData.is_night_time() else 460.0
	if distance > max_range:
		return false
	if offset.normalized().dot(_aim_direction) < cos(deg_to_rad(38.0)):
		return false
	var query := PhysicsRayQueryParameters2D.create(global_position, world_position, 16)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()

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
