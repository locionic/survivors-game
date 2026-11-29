class_name GameHUD
extends CanvasLayer

signal shop_pressed
signal pause_pressed
signal return_lobby_pressed
signal retry_pressed
signal bim_pressed
signal aim_mode_toggled

var hp_bar: ProgressBar
var hp_lbl: Label
var xp_bar: ProgressBar
var lv_lbl: Label
var wave_lbl: Label
var timer_lbl: Label
var kills_lbl: Label
var gold_lbl: Label
var combo_lbl: Label
var gun_slots_box: HBoxContainer
var mute_btn: Button
var aim_btn: Button
var aim_mouse_mode: bool = true
var shop_btn: Button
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
	GameData.locale_changed.connect(func(_l): _refresh_static_labels())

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
	top_margin.add_theme_constant_override("margin_right", 16)
	top_margin.add_theme_constant_override("margin_top", 10)
	top_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_margin)

	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 14)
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
	xp_bar.custom_minimum_size = Vector2(0, 12)
	xp_bar.show_percentage = false
	var xp_fill := StyleBoxFlat.new()
	xp_fill.bg_color = UITheme.CYAN
	xp_fill.set_corner_radius_all(4)
	xp_bar.add_theme_stylebox_override("fill", xp_fill)
	xp_bar.add_theme_stylebox_override("background", bar_bg)
	xp_hb.add_child(xp_bar)

	# Center: Wave + Timer
	var center_vb := VBoxContainer.new()
	center_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	top_hb.add_child(center_vb)

	wave_lbl = Label.new()
	wave_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wave_lbl.add_theme_font_size_override("font_size", 16)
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
	right_hb.add_theme_constant_override("separation", 10)
	top_hb.add_child(right_hb)

	gold_lbl = Label.new()
	gold_lbl.add_theme_font_size_override("font_size", 16)
	gold_lbl.add_theme_color_override("font_color", UITheme.AMBER)
	if UITheme.bold_font():
		gold_lbl.add_theme_font_override("font", UITheme.bold_font())
	right_hb.add_child(gold_lbl)

	kills_lbl = Label.new()
	kills_lbl.add_theme_font_size_override("font_size", 15)
	kills_lbl.add_theme_color_override("font_color", UITheme.MUTED)
	right_hb.add_child(kills_lbl)

	combo_lbl = Label.new()
	combo_lbl.visible = false
	combo_lbl.add_theme_font_size_override("font_size", 17)
	combo_lbl.add_theme_color_override("font_color", UITheme.AMBER)
	if UITheme.bold_font():
		combo_lbl.add_theme_font_override("font", UITheme.bold_font())
	right_hb.add_child(combo_lbl)

	aim_btn = Button.new()
	aim_btn.custom_minimum_size = Vector2(92, 36)
	UITheme.style_button(aim_btn, UITheme.CARD_BG, UITheme.CYAN, UITheme.TEXT)
	aim_btn.pressed.connect(func(): emit_signal("aim_mode_toggled"))
	right_hb.add_child(aim_btn)

	mute_btn = Button.new()
	mute_btn.custom_minimum_size = Vector2(68, 36)
	UITheme.style_button(mute_btn, UITheme.CARD_BG, UITheme.BORDER, UITheme.TEXT)
	mute_btn.pressed.connect(func():
		SoundFX.toggle_mute()
		_refresh_static_labels()
	)
	right_hb.add_child(mute_btn)

	pause_btn = Button.new()
	pause_btn.custom_minimum_size = Vector2(74, 36)
	UITheme.style_button(pause_btn, UITheme.CARD_BG, UITheme.BORDER, UITheme.TEXT)
	pause_btn.pressed.connect(func(): emit_signal("pause_pressed"))
	right_hb.add_child(pause_btn)

	# Bottom Gun Loadout Bar (6 Slots)
	var bot_margin := MarginContainer.new()
	bot_margin.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_margin.add_theme_constant_override("margin_bottom", 12)
	bot_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bot_margin)

	var bot_hb := HBoxContainer.new()
	bot_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	bot_hb.add_theme_constant_override("separation", 14)
	bot_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_margin.add_child(bot_hb)

	gun_slots_box = HBoxContainer.new()
	gun_slots_box.alignment = BoxContainer.ALIGNMENT_CENTER
	gun_slots_box.add_theme_constant_override("separation", 8)
	gun_slots_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_hb.add_child(gun_slots_box)

	bim_btn = Button.new()
	bim_btn.custom_minimum_size = Vector2(180, 54)
	UITheme.style_button(bim_btn, Color("#3B1717"), UITheme.CRIMSON, UITheme.AMBER)
	bim_btn.pressed.connect(func(): emit_signal("bim_pressed"))
	bot_hb.add_child(bim_btn)

	# Compact Dash Cooldown Badge next to BIM button
	var dash_box := PanelContainer.new()
	dash_box.custom_minimum_size = Vector2(124, 54)
	dash_box.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.CARD_BG, UITheme.CYAN, 8, 2))
	dash_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_hb.add_child(dash_box)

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
	boss_panel.offset_top = 74
	boss_panel.offset_bottom = 122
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
	if shop_btn:
		shop_btn.visible = false
	mute_btn.text = GameData.t("MUTED", "TẮT ÂM") if SoundFX.is_muted else GameData.t("SFX ON", "ÂM BẬT")
	aim_btn.text = GameData.t("AIM: MOUSE", "NGẮM: CHUỘT") if aim_mouse_mode else GameData.t("AIM: AUTO", "NGẮM: TỰ ĐỘNG")
	pause_btn.text = GameData.t("RESUME", "TIẾP TỤC") if get_tree().paused else GameData.t("PAUSE", "TẠM DỪNG")
	retry_btn.text = GameData.t("PLAY AGAIN", "CHƠI LẠI")
	lobby_btn.text = GameData.t("MAIN LOBBY", "VỀ SẢNH")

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
	var center := vp * 0.5
	for m in _nav_markers:
		var dir: Vector2 = m["dir"]
		var col: Color = m["color"]
		var lbl_txt: String = m["label"]
		var edge_pos := center + dir * Vector2(vp.x * 0.43, vp.y * 0.39)
		var perp := Vector2(-dir.y, dir.x)
		var pts := PackedVector2Array([
			edge_pos + dir * 13.0,
			edge_pos - dir * 7.0 + perp * 8.0,
			edge_pos - dir * 7.0 - perp * 8.0
		])
		_nav_overlay.draw_colored_polygon(pts, col)
		if UITheme.bold_font():
			_nav_overlay.draw_string(UITheme.bold_font(), edge_pos + Vector2(-24, 20), lbl_txt, HORIZONTAL_ALIGNMENT_CENTER, 48, 10, col)

func update_kills(k: int) -> void:
	kills_lbl.text = GameData.t("KILLS: %d", "HẠ: %d") % k

func update_combo(combo: int) -> void:
	if combo >= 3:
		combo_lbl.visible = true
		var tag := ""
		if combo >= 30:
			tag = GameData.t(" RAMPAGE!", " CUỒNG NỘ!")
			combo_lbl.add_theme_color_override("font_color", UITheme.CRIMSON)
		elif combo >= 12:
			tag = GameData.t(" ON FIRE!", " BÙNG CHÁY!")
			combo_lbl.add_theme_color_override("font_color", UITheme.AMBER)
		else:
			combo_lbl.add_theme_color_override("font_color", UITheme.CYAN)
		combo_lbl.text = "%dx%s" % [combo, tag]
	else:
		combo_lbl.visible = false

func update_gold(rg: int) -> void:
	gold_lbl.text = GameData.t("SCRAP: %d", "PHẾ LIỆU: %d") % rg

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
	var bdata: Dictionary = GameData.BIMS.get(bim_id, GameData.BIMS["cracker"])
	var bname := GameData.t(bdata["name_en"], bdata["name_vi"])
	bim_btn.text = "%s [E]\n%d / %d" % [bname, charges, max_charges]
	bim_btn.disabled = charges <= 0

func update_guns(weapons: Array) -> void:
	for c in gun_slots_box.get_children():
		c.queue_free()
	for i in range(GameData.MAX_WEAPON_SLOTS):
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(64, 54)
		var has_w := i < weapons.size()
		var tier := int(weapons[i]["tier"]) if has_w else 1
		var border_col := UITheme.TIER_COLORS[clampi(tier - 1, 0, 3)] if has_w else UITheme.BORDER
		slot.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.CARD_BG, border_col, 6, 2))
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gun_slots_box.add_child(slot)

		var vb := VBoxContainer.new()
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(vb)

		if has_w:
			var wid: String = weapons[i]["id"]
			var wdata: Dictionary = GameData.WEAPONS[wid]
			var tex_rect := TextureRect.new()
			tex_rect.custom_minimum_size = Vector2(36, 24)
			tex_rect.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
			tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			if ResourceLoader.exists(wdata["texture"]):
				tex_rect.texture = load(wdata["texture"])
			tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vb.add_child(tex_rect)

			var t_lbl := Label.new()
			t_lbl.text = "T%d" % tier
			t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			t_lbl.add_theme_font_size_override("font_size", 10)
			t_lbl.add_theme_color_override("font_color", border_col)
			vb.add_child(t_lbl)
		else:
			var empty_lbl := Label.new()
			empty_lbl.text = "+"
			empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			empty_lbl.add_theme_color_override("font_color", Color("#334155"))
			vb.add_child(empty_lbl)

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
