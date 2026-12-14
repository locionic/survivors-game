class_name TitleLobby
extends CanvasLayer

signal start_requested

var root: Control
var op_buttons: Dictionary = {}
var op_role_lbl: Label
var op_stats_lbl: Label
var op_weapon_lbl: Label
var op_mastery_lbl: Label
var op_portrait: TextureRect
var op_info_box: PanelContainer
var diff_buttons: Array[Button] = []
var meta_buttons: Dictionary = {}
var gold_lbl: Label
var best_lbl: Label
var lang_btn: Button
var story_btn: Button
var ranks_btn: Button
var deploy_btn: Button
var daily_btn: Button
var story_modal: StoryModal
var selected_npc_idx: int = 0
var npc_tabs: Array[Button] = []
var npc_quest_lbl: Label
var npc_reward_badges: Array[Label] = []
var npc_claim_btn: Button
var _claim_pulse_tween: Tween
var _claim_pulse_active: bool = false
var camp_header_lbl: Label
var title_lbl: Label
var subtitle_lbl: Label
var build_stamp_lbl: Label
var op_header_lbl: Label
var meta_header_lbl: Label
var diff_header_lbl: Label
var sector_buttons: Dictionary = {}
var district_buttons: Dictionary = {}
var district_summary_lbl: Label
var armory_panel: PanelContainer
var camp_upgrades_btn: Button
var camp_modal: Control
var camp_modal_title_lbl: Label
var camp_scrap_lbl: Label
var camp_daily_badge_lbl: Label
var camp_close_btn: Button
var camp_upgrade_rows: Dictionary = {}
var mutators_btn: Button
var mutators_modal: Control
var mutators_modal_title_lbl: Label
var mutators_bonus_lbl: Label
var mutators_hint_lbl: Label
var mutators_close_btn: Button
var mutators_rows: Dictionary = {}
var leaderboard_modal: Control
var lb_title_lbl: Label
var lb_status_lbl: Label
var lb_callsign_lbl: Label
var lb_callsign_input: LineEdit
var lb_save_callsign_btn: Button
var lb_play_daily_btn: Button
var lb_close_btn: Button
var lb_header_lbl: Label
var lb_header_cols: Dictionary = {}
var lb_rows_vb: VBoxContainer
var lb_empty_lbl: Label
var lb_last_is_online: bool = false
var gamepad_chip_panel: PanelContainer
var gamepad_chip_lbl: Label

func _ready() -> void:
	layer = 20
	_build_ui()
	GameData.locale_changed.connect(_on_locale_changed)
	GameData.gold_updated.connect(func(_t, _r): _refresh())
	GameData.meta_scrap_updated.connect(func(_s): _refresh())
	var lb: Node = get_node_or_null("/root/LeaderboardClient")
	if lb and lb.has_signal("leaderboard_updated"):
		lb.leaderboard_updated.connect(_on_leaderboard_updated)
	Input.joy_connection_changed.connect(func(_device: int, _connected: bool) -> void:
		_refresh_gamepad_chip()
	)
	_refresh()
	if is_instance_valid(deploy_btn):
		deploy_btn.grab_focus()
	AdManager.notify_loading_finished()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var is_esc: bool = event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE)
	var is_pad_cancel: bool = event is InputEventJoypadButton and event.pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B
	if (is_esc or is_pad_cancel) and is_instance_valid(leaderboard_modal) and leaderboard_modal.visible:
		leaderboard_modal.visible = false
		get_viewport().set_input_as_handled()
		return
	if (is_esc or is_pad_cancel) and is_instance_valid(mutators_modal) and mutators_modal.visible:
		mutators_modal.visible = false
		get_viewport().set_input_as_handled()
		return
	if (is_esc or is_pad_cancel) and is_instance_valid(camp_modal) and camp_modal.visible:
		camp_modal.visible = false
		get_viewport().set_input_as_handled()

func _build_ui() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = UITheme.BG_DARK
	root.add_child(bg)

	if ResourceLoader.exists("res://assets/textures/lobby_bg.webp"):
		var bg_tex := TextureRect.new()
		bg_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg_tex.texture = load("res://assets/textures/lobby_bg.webp")
		bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg_tex.modulate = Color(1, 1, 1, 0.62)
		root.add_child(bg_tex)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 8)
	root.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	margin.add_child(vbox)

	# Top Bar
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	vbox.add_child(top)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title_box)

	title_lbl = Label.new()
	title_lbl.add_theme_font_size_override("font_size", 26)
	title_lbl.add_theme_color_override("font_color", UITheme.AMBER)
	if UITheme.bold_font():
		title_lbl.add_theme_font_override("font", UITheme.bold_font())
	title_box.add_child(title_lbl)

	subtitle_lbl = Label.new()
	UITheme.apply_label(subtitle_lbl, false, 11, UITheme.MUTED)
	title_box.add_child(subtitle_lbl)

	best_lbl = Label.new()
	best_lbl.add_theme_font_size_override("font_size", 11)
	best_lbl.add_theme_color_override("font_color", UITheme.CYAN)
	best_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	best_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(best_lbl)

	gold_lbl = Label.new()
	gold_lbl.add_theme_font_size_override("font_size", 14)
	gold_lbl.add_theme_color_override("font_color", UITheme.AMBER)
	if UITheme.bold_font():
		gold_lbl.add_theme_font_override("font", UITheme.bold_font())
	gold_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(gold_lbl)

	lang_btn = Button.new()
	lang_btn.custom_minimum_size = Vector2(68, 32)
	lang_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_button(lang_btn, UITheme.CARD_BG, UITheme.CYAN, UITheme.CYAN)
	lang_btn.pressed.connect(func():
		SoundFX.play("click")
		GameData.toggle_locale()
	)
	top.add_child(lang_btn)

	story_btn = Button.new()
	story_btn.custom_minimum_size = Vector2(72, 32)
	story_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_button(story_btn, UITheme.CARD_BG, UITheme.AMBER, UITheme.AMBER)
	story_btn.pressed.connect(func():
		if story_modal:
			story_modal.show_intro()
	)
	top.add_child(story_btn)

	ranks_btn = Button.new()
	ranks_btn.name = "LeaderboardButton"
	ranks_btn.custom_minimum_size = Vector2(74, 32)
	ranks_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_button(ranks_btn, Color("#0E2230"), Color("#38BDF8"), UITheme.CYAN)
	ranks_btn.pressed.connect(func():
		SoundFX.play("click")
		open_leaderboard_modal()
	)
	top.add_child(ranks_btn)
	for top_btn: Button in [lang_btn, story_btn, ranks_btn]:
		top_btn.add_theme_font_size_override("font_size", 12)
		for state: String in ["normal", "hover", "pressed", "disabled"]:
			var sb: StyleBoxFlat = top_btn.get_theme_stylebox(state) as StyleBoxFlat
			if sb:
				sb.content_margin_left = 8
				sb.content_margin_right = 8
	for r_state: String in ["normal", "hover", "pressed"]:
		var r_sb: StyleBoxFlat = ranks_btn.get_theme_stylebox(r_state) as StyleBoxFlat
		if r_sb:
			r_sb.border_color = Color("#38BDF8")
			r_sb.set_border_width_all(2)

	# Main 2-Column Body
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	vbox.add_child(body)

	# Left Panel: Operator & Difficulty
	var left_panel := PanelContainer.new()
	left_panel.name = "LobbyOperatorPanel"
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.add_theme_stylebox_override("panel", _make_lobby_panel(Color(0.045, 0.075, 0.115, 0.92), Color("#38BDF8", 0.58)))
	body.add_child(left_panel)

	var left_vb := VBoxContainer.new()
	left_vb.add_theme_constant_override("separation", 4)
	left_panel.add_child(left_vb)

	op_header_lbl = Label.new()
	op_header_lbl.add_theme_font_size_override("font_size", 16)
	op_header_lbl.add_theme_color_override("font_color", UITheme.TEXT)
	if UITheme.bold_font():
		op_header_lbl.add_theme_font_override("font", UITheme.bold_font())
	left_vb.add_child(op_header_lbl)

	var op_grid := GridContainer.new()
	op_grid.columns = 2
	op_grid.add_theme_constant_override("h_separation", 10)
	op_grid.add_theme_constant_override("v_separation", 4)
	left_vb.add_child(op_grid)

	for op_id in ["swat", "scout", "pyro", "medic"]:
		var op: Dictionary = GameData.OPERATORS[op_id]
		var btn := Button.new()
		btn.text = ""
		btn.icon = load(op["texture"])
		btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		btn.expand_icon = true
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_constant_override("icon_max_width", 36)
		btn.custom_minimum_size = Vector2(0, 40)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.clip_text = true
		btn.add_theme_font_size_override("font_size", 14)
		btn.pressed.connect(func():
			SoundFX.play("click")
			GameData.selected_operator = op_id
			GameData.save_game()
			_refresh()
		)
		op_grid.add_child(btn)
		op_buttons[op_id] = btn

	op_info_box = PanelContainer.new()
	op_info_box.custom_minimum_size = Vector2(0, 112)
	var op_info_sb := _make_compact_panel(UITheme.CARD_BG, UITheme.BORDER)
	op_info_sb.content_margin_top = 6
	op_info_sb.content_margin_bottom = 6
	op_info_box.add_theme_stylebox_override("panel", op_info_sb)
	left_vb.add_child(op_info_box)

	var preview_row := HBoxContainer.new()
	preview_row.add_theme_constant_override("separation", 10)
	op_info_box.add_child(preview_row)

	var portrait_badge := PanelContainer.new()
	portrait_badge.custom_minimum_size = Vector2(86, 86)
	portrait_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var badge_sb := StyleBoxFlat.new()
	badge_sb.bg_color = Color("#263345")
	badge_sb.border_color = UITheme.CYAN
	badge_sb.set_border_width_all(2)
	badge_sb.set_corner_radius_all(8)
	badge_sb.set_content_margin_all(2)
	portrait_badge.add_theme_stylebox_override("panel", badge_sb)
	preview_row.add_child(portrait_badge)

	var portrait_stack := Control.new()
	portrait_stack.custom_minimum_size = Vector2(82, 82)
	portrait_badge.add_child(portrait_stack)

	var portrait_glow := TextureRect.new()
	portrait_glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	portrait_glow.texture = UITheme.radial_light_texture()
	portrait_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait_glow.stretch_mode = TextureRect.STRETCH_SCALE
	portrait_glow.modulate = Color(0.62, 0.82, 1.0, 0.52)
	portrait_stack.add_child(portrait_glow)

	op_portrait = TextureRect.new()
	op_portrait.custom_minimum_size = Vector2(80, 80)
	op_portrait.size = Vector2(80, 80)
	op_portrait.position = Vector2(1, 1)
	op_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	op_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	op_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait_stack.add_child(op_portrait)

	var info_vb := VBoxContainer.new()
	info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	info_vb.add_theme_constant_override("separation", 1)
	preview_row.add_child(info_vb)

	op_role_lbl = Label.new()
	op_role_lbl.add_theme_font_size_override("font_size", 13)
	op_role_lbl.add_theme_color_override("font_color", UITheme.CYAN)
	info_vb.add_child(op_role_lbl)

	op_stats_lbl = Label.new()
	UITheme.apply_label(op_stats_lbl, false, 11, UITheme.TEXT)
	op_stats_lbl.add_theme_constant_override("line_spacing", -1)
	op_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	op_stats_lbl.custom_minimum_size = Vector2(0, 38)
	op_stats_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	info_vb.add_child(op_stats_lbl)

	op_weapon_lbl = Label.new()
	UITheme.apply_label(op_weapon_lbl, true, 11, UITheme.AMBER)
	op_weapon_lbl.add_theme_constant_override("line_spacing", -1)
	op_weapon_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	op_weapon_lbl.custom_minimum_size = Vector2(0, 26)
	op_weapon_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	info_vb.add_child(op_weapon_lbl)

	op_mastery_lbl = Label.new()
	op_mastery_lbl.name = "OperatorMasteryHint"
	UITheme.apply_label(op_mastery_lbl, false, 10, Color("#7DD3FC"))
	op_mastery_lbl.custom_minimum_size = Vector2(0, 14)
	op_mastery_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	op_mastery_lbl.clip_text = true
	op_mastery_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	info_vb.add_child(op_mastery_lbl)

	var sector_hb := HBoxContainer.new()
	sector_hb.add_theme_constant_override("separation", 8)
	left_vb.add_child(sector_hb)

	for sid in ["sector7", "sector4"]:
		var s_btn := Button.new()
		s_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s_btn.custom_minimum_size = Vector2(0, 24)
		s_btn.add_theme_font_size_override("font_size", 11)
		var sector_id: String = str(sid)
		s_btn.pressed.connect(func():
			SoundFX.play("click")
			GameData.selected_sector = sector_id
			_refresh()
		)
		sector_hb.add_child(s_btn)
		sector_buttons[sid] = s_btn
	sector_hb.visible = false

	var district_hb := HBoxContainer.new()
	district_hb.add_theme_constant_override("separation", 8)
	left_vb.add_child(district_hb)
	for district_id in ["sector_7", "industrial_yard", "quarantine_lab"]:
		var d_btn := Button.new()
		d_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d_btn.custom_minimum_size = Vector2(0, 28)
		d_btn.add_theme_font_size_override("font_size", 10)
		d_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var did: String = str(district_id)
		d_btn.pressed.connect(func():
			SoundFX.play("click")
			GameData.selected_district = did
			GameData.save_game()
			_refresh()
		)
		district_hb.add_child(d_btn)
		district_buttons[did] = d_btn

	district_summary_lbl = Label.new()
	district_summary_lbl.add_theme_font_size_override("font_size", 10)
	district_summary_lbl.add_theme_color_override("font_color", UITheme.MUTED)
	district_summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left_vb.add_child(district_summary_lbl)

	diff_header_lbl = Label.new()
	diff_header_lbl.add_theme_font_size_override("font_size", 15)
	diff_header_lbl.add_theme_color_override("font_color", UITheme.TEXT)
	if UITheme.bold_font():
		diff_header_lbl.add_theme_font_override("font", UITheme.bold_font())
	left_vb.add_child(diff_header_lbl)

	var diff_hb := HBoxContainer.new()
	diff_hb.add_theme_constant_override("separation", 8)
	left_vb.add_child(diff_hb)

	for i in range(3):
		var d_btn := Button.new()
		d_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d_btn.custom_minimum_size = Vector2(0, 32)
		d_btn.add_theme_font_size_override("font_size", 11)
		var idx := i
		d_btn.pressed.connect(func():
			SoundFX.play("click")
			GameData.danger_level = idx
			GameData.save_game()
			_refresh()
		)
		diff_hb.add_child(d_btn)
		diff_buttons.append(d_btn)

	# Right Panel: Permanent Armory Meta-Upgrades
	armory_panel = PanelContainer.new()
	armory_panel.name = "LobbyArmoryPanel"
	armory_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var armory_sb: StyleBoxFlat = _make_lobby_panel(Color(0.135, 0.155, 0.225, 0.97), Color("#F59E0B", 0.85), 2, 3)
	armory_sb.shadow_color = Color(0, 0, 0, 0.52)
	armory_sb.shadow_size = 6
	armory_sb.shadow_offset = Vector2(0, 3)
	armory_panel.add_theme_stylebox_override("panel", armory_sb)
	body.add_child(armory_panel)

	var right_vb := VBoxContainer.new()
	right_vb.add_theme_constant_override("separation", 5)
	armory_panel.add_child(right_vb)

	var armory_accent := ColorRect.new()
	armory_accent.name = "ArmoryTopAccentStrip"
	armory_accent.custom_minimum_size = Vector2(0, 3)
	armory_accent.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	armory_accent.color = Color("#F59E0B")
	armory_accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_vb.add_child(armory_accent)

	var meta_header_pill := PanelContainer.new()
	meta_header_pill.name = "ArmoryHeaderPill"
	var meta_hdr_sb := StyleBoxFlat.new()
	meta_hdr_sb.bg_color = Color(0.24, 0.17, 0.06, 0.90)
	meta_hdr_sb.border_color = Color("#F59E0B", 0.65)
	meta_hdr_sb.set_border_width_all(1)
	meta_hdr_sb.set_corner_radius_all(4)
	meta_hdr_sb.content_margin_left = 8
	meta_hdr_sb.content_margin_right = 8
	meta_hdr_sb.content_margin_top = 3
	meta_hdr_sb.content_margin_bottom = 3
	meta_header_pill.add_theme_stylebox_override("panel", meta_hdr_sb)
	right_vb.add_child(meta_header_pill)

	meta_header_lbl = Label.new()
	meta_header_lbl.add_theme_font_size_override("font_size", 16)
	meta_header_lbl.add_theme_color_override("font_color", Color("#FEF3C7"))
	if UITheme.bold_font():
		meta_header_lbl.add_theme_font_override("font", UITheme.bold_font())
	meta_header_pill.add_child(meta_header_lbl)

	var meta_grid := GridContainer.new()
	meta_grid.columns = 2
	meta_grid.add_theme_constant_override("h_separation", 8)
	meta_grid.add_theme_constant_override("v_separation", 6)
	meta_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vb.add_child(meta_grid)

	for stat_key in ["ammo_scavenge", "hp", "speed", "stamina", "armor", "greed"]:
		var m_btn := Button.new()
		m_btn.custom_minimum_size = Vector2(0, 62)
		m_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sk: String = stat_key
		m_btn.pressed.connect(func():
			if GameData.buy_meta_upgrade(sk):
				SoundFX.play("shop_buy")
				_refresh()
			else:
				SoundFX.play("hit")
		)
		var card_vb := VBoxContainer.new()
		card_vb.anchor_right = 1.0
		card_vb.anchor_bottom = 1.0
		card_vb.offset_left = 8.0
		card_vb.offset_top = 5.0
		card_vb.offset_right = -8.0
		card_vb.offset_bottom = -5.0
		card_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_vb.add_theme_constant_override("separation", 2)
		m_btn.add_child(card_vb)

		var stat_lbl := Label.new()
		stat_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stat_lbl.add_theme_font_size_override("font_size", 14)
		stat_lbl.add_theme_color_override("font_color", UITheme.TEXT)
		card_vb.add_child(stat_lbl)

		var pips_row := HBoxContainer.new()
		pips_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pips_row.add_theme_constant_override("separation", 4)
		card_vb.add_child(pips_row)
		var level_pips: Array[ColorRect] = []
		for _level in range(5):
			var pip := ColorRect.new()
			pip.custom_minimum_size = Vector2(18, 5)
			pip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pips_row.add_child(pip)
			level_pips.append(pip)

		var cost_lbl := Label.new()
		cost_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cost_lbl.add_theme_font_size_override("font_size", 12)
		cost_lbl.add_theme_color_override("font_color", UITheme.AMBER)
		card_vb.add_child(cost_lbl)

		meta_grid.add_child(m_btn)
		meta_buttons[stat_key] = {"button": m_btn, "title": stat_lbl, "pips": level_pips, "cost": cost_lbl}

	# Camp Survivors & Quests (Stardew-style Outpost Haven)
	camp_header_lbl = Label.new()
	camp_header_lbl.add_theme_font_size_override("font_size", 14)
	camp_header_lbl.add_theme_color_override("font_color", UITheme.GREEN)
	if UITheme.bold_font():
		camp_header_lbl.add_theme_font_override("font", UITheme.bold_font())
	right_vb.add_child(camp_header_lbl)

	var npc_hb := HBoxContainer.new()
	npc_hb.add_theme_constant_override("separation", 6)
	right_vb.add_child(npc_hb)
	for i in range(GameData.CAMP_NPCS.size()):
		var nb := Button.new()
		nb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nb.text = GameData.t(GameData.CAMP_NPCS[i]["name"], GameData.CAMP_NPCS[i]["name_vi"])
		nb.custom_minimum_size = Vector2(0, 28)
		nb.add_theme_font_size_override("font_size", 12)
		var idx := i
		nb.pressed.connect(func():
			selected_npc_idx = idx
			GameData.active_radio_contact = GameData.CAMP_NPCS[idx]["id"]
			_refresh()
		)
		npc_hb.add_child(nb)
		npc_tabs.append(nb)

	var camp_box := PanelContainer.new()
	camp_box.name = "RadioContactPanel"
	camp_box.add_theme_stylebox_override("panel", _make_compact_panel(UITheme.CARD_BG, UITheme.BORDER))
	right_vb.add_child(camp_box)

	var q_hb := HBoxContainer.new()
	q_hb.name = "RadioObjectiveRow"
	q_hb.add_theme_constant_override("separation", 5)
	camp_box.add_child(q_hb)

	npc_quest_lbl = Label.new()
	npc_quest_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	npc_quest_lbl.add_theme_font_size_override("font_size", 13)
	npc_quest_lbl.add_theme_color_override("font_color", UITheme.CYAN)
	q_hb.add_child(npc_quest_lbl)

	for _i in range(3):
		var badge_pill := PanelContainer.new()
		var badge_style := StyleBoxFlat.new()
		badge_style.bg_color = Color("#10251D")
		badge_style.border_color = Color("#22C55E", 0.70)
		badge_style.set_border_width_all(1)
		badge_style.set_corner_radius_all(6)
		badge_style.content_margin_left = 5
		badge_style.content_margin_right = 5
		badge_style.content_margin_top = 2
		badge_style.content_margin_bottom = 2
		badge_pill.add_theme_stylebox_override("panel", badge_style)
		var badge := Label.new()
		badge.add_theme_font_size_override("font_size", 12)
		badge.add_theme_color_override("font_color", Color("#86EFAC"))
		if UITheme.bold_font():
			badge.add_theme_font_override("font", UITheme.bold_font())
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		npc_reward_badges.append(badge)
		badge_pill.add_child(badge)
		q_hb.add_child(badge_pill)

	npc_claim_btn = Button.new()
	npc_claim_btn.custom_minimum_size = Vector2(82, 34)
	npc_claim_btn.add_theme_font_size_override("font_size", 13)
	npc_claim_btn.pressed.connect(func():
		var npc_id: String = GameData.CAMP_NPCS[selected_npc_idx]["id"]
		if GameData.claim_npc_quest(npc_id):
			SoundFX.play("level_up")
			_refresh()
	)
	q_hb.add_child(npc_claim_btn)

	story_modal = StoryModal.new()
	add_child(story_modal)

	# Bottom 1-Click Deploy CTA Row (PLAY NOW + DAILY OUTBREAK)
	var cta_row := HBoxContainer.new()
	cta_row.add_theme_constant_override("separation", 10)
	vbox.add_child(cta_row)

	deploy_btn = Button.new()
	deploy_btn.custom_minimum_size = Vector2(0, 44)
	deploy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deploy_btn.size_flags_stretch_ratio = 1.25
	deploy_btn.add_theme_font_size_override("font_size", 18)
	UITheme.style_button(deploy_btn, UITheme.AMBER, Color("#B45309"), Color("#080B10"))
	deploy_btn.pressed.connect(func():
		SoundFX.play("click")
		GameData.configure_run_seed(false)
		visible = false
		emit_signal("start_requested")
	)
	cta_row.add_child(deploy_btn)

	camp_upgrades_btn = Button.new()
	camp_upgrades_btn.name = "CampUpgradesButton"
	camp_upgrades_btn.custom_minimum_size = Vector2(168, 44)
	camp_upgrades_btn.add_theme_font_size_override("font_size", 12)
	UITheme.style_button(camp_upgrades_btn, UITheme.CARD_BG, UITheme.BORDER, UITheme.TEXT)
	camp_upgrades_btn.pressed.connect(func():
		SoundFX.play("click")
		open_camp_upgrades_modal()
	)
	cta_row.add_child(camp_upgrades_btn)

	mutators_btn = Button.new()
	mutators_btn.name = "MutatorsButton"
	mutators_btn.custom_minimum_size = Vector2(138, 44)
	mutators_btn.add_theme_font_size_override("font_size", 12)
	UITheme.style_button(mutators_btn, Color("#1D132B"), Color("#C084FC"), Color("#E9D5FF"))
	mutators_btn.pressed.connect(func():
		SoundFX.play("click")
		open_mutators_modal()
	)
	cta_row.add_child(mutators_btn)

	daily_btn = Button.new()
	daily_btn.custom_minimum_size = Vector2(215, 44)
	daily_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	daily_btn.add_theme_font_size_override("font_size", 12)
	UITheme.style_button(daily_btn, Color("#0F3547"), UITheme.CYAN, Color("#E0F2FE"))
	for state in ["normal", "hover", "pressed"]:
		var d_sb := daily_btn.get_theme_stylebox(state) as StyleBoxFlat
		if d_sb:
			d_sb.set_border_width_all(2)
	daily_btn.pressed.connect(func():
		SoundFX.play("click")
		GameData.configure_run_seed(true)
		visible = false
		emit_signal("start_requested")
	)
	cta_row.add_child(daily_btn)

	build_stamp_lbl = Label.new()
	build_stamp_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	build_stamp_lbl.offset_left = -220
	build_stamp_lbl.offset_right = -20
	build_stamp_lbl.offset_top = 2
	build_stamp_lbl.offset_bottom = 14
	build_stamp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	build_stamp_lbl.add_theme_font_size_override("font_size", 10)
	build_stamp_lbl.add_theme_color_override("font_color", Color("#CBD5E1", 0.95))
	root.add_child(build_stamp_lbl)

	gamepad_chip_panel = PanelContainer.new()
	gamepad_chip_panel.name = "GamepadConnectedChip"
	gamepad_chip_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	gamepad_chip_panel.offset_left = -165
	gamepad_chip_panel.offset_right = 165
	gamepad_chip_panel.offset_top = 1
	gamepad_chip_panel.offset_bottom = 16
	gamepad_chip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gp_sb := StyleBoxFlat.new()
	gp_sb.bg_color = Color(0.05, 0.16, 0.24, 0.92)
	gp_sb.border_color = UITheme.CYAN
	gp_sb.set_border_width_all(1)
	gp_sb.set_corner_radius_all(4)
	gp_sb.content_margin_left = 8
	gp_sb.content_margin_right = 8
	gp_sb.content_margin_top = 1
	gp_sb.content_margin_bottom = 1
	gamepad_chip_panel.add_theme_stylebox_override("panel", gp_sb)
	gamepad_chip_panel.visible = false
	root.add_child(gamepad_chip_panel)

	gamepad_chip_lbl = Label.new()
	gamepad_chip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gamepad_chip_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.apply_label(gamepad_chip_lbl, true, 9, Color("#BAE6FD"))
	gamepad_chip_panel.add_child(gamepad_chip_lbl)

	_build_camp_modal()
	_build_mutators_modal()
	_build_leaderboard_modal()

func _build_camp_modal() -> void:
	camp_modal = Control.new()
	camp_modal.name = "CampUpgradesModal"
	camp_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	camp_modal.visible = false
	root.add_child(camp_modal)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.05, 0.86)
	camp_modal.add_child(dim)

	var panel := PanelContainer.new()
	panel.name = "SafehouseUpgradesPanel"
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -380
	panel.offset_right = 380
	panel.offset_top = -230
	panel.offset_bottom = 230
	panel.custom_minimum_size = Vector2(760, 460)
	var camp_panel_sb: StyleBoxFlat = UITheme.make_panel(UITheme.PANEL_BG, UITheme.CYAN, 12, 2)
	camp_panel_sb.content_margin_top = 10
	camp_panel_sb.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", camp_panel_sb)
	dim.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	vb.add_child(hdr)

	camp_modal_title_lbl = Label.new()
	camp_modal_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	camp_modal_title_lbl.add_theme_font_size_override("font_size", 18)
	camp_modal_title_lbl.add_theme_color_override("font_color", UITheme.CYAN)
	if UITheme.bold_font():
		camp_modal_title_lbl.add_theme_font_override("font", UITheme.bold_font())
	hdr.add_child(camp_modal_title_lbl)

	camp_scrap_lbl = Label.new()
	camp_scrap_lbl.add_theme_font_size_override("font_size", 15)
	camp_scrap_lbl.add_theme_color_override("font_color", UITheme.AMBER)
	if UITheme.bold_font():
		camp_scrap_lbl.add_theme_font_override("font", UITheme.bold_font())
	hdr.add_child(camp_scrap_lbl)

	camp_close_btn = Button.new()
	camp_close_btn.custom_minimum_size = Vector2(88, 30)
	camp_close_btn.add_theme_font_size_override("font_size", 13)
	UITheme.style_button(camp_close_btn, UITheme.CARD_BG, UITheme.BORDER, UITheme.TEXT)
	camp_close_btn.pressed.connect(func():
		SoundFX.play("click")
		close_camp_upgrades_modal()
	)
	hdr.add_child(camp_close_btn)

	camp_daily_badge_lbl = Label.new()
	camp_daily_badge_lbl.custom_minimum_size = Vector2(700, 0)
	camp_daily_badge_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	camp_daily_badge_lbl.add_theme_font_size_override("font_size", 11)
	camp_daily_badge_lbl.add_theme_color_override("font_color", UITheme.MUTED)
	camp_daily_badge_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(camp_daily_badge_lbl)

	var camp_scroll := ScrollContainer.new()
	camp_scroll.name = "SafehouseUpgradesScroll"
	camp_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	camp_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	camp_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(camp_scroll)

	var list_vb := VBoxContainer.new()
	list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vb.add_theme_constant_override("separation", 5)
	camp_scroll.add_child(list_vb)

	for entry in GameData.SAFEHOUSE_UPGRADES:
		var uid: String = str(entry["id"])
		var max_rank: int = int(entry["max_rank"])
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(0, 52)
		card.add_theme_stylebox_override("panel", _make_compact_panel(UITheme.CARD_BG, UITheme.BORDER, 6))
		list_vb.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var text_vb := VBoxContainer.new()
		text_vb.custom_minimum_size = Vector2(390, 0)
		text_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		text_vb.add_theme_constant_override("separation", 2)
		row.add_child(text_vb)

		var name_lbl := Label.new()
		name_lbl.add_theme_font_size_override("font_size", 14)
		name_lbl.add_theme_color_override("font_color", UITheme.TEXT)
		if UITheme.bold_font():
			name_lbl.add_theme_font_override("font", UITheme.bold_font())
		text_vb.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.add_theme_font_size_override("font_size", 11)
		desc_lbl.add_theme_color_override("font_color", UITheme.MUTED)
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text_vb.add_child(desc_lbl)

		var rank_vb := VBoxContainer.new()
		rank_vb.custom_minimum_size = Vector2(110, 0)
		rank_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		rank_vb.add_theme_constant_override("separation", 4)
		row.add_child(rank_vb)

		var rank_lbl := Label.new()
		rank_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rank_lbl.add_theme_font_size_override("font_size", 11)
		rank_lbl.add_theme_color_override("font_color", UITheme.CYAN)
		rank_vb.add_child(rank_lbl)

		var pips_row := HBoxContainer.new()
		pips_row.alignment = BoxContainer.ALIGNMENT_CENTER
		pips_row.add_theme_constant_override("separation", 4)
		rank_vb.add_child(pips_row)
		var pips: Array[ColorRect] = []
		for _r in range(max_rank):
			var pip := ColorRect.new()
			pip.custom_minimum_size = Vector2(18, 6)
			pips_row.add_child(pip)
			pips.append(pip)

		var buy_btn := Button.new()
		buy_btn.custom_minimum_size = Vector2(118, 36)
		buy_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		buy_btn.add_theme_font_size_override("font_size", 12)
		var upgrade_id := uid
		buy_btn.pressed.connect(func():
			if GameData.buy_safehouse_upgrade(upgrade_id):
				SoundFX.play("shop_buy")
				_refresh()
			else:
				SoundFX.play("hit")
		)
		row.add_child(buy_btn)

		camp_upgrade_rows[uid] = {
			"name": name_lbl,
			"desc": desc_lbl,
			"rank": rank_lbl,
			"pips": pips,
			"buy": buy_btn
		}

func open_camp_upgrades_modal() -> void:
	if is_instance_valid(camp_modal):
		camp_modal.visible = true
		_refresh()

func close_camp_upgrades_modal() -> void:
	if is_instance_valid(camp_modal):
		camp_modal.visible = false

func _build_mutators_modal() -> void:
	mutators_modal = Control.new()
	mutators_modal.name = "RunMutatorsModal"
	mutators_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	mutators_modal.visible = false
	root.add_child(mutators_modal)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.05, 0.86)
	mutators_modal.add_child(dim)

	var panel := PanelContainer.new()
	panel.name = "RunMutatorsPanel"
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -380
	panel.offset_right = 380
	panel.offset_top = -230
	panel.offset_bottom = 230
	panel.custom_minimum_size = Vector2(760, 460)
	var mut_panel_sb: StyleBoxFlat = UITheme.make_panel(UITheme.PANEL_BG, Color("#C084FC"), 12, 2)
	mut_panel_sb.content_margin_top = 10
	mut_panel_sb.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", mut_panel_sb)
	dim.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	vb.add_child(hdr)

	mutators_modal_title_lbl = Label.new()
	mutators_modal_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mutators_modal_title_lbl.add_theme_font_size_override("font_size", 18)
	mutators_modal_title_lbl.add_theme_color_override("font_color", Color("#E9D5FF"))
	if UITheme.bold_font():
		mutators_modal_title_lbl.add_theme_font_override("font", UITheme.bold_font())
	hdr.add_child(mutators_modal_title_lbl)

	mutators_bonus_lbl = Label.new()
	mutators_bonus_lbl.add_theme_font_size_override("font_size", 14)
	mutators_bonus_lbl.add_theme_color_override("font_color", UITheme.AMBER)
	if UITheme.bold_font():
		mutators_bonus_lbl.add_theme_font_override("font", UITheme.bold_font())
	hdr.add_child(mutators_bonus_lbl)

	mutators_close_btn = Button.new()
	mutators_close_btn.custom_minimum_size = Vector2(88, 30)
	mutators_close_btn.add_theme_font_size_override("font_size", 13)
	UITheme.style_button(mutators_close_btn, UITheme.CARD_BG, UITheme.BORDER, UITheme.TEXT)
	mutators_close_btn.pressed.connect(func():
		SoundFX.play("click")
		close_mutators_modal()
	)
	hdr.add_child(mutators_close_btn)

	mutators_hint_lbl = Label.new()
	mutators_hint_lbl.custom_minimum_size = Vector2(700, 0)
	mutators_hint_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mutators_hint_lbl.add_theme_font_size_override("font_size", 11)
	mutators_hint_lbl.add_theme_color_override("font_color", UITheme.MUTED)
	mutators_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(mutators_hint_lbl)

	var mut_scroll := ScrollContainer.new()
	mut_scroll.name = "RunMutatorsScroll"
	mut_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	mut_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mut_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(mut_scroll)

	var list_vb := VBoxContainer.new()
	list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vb.add_theme_constant_override("separation", 5)
	mut_scroll.add_child(list_vb)

	for entry in GameData.RUN_MUTATORS:
		var mid: String = str(entry["id"])
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(0, 56)
		card.add_theme_stylebox_override("panel", _make_compact_panel(UITheme.CARD_BG, UITheme.BORDER, 6))
		list_vb.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var text_vb := VBoxContainer.new()
		text_vb.custom_minimum_size = Vector2(390, 0)
		text_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		text_vb.add_theme_constant_override("separation", 2)
		row.add_child(text_vb)

		var name_lbl := Label.new()
		name_lbl.add_theme_font_size_override("font_size", 14)
		name_lbl.add_theme_color_override("font_color", UITheme.TEXT)
		if UITheme.bold_font():
			name_lbl.add_theme_font_override("font", UITheme.bold_font())
		text_vb.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.add_theme_font_size_override("font_size", 11)
		desc_lbl.add_theme_color_override("font_color", UITheme.MUTED)
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text_vb.add_child(desc_lbl)

		var status_lbl := Label.new()
		status_lbl.custom_minimum_size = Vector2(142, 0)
		status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		status_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		status_lbl.add_theme_font_size_override("font_size", 11)
		status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(status_lbl)

		var toggle_btn := Button.new()
		toggle_btn.custom_minimum_size = Vector2(104, 34)
		toggle_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		toggle_btn.add_theme_font_size_override("font_size", 12)
		var m_key := mid
		toggle_btn.pressed.connect(func():
			if GameData.toggle_mutator(m_key):
				SoundFX.play("shop_buy")
			else:
				SoundFX.play("click")
			_refresh()
		)
		row.add_child(toggle_btn)

		mutators_rows[mid] = {
			"card": card,
			"name": name_lbl,
			"desc": desc_lbl,
			"status": status_lbl,
			"toggle": toggle_btn
		}

func open_mutators_modal() -> void:
	if is_instance_valid(mutators_modal):
		mutators_modal.visible = true
		_refresh()

func close_mutators_modal() -> void:
	if is_instance_valid(mutators_modal):
		mutators_modal.visible = false

func _build_leaderboard_modal() -> void:
	leaderboard_modal = Control.new()
	leaderboard_modal.name = "DailyLeaderboardModal"
	leaderboard_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	leaderboard_modal.visible = false
	root.add_child(leaderboard_modal)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.05, 0.88)
	leaderboard_modal.add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -380
	panel.offset_right = 380
	panel.offset_top = -215
	panel.offset_bottom = 215
	panel.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.PANEL_BG, UITheme.CYAN, 12, 2))
	dim.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	vb.add_child(hdr)

	lb_title_lbl = Label.new()
	lb_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lb_title_lbl.add_theme_font_size_override("font_size", 18)
	lb_title_lbl.add_theme_color_override("font_color", UITheme.CYAN)
	if UITheme.bold_font():
		lb_title_lbl.add_theme_font_override("font", UITheme.bold_font())
	hdr.add_child(lb_title_lbl)

	lb_status_lbl = Label.new()
	lb_status_lbl.add_theme_font_size_override("font_size", 12)
	lb_status_lbl.add_theme_color_override("font_color", UITheme.AMBER)
	if UITheme.bold_font():
		lb_status_lbl.add_theme_font_override("font", UITheme.bold_font())
	hdr.add_child(lb_status_lbl)

	lb_close_btn = Button.new()
	lb_close_btn.custom_minimum_size = Vector2(88, 30)
	lb_close_btn.add_theme_font_size_override("font_size", 13)
	UITheme.style_button(lb_close_btn, UITheme.CARD_BG, UITheme.BORDER, UITheme.TEXT)
	lb_close_btn.pressed.connect(func():
		SoundFX.play("click")
		close_leaderboard_modal()
	)
	hdr.add_child(lb_close_btn)

	# Callsign Editor + Quick Daily Launch Bar
	var profile_bar := HBoxContainer.new()
	profile_bar.add_theme_constant_override("separation", 8)
	vb.add_child(profile_bar)

	lb_callsign_lbl = Label.new()
	lb_callsign_lbl.add_theme_font_size_override("font_size", 12)
	lb_callsign_lbl.add_theme_color_override("font_color", UITheme.MUTED)
	profile_bar.add_child(lb_callsign_lbl)

	lb_callsign_input = LineEdit.new()
	lb_callsign_input.custom_minimum_size = Vector2(180, 32)
	lb_callsign_input.max_length = 16
	lb_callsign_input.placeholder_text = "SURVIVOR-1000"
	lb_callsign_input.text = GameData.player_callsign
	profile_bar.add_child(lb_callsign_input)

	lb_save_callsign_btn = Button.new()
	lb_save_callsign_btn.custom_minimum_size = Vector2(96, 32)
	lb_save_callsign_btn.add_theme_font_size_override("font_size", 12)
	UITheme.style_button(lb_save_callsign_btn, UITheme.CARD_BG, UITheme.CYAN, UITheme.CYAN)
	lb_save_callsign_btn.pressed.connect(func():
		var saved_cs := GameData.set_player_callsign(lb_callsign_input.text)
		lb_callsign_input.text = saved_cs
		SoundFX.play("shop_buy")
		var lb := get_node_or_null("/root/LeaderboardClient")
		if lb and lb.has_method("fetch_daily_leaderboard"):
			lb.fetch_daily_leaderboard()
	)
	profile_bar.add_child(lb_save_callsign_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	profile_bar.add_child(spacer)

	lb_play_daily_btn = Button.new()
	lb_play_daily_btn.custom_minimum_size = Vector2(170, 32)
	lb_play_daily_btn.add_theme_font_size_override("font_size", 12)
	UITheme.style_button(lb_play_daily_btn, UITheme.GREEN, Color("#15803D"), Color("#052E16"))
	lb_play_daily_btn.pressed.connect(func():
		SoundFX.play("click")
		close_leaderboard_modal()
		GameData.configure_run_seed(true)
		visible = false
		emit_signal("start_requested")
	)
	profile_bar.add_child(lb_play_daily_btn)

	# Column header (aligned to _render_leaderboard_rows column widths)
	var hdr_margin := MarginContainer.new()
	hdr_margin.add_theme_constant_override("margin_left", 10)
	hdr_margin.add_theme_constant_override("margin_right", 10)
	vb.add_child(hdr_margin)

	var lb_header_row := HBoxContainer.new()
	lb_header_row.name = "LeaderboardHeaderRow"
	lb_header_row.add_theme_constant_override("separation", 8)
	hdr_margin.add_child(lb_header_row)

	lb_header_cols.clear()
	var col_specs: Array[Dictionary] = [
		{"key": "rank", "width": 44, "expand": false, "align": HORIZONTAL_ALIGNMENT_LEFT},
		{"key": "callsign", "width": 0, "expand": true, "align": HORIZONTAL_ALIGNMENT_LEFT},
		{"key": "op", "width": 64, "expand": false, "align": HORIZONTAL_ALIGNMENT_LEFT},
		{"key": "sector", "width": 88, "expand": false, "align": HORIZONTAL_ALIGNMENT_LEFT},
		{"key": "result", "width": 68, "expand": false, "align": HORIZONTAL_ALIGNMENT_LEFT},
		{"key": "kills", "width": 72, "expand": false, "align": HORIZONTAL_ALIGNMENT_LEFT},
		{"key": "score", "width": 84, "expand": false, "align": HORIZONTAL_ALIGNMENT_RIGHT}
	]
	for spec: Dictionary in col_specs:
		var col_lbl := Label.new()
		var col_w: int = int(spec["width"])
		if col_w > 0:
			col_lbl.custom_minimum_size = Vector2(float(col_w), 0.0)
		if bool(spec["expand"]):
			col_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col_lbl.horizontal_alignment = int(spec["align"]) as HorizontalAlignment
		UITheme.apply_label(col_lbl, true, 11, UITheme.AMBER)
		lb_header_row.add_child(col_lbl)
		lb_header_cols[str(spec["key"])] = col_lbl
	lb_header_lbl = lb_header_cols["rank"] as Label

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)

	lb_rows_vb = VBoxContainer.new()
	lb_rows_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lb_rows_vb.add_theme_constant_override("separation", 4)
	scroll.add_child(lb_rows_vb)

	lb_empty_lbl = Label.new()
	lb_empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lb_empty_lbl.add_theme_font_size_override("font_size", 13)
	lb_empty_lbl.add_theme_color_override("font_color", UITheme.MUTED)
	vb.add_child(lb_empty_lbl)

func open_leaderboard_modal() -> void:
	if not is_instance_valid(leaderboard_modal):
		return
	GameData.ensure_player_identity()
	if is_instance_valid(lb_callsign_input):
		lb_callsign_input.text = GameData.player_callsign
	leaderboard_modal.visible = true
	_refresh()
	var lb := get_node_or_null("/root/LeaderboardClient")
	if lb and lb.has_method("fetch_daily_leaderboard"):
		lb.fetch_daily_leaderboard()
	else:
		var today := str(GameData.get_utc_daily_seed_info()["label"])
		var local_entries: Array = GameData.local_daily_scores.get(today, [])
		_render_leaderboard_rows(today, local_entries, false, -1)

func close_leaderboard_modal() -> void:
	if is_instance_valid(leaderboard_modal):
		leaderboard_modal.visible = false

func _on_leaderboard_updated(date_label: String, entries: Array, is_online: bool, player_rank: int) -> void:
	lb_last_is_online = is_online
	_render_leaderboard_rows(date_label, entries, is_online, player_rank)

func _render_leaderboard_rows(date_label: String, entries: Array, is_online: bool, player_rank: int) -> void:
	if not is_instance_valid(lb_rows_vb):
		return
	for ch in lb_rows_vb.get_children():
		lb_rows_vb.remove_child(ch)
		ch.queue_free()
	if is_instance_valid(lb_title_lbl):
		lb_title_lbl.text = GameData.t("DAILY OUTBREAK TOP 50 — %s" % date_label, "BXH DỊCH HẰNG NGÀY TOP 50 — %s" % date_label)
	if is_instance_valid(lb_status_lbl):
		var mode_txt := GameData.t("GLOBAL LIVE", "TRỰC TUYẾN") if is_online else GameData.t("LOCAL BOARD", "BẢNG CỤC BỘ")
		if player_rank > 0:
			lb_status_lbl.text = "%s  •  #%d" % [mode_txt, player_rank]
		else:
			lb_status_lbl.text = mode_txt
		lb_status_lbl.add_theme_color_override("font_color", UITheme.GREEN if is_online else UITheme.CYAN)
	if is_instance_valid(lb_empty_lbl):
		lb_empty_lbl.visible = entries.is_empty()
		lb_empty_lbl.text = GameData.t(
			"No Daily Outbreak runs recorded yet for %s. Play Daily Outbreak to claim Rank #1!" % date_label,
			"Chưa có lượt Dịch Hằng Ngày nào cho %s. Hãy chơi ngay để chiếm Hạng #1!" % date_label
		)
	for i in range(entries.size()):
		var item: Dictionary = entries[i]
		var is_self := str(item.get("client_id", "")) == GameData.leaderboard_client_id
		var row_panel := PanelContainer.new()
		row_panel.add_theme_stylebox_override(
			"panel",
			_make_compact_panel(Color("#1A2433") if is_self else UITheme.CARD_BG, UITheme.AMBER if is_self else UITheme.BORDER)
		)
		lb_rows_vb.add_child(row_panel)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		row_panel.add_child(hb)

		var rank_lbl := Label.new()
		rank_lbl.custom_minimum_size = Vector2(44, 0)
		rank_lbl.text = "#%d" % (i + 1)
		UITheme.apply_label(rank_lbl, true, 12, UITheme.AMBER if i < 3 or is_self else UITheme.MUTED)
		hb.add_child(rank_lbl)

		var cs_lbl := Label.new()
		cs_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cs_lbl.clip_text = true
		cs_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		cs_lbl.text = str(item.get("callsign", "SURVIVOR")) + (GameData.t(" (YOU)", " (BẠN)") if is_self else "")
		UITheme.apply_label(cs_lbl, is_self, 12, UITheme.TEXT if is_self else Color("#E2E8F0"))
		hb.add_child(cs_lbl)

		var op_lbl := Label.new()
		op_lbl.custom_minimum_size = Vector2(64, 0)
		var op_key: String = str(item.get("operator", "swat")).to_lower()
		var op_short_map: Dictionary = {
			"swat": GameData.t("SWAT", "SWAT"),
			"scout": GameData.t("SCOUT", "TR.SÁT"),
			"pyro": GameData.t("PYRO", "HỎA"),
			"medic": GameData.t("MEDIC", "QUÂN Y")
		}
		op_lbl.text = str(op_short_map.get(op_key, op_key.to_upper()))
		UITheme.apply_label(op_lbl, false, 11, UITheme.CYAN)
		hb.add_child(op_lbl)

		var dist_lbl := Label.new()
		dist_lbl.custom_minimum_size = Vector2(88, 0)
		var dist_code: String = str(item.get("district", ""))
		dist_lbl.text = GameData.t("SEC-12", "KHU 12") if dist_code == "quarantine_lab" else (GameData.t("SEC-9", "KHU 9") if dist_code == "industrial_yard" else GameData.t("SEC-7", "KHU 7"))
		UITheme.apply_label(dist_lbl, false, 11, UITheme.MUTED)
		hb.add_child(dist_lbl)

		var wave_lbl := Label.new()
		wave_lbl.custom_minimum_size = Vector2(68, 0)
		var cleared: bool = bool(item.get("victory", false))
		var w_num: int = int(item.get("wave", 1))
		wave_lbl.text = (GameData.t("WIN W%d", "THẮNG Đ%d") % w_num) if cleared else (GameData.t("WAVE %d", "ĐỢT %d") % w_num)
		UITheme.apply_label(wave_lbl, cleared, 11, UITheme.GREEN if cleared else UITheme.TEXT)
		hb.add_child(wave_lbl)

		var kills_lbl := Label.new()
		kills_lbl.custom_minimum_size = Vector2(72, 0)
		kills_lbl.text = GameData.t("%d KILLS", "%d HẠ") % int(item.get("kills", 0))
		UITheme.apply_label(kills_lbl, false, 11, UITheme.MUTED)
		hb.add_child(kills_lbl)

		var score_lbl := Label.new()
		score_lbl.custom_minimum_size = Vector2(84, 0)
		score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		score_lbl.text = GameData.t("%d PTS", "%d ĐIỂM") % int(item.get("score", 0))
		UITheme.apply_label(score_lbl, true, 12, UITheme.AMBER)
		hb.add_child(score_lbl)

func _on_locale_changed(_loc: String) -> void:
	_refresh()

func _make_lobby_panel(bg: Color = UITheme.PANEL_BG, border: Color = UITheme.BORDER, border_w: int = 2, top_accent_w: int = 3) -> StyleBoxFlat:
	## Translucent main lobby container allowing quarantine street art to show behind crisp accented borders.
	var sb := UITheme.make_panel(bg, border, 6, border_w)
	sb.border_width_top = top_accent_w
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb

func _make_compact_panel(bg: Color, border: Color, pad_y: int = 8) -> StyleBoxFlat:
	var panel := UITheme.make_panel(bg, border, 6, 1)
	panel.content_margin_left = 10
	panel.content_margin_right = 10
	panel.content_margin_top = pad_y
	panel.content_margin_bottom = pad_y
	panel.shadow_size = 0
	return panel

func _refresh_gamepad_chip() -> void:
	if not is_instance_valid(gamepad_chip_panel) or not is_instance_valid(gamepad_chip_lbl):
		return
	var connected: bool = not Input.get_connected_joypads().is_empty()
	gamepad_chip_panel.visible = connected
	if connected:
		gamepad_chip_lbl.text = GameData.t(
			"GAMEPAD CONNECTED • RS AIM • START PAUSE",
			"ĐÃ KẾT NỐI TAY CẦM • CẦN PHẢI NGẮM • START TẠM DỪNG"
		)

func _style_meta_card(button: Button, can_afford: bool = true) -> void:
	var normal: StyleBoxFlat = UITheme.make_btn(
		Color("#1B283A") if can_afford else Color("#111824"),
		Color("#D97706") if can_afford else Color("#273447"),
		6
	)
	normal.border_width_bottom = 2
	normal.shadow_color = Color(0, 0, 0, 0.42)
	normal.shadow_size = 3
	normal.shadow_offset = Vector2(0, 2)
	normal.content_margin_left = 8
	normal.content_margin_right = 8
	normal.content_margin_top = 5
	normal.content_margin_bottom = 5
	var hover: StyleBoxFlat = UITheme.make_btn(Color("#24354D"), UITheme.AMBER, 6)
	hover.border_width_bottom = 2
	hover.shadow_color = Color(0, 0, 0, 0.45)
	hover.shadow_size = 3
	hover.shadow_offset = Vector2(0, 2)
	hover.content_margin_left = 8
	hover.content_margin_right = 8
	hover.content_margin_top = 5
	hover.content_margin_bottom = 5
	var disabled_sb: StyleBoxFlat = UITheme.make_btn(Color("#111824"), Color("#273447"), 6)
	disabled_sb.border_width_bottom = 1
	disabled_sb.content_margin_left = 8
	disabled_sb.content_margin_right = 8
	disabled_sb.content_margin_top = 5
	disabled_sb.content_margin_bottom = 5
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_stylebox_override("disabled", disabled_sb)
	button.add_theme_color_override("font_disabled_color", Color("#7A8BA3"))

func _refresh() -> void:
	title_lbl.text = "Z-SURVIVOR: OUTBREAK"
	build_stamp_lbl.text = "BUILD " + _web_build_stamp()
	subtitle_lbl.text = GameData.t(
		"1 MELEE + 1 GUN • SCAVENGE TO SURVIVE • ENDURE 10 NIGHTS",
		"1 CẬN CHIẾN + 1 SÚNG • LỤC SOÁT ĐỂ SINH TỒN • TRỤ 10 ĐÊM"
	)
	best_lbl.text = GameData.t(
		"BEST: %d | SAVED: %d",
		"CAO NHẤT: %d | CỨU: %d"
	) % [GameData.best_wave, GameData.total_survivors_rescued]
	gold_lbl.text = GameData.t("SCRAP: %d", "PHẾ LIỆU: %d") % GameData.total_gold
	lang_btn.text = "EN / VI" if GameData.locale == "en" else "VI / EN"
	if story_btn:
		story_btn.text = GameData.t("STORY", "CỐT TRUYỆN")
	if is_instance_valid(ranks_btn):
		ranks_btn.text = GameData.t("TOP 50", "BXH 50")
	if is_instance_valid(lb_callsign_lbl):
		lb_callsign_lbl.text = GameData.t("CALLSIGN:", "BIỆT DANH:")
	if is_instance_valid(lb_save_callsign_btn):
		lb_save_callsign_btn.text = GameData.t("SAVE", "LƯU")
	if is_instance_valid(lb_play_daily_btn):
		lb_play_daily_btn.text = GameData.t("PLAY DAILY RUN", "CHƠI DỊCH NGÀY")
	if is_instance_valid(lb_close_btn):
		lb_close_btn.text = GameData.t("CLOSE", "ĐÓNG")
	if not lb_header_cols.is_empty():
		(lb_header_cols["rank"] as Label).text = GameData.t("RANK", "HẠNG")
		(lb_header_cols["callsign"] as Label).text = GameData.t("CALLSIGN", "BIỆT DANH")
		(lb_header_cols["op"] as Label).text = GameData.t("OP", "ĐN")
		(lb_header_cols["sector"] as Label).text = GameData.t("SECTOR", "KHU VỰC")
		(lb_header_cols["result"] as Label).text = GameData.t("RESULT", "KẾT QUẢ")
		(lb_header_cols["kills"] as Label).text = GameData.t("KILLS", "HẠ GỤC")
		(lb_header_cols["score"] as Label).text = GameData.t("SCORE", "ĐIỂM")
	_refresh_gamepad_chip()

	op_header_lbl.text = GameData.t("SELECT OPERATOR", "CHỌN ĐẶC NHIỆM")
	meta_header_lbl.text = GameData.t("PERMANENT ARMORY UPGRADES", "NÂNG CẤP VĨNH VIỄN")
	if camp_header_lbl:
		camp_header_lbl.text = GameData.t("RADIO CONTACTS — FIELD OBJECTIVES", "LIÊN LẠC RADIO — NHIỆM VỤ SINH TỒN")
	diff_header_lbl.text = GameData.t("THREAT LEVEL", "CẤP ĐỘ NGUY HIỂM")
	for sid in sector_buttons.keys():
		var s_btn: Button = sector_buttons[sid]
		var s_info: Dictionary = GameData.SECTORS[sid]
		var s_sel: bool = (str(sid) == GameData.selected_sector)
		s_btn.text = GameData.t(s_info["name_en"], s_info["name_vi"])
		UITheme.style_button(
			s_btn,
			Color("#1E293B") if s_sel else UITheme.CARD_BG,
			UITheme.CYAN if s_sel else UITheme.BORDER,
			UITheme.CYAN if s_sel else UITheme.TEXT
		)
	var dist_short := {
		"sector_7": GameData.t("SEC 7 • SUBURBS", "KHU 7 • NGOẠI Ô"),
		"industrial_yard": GameData.t("SEC 9 • YARD", "KHU 9 • XƯỞNG CÔNG NGHIỆP"),
		"quarantine_lab": GameData.t("SEC 12 • CRYO LAB", "KHU 12 • PHÒNG LAB")
	}
	for did in district_buttons.keys():
		var d_btn: Button = district_buttons[did]
		var d_sel: bool = (str(did) == GameData.selected_district)
		d_btn.text = str(dist_short.get(did, GameData.DISTRICTS[did]["name_en"]))
		var d_accent := Color("#22D3EE") if str(did) == "quarantine_lab" else UITheme.CYAN
		UITheme.style_button(
			d_btn,
			Color("#1E293B") if d_sel else UITheme.CARD_BG,
			d_accent if d_sel else UITheme.BORDER,
			d_accent if d_sel else UITheme.TEXT
		)
		for st: String in ["normal", "hover", "pressed", "disabled"]:
			var d_sb: StyleBoxFlat = d_btn.get_theme_stylebox(st) as StyleBoxFlat
			if d_sb:
				d_sb.content_margin_left = 4
				d_sb.content_margin_right = 4
				d_sb.content_margin_top = 4
				d_sb.content_margin_bottom = 4
	if is_instance_valid(district_summary_lbl):
		var district: Dictionary = GameData.get_district_data()
		var best_wave: int = int(GameData.best_wave_by_district.get(GameData.selected_district, 0))
		district_summary_lbl.text = "%s • %s • %s" % [
			GameData.t(district["summary_en"], district["summary_vi"]),
			GameData.t(district["loot_badge_en"], district["loot_badge_vi"]),
			GameData.t("BEST\u00A0WAVE\u00A0%d", "ĐỢT\u00A0TỐT\u00A0NHẤT\u00A0%d") % best_wave
		]
	deploy_btn.text = GameData.t("DEPLOY TO QUARANTINE ZONE", "TRIỂN KHAI CHIẾN ĐẤU")

	for op_id in op_buttons.keys():
		var btn: Button = op_buttons[op_id]
		var selected: bool = (str(op_id) == GameData.selected_operator)
		var op_names := {
			"swat": GameData.t("SWAT", "SWAT"),
			"scout": GameData.t("SCOUT", "TRINH SÁT"),
			"pyro": GameData.t("PYRO", "HỎA LỰC"),
			"medic": GameData.t("MEDIC", "QUÂN Y")
		}
		var rank_lbl: String = GameData.get_operator_rank_label(str(op_id))
		btn.text = "%s [R %s]" % [op_names[op_id], rank_lbl] if not rank_lbl.is_empty() else str(op_names[op_id])
		UITheme.style_button(
			btn,
			Color("#1E293B") if selected else UITheme.CARD_BG,
			UITheme.AMBER if selected else UITheme.BORDER,
			UITheme.AMBER if selected else UITheme.TEXT
		)
		for op_st: String in ["normal", "hover"]:
			var op_sb: StyleBoxFlat = btn.get_theme_stylebox(op_st) as StyleBoxFlat
			if op_sb:
				op_sb.shadow_color = Color(0, 0, 0, 0.45)
				op_sb.shadow_size = 3
				op_sb.shadow_offset = Vector2(0, 2)
				op_sb.border_width_bottom = 2

	var op := GameData.get_operator_data()
	var codec_tex := UITheme.get_codec_portrait(GameData.selected_operator)
	if codec_tex:
		op_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		op_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		op_portrait.texture = codec_tex
	elif ResourceLoader.exists(op["texture"]):
		op_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		op_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		op_portrait.texture = load(op["texture"])
	var op_rank_lbl: String = GameData.get_operator_rank_label(GameData.selected_operator)
	var rank_suffix: String = GameData.t(" • RANK %s" % op_rank_lbl, " • HẠNG %s" % op_rank_lbl) if not op_rank_lbl.is_empty() else ""
	op_role_lbl.text = "%s%s" % [GameData.t(op["role_en"], op["role_vi"]), rank_suffix]
	op_stats_lbl.text = GameData.t(op["desc_en"], op["desc_vi"])
	op_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	op_stats_lbl.custom_minimum_size.y = 38.0
	var melee_data: Dictionary = GameData.WEAPONS[op["starter_melee"]]
	var weapon_data: Dictionary = GameData.WEAPONS[op["starter_weapon"]]
	op_weapon_lbl.text = GameData.t(
		"Melee: %s • Gun: %s (%d/%d)",
		"Cận chiến: %s • Súng: %s (%d/%d)"
	) % [
		GameData.t(melee_data["name_en"], melee_data["name_vi"]),
		GameData.t(weapon_data["name_en"], weapon_data["name_vi"]),
		int(op["starting_ammo"]),
		int(op["starting_reserve"])
	]
	if is_instance_valid(op_mastery_lbl):
		var op_m_txt: String = ""
		if GameData.has_method("get_operator_mastery_bonus_text"):
			op_m_txt = str(GameData.call("get_operator_mastery_bonus_text", GameData.selected_operator))
		else:
			var fallback_mastery: Dictionary = {
				"swat": GameData.t("R II: +10% Reload • R IV: +4 Shells", "H II: +10% Nạp • H IV: +4 Đạn"),
				"scout": GameData.t("R II: +10% Search • R IV: +15 Stamina", "H II: +10% Lục • H IV: +15 Thể lực"),
				"pyro": GameData.t("R II: +10% Fire • R IV: +1 Powder", "H II: +10% Lửa • H IV: +1 Thuốc súng"),
				"medic": GameData.t("R II: +10% Heal • R IV: +1 Antibiotic", "H II: +10% Hồi • H IV: +1 Kháng sinh")
			}
			op_m_txt = str(fallback_mastery.get(GameData.selected_operator, ""))
		op_mastery_lbl.text = op_m_txt
		op_mastery_lbl.tooltip_text = op_m_txt

	var diff_names := [
		GameData.t("RECRUIT\nStandard", "TÂN BINH\nTiêu chuẩn"),
		GameData.t("VETERAN\n+35% HP • +25% Scrap", "CỰU BINH\n+35% Máu • +25% Phế"),
		GameData.t("APOCALYPSE\n+70% HP • +50% Scrap", "TẬN THẾ\n+70% Máu • +50% Phế")
	]
	for i in range(diff_buttons.size()):
		var db := diff_buttons[i]
		db.text = diff_names[i]
		db.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var sel := (i == GameData.danger_level)
		UITheme.style_button(
			db,
			Color("#271A1A") if (sel and i == 2) else (Color("#1E293B") if sel else UITheme.CARD_BG),
			UITheme.AMBER if sel else UITheme.BORDER,
			UITheme.TEXT
		)
		for state in ["normal", "hover", "pressed", "disabled"]:
			var style := db.get_theme_stylebox(state) as StyleBoxFlat
			if style:
				style.content_margin_left = 4
				style.content_margin_right = 4

	var meta_labels := {
		"ammo_scavenge": GameData.t("Ammo Scavenge +15%", "Đạn Lục Soát +15%"),
		"hp": GameData.t("Max HP +10", "Máu Tối Đa +10"),
		"speed": GameData.t("Move Speed +8%", "Tốc Chạy +8%"),
		"stamina": GameData.t("Max Stamina +20", "Thể Lực Tối Đa +20"),
		"armor": GameData.t("Armor +1", "Giáp +1"),
		"greed": GameData.t("Scrap Gain +15%", "Phế Liệu Rơi +15%")
	}
	for sk in meta_buttons.keys():
		var meta_card: Dictionary = meta_buttons[sk]
		var m_btn: Button = meta_card["button"]
		var lv: int = int(GameData.meta_upgrades.get(sk, 0))
		var cost := GameData.get_meta_cost(sk)
		var title_lbl_card: Label = meta_card["title"] as Label
		title_lbl_card.text = meta_labels[sk]
		var pips: Array = meta_card["pips"]
		for i in range(pips.size()):
			(pips[i] as ColorRect).color = UITheme.AMBER if i < lv else Color("#334155")
		var cost_label: Label = meta_card["cost"]
		cost_label.text = GameData.t("MAX", "TỐI ĐA") if lv >= 5 else GameData.t("%d SCRAP", "%d PHẾ") % cost
		m_btn.disabled = lv >= 5 or GameData.total_gold < cost
		var can_buy_meta: bool = not m_btn.disabled
		title_lbl_card.add_theme_color_override("font_color", UITheme.TEXT if can_buy_meta else Color("#CBD5E1"))
		cost_label.add_theme_color_override("font_color", UITheme.AMBER if can_buy_meta else Color("#94A3B8"))
		_style_meta_card(m_btn, can_buy_meta)

	if is_instance_valid(deploy_btn):
		deploy_btn.text = GameData.t("PLAY NOW", "CHƠI NGAY")
	if is_instance_valid(camp_upgrades_btn):
		camp_upgrades_btn.text = GameData.t("CAMP UPGRADES (%d)", "NÂNG CẤP TRẠI (%d)") % GameData.meta_scrap
	if is_instance_valid(mutators_btn):
		mutators_btn.text = GameData.t("MUTATORS (%d/%d)", "BIẾN THỂ (%d/%d)") % [GameData.active_mutators.size(), GameData.RUN_MUTATORS.size()]
	if is_instance_valid(mutators_modal_title_lbl):
		mutators_modal_title_lbl.text = GameData.t("OUTBREAK RUN MUTATORS", "BIẾN THỂ ĐỢT DỊCH")
	if is_instance_valid(mutators_bonus_lbl):
		var bonus_pct := int(round((GameData.get_mutator_meta_scrap_mult() - 1.0) * 100.0))
		mutators_bonus_lbl.text = GameData.t("META SCRAP: +%d%%", "PHẾ LIỆU TRẠI: +%d%%") % bonus_pct
	if is_instance_valid(mutators_close_btn):
		mutators_close_btn.text = GameData.t("CLOSE", "ĐÓNG")
	if is_instance_valid(mutators_hint_lbl):
		mutators_hint_lbl.text = GameData.t(
			"Toggle unlocked chaos mutators for extra Meta Scrap and rule-breaking starts (disabled in Daily runs).",
			"Bật các biến thể đã mở để nhận thêm Phế Liệu Trại và kỹ năng khởi đầu đặc biệt (tắt trong Dịch Hằng Ngày)."
		)
	for entry in GameData.RUN_MUTATORS:
		var mid: String = str(entry["id"])
		if not mutators_rows.has(mid):
			continue
		var m_ui: Dictionary = mutators_rows[mid]
		var unlocked: bool = GameData.is_mutator_unlocked(mid)
		var active: bool = GameData.has_mutator(mid)
		(m_ui["name"] as Label).text = GameData.t(str(entry["name_en"]), str(entry["name_vi"]))
		(m_ui["desc"] as Label).text = GameData.t(str(entry["desc_en"]), str(entry["desc_vi"]))
		var st_lbl: Label = m_ui["status"]
		var t_btn: Button = m_ui["toggle"]
		var m_card: PanelContainer = m_ui["card"]
		if not unlocked:
			st_lbl.text = GameData.t(str(entry["unlock_hint_en"]), str(entry["unlock_hint_vi"]))
			st_lbl.add_theme_color_override("font_color", UITheme.MUTED)
			t_btn.text = GameData.t("LOCKED", "KHÓA")
			t_btn.disabled = true
			UITheme.style_button(t_btn, UITheme.CARD_BG, UITheme.BORDER, UITheme.MUTED)
			m_card.add_theme_stylebox_override("panel", _make_compact_panel(UITheme.CARD_BG, UITheme.BORDER, 6))
		elif active:
			st_lbl.text = GameData.t("ACTIVE", "ĐANG BẬT")
			st_lbl.add_theme_color_override("font_color", Color("#E9D5FF"))
			t_btn.text = GameData.t("ON", "BẬT")
			t_btn.disabled = false
			UITheme.style_button(t_btn, Color("#3B0764"), Color("#C084FC"), Color("#F3E8FF"))
			m_card.add_theme_stylebox_override("panel", _make_compact_panel(Color("#1A1026"), Color("#C084FC"), 6))
		else:
			st_lbl.text = GameData.t("UNLOCKED", "ĐÃ MỞ")
			st_lbl.add_theme_color_override("font_color", UITheme.CYAN)
			t_btn.text = GameData.t("OFF", "TẮT")
			t_btn.disabled = false
			UITheme.style_button(t_btn, UITheme.CARD_BG, UITheme.BORDER, UITheme.TEXT)
			m_card.add_theme_stylebox_override("panel", _make_compact_panel(UITheme.CARD_BG, UITheme.BORDER, 6))
	if is_instance_valid(camp_modal_title_lbl):
		camp_modal_title_lbl.text = GameData.t("SAFEHOUSE META-UPGRADES", "NÂNG CẤP NHÀ AN TOÀN")
	if is_instance_valid(camp_scrap_lbl):
		camp_scrap_lbl.text = GameData.t("META SCRAP: %d", "PHẾ LIỆU TRẠI: %d") % GameData.meta_scrap
	if is_instance_valid(camp_close_btn):
		camp_close_btn.text = GameData.t("CLOSE", "ĐÓNG")
	if is_instance_valid(camp_daily_badge_lbl):
		camp_daily_badge_lbl.text = GameData.t(
			"Daily Outbreak uses a fair seed: Safehouse upgrades are disabled during Daily runs.",
			"Dịch Hằng Ngày dùng seed công bằng: Nâng cấp Nhà An Toàn sẽ tắt trong chế độ này."
		)
	for entry in GameData.SAFEHOUSE_UPGRADES:
		var uid: String = str(entry["id"])
		if not camp_upgrade_rows.has(uid):
			continue
		var row_ui: Dictionary = camp_upgrade_rows[uid]
		var rank: int = GameData.get_safehouse_upgrade_rank(uid)
		var max_rank: int = int(entry["max_rank"])
		var cost: int = GameData.get_safehouse_upgrade_cost(uid)
		(row_ui["name"] as Label).text = GameData.t(str(entry["name_en"]), str(entry["name_vi"]))
		(row_ui["desc"] as Label).text = GameData.t(str(entry["desc_en"]), str(entry["desc_vi"]))
		(row_ui["rank"] as Label).text = GameData.t("Rank %d/%d", "Cấp %d/%d") % [rank, max_rank]
		var pips: Array = row_ui["pips"]
		for pi in range(pips.size()):
			(pips[pi] as ColorRect).color = UITheme.CYAN if pi < rank else Color("#334155")
		var buy_btn: Button = row_ui["buy"]
		var is_max: bool = rank >= max_rank
		var can_afford: bool = not is_max and GameData.meta_scrap >= cost
		buy_btn.text = GameData.t("MAX", "TỐI ĐA") if is_max else GameData.t("%d META", "%d PHẾ TRẠI") % cost
		buy_btn.disabled = not can_afford
		UITheme.style_button(
			buy_btn,
			Color("#13312B") if can_afford else UITheme.CARD_BG,
			UITheme.CYAN if can_afford else UITheme.BORDER,
			UITheme.CYAN if can_afford else UITheme.MUTED
		)
	if is_instance_valid(daily_btn):
		var seed_info := GameData.get_utc_daily_seed_info()
		daily_btn.text = GameData.t("DAILY OUTBREAK (%s)", "DỊCH HẰNG NGÀY (%s)") % str(seed_info["label"])
	if npc_tabs.size() == GameData.CAMP_NPCS.size():
		for i in range(npc_tabs.size()):
			var sel := (i == selected_npc_idx)
			npc_tabs[i].text = GameData.t(GameData.CAMP_NPCS[i]["name"], GameData.CAMP_NPCS[i]["name_vi"])
			UITheme.style_button(npc_tabs[i], Color("#1E293B") if sel else UITheme.CARD_BG, UITheme.AMBER if sel else UITheme.BORDER, UITheme.AMBER if sel else UITheme.TEXT)
		var npc: Dictionary = GameData.CAMP_NPCS[selected_npc_idx]
		var nid: String = npc["id"]
		var prog := mini(GameData.get_quest_progress(nid), int(npc["goal"]))
		var goal := int(npc["goal"])
		var claimed := bool(GameData.quest_claimed.get(nid, false))
		npc_quest_lbl.text = "%s: %d/%d" % [GameData.t(npc["short_quest_en"], npc["short_quest_vi"]), prog, goal]
		for i in range(npc_reward_badges.size()):
			var badge: Label = npc_reward_badges[i]
			var suffix := str(i + 1)
			badge.text = GameData.t(npc["reward_badge_%s_en" % suffix], npc["reward_badge_%s_vi" % suffix])
			badge.get_parent().visible = not badge.text.is_empty()
		npc_claim_btn.text = GameData.t("DONE", "ĐÃ NHẬN") if claimed else GameData.t("CLAIM", "NHẬN")
		var claimable := not claimed and prog >= goal
		npc_claim_btn.disabled = not claimable
		if claimable:
			UITheme.style_button(npc_claim_btn, Color("#22C55E"), Color("#FDE047"), Color("#052E16"))
			_update_claim_button_pulse(true)
		else:
			UITheme.style_button(npc_claim_btn, UITheme.CARD_BG, UITheme.BORDER, UITheme.MUTED)
			_update_claim_button_pulse(false)

func _web_build_stamp() -> String:
	if OS.has_feature("web"):
		return str(JavaScriptBridge.eval("window.SURVIVOR_BUILD_STAMP || 'WEB-UNSTAMPED'"))
	return "DEV"

func _update_claim_button_pulse(enabled: bool) -> void:
	if _claim_pulse_active == enabled:
		return
	_claim_pulse_active = enabled
	if _claim_pulse_tween and _claim_pulse_tween.is_valid():
		_claim_pulse_tween.kill()
	_claim_pulse_tween = null
	npc_claim_btn.modulate = Color.WHITE
	if enabled:
		_claim_pulse_tween = create_tween().set_loops()
		_claim_pulse_tween.tween_property(npc_claim_btn, "modulate", Color(1.0, 1.16, 0.84), 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_claim_pulse_tween.tween_property(npc_claim_btn, "modulate", Color.WHITE, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
