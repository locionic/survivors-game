class_name GameHUD
extends CanvasLayer

signal shop_pressed
signal pause_pressed
signal return_lobby_pressed
signal retry_pressed
signal bim_pressed
signal aim_mode_toggled
signal weapon_drop_requested(slot_index: int)

var hp_bar: ProgressBar
var hp_lbl: Label
var xp_bar: ProgressBar
var noise_bar: ProgressBar
var noise_state_lbl: Label
var noise_value_lbl: Label
var noise_label: Label
var _noise_fill: StyleBoxFlat
var lv_lbl: Label
var wave_lbl: Label
var timer_lbl: Label
var kills_lbl: Label
var gold_lbl: Label
var combo_lbl: Label
var combo_sub_lbl: Label
var combo_bar: ProgressBar
var combo_box: VBoxContainer
var gun_slots_box: HBoxContainer
var weapon_slot_widgets: Array[Dictionary] = []
var radio_objective_icon: TextureRect
var radio_objective_lbl: Label
var _radio_icon_contact: String = ""
var mute_btn: Button
var aim_btn: Button
var aim_mouse_mode: bool = true
var pause_btn: Button
var bim_btn: Button
var dash_bar: ProgressBar
var dash_lbl: Label
var boss_panel: PanelContainer
var boss_bar: ProgressBar
var boss_lbl: Label
var _nav_overlay: Control
var _nav_markers: Array[Dictionary] = []

var end_overlay: PanelContainer
var end_title_lbl: Label
var end_stats_lbl: Label
var retry_btn: Button
var lobby_btn: Button

var joy_base: Control
var joy_knob: ColorRect
var joy_active: bool = false
var joy_touch_id: int = -1
var joy_center: Vector2 = Vector2.ZERO
var joy_vector: Vector2 = Vector2.ZERO
var _vignette_material: ShaderMaterial

func _ready() -> void:
	layer = 10
	_build_ui()
	GameData.gold_updated.connect(func(_t, rg): update_gold(rg))
	GameData.arsenal_updated.connect(func(w): update_guns(w))
	GameData.bim_updated.connect(func(bid, ch, mch): update_bim(bid, ch, mch))
	GameData.locale_changed.connect(func(_l):
		_refresh_static_labels()
		update_radio_objective()
	)

func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var vignette := ColorRect.new()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vignette_shader := Shader.new()
	vignette_shader.code = "shader_type canvas_item;\nuniform float intensity = 0.0;\nvoid fragment() {\n\tfloat edge_dist = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));\n\tfloat vignette = 1.0 - smoothstep(0.0, 0.26, edge_dist);\n\tfloat pulse = 0.76 + 0.24 * sin(TIME * 4.8);\n\tCOLOR = vec4(0.82, 0.025, 0.018, vignette * intensity * pulse);\n}"
	_vignette_material = ShaderMaterial.new()
	_vignette_material.shader = vignette_shader
	vignette.material = _vignette_material
	root.add_child(vignette)

	# Top HUD Bar
	var top_margin := MarginContainer.new()
	top_margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_margin.add_theme_constant_override("margin_left", 16)
	top_margin.add_theme_constant_override("margin_right", 10)
	top_margin.add_theme_constant_override("margin_top", 10)
	top_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_margin)

	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 8)
	top_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_margin.add_child(top_hb)

	# Left: HP + XP bars
	var bars_vb := VBoxContainer.new()
	bars_vb.custom_minimum_size = Vector2(280, 0)
	bars_vb.add_theme_constant_override("separation", 6)
	top_hb.add_child(bars_vb)

	hp_bar = ProgressBar.new()
	hp_bar.custom_minimum_size = Vector2(280, 22)
	hp_bar.show_percentage = false
	var hp_fill := StyleBoxFlat.new()
	hp_fill.bg_color = UITheme.CRIMSON
	hp_fill.set_corner_radius_all(5)
	hp_bar.add_theme_stylebox_override("fill", hp_fill)
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color("#111827")
	bar_bg.set_corner_radius_all(5)
	hp_bar.add_theme_stylebox_override("background", bar_bg)
	bars_vb.add_child(hp_bar)

	hp_lbl = Label.new()
	hp_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hp_lbl.add_theme_font_size_override("font_size", 12)
	if UITheme.bold_font():
		hp_lbl.add_theme_font_override("font", UITheme.bold_font())
	hp_bar.add_child(hp_lbl)

	var xp_hb := HBoxContainer.new()
	xp_hb.add_theme_constant_override("separation", 8)
	bars_vb.add_child(xp_hb)

	lv_lbl = Label.new()
	lv_lbl.text = "LV 1"
	lv_lbl.add_theme_font_size_override("font_size", 13)
	lv_lbl.add_theme_color_override("font_color", UITheme.CYAN)
	if UITheme.bold_font():
		lv_lbl.add_theme_font_override("font", UITheme.bold_font())
	xp_hb.add_child(lv_lbl)

	xp_bar = ProgressBar.new()
	xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xp_bar.custom_minimum_size = Vector2(0, 9)
	xp_bar.show_percentage = false
	var xp_fill := StyleBoxFlat.new()
	xp_fill.bg_color = UITheme.CYAN
	xp_fill.set_corner_radius_all(4)
	xp_bar.add_theme_stylebox_override("fill", xp_fill)
	var xp_track := StyleBoxFlat.new()
	xp_track.bg_color = Color("#0B111B")
	xp_track.border_color = Color("#64748B")
	xp_track.set_border_width_all(1)
	xp_track.set_corner_radius_all(4)
	xp_bar.add_theme_stylebox_override("background", xp_track)
	xp_hb.add_child(xp_bar)

	var noise_hb := HBoxContainer.new()
	noise_hb.add_theme_constant_override("separation", 6)
	bars_vb.add_child(noise_hb)
	noise_label = Label.new()
	noise_label.text = GameData.t("NOISE", "TIẾNG ĐỘNG")
	noise_label.custom_minimum_size = Vector2(58, 0)
	noise_label.add_theme_font_size_override("font_size", 10)
	noise_label.add_theme_color_override("font_color", UITheme.MUTED)
	noise_hb.add_child(noise_label)
	noise_bar = ProgressBar.new()
	noise_bar.custom_minimum_size = Vector2(126, 8)
	noise_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	noise_bar.max_value = 100.0
	noise_bar.show_percentage = false
	_noise_fill = StyleBoxFlat.new()
	_noise_fill.bg_color = UITheme.GREEN
	_noise_fill.set_corner_radius_all(3)
	noise_bar.add_theme_stylebox_override("fill", _noise_fill)
	noise_hb.add_child(noise_bar)
	noise_value_lbl = Label.new()
	noise_value_lbl.custom_minimum_size = Vector2(32, 0)
	noise_value_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	noise_value_lbl.add_theme_font_size_override("font_size", 9)
	noise_value_lbl.add_theme_color_override("font_color", UITheme.TEXT)
	noise_hb.add_child(noise_value_lbl)
	noise_state_lbl = Label.new()
	noise_state_lbl.custom_minimum_size = Vector2(46, 0)
	noise_state_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	noise_state_lbl.add_theme_font_size_override("font_size", 10)
	noise_hb.add_child(noise_state_lbl)
	update_noise(GameData.noiseRating)

	var objective_panel := PanelContainer.new()
	objective_panel.custom_minimum_size = Vector2(280, 25)
	var objective_style := StyleBoxFlat.new()
	objective_style.bg_color = Color(0.03, 0.06, 0.09, 0.82)
	objective_style.border_color = Color("#3B4B5F")
	objective_style.set_border_width_all(1)
	objective_style.set_corner_radius_all(6)
	objective_style.content_margin_left = 6
	objective_style.content_margin_right = 6
	objective_style.content_margin_top = 2
	objective_style.content_margin_bottom = 2
	objective_panel.add_theme_stylebox_override("panel", objective_style)
	bars_vb.add_child(objective_panel)

	var objective_row := HBoxContainer.new()
	objective_row.add_theme_constant_override("separation", 6)
	objective_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	objective_panel.add_child(objective_row)

	radio_objective_icon = TextureRect.new()
	radio_objective_icon.custom_minimum_size = Vector2(18, 18)
	radio_objective_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	radio_objective_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	objective_row.add_child(radio_objective_icon)

	radio_objective_lbl = Label.new()
	radio_objective_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	radio_objective_lbl.add_theme_font_size_override("font_size", 12)
	radio_objective_lbl.add_theme_color_override("font_color", UITheme.TEXT)
	objective_row.add_child(radio_objective_lbl)

	# Center: Wave + Timer
	var center_vb := VBoxContainer.new()
	center_vb.set_anchors_preset(Control.PRESET_TOP_LEFT)
	center_vb.position = Vector2(296, 8)
	center_vb.size = Vector2(228, 58)
	center_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	center_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center_vb)

	wave_lbl = Label.new()
	wave_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wave_lbl.add_theme_font_size_override("font_size", 14)
	wave_lbl.add_theme_color_override("font_color", UITheme.AMBER)
	if UITheme.bold_font():
		wave_lbl.add_theme_font_override("font", UITheme.bold_font())
	center_vb.add_child(wave_lbl)

	timer_lbl = Label.new()
	timer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	timer_lbl.add_theme_font_size_override("font_size", 24)
	timer_lbl.add_theme_color_override("font_color", UITheme.TEXT)
	if UITheme.bold_font():
		timer_lbl.add_theme_font_override("font", UITheme.bold_font())
	center_vb.add_child(timer_lbl)

	# Right: Scrap, Kills, Mute, Pause
	var right_hb := HBoxContainer.new()
	right_hb.name = "CombatHeaderControls"
	right_hb.custom_minimum_size = Vector2(270, 36)
	right_hb.alignment = BoxContainer.ALIGNMENT_END
	right_hb.add_theme_constant_override("separation", 2)
	right_hb.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right_hb.offset_left = -280
	right_hb.offset_right = -10
	right_hb.offset_top = 46
	right_hb.offset_bottom = 82
	root.add_child(right_hb)

	gold_lbl = Label.new()
	gold_lbl.custom_minimum_size = Vector2(112, 0)
	gold_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	gold_lbl.add_theme_font_size_override("font_size", 12)
	gold_lbl.add_theme_color_override("font_color", UITheme.AMBER)
	if UITheme.bold_font():
		gold_lbl.add_theme_font_override("font", UITheme.bold_font())
	right_hb.add_child(gold_lbl)

	kills_lbl = Label.new()
	kills_lbl.custom_minimum_size = Vector2(92, 0)
	kills_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	kills_lbl.add_theme_font_size_override("font_size", 12)
	kills_lbl.add_theme_color_override("font_color", Color("#E2E8F0"))
	right_hb.add_child(kills_lbl)

	combo_box = VBoxContainer.new()
	combo_box.custom_minimum_size = Vector2(52, 35)
	combo_box.alignment = BoxContainer.ALIGNMENT_CENTER
	combo_box.add_theme_constant_override("separation", 0)
	combo_box.visible = false
	right_hb.add_child(combo_box)

	combo_lbl = Label.new()
	combo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	combo_lbl.add_theme_font_size_override("font_size", 16)
	combo_lbl.add_theme_color_override("font_color", UITheme.AMBER)
	if UITheme.bold_font():
		combo_lbl.add_theme_font_override("font", UITheme.bold_font())
	combo_box.add_child(combo_lbl)

	combo_sub_lbl = Label.new()
	combo_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	combo_sub_lbl.add_theme_font_size_override("font_size", 11)
	combo_sub_lbl.add_theme_color_override("font_color", UITheme.MUTED)
	combo_box.add_child(combo_sub_lbl)

	combo_bar = ProgressBar.new()
	combo_bar.custom_minimum_size = Vector2(48, 3)
	combo_bar.max_value = 3.2
	combo_bar.show_percentage = false
	combo_bar.add_theme_stylebox_override("fill", xp_fill)
	combo_bar.add_theme_stylebox_override("background", bar_bg)
	combo_box.add_child(combo_bar)

	aim_btn = Button.new()
	aim_btn.name = "AimModeButton"
	aim_btn.custom_minimum_size = Vector2(98, 36)
	aim_btn.add_theme_font_size_override("font_size", 10)
	UITheme.style_button(aim_btn, UITheme.CARD_BG, UITheme.CYAN, UITheme.TEXT)
	_style_header_button(aim_btn)
	aim_btn.pressed.connect(func(): emit_signal("aim_mode_toggled"))
	_position_header_button(aim_btn, 98, 166)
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
	_position_header_button(mute_btn, 76, 84)
	root.add_child(mute_btn)

	pause_btn = Button.new()
	pause_btn.name = "PauseButton"
	pause_btn.custom_minimum_size = Vector2(68, 36)
	pause_btn.add_theme_font_size_override("font_size", 10)
	UITheme.style_button(pause_btn, UITheme.CARD_BG, UITheme.BORDER, UITheme.TEXT)
	_style_header_button(pause_btn)
	pause_btn.pressed.connect(func(): emit_signal("pause_pressed"))
	_position_header_button(pause_btn, 68, 10)
	root.add_child(pause_btn)

	# Compact six-slot weapon bar, independent of the action controls.
	gun_slots_box = HBoxContainer.new()
	gun_slots_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	gun_slots_box.offset_left = -150
	gun_slots_box.offset_right = 150
	gun_slots_box.offset_top = -72
	gun_slots_box.offset_bottom = -24
	gun_slots_box.alignment = BoxContainer.ALIGNMENT_CENTER
	gun_slots_box.add_theme_constant_override("separation", 6)
	gun_slots_box.mouse_filter = Control.MOUSE_FILTER_PASS
	root.add_child(gun_slots_box)
	for slot_idx in range(GameData.MAX_WEAPON_SLOTS):
		var slot_panel := PanelContainer.new()
		slot_panel.custom_minimum_size = Vector2(44, 44)
		slot_panel.mouse_filter = Control.MOUSE_FILTER_STOP
		slot_panel.add_theme_stylebox_override("panel", _weapon_slot_style(UITheme.BORDER))
		gun_slots_box.add_child(slot_panel)

		var slot_root := Control.new()
		slot_root.set_anchors_preset(Control.PRESET_FULL_RECT)
		slot_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_panel.add_child(slot_root)

		var weapon_icon := TextureRect.new()
		weapon_icon.set_anchors_preset(Control.PRESET_FULL_RECT)
		weapon_icon.offset_left = 6
		weapon_icon.offset_top = 6
		weapon_icon.offset_right = -6
		weapon_icon.offset_bottom = -6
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
		index_lbl.position = Vector2(2, 0)
		index_lbl.add_theme_font_size_override("font_size", 9)
		index_lbl.add_theme_color_override("font_color", Color("#CBD5E1"))
		index_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_root.add_child(index_lbl)

		var tier_lbl := Label.new()
		tier_lbl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		tier_lbl.offset_left = -18
		tier_lbl.offset_top = -13
		tier_lbl.offset_right = -2
		tier_lbl.offset_bottom = -1
		tier_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		tier_lbl.add_theme_font_size_override("font_size", 9)
		tier_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_root.add_child(tier_lbl)

		var empty_lbl := Label.new()
		empty_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty_lbl.add_theme_font_size_override("font_size", 18)
		empty_lbl.add_theme_color_override("font_color", Color("#64748B"))
		empty_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		empty_lbl.text = "+"
		slot_root.add_child(empty_lbl)

		weapon_slot_widgets.append({
			"panel": slot_panel, "icon": weapon_icon, "overlay": cooldown_overlay,
			"index": index_lbl, "tier": tier_lbl, "empty": empty_lbl
		})
		slot_panel.gui_input.connect(func(event: InputEvent):
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
				emit_signal("weapon_drop_requested", slot_idx)
				slot_panel.accept_event()
		)

	bim_btn = Button.new()
	bim_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	bim_btn.offset_left = -184
	bim_btn.offset_right = -14
	bim_btn.offset_top = -68
	bim_btn.offset_bottom = -14
	bim_btn.custom_minimum_size = Vector2(170, 54)
	UITheme.style_button(bim_btn, Color("#3B1717"), UITheme.CRIMSON, UITheme.AMBER)
	bim_btn.pressed.connect(func(): emit_signal("bim_pressed"))
	root.add_child(bim_btn)

	# Compact Dash Cooldown Badge next to BIM button
	var dash_box := PanelContainer.new()
	dash_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	dash_box.offset_left = -138
	dash_box.offset_right = -14
	dash_box.offset_top = -124
	dash_box.offset_bottom = -74
	dash_box.custom_minimum_size = Vector2(124, 50)
	dash_box.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.CARD_BG, UITheme.CYAN, 8, 2))
	dash_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dash_box)

	var dash_vb := VBoxContainer.new()
	dash_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	dash_vb.add_theme_constant_override("separation", 4)
	dash_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dash_box.add_child(dash_vb)

	dash_lbl = Label.new()
	dash_lbl.text = "DASH: READY"
	dash_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dash_lbl.add_theme_font_size_override("font_size", 11)
	dash_lbl.add_theme_color_override("font_color", UITheme.CYAN)
	if UITheme.bold_font():
		dash_lbl.add_theme_font_override("font", UITheme.bold_font())
	dash_vb.add_child(dash_lbl)

	dash_bar = ProgressBar.new()
	dash_bar.custom_minimum_size = Vector2(96, 10)
	dash_bar.show_percentage = false
	dash_bar.max_value = 1.0
	dash_bar.value = 1.0
	var df := StyleBoxFlat.new()
	df.bg_color = UITheme.CYAN
	df.set_corner_radius_all(3)
	dash_bar.add_theme_stylebox_override("fill", df)
	dash_bar.add_theme_stylebox_override("background", bar_bg)
	dash_vb.add_child(dash_bar)

	# Top-Center Boss HP Bar
	boss_panel = PanelContainer.new()
	boss_panel.visible = false
	boss_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	boss_panel.offset_left = -220
	boss_panel.offset_right = 220
	boss_panel.offset_top = 84
	boss_panel.offset_bottom = 132
	boss_panel.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.PANEL_BG, UITheme.CRIMSON, 8, 2))
	boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(boss_panel)

	var boss_vb := VBoxContainer.new()
	boss_vb.add_theme_constant_override("separation", 4)
	boss_panel.add_child(boss_vb)

	boss_lbl = Label.new()
	boss_lbl.text = "BIO-TITAN"
	boss_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_lbl.add_theme_font_size_override("font_size", 12)
	boss_lbl.add_theme_color_override("font_color", UITheme.CRIMSON)
	if UITheme.bold_font():
		boss_lbl.add_theme_font_override("font", UITheme.bold_font())
	boss_vb.add_child(boss_lbl)

	boss_bar = ProgressBar.new()
	boss_bar.custom_minimum_size = Vector2(400, 14)
	boss_bar.show_percentage = false
	var bf := StyleBoxFlat.new()
	bf.bg_color = UITheme.CRIMSON
	bf.set_corner_radius_all(4)
	boss_bar.add_theme_stylebox_override("fill", bf)
	boss_bar.add_theme_stylebox_override("background", bar_bg)
	boss_vb.add_child(boss_bar)

	# Edge-of-screen Directional Arrows Overlay (Supply Drops & Safehouse)
	_nav_overlay = Control.new()
	_nav_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_nav_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nav_overlay.draw.connect(_draw_nav_arrows)
	root.add_child(_nav_overlay)

	# End Run Overlay (Victory / Game Over)
	end_overlay = PanelContainer.new()
	end_overlay.visible = false
	end_overlay.custom_minimum_size = Vector2(460, 290)
	end_overlay.set_anchors_preset(Control.PRESET_CENTER)
	end_overlay.offset_left = -230
	end_overlay.offset_right = 230
	end_overlay.offset_top = -145
	end_overlay.offset_bottom = 145
	end_overlay.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.PANEL_BG, UITheme.AMBER, 12, 3))
	root.add_child(end_overlay)

	var end_vb := VBoxContainer.new()
	end_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	end_vb.add_theme_constant_override("separation", 14)
	end_overlay.add_child(end_vb)

	end_title_lbl = Label.new()
	end_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_title_lbl.add_theme_font_size_override("font_size", 28)
	if UITheme.bold_font():
		end_title_lbl.add_theme_font_override("font", UITheme.bold_font())
	end_vb.add_child(end_title_lbl)

	end_stats_lbl = Label.new()
	end_stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_stats_lbl.add_theme_font_size_override("font_size", 15)
	end_stats_lbl.add_theme_color_override("font_color", UITheme.TEXT)
	end_vb.add_child(end_stats_lbl)

	var end_hb := HBoxContainer.new()
	end_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	end_hb.add_theme_constant_override("separation", 12)
	end_vb.add_child(end_hb)

	retry_btn = Button.new()
	retry_btn.custom_minimum_size = Vector2(160, 46)
	UITheme.style_button(retry_btn, UITheme.GREEN, Color("#15803D"), Color("#052E16"))
	retry_btn.pressed.connect(func(): emit_signal("retry_pressed"))
	end_hb.add_child(retry_btn)

	lobby_btn = Button.new()
	lobby_btn.custom_minimum_size = Vector2(160, 46)
	UITheme.style_button(lobby_btn, UITheme.CARD_BG, UITheme.BORDER, UITheme.TEXT)
	lobby_btn.pressed.connect(func(): emit_signal("return_lobby_pressed"))
	end_hb.add_child(lobby_btn)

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

	_refresh_static_labels()

func _refresh_static_labels() -> void:
	if is_instance_valid(noise_label):
		noise_label.text = GameData.t("NOISE", "TIẾNG ĐỘNG")
	mute_btn.text = GameData.t("MUTED", "TẮT ÂM") if SoundFX.is_muted else GameData.t("SFX ON", "ÂM BẬT")
	aim_btn.text = GameData.t("AIM: MOUSE", "NGẮM: CHUỘT") if aim_mouse_mode else GameData.t("AIM: AUTO", "NGẮM: TỰ ĐỘNG")
	aim_btn.tooltip_text = GameData.t("Aim mode: Mouse", "Chế độ ngắm: Chuột") if aim_mouse_mode else GameData.t("Aim mode: Auto", "Chế độ ngắm: Tự động")
	pause_btn.text = GameData.t("RESUME", "TIẾP TỤC") if get_tree().paused else GameData.t("PAUSE", "TẠM DỪNG")
	retry_btn.text = GameData.t("PLAY AGAIN", "CHƠI LẠI")
	lobby_btn.text = GameData.t("MAIN LOBBY", "VỀ SẢNH")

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

func update_hp(cur: float, max_hp: float) -> void:
	hp_bar.max_value = max_hp
	hp_bar.value = cur
	hp_lbl.text = "%d / %d HP" % [int(ceil(cur)), int(ceil(max_hp))]
	if _vignette_material:
		var hp_ratio := cur / maxf(1.0, max_hp)
		_vignette_material.set_shader_parameter("intensity", clampf((0.35 - hp_ratio) / 0.25, 0.0, 1.0) * 0.7)

func update_aim_mode(mouse_aim: bool) -> void:
	aim_mouse_mode = mouse_aim
	_refresh_static_labels()

func update_xp(cur: float, req: float, lv: int) -> void:
	xp_bar.max_value = req
	xp_bar.value = cur
	lv_lbl.text = "LV %d" % lv

func update_wave(wave_num: int, time_left: float) -> void:
	wave_lbl.text = GameData.t("WAVE %d / %d", "ĐỢT %d / %d") % [wave_num, GameData.MAX_WAVES]
	timer_lbl.text = "%ds" % int(ceil(maxf(0.0, time_left)))
	timer_lbl.add_theme_color_override("font_color", UITheme.TEXT)

func update_phase(phase: String, wave_num: int, time_left: float) -> void:
	match phase:
		"scavenge":
			wave_lbl.text = GameData.t("NIGHT %d — SCAVENGE", "ĐÊM %d — LỤC SOÁT") % wave_num
			timer_lbl.text = GameData.t("SCAVENGE • %ds", "LỤC SOÁT • %ds") % int(ceil(maxf(0.0, time_left)))
			timer_lbl.add_theme_color_override("font_color", UITheme.CYAN)
		"horde":
			wave_lbl.text = GameData.t("NIGHT %d — HORDE NIGHT", "ĐÊM %d — BẦY TRÀN TỚI") % wave_num
			timer_lbl.text = GameData.t("HORDE • %ds", "BẦY ZOMBIE • %ds") % int(ceil(maxf(0.0, time_left)))
			timer_lbl.add_theme_color_override("font_color", UITheme.CRIMSON)
		"clear":
			wave_lbl.text = GameData.t("NIGHT %d — CLEAR THE STRAGGLERS", "ĐÊM %d — DỌN SẠCH ZOMBIE") % wave_num
			timer_lbl.text = GameData.t("%d INFECTED LEFT", "CÒN %d ZOMBIE") % int(time_left)
			timer_lbl.add_theme_color_override("font_color", UITheme.AMBER)

func update_wave_overtime(wave_num: int) -> void:
	wave_lbl.text = GameData.t("WAVE %d — OVERTIME", "ĐỢT %d — BÙ GIỜ") % wave_num
	timer_lbl.text = GameData.t("DEFEAT THE BOSS!", "HẠ GỤC TRÙM!")
	timer_lbl.add_theme_color_override("font_color", UITheme.CRIMSON)

func update_boss_bar(active: bool, cur: float, max_hp: float) -> void:
	if not boss_panel:
		return
	boss_panel.visible = active
	if active:
		boss_bar.max_value = max_hp
		boss_bar.value = cur
		boss_lbl.text = "BIO-TITAN  —  %d / %d" % [int(ceil(cur)), int(ceil(max_hp))]

func update_dash(cd: float, max_cd: float) -> void:
	if not dash_bar or not dash_lbl:
		return
	var ratio := clampf(1.0 - cd / maxf(0.01, max_cd), 0.0, 1.0)
	dash_bar.value = ratio
	if cd <= 0.01:
		dash_lbl.text = GameData.t("DASH: READY", "LƯỚT: SẴN")
		dash_lbl.add_theme_color_override("font_color", UITheme.CYAN)
	else:
		dash_lbl.text = GameData.t("DASH: %.1fs", "LƯỚT: %.1fs") % cd
		dash_lbl.add_theme_color_override("font_color", UITheme.MUTED)

func update_nav_markers(markers: Array[Dictionary]) -> void:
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
		var lbl_txt: String = m["label"]
		var edge_pos: Vector2 = edge_positions[i]
		var perp := Vector2(-dir.y, dir.x)
		var pts := PackedVector2Array([
			edge_pos + dir * 13.0,
			edge_pos - dir * 7.0 + perp * 8.0,
			edge_pos - dir * 7.0 - perp * 8.0
		])
		_nav_overlay.draw_colored_polygon(pts, col)
		if UITheme.bold_font():
			_nav_overlay.draw_string(UITheme.bold_font(), edge_pos + Vector2(-75, 20), lbl_txt, HORIZONTAL_ALIGNMENT_CENTER, 150, 10, col)

func _get_nav_marker_positions(viewport_size: Vector2) -> Array[Vector2]:
	var positions: Array[Vector2] = []
	var sides: Array[String] = []
	var center := viewport_size * 0.5
	for marker in _nav_markers:
		var dir: Vector2 = marker["dir"]
		var edge_pos := center + dir * Vector2(viewport_size.x * 0.43, viewport_size.y * 0.39)
		edge_pos.x = clampf(edge_pos.x, 80.0, viewport_size.x - 80.0)
		edge_pos.y = clampf(edge_pos.y, 36.0, viewport_size.y - 36.0)
		positions.append(edge_pos)
		if absf(dir.x) >= absf(dir.y):
			sides.append("left" if dir.x < 0.0 else "right")
		else:
			sides.append("top" if dir.y < 0.0 else "bottom")

	for side in ["left", "right", "top", "bottom"]:
		var group: Array[int] = []
		for i in range(_nav_markers.size()):
			var marker: Dictionary = _nav_markers[i]
			var label := str(marker.get("label", ""))
			var is_rescue := str(marker.get("kind", "")) == "rescue" or label.begins_with("RESCUE:") or label.begins_with("GIẢI CỨU:")
			if is_rescue and sides[i] == side:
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
			current_position.y = maxf(current_position.y, previous_position.y + 24.0)
			positions[current_index] = current_position
		if not group.is_empty():
			var overflow := positions[group.back()].y - (viewport_size.y - 36.0)
			if overflow > 0.0:
				for index in group:
					var adjusted_position: Vector2 = positions[index]
					adjusted_position.y -= overflow
					positions[index] = adjusted_position
	return positions

func update_kills(k: int) -> void:
	kills_lbl.text = GameData.t("KILLS: %d", "HẠ: %d") % k

func update_noise(rating: float) -> void:
	if not is_instance_valid(noise_bar) or not is_instance_valid(noise_state_lbl):
		return
	noise_bar.value = clampf(rating, 0.0, 100.0)
	noise_value_lbl.text = "%d%%" % int(round(noise_bar.value))
	var state_color := UITheme.GREEN
	if rating >= 75.0:
		state_color = UITheme.CRIMSON
		var pulse := 0.7 + 0.3 * sin(float(Time.get_ticks_msec()) * 0.008)
		state_color.a = pulse
	elif rating >= 35.0:
		state_color = UITheme.AMBER
	_noise_fill.bg_color = state_color
	noise_state_lbl.text = GameData.t("SWARM", "BẦY ĐÀN") if rating >= 75.0 else (GameData.t("ALERT", "CẢNH GIÁC") if rating >= 35.0 else GameData.t("QUIET", "YÊN LẶNG"))
	noise_state_lbl.add_theme_color_override("font_color", state_color)

func update_combo(combo: int, time_left: float = 0.0) -> void:
	combo_box.visible = combo >= 3
	if combo < 3:
		return
	combo_lbl.text = "%dx" % combo
	combo_lbl.add_theme_color_override("font_color", UITheme.CRIMSON if combo >= 30 else (UITheme.AMBER if combo >= 12 else UITheme.CYAN))
	combo_sub_lbl.text = GameData.t("COMBO", "LIÊN SÁT")
	combo_bar.value = clampf(time_left, 0.0, 3.2)

func update_radio_objective() -> void:
	if not is_instance_valid(radio_objective_lbl):
		return
	var npc: Dictionary = GameData.CAMP_NPCS[0]
	for contact in GameData.CAMP_NPCS:
		if contact["id"] == GameData.active_radio_contact:
			npc = contact
			break
	var progress := mini(GameData.get_quest_progress(npc["id"]), int(npc["goal"]))
	radio_objective_lbl.text = "%s: %d/%d" % [GameData.t(npc["short_quest_en"], npc["short_quest_vi"]), progress, int(npc["goal"])]
	if _radio_icon_contact != npc["id"]:
		_radio_icon_contact = npc["id"]
		var icon_paths := {
			"maya": "res://assets/textures/loot_crate.png",
			"ren": "res://assets/textures/frag_grenade.png",
			"cole": "res://assets/textures/zombie_walker.png",
			"lin": "res://assets/textures/airdrop_crate.png"
		}
		var icon_path: String = icon_paths.get(npc["id"], "res://assets/textures/loot_crate.png")
		radio_objective_icon.texture = load(icon_path) if ResourceLoader.exists(icon_path) else null

func _weapon_slot_style(border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.05, 0.075, 0.88)
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 1
	style.content_margin_right = 1
	style.content_margin_top = 1
	style.content_margin_bottom = 1
	return style

func update_gold(rg: int) -> void:
	gold_lbl.text = GameData.t("SCRAP: %d", "PHẾ: %d") % rg

func update_extraction(time_left: float, inside: bool) -> void:
	wave_lbl.text = GameData.t("EXTRACTION LZ ACTIVE", "ĐIỂM GIẢI CỨU ĐANG MỞ")
	if inside:
		timer_lbl.text = GameData.t("HOLD LZ: %.1fs", "GIỮ VỊ TRÍ: %.1fs") % maxf(0.0, time_left)
		timer_lbl.add_theme_color_override("font_color", UITheme.GREEN)
	else:
		timer_lbl.text = GameData.t("REACH LZ! (%.1fs)", "CHẠY TỚI LZ! (%.1fs)") % maxf(0.0, time_left)
		timer_lbl.add_theme_color_override("font_color", UITheme.AMBER)

func update_bim(bim_id: String, charges: int, max_charges: int) -> void:
	if not bim_btn:
		return
	var bdata: Dictionary = GameData.BIMS.get(bim_id, GameData.BIMS["molotov"])
	var bname := GameData.t(bdata["name_en"], bdata["name_vi"])
	bim_btn.text = "%s [E]\n%d / %d" % [bname, charges, max_charges]
	bim_btn.disabled = charges <= 0

func update_guns(weapons: Array) -> void:
	for i in range(weapon_slot_widgets.size()):
		var widget: Dictionary = weapon_slot_widgets[i]
		var has_weapon := i < weapons.size()
		var icon: TextureRect = widget["icon"]
		var tier_lbl: Label = widget["tier"]
		var empty_lbl: Label = widget["empty"]
		var overlay: ColorRect = widget["overlay"]
		overlay.visible = false
		if has_weapon:
			var weapon: Dictionary = weapons[i]
			var weapon_id: String = weapon["id"]
			var tier := int(weapon.get("tier", 1))
			var weapon_data: Dictionary = GameData.WEAPONS[weapon_id]
			var border := UITheme.TIER_COLORS[clampi(tier - 1, 0, UITheme.TIER_COLORS.size() - 1)]
			icon.texture = load(weapon_data["texture"]) if ResourceLoader.exists(weapon_data["texture"]) else null
			tier_lbl.text = "T%d" % tier
			tier_lbl.add_theme_color_override("font_color", border)
			tier_lbl.visible = true
			empty_lbl.visible = false
			(widget["panel"] as PanelContainer).add_theme_stylebox_override("panel", _weapon_slot_style(border))
		else:
			icon.texture = null
			tier_lbl.visible = false
			empty_lbl.visible = true
			(widget["panel"] as PanelContainer).add_theme_stylebox_override("panel", _weapon_slot_style(UITheme.BORDER))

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

func show_end_screen(victory: bool) -> void:
	end_overlay.visible = true
	end_title_lbl.text = GameData.t("OUTBREAK CLEARED!", "CHIẾN THẮNG!") if victory else GameData.t("OPERATOR DOWN", "HY SINH")
	end_title_lbl.add_theme_color_override("font_color", UITheme.GREEN if victory else UITheme.CRIMSON)
	end_stats_lbl.text = GameData.t(
		"Wave Reached: %d / %d\nZombies Eliminated: %d\nScrap Salvaged: %d",
		"Đợt Đạt Được: %d / %d\nZombie Tiêu Diệt: %d\nPhế Liệu Thu Được: %d"
	) % [GameData.current_wave, GameData.MAX_WAVES, GameData.run_kills, GameData.run_gold]
	_refresh_static_labels()

func hide_end_screen() -> void:
	end_overlay.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if not visible or end_overlay.visible:
		return
	if event is InputEventScreenTouch:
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
