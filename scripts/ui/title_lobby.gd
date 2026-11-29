class_name TitleLobby
extends CanvasLayer

signal start_requested

var root: Control
var op_buttons: Dictionary = {}
var op_name_lbl: Label
var op_role_lbl: Label
var op_desc_lbl: Label
var diff_buttons: Array[Button] = []
var meta_buttons: Dictionary = {}
var gold_lbl: Label
var best_lbl: Label
var lang_btn: Button
var story_btn: Button
var deploy_btn: Button
var story_modal: StoryModal
var selected_npc_idx: int = 0
var npc_tabs: Array[Button] = []
var npc_quote_lbl: Label
var npc_quest_lbl: Label
var npc_claim_btn: Button
var camp_header_lbl: Label
var title_lbl: Label
var subtitle_lbl: Label
var op_header_lbl: Label
var meta_header_lbl: Label
var diff_header_lbl: Label

func _ready() -> void:
	layer = 20
	_build_ui()
	GameData.locale_changed.connect(_on_locale_changed)
	GameData.gold_updated.connect(func(_t, _r): _refresh())
	_refresh()

func _build_ui() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = UITheme.BG_DARK
	root.add_child(bg)

	if ResourceLoader.exists("res://assets/textures/lobby_bg.png"):
		var bg_tex := TextureRect.new()
		bg_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg_tex.texture = load("res://assets/textures/lobby_bg.png")
		bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg_tex.modulate = Color(1, 1, 1, 0.42)
		root.add_child(bg_tex)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	root.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)

	# Top Bar
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	vbox.add_child(top)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title_box)

	title_lbl = Label.new()
	title_lbl.add_theme_font_size_override("font_size", 34)
	title_lbl.add_theme_color_override("font_color", UITheme.AMBER)
	if UITheme.bold_font():
		title_lbl.add_theme_font_override("font", UITheme.bold_font())
	title_box.add_child(title_lbl)

	subtitle_lbl = Label.new()
	subtitle_lbl.add_theme_font_size_override("font_size", 14)
	subtitle_lbl.add_theme_color_override("font_color", UITheme.MUTED)
	title_box.add_child(subtitle_lbl)

	best_lbl = Label.new()
	best_lbl.add_theme_font_size_override("font_size", 14)
	best_lbl.add_theme_color_override("font_color", UITheme.CYAN)
	best_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(best_lbl)

	gold_lbl = Label.new()
	gold_lbl.add_theme_font_size_override("font_size", 18)
	gold_lbl.add_theme_color_override("font_color", UITheme.AMBER)
	if UITheme.bold_font():
		gold_lbl.add_theme_font_override("font", UITheme.bold_font())
	gold_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(gold_lbl)

	lang_btn = Button.new()
	lang_btn.custom_minimum_size = Vector2(88, 38)
	UITheme.style_button(lang_btn, UITheme.CARD_BG, UITheme.CYAN, UITheme.CYAN)
	lang_btn.pressed.connect(func():
		SoundFX.play("click")
		GameData.toggle_locale()
	)
	top.add_child(lang_btn)

	story_btn = Button.new()
	story_btn.custom_minimum_size = Vector2(88, 38)
	UITheme.style_button(story_btn, UITheme.CARD_BG, UITheme.AMBER, UITheme.AMBER)
	story_btn.pressed.connect(func():
		if story_modal:
			story_modal.show_intro()
	)
	top.add_child(story_btn)

	# Main 2-Column Body
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 18)
	vbox.add_child(body)

	# Left Panel: Operator & Difficulty
	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.add_theme_stylebox_override("panel", UITheme.make_panel())
	body.add_child(left_panel)

	var left_vb := VBoxContainer.new()
	left_vb.add_theme_constant_override("separation", 12)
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
	op_grid.add_theme_constant_override("v_separation", 10)
	left_vb.add_child(op_grid)

	for op_id in ["swat", "scout", "pyro", "medic"]:
		var op: Dictionary = GameData.OPERATORS[op_id]
		var btn := Button.new()
		btn.text = op["name"]
		btn.custom_minimum_size = Vector2(210, 52)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func():
			SoundFX.play("click")
			GameData.selected_operator = op_id
			_refresh()
		)
		op_grid.add_child(btn)
		op_buttons[op_id] = btn

	var info_box := PanelContainer.new()
	info_box.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.CARD_BG, UITheme.BORDER, 8, 1))
	left_vb.add_child(info_box)

	var info_vb := VBoxContainer.new()
	info_vb.add_theme_constant_override("separation", 4)
	info_box.add_child(info_vb)

	op_name_lbl = Label.new()
	op_name_lbl.add_theme_font_size_override("font_size", 18)
	op_name_lbl.add_theme_color_override("font_color", UITheme.AMBER)
	if UITheme.bold_font():
		op_name_lbl.add_theme_font_override("font", UITheme.bold_font())
	info_vb.add_child(op_name_lbl)

	op_role_lbl = Label.new()
	op_role_lbl.add_theme_font_size_override("font_size", 13)
	op_role_lbl.add_theme_color_override("font_color", UITheme.CYAN)
	info_vb.add_child(op_role_lbl)

	op_desc_lbl = Label.new()
	op_desc_lbl.add_theme_font_size_override("font_size", 14)
	op_desc_lbl.add_theme_color_override("font_color", UITheme.TEXT)
	op_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_vb.add_child(op_desc_lbl)

	diff_header_lbl = Label.new()
	diff_header_lbl.add_theme_font_size_override("font_size", 15)
	diff_header_lbl.add_theme_color_override("font_color", UITheme.TEXT)
	if UITheme.bold_font():
		diff_header_lbl.add_theme_font_override("font", UITheme.bold_font())
	left_vb.add_child(diff_header_lbl)

	var diff_hb := HBoxContainer.new()
	diff_hb.add_theme_constant_override("separation", 10)
	left_vb.add_child(diff_hb)

	for i in range(3):
		var d_btn := Button.new()
		d_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d_btn.custom_minimum_size = Vector2(0, 42)
		var idx := i
		d_btn.pressed.connect(func():
			SoundFX.play("click")
			GameData.danger_level = idx
			_refresh()
		)
		diff_hb.add_child(d_btn)
		diff_buttons.append(d_btn)

	# Right Panel: Permanent Armory Meta-Upgrades
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", UITheme.make_panel())
	body.add_child(right_panel)

	var right_vb := VBoxContainer.new()
	right_vb.add_theme_constant_override("separation", 10)
	right_panel.add_child(right_vb)

	meta_header_lbl = Label.new()
	meta_header_lbl.add_theme_font_size_override("font_size", 16)
	meta_header_lbl.add_theme_color_override("font_color", UITheme.TEXT)
	if UITheme.bold_font():
		meta_header_lbl.add_theme_font_override("font", UITheme.bold_font())
	right_vb.add_child(meta_header_lbl)

	var meta_grid := GridContainer.new()
	meta_grid.columns = 2
	meta_grid.add_theme_constant_override("h_separation", 10)
	meta_grid.add_theme_constant_override("v_separation", 10)
	meta_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vb.add_child(meta_grid)

	for stat_key in ["damage", "hp", "speed", "magnet", "armor", "greed"]:
		var m_btn := Button.new()
		m_btn.custom_minimum_size = Vector2(200, 62)
		m_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sk: String = stat_key
		m_btn.pressed.connect(func():
			if GameData.buy_meta_upgrade(sk):
				SoundFX.play("shop_buy")
				_refresh()
			else:
				SoundFX.play("hit")
		)
		meta_grid.add_child(m_btn)
		meta_buttons[stat_key] = m_btn

	# Camp Survivors & Quests (Stardew-style Outpost Haven)
	camp_header_lbl = Label.new()
	camp_header_lbl.add_theme_font_size_override("font_size", 15)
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
		nb.text = GameData.CAMP_NPCS[i]["name"]
		var idx := i
		nb.pressed.connect(func():
			selected_npc_idx = idx
			_refresh()
		)
		npc_hb.add_child(nb)
		npc_tabs.append(nb)

	var camp_box := PanelContainer.new()
	camp_box.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.CARD_BG, UITheme.BORDER, 8, 1))
	right_vb.add_child(camp_box)

	var cvb := VBoxContainer.new()
	cvb.add_theme_constant_override("separation", 6)
	camp_box.add_child(cvb)

	npc_quote_lbl = Label.new()
	npc_quote_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	npc_quote_lbl.add_theme_font_size_override("font_size", 12)
	npc_quote_lbl.add_theme_color_override("font_color", UITheme.TEXT)
	cvb.add_child(npc_quote_lbl)

	var q_hb := HBoxContainer.new()
	q_hb.add_theme_constant_override("separation", 8)
	cvb.add_child(q_hb)

	npc_quest_lbl = Label.new()
	npc_quest_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	npc_quest_lbl.add_theme_font_size_override("font_size", 12)
	npc_quest_lbl.add_theme_color_override("font_color", UITheme.CYAN)
	q_hb.add_child(npc_quest_lbl)

	npc_claim_btn = Button.new()
	npc_claim_btn.custom_minimum_size = Vector2(120, 32)
	npc_claim_btn.pressed.connect(func():
		var npc_id: String = GameData.CAMP_NPCS[selected_npc_idx]["id"]
		if GameData.claim_npc_quest(npc_id):
			SoundFX.play("level_up")
			_refresh()
	)
	q_hb.add_child(npc_claim_btn)

	story_modal = StoryModal.new()
	add_child(story_modal)
	if not GameData.intro_seen and DisplayServer.get_name() != "headless":
		story_modal.show_intro()

	# Bottom Deploy CTA
	deploy_btn = Button.new()
	deploy_btn.custom_minimum_size = Vector2(0, 58)
	deploy_btn.add_theme_font_size_override("font_size", 22)
	UITheme.style_button(deploy_btn, UITheme.GREEN, Color("#15803D"), Color("#052E16"))
	deploy_btn.pressed.connect(func():
		SoundFX.play("click")
		visible = false
		emit_signal("start_requested")
	)
	vbox.add_child(deploy_btn)

func _on_locale_changed(_loc: String) -> void:
	_refresh()

func _refresh() -> void:
	title_lbl.text = "Z-SURVIVOR: OUTBREAK"
	subtitle_lbl.text = GameData.t(
		"HOLD 6 GUNS • SMASH CRATES FOR FOOD • SURVIVE 10 WAVES",
		"CẦM 6 KHẨU SÚNG • ĐẬP THÙNG TÌM THỨC ĂN • SỐNG SÓT 10 ĐỢT"
	)
	best_lbl.text = GameData.t("BEST WAVE: %d | SCORE: %d", "ĐỢT CAO NHẤT: %d | ĐIỂM: %d") % [GameData.best_wave, GameData.high_score]
	gold_lbl.text = GameData.t("SCRAP: %d", "PHẾ LIỆU: %d") % GameData.total_gold
	lang_btn.text = "EN / VI" if GameData.locale == "en" else "VI / EN"
	if story_btn:
		story_btn.text = GameData.t("STORY", "CỐT TRUYỆN")

	op_header_lbl.text = GameData.t("SELECT OPERATOR", "CHỌN ĐẶC NHIỆM")
	meta_header_lbl.text = GameData.t("PERMANENT ARMORY UPGRADES", "NÂNG CẤP VĨNH VIỄN")
	if camp_header_lbl:
		camp_header_lbl.text = GameData.t("RADIO CONTACTS — FIELD OBJECTIVES", "LIÊN LẠC RADIO — NHIỆM VỤ SINH TỒN")
	diff_header_lbl.text = GameData.t("THREAT LEVEL", "CẤP ĐỘ NGUY HIỂM")
	deploy_btn.text = GameData.t("DEPLOY TO QUARANTINE ZONE", "TRIỂN KHAI CHIẾN ĐẤU")

	for op_id in op_buttons.keys():
		var btn: Button = op_buttons[op_id]
		var selected: bool = (str(op_id) == GameData.selected_operator)
		UITheme.style_button(
			btn,
			Color("#1E293B") if selected else UITheme.CARD_BG,
			UITheme.AMBER if selected else UITheme.BORDER,
			UITheme.AMBER if selected else UITheme.TEXT
		)

	var op := GameData.get_operator_data()
	op_name_lbl.text = op["name"]
	op_role_lbl.text = GameData.t(op["role_en"], op["role_vi"])
	op_desc_lbl.text = GameData.t(op["desc_en"], op["desc_vi"])

	var diff_names := [
		GameData.t("RECRUIT", "TÂN BINH"),
		GameData.t("VETERAN (+35% HP)", "CỰU BINH (+35% HP)"),
		GameData.t("APOCALYPSE (+70% HP)", "TẬN THẾ (+70% HP)")
	]
	for i in range(diff_buttons.size()):
		var db := diff_buttons[i]
		db.text = diff_names[i]
		var sel := (i == GameData.danger_level)
		UITheme.style_button(
			db,
			Color("#271A1A") if (sel and i == 2) else (Color("#1E293B") if sel else UITheme.CARD_BG),
			UITheme.CRIMSON if (sel and i == 2) else (UITheme.CYAN if sel else UITheme.BORDER),
			UITheme.TEXT
		)

	var meta_labels := {
		"damage": GameData.t("Firepower +10%", "Hỏa Lực +10%"),
		"hp": GameData.t("Max HP +20", "Máu Tối Đa +20"),
		"speed": GameData.t("Move Speed +8%", "Tốc Chạy +8%"),
		"magnet": GameData.t("Pickup Radius +25%", "Hút Đồ +25%"),
		"armor": GameData.t("Armor +1", "Giáp +1"),
		"greed": GameData.t("Scrap Gain +15%", "Phế Liệu Rơi +15%")
	}
	for sk in meta_buttons.keys():
		var m_btn: Button = meta_buttons[sk]
		var lv: int = int(GameData.meta_upgrades.get(sk, 0))
		var cost := GameData.get_meta_cost(sk)
		m_btn.text = "%s (Lv.%d/5)\n%s" % [
			meta_labels[sk],
			lv,
			GameData.t("MAXED", "TỐI ĐA") if lv >= 5 else GameData.t("COST: %d SCRAP", "GIÁ: %d PHẾ LIỆU") % cost
		]
		m_btn.disabled = lv >= 5 or GameData.total_gold < cost
		UITheme.style_button(m_btn, UITheme.CARD_BG, UITheme.AMBER if not m_btn.disabled else UITheme.BORDER, UITheme.TEXT)

	if npc_tabs.size() == GameData.CAMP_NPCS.size():
		for i in range(npc_tabs.size()):
			var sel := (i == selected_npc_idx)
			UITheme.style_button(npc_tabs[i], Color("#1E293B") if sel else UITheme.CARD_BG, UITheme.GREEN if sel else UITheme.BORDER, UITheme.GREEN if sel else UITheme.TEXT)
		var npc: Dictionary = GameData.CAMP_NPCS[selected_npc_idx]
		var nid: String = npc["id"]
		var prog := mini(GameData.get_quest_progress(nid), int(npc["goal"]))
		var goal := int(npc["goal"])
		var claimed := bool(GameData.quest_claimed.get(nid, false))
		npc_quote_lbl.text = "%s (%s): %s" % [npc["name"], GameData.t(npc["role_en"], npc["role_vi"]), GameData.t(npc["quote_en"], npc["quote_vi"])]
		npc_quest_lbl.text = "%s (%d/%d) — %s" % [GameData.t(npc["quest_en"], npc["quest_vi"]), prog, goal, GameData.t(npc["reward_en"], npc["reward_vi"])]
		npc_claim_btn.text = GameData.t("CLAIMED", "ĐÃ NHẬN") if claimed else GameData.t("CLAIM", "NHẬN THƯỞNG")
		npc_claim_btn.disabled = claimed or prog < goal
		UITheme.style_button(npc_claim_btn, UITheme.GREEN if not npc_claim_btn.disabled else UITheme.CARD_BG, UITheme.GREEN if not npc_claim_btn.disabled else UITheme.BORDER, Color("#052E16") if not npc_claim_btn.disabled else UITheme.MUTED)
