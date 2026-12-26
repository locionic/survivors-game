class_name GameHUD
extends CanvasLayer

const SOUND_RIPPLE_SHADER: Shader = preload("res://assets/shaders/sound_ripple.gdshader")

signal shop_pressed
signal pause_pressed
signal return_lobby_pressed
signal retry_pressed
signal second_wind_pressed
signal bim_pressed
signal aim_mode_toggled
signal weapon_drop_requested(slot_index: int)
signal weapon_selected(slot_index: int)
signal tool_pressed
signal heal_pressed
signal endless_mode_requested
signal intel_log_requested
signal touch_interact_pressed
signal touch_reload_pressed
signal touch_crouch_pressed
signal touch_shove_pressed

var hp_bar: ProgressBar
var hp_lbl: Label
var xp_bar: ProgressBar
var stamina_bar: ProgressBar
var stamina_lbl: Label
var status_debuff_pill: PanelContainer
var bleeding_lbl: Label
var noise_bar: ProgressBar
var noise_state_lbl: Label
var noise_value_lbl: Label
var noise_label: Label
var stealth_badge_lbl: Label
var _noise_fill: StyleBoxFlat
var lv_lbl: Label
var wave_lbl: Label
var timer_lbl: Label
var phase_lbl: Label
var night_cond_lbl: Label
var _last_night_cond: String = "clear_storm"
var planks_lbl: Label
var resource_separator_lbl: Label
var kills_lbl: Label
var gold_lbl: Label
var combo_lbl: Label
var combo_sub_lbl: Label
var combo_bar: ProgressBar
var combo_box: VBoxContainer
var gun_slots_box: HBoxContainer
var weapon_slot_widgets: Array[Dictionary] = []
var active_weapon_slot: int = 0
var tool_slot_lbl: Label
var heal_slot_lbl: Label
var _controls_hint_panel: PanelContainer
var _controls_hint_move_t: float = 0.0
var _controls_hint_hidden: bool = false
var tool_slot_panel: PanelContainer
var heal_slot_panel: PanelContainer
var radio_objective_icon: TextureRect
var radio_objective_lbl: Label
var rescue_lbl: Label
var rescue_panel: PanelContainer
var bounty_panel: PanelContainer
var bounty_lbl: Label
var _last_bounty: Dictionary = {}
var _radio_icon_contact: String = ""
var mute_btn: Button
var aim_btn: Button
var aim_mouse_mode: bool = true
var pause_btn: Button
var bim_btn: Button
var dash_bar: ProgressBar
var dash_lbl: Label
var reload_hint_lbl: Label
var controls_hint_lbl: Label
var boss_panel: PanelContainer
var boss_bar: ProgressBar
var boss_lbl: Label
var _radio_panel: PanelContainer
var _event_banner_panel: PanelContainer
var _event_banner_lbl: Label
var _event_banner_tween: Tween
var _streak_panel: PanelContainer
var _streak_lbl: Label
var _streak_tween: Tween
var _medal_toast_panel: PanelContainer
var _medal_toast_lbl: Label
var _medal_toast_tween: Tween
var _bounty_toast_panel: PanelContainer
var _bounty_toast_lbl: Label
var _bounty_toast_tween: Tween
var _cryo_chill_active: bool = false
var _last_bleeding: bool = false
var _radio_speaker_lbl: Label
var _radio_msg_lbl: Label
var _radio_portrait: TextureRect
var _radio_portrait_frame: PanelContainer
var _radio_tween: Tween
var _nav_overlay: Control
var _nav_markers: Array[Dictionary] = []

var end_overlay: PanelContainer
var end_title_lbl: Label
var end_seed_lbl: Label
var end_headline_lbl: Label
var end_stats_lbl: Label
var second_wind_btn: Button
var retry_btn: Button
var lobby_btn: Button
var copy_card_btn: Button
var save_card_png_btn: Button
var endless_btn: Button
var _last_end_victory: bool = false

var pause_overlay: PanelContainer
var pause_title_lbl: Label
var pause_subtitle_lbl: Label
var pause_controls_lbl: Label
var pause_perks_lbl: Label
var pause_bgm_lbl: Label
var pause_bgm_slider: HSlider
var pause_sfx_lbl: Label
var pause_sfx_slider: HSlider
var pause_shake_btn: Button
var pause_dmg_btn: Button
var pause_perf_btn: Button
var pause_resume_btn: Button
var pause_intel_btn: Button
var pause_restart_btn: Button
var pause_lobby_btn: Button
var fps_lbl: Label
var _fps_refresh_timer: float = 0.0
var _last_clock_key: String = ""
var _last_kills_shown: int = -1
var _last_kills_locale: String = ""
var _last_dash_key: String = ""
var _last_noise_key: String = ""
var _last_nav_sig: String = ""
var _last_res_key: String = ""

var joy_base: Control
var joy_knob: ColorRect
var joy_active: bool = false
var joy_touch_id: int = -1
var joy_center: Vector2 = Vector2.ZERO
var joy_vector: Vector2 = Vector2.ZERO
var _vignette_rect: ColorRect
var _vignette_material: ShaderMaterial
var _vig_hp: float = 0.0
var _vig_fever: float = 0.0
var _vig_panic: float = 0.0
var _vig_cryo: float = 0.0
var _noise_hb: HBoxContainer
var _noise_pulse_tween: Tween
var onboarding_panel: PanelContainer
var _onboarding_step_pills: Array[PanelContainer] = []
var _onboarding_step_labels: Array[Label] = []
var _onboarding_done: Array[bool] = [false, false, false]
var _onboarding_active: bool = false

var minimap_panel: PanelContainer
var minimap_title_lbl: Label
var _minimap_canvas: Control
var _minimap_data: Dictionary = {}
var _minimap_enabled: bool = true
var _last_minimap_tag: String = "SEC-7"

const SHORT_BIM_NAMES: Dictionary = {
	"molotov": ["MOLOTOV", "MOLOTOV"],
	"nail_bomb": ["NAIL BOMB", "BOM ĐINH"],
	"firecracker": ["DECOY", "PHÁO"],
	"cryo_grenade": ["CRYO", "BĂNG"],
	"emp_mine": ["MINE", "MÌN"]
}

var touch_action_bar: VBoxContainer
var touch_interact_btn: Button
var touch_barricade_btn: Button
var touch_reload_btn: Button
var touch_crouch_btn: Button
var touch_shove_btn: Button
var _touch_controls_visible: bool = false

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	GameData.gold_updated.connect(func(_t, rg): update_gold(rg))
	GameData.arsenal_updated.connect(func(w): update_guns(w))
	GameData.bim_updated.connect(func(bid, ch, mch): update_bim(bid, ch, mch))
	GameData.fever_updated.connect(func(fever_lvl, _ab): update_fever(fever_lvl))
	GameData.locale_changed.connect(func(_l: String) -> void:
		_reset_dirty_caches()
		_refresh_static_labels()
		update_radio_objective()
		_refresh_onboarding_labels()
		_refresh_status_debuff_label()
		if not _last_bounty.is_empty():
			update_bounty(_last_bounty)
		if is_instance_valid(night_cond_lbl) and night_cond_lbl.visible:
			update_night_condition(_last_night_cond)
	)
	if GameData.has_signal("input_mode_changed"):
		GameData.connect("input_mode_changed", func(_m: String) -> void:
			_reset_dirty_caches()
			_refresh_static_labels()
			_refresh_onboarding_labels()
			_refresh_status_debuff_label()
		)
	if GameData.has_signal("perf_settings_changed"):
		GameData.connect("perf_settings_changed", func() -> void:
			_refresh_volume_labels()
			_refresh_fps_counter(true)
		)
	var cur_bounty: Variant = GameData.get("active_bounty")
	if cur_bounty is Dictionary and not (cur_bounty as Dictionary).is_empty():
		update_bounty(cur_bounty as Dictionary)
	var cur_cond: Variant = GameData.get("active_night_condition")
	if cur_cond is String and not (cur_cond as String).is_empty():
		update_night_condition(cur_cond as String)
	_refresh_fps_counter(true)

func _reset_dirty_caches() -> void:
	_last_clock_key = ""
	_last_kills_shown = -1
	_last_kills_locale = ""
	_last_dash_key = ""
	_last_noise_key = ""
	_last_nav_sig = ""
	_last_res_key = ""

func _current_input_mode() -> String:
	var val: Variant = GameData.get("active_input_mode")
	if val is String and not (val as String).is_empty():
		return val as String
	return "kbm"

func _prompt_key(action_name: String, fallback: String) -> String:
	if GameData.has_method("prompt_key"):
		return str(GameData.call("prompt_key", action_name))
	return fallback

func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var vignette := ColorRect.new()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vignette_shader := Shader.new()
	vignette_shader.code = "shader_type canvas_item;\nuniform float hp_intensity = 0.0;\nuniform float fever_intensity = 0.0;\nuniform float panic_intensity = 0.0;\nuniform float heartbeat_pulse = 0.0;\nuniform float cryo_intensity = 0.0;\nvoid fragment() {\n\tfloat edge_dist = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));\n\tfloat vignette = 1.0 - smoothstep(0.0, 0.28, edge_dist);\n\tfloat hp_pulse = 0.76 + 0.24 * sin(TIME * 4.8);\n\tfloat fever_pulse = 0.72 + 0.28 * sin(TIME * 3.1);\n\tfloat cryo_pulse = 0.78 + 0.22 * sin(TIME * 3.8);\n\tfloat hp_a = hp_intensity * hp_pulse;\n\tfloat fv_a = fever_intensity * fever_pulse;\n\tfloat cryo_a = cryo_intensity * cryo_pulse;\n\tfloat base_a = vignette * max(hp_a, fv_a * 0.85);\n\tfloat cryo_edge = vignette * cryo_a * 0.90;\n\tfloat panic_edge = 1.0 - smoothstep(0.0, mix(0.24, 0.36, panic_intensity), edge_dist);\n\tfloat panic_a = panic_edge * panic_intensity * (0.45 + 0.55 * heartbeat_pulse);\n\tfloat total_a = clamp(max(max(base_a, panic_a), cryo_edge), 0.0, 0.85);\n\tvec3 hp_col = vec3(0.84, 0.04, 0.03);\n\tvec3 fv_col = vec3(0.45, 0.78, 0.08);\n\tvec3 panic_col = vec3(0.14, 0.02, 0.04);\n\tvec3 cryo_col = vec3(0.18, 0.78, 0.96);\n\tfloat mix_t = (hp_a + fv_a > 0.001) ? (fv_a / (hp_a + fv_a)) : 0.0;\n\tvec3 base_col = mix(hp_col, fv_col, mix_t);\n\tfloat panic_mix = (base_a + panic_a > 0.001) ? (panic_a / (base_a + panic_a)) : 0.0;\n\tvec3 combined_col = mix(base_col, panic_col, panic_mix);\n\tfloat pre_a = max(base_a, panic_a);\n\tfloat cryo_mix = (pre_a + cryo_edge > 0.001) ? (cryo_edge / (pre_a + cryo_edge)) : 0.0;\n\tCOLOR = vec4(mix(combined_col, cryo_col, cryo_mix), total_a);\n}"
	_vignette_material = ShaderMaterial.new()
	_vignette_material.shader = vignette_shader
	vignette.material = _vignette_material
	_vignette_rect = vignette
	_vignette_rect.visible = false
	root.add_child(vignette)

	# Top-Left HUD Translucent Backing Plate
	var left_backdrop := Panel.new()
	left_backdrop.offset_left = 12
	left_backdrop.offset_top = 8
	left_backdrop.offset_right = 222
	left_backdrop.offset_bottom = 70
	left_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var left_bg_sb: StyleBoxFlat = UITheme.make_panel(UITheme.PANEL_BG, Color("#334155"), 6, 1)
	left_bg_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	left_bg_sb.shadow_size = 4
	left_bg_sb.shadow_offset = Vector2(0, 2)
	left_backdrop.add_theme_stylebox_override("panel", left_bg_sb)
	root.add_child(left_backdrop)

	_controls_hint_panel = PanelContainer.new()
	_controls_hint_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_controls_hint_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_controls_hint_panel.offset_left = 16
	_controls_hint_panel.offset_right = 308
	_controls_hint_panel.offset_top = -36
	_controls_hint_panel.offset_bottom = -12
	_controls_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hint_sb: StyleBoxFlat = UITheme.make_panel(UITheme.PANEL_BG, UITheme.BORDER, 4, 1)
	hint_sb.content_margin_left = 8
	hint_sb.content_margin_right = 8
	hint_sb.content_margin_top = 4
	hint_sb.content_margin_bottom = 4
	_controls_hint_panel.add_theme_stylebox_override("panel", hint_sb)
	root.add_child(_controls_hint_panel)

	controls_hint_lbl = Label.new()
	controls_hint_lbl.custom_minimum_size = Vector2(274, 0)
	controls_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	controls_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	controls_hint_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	controls_hint_lbl.add_theme_font_size_override("font_size", 11)
	controls_hint_lbl.add_theme_color_override("font_color", UITheme.TEXT)
	if UITheme.bold_font():
		controls_hint_lbl.add_theme_font_override("font", UITheme.bold_font())
	_controls_hint_panel.add_child(controls_hint_lbl)

	# Top HUD Bar
	var top_margin := MarginContainer.new()
	top_margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_margin.add_theme_constant_override("margin_left", 18)
	top_margin.add_theme_constant_override("margin_right", 20)
	top_margin.add_theme_constant_override("margin_top", 12)
	top_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_margin)

	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 8)
	top_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_margin.add_child(top_hb)

	# Left: HP + Stamina + Noise bars (inset x = 16..212)
	var bars_vb := VBoxContainer.new()
	bars_vb.custom_minimum_size = Vector2(196, 0)
	bars_vb.add_theme_constant_override("separation", 5)
	top_hb.add_child(bars_vb)

	hp_bar = ProgressBar.new()
	hp_bar.custom_minimum_size = Vector2(196, 20)
	hp_bar.show_percentage = false
	var hp_fill := StyleBoxFlat.new()
	hp_fill.bg_color = Color("#DC2626")
	hp_fill.border_color = Color("#F87171", 0.85)
	hp_fill.border_width_top = 2
	hp_fill.set_corner_radius_all(5)
	hp_bar.add_theme_stylebox_override("fill", hp_fill)
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color("#1A0D10")
	bar_bg.border_color = Color("#7F1D1D")
	bar_bg.set_border_width_all(1)
	bar_bg.set_corner_radius_all(5)
	bar_bg.shadow_color = Color(0, 0, 0, 0.55)
	bar_bg.shadow_size = 3
	bar_bg.shadow_offset = Vector2(0, 2)
	hp_bar.add_theme_stylebox_override("background", bar_bg)
	bars_vb.add_child(hp_bar)

	var hp_top_highlight := ColorRect.new()
	hp_top_highlight.name = "HpTopHighlight"
	hp_top_highlight.anchor_left = 0.0
	hp_top_highlight.anchor_right = 1.0
	hp_top_highlight.offset_left = 3.0
	hp_top_highlight.offset_right = -3.0
	hp_top_highlight.offset_top = 1.0
	hp_top_highlight.offset_bottom = 3.0
	hp_top_highlight.color = Color("#F87171", 0.52)
	hp_top_highlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_bar.add_child(hp_top_highlight)

	hp_lbl = Label.new()
	hp_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hp_lbl.add_theme_font_size_override("font_size", 12)
	hp_lbl.add_theme_color_override("font_color", Color("#FFF7F7"))
	hp_lbl.add_theme_color_override("font_outline_color", Color("#080B10"))
	hp_lbl.add_theme_constant_override("outline_size", 3)
	if UITheme.bold_font():
		hp_lbl.add_theme_font_override("font", UITheme.bold_font())
	hp_bar.add_child(hp_lbl)

	var stamina_hb := HBoxContainer.new()
	stamina_hb.add_theme_constant_override("separation", 8)
	bars_vb.add_child(stamina_hb)
	stamina_lbl = Label.new()
	stamina_lbl.text = GameData.t("STAMINA", "THỂ LỰC")
	stamina_lbl.custom_minimum_size = Vector2(58, 0)
	stamina_lbl.add_theme_font_size_override("font_size", 10)
	stamina_lbl.add_theme_color_override("font_color", Color("#7DD3FC"))
	if UITheme.bold_font():
		stamina_lbl.add_theme_font_override("font", UITheme.bold_font())
	stamina_hb.add_child(stamina_lbl)
	stamina_bar = ProgressBar.new()
	stamina_bar.custom_minimum_size = Vector2(0, 9)
	stamina_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stamina_bar.max_value = 100.0
	stamina_bar.value = 100.0
	stamina_bar.show_percentage = false
	var stamina_fill := StyleBoxFlat.new()
	stamina_fill.bg_color = Color("#0EA5E9")
	stamina_fill.border_color = Color("#BAE6FD", 0.90)
	stamina_fill.border_width_top = 1
	stamina_fill.set_corner_radius_all(3)
	stamina_bar.add_theme_stylebox_override("fill", stamina_fill)
	var stamina_track := StyleBoxFlat.new()
	stamina_track.bg_color = Color("#082F49")
	stamina_track.border_color = Color("#38BDF8")
	stamina_track.set_border_width_all(1)
	stamina_track.set_corner_radius_all(3)
	stamina_track.shadow_color = Color(0, 0, 0, 0.55)
	stamina_track.shadow_size = 3
	stamina_track.shadow_offset = Vector2(0, 2)
	stamina_bar.add_theme_stylebox_override("background", stamina_track)
	var stamina_top_hi := ColorRect.new()
	stamina_top_hi.name = "StaminaTopHighlight"
	stamina_top_hi.anchor_left = 0.0
	stamina_top_hi.anchor_right = 1.0
	stamina_top_hi.offset_left = 2.0
	stamina_top_hi.offset_right = -2.0
	stamina_top_hi.offset_top = 1.0
	stamina_top_hi.offset_bottom = 2.0
	stamina_top_hi.color = Color("#BAE6FD", 0.55)
	stamina_top_hi.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamina_bar.add_child(stamina_top_hi)
	for tick_frac: float in [0.25, 0.50, 0.75]:
		var seg_tick := ColorRect.new()
		seg_tick.anchor_left = tick_frac
		seg_tick.anchor_right = tick_frac
		seg_tick.anchor_top = 0.0
		seg_tick.anchor_bottom = 1.0
		seg_tick.offset_left = 0.0
		seg_tick.offset_right = 1.0
		seg_tick.offset_top = 1.0
		seg_tick.offset_bottom = -1.0
		seg_tick.color = Color("#082F49", 0.65)
		seg_tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stamina_bar.add_child(seg_tick)
	stamina_hb.add_child(stamina_bar)

	_noise_hb = HBoxContainer.new()
	_noise_hb.add_theme_constant_override("separation", 4)
	_noise_hb.pivot_offset = Vector2(90, 8)
	bars_vb.add_child(_noise_hb)
	var noise_hb := _noise_hb
	noise_label = Label.new()
	noise_label.text = GameData.t("NOISE", "TIẾNG")
	noise_label.custom_minimum_size = Vector2(44, 0)
	noise_label.add_theme_font_size_override("font_size", 10)
	noise_label.add_theme_color_override("font_color", UITheme.MUTED)
	noise_hb.add_child(noise_label)
	noise_bar = ProgressBar.new()
	noise_bar.custom_minimum_size = Vector2(46, 8)
	noise_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	noise_bar.max_value = 100.0
	noise_bar.show_percentage = false
	_noise_fill = StyleBoxFlat.new()
	_noise_fill.bg_color = UITheme.GREEN
	_noise_fill.set_corner_radius_all(3)
	noise_bar.add_theme_stylebox_override("fill", _noise_fill)
	noise_hb.add_child(noise_bar)
	noise_value_lbl = Label.new()
	noise_value_lbl.custom_minimum_size = Vector2(26, 0)
	noise_value_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	noise_value_lbl.add_theme_font_size_override("font_size", 9)
	noise_value_lbl.add_theme_color_override("font_color", UITheme.TEXT)
	noise_hb.add_child(noise_value_lbl)
	noise_state_lbl = Label.new()
	noise_state_lbl.custom_minimum_size = Vector2(38, 0)
	noise_state_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	noise_state_lbl.add_theme_font_size_override("font_size", 9)
	noise_hb.add_child(noise_state_lbl)
	var noise_pad := Control.new()
	noise_pad.custom_minimum_size = Vector2(6, 0)
	noise_hb.add_child(noise_pad)
	update_noise(GameData.noiseRating)

	stealth_badge_lbl = Label.new()
	stealth_badge_lbl.text = GameData.t("[C] STEALTH ACTIVE • LOW PROFILE", "[C] LÉN LÚT • ÍT TIẾNG ĐỘNG")
	stealth_badge_lbl.add_theme_font_size_override("font_size", 10)
	stealth_badge_lbl.add_theme_color_override("font_color", UITheme.CYAN)
	stealth_badge_lbl.visible = false
	bars_vb.add_child(stealth_badge_lbl)

	status_debuff_pill = PanelContainer.new()
	status_debuff_pill.name = "StatusDebuffPill"
	status_debuff_pill.custom_minimum_size = Vector2(196, 0)
	status_debuff_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var debuff_sb := StyleBoxFlat.new()
	debuff_sb.bg_color = Color(0.04, 0.06, 0.10, 0.90)
	debuff_sb.border_color = UITheme.CRIMSON
	debuff_sb.set_border_width_all(1)
	debuff_sb.set_corner_radius_all(5)
	debuff_sb.content_margin_left = 6
	debuff_sb.content_margin_right = 6
	debuff_sb.content_margin_top = 3
	debuff_sb.content_margin_bottom = 3
	status_debuff_pill.add_theme_stylebox_override("panel", debuff_sb)
	status_debuff_pill.visible = false
	bars_vb.add_child(status_debuff_pill)

	bleeding_lbl = Label.new()
	bleeding_lbl.text = ""
	bleeding_lbl.custom_minimum_size = Vector2(184, 0)
	bleeding_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bleeding_lbl.add_theme_font_size_override("font_size", 11)
	bleeding_lbl.add_theme_color_override("font_color", UITheme.CRIMSON)
	bleeding_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	bleeding_lbl.add_theme_constant_override("outline_size", 2)
	bleeding_lbl.visible = false
	status_debuff_pill.add_child(bleeding_lbl)

	var objective_panel := _make_status_pill(Vector2(196, 24))
	bars_vb.add_child(objective_panel)

	var objective_row := HBoxContainer.new()
	objective_row.add_theme_constant_override("separation", 6)
	objective_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	objective_panel.add_child(objective_row)

	radio_objective_icon = TextureRect.new()
	radio_objective_icon.custom_minimum_size = Vector2(18, 18)
	radio_objective_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	radio_objective_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	radio_objective_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	objective_row.add_child(radio_objective_icon)

	radio_objective_lbl = Label.new()
	radio_objective_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	radio_objective_lbl.clip_text = true
	radio_objective_lbl.add_theme_font_size_override("font_size", 11)
	radio_objective_lbl.add_theme_color_override("font_color", UITheme.TEXT)
	objective_row.add_child(radio_objective_lbl)
	rescue_panel = _make_status_pill(Vector2(196, 24))
	rescue_panel.visible = false
	bars_vb.add_child(rescue_panel)
	rescue_lbl = Label.new()
	rescue_lbl.add_theme_font_size_override("font_size", 10)
	rescue_lbl.add_theme_color_override("font_color", UITheme.AMBER)
	rescue_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rescue_panel.add_child(rescue_lbl)

	bounty_panel = PanelContainer.new()
	bounty_panel.name = "BountyPanel"
	bounty_panel.custom_minimum_size = Vector2(196, 24)
	bounty_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bounty_sb := StyleBoxFlat.new()
	bounty_sb.bg_color = Color(0.08, 0.05, 0.14, 0.90)
	bounty_sb.border_color = Color("#A855F7")
	bounty_sb.set_border_width_all(1)
	bounty_sb.set_corner_radius_all(6)
	bounty_sb.content_margin_left = 6
	bounty_sb.content_margin_right = 6
	bounty_sb.content_margin_top = 3
	bounty_sb.content_margin_bottom = 3
	bounty_panel.add_theme_stylebox_override("panel", bounty_sb)
	bounty_panel.visible = false
	bars_vb.add_child(bounty_panel)

	bounty_lbl = Label.new()
	bounty_lbl.name = "BountyLabel"
	bounty_lbl.custom_minimum_size = Vector2(182, 0)
	bounty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bounty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bounty_lbl.add_theme_font_size_override("font_size", 10)
	bounty_lbl.add_theme_color_override("font_color", Color("#E9D5FF"))
	if UITheme.bold_font():
		bounty_lbl.add_theme_font_override("font", UITheme.bold_font())
	bounty_panel.add_child(bounty_lbl)

	# Center: 24h Survival Clock centered around x = 445
	var center_vb := VBoxContainer.new()
	center_vb.set_anchors_preset(Control.PRESET_TOP_LEFT)
	center_vb.position = Vector2(295, 5)
	center_vb.size = Vector2(300, 36)
	center_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	center_vb.add_theme_constant_override("separation", 0)
	center_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center_vb)

	wave_lbl = Label.new()
	wave_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wave_lbl.add_theme_font_size_override("font_size", 15)
	wave_lbl.add_theme_color_override("font_color", UITheme.AMBER)
	if UITheme.bold_font():
		wave_lbl.add_theme_font_override("font", UITheme.bold_font())
	center_vb.add_child(wave_lbl)

	timer_lbl = Label.new()
	timer_lbl.visible = false
	timer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	timer_lbl.add_theme_font_size_override("font_size", 18)
	timer_lbl.add_theme_color_override("font_color", UITheme.TEXT)
	if UITheme.bold_font():
		timer_lbl.add_theme_font_override("font", UITheme.bold_font())
	center_vb.add_child(timer_lbl)

	night_cond_lbl = Label.new()
	night_cond_lbl.name = "NightConditionLabel"
	night_cond_lbl.visible = false
	night_cond_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	night_cond_lbl.add_theme_font_size_override("font_size", 10)
	night_cond_lbl.add_theme_color_override("font_color", Color("#EF4444"))
	night_cond_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	night_cond_lbl.add_theme_constant_override("outline_size", 2)
	if UITheme.bold_font():
		night_cond_lbl.add_theme_font_override("font", UITheme.bold_font())
	night_cond_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_vb.add_child(night_cond_lbl)

	# Wave 1 Guided Onboarding Strip (top-center below survival clock, non-blocking)
	onboarding_panel = PanelContainer.new()
	onboarding_panel.name = "OnboardingStrip"
	onboarding_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	onboarding_panel.offset_left = -225
	onboarding_panel.offset_right = 225
	onboarding_panel.offset_top = 46
	onboarding_panel.offset_bottom = 72
	onboarding_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ob_style := UITheme.make_panel(Color(0.04, 0.07, 0.11, 0.84), UITheme.CYAN, 6, 1)
	ob_style.content_margin_left = 8
	ob_style.content_margin_right = 8
	ob_style.content_margin_top = 3
	ob_style.content_margin_bottom = 3
	onboarding_panel.add_theme_stylebox_override("panel", ob_style)
	onboarding_panel.visible = false
	root.add_child(onboarding_panel)

	var ob_row := HBoxContainer.new()
	ob_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ob_row.add_theme_constant_override("separation", 6)
	ob_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	onboarding_panel.add_child(ob_row)

	_onboarding_step_pills.clear()
	_onboarding_step_labels.clear()
	for _i in range(3):
		var step_pill := PanelContainer.new()
		step_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var step_style := UITheme.make_panel(Color(0.08, 0.12, 0.18, 0.9), UITheme.BORDER, 4, 1)
		step_style.content_margin_left = 6
		step_style.content_margin_right = 6
		step_style.content_margin_top = 2
		step_style.content_margin_bottom = 2
		step_pill.add_theme_stylebox_override("panel", step_style)
		var step_lbl := Label.new()
		step_lbl.add_theme_font_size_override("font_size", 9)
		step_lbl.add_theme_color_override("font_color", UITheme.TEXT)
		if UITheme.bold_font():
			step_lbl.add_theme_font_override("font", UITheme.bold_font())
		step_pill.add_child(step_lbl)
		ob_row.add_child(step_pill)
		_onboarding_step_pills.append(step_pill)
		_onboarding_step_labels.append(step_lbl)
	_refresh_onboarding_labels()

	# Right: Scrap, Kills, Mute, Pause
	var right_hb := HBoxContainer.new()
	right_hb.name = "CombatHeaderControls"
	right_hb.custom_minimum_size = Vector2(0, 22)
	right_hb.alignment = BoxContainer.ALIGNMENT_END
	var right_pill := PanelContainer.new()
	right_pill.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right_pill.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	right_pill.offset_left = -20
	right_pill.offset_right = -20
	right_pill.offset_top = 52
	right_pill.offset_bottom = 80
	right_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pill_style := UITheme.make_panel(UITheme.PANEL_BG, UITheme.BORDER, 6, 1)
	pill_style.content_margin_left = 10
	pill_style.content_margin_right = 10
	pill_style.content_margin_top = 3
	pill_style.content_margin_bottom = 3
	right_pill.add_theme_stylebox_override("panel", pill_style)
	root.add_child(right_pill)

	right_hb.add_theme_constant_override("separation", 6)
	right_pill.add_child(right_hb)

	fps_lbl = Label.new()
	fps_lbl.name = "FpsCounterLabel"
	fps_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	fps_lbl.offset_left = -156
	fps_lbl.offset_right = -20
	fps_lbl.offset_top = 84
	fps_lbl.offset_bottom = 102
	fps_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fps_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	fps_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fps_lbl.add_theme_font_size_override("font_size", 10)
	fps_lbl.add_theme_color_override("font_color", Color("#86EFAC"))
	fps_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	fps_lbl.add_theme_constant_override("outline_size", 2)
	if UITheme.bold_font():
		fps_lbl.add_theme_font_override("font", UITheme.bold_font())
	fps_lbl.text = "FPS: 0 | L: 0"
	fps_lbl.visible = GameData.get("show_fps_counter") == true
	root.add_child(fps_lbl)

	planks_lbl = Label.new()
	planks_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	planks_lbl.add_theme_font_size_override("font_size", 12)
	planks_lbl.add_theme_color_override("font_color", UITheme.AMBER)
	planks_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	planks_lbl.add_theme_constant_override("outline_size", 2)
	if UITheme.bold_font():
		planks_lbl.add_theme_font_override("font", UITheme.bold_font())
	right_hb.add_child(planks_lbl)

	resource_separator_lbl = Label.new()
	resource_separator_lbl.visible = false
	right_hb.add_child(resource_separator_lbl)

	gold_lbl = Label.new()
	gold_lbl.visible = false
	right_hb.add_child(gold_lbl)

	phase_lbl = Label.new()
	phase_lbl.visible = false
	right_hb.add_child(phase_lbl)

	aim_btn = Button.new()
	aim_btn.name = "AimModeButton"
	aim_btn.custom_minimum_size = Vector2(98, 36)
	aim_btn.add_theme_font_size_override("font_size", 10)
	UITheme.style_button(aim_btn, UITheme.CARD_BG, UITheme.CYAN, UITheme.TEXT)
	_style_header_button(aim_btn)
	aim_btn.pressed.connect(func(): emit_signal("aim_mode_toggled"))
	_position_header_button(aim_btn, 98, 176)
	root.add_child(aim_btn)

	mute_btn = Button.new()
	mute_btn.name = "MuteButton"
	mute_btn.custom_minimum_size = Vector2(76, 36)
	mute_btn.add_theme_font_size_override("font_size", 10)
	UITheme.style_button(mute_btn, UITheme.CARD_BG, UITheme.BORDER, UITheme.TEXT)
	_style_header_button(mute_btn)
	mute_btn.pressed.connect(func():
		SoundFX.toggle_mute()
		_refresh_static_labels()
	)
	_position_header_button(mute_btn, 76, 94)
	root.add_child(mute_btn)

	pause_btn = Button.new()
	pause_btn.name = "PauseButton"
	pause_btn.custom_minimum_size = Vector2(78, 36)
	pause_btn.add_theme_font_size_override("font_size", 11)
	if UITheme.bold_font():
		pause_btn.add_theme_font_override("font", UITheme.bold_font())
	UITheme.style_button(pause_btn, Color("#1E293B"), Color("#94A3B8"), UITheme.TEXT)
	for p_state: String in ["normal", "hover", "pressed"]:
		var p_sb: StyleBoxFlat = pause_btn.get_theme_stylebox(p_state) as StyleBoxFlat
		if p_sb:
			p_sb.border_color = Color("#94A3B8")
			p_sb.set_border_width_all(2)
			p_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.40)
			p_sb.shadow_size = 2
	_style_header_button(pause_btn)
	pause_btn.pressed.connect(func(): emit_signal("pause_pressed"))
	_position_header_button(pause_btn, 78, 10)
	root.add_child(pause_btn)

	# Tactical loadout bar: melee, firearm, throwable, and quick-heal.
	gun_slots_box = HBoxContainer.new()
	gun_slots_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	gun_slots_box.offset_left = -170
	gun_slots_box.offset_right = 170
	gun_slots_box.offset_top = -70
	gun_slots_box.offset_bottom = -14
	gun_slots_box.alignment = BoxContainer.ALIGNMENT_CENTER
	gun_slots_box.add_theme_constant_override("separation", 6)
	gun_slots_box.mouse_filter = Control.MOUSE_FILTER_PASS
	root.add_child(gun_slots_box)
	for slot_idx in range(2):
		var slot_panel := PanelContainer.new()
		slot_panel.custom_minimum_size = Vector2(62, 54)
		slot_panel.mouse_filter = Control.MOUSE_FILTER_STOP
		slot_panel.add_theme_stylebox_override("panel", _weapon_slot_style(UITheme.BORDER))
		gun_slots_box.add_child(slot_panel)

		var slot_root := Control.new()
		slot_root.set_anchors_preset(Control.PRESET_FULL_RECT)
		slot_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_panel.add_child(slot_root)

		var weapon_icon := TextureRect.new()
		weapon_icon.set_anchors_preset(Control.PRESET_FULL_RECT)
		weapon_icon.offset_left = 10
		weapon_icon.offset_top = 4
		weapon_icon.offset_right = -6
		weapon_icon.offset_bottom = -18 if slot_idx == 0 else -16
		weapon_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		weapon_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		weapon_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		weapon_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_root.add_child(weapon_icon)

		var cooldown_overlay := ColorRect.new()
		cooldown_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
		cooldown_overlay.color = Color(0.01, 0.02, 0.04, 0.62)
		cooldown_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cooldown_overlay.visible = false
		slot_root.add_child(cooldown_overlay)

		var index_lbl := Label.new()
		index_lbl.text = str(slot_idx + 1)
		index_lbl.position = Vector2(4, 0)
		index_lbl.add_theme_font_size_override("font_size", 10)
		index_lbl.add_theme_color_override("font_color", Color("#CBD5E1"))
		if UITheme.bold_font():
			index_lbl.add_theme_font_override("font", UITheme.bold_font())
		index_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_root.add_child(index_lbl)

		var rank_lbl := Label.new()
		rank_lbl.name = "TierBadge"
		rank_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		rank_lbl.offset_left = -24
		rank_lbl.offset_top = 0
		rank_lbl.offset_right = -3
		rank_lbl.offset_bottom = 12
		rank_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		rank_lbl.add_theme_font_size_override("font_size", 9)
		rank_lbl.add_theme_color_override("font_color", UITheme.MUTED)
		if UITheme.bold_font():
			rank_lbl.add_theme_font_override("font", UITheme.bold_font())
		rank_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_root.add_child(rank_lbl)

		var tier_lbl := Label.new()
		tier_lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		tier_lbl.offset_left = 2
		tier_lbl.offset_right = -3
		tier_lbl.offset_top = -18 if slot_idx == 0 else -15
		tier_lbl.offset_bottom = -6 if slot_idx == 0 else -2
		tier_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if slot_idx == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		tier_lbl.add_theme_font_size_override("font_size", 9)
		if UITheme.bold_font():
			tier_lbl.add_theme_font_override("font", UITheme.bold_font())
		tier_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_root.add_child(tier_lbl)

		var empty_lbl := Label.new()
		empty_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty_lbl.add_theme_font_size_override("font_size", 11)
		empty_lbl.add_theme_color_override("font_color", Color("#64748B"))
		empty_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		empty_lbl.text = GameData.t("MELEE", "CẬN CHIẾN") if slot_idx == 0 else GameData.t("FIREARM", "SÚNG")
		slot_root.add_child(empty_lbl)

		var durability_bar: ProgressBar = ProgressBar.new() if slot_idx == 0 else null
		if is_instance_valid(durability_bar):
			durability_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
			durability_bar.offset_left = 4
			durability_bar.offset_right = -4
			durability_bar.offset_top = -5
			durability_bar.offset_bottom = -2
			durability_bar.max_value = 100.0
			durability_bar.value = 100.0
			durability_bar.show_percentage = false
			var durability_fill := StyleBoxFlat.new()
			durability_fill.bg_color = UITheme.GREEN
			durability_fill.set_corner_radius_all(2)
			durability_bar.add_theme_stylebox_override("fill", durability_fill)
			durability_bar.add_theme_stylebox_override("background", bar_bg)
			slot_root.add_child(durability_bar)

		if slot_idx == 1:
			reload_hint_lbl = Label.new()
			reload_hint_lbl.text = "[R] RELOAD"
			reload_hint_lbl.visible = false
			reload_hint_lbl.position = Vector2(-6, -18)
			reload_hint_lbl.custom_minimum_size = Vector2(76, 16)
			reload_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			reload_hint_lbl.add_theme_font_size_override("font_size", 10)
			reload_hint_lbl.add_theme_color_override("font_color", UITheme.AMBER)
			reload_hint_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
			reload_hint_lbl.add_theme_constant_override("outline_size", 3)
			slot_root.add_child(reload_hint_lbl)

		weapon_slot_widgets.append({
			"panel": slot_panel, "icon": weapon_icon, "overlay": cooldown_overlay,
			"index": index_lbl, "rank": rank_lbl, "tier": tier_lbl, "empty": empty_lbl, "durability": durability_bar
		})
		slot_panel.gui_input.connect(func(event: InputEvent):
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				emit_signal("weapon_selected", slot_idx)
				slot_panel.accept_event()
		)

	tool_slot_panel = _make_quick_slot("E", GameData.t("TOOL", "NÉM"), Color("#D97706"), UITheme.bim_icon_path(GameData.equipped_bim))
	heal_slot_panel = _make_quick_slot("Q", GameData.t("BANDAGE", "BĂNG"), UITheme.GREEN, "res://assets/textures/medkit_food.png")
	gun_slots_box.add_child(tool_slot_panel)
	gun_slots_box.add_child(heal_slot_panel)
	tool_slot_lbl = tool_slot_panel.get_node("SlotRoot/Label") as Label
	heal_slot_lbl = heal_slot_panel.get_node("SlotRoot/Label") as Label
	tool_slot_panel.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			emit_signal("tool_pressed")
	)
	heal_slot_panel.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			emit_signal("heal_pressed")
	)

	dash_lbl = Label.new()
	dash_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dash_lbl.offset_left = -96
	dash_lbl.offset_right = 96
	dash_lbl.offset_top = -92
	dash_lbl.offset_bottom = -74
	dash_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dash_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dash_lbl.add_theme_font_size_override("font_size", 11)
	dash_lbl.add_theme_color_override("font_color", UITheme.CYAN)
	dash_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	dash_lbl.add_theme_constant_override("outline_size", 3)
	if UITheme.bold_font():
		dash_lbl.add_theme_font_override("font", UITheme.bold_font())
	dash_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dash_lbl.text = GameData.t("[SPACE] SHOVE", "[SPACE] ĐẨY LÙI")
	dash_lbl.visible = false
	root.add_child(dash_lbl)

	# Top-Center Boss HP Bar
	boss_panel = PanelContainer.new()
	boss_panel.visible = false
	boss_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	boss_panel.offset_left = -134
	boss_panel.offset_right = 134
	boss_panel.offset_top = 48
	boss_panel.offset_bottom = 82
	var boss_sb: StyleBoxFlat = UITheme.make_panel(UITheme.PANEL_BG, UITheme.CRIMSON, 6, 1)
	boss_sb.content_margin_top = 4
	boss_sb.content_margin_bottom = 5
	boss_sb.content_margin_left = 10
	boss_sb.content_margin_right = 10
	boss_panel.add_theme_stylebox_override("panel", boss_sb)
	boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(boss_panel)

	var boss_vb := VBoxContainer.new()
	boss_vb.add_theme_constant_override("separation", 2)
	boss_panel.add_child(boss_vb)

	boss_lbl = Label.new()
	boss_lbl.text = "BIO-TITAN"
	boss_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_lbl.add_theme_font_size_override("font_size", 13)
	boss_lbl.add_theme_color_override("font_color", UITheme.CRIMSON)
	boss_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	boss_lbl.add_theme_constant_override("outline_size", 3)
	if UITheme.bold_font():
		boss_lbl.add_theme_font_override("font", UITheme.bold_font())
	boss_vb.add_child(boss_lbl)

	boss_bar = ProgressBar.new()
	boss_bar.custom_minimum_size = Vector2(228, 8)
	boss_bar.show_percentage = false
	var bf := StyleBoxFlat.new()
	bf.bg_color = UITheme.CRIMSON
	bf.set_corner_radius_all(4)
	boss_bar.add_theme_stylebox_override("fill", bf)
	boss_bar.add_theme_stylebox_override("background", bar_bg)
	boss_vb.add_child(boss_bar)

	# Bottom-Center Tactical Radio Dispatch Banner
	_radio_panel = PanelContainer.new()
	_radio_panel.visible = false
	_radio_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_radio_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_radio_panel.offset_left = -264
	_radio_panel.offset_right = 264
	_radio_panel.offset_top = -150
	_radio_panel.offset_bottom = -100
	_radio_panel.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.PANEL_BG, UITheme.AMBER, 6, 1))
	_radio_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_radio_panel)

	_event_banner_panel = PanelContainer.new()
	_event_banner_panel.name = "EventBannerPanel"
	_event_banner_panel.visible = false
	_event_banner_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_event_banner_panel.offset_left = -260
	_event_banner_panel.offset_right = 260
	_event_banner_panel.offset_top = 48
	_event_banner_panel.offset_bottom = 78
	_event_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ev_sb: StyleBoxFlat = UITheme.make_panel(UITheme.PANEL_BG, UITheme.AMBER, 6, 1)
	ev_sb.content_margin_top = 5
	ev_sb.content_margin_bottom = 5
	ev_sb.content_margin_left = 12
	ev_sb.content_margin_right = 12
	_event_banner_panel.add_theme_stylebox_override("panel", ev_sb)
	root.add_child(_event_banner_panel)

	_event_banner_lbl = Label.new()
	_event_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_event_banner_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_event_banner_lbl.add_theme_font_size_override("font_size", 14)
	_event_banner_lbl.add_theme_color_override("font_color", UITheme.AMBER)
	if UITheme.bold_font():
		_event_banner_lbl.add_theme_font_override("font", UITheme.bold_font())
	_event_banner_panel.add_child(_event_banner_lbl)

	_streak_panel = PanelContainer.new()
	_streak_panel.name = "KillStreakPanel"
	_streak_panel.visible = false
	_streak_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_streak_panel.offset_left = -185
	_streak_panel.offset_right = 185
	_streak_panel.offset_top = 84
	_streak_panel.offset_bottom = 112
	_streak_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st_sb: StyleBoxFlat = UITheme.make_panel(Color(0.14, 0.05, 0.05, 0.90), UITheme.CRIMSON, 6, 1)
	st_sb.content_margin_top = 4
	st_sb.content_margin_bottom = 4
	st_sb.content_margin_left = 12
	st_sb.content_margin_right = 12
	_streak_panel.add_theme_stylebox_override("panel", st_sb)
	root.add_child(_streak_panel)

	_streak_lbl = Label.new()
	_streak_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_streak_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_streak_lbl.add_theme_font_size_override("font_size", 13)
	_streak_lbl.add_theme_color_override("font_color", UITheme.AMBER)
	if UITheme.bold_font():
		_streak_lbl.add_theme_font_override("font", UITheme.bold_font())
	_streak_panel.add_child(_streak_lbl)

	_medal_toast_panel = PanelContainer.new()
	_medal_toast_panel.name = "MedalToastPanel"
	_medal_toast_panel.visible = false
	_medal_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_medal_toast_panel.offset_left = -230
	_medal_toast_panel.offset_right = 230
	_medal_toast_panel.offset_top = 84
	_medal_toast_panel.offset_bottom = 114
	_medal_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mt_sb: StyleBoxFlat = UITheme.make_panel(Color(0.14, 0.10, 0.03, 0.94), UITheme.AMBER, 6, 2)
	mt_sb.content_margin_top = 5
	mt_sb.content_margin_bottom = 5
	mt_sb.content_margin_left = 12
	mt_sb.content_margin_right = 12
	_medal_toast_panel.add_theme_stylebox_override("panel", mt_sb)
	root.add_child(_medal_toast_panel)

	_medal_toast_lbl = Label.new()
	_medal_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_medal_toast_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_medal_toast_lbl.add_theme_font_size_override("font_size", 12)
	_medal_toast_lbl.add_theme_color_override("font_color", UITheme.AMBER)
	if UITheme.bold_font():
		_medal_toast_lbl.add_theme_font_override("font", UITheme.bold_font())
	_medal_toast_panel.add_child(_medal_toast_lbl)

	_bounty_toast_panel = PanelContainer.new()
	_bounty_toast_panel.name = "BountyToastPanel"
	_bounty_toast_panel.visible = false
	_bounty_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_bounty_toast_panel.offset_left = -240
	_bounty_toast_panel.offset_right = 240
	_bounty_toast_panel.offset_top = 84
	_bounty_toast_panel.offset_bottom = 114
	_bounty_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bt_sb: StyleBoxFlat = UITheme.make_panel(Color(0.05, 0.14, 0.10, 0.94), UITheme.GREEN, 6, 2)
	bt_sb.content_margin_top = 5
	bt_sb.content_margin_bottom = 5
	bt_sb.content_margin_left = 12
	bt_sb.content_margin_right = 12
	_bounty_toast_panel.add_theme_stylebox_override("panel", bt_sb)
	root.add_child(_bounty_toast_panel)

	_bounty_toast_lbl = Label.new()
	_bounty_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bounty_toast_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_bounty_toast_lbl.add_theme_font_size_override("font_size", 12)
	_bounty_toast_lbl.add_theme_color_override("font_color", Color("#86EFAC"))
	if UITheme.bold_font():
		_bounty_toast_lbl.add_theme_font_override("font", UITheme.bold_font())
	_bounty_toast_panel.add_child(_bounty_toast_lbl)

	var radio_hb := HBoxContainer.new()
	radio_hb.add_theme_constant_override("separation", 8)
	radio_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radio_panel.add_child(radio_hb)

	_radio_portrait_frame = PanelContainer.new()
	_radio_portrait_frame.custom_minimum_size = Vector2(36, 36)
	_radio_portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_radio_portrait_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rpf_sb := StyleBoxFlat.new()
	rpf_sb.bg_color = Color("#0B111A")
	rpf_sb.border_color = UITheme.AMBER
	rpf_sb.set_border_width_all(1)
	rpf_sb.set_corner_radius_all(4)
	rpf_sb.set_content_margin_all(1)
	_radio_portrait_frame.add_theme_stylebox_override("panel", rpf_sb)
	radio_hb.add_child(_radio_portrait_frame)

	_radio_portrait = TextureRect.new()
	_radio_portrait.custom_minimum_size = Vector2(32, 32)
	_radio_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_radio_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_radio_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radio_portrait_frame.add_child(_radio_portrait)

	var radio_txt_vb := VBoxContainer.new()
	radio_txt_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	radio_txt_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	radio_txt_vb.add_theme_constant_override("separation", 1)
	radio_txt_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	radio_hb.add_child(radio_txt_vb)

	_radio_speaker_lbl = Label.new()
	_radio_speaker_lbl.add_theme_font_size_override("font_size", 11)
	_radio_speaker_lbl.add_theme_color_override("font_color", UITheme.AMBER)
	if UITheme.bold_font():
		_radio_speaker_lbl.add_theme_font_override("font", UITheme.bold_font())
	radio_txt_vb.add_child(_radio_speaker_lbl)

	_radio_msg_lbl = Label.new()
	_radio_msg_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_radio_msg_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_radio_msg_lbl.add_theme_font_size_override("font_size", 11)
	_radio_msg_lbl.add_theme_color_override("font_color", UITheme.TEXT)
	radio_txt_vb.add_child(_radio_msg_lbl)

	# Edge-of-screen Directional Arrows Overlay (Supply Drops & Safehouse)
	_nav_overlay = Control.new()
	_nav_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_nav_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nav_overlay.draw.connect(_draw_nav_arrows)
	root.add_child(_nav_overlay)

	# End Run Overlay (Victory / Game Over)
	end_overlay = PanelContainer.new()
	end_overlay.visible = false
	end_overlay.custom_minimum_size = Vector2(600, 368)
	end_overlay.set_anchors_preset(Control.PRESET_CENTER)
	end_overlay.grow_horizontal = Control.GROW_DIRECTION_BOTH
	end_overlay.offset_left = -300
	end_overlay.offset_right = 300
	end_overlay.offset_top = -184
	end_overlay.offset_bottom = 184
	end_overlay.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.PANEL_BG, UITheme.AMBER, 6, 2))
	root.add_child(end_overlay)

	var end_vb := VBoxContainer.new()
	end_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	end_vb.add_theme_constant_override("separation", 8)
	end_overlay.add_child(end_vb)

	end_seed_lbl = Label.new()
	end_seed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_seed_lbl.add_theme_font_size_override("font_size", 11)
	end_seed_lbl.add_theme_color_override("font_color", UITheme.AMBER)
	if UITheme.bold_font():
		end_seed_lbl.add_theme_font_override("font", UITheme.bold_font())
	end_vb.add_child(end_seed_lbl)

	end_title_lbl = Label.new()
	end_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_title_lbl.add_theme_font_size_override("font_size", 26)
	if UITheme.bold_font():
		end_title_lbl.add_theme_font_override("font", UITheme.bold_font())
	end_vb.add_child(end_title_lbl)

	end_headline_lbl = Label.new()
	end_headline_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_headline_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	end_headline_lbl.add_theme_font_size_override("font_size", 13)
	end_headline_lbl.add_theme_color_override("font_color", UITheme.CRIMSON)
	if UITheme.bold_font():
		end_headline_lbl.add_theme_font_override("font", UITheme.bold_font())
	end_vb.add_child(end_headline_lbl)

	end_stats_lbl = Label.new()
	end_stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_stats_lbl.add_theme_font_size_override("font_size", 13)
	end_stats_lbl.add_theme_color_override("font_color", UITheme.TEXT)
	end_vb.add_child(end_stats_lbl)

	second_wind_btn = Button.new()
	second_wind_btn.custom_minimum_size = Vector2(320, 40)
	second_wind_btn.visible = false
	UITheme.style_button(second_wind_btn, Color("#1E293B"), UITheme.AMBER, UITheme.AMBER)
	second_wind_btn.pressed.connect(func(): emit_signal("second_wind_pressed"))
	end_vb.add_child(second_wind_btn)

	var end_hb := HBoxContainer.new()
	end_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	end_hb.add_theme_constant_override("separation", 6)
	end_vb.add_child(end_hb)

	retry_btn = Button.new()
	retry_btn.custom_minimum_size = Vector2(146, 42)
	retry_btn.add_theme_font_size_override("font_size", 11)
	UITheme.style_button(retry_btn, UITheme.GREEN, Color("#15803D"), Color("#052E16"))
	retry_btn.pressed.connect(func(): emit_signal("retry_pressed"))
	end_hb.add_child(retry_btn)

	lobby_btn = Button.new()
	lobby_btn.custom_minimum_size = Vector2(130, 42)
	lobby_btn.add_theme_font_size_override("font_size", 11)
	UITheme.style_button(lobby_btn, UITheme.CARD_BG, UITheme.BORDER, UITheme.TEXT)
	lobby_btn.pressed.connect(func(): emit_signal("return_lobby_pressed"))
	end_hb.add_child(lobby_btn)

	copy_card_btn = Button.new()
	copy_card_btn.name = "CopyRunCardButton"
	copy_card_btn.custom_minimum_size = Vector2(124, 42)
	copy_card_btn.add_theme_font_size_override("font_size", 11)
	UITheme.style_button(copy_card_btn, Color("#122336"), UITheme.CYAN, UITheme.CYAN)
	copy_card_btn.pressed.connect(_copy_run_card)
	end_hb.add_child(copy_card_btn)

	save_card_png_btn = Button.new()
	save_card_png_btn.name = "SaveRunCardPngButton"
	save_card_png_btn.custom_minimum_size = Vector2(124, 42)
	save_card_png_btn.add_theme_font_size_override("font_size", 11)
	UITheme.style_button(save_card_png_btn, Color("#24152E"), Color("#C084FC"), Color("#F3E8FF"))
	save_card_png_btn.pressed.connect(_export_run_card_png)
	end_hb.add_child(save_card_png_btn)

	for end_btn: Button in [retry_btn, lobby_btn, copy_card_btn, save_card_png_btn]:
		for st: String in ["normal", "hover", "pressed", "disabled"]:
			var e_sb: StyleBoxFlat = end_btn.get_theme_stylebox(st) as StyleBoxFlat
			if e_sb:
				e_sb.content_margin_left = 8
				e_sb.content_margin_right = 8

	endless_btn = Button.new()
	endless_btn.custom_minimum_size = Vector2(210, 44)
	endless_btn.visible = false
	UITheme.style_button(endless_btn, Color("#2A1A16"), UITheme.CRIMSON, UITheme.TEXT)
	endless_btn.pressed.connect(func(): emit_signal("endless_mode_requested"))
	end_vb.add_child(endless_btn)

	# Pause Menu Overlay
	pause_overlay = PanelContainer.new()
	pause_overlay.visible = false
	pause_overlay.custom_minimum_size = Vector2(396, 448)
	pause_overlay.set_anchors_preset(Control.PRESET_CENTER)
	pause_overlay.grow_vertical = Control.GROW_DIRECTION_BOTH
	pause_overlay.offset_left = -198
	pause_overlay.offset_right = 198
	pause_overlay.offset_top = -224
	pause_overlay.offset_bottom = 224
	pause_overlay.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.PANEL_BG, UITheme.AMBER, 6, 2))
	root.add_child(pause_overlay)

	var pause_vb := VBoxContainer.new()
	pause_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	pause_vb.add_theme_constant_override("separation", 6)
	pause_overlay.add_child(pause_vb)

	pause_title_lbl = Label.new()
	pause_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_title_lbl.add_theme_font_size_override("font_size", 24)
	pause_title_lbl.add_theme_color_override("font_color", UITheme.AMBER)
	if UITheme.bold_font():
		pause_title_lbl.add_theme_font_override("font", UITheme.bold_font())
	pause_vb.add_child(pause_title_lbl)

	pause_subtitle_lbl = Label.new()
	pause_subtitle_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_subtitle_lbl.add_theme_font_size_override("font_size", 12)
	pause_subtitle_lbl.add_theme_color_override("font_color", UITheme.MUTED)
	pause_vb.add_child(pause_subtitle_lbl)

	pause_controls_lbl = Label.new()
	pause_controls_lbl.name = "PauseControlsLabel"
	pause_controls_lbl.custom_minimum_size = Vector2(348, 0)
	pause_controls_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_controls_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pause_controls_lbl.add_theme_font_size_override("font_size", 10)
	pause_controls_lbl.add_theme_color_override("font_color", Color("#CBD5E1"))
	pause_vb.add_child(pause_controls_lbl)

	# Portal-compliant BGM & SFX volume controls
	var vol_box := VBoxContainer.new()
	vol_box.add_theme_constant_override("separation", 4)
	pause_vb.add_child(vol_box)

	var bgm_row := HBoxContainer.new()
	bgm_row.add_theme_constant_override("separation", 8)
	vol_box.add_child(bgm_row)
	pause_bgm_lbl = Label.new()
	pause_bgm_lbl.custom_minimum_size = Vector2(96, 18)
	UITheme.apply_label(pause_bgm_lbl, true, 11, UITheme.CYAN)
	bgm_row.add_child(pause_bgm_lbl)
	pause_bgm_slider = HSlider.new()
	pause_bgm_slider.min_value = 0.0
	pause_bgm_slider.max_value = 1.0
	pause_bgm_slider.step = 0.05
	pause_bgm_slider.value = SoundFX.bgm_volume
	pause_bgm_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pause_bgm_slider.value_changed.connect(func(v: float):
		SoundFX.set_bgm_volume(v)
		_refresh_volume_labels()
	)
	pause_bgm_slider.drag_ended.connect(func(_changed: bool): GameData.save_game())
	bgm_row.add_child(pause_bgm_slider)

	var sfx_row := HBoxContainer.new()
	sfx_row.add_theme_constant_override("separation", 8)
	vol_box.add_child(sfx_row)
	pause_sfx_lbl = Label.new()
	pause_sfx_lbl.custom_minimum_size = Vector2(96, 18)
	UITheme.apply_label(pause_sfx_lbl, true, 11, UITheme.AMBER)
	sfx_row.add_child(pause_sfx_lbl)
	pause_sfx_slider = HSlider.new()
	pause_sfx_slider.min_value = 0.0
	pause_sfx_slider.max_value = 1.0
	pause_sfx_slider.step = 0.05
	pause_sfx_slider.value = SoundFX.sfx_volume
	pause_sfx_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pause_sfx_slider.value_changed.connect(func(v: float):
		SoundFX.set_sfx_volume(v)
		_refresh_volume_labels()
	)
	pause_sfx_slider.drag_ended.connect(func(_changed: bool):
		SoundFX.play("click", 0.04, -5.0)
		GameData.save_game()
	)
	sfx_row.add_child(pause_sfx_slider)

	var settings_row := HBoxContainer.new()
	settings_row.name = "PauseSettingsRow"
	settings_row.add_theme_constant_override("separation", 6)
	vol_box.add_child(settings_row)

	pause_shake_btn = Button.new()
	pause_shake_btn.name = "PauseShakeBtn"
	pause_shake_btn.custom_minimum_size = Vector2(0, 28)
	pause_shake_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pause_shake_btn.clip_text = true
	pause_shake_btn.add_theme_font_size_override("font_size", 9)
	pause_shake_btn.pressed.connect(func():
		GameData.set_screen_shake_enabled(not GameData.screen_shake_enabled)
		SoundFX.play("click", 0.04, -5.0)
		_refresh_volume_labels()
	)
	settings_row.add_child(pause_shake_btn)

	pause_dmg_btn = Button.new()
	pause_dmg_btn.name = "PauseDmgNumsBtn"
	pause_dmg_btn.custom_minimum_size = Vector2(0, 28)
	pause_dmg_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pause_dmg_btn.clip_text = true
	pause_dmg_btn.add_theme_font_size_override("font_size", 9)
	pause_dmg_btn.pressed.connect(func():
		GameData.set_damage_numbers_enabled(not GameData.damage_numbers_enabled)
		SoundFX.play("click", 0.04, -5.0)
		_refresh_volume_labels()
	)
	settings_row.add_child(pause_dmg_btn)

	pause_perf_btn = Button.new()
	pause_perf_btn.name = "PausePerfBtn"
	pause_perf_btn.custom_minimum_size = Vector2(0, 28)
	pause_perf_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pause_perf_btn.clip_text = true
	pause_perf_btn.add_theme_font_size_override("font_size", 9)
	pause_perf_btn.pressed.connect(func():
		var next_low_fx: bool = not (GameData.get("low_fx_mode") == true)
		if GameData.has_method("set_low_fx_mode"):
			GameData.call("set_low_fx_mode", next_low_fx)
		SoundFX.play("click", 0.04, -5.0)
		_refresh_volume_labels()
	)
	settings_row.add_child(pause_perf_btn)

	var perks_box := PanelContainer.new()
	perks_box.name = "PausePerksBox"
	perks_box.custom_minimum_size = Vector2(348, 56)
	var perks_sb := StyleBoxFlat.new()
	perks_sb.bg_color = Color("#0A111D")
	perks_sb.border_color = Color("#38BDF8", 0.75)
	perks_sb.set_border_width_all(2)
	perks_sb.set_corner_radius_all(6)
	perks_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.65)
	perks_sb.shadow_size = 6
	perks_sb.shadow_offset = Vector2(0, 2)
	perks_sb.content_margin_left = 10
	perks_sb.content_margin_right = 10
	perks_sb.content_margin_top = 7
	perks_sb.content_margin_bottom = 7
	perks_box.add_theme_stylebox_override("panel", perks_sb)
	pause_vb.add_child(perks_box)

	var perks_scroll := ScrollContainer.new()
	perks_scroll.custom_minimum_size = Vector2(324, 38)
	perks_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	perks_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	perks_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	perks_box.add_child(perks_scroll)

	pause_perks_lbl = Label.new()
	pause_perks_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pause_perks_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pause_perks_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_perks_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pause_perks_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pause_perks_lbl.add_theme_font_size_override("font_size", 11)
	pause_perks_lbl.add_theme_color_override("font_color", Color("#E0F2FE"))
	perks_scroll.add_child(pause_perks_lbl)

	pause_resume_btn = Button.new()
	pause_resume_btn.custom_minimum_size = Vector2(276, 38)
	pause_resume_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pause_resume_btn.add_theme_font_size_override("font_size", 13)
	UITheme.style_button(pause_resume_btn, UITheme.GREEN, Color("#15803D"), Color("#052E16"))
	pause_resume_btn.pressed.connect(func(): emit_signal("pause_pressed"))
	pause_vb.add_child(pause_resume_btn)

	pause_intel_btn = Button.new()
	pause_intel_btn.custom_minimum_size = Vector2(276, 38)
	pause_intel_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pause_intel_btn.add_theme_font_size_override("font_size", 13)
	UITheme.style_button(pause_intel_btn, UITheme.CARD_BG, UITheme.CYAN, UITheme.CYAN)
	pause_intel_btn.pressed.connect(func(): emit_signal("intel_log_requested"))
	pause_vb.add_child(pause_intel_btn)

	pause_restart_btn = Button.new()
	pause_restart_btn.custom_minimum_size = Vector2(276, 38)
	pause_restart_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pause_restart_btn.add_theme_font_size_override("font_size", 13)
	UITheme.style_button(pause_restart_btn, UITheme.CARD_BG, UITheme.BORDER, UITheme.TEXT)
	pause_restart_btn.pressed.connect(func(): emit_signal("retry_pressed"))
	pause_vb.add_child(pause_restart_btn)

	pause_lobby_btn = Button.new()
	pause_lobby_btn.custom_minimum_size = Vector2(276, 38)
	pause_lobby_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pause_lobby_btn.add_theme_font_size_override("font_size", 13)
	UITheme.style_button(pause_lobby_btn, Color("#1E293B"), UITheme.CRIMSON, UITheme.TEXT)
	pause_lobby_btn.pressed.connect(func(): emit_signal("return_lobby_pressed"))
	pause_vb.add_child(pause_lobby_btn)

	# Virtual Joystick Visual (Touch/Mouse Drag)
	joy_base = Control.new()
	joy_base.visible = false
	joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(joy_base)

	var outer := ColorRect.new()
	outer.size = Vector2(104, 104)
	outer.position = Vector2(-52, -52)
	outer.color = Color(1, 1, 1, 0.12)
	outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_base.add_child(outer)

	joy_knob = ColorRect.new()
	joy_knob.size = Vector2(40, 40)
	joy_knob.position = Vector2(-20, -20)
	joy_knob.color = Color(0.22, 0.74, 0.97, 0.6)
	joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_base.add_child(joy_knob)

	# Bottom-Right Tactical Minimap (toggleable with M; sits outside nav-arrow & loadout safe bounds)
	minimap_panel = PanelContainer.new()
	minimap_panel.name = "TacticalMinimapPanel"
	minimap_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	minimap_panel.offset_left = -164
	minimap_panel.offset_right = -14
	minimap_panel.offset_top = -114
	minimap_panel.offset_bottom = -14
	minimap_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mm_style := UITheme.make_panel(Color(0.03, 0.05, 0.08, 0.86), UITheme.BORDER, 5, 1)
	mm_style.content_margin_left = 5
	mm_style.content_margin_right = 5
	mm_style.content_margin_top = 4
	mm_style.content_margin_bottom = 4
	mm_style.shadow_size = 2
	minimap_panel.add_theme_stylebox_override("panel", mm_style)
	root.add_child(minimap_panel)

	var mm_vb := VBoxContainer.new()
	mm_vb.add_theme_constant_override("separation", 2)
	mm_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap_panel.add_child(mm_vb)

	minimap_title_lbl = Label.new()
	minimap_title_lbl.text = "RADAR [M]"
	minimap_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	minimap_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_label(minimap_title_lbl, true, 9, UITheme.CYAN)
	mm_vb.add_child(minimap_title_lbl)

	_minimap_canvas = Control.new()
	_minimap_canvas.name = "MinimapCanvas"
	_minimap_canvas.custom_minimum_size = Vector2(138, 74)
	_minimap_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_minimap_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_minimap_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap_canvas.draw.connect(_draw_minimap)
	mm_vb.add_child(_minimap_canvas)

	# Touch Action Controls (auto-shown on touchscreen input; hidden on desktop keyboard/mouse)
	_touch_controls_visible = DisplayServer.is_touchscreen_available()
	touch_action_bar = VBoxContainer.new()
	touch_action_bar.name = "TouchActionBar"
	touch_action_bar.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	touch_action_bar.offset_left = 14
	touch_action_bar.offset_right = 198
	touch_action_bar.offset_top = -104
	touch_action_bar.offset_bottom = -14
	touch_action_bar.add_theme_constant_override("separation", 6)
	touch_action_bar.visible = _touch_controls_visible
	if is_instance_valid(_controls_hint_panel) and _touch_controls_visible:
		_controls_hint_panel.visible = false
	root.add_child(touch_action_bar)

	var touch_row_top := HBoxContainer.new()
	touch_row_top.add_theme_constant_override("separation", 6)
	touch_action_bar.add_child(touch_row_top)

	touch_interact_btn = _make_touch_btn("ACT [F]", UITheme.GREEN)
	touch_interact_btn.button_down.connect(func():
		GameData.touch_interact_held = true
		emit_signal("touch_interact_pressed")
	)
	touch_interact_btn.button_up.connect(func(): GameData.touch_interact_held = false)
	touch_row_top.add_child(touch_interact_btn)

	touch_barricade_btn = _make_touch_btn("BAR [B]", UITheme.AMBER)
	touch_barricade_btn.button_down.connect(func(): GameData.touch_barricade_held = true)
	touch_barricade_btn.button_up.connect(func(): GameData.touch_barricade_held = false)
	touch_row_top.add_child(touch_barricade_btn)

	var touch_row_bot := HBoxContainer.new()
	touch_row_bot.add_theme_constant_override("separation", 6)
	touch_action_bar.add_child(touch_row_bot)

	touch_reload_btn = _make_touch_btn("RLD [R]", UITheme.CYAN)
	touch_reload_btn.pressed.connect(func(): emit_signal("touch_reload_pressed"))
	touch_row_bot.add_child(touch_reload_btn)

	touch_crouch_btn = _make_touch_btn("CRCH", UITheme.BORDER)
	touch_crouch_btn.pressed.connect(func(): emit_signal("touch_crouch_pressed"))
	touch_row_bot.add_child(touch_crouch_btn)

	touch_shove_btn = _make_touch_btn("SHV", UITheme.CRIMSON)
	touch_shove_btn.pressed.connect(func(): emit_signal("touch_shove_pressed"))
	touch_row_bot.add_child(touch_shove_btn)

	_refresh_static_labels()

func _refresh_static_labels() -> void:
	var is_gp: bool = _current_input_mode() == "gamepad"
	if is_instance_valid(controls_hint_lbl):
		if is_gp:
			controls_hint_lbl.text = GameData.t(
				"LS MOVE • RS AIM • RT FIRE • X ACT • B BARRICADE\nY RELOAD • LB SWAP • RB TOOL • L3 CROUCH • BACK MAP",
				"LS DI CHUYỂN • RS NGẮM • RT BẮN • X DÙNG • B CHẮN\nY NẠP ĐẠN • LB ĐỔI • RB NÉM • L3 NGỒI • BACK BẢN ĐỒ"
			)
		else:
			controls_hint_lbl.text = GameData.t(
				"WASD MOVE • CTRL/C CROUCH • F ACT • B BARRICADE • M MAP",
				"WASD ĐI • CTRL/C NGỒI • F DÙNG • B ĐÓNG VÁN • M BẢN ĐỒ"
			)
	if is_instance_valid(noise_label):
		noise_label.text = GameData.t("NOISE", "TIẾNG")
	if is_instance_valid(stamina_lbl):
		stamina_lbl.text = GameData.t("STAMINA", "THỂ LỰC")
	mute_btn.text = GameData.t("MUTED", "TẮT ÂM") if SoundFX.is_muted else GameData.t("SFX ON", "ÂM BẬT")
	if is_gp:
		aim_btn.text = GameData.t("AIM: STICK", "NGẮM: CẦN")
		aim_btn.tooltip_text = GameData.t("Aim mode: Right Stick", "Chế độ ngắm: Cần phải")
	else:
		aim_btn.text = GameData.t("AIM: MOUSE", "NGẮM: CHUỘT") if aim_mouse_mode else GameData.t("AIM: AUTO", "NGẮM: TỰ ĐỘNG")
		aim_btn.tooltip_text = GameData.t("Aim mode: Mouse", "Chế độ ngắm: Chuột") if aim_mouse_mode else GameData.t("Aim mode: Auto", "Chế độ ngắm: Tự động")
	pause_btn.text = GameData.t("RESUME", "TIẾP TỤC") if get_tree().paused else GameData.t("PAUSE", "TẠM DỪNG")
	retry_btn.text = GameData.t("PLAY AGAIN", "CHƠI LẠI")
	lobby_btn.text = GameData.t("MAIN LOBBY", "VỀ SẢNH")
	if is_instance_valid(pause_title_lbl):
		pause_title_lbl.text = GameData.t("PAUSED", "TẠM DỪNG")
	if is_instance_valid(pause_subtitle_lbl):
		pause_subtitle_lbl.text = GameData.t("SURVIVOR RUN ON HOLD", "LƯỢT CHƠI ĐANG TẠM DỪNG")
	if is_instance_valid(pause_controls_lbl):
		if is_gp:
			pause_controls_lbl.text = GameData.t(
				"RS Aim • RT Fire • X Act • B Barricade • Y Reload • LB/RB Swap/Tool • Start/Back",
				"RS Ngắm • RT Bắn • X Dùng • B Chắn • Y Nạp • LB/RB Đổi/Ném • Start/Back"
			)
		else:
			pause_controls_lbl.text = GameData.t(
				"WASD Move • Mouse Aim • F Act • B Barricade • R Reload • E Tool • Q Heal • M Map",
				"WASD Đi • Chuột Ngắm • F Dùng • B Chắn • R Nạp • E Ném • Q Hồi • M Bản đồ"
			)
	if is_instance_valid(pause_resume_btn):
		pause_resume_btn.text = GameData.t("RESUME", "TIẾP TỤC")
	if is_instance_valid(pause_intel_btn):
		var unlocked_n: int = GameData.unlocked_intel_logs.size()
		var total_n: int = GameData.INTEL_LOGS.size()
		var medals_n: int = GameData.unlocked_medals.size()
		var medals_total: int = GameData.FIELD_MEDALS.size()
		pause_intel_btn.text = GameData.t("CODEX & MEDALS (%d/%d)", "HỒ SƠ & HUY CHƯƠNG (%d/%d)") % [unlocked_n + medals_n, total_n + medals_total]
	if is_instance_valid(pause_perks_lbl):
		if GameData.active_perks.is_empty():
			pause_perks_lbl.text = GameData.t("SYNERGY PERKS: None active yet", "KỸ NĂNG CỘNG HƯỞNG: Chưa có")
			pause_perks_lbl.add_theme_color_override("font_color", UITheme.MUTED)
		else:
			var perk_names: Array[String] = []
			for pid in GameData.active_perks:
				var pdata: Dictionary = GameData.get_perk_data(str(pid))
				if not pdata.is_empty():
					perk_names.append(GameData.t(str(pdata["name_en"]), str(pdata["name_vi"])))
			pause_perks_lbl.text = GameData.t("PERKS (%d): %s", "CỘNG HƯỞNG (%d): %s") % [perk_names.size(), ", ".join(perk_names)]
			pause_perks_lbl.add_theme_color_override("font_color", Color("#E0F2FE"))
	if is_instance_valid(pause_restart_btn):
		pause_restart_btn.text = GameData.t("RESTART RUN", "CHƠI LẠI")
	if is_instance_valid(pause_lobby_btn):
		pause_lobby_btn.text = GameData.t("MAIN LOBBY", "VỀ SẢNH")
	if is_instance_valid(touch_interact_btn):
		touch_interact_btn.text = GameData.t("ACT [F]", "DÙNG")
	if is_instance_valid(touch_barricade_btn):
		touch_barricade_btn.text = GameData.t("BAR [B]", "CHẮN")
	if is_instance_valid(touch_reload_btn):
		touch_reload_btn.text = GameData.t("RLD [R]", "NẠP")
	if is_instance_valid(touch_crouch_btn):
		touch_crouch_btn.text = GameData.t("CRCH", "NGỒI")
	if is_instance_valid(touch_shove_btn):
		touch_shove_btn.text = GameData.t("SHV", "ĐẨY")
	_refresh_minimap_title()
	_refresh_volume_labels()
	update_survival_resources()

func _refresh_volume_labels() -> void:
	if is_instance_valid(pause_bgm_lbl):
		pause_bgm_lbl.text = GameData.t("BGM  %d%%", "NHẠC  %d%%") % int(round(SoundFX.bgm_volume * 100.0))
	if is_instance_valid(pause_sfx_lbl):
		pause_sfx_lbl.text = GameData.t("SFX  %d%%", "ÂM  %d%%") % int(round(SoundFX.sfx_volume * 100.0))
	if is_instance_valid(pause_bgm_slider) and not is_equal_approx(pause_bgm_slider.value, SoundFX.bgm_volume):
		pause_bgm_slider.set_value_no_signal(SoundFX.bgm_volume)
	if is_instance_valid(pause_sfx_slider) and not is_equal_approx(pause_sfx_slider.value, SoundFX.sfx_volume):
		pause_sfx_slider.set_value_no_signal(SoundFX.sfx_volume)
	if is_instance_valid(pause_shake_btn):
		pause_shake_btn.text = GameData.t(
			"SHAKE: %s" % ("ON" if GameData.screen_shake_enabled else "OFF"),
			"RUNG: %s" % ("BẬT" if GameData.screen_shake_enabled else "TẮT")
		)
		UITheme.style_button(
			pause_shake_btn,
			Color("#0E293B") if GameData.screen_shake_enabled else UITheme.CARD_BG,
			UITheme.CYAN if GameData.screen_shake_enabled else UITheme.BORDER,
			UITheme.CYAN if GameData.screen_shake_enabled else UITheme.MUTED
		)
		_style_header_button(pause_shake_btn)
	if is_instance_valid(pause_dmg_btn):
		pause_dmg_btn.text = GameData.t(
			"DMG NUMS: %s" % ("ON" if GameData.damage_numbers_enabled else "OFF"),
			"SỐ ST: %s" % ("BẬT" if GameData.damage_numbers_enabled else "TẮT")
		)
		UITheme.style_button(
			pause_dmg_btn,
			Color("#0E293B") if GameData.damage_numbers_enabled else UITheme.CARD_BG,
			UITheme.CYAN if GameData.damage_numbers_enabled else UITheme.BORDER,
			UITheme.CYAN if GameData.damage_numbers_enabled else UITheme.MUTED
		)
		_style_header_button(pause_dmg_btn)
	if is_instance_valid(pause_perf_btn):
		var low_fx: bool = GameData.get("low_fx_mode") == true
		pause_perf_btn.text = GameData.t(
			"FX: FAST" if low_fx else "FX: FULL",
			"H.ỨNG: NHẸ" if low_fx else "H.ỨNG: ĐẦY"
		)
		UITheme.style_button(
			pause_perf_btn,
			Color("#261A0A") if low_fx else Color("#0E293B"),
			UITheme.AMBER if low_fx else UITheme.CYAN,
			UITheme.AMBER if low_fx else UITheme.CYAN
		)
		_style_header_button(pause_perf_btn)

func _style_header_button(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style := button.get_theme_stylebox(state) as StyleBoxFlat
		if style:
			style.content_margin_left = 4
			style.content_margin_right = 4
			style.content_margin_top = 3
			style.content_margin_bottom = 3

func _position_header_button(button: Button, width: float, right_offset: float) -> void:
	button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	button.offset_left = -(right_offset + width)
	button.offset_right = -right_offset
	button.offset_top = 10
	button.offset_bottom = 46

func _sync_vignette_visibility() -> void:
	if is_instance_valid(_vignette_rect):
		_vignette_rect.visible = (_vig_hp > 0.005 or _vig_fever > 0.005 or _vig_panic > 0.005 or _vig_cryo > 0.005)

func update_hp(cur: float, max_hp: float) -> void:
	hp_bar.max_value = max_hp
	hp_bar.value = cur
	hp_lbl.text = "%d / %d HP" % [int(ceil(cur)), int(ceil(max_hp))]
	if _vignette_material:
		var hp_ratio := cur / maxf(1.0, max_hp)
		_vig_hp = clampf((0.40 - hp_ratio) / 0.30, 0.0, 1.0) * 0.78
		_vignette_material.set_shader_parameter("hp_intensity", _vig_hp)
		_sync_vignette_visibility()

func update_fever(fever_level: float) -> void:
	if _vignette_material:
		_vig_fever = clampf((fever_level - 35.0) / 65.0, 0.0, 1.0) * 0.68
		_vignette_material.set_shader_parameter("fever_intensity", _vig_fever)
		_sync_vignette_visibility()

func update_panic(level: float, pulse: float) -> void:
	if _vignette_material:
		_vig_panic = clampf((level - 0.25) / 0.75, 0.0, 1.0) * 0.62
		_vignette_material.set_shader_parameter("panic_intensity", _vig_panic)
		_vignette_material.set_shader_parameter("heartbeat_pulse", clampf(pulse, 0.0, 1.0))
		_sync_vignette_visibility()

func update_cryo_chill(intensity: float) -> void:
	var clamped := clampf(intensity, 0.0, 1.0)
	_cryo_chill_active = clamped > 0.01
	if _vignette_material:
		_vig_cryo = clamped * 0.72
		_vignette_material.set_shader_parameter("cryo_intensity", _vig_cryo)
		_sync_vignette_visibility()
	_refresh_status_debuff_label()

func _refresh_status_debuff_label() -> void:
	if not is_instance_valid(bleeding_lbl):
		return
	var has_fever: bool = GameData.fever_level > 0.0
	var show_debuff: bool = _last_bleeding or has_fever or _cryo_chill_active
	bleeding_lbl.visible = show_debuff
	if is_instance_valid(status_debuff_pill):
		status_debuff_pill.visible = show_debuff
	if not show_debuff:
		bleeding_lbl.text = ""
		bleeding_lbl.add_theme_color_override("font_color", UITheme.CRIMSON)
		return
	var heal_k: String = _prompt_key("heal", "Q")
	var parts: Array[String] = []
	if _last_bleeding:
		parts.append(GameData.t("[!] BLEED [%s]" % heal_k, "[!] CHẢY MÁU [%s]" % heal_k))
	if has_fever:
		parts.append(GameData.t("FEVER %d%% [H:%d]", "SỐT %d%% [H:%d]") % [int(GameData.fever_level), GameData.antibiotics_count])
	if _cryo_chill_active:
		parts.append(GameData.t("CHILLED (-26% SPD)", "LẠNH CÓNG (-26% TỐC)"))
	var accent_col: Color = UITheme.CRIMSON if (_last_bleeding or has_fever) else Color("#38BDF8")
	bleeding_lbl.add_theme_color_override("font_color", accent_col)
	if is_instance_valid(status_debuff_pill):
		var pill_sb: StyleBoxFlat = status_debuff_pill.get_theme_stylebox("panel") as StyleBoxFlat
		if pill_sb:
			pill_sb.border_color = accent_col
	if parts.size() == 1 and _last_bleeding:
		bleeding_lbl.text = GameData.t("[!] BLEEDING • %s: BANDAGE" % heal_k, "[!] CHẢY MÁU • %s: BĂNG GẠC" % heal_k)
	elif parts.size() == 1 and has_fever:
		bleeding_lbl.text = GameData.t("[!] FEVER %d%% • H: ANTIBIOTICS (%d)", "[!] SỐT %d%% • H: KHÁNG SINH (%d)") % [int(GameData.fever_level), GameData.antibiotics_count]
	elif parts.size() == 1 and _cryo_chill_active:
		bleeding_lbl.text = GameData.t("[*] CHILLED (-26% SPD)", "[*] LẠNH CÓNG (-26% TỐC)")
	else:
		bleeding_lbl.text = "\n".join(parts)

func update_aim_mode(mouse_aim: bool) -> void:
	aim_mouse_mode = mouse_aim
	_refresh_static_labels()

func update_xp(cur: float, req: float, lv: int) -> void:
	pass

func update_wave(wave_num: int, time_left: float) -> void:
	_last_clock_key = ""
	wave_lbl.text = GameData.t("WAVE %d / %d", "ĐỢT %d / %d") % [wave_num, GameData.MAX_WAVES]
	if is_instance_valid(phase_lbl):
		phase_lbl.text = GameData.t("NIGHT %d", "ĐÊM %d") % wave_num
	timer_lbl.text = "%ds" % int(ceil(maxf(0.0, time_left)))
	timer_lbl.add_theme_color_override("font_color", UITheme.TEXT)

func _refresh_fps_counter(force: bool = false) -> void:
	if not is_instance_valid(fps_lbl):
		return
	var show_fps: bool = GameData.get("show_fps_counter") == true
	fps_lbl.visible = show_fps
	if not show_fps:
		return
	var fps_val: int = int(Engine.get_frames_per_second())
	var light_count: int = 0
	var arena_node: Node = get_tree().current_scene if get_tree() else null
	if is_instance_valid(arena_node) and arena_node.has_method("get_active_point_light_count"):
		light_count = int(arena_node.call("get_active_point_light_count"))
	elif is_instance_valid(get_parent()) and get_parent().has_method("get_active_point_light_count"):
		light_count = int(get_parent().call("get_active_point_light_count"))
	var fps_text: String = "FPS: %d | L: %d" % [fps_val, light_count]
	if force or fps_lbl.text != fps_text:
		fps_lbl.text = fps_text

func _process(delta: float) -> void:
	if not _controls_hint_hidden and is_instance_valid(_controls_hint_panel):
		var player: CharacterBody2D = get_tree().get_first_node_in_group("player") as CharacterBody2D
		if is_instance_valid(player) and player.velocity.length() > 10.0:
			_controls_hint_move_t += delta
			if _controls_hint_move_t >= 12.0:
				_fade_controls_hint()
	if is_instance_valid(fps_lbl):
		var show_fps: bool = GameData.get("show_fps_counter") == true
		if show_fps:
			_fps_refresh_timer += delta
			if not fps_lbl.visible or _fps_refresh_timer >= 0.25:
				_fps_refresh_timer = 0.0
				_refresh_fps_counter()
		elif fps_lbl.visible:
			fps_lbl.visible = false

func _fade_controls_hint() -> void:
	if _controls_hint_hidden:
		return
	_controls_hint_hidden = true
	if is_instance_valid(_controls_hint_panel) and _controls_hint_panel.visible:
		var tw := _controls_hint_panel.create_tween()
		tw.tween_property(_controls_hint_panel, "modulate:a", 0.0, 0.45)
		tw.tween_callback(func():
			if is_instance_valid(_controls_hint_panel):
				_controls_hint_panel.visible = false
		)

func update_phase(phase: String, wave_num: int, time_left: float) -> void:
	_last_clock_key = ""
	if (phase != "scavenge" or wave_num > 1) and not _controls_hint_hidden:
		_fade_controls_hint()
	if GameData.endless_mode:
		wave_lbl.text = GameData.t("ENDLESS — WAVE %d", "VÔ TẬN — ĐỢT %d") % wave_num
		phase_lbl.text = GameData.t("ENDLESS — HORDE", "VÔ TẬN — BẦY ZOMBIE")
	match phase:
		"scavenge":
			wave_lbl.text = GameData.t("NIGHT %d — SCAVENGE", "ĐÊM %d — LỤC SOÁT") % wave_num
			phase_lbl.text = GameData.t("NIGHT %d • SCAVENGE", "ĐÊM %d • LỤC SOÁT") % wave_num
			timer_lbl.text = GameData.t("SCAVENGE • %ds", "LỤC SOÁT • %ds") % int(ceil(maxf(0.0, time_left)))
			timer_lbl.add_theme_color_override("font_color", UITheme.CYAN)
		"horde":
			wave_lbl.text = GameData.t("NIGHT %d — HORDE NIGHT", "ĐÊM %d — BẦY TRÀN TỚI") % wave_num
			phase_lbl.text = GameData.t("NIGHT %d • HORDE", "ĐÊM %d • BẦY ĐÀN") % wave_num
			timer_lbl.text = GameData.t("HORDE • %ds", "BẦY ZOMBIE • %ds") % int(ceil(maxf(0.0, time_left)))
			timer_lbl.add_theme_color_override("font_color", UITheme.CRIMSON)
		"clear":
			wave_lbl.text = GameData.t("NIGHT %d — STRAGGLERS NEARBY", "ĐÊM %d — ZOMBIE CÒN SÓT") % wave_num
			phase_lbl.text = GameData.t("NIGHT %d • CLEAR", "ĐÊM %d • DỌN DẸP") % wave_num
			timer_lbl.text = GameData.t("SECURE AREA", "GIỮ AN TOÀN")
			timer_lbl.add_theme_color_override("font_color", UITheme.AMBER)

func update_clock(day: int, hour_float: float, is_night: bool, scavenge_secs: int = -1) -> void:
	var h: int = int(floorf(hour_float)) % 24
	var m: int = int(floorf((hour_float - floorf(hour_float)) * 60.0)) % 60
	if is_instance_valid(timer_lbl) and timer_lbl.visible:
		timer_lbl.visible = false
	if (not is_night) and (not GameData.endless_mode) and is_instance_valid(night_cond_lbl) and night_cond_lbl.visible:
		night_cond_lbl.visible = false
	var show_scav_secs: int = scavenge_secs if (not is_night and not GameData.endless_mode and scavenge_secs >= 0) else -1
	var clock_key: String = "%s|%d|%d|%02d:%02d|%d|%s|%d" % [
		GameData.locale,
		1 if GameData.endless_mode else 0,
		GameData.current_wave if GameData.endless_mode else day,
		h,
		m,
		1 if is_night else 0,
		_last_night_cond,
		show_scav_secs
	]
	if clock_key == _last_clock_key:
		return
	_last_clock_key = clock_key
	if GameData.endless_mode:
		wave_lbl.text = GameData.t("ENDLESS — WAVE %d", "VÔ TẬN — ĐỢT %d") % GameData.current_wave
		wave_lbl.add_theme_color_override("font_color", UITheme.CRIMSON)
		return
	if is_night:
		wave_lbl.text = GameData.t("NIGHT %d • %02d:%02d — SURVIVE UNTIL 06:00", "ĐÊM %d • %02d:%02d — SỐNG TỚI 06:00") % [day, h, m]
		wave_lbl.add_theme_color_override("font_color", UITheme.CRIMSON)
	elif show_scav_secs >= 0:
		wave_lbl.text = GameData.t("DAY %d • %02d:%02d — SCAVENGE %ds", "NGÀY %d • %02d:%02d — LỤC SOÁT %ds") % [day, h, m, show_scav_secs]
		wave_lbl.add_theme_color_override("font_color", UITheme.AMBER)
	else:
		wave_lbl.text = GameData.t("DAY %d • %02d:%02d — SCAVENGE", "NGÀY %d • %02d:%02d — LỤC SOÁT") % [day, h, m]
		wave_lbl.add_theme_color_override("font_color", UITheme.AMBER)

func update_night_condition(cond_id: String) -> void:
	_last_night_cond = cond_id
	if not is_instance_valid(night_cond_lbl):
		return
	if cond_id.is_empty() or cond_id == "clear_storm":
		night_cond_lbl.visible = false
		night_cond_lbl.text = ""
		return
	var fallback_conds: Dictionary = {
		"blood_moon": {"name_en": "BLOOD MOON", "name_vi": "TRĂNG MÁU", "color": "#EF4444"},
		"acid_rain": {"name_en": "ACID RAIN", "name_vi": "MƯA AXIT", "color": "#84CC16"},
		"dense_fog": {"name_en": "CRYO FOG", "name_vi": "SƯƠNG MÙ ĐẶC", "color": "#94A3B8"},
		"emp_storm": {"name_en": "ION STORM", "name_vi": "BÃO ION", "color": "#A855F7"},
		"ash_squall": {"name_en": "ASH SQUALL", "name_vi": "BÃO TRO TÀN", "color": "#F97316"}
	}
	var cdata: Dictionary = {}
	if GameData.has_method("get_night_condition_data"):
		var res: Variant = GameData.call("get_night_condition_data", cond_id)
		if res is Dictionary:
			cdata = res as Dictionary
	if cdata.is_empty() and fallback_conds.has(cond_id):
		cdata = fallback_conds[cond_id] as Dictionary
	if cdata.is_empty():
		night_cond_lbl.visible = false
		night_cond_lbl.text = ""
		return
	var name_en: String = str(cdata.get("name_en", cond_id.to_upper()))
	var name_vi: String = str(cdata.get("name_vi", name_en))
	var accent_hex: String = str(cdata.get("color", "#38BDF8"))
	night_cond_lbl.text = "[%s]" % GameData.t(name_en, name_vi)
	night_cond_lbl.add_theme_color_override("font_color", Color(accent_hex))
	night_cond_lbl.visible = true

func update_wave_overtime(wave_num: int) -> void:
	_last_clock_key = ""
	wave_lbl.text = GameData.t("WAVE %d — OVERTIME", "ĐỢT %d — BÙ GIỜ") % wave_num
	phase_lbl.text = GameData.t("NIGHT %d • OVERTIME", "ĐÊM %d • BÙ GIỜ") % wave_num
	timer_lbl.text = GameData.t("DEFEAT THE BOSS!", "HẠ GỤC TRÙM!")
	timer_lbl.add_theme_color_override("font_color", UITheme.CRIMSON)

func _sync_top_center_stack() -> void:
	var ob_vis: bool = is_instance_valid(onboarding_panel) and onboarding_panel.visible
	var ob_bottom: float = onboarding_panel.offset_bottom if ob_vis else 0.0
	if is_instance_valid(boss_panel):
		var boss_top: float = (ob_bottom + 6.0) if ob_vis else 48.0
		boss_panel.offset_top = boss_top
		boss_panel.offset_bottom = boss_top + 34.0
	if is_instance_valid(_event_banner_panel):
		var ev_top: float = 48.0
		if ob_vis:
			ev_top = maxf(ev_top, ob_bottom + 6.0)
		if is_instance_valid(boss_panel) and boss_panel.visible:
			ev_top = maxf(ev_top, boss_panel.offset_bottom + 6.0)
		_event_banner_panel.offset_top = ev_top
		_event_banner_panel.offset_bottom = ev_top + 30.0

func update_boss_bar(active: bool, cur: float, max_hp: float, boss_kind: String = "") -> void:
	if not boss_panel:
		return
	boss_panel.visible = active
	_sync_top_center_stack()
	if active:
		boss_bar.max_value = max_hp
		boss_bar.value = cur
		var b_name := ""
		var accent := UITheme.CRIMSON
		match boss_kind:
			"cryo_boss":
				b_name = GameData.t("CRYO-STALKER", "CRYO-STALKER")
				accent = Color("#22D3EE")
			"juggernaut_boss":
				b_name = GameData.t("JUGGERNAUT", "JUGGERNAUT")
				accent = Color("#F97316")
			"alpha":
				b_name = GameData.t("ALPHA BRUTE", "TRÙM ALPHA")
				accent = UITheme.AMBER
			"boss":
				b_name = GameData.t("APEX BIO-TITAN", "BIO-TITAN TỐI THƯỢNG")
			_:
				b_name = GameData.t("ALPHA BRUTE", "TRÙM ALPHA") if GameData.current_wave == 1 else GameData.get_final_boss_name().to_upper()
				if GameData.current_wave > 1 and GameData.selected_district == "quarantine_lab":
					accent = Color("#22D3EE")
		boss_lbl.text = "%s  —  %d / %d" % [b_name, int(ceil(cur)), int(ceil(max_hp))]
		boss_lbl.add_theme_color_override("font_color", accent)
		var b_fill := boss_bar.get_theme_stylebox("fill") as StyleBoxFlat
		if b_fill:
			b_fill.bg_color = accent
		var b_sb := boss_panel.get_theme_stylebox("panel") as StyleBoxFlat
		if b_sb:
			b_sb.border_color = Color(accent.r, accent.g, accent.b, 0.85)

func show_radio_dispatch(speaker: String, message: String, accent: Color = UITheme.AMBER) -> void:
	if not is_instance_valid(_radio_panel):
		return
	if _radio_tween and _radio_tween.is_valid():
		_radio_tween.kill()
	if not SoundFX.is_radio_voice_playing():
		SoundFX.play("radio_squelch", 0.05, -7.0)
	_radio_panel.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.PANEL_BG, accent, 8, 1))
	if is_instance_valid(_radio_portrait) and is_instance_valid(_radio_portrait_frame):
		var ptex := UITheme.get_codec_portrait(speaker)
		_radio_portrait.texture = ptex
		_radio_portrait_frame.visible = ptex != null
		var frame_sb := _radio_portrait_frame.get_theme_stylebox("panel") as StyleBoxFlat
		if frame_sb:
			frame_sb.border_color = accent
	_radio_speaker_lbl.text = "[%s]" % speaker
	_radio_speaker_lbl.add_theme_color_override("font_color", accent)
	_radio_msg_lbl.text = message
	_radio_panel.modulate.a = 1.0
	_radio_panel.visible = true
	_radio_tween = create_tween()
	_radio_tween.tween_interval(5.5)
	_radio_tween.tween_property(_radio_panel, "modulate:a", 0.0, 0.8)
	_radio_tween.tween_callback(func():
		if is_instance_valid(_radio_panel):
			_radio_panel.visible = false
	)

func show_event_banner(message: String, accent: Color = UITheme.AMBER, duration: float = 3.8) -> void:
	if not is_instance_valid(_event_banner_panel):
		return
	if _event_banner_tween and _event_banner_tween.is_valid():
		_event_banner_tween.kill()
	var ev_sb: StyleBoxFlat = UITheme.make_panel(UITheme.PANEL_BG, accent, 8, 2)
	ev_sb.content_margin_top = 5
	ev_sb.content_margin_bottom = 5
	ev_sb.content_margin_left = 12
	ev_sb.content_margin_right = 12
	_event_banner_panel.add_theme_stylebox_override("panel", ev_sb)
	_event_banner_lbl.text = message
	_event_banner_lbl.add_theme_color_override("font_color", accent)
	_event_banner_panel.modulate.a = 1.0
	_event_banner_panel.visible = true
	_sync_top_center_stack()
	_event_banner_tween = create_tween()
	_event_banner_tween.tween_interval(maxf(0.5, duration))
	_event_banner_tween.tween_property(_event_banner_panel, "modulate:a", 0.0, 0.5)
	_event_banner_tween.tween_callback(func():
		if is_instance_valid(_event_banner_panel):
			_event_banner_panel.visible = false
		_sync_top_center_stack()
	)

func show_streak_callout(title: String, bonus_scrap: int = 0) -> void:
	if not is_instance_valid(_streak_panel):
		return
	if _streak_tween and _streak_tween.is_valid():
		_streak_tween.kill()
	var full_text := title
	if bonus_scrap > 0:
		full_text += GameData.t("  +%d SCRAP" % bonus_scrap, "  +%d PHẾ LIỆU" % bonus_scrap)
	_streak_lbl.text = full_text
	_streak_panel.modulate.a = 1.0
	_streak_panel.pivot_offset = Vector2(185.0, 14.0)
	_streak_panel.scale = Vector2(1.12, 1.12)
	_streak_panel.visible = true
	_streak_tween = create_tween()
	_streak_tween.tween_property(_streak_panel, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_streak_tween.tween_interval(1.5)
	_streak_tween.tween_property(_streak_panel, "modulate:a", 0.0, 0.35)
	_streak_tween.tween_callback(func():
		if is_instance_valid(_streak_panel):
			_streak_panel.visible = false
	)

func show_medal_toast(medal_title: String, reward_scrap: int) -> void:
	if not is_instance_valid(_medal_toast_panel) or not is_instance_valid(_medal_toast_lbl):
		return
	if _medal_toast_tween and _medal_toast_tween.is_valid():
		_medal_toast_tween.kill()
	SoundFX.play("powerup", 0.05, -4.0)
	_medal_toast_lbl.text = GameData.t(
		"[MEDAL] %s  (+%d META SCRAP)",
		"[HUY CHƯƠNG] %s  (+%d PHẾ TRẠI)"
	) % [medal_title, reward_scrap]
	var base_y: float = 84.0
	for stack_panel: PanelContainer in [onboarding_panel, boss_panel, _event_banner_panel, _streak_panel]:
		if is_instance_valid(stack_panel) and stack_panel.visible:
			base_y = maxf(base_y, stack_panel.offset_bottom + 6.0)
	if is_instance_valid(_bounty_toast_panel) and _bounty_toast_panel.visible:
		base_y = maxf(base_y, _bounty_toast_panel.offset_bottom + 6.0)
	_medal_toast_panel.modulate.a = 1.0
	_medal_toast_panel.offset_top = base_y - 14.0
	_medal_toast_panel.offset_bottom = base_y + 16.0
	_medal_toast_panel.visible = true
	_medal_toast_tween = create_tween()
	_medal_toast_tween.set_parallel(true)
	_medal_toast_tween.tween_property(_medal_toast_panel, "offset_top", base_y, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_medal_toast_tween.tween_property(_medal_toast_panel, "offset_bottom", base_y + 30.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_medal_toast_tween.set_parallel(false)
	_medal_toast_tween.tween_interval(2.8)
	_medal_toast_tween.tween_property(_medal_toast_panel, "modulate:a", 0.0, 0.35)
	_medal_toast_tween.tween_callback(func():
		if is_instance_valid(_medal_toast_panel):
			_medal_toast_panel.visible = false
	)

func update_bounty(bounty: Dictionary) -> void:
	_last_bounty = bounty.duplicate(true)
	if not is_instance_valid(bounty_panel) or not is_instance_valid(bounty_lbl):
		return
	if bounty.is_empty():
		bounty_panel.visible = false
		bounty_lbl.text = ""
		return
	var title_en: String = str(bounty.get("title_en", ""))
	var title_vi: String = str(bounty.get("title_vi", title_en))
	var title_txt: String = GameData.t(title_en, title_vi)
	var prog: int = int(bounty.get("progress", 0))
	var target: int = maxi(1, int(bounty.get("target", 1)))
	var done: bool = bool(bounty.get("completed", false))
	bounty_panel.visible = true
	var b_sb: StyleBoxFlat = bounty_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if done:
		bounty_lbl.text = GameData.t("[OK] BOUNTY: %s (%d/%d)", "[OK] NHIỆM VỤ: %s (%d/%d)") % [title_txt, mini(prog, target), target]
		bounty_lbl.add_theme_color_override("font_color", Color("#86EFAC"))
		if b_sb:
			b_sb.border_color = UITheme.GREEN
			b_sb.bg_color = Color(0.04, 0.14, 0.09, 0.90)
	else:
		bounty_lbl.text = GameData.t("BOUNTY: %s (%d/%d)", "NHIỆM VỤ: %s (%d/%d)") % [title_txt, prog, target]
		bounty_lbl.add_theme_color_override("font_color", Color("#E9D5FF"))
		if b_sb:
			b_sb.border_color = Color("#A855F7")
			b_sb.bg_color = Color(0.08, 0.05, 0.14, 0.90)

func show_bounty_completed_toast(title: String, reward_run: int, reward_meta: int) -> void:
	if not is_instance_valid(_bounty_toast_panel) or not is_instance_valid(_bounty_toast_lbl):
		return
	if _bounty_toast_tween and _bounty_toast_tween.is_valid():
		_bounty_toast_tween.kill()
	SoundFX.play("powerup", 0.08, -4.0)
	_bounty_toast_lbl.text = GameData.t(
		"[BOUNTY] %s  (+%d SCRAP, +%d META)",
		"[NHIỆM VỤ] %s  (+%d PHẾ, +%d PHẾ TRẠI)"
	) % [title, reward_run, reward_meta]
	var base_y: float = 84.0
	for stack_panel: PanelContainer in [onboarding_panel, boss_panel, _event_banner_panel, _streak_panel]:
		if is_instance_valid(stack_panel) and stack_panel.visible:
			base_y = maxf(base_y, stack_panel.offset_bottom + 6.0)
	if is_instance_valid(_medal_toast_panel) and _medal_toast_panel.visible:
		base_y = maxf(base_y, _medal_toast_panel.offset_bottom + 6.0)
	_bounty_toast_panel.modulate.a = 1.0
	_bounty_toast_panel.offset_top = base_y - 14.0
	_bounty_toast_panel.offset_bottom = base_y + 16.0
	_bounty_toast_panel.visible = true
	_bounty_toast_tween = create_tween()
	_bounty_toast_tween.set_parallel(true)
	_bounty_toast_tween.tween_property(_bounty_toast_panel, "offset_top", base_y, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_bounty_toast_tween.tween_property(_bounty_toast_panel, "offset_bottom", base_y + 30.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_bounty_toast_tween.set_parallel(false)
	_bounty_toast_tween.tween_interval(2.8)
	_bounty_toast_tween.tween_property(_bounty_toast_panel, "modulate:a", 0.0, 0.35)
	_bounty_toast_tween.tween_callback(func():
		if is_instance_valid(_bounty_toast_panel):
			_bounty_toast_panel.visible = false
	)

func update_dash(cd: float, max_cd: float, can_stomp: bool = false) -> void:
	var ratio: float = clampf(1.0 - cd / maxf(0.01, max_cd), 0.0, 1.0)
	if is_instance_valid(dash_bar):
		dash_bar.value = ratio
	var ready_now: bool = cd <= 0.01
	var cd_tenths: int = 0 if ready_now else int(round(cd * 10.0))
	var input_mode: String = _current_input_mode()
	var dash_key: String = "%s|%s|%d|%d|%d" % [GameData.locale, input_mode, 1 if ready_now else 0, 1 if can_stomp else 0, cd_tenths]
	if dash_key == _last_dash_key:
		if ready_now and can_stomp and is_instance_valid(dash_lbl):
			dash_lbl.modulate.a = 0.72 + 0.28 * absf(sin(float(Time.get_ticks_msec()) * 0.010))
		return
	_last_dash_key = dash_key
	var shove_key: String = "A" if input_mode == "gamepad" else "SPACE"
	if is_instance_valid(dash_lbl):
		if ready_now:
			if can_stomp:
				dash_lbl.text = GameData.t("[%s] STOMP" % shove_key, "[%s] GIẪM" % shove_key)
				dash_lbl.add_theme_color_override("font_color", UITheme.AMBER)
				dash_lbl.visible = true
				dash_lbl.modulate.a = 0.72 + 0.28 * absf(sin(float(Time.get_ticks_msec()) * 0.010))
			else:
				dash_lbl.text = GameData.t("[%s] SHOVE" % shove_key, "[%s] ĐẨY LÙI" % shove_key)
				dash_lbl.add_theme_color_override("font_color", UITheme.CYAN)
				dash_lbl.visible = false
				dash_lbl.modulate.a = 1.0
		else:
			dash_lbl.text = GameData.t("SHOVE: %.1fs", "ĐẨY: %.1fs") % cd
			dash_lbl.add_theme_color_override("font_color", UITheme.MUTED)
			dash_lbl.visible = false
			dash_lbl.modulate.a = 1.0
	if is_instance_valid(touch_shove_btn):
		touch_shove_btn.text = GameData.t("STM", "GIẪM") if (ready_now and can_stomp) else GameData.t("SHV", "ĐẨY")

func update_nav_markers(markers: Array[Dictionary]) -> void:
	var sig_parts: PackedStringArray = PackedStringArray()
	sig_parts.append("%s|%d|%d|%d|%d|%d" % [
		GameData.locale,
		1 if (is_instance_valid(rescue_panel) and rescue_panel.visible) else 0,
		1 if (is_instance_valid(bounty_panel) and bounty_panel.visible) else 0,
		1 if (is_instance_valid(onboarding_panel) and onboarding_panel.visible) else 0,
		1 if (is_instance_valid(boss_panel) and boss_panel.visible) else 0,
		1 if (is_instance_valid(minimap_panel) and minimap_panel.visible) else 0
	])
	for m: Dictionary in markers:
		var d_v: Variant = m.get("dir", Vector2.ZERO)
		var d: Vector2 = d_v as Vector2 if d_v is Vector2 else Vector2.ZERO
		var c_v: Variant = m.get("color", Color.WHITE)
		var c_rgba: int = (c_v as Color).to_rgba32() if c_v is Color else 0
		sig_parts.append("%d,%d,%d,%s,%d" % [
			int(round(d.x * 50.0)),
			int(round(d.y * 50.0)),
			int(m.get("dist_m", -1)),
			str(m.get("label", "")),
			c_rgba
		])
	var nav_sig: String = ";".join(sig_parts)
	if nav_sig == _last_nav_sig:
		return
	_last_nav_sig = nav_sig
	_nav_markers = markers
	if _nav_overlay:
		_nav_overlay.queue_redraw()

func _draw_nav_arrows() -> void:
	if not _nav_overlay or _nav_markers.is_empty():
		return
	var vp := _nav_overlay.get_viewport_rect().size
	var edge_positions := _get_nav_marker_positions(vp)
	for i in range(_nav_markers.size()):
		var m := _nav_markers[i]
		var dir: Vector2 = m["dir"]
		var col: Color = m["color"]
		var lbl_txt: String = str(m["label"])
		if m.has("dist_m"):
			lbl_txt = "%s %dm" % [lbl_txt, int(m["dist_m"])]
		var edge_pos: Vector2 = edge_positions[i]
		var perp := Vector2(-dir.y, dir.x)
		var pts := PackedVector2Array([
			edge_pos + dir * 12.0,
			edge_pos - dir * 6.0 + perp * 7.0,
			edge_pos - dir * 6.0 - perp * 7.0
		])
		_nav_overlay.draw_colored_polygon(pts, col)
		if UITheme.bold_font():
			var font := UITheme.bold_font()
			var txt_size := font.get_string_size(lbl_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
			var pill_w := clampf(txt_size.x + 14.0, 64.0, 168.0)
			var pill_h := 16.0
			var label_x := clampf(edge_pos.x - pill_w * 0.5, 18.0, vp.x - pill_w - 18.0)
			var label_y := edge_pos.y + (10.0 if edge_pos.y < vp.y - 126.0 else -26.0)
			var pill_rect := Rect2(Vector2(label_x, label_y), Vector2(pill_w, pill_h))
			_nav_overlay.draw_rect(pill_rect, Color(0.043, 0.063, 0.094, 0.85), true)
			_nav_overlay.draw_rect(pill_rect, Color(col.r, col.g, col.b, 0.65), false, 1.0)
			_nav_overlay.draw_string(font, Vector2(label_x, label_y + 12.0), lbl_txt, HORIZONTAL_ALIGNMENT_CENTER, pill_w, 10, col)

func _get_nav_marker_positions(viewport_size: Vector2) -> Array[Vector2]:
	var positions: Array[Vector2] = []
	var sides: Array[String] = []
	var margin_l := 44.0
	var margin_r := 44.0
	var margin_t := 96.0
	var margin_b := 120.0
	var center := viewport_size * 0.5
	var min_x := margin_l
	var max_x := viewport_size.x - margin_r
	var min_y := margin_t
	var max_y := viewport_size.y - margin_b
	for marker in _nav_markers:
		var raw_dir: Vector2 = marker["dir"]
		var dir := raw_dir.normalized() if raw_dir.length_squared() > 0.0001 else Vector2.RIGHT
		var tx := ((max_x - center.x) / dir.x) if dir.x > 0.0001 else (((min_x - center.x) / dir.x) if dir.x < -0.0001 else 1e9)
		var ty := ((max_y - center.y) / dir.y) if dir.y > 0.0001 else (((min_y - center.y) / dir.y) if dir.y < -0.0001 else 1e9)
		var t := minf(tx, ty)
		var edge_pos := center + dir * t
		edge_pos.x = clampf(edge_pos.x, min_x, max_x)
		edge_pos.y = clampf(edge_pos.y, min_y, max_y)
		# Keep off-screen arrows outside top-left HUD safe box
		var tl_safe_y: float = 168.0
		if is_instance_valid(rescue_panel) and rescue_panel.visible:
			tl_safe_y = maxf(tl_safe_y, rescue_panel.get_global_rect().end.y + 24.0)
		if is_instance_valid(bounty_panel) and bounty_panel.visible:
			tl_safe_y = maxf(tl_safe_y, bounty_panel.get_global_rect().end.y + 24.0)
		if is_instance_valid(onboarding_panel) and onboarding_panel.visible:
			tl_safe_y = maxf(tl_safe_y, onboarding_panel.get_global_rect().end.y + 18.0)
		if edge_pos.x < 252.0 and edge_pos.y < tl_safe_y:
			if absf(dir.x) >= absf(dir.y):
				edge_pos = Vector2(min_x, tl_safe_y + 12.0)
			else:
				edge_pos = Vector2(286.0, min_y)
		elif edge_pos.x >= 252.0 and edge_pos.x < 286.0 and edge_pos.y < tl_safe_y and is_instance_valid(rescue_panel) and rescue_panel.visible:
			edge_pos.x = 286.0
		# Keep off-screen arrows clear of top-center Survival Clock (x=295..585, y < 88)
		if edge_pos.x >= 295.0 and edge_pos.x <= 585.0 and edge_pos.y < 88.0:
			edge_pos.x = 278.0 if edge_pos.x < 440.0 else 602.0
		if boss_panel and boss_panel.visible:
			var boss_rect: Rect2 = boss_panel.get_global_rect()
			if boss_rect.grow(16.0).has_point(edge_pos):
				edge_pos.x = (boss_rect.position.x - 24.0) if edge_pos.x < center.x else (boss_rect.end.x + 24.0)
				edge_pos.x = clampf(edge_pos.x, min_x, max_x)
		if is_instance_valid(minimap_panel) and minimap_panel.visible:
			var mm_rect: Rect2 = minimap_panel.get_global_rect().grow(12.0)
			if mm_rect.has_point(edge_pos):
				edge_pos.y = clampf(mm_rect.position.y - 18.0, min_y, max_y)
		positions.append(edge_pos)
		if absf(dir.x) >= absf(dir.y):
			sides.append("left" if dir.x < 0.0 else "right")
		else:
			sides.append("top" if dir.y < 0.0 else "bottom")

	for side in ["left", "right", "top", "bottom"]:
		var group: Array[int] = []
		for i in range(_nav_markers.size()):
			if sides[i] == side:
				group.append(i)
		group.sort_custom(func(a: int, b: int) -> bool:
			if is_equal_approx(positions[a].y, positions[b].y):
				return a < b
			return positions[a].y < positions[b].y
		)
		for i in range(1, group.size()):
			var previous_index: int = group[i - 1]
			var current_index: int = group[i]
			var current_position: Vector2 = positions[current_index]
			var previous_position: Vector2 = positions[previous_index]
			if side in ["left", "right"]:
				current_position.y = clampf(maxf(current_position.y, previous_position.y + 38.0), min_y, max_y)
			else:
				current_position.x = clampf(maxf(current_position.x, previous_position.x + 110.0), min_x, max_x)
			positions[current_index] = current_position
	return positions

func update_kills(k: int) -> void:
	if k == _last_kills_shown and _last_kills_locale == GameData.locale:
		return
	_last_kills_shown = k
	_last_kills_locale = GameData.locale
	if is_instance_valid(kills_lbl):
		kills_lbl.text = GameData.t("KILLS: %d", "HẠ: %d") % k

func update_noise(rating: float, stealth_active: bool = false) -> void:
	if not is_instance_valid(noise_bar) or not is_instance_valid(noise_state_lbl):
		return
	var clamped: float = clampf(rating, 0.0, 100.0)
	var pct: int = int(round(clamped))
	var tier: int = 2 if clamped >= 75.0 else (1 if clamped >= 35.0 else 0)
	var input_mode: String = _current_input_mode()
	var ambush_flag: int = 1 if GameData.has_perk("ghost_ambush") else 0
	var noise_key: String = "%s|%s|%d|%d|%d|%d" % [GameData.locale, input_mode, pct, tier, 1 if stealth_active else 0, ambush_flag]
	if noise_key == _last_noise_key:
		if tier == 2:
			var pulse_col: Color = UITheme.CRIMSON
			pulse_col.a = 0.7 + 0.3 * sin(float(Time.get_ticks_msec()) * 0.008)
			_noise_fill.bg_color = pulse_col
			noise_state_lbl.add_theme_color_override("font_color", pulse_col)
		return
	_last_noise_key = noise_key
	noise_bar.value = clamped
	noise_value_lbl.text = "%d%%" % pct
	var state_color: Color = UITheme.CYAN if stealth_active and tier == 0 else UITheme.GREEN
	if tier == 2:
		state_color = UITheme.CRIMSON
		var pulse: float = 0.7 + 0.3 * sin(float(Time.get_ticks_msec()) * 0.008)
		state_color.a = pulse
	elif tier == 1:
		state_color = UITheme.AMBER
	_noise_fill.bg_color = state_color
	noise_state_lbl.text = GameData.t("SWARM", "BẦY") if tier == 2 else (GameData.t("ALERT", "ỒN") if tier == 1 else (GameData.t("HIDE", "ẨN") if stealth_active else GameData.t("QUIET", "YÊN")))
	noise_state_lbl.add_theme_color_override("font_color", state_color)
	if is_instance_valid(stealth_badge_lbl):
		stealth_badge_lbl.visible = stealth_active
		var crouch_k: String = "L3" if input_mode == "gamepad" else "C"
		if GameData.has_perk("ghost_ambush"):
			stealth_badge_lbl.text = GameData.t("[%s] AMBUSH • +35%% DMG" % crouch_k, "[%s] ÁM SÁT • +35%% ST" % crouch_k)
		else:
			stealth_badge_lbl.text = GameData.t("[%s] STEALTH • LOW NOISE" % crouch_k, "[%s] LÉN LÚT • ÍT ỒN" % crouch_k)

func pulse_noise_meter(strength: float = 1.0) -> void:
	if not is_instance_valid(_noise_hb):
		return
	if is_instance_valid(_noise_pulse_tween):
		_noise_pulse_tween.kill()
	var peak := clampf(1.0 + 0.08 * strength, 1.05, 1.16)
	_noise_hb.scale = Vector2(peak, peak)
	_noise_pulse_tween = create_tween()
	_noise_pulse_tween.tween_property(_noise_hb, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func setup_onboarding(active: bool) -> void:
	_onboarding_active = active
	_onboarding_done = [false, false, false]
	if not is_instance_valid(onboarding_panel):
		return
	onboarding_panel.visible = active
	onboarding_panel.modulate.a = 1.0
	for pill in _onboarding_step_pills:
		if is_instance_valid(pill):
			pill.visible = true
			pill.modulate = Color.WHITE
	_refresh_onboarding_labels()
	_sync_top_center_stack()

func complete_onboarding_step(step_idx: int) -> void:
	if step_idx < 0 or step_idx >= 3 or _onboarding_done[step_idx]:
		return
	_onboarding_done[step_idx] = true
	_refresh_onboarding_labels()
	if step_idx < _onboarding_step_pills.size() and is_instance_valid(_onboarding_step_pills[step_idx]):
		var pill := _onboarding_step_pills[step_idx]
		var tw := create_tween()
		tw.tween_property(pill, "modulate", Color(0.75, 1.35, 0.85, 1.0), 0.12)
		tw.tween_interval(0.55)
		tw.tween_property(pill, "modulate:a", 0.0, 0.22)
		tw.tween_callback(func():
			if is_instance_valid(pill):
				pill.visible = false
			if _onboarding_done[0] and _onboarding_done[1] and _onboarding_done[2]:
				_onboarding_active = false
				if is_instance_valid(onboarding_panel):
					onboarding_panel.visible = false
				_sync_top_center_stack()
		)

func _refresh_onboarding_labels() -> void:
	if _onboarding_step_labels.size() < 3:
		return
	var act_k: String = _prompt_key("interact", "F")
	var bar_k: String = _prompt_key("barricade", "B")
	var texts: Array[String] = [
		GameData.t("1. SEARCH CONTAINER [%s]" % act_k, "1. LỤC THÙNG [%s]" % act_k),
		GameData.t("2. SAFEHOUSE & BARRICADE [%s]" % bar_k, "2. NHÀ AN TOÀN & ĐÓNG VÁN [%s]" % bar_k),
		GameData.t("3. SURVIVE NIGHT 1", "3. SỐNG QUA ĐÊM 1")
	]
	var active_idx := 0
	for i in range(3):
		if not _onboarding_done[i]:
			active_idx = i
			break
	for i in range(3):
		var lbl := _onboarding_step_labels[i]
		var pill := _onboarding_step_pills[i]
		if not is_instance_valid(lbl) or not is_instance_valid(pill):
			continue
		if _onboarding_done[i]:
			lbl.text = "[OK] " + texts[i]
			lbl.add_theme_color_override("font_color", UITheme.GREEN)
		elif i == active_idx:
			lbl.text = "> " + texts[i]
			lbl.add_theme_color_override("font_color", UITheme.AMBER)
		else:
			lbl.text = texts[i]
			lbl.add_theme_color_override("font_color", UITheme.MUTED)

func update_combo(combo: int, time_left: float = 0.0) -> void:
	pass

func update_stamina(cur: float, max_value: float) -> void:
	stamina_bar.max_value = max_value
	stamina_bar.value = cur
	var style: StyleBoxFlat = stamina_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if style:
		var low_stam: bool = cur < 25.0
		style.bg_color = Color("#F59E0B") if low_stam else Color("#0EA5E9")
		style.border_color = Color("#FDE68A", 0.90) if low_stam else Color("#BAE6FD", 0.90)

func update_survival_state(bleeding: bool, ammo: int, reserve: int, durability: float) -> void:
	_last_bleeding = bleeding
	_refresh_status_debuff_label()
	if weapon_slot_widgets.size() >= 2:
		var firearm_status: Label = weapon_slot_widgets[1]["tier"]
		firearm_status.text = "%d / %d" % [ammo, reserve]
		firearm_status.add_theme_color_override("font_color", UITheme.CRIMSON if ammo == 0 else UITheme.TEXT)
		if is_instance_valid(reload_hint_lbl):
			reload_hint_lbl.visible = (ammo == 0 and reserve > 0)
			if reload_hint_lbl.visible:
				var rld_k: String = _prompt_key("reload", "R")
				reload_hint_lbl.text = GameData.t("[%s] RELOAD" % rld_k, "[%s] NẠP ĐẠN" % rld_k)
				reload_hint_lbl.modulate.a = 0.65 + 0.35 * absf(sin(float(Time.get_ticks_msec()) * 0.008))
		var durability_bar := weapon_slot_widgets[0]["durability"] as ProgressBar
		if is_instance_valid(durability_bar):
			durability_bar.value = clampf(durability, 0.0, 100.0)
			var fill := durability_bar.get_theme_stylebox("fill") as StyleBoxFlat
			if fill:
				fill.bg_color = UITheme.CRIMSON if durability < 25.0 else UITheme.GREEN

func update_gold(rg: int) -> void:
	update_survival_resources()

func _bim_slot_border_color(bim_id: String) -> Color:
	if bim_id == "emp_mine":
		return Color("#A855F7")
	if bim_id == "cryo_grenade":
		return Color("#22D3EE")
	return Color("#D97706")

func _short_bim_name(bim_id: String) -> String:
	if SHORT_BIM_NAMES.has(bim_id):
		var pair: Array = SHORT_BIM_NAMES[bim_id] as Array
		return GameData.t(str(pair[0]), str(pair[1]))
	var bdata: Dictionary = GameData.BIMS.get(bim_id, GameData.BIMS["molotov"]) as Dictionary
	return GameData.t(str(bdata["name_en"]), str(bdata["name_vi"]))

func update_survival_resources() -> void:
	var food: int = int(GameData.run_materials.get("food_rations", 0))
	var planks: int = int(GameData.run_materials.get("wood_planks", 0))
	var tool_k: String = _prompt_key("tool", "E")
	var heal_k: String = _prompt_key("heal", "Q")
	var res_key: String = "%s|%d|%d|%d|%s|%d|%d|%s|%s" % [
		GameData.locale, food, planks, GameData.run_gold,
		GameData.equipped_bim, GameData.bim_charges, GameData.bandage_count, tool_k, heal_k
	]
	if res_key == _last_res_key:
		return
	_last_res_key = res_key
	planks_lbl.text = GameData.t(
		"FOOD %d • WOOD %d • SCRAP %d",
		"ĐỒ ĂN %d • GỖ %d • PHẾ %d"
	) % [food, planks, GameData.run_gold]
	_sync_quick_slot(tool_slot_panel, tool_k, "%s x%d" % [_short_bim_name(GameData.equipped_bim), GameData.bim_charges], UITheme.bim_icon_path(GameData.equipped_bim), _bim_slot_border_color(GameData.equipped_bim), GameData.bim_charges > 0)
	_sync_quick_slot(heal_slot_panel, heal_k, GameData.t("BANDAGE x%d", "BĂNG x%d") % GameData.bandage_count, "res://assets/textures/medkit_food.png", UITheme.GREEN, GameData.bandage_count > 0)

func update_rescue_objective(display_name: String, accent: Color = UITheme.AMBER) -> void:
	rescue_panel.visible = not display_name.is_empty()
	rescue_lbl.text = GameData.t("RESCUE: %s", "GIẢI CỨU: %s") % display_name if not display_name.is_empty() else ""
	if not display_name.is_empty():
		rescue_lbl.add_theme_color_override("font_color", accent)
		var sb := rescue_panel.get_theme_stylebox("panel") as StyleBoxFlat
		if sb:
			sb.border_color = Color(accent.r, accent.g, accent.b, 0.85)

func toggle_minimap() -> void:
	_minimap_enabled = not _minimap_enabled
	if is_instance_valid(minimap_panel):
		minimap_panel.visible = _minimap_enabled and (not is_instance_valid(end_overlay) or not end_overlay.visible)
		if minimap_panel.visible and is_instance_valid(_minimap_canvas):
			_minimap_canvas.queue_redraw()

func _refresh_minimap_title() -> void:
	if not is_instance_valid(minimap_title_lbl):
		return
	var map_k: String = _prompt_key("map", "M")
	var vi_tag: String = _last_minimap_tag.replace("SEC-", "KHU ")
	minimap_title_lbl.text = GameData.t("%s RADAR [%s]" % [_last_minimap_tag, map_k], "RADAR %s [%s]" % [vi_tag, map_k])

func update_minimap(snapshot: Dictionary) -> void:
	_minimap_data = snapshot
	_last_minimap_tag = str(snapshot.get("district_tag", "SEC-7"))
	_refresh_minimap_title()
	if is_instance_valid(_minimap_canvas) and is_instance_valid(minimap_panel) and minimap_panel.visible:
		_minimap_canvas.queue_redraw()

func _minimap_project(world_pos: Vector2, canvas_size: Vector2) -> Vector2:
	# Arena bounds: x in [-1800, 1800], y in [-1050, 850]
	var nx := clampf((world_pos.x + 1800.0) / 3600.0, 0.02, 0.98)
	var ny := clampf((world_pos.y + 1050.0) / 1900.0, 0.03, 0.97)
	return Vector2(nx * canvas_size.x, ny * canvas_size.y)

func _draw_minimap() -> void:
	if not is_instance_valid(_minimap_canvas):
		return
	var sz := _minimap_canvas.size
	if sz.x < 10.0 or sz.y < 10.0:
		return
	_minimap_canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color("#0B111A"), true)
	# Subtle tactical grid lines
	for gx in [0.25, 0.5, 0.75]:
		_minimap_canvas.draw_line(Vector2(sz.x * gx, 0.0), Vector2(sz.x * gx, sz.y), Color(0.22, 0.30, 0.40, 0.28), 1.0)
	for gy in [0.33, 0.66]:
		_minimap_canvas.draw_line(Vector2(0.0, sz.y * gy), Vector2(sz.x, sz.y * gy), Color(0.22, 0.30, 0.40, 0.28), 1.0)

	if _minimap_data.is_empty():
		return

	# Landmarks / buildings
	for h in _minimap_data.get("houses", []):
		var hpos: Vector2 = h.get("pos", Vector2.ZERO)
		var hsize: Vector2 = h.get("size", Vector2(240.0, 180.0))
		var center := _minimap_project(hpos, sz)
		var rw := maxf(6.0, (hsize.x / 3600.0) * sz.x)
		var rh := maxf(5.0, (hsize.y / 1900.0) * sz.y)
		var rect := Rect2(center - Vector2(rw * 0.5, rh * 0.5), Vector2(rw, rh))
		var is_sh := bool(h.get("is_safehouse", false))
		var fill_col := Color(0.14, 0.52, 0.34, 0.85) if is_sh else Color(0.26, 0.33, 0.42, 0.80)
		var border_col := UITheme.GREEN if is_sh else Color(0.55, 0.65, 0.78, 0.75)
		_minimap_canvas.draw_rect(rect, fill_col, true)
		_minimap_canvas.draw_rect(rect, border_col, false, 1.0)

	# Central LZ pad
	var lz_pt := _minimap_project(_minimap_data.get("lz_pos", Vector2.ZERO), sz)
	var lz_active := bool(_minimap_data.get("lz_active", false))
	var lz_col := UITheme.GREEN if lz_active else Color(0.95, 0.75, 0.25, 0.55)
	_minimap_canvas.draw_arc(lz_pt, 5.0 if lz_active else 3.5, 0.0, TAU, 14, lz_col, 1.5)

	# North Transit Gate
	if bool(_minimap_data.get("gate_visible", false)):
		var gate_pt := _minimap_project(_minimap_data.get("gate_pos", Vector2(0.0, -760.0)), sz)
		var g_col := UITheme.GREEN if bool(_minimap_data.get("gate_open", false)) else Color(0.94, 0.27, 0.27, 0.75)
		_minimap_canvas.draw_rect(Rect2(gate_pt - Vector2(4.0, 2.0), Vector2(8.0, 4.0)), g_col, true)

	# Airdrops
	for ap in _minimap_data.get("airdrops", []):
		var apt := _minimap_project(ap, sz)
		_minimap_canvas.draw_colored_polygon(PackedVector2Array([
			apt + Vector2(0, -3.5), apt + Vector2(3.5, 0), apt + Vector2(0, 3.5), apt + Vector2(-3.5, 0)
		]), UITheme.CYAN)

	# Sector 12 cryo & bio-sludge floor hazards
	for sp in _minimap_data.get("sludge_spots", []):
		if sp is Vector2:
			var s_pt := _minimap_project(sp, sz)
			_minimap_canvas.draw_circle(s_pt, 2.2, Color("#14B8A6", 0.72))
	for fp in _minimap_data.get("frost_spots", []):
		if fp is Vector2:
			var f_pt := _minimap_project(fp, sz)
			_minimap_canvas.draw_circle(f_pt, 2.2, Color("#67E8F9", 0.78))

	# Active rescue survivors (distinct specialist role colors until following)
	for s in _minimap_data.get("survivors", []):
		var spt := _minimap_project(s.get("pos", Vector2.ZERO), sz)
		var role_col: Color = s.get("color", UITheme.AMBER) if s.get("color") is Color else UITheme.AMBER
		var scol: Color = UITheme.GREEN if bool(s.get("following", false)) else role_col
		_minimap_canvas.draw_circle(spt, 2.5, scol)

	# Elite infected blips (2.6px affix-colored diamonds)
	var elites_raw: Variant = _minimap_data.get("elites", [])
	if elites_raw is Array:
		for e_entry in elites_raw:
			if e_entry is Dictionary:
				var e_dict: Dictionary = e_entry as Dictionary
				var epos_v: Variant = e_dict.get("pos", Vector2.ZERO)
				if epos_v is Vector2:
					var ept: Vector2 = _minimap_project(epos_v as Vector2, sz)
					var ecol_v: Variant = e_dict.get("color", UITheme.AMBER)
					var ecol: Color = ecol_v as Color if ecol_v is Color else UITheme.AMBER
					_minimap_canvas.draw_colored_polygon(PackedVector2Array([
						ept + Vector2(0.0, -2.6), ept + Vector2(2.6, 0.0), ept + Vector2(0.0, 2.6), ept + Vector2(-2.6, 0.0)
					]), ecol)

	# Boss blip
	var bpos: Vector2 = _minimap_data.get("boss_pos", Vector2.INF)
	if bpos != Vector2.INF:
		var bpt := _minimap_project(bpos, sz)
		_minimap_canvas.draw_colored_polygon(PackedVector2Array([
			bpt + Vector2(0, -4.2), bpt + Vector2(4.2, 0), bpt + Vector2(0, 4.2), bpt + Vector2(-4.2, 0)
		]), UITheme.CRIMSON)

	# Player position + aim heading
	var ppos: Vector2 = _minimap_data.get("player_pos", Vector2.ZERO)
	var pdir: Vector2 = (_minimap_data.get("aim_dir", Vector2.RIGHT) as Vector2).normalized()
	var ppt := _minimap_project(ppos, sz)
	_minimap_canvas.draw_line(ppt, ppt + pdir * 6.5, UITheme.CYAN, 1.5)
	_minimap_canvas.draw_circle(ppt, 2.6, Color.WHITE)
	_minimap_canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.28, 0.38, 0.50, 0.65), false, 1.0)

func _make_status_pill(minimum_size: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = minimum_size
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.06, 0.09, 0.82)
	style.border_color = Color("#3B4B5F")
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	panel.add_theme_stylebox_override("panel", style)
	return panel

func add_sound_ripple(world_position: Vector2, tint: Color) -> void:
	## Spawns acoustic disturbance rings on world_layer beneath Fog of War so dark/hotbar areas never leak glow.
	var arena := get_tree().current_scene if get_tree() else null
	var world_layer: Node2D = arena.get("world_layer") as Node2D if is_instance_valid(arena) else null
	if is_instance_valid(world_layer):
		var ring := Polygon2D.new()
		var pts := PackedVector2Array()
		for i in range(24):
			pts.append(Vector2.from_angle((TAU / 24.0) * float(i)) * 54.0)
		ring.polygon = pts
		ring.color = Color(tint.r, tint.g, tint.b, 0.36)
		ring.global_position = world_position
		ring.scale = Vector2(0.15, 0.15)
		ring.z_index = 4
		world_layer.add_child(ring)
		var tw := ring.create_tween()
		tw.tween_property(ring, "scale", Vector2(1.0, 1.0), 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(ring, "modulate:a", 0.0, 0.75)
		tw.tween_callback(ring.queue_free)
		return
	var ripple := ColorRect.new()
	ripple.size = Vector2(112.0, 112.0)
	ripple.position = get_viewport().get_canvas_transform() * world_position - ripple.size * 0.5
	ripple.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = SOUND_RIPPLE_SHADER
	material.set_shader_parameter("ripple_color", tint)
	ripple.material = material
	add_child(ripple)
	var tween := create_tween()
	tween.tween_method(
		func(value: float) -> void: material.set_shader_parameter("progress", value),
		0.04,
		1.0,
		0.9
	)
	tween.tween_callback(ripple.queue_free)

func update_radio_objective() -> void:
	if not is_instance_valid(radio_objective_lbl):
		return
	var npc: Dictionary = GameData.CAMP_NPCS[0]
	for contact in GameData.CAMP_NPCS:
		if contact["id"] == GameData.active_radio_contact:
			npc = contact
			break
	var progress := mini(GameData.get_quest_progress(npc["id"]), int(npc["goal"]))
	radio_objective_lbl.text = GameData.get_story_quest_text() if GameData.is_run_active else ("%s: %d/%d" % [GameData.t(npc["short_quest_en"], npc["short_quest_vi"]), progress, int(npc["goal"])])
	if _radio_icon_contact != npc["id"]:
		_radio_icon_contact = npc["id"]
		var icon_paths := {
			"vanguard_radio": "res://assets/textures/loot_crate.png",
			"ren": "res://assets/textures/frag_grenade.png",
			"cole": "res://assets/textures/zombie_walker.png",
			"lin": "res://assets/textures/airdrop_crate.png"
		}
		var icon_path: String = icon_paths.get(npc["id"], "res://assets/textures/loot_crate.png")
		radio_objective_icon.texture = load(icon_path) if ResourceLoader.exists(icon_path) else null

func _make_quick_slot(key_hint: String, title: String, border_col: Color = UITheme.BORDER, icon_path: String = "") -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(82, 54)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_theme_stylebox_override("panel", _weapon_slot_style(border_col))

	var slot_root := Control.new()
	slot_root.name = "SlotRoot"
	slot_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	slot_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(slot_root)

	var key_lbl := Label.new()
	key_lbl.name = "KeyLabel"
	key_lbl.text = key_hint
	key_lbl.position = Vector2(4, 0)
	key_lbl.add_theme_font_size_override("font_size", 10)
	key_lbl.add_theme_color_override("font_color", Color("#CBD5E1"))
	if UITheme.bold_font():
		key_lbl.add_theme_font_override("font", UITheme.bold_font())
	key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot_root.add_child(key_lbl)

	var icon_rect := TextureRect.new()
	icon_rect.name = "Icon"
	icon_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon_rect.offset_left = 18
	icon_rect.offset_top = 3
	icon_rect.offset_right = -18
	icon_rect.offset_bottom = -17
	icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
		icon_rect.texture = UITheme.cropped_icon_texture(load(icon_path) as Texture2D)
	slot_root.add_child(icon_rect)

	var label := Label.new()
	label.name = "Label"
	label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	label.offset_left = 2
	label.offset_right = -2
	label.offset_top = -16
	label.offset_bottom = -1
	label.text = title
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 9)
	label.add_theme_color_override("font_color", UITheme.TEXT)
	if UITheme.bold_font():
		label.add_theme_font_override("font", UITheme.bold_font())
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot_root.add_child(label)
	return panel

func _sync_quick_slot(panel: PanelContainer, key_hint: String, caption: String, icon_path: String, border_col: Color, active_charges: bool) -> void:
	if not is_instance_valid(panel):
		return
	var sig: String = "%s|%s|%s|%s|%d" % [key_hint, caption, icon_path, border_col.to_html(false), 1 if active_charges else 0]
	if str(panel.get_meta("_slot_sig", "")) == sig:
		return
	panel.set_meta("_slot_sig", sig)
	var key_lbl := panel.get_node_or_null("SlotRoot/KeyLabel") as Label
	if is_instance_valid(key_lbl):
		key_lbl.text = key_hint
	var lbl := panel.get_node_or_null("SlotRoot/Label") as Label
	if is_instance_valid(lbl):
		lbl.text = caption
		lbl.add_theme_color_override("font_color", UITheme.TEXT if active_charges else UITheme.MUTED)
	var icon_rect := panel.get_node_or_null("SlotRoot/Icon") as TextureRect
	if is_instance_valid(icon_rect):
		if str(panel.get_meta("_slot_icon_path", "")) != icon_path:
			panel.set_meta("_slot_icon_path", icon_path)
			if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
				icon_rect.texture = UITheme.cropped_icon_texture(load(icon_path) as Texture2D)
		icon_rect.modulate = Color.WHITE if active_charges else Color(0.55, 0.58, 0.65, 0.72)
	panel.add_theme_stylebox_override("panel", _weapon_slot_style(border_col, 2 if active_charges else 1))

func _weapon_slot_style(border: Color, border_width: int = 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = UITheme.PANEL_BG
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(4)
	style.content_margin_left = 1
	style.content_margin_right = 1
	style.content_margin_top = 1
	style.content_margin_bottom = 1
	return style

func update_extraction(time_left: float, inside: bool) -> void:
	_last_clock_key = ""
	wave_lbl.text = GameData.t("EXTRACTION LZ ACTIVE", "ĐIỂM GIẢI CỨU ĐANG MỞ")
	phase_lbl.text = GameData.t("FINAL NIGHT • LZ", "ĐÊM CUỐI • ĐIỂM RÚT")
	if inside:
		timer_lbl.text = GameData.t("HOLD LZ: %.1fs", "GIỮ VỊ TRÍ: %.1fs") % maxf(0.0, time_left)
		timer_lbl.add_theme_color_override("font_color", UITheme.GREEN)
	else:
		timer_lbl.text = GameData.t("REACH LZ! (%.1fs)", "CHẠY TỚI LZ! (%.1fs)") % maxf(0.0, time_left)
		timer_lbl.add_theme_color_override("font_color", UITheme.AMBER)

func update_bim(bim_id: String, charges: int, max_charges: int) -> void:
	if not is_instance_valid(tool_slot_lbl):
		return
	var tool_k: String = _prompt_key("tool", "E")
	var bname: String = _short_bim_name(bim_id)
	_sync_quick_slot(tool_slot_panel, tool_k, "%s %d/%d" % [bname, charges, max_charges], UITheme.bim_icon_path(bim_id), _bim_slot_border_color(bim_id), charges > 0)

func update_guns(weapons: Array) -> void:
	for i in range(weapon_slot_widgets.size()):
		var widget: Dictionary = weapon_slot_widgets[i]
		var has_weapon: bool = i < weapons.size() and not weapons[i].is_empty()
		var icon: TextureRect = widget["icon"]
		var rank_lbl: Label = widget.get("rank") as Label
		var tier_lbl: Label = widget["tier"]
		var empty_lbl: Label = widget["empty"]
		var overlay: ColorRect = widget["overlay"]
		overlay.visible = false
		if has_weapon:
			var weapon: Dictionary = weapons[i]
			var weapon_id: String = str(weapon["id"])
			var tier: int = int(weapon.get("tier", 1))
			var weapon_data: Dictionary = GameData.WEAPONS[weapon_id] as Dictionary
			var is_active_slot: bool = (i == active_weapon_slot)
			var tier_col: Color = UITheme.TIER_COLORS[clampi(tier - 1, 0, UITheme.TIER_COLORS.size() - 1)]
			var border: Color = Color("#F59E0B") if is_active_slot else tier_col
			var raw_tex: Texture2D = (load(weapon_data["texture"]) as Texture2D) if ResourceLoader.exists(weapon_data["texture"]) else null
			icon.texture = UITheme.cropped_icon_texture(raw_tex)
			if is_instance_valid(rank_lbl):
				rank_lbl.text = "T%d" % tier
				rank_lbl.add_theme_color_override("font_color", tier_col)
				rank_lbl.visible = true
			tier_lbl.text = GameData.t("MELEE", "CẬN CHIẾN") if str(weapon_data.get("mode", "")) == "melee" else GameData.t("GUN", "SÚNG")
			tier_lbl.add_theme_color_override("font_color", border)
			tier_lbl.visible = true
			empty_lbl.visible = false
			(widget["panel"] as PanelContainer).add_theme_stylebox_override("panel", _weapon_slot_style(border, 2 if is_active_slot else 1))
		else:
			var is_active_empty: bool = (i == active_weapon_slot)
			icon.texture = null
			if is_instance_valid(rank_lbl):
				rank_lbl.visible = false
			tier_lbl.visible = false
			empty_lbl.visible = true
			(widget["panel"] as PanelContainer).add_theme_stylebox_override("panel", _weapon_slot_style(Color("#F59E0B") if is_active_empty else UITheme.BORDER, 2 if is_active_empty else 1))

func set_active_weapon_slot(slot_index: int) -> void:
	active_weapon_slot = slot_index
	update_guns(GameData.equipped_weapons)
	if slot_index >= 0 and slot_index < weapon_slot_widgets.size():
		var panel: PanelContainer = weapon_slot_widgets[slot_index].get("panel")
		if is_instance_valid(panel):
			panel.pivot_offset = panel.size * 0.5
			panel.scale = Vector2(1.08, 1.08)
			var tw := panel.create_tween()
			tw.tween_property(panel, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func update_weapon_status(slots: Array) -> void:
	for i in range(mini(slots.size(), weapon_slot_widgets.size())):
		var status: Dictionary = slots[i]
		var overlay: ColorRect = weapon_slot_widgets[i]["overlay"]
		var reload_time := float(status.get("reload_time", 1.0))
		var fire_time := float(status.get("fire_time", 1.0))
		var reload_left := float(status.get("reload", 0.0))
		var cooldown_left := float(status.get("cooldown", 0.0))
		var ratio := clampf(reload_left / maxf(0.01, reload_time), 0.0, 1.0) if reload_left > 0.0 else clampf(cooldown_left / maxf(0.01, fire_time), 0.0, 1.0)
		overlay.visible = ratio > 0.02
		overlay.anchor_left = 0.0
		overlay.anchor_right = 1.0
		overlay.anchor_top = 1.0 - ratio
		overlay.anchor_bottom = 1.0
		overlay.offset_left = 0.0
		overlay.offset_right = 0.0
		overlay.offset_top = 0.0
		overlay.offset_bottom = 0.0

func _make_touch_btn(caption: String, accent: Color) -> Button:
	var btn := Button.new()
	btn.text = caption
	btn.custom_minimum_size = Vector2(56, 40)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", 10)
	btn.focus_mode = Control.FOCUS_NONE
	UITheme.style_button(btn, Color(0.06, 0.09, 0.14, 0.88), accent, UITheme.TEXT)
	_style_header_button(btn)
	return btn

func show_touch_controls(active: bool = true) -> void:
	_touch_controls_visible = active
	if is_instance_valid(touch_action_bar):
		touch_action_bar.visible = active and (not is_instance_valid(end_overlay) or not end_overlay.visible)
	if active and is_instance_valid(_controls_hint_panel):
		_controls_hint_panel.visible = false

func build_run_share_card(victory: bool) -> String:
	var seed_tag: String = ("DAILY %s" % GameData.daily_seed_label) if GameData.is_daily_outbreak else ("SEED #%d" % GameData.run_seed)
	var district_tag: String = "Sector 12 Cryo Lab" if GameData.selected_district == "quarantine_lab" else ("Sector 9 Industrial" if GameData.selected_district == "industrial_yard" else "Sector 7 Suburbs")
	var op_name: String = str(GameData.get_operator_data().get("name", GameData.selected_operator.to_upper()))
	var outcome: String = "SURVIVED" if victory else "FALLEN"
	var saved_count: int = 0
	for k in GameData.rescued_survivors.keys():
		if bool(GameData.rescued_survivors[k]):
			saved_count += 1
	var elites_raw: Variant = GameData.get("run_elites_slain")
	var elites_slain: int = int(elites_raw) if elites_raw != null else 0
	var bounties_raw: Variant = GameData.get("run_bounties_completed")
	var bounties_done: int = int(bounties_raw) if bounties_raw != null else 0
	return "Z-Survivor: Outbreak | %s | %s | %s | %s Night %d | Kills: %d | Elites: %d | Bounties: %d | Saved: %d/3" % [
		seed_tag, district_tag, op_name, outcome, GameData.current_wave, GameData.run_kills, elites_slain, bounties_done, saved_count
	]

func _copy_run_card() -> void:
	var card := build_run_share_card(_last_end_victory)
	if DisplayServer.get_name() != "headless":
		DisplayServer.clipboard_set(card)
	if OS.has_feature("web") and Engine.has_singleton("JavaScriptBridge"):
		var js_payload := JSON.stringify(card)
		JavaScriptBridge.eval("try { if (navigator.clipboard && navigator.clipboard.writeText) Promise.resolve(navigator.clipboard.writeText(%s)).catch(function(){}); } catch(e) {}" % js_payload)
	SoundFX.play("click", 0.04, -4.0)
	if is_instance_valid(copy_card_btn):
		copy_card_btn.text = GameData.t("COPIED!", "ĐÃ SAO CHÉP!")

const _CARD_GLYPHS := {
	"A": [0x0E, 0x11, 0x11, 0x1F, 0x11, 0x11, 0x11],
	"B": [0x1E, 0x11, 0x11, 0x1E, 0x11, 0x11, 0x1E],
	"C": [0x0E, 0x11, 0x10, 0x10, 0x10, 0x11, 0x0E],
	"D": [0x1E, 0x11, 0x11, 0x11, 0x11, 0x11, 0x1E],
	"E": [0x1F, 0x10, 0x10, 0x1E, 0x10, 0x10, 0x1F],
	"F": [0x1F, 0x10, 0x10, 0x1E, 0x10, 0x10, 0x10],
	"G": [0x0E, 0x11, 0x10, 0x17, 0x11, 0x11, 0x0F],
	"H": [0x11, 0x11, 0x11, 0x1F, 0x11, 0x11, 0x11],
	"I": [0x0E, 0x04, 0x04, 0x04, 0x04, 0x04, 0x0E],
	"J": [0x07, 0x02, 0x02, 0x02, 0x12, 0x12, 0x0C],
	"K": [0x11, 0x12, 0x14, 0x18, 0x14, 0x12, 0x11],
	"L": [0x10, 0x10, 0x10, 0x10, 0x10, 0x10, 0x1F],
	"M": [0x11, 0x1B, 0x15, 0x15, 0x11, 0x11, 0x11],
	"N": [0x11, 0x19, 0x15, 0x13, 0x11, 0x11, 0x11],
	"O": [0x0E, 0x11, 0x11, 0x11, 0x11, 0x11, 0x0E],
	"P": [0x1E, 0x11, 0x11, 0x1E, 0x10, 0x10, 0x10],
	"Q": [0x0E, 0x11, 0x11, 0x11, 0x15, 0x12, 0x0D],
	"R": [0x1E, 0x11, 0x11, 0x1E, 0x14, 0x12, 0x11],
	"S": [0x0F, 0x10, 0x10, 0x0E, 0x01, 0x01, 0x1E],
	"T": [0x1F, 0x04, 0x04, 0x04, 0x04, 0x04, 0x04],
	"U": [0x11, 0x11, 0x11, 0x11, 0x11, 0x11, 0x0E],
	"V": [0x11, 0x11, 0x11, 0x11, 0x11, 0x0A, 0x04],
	"W": [0x11, 0x11, 0x11, 0x15, 0x15, 0x1B, 0x11],
	"X": [0x11, 0x11, 0x0A, 0x04, 0x0A, 0x11, 0x11],
	"Y": [0x11, 0x11, 0x0A, 0x04, 0x04, 0x04, 0x04],
	"Z": [0x1F, 0x01, 0x02, 0x04, 0x08, 0x10, 0x1F],
	"0": [0x0E, 0x11, 0x13, 0x15, 0x19, 0x11, 0x0E],
	"1": [0x04, 0x0C, 0x04, 0x04, 0x04, 0x04, 0x0E],
	"2": [0x0E, 0x11, 0x01, 0x06, 0x08, 0x10, 0x1F],
	"3": [0x1E, 0x01, 0x01, 0x0E, 0x01, 0x01, 0x1E],
	"4": [0x02, 0x06, 0x0A, 0x12, 0x1F, 0x02, 0x02],
	"5": [0x1F, 0x10, 0x1E, 0x01, 0x01, 0x11, 0x0E],
	"6": [0x06, 0x08, 0x10, 0x1E, 0x11, 0x11, 0x0E],
	"7": [0x1F, 0x01, 0x02, 0x04, 0x08, 0x08, 0x08],
	"8": [0x0E, 0x11, 0x11, 0x0E, 0x11, 0x11, 0x0E],
	"9": [0x0E, 0x11, 0x11, 0x0F, 0x01, 0x02, 0x0C],
	" ": [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00],
	"-": [0x00, 0x00, 0x00, 0x1F, 0x00, 0x00, 0x00],
	":": [0x00, 0x04, 0x04, 0x00, 0x04, 0x04, 0x00],
	"/": [0x01, 0x01, 0x02, 0x04, 0x08, 0x10, 0x10],
	"+": [0x00, 0x04, 0x04, 0x1F, 0x04, 0x04, 0x00],
	".": [0x00, 0x00, 0x00, 0x00, 0x00, 0x06, 0x06],
	"#": [0x0A, 0x1F, 0x0A, 0x0A, 0x1F, 0x0A, 0x00],
	"%": [0x19, 0x1A, 0x02, 0x04, 0x08, 0x0B, 0x13],
	"(": [0x02, 0x04, 0x08, 0x08, 0x08, 0x04, 0x02],
	")": [0x08, 0x04, 0x02, 0x02, 0x02, 0x04, 0x08],
	"!": [0x04, 0x04, 0x04, 0x04, 0x04, 0x00, 0x04],
	"|": [0x04, 0x04, 0x04, 0x04, 0x04, 0x04, 0x04],
	"'": [0x04, 0x04, 0x08, 0x00, 0x00, 0x00, 0x00],
	",": [0x00, 0x00, 0x00, 0x00, 0x00, 0x04, 0x08],
	"_": [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x1F],
}

func _draw_card_rect_outline(img: Image, x: int, y: int, w: int, h: int, t: int, col: Color) -> void:
	img.fill_rect(Rect2i(x, y, w, t), col)
	img.fill_rect(Rect2i(x, y + h - t, w, t), col)
	img.fill_rect(Rect2i(x, y, t, h), col)
	img.fill_rect(Rect2i(x + w - t, y, t, h), col)

func _draw_card_text(img: Image, x: int, y: int, text_str: String, col: Color, px_scale: int = 2) -> void:
	var upper := text_str.to_upper()
	var cx := x
	for idx in range(upper.length()):
		var ch := upper[idx]
		var rows: Array = _CARD_GLYPHS.get(ch, _CARD_GLYPHS[" "])
		for r in range(7):
			var bits := int(rows[r])
			for c in range(5):
				if (bits & (1 << (4 - c))) != 0:
					img.fill_rect(Rect2i(cx + c * px_scale, y + r * px_scale, px_scale, px_scale), col)
		cx += 6 * px_scale

func _build_run_card_image() -> Image:
	var w := 640
	var h := 360
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var bg_col := Color("#0A0F17")
	var panel_col := Color("#111827")
	var accent := Color("#22C55E") if _last_end_victory else Color("#F59E0B")
	var crimson := Color("#EF4444")
	var cyan := Color("#38BDF8")
	var text_col := Color("#F1F5F9")
	var muted_col := Color("#94A3B8")

	img.fill(bg_col)
	_draw_card_rect_outline(img, 4, 4, w - 8, h - 8, 2, accent)
	img.fill_rect(Rect2i(14, 14, w - 28, 48), panel_col)
	img.fill_rect(Rect2i(14, 60, w - 28, 3), accent if _last_end_victory else crimson)

	var status_word := "SURVIVED" if _last_end_victory else "OVERRUN"
	_draw_card_text(img, 26, 28, "OUTBREAK REPORT - " + status_word, accent if _last_end_victory else crimson, 2)
	var seed_txt := ("DAILY " + GameData.daily_seed_label) if GameData.is_daily_outbreak else ("SEED #" + str(GameData.run_seed))
	var seed_x := maxi(360, w - 24 - seed_txt.length() * 12)
	_draw_card_text(img, seed_x, 30, seed_txt, cyan, 2)

	# Portrait frame
	img.fill_rect(Rect2i(20, 78, 108, 108), panel_col)
	_draw_card_rect_outline(img, 20, 78, 108, 108, 2, cyan)
	var codec_tex := UITheme.get_codec_portrait(GameData.selected_operator)
	if codec_tex:
		var p_img := codec_tex.get_image()
		if p_img:
			var p_copy := p_img.duplicate() as Image
			if p_copy.is_compressed():
				p_copy.decompress()
			p_copy.convert(Image.FORMAT_RGBA8)
			p_copy.resize(100, 100, Image.INTERPOLATE_BILINEAR)
			img.blit_rect(p_copy, Rect2i(0, 0, 100, 100), Vector2i(24, 82))

	var op_name := str(GameData.get_operator_data().get("name", GameData.selected_operator.to_upper()))
	var op_rank_lbl: String = GameData.get_operator_rank_label(GameData.selected_operator)
	if not op_rank_lbl.is_empty():
		op_name += " [R " + op_rank_lbl + "]"
	var district_tag := "SECTOR 12 CRYO LAB" if GameData.selected_district == "quarantine_lab" else ("SECTOR 9 INDUSTRIAL" if GameData.selected_district == "industrial_yard" else "SECTOR 7 SUBURBS")
	_draw_card_text(img, 144, 82, op_name, text_col, 2)
	_draw_card_text(img, 144, 104, district_tag, muted_col, 2)

	# Stats grid
	var card_elites_raw: Variant = GameData.get("run_elites_slain")
	var card_elites: int = int(card_elites_raw) if card_elites_raw != null else 0
	var card_bounties_raw: Variant = GameData.get("run_bounties_completed")
	var card_bounties: int = int(card_bounties_raw) if card_bounties_raw != null else 0
	img.fill_rect(Rect2i(144, 128, 474, 100), panel_col)
	_draw_card_rect_outline(img, 144, 128, 474, 100, 1, Color("#334155"))
	_draw_card_text(img, 158, 136, "WAVE: " + str(GameData.current_wave) + "  DAY: " + str(GameData.day_count), accent, 2)
	_draw_card_text(img, 384, 136, "BOUNTIES: " + str(card_bounties), Color("#C084FC"), 2)
	_draw_card_text(img, 158, 160, "KILLS: " + str(GameData.run_kills), text_col, 2)
	_draw_card_text(img, 384, 160, "ELITES: " + str(card_elites), Color("#F59E0B"), 2)
	_draw_card_text(img, 158, 184, "BEST STREAK: " + str(GameData.best_kill_streak), cyan, 2)
	_draw_card_text(img, 384, 184, "BULLETS: " + str(GameData.bullets_fired), muted_col, 2)
	_draw_card_text(img, 158, 208, "CAR ALARMS: " + str(GameData.car_alarms_triggered), muted_col, 2)

	# Active Synergy Perks section
	img.fill_rect(Rect2i(20, 238, w - 40, 74), panel_col)
	_draw_card_rect_outline(img, 20, 238, w - 40, 74, 1, Color("#4C1D95"))
	_draw_card_text(img, 32, 248, "SYNERGY PERKS (" + str(GameData.active_perks.size()) + "):", Color("#C084FC"), 2)
	if GameData.active_perks.is_empty():
		_draw_card_text(img, 32, 276, "NONE EQUIPPED", muted_col, 2)
	else:
		var perk_names: PackedStringArray = []
		var shown := mini(3, GameData.active_perks.size())
		for i in range(shown):
			var pid := str(GameData.active_perks[i])
			var pdata := GameData.get_perk_data(pid)
			perk_names.append(str(pdata.get("name_en", pid)).to_upper())
		var perks_line := " | ".join(perk_names)
		if perks_line.length() > 46:
			perks_line = perks_line.substr(0, 43) + "..."
		_draw_card_text(img, 32, 276, perks_line, text_col, 2)

	# Footer bar
	var mut_tag := "MUT:" + str(GameData.active_mutators.size()) if not GameData.active_mutators.is_empty() else "STD"
	var medals_tag := "MEDALS:" + str(GameData.unlocked_medals.size()) + "/" + str(GameData.FIELD_MEDALS.size())
	_draw_card_text(img, 24, 326, "Z-SURVIVOR V" + GameData.GAME_VERSION + "  " + mut_tag + "  " + medals_tag, muted_col, 2)
	return img

func _export_run_card_png() -> void:
	var img := _build_run_card_image()
	if img == null or img.is_empty():
		return
	img.save_png("user://last_run_card.png")
	if OS.has_feature("web") and DisplayServer.get_name() != "headless" and Engine.has_singleton("JavaScriptBridge"):
		var png_bytes: PackedByteArray = img.save_png_to_buffer()
		var b64 := Marshalls.raw_to_base64(png_bytes)
		var fname := "z-survivor-run-%s.png" % (GameData.daily_seed_label if GameData.is_daily_outbreak else str(GameData.run_seed))
		var js := "try{var a=document.createElement('a');a.href='data:image/png;base64,'+%s;a.download=%s;document.body.appendChild(a);a.click();a.remove();}catch(e){}" % [JSON.stringify(b64), JSON.stringify(fname)]
		JavaScriptBridge.eval(js)
	SoundFX.play("click", 0.04, -4.0)
	if is_instance_valid(save_card_png_btn):
		save_card_png_btn.text = GameData.t("SAVED!", "ĐÃ LƯU!")

func show_end_screen(victory: bool, can_second_wind: bool = false) -> void:
	_last_end_victory = victory
	GameData.touch_interact_held = false
	GameData.touch_barricade_held = false
	if is_instance_valid(pause_overlay):
		pause_overlay.visible = false
	end_overlay.visible = true
	if is_instance_valid(end_seed_lbl):
		if GameData.is_daily_outbreak:
			var rank_suffix := ""
			if GameData.last_daily_rank > 0:
				rank_suffix = GameData.t("  •  DAILY RANK #%d" % GameData.last_daily_rank, "  •  HẠNG NGÀY #%d" % GameData.last_daily_rank)
			end_seed_lbl.text = GameData.t("DAILY SEED • %s" % GameData.daily_seed_label, "MÃ NGÀY • %s" % GameData.daily_seed_label) + rank_suffix
		else:
			end_seed_lbl.text = GameData.t("OUTBREAK REPORT • SEED #%d" % GameData.run_seed, "BÁO CÁO DỊCH BỆNH • MÃ #%d" % GameData.run_seed)
	end_title_lbl.text = GameData.t("OUTBREAK REPORT — SURVIVED", "BÁO CÁO — SỐNG SÓT") if victory else GameData.t("OUTBREAK REPORT", "BÁO CÁO DỊCH BỆNH")
	end_title_lbl.add_theme_color_override("font_color", UITheme.GREEN if victory else UITheme.CRIMSON)
	if is_instance_valid(end_headline_lbl):
		end_headline_lbl.text = GameData.run_cause_of_death
		end_headline_lbl.add_theme_color_override("font_color", UITheme.GREEN if victory else UITheme.AMBER)
	var saved_count := 0
	for k in GameData.rescued_survivors.keys():
		if bool(GameData.rescued_survivors[k]):
			saved_count += 1
	var abandoned_count: int = GameData.abandoned_survivor_ids.size()
	var end_elites_raw: Variant = GameData.get("run_elites_slain")
	var end_elites: int = int(end_elites_raw) if end_elites_raw != null else 0
	var end_bounties_raw: Variant = GameData.get("run_bounties_completed")
	var end_bounties: int = int(end_bounties_raw) if end_bounties_raw != null else 0
	end_stats_lbl.text = GameData.t(
		"Days Survived: %d  •  Infected Killed: %d\nElites Slain: %d  •  Bounties Completed: %d\nCar Alarms: %d  •  Bullets Fired: %d\nSurvivors Saved: %d  •  Abandoned: %d",
		"Ngày Sống Sót: %d  •  Zombie Đã Hạ: %d\nTinh Anh Đã Hạ: %d  •  Nhiệm Vụ Hoàn Thành: %d\nCòi Xe: %d  •  Đạn Đã Bắn: %d\nNgười Được Cứu: %d  •  Bị Bỏ Lại: %d"
	) % [GameData.day_count, GameData.run_kills, end_elites, end_bounties, GameData.car_alarms_triggered, GameData.bullets_fired, saved_count, abandoned_count]
	if is_instance_valid(second_wind_btn):
		second_wind_btn.visible = (not victory) and can_second_wind
		if AdManager.is_web_sdk_available():
			second_wind_btn.text = GameData.t("SECOND WIND [AD] (50% HP + 4 SHELLS)", "HỒI SINH [QC] (50% MÁU + 4 ĐẠN)")
		else:
			second_wind_btn.text = GameData.t("SECOND WIND (50% HP + 4 SHELLS)", "HỒI SINH (50% MÁU + 4 ĐẠN)")
	_refresh_static_labels()
	if is_instance_valid(retry_btn):
		retry_btn.text = GameData.t("[R] RETRY SAME SEED", "[R] CHƠI LẠI MÃ NÀY")
	if is_instance_valid(endless_btn):
		endless_btn.visible = victory
		endless_btn.text = GameData.t("HOLD OUT — ENDLESS MODE", "GIỮ THÀNH — CHẾ ĐỘ VÔ TẬN")
	if is_instance_valid(lobby_btn):
		lobby_btn.text = GameData.t("RETURN TO LOBBY", "VỀ SẢNH") if victory else GameData.t("MAIN LOBBY", "VỀ SẢNH")
	if is_instance_valid(copy_card_btn):
		copy_card_btn.text = GameData.t("COPY RUN CARD", "SAO CHÉP THẺ")
	if is_instance_valid(save_card_png_btn):
		save_card_png_btn.text = GameData.t("SAVE CARD PNG", "LƯU THẺ PNG")
	if is_instance_valid(retry_btn):
		retry_btn.grab_focus()
	if is_instance_valid(minimap_panel):
		minimap_panel.visible = false
	if is_instance_valid(touch_action_bar):
		touch_action_bar.visible = false

func hide_end_screen() -> void:
	end_overlay.visible = false
	if is_instance_valid(pause_overlay):
		pause_overlay.visible = false
	if is_instance_valid(minimap_panel):
		minimap_panel.visible = _minimap_enabled
	if is_instance_valid(touch_action_bar):
		touch_action_bar.visible = _touch_controls_visible

func set_pause_menu_visible(show_pause: bool) -> void:
	if is_instance_valid(pause_overlay):
		pause_overlay.visible = show_pause and (not is_instance_valid(end_overlay) or not end_overlay.visible)
		if pause_overlay.visible and is_instance_valid(pause_resume_btn):
			pause_resume_btn.grab_focus()
	_refresh_static_labels()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_F3:
		var next_fps: bool = not (GameData.get("show_fps_counter") == true)
		if GameData.has_method("set_show_fps_counter"):
			GameData.call("set_show_fps_counter", next_fps)
		_refresh_fps_counter(true)
		get_viewport().set_input_as_handled()
		return
	if end_overlay.visible:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
			emit_signal("retry_pressed")
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		emit_signal("pause_pressed")
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton and event.pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_START and get_tree().paused and is_instance_valid(pause_overlay) and pause_overlay.visible:
		emit_signal("pause_pressed")
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M and not get_tree().paused:
		toggle_minimap()
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch:
		if event.pressed:
			show_touch_controls(true)
		if event.pressed and joy_touch_id == -1:
			joy_touch_id = event.index
			joy_active = true
			joy_center = event.position
			joy_base.position = joy_center
			joy_base.visible = true
			joy_vector = Vector2.ZERO
		elif not event.pressed and event.index == joy_touch_id:
			joy_touch_id = -1
			joy_active = false
			joy_base.visible = false
			joy_vector = Vector2.ZERO
	elif event is InputEventScreenDrag and event.index == joy_touch_id and joy_active:
		var delta: Vector2 = event.position - joy_center
		var dist := minf(delta.length(), 48.0)
		var dir := delta.normalized() if delta.length() > 1.0 else Vector2.ZERO
		joy_knob.position = dir * dist - Vector2(20, 20)
		joy_vector = dir * (dist / 48.0)
