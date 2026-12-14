class_name SurvivorRescue
extends Node2D

const STATE_TRAPPED := "TRAPPED"
const STATE_FOLLOWING := "FOLLOWING"
const STATE_RESCUED := "RESCUED"

var survivor_id: String = ""
var survivor_name: String = ""
var building_name: String = ""
var camp_position: Vector2 = Vector2.ZERO
var state: String = STATE_TRAPPED
var hp: float = 100.0
var _damage_cooldown: float = 0.0
var barricade: DoorBarricade
var prompt: WorldInteractionPrompt
var portrait: Polygon2D
var anim_sprite: AnimatedSprite2D
var _last_dir: Vector2 = Vector2.DOWN
var _last_facing_left: bool = false
var visual_pivot: Node2D
var _shadow_node: Polygon2D
var _breath_phase: float = randf() * TAU
var _step_phase: float = 0.0
var _anim_t: float = 0.0
var _follow_offset: Vector2 = Vector2(-24.0, 18.0)
var _speech_cd: float = 0.0
var _speech_lbl: Label = null
var _hp_flash_t: float = 0.0
var _hp_flash_col: Color = Color.WHITE
var _medic_heal_fx_cd: float = 0.0
var _medic_aura_active: bool = false
var _last_drawn_hp: float = -1.0
var _camp_greet_cd: float = 0.0

func setup(id: String, display_name: String, building: String, spawn_position: Vector2, safehouse_pad: Vector2) -> void:
	survivor_id = id
	survivor_name = display_name
	building_name = building
	position = spawn_position
	camp_position = safehouse_pad

func _ready() -> void:
	add_to_group("survivors")
	z_index = 5
	barricade = DoorBarricade.new()
	barricade.position = Vector2(0.0, 34.0)
	barricade.shootable = true
	add_child(barricade)

	_shadow_node = UITheme.make_ground_shadow(Vector2(13.0, 5.5), 12.0, 0.42)
	add_child(_shadow_node)

	visual_pivot = Node2D.new()
	visual_pivot.name = "VisualPivot"
	visual_pivot.position = Vector2(0.0, 12.0)
	add_child(visual_pivot)

	var dedicated_sf := "res://assets/textures/custom/survivor_%s_spriteframes.tres" % survivor_id
	var sf_path := dedicated_sf if (not survivor_id.is_empty() and ResourceLoader.exists(dedicated_sf)) else "res://assets/textures/custom/survivor_npc_spriteframes.tres"
	if not ResourceLoader.exists(sf_path):
		sf_path = "res://assets/textures/custom/hero_survivor_spriteframes.tres"
	if not ResourceLoader.exists(sf_path):
		push_error("Missing rescue NPC SpriteFrames resource: %s" % sf_path)
		return
	anim_sprite = AnimatedSprite2D.new()
	anim_sprite.sprite_frames = load(sf_path) as SpriteFrames
	anim_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	anim_sprite.scale = Vector2(0.90, 0.90)
	anim_sprite.position = Vector2(0.0, -27.0)
	anim_sprite.visible = true
	anim_sprite.modulate = Color.WHITE
	anim_sprite.play("walk_down")
	visual_pivot.add_child(anim_sprite)

	prompt = WorldInteractionPrompt.new()
	prompt.position = Vector2(0, -38)
	prompt.configure("", 200.0)
	add_child(prompt)
	_refresh_prompt()

	_speech_lbl = Label.new()
	_speech_lbl.position = Vector2(-110, -56)
	_speech_lbl.custom_minimum_size = Vector2(220, 18)
	_speech_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speech_lbl.add_theme_font_size_override("font_size", 11)
	_speech_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_speech_lbl.add_theme_constant_override("outline_size", 4)
	_speech_lbl.visible = false
	_speech_lbl.z_index = 14
	add_child(_speech_lbl)

func speak(text_en: String, text_vi: String, col: Color = Color("#FDE68A"), duration: float = 2.0) -> void:
	if not is_instance_valid(_speech_lbl):
		return
	_speech_lbl.text = GameData.t(text_en, text_vi)
	_speech_lbl.add_theme_color_override("font_color", col)
	_speech_lbl.visible = true
	_speech_lbl.modulate.a = 1.0
	var tw := _speech_lbl.create_tween()
	tw.tween_interval(maxf(0.2, duration - 0.35))
	tw.tween_property(_speech_lbl, "modulate:a", 0.0, 0.35)
	tw.tween_callback(func():
		if is_instance_valid(_speech_lbl):
			_speech_lbl.visible = false
	)

func is_active_rescue() -> bool:
	return state != STATE_RESCUED

func get_rescue_label() -> String:
	var names := {
		"vance": ["RESCUE: DR. VANCE", "GIẢI CỨU: BS. VANCE"],
		"ash": ["RESCUE: ASH", "GIẢI CỨU: ASH"],
		"kuro": ["RESCUE: KURO", "GIẢI CỨU: KURO"]
	}
	var localized: Array = names.get(survivor_id, ["RESCUE", "GIẢI CỨU"])
	return GameData.t(str(localized[0]), str(localized[1]))

func get_role_color() -> Color:
	match survivor_id:
		"vance":
			return Color("#38BDF8")
		"ash":
			return Color("#F59E0B")
		"kuro":
			return Color("#C084FC")
		_:
			return UITheme.AMBER

func get_marker_position() -> Vector2:
	return camp_position if state == STATE_FOLLOWING else global_position

func get_marker_label() -> String:
	return GameData.t("SAFEHOUSE", "NHÀ AN TOÀN") if state == STATE_FOLLOWING else get_rescue_label()

func _process(delta: float) -> void:
	_anim_t += delta
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if not is_instance_valid(player) or state == STATE_RESCUED:
		if is_instance_valid(prompt):
			prompt.set_active(false)
		if state == STATE_RESCUED and is_instance_valid(player):
			_camp_greet_cd = maxf(0.0, _camp_greet_cd - delta)
			if visible and _camp_greet_cd <= 0.0 and player.global_position.distance_to(global_position) <= 90.0:
				_camp_greet_cd = 25.0
				match survivor_id:
					"vance":
						speak("Vitals holding—med bay is stocked for the next wave.", "Mạch ổn định—trạm y tế đã sẵn sàng cho đợt tới.", get_role_color(), 2.4)
					"ash":
						speak("Bench is hot. Bring parts and I'll keep the door tight.", "Bàn rèn sẵn sàng. Mang linh kiện về, tôi lo cửa chắn.", get_role_color(), 2.4)
					"kuro":
						speak("Fuses wired. I'll slip extra ordnance into your pack.", "Ngòi nổ ổn rồi. Tôi sẽ tiếp thêm đồ ném mỗi đợt.", get_role_color(), 2.4)
					_:
						speak("Perimeter looks clear. Stay sharp out there.", "Vành đai tạm ổn. Cẩn thận khi ra ngoài nhé.", get_role_color(), 2.4)
		if visible:
			_animate_npc(delta, 0.0)
		return
	if state == STATE_FOLLOWING:
		if is_instance_valid(prompt):
			prompt.set_active(false)
		var prev_pos := global_position
		global_position = global_position.lerp(player.global_position + _follow_offset, clampf(delta * 3.5, 0.0, 1.0))
		var move_delta := global_position - prev_pos
		if move_delta.length_squared() > 0.01:
			_last_dir = move_delta.normalized()
		var move_spd := move_delta.length() / maxf(0.001, delta)
		if visible:
			_animate_npc(delta, move_spd)
		_damage_cooldown = maxf(0.0, _damage_cooldown - delta)
		_speech_cd = maxf(0.0, _speech_cd - delta)
		_medic_heal_fx_cd = maxf(0.0, _medic_heal_fx_cd - delta)
		var prev_flash: float = _hp_flash_t
		_hp_flash_t = maxf(0.0, _hp_flash_t - delta)
		var prev_aura: bool = _medic_aura_active
		var medic_aura: bool = GameData.selected_operator == "medic" and player.global_position.distance_to(global_position) <= 140.0
		_medic_aura_active = medic_aura
		if medic_aura and hp < 100.0:
			hp = minf(100.0, hp + 4.0 * delta)
			if _medic_heal_fx_cd <= 0.0:
				_medic_heal_fx_cd = 1.25
				_hp_flash_t = 0.28
				_hp_flash_col = Color("#4ADE80")
				FloatingText.spawn(global_position + Vector2(0.0, -44.0), "+HP", Color("#4ADE80"), 10)
		for z_node in get_tree().get_nodes_in_group("zombies"):
			var zombie: Node2D = z_node as Node2D
			if not is_instance_valid(zombie) or bool(zombie.get("is_dead")):
				continue
			var zd: float = zombie.global_position.distance_to(global_position)
			if zd < 24.0 and _damage_cooldown <= 0.0:
				var bite_dmg: float = 9.75 if medic_aura else 15.0
				hp = maxf(0.0, hp - bite_dmg)
				_damage_cooldown = 0.8
				_hp_flash_t = 0.35
				_hp_flash_col = UITheme.CRIMSON
				FloatingText.spawn(global_position + Vector2(0.0, -42.0), "-%d" % int(round(bite_dmg)), UITheme.CRIMSON, 11)
				speak("MY LEG—HELP!", "CHÂN TÔI—CỨU!", UITheme.CRIMSON, 1.8)
				if hp <= 0.0:
					hp = 25.0
				break
			elif zd < 85.0 and _speech_cd <= 0.0:
				_speech_cd = 6.0
				speak("BEHIND YOU!", "SAU LƯNG KÌA!", UITheme.AMBER, 1.6)
				break
		if is_instance_valid(anim_sprite):
			if _hp_flash_t > 0.0:
				var tint_w: float = clampf(_hp_flash_t / 0.35, 0.0, 1.0) * 0.45
				anim_sprite.modulate = Color.WHITE.lerp(_hp_flash_col, tint_w)
			else:
				anim_sprite.modulate = Color.WHITE
		if not is_equal_approx(hp, _last_drawn_hp) or prev_flash > 0.0 or _hp_flash_t > 0.0 or prev_aura != _medic_aura_active:
			_last_drawn_hp = hp
			queue_redraw()
		if global_position.distance_to(camp_position) < 52.0:
			_complete_rescue()
		return

	var barricade_broken := not is_instance_valid(barricade) or barricade.hp <= 0.0
	var close := player.global_position.distance_to(global_position) <= 68.0
	var arena := get_tree().current_scene if get_tree() else null
	if is_instance_valid(arena) and arena.has_method("is_world_point_visible_to_player"):
		visible = arena.is_world_point_visible_to_player(global_position)
	if visible:
		_animate_npc(delta, 0.0)
	if is_instance_valid(prompt):
		prompt.set_active(state == STATE_TRAPPED and barricade_broken and close)
		if prompt.visible:
			_refresh_prompt()

func _complete_rescue() -> void:
	if state == STATE_RESCUED:
		return
	state = STATE_RESCUED
	var node: Node = self
	while is_instance_valid(node):
		if node.get("rescued_survivor_ids") is Array:
			var ids: Array = node.get("rescued_survivor_ids")
			if not (survivor_id in ids):
				ids.append(survivor_id)
			if node.has_method("on_survivor_rescued_story"):
				node.on_survivor_rescued_story(survivor_id)
			break
		node = node.get_parent()
	GameData.rescue_survivor(survivor_id)
	if is_instance_valid(portrait):
		portrait.color = UITheme.GREEN
	if is_instance_valid(prompt):
		prompt.set_active(false)
	if is_instance_valid(anim_sprite):
		anim_sprite.modulate = Color.WHITE
	_hp_flash_t = 0.0
	_medic_aura_active = false
	queue_redraw()
	FloatingText.spawn(camp_position, GameData.t("%s SAFE — CAMP BUFF ACTIVE" % survivor_name, "%s AN TOÀN — KÍCH HOẠT HỖ TRỢ" % survivor_name), UITheme.GREEN, 16)

func interact_rescue(player: Node2D) -> bool:
	if state != STATE_TRAPPED or not is_instance_valid(player):
		return false
	if player.global_position.distance_to(global_position) > 68.0:
		return false
	if is_instance_valid(barricade) and barricade.hp > 0.0:
		return false
	state = STATE_FOLLOWING
	if hp <= 0.0:
		hp = 35.0
	if is_instance_valid(portrait):
		portrait.color = Color("#86EFAC")
	if is_instance_valid(prompt):
		prompt.set_active(false)
		prompt.queue_free()
		prompt = null
	_last_drawn_hp = hp
	queue_redraw()
	FloatingText.spawn(global_position, GameData.t("%s JOINED — ESCORT TO SAFEHOUSE" % survivor_name.to_upper(), "%s ĐÃ THAM GIA — HỘ TỐNG VỀ NHÀ AN TOÀN" % survivor_name.to_upper()), UITheme.CYAN, 16)
	return true

func _unhandled_input(event: InputEvent) -> void:
	if state != STATE_TRAPPED or not event is InputEventKey or not event.pressed or event.echo or event.keycode != KEY_F:
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if interact_rescue(player):
		get_viewport().set_input_as_handled()

func _refresh_prompt() -> void:
	if not is_instance_valid(prompt) or state != STATE_TRAPPED:
		return
	var ik: String = GameData.prompt_key("interact")
	prompt.set_prompt(GameData.t("[%s] HELP %s" % [ik, survivor_name.to_upper()], "[%s] CỨU %s" % [ik, survivor_name.to_upper()]))

func _is_single_pose_frames(sf: SpriteFrames) -> bool:
	if sf == null:
		return false
	if not sf.has_animation("walk_left") or not sf.has_animation("walk_right"):
		return true
	return sf.get_frame_texture("walk_left", 0) == sf.get_frame_texture("walk_right", 0)

func _animate_npc(delta: float, spd: float) -> void:
	if not is_instance_valid(visual_pivot):
		return
	var hop := 0.0
	if spd < 10.0:
		if state == STATE_TRAPPED:
			var panic := sin(_anim_t * 5.2 + _breath_phase)
			hop = absf(panic) * 1.1
			visual_pivot.position.y = 12.0 - hop
			visual_pivot.rotation = panic * deg_to_rad(2.5)
			visual_pivot.scale = Vector2(1.0 - absf(panic) * 0.02, 1.0 + absf(panic) * 0.03)
		else:
			var breath := sin(_anim_t * 2.5 + _breath_phase)
			visual_pivot.position.y = lerpf(visual_pivot.position.y, 12.0, clampf(10.0 * delta, 0.0, 1.0))
			visual_pivot.rotation = lerpf(visual_pivot.rotation, 0.0, clampf(10.0 * delta, 0.0, 1.0))
			visual_pivot.scale = Vector2(1.0 - breath * 0.01, 1.0 + breath * 0.015)
	else:
		_step_phase += delta * maxf(7.5, spd / 13.0)
		var s := sin(_step_phase)
		hop = absf(s) * 2.4
		visual_pivot.position.y = 12.0 - hop
		visual_pivot.rotation = s * deg_to_rad(5.0)
		var stretch := 1.0 + (absf(s) - 0.5) * 0.06
		visual_pivot.scale = Vector2(1.0 / stretch, stretch)
	if is_instance_valid(anim_sprite) and anim_sprite.sprite_frames != null:
		if _is_single_pose_frames(anim_sprite.sprite_frames):
			if absf(_last_dir.x) > 0.08:
				_last_facing_left = _last_dir.x < -0.08
			anim_sprite.flip_h = _last_facing_left
		else:
			anim_sprite.flip_h = false
		var dir_str := "right" if absf(_last_dir.x) > absf(_last_dir.y) and _last_dir.x >= 0.0 else ("left" if absf(_last_dir.x) > absf(_last_dir.y) else ("down" if _last_dir.y >= 0.0 else "up"))
		var walk_anim := "walk_%s" % dir_str
		if anim_sprite.sprite_frames.has_animation(walk_anim):
			if anim_sprite.animation != walk_anim:
				anim_sprite.play(walk_anim)
			if spd >= 10.0:
				if not anim_sprite.is_playing():
					anim_sprite.play(walk_anim)
			else:
				anim_sprite.pause()
				anim_sprite.frame = mini(1, anim_sprite.sprite_frames.get_frame_count(walk_anim) - 1)
	if is_instance_valid(_shadow_node):
		_shadow_node.scale = Vector2.ONE * clampf(1.0 - hop * 0.045, 0.78, 1.0)

func _draw() -> void:
	if state == STATE_FOLLOWING:
		var ratio: float = clampf(hp / 100.0, 0.0, 1.0)
		var border_col: Color = _hp_flash_col if _hp_flash_t > 0.0 else (Color("#4ADE80") if (_medic_aura_active and hp < 100.0) else Color("#0B111B"))
		var fill_col: Color = Color("#4ADE80") if (_medic_aura_active and hp < 100.0) else (UITheme.GREEN if hp > 55.0 else (UITheme.AMBER if hp > 35.0 else UITheme.CRIMSON))
		draw_rect(Rect2(-15, -36, 30, 6), border_col)
		draw_rect(Rect2(-14, -35, 28, 4), Color("#1F2937"))
		if ratio > 0.0:
			draw_rect(Rect2(-13, -34, 26.0 * ratio, 2), fill_col)
		if _medic_aura_active and hp < 100.0:
			draw_rect(Rect2(17, -34, 5, 1), Color("#4ADE80"))
			draw_rect(Rect2(19, -36, 1, 5), Color("#4ADE80"))
