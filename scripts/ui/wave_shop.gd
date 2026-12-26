class_name WaveShop
extends CanvasLayer

signal wave_continue

var panel: PanelContainer
var title_lbl: Label
var gold_lbl: Label
var repair_btn: Button
var arsenal_box: HBoxContainer
var offers_grid: GridContainer
var reroll_btn: Button
var craft_btn: Button
var craft_panel: PanelContainer
var craft_title_lbl: Label
var craft_close_btn: Button
var craft_recipe_btns: Array[Button] = []
var materials_lbl: Label
var next_btn: Button
var shop_root: Control
var draft_root: Control
var draft_heading_lbl: Label
var draft_instruction_lbl: Label
var draft_cards: HBoxContainer

const PERK_TAG_VI: Dictionary = {
	"STOMP": "GIẪM",
	"FIRE": "LỬA",
	"CHAIN": "CHUỖI",
	"TRAP": "BẪY",
	"DEFENSE": "PHÒNG THỦ",
	"TEMPO": "NHỊP ĐỘ",
	"BALLISTIC": "ĐẠN ĐẠO",
	"FEVER": "SỐT",
	"BASE": "CĂN CỨ",
	"CRYO": "BĂNG",
	"LOOT": "CHIẾN LỢI",
	"SURVIVAL": "SINH TỒN",
	"ACID": "AXIT",
	"KINETIC": "XUNG LỰC",
	"PARKOUR": "VƯỢT RÀO",
	"STEALTH": "ẨN NẤP",
	"APEX": "ĐẦU ĐÀN",
	"PERK": "KỸ NĂNG"
}

const MODIFIER_LABELS: Dictionary = {
	"incendiary": ["INCENDIARY", "ĐỐT CHÁY"],
	"piercing": ["PIERCING", "XUYÊN GIÁP"],
	"chain_shock": ["CHAIN SHOCK", "GIẬT LAN"],
	"crit_boost": ["CRIT BOOST", "CHÍ MẠNG"],
	"cryo_tipped": ["Cryo-Tipped", "Đầu Đạn Băng"],
	"vampiric": ["Vampiric", "Hút Huyết"],
	"corrosive": ["Corrosive", "Ăn Mòn"],
	"concussive": ["Concussive", "Chấn Động"]
}

var offers: Array[Dictionary] = []
var locked: Array[bool] = [false, false, false, false]
var reroll_cost: int = 15
var reroll_wave: int = -1
var mid_wave: bool = false

func _ready() -> void:
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build_ui()
	GameData.locale_changed.connect(func(_l: String) -> void:
		if visible:
			_refresh()
			if is_instance_valid(draft_root) and draft_root.visible:
				_build_draft_cards()
	)

func _localize_perk_tag(tag: String) -> String:
	var upper: String = tag.to_upper()
	return str(PERK_TAG_VI.get(upper, upper))

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var is_esc: bool = event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE)
	var is_pad_cancel: bool = event is InputEventJoypadButton and event.pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B
	if not (is_esc or is_pad_cancel):
		return
	if is_instance_valid(craft_panel) and craft_panel.visible:
		craft_panel.visible = false
		get_viewport().set_input_as_handled()
	elif is_instance_valid(shop_root) and shop_root.visible:
		_on_next_wave()
		get_viewport().set_input_as_handled()

func _build_ui() -> void:
	shop_root = ColorRect.new()
	shop_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	shop_root.color = Color(0.015, 0.024, 0.04, 0.84)
	add_child(shop_root)

	panel = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -460
	panel.offset_right = 460
	panel.offset_top = -252
	panel.offset_bottom = 252
	var ws_sb := UITheme.make_panel(Color(0.05, 0.075, 0.115, 0.97), UITheme.AMBER, 8, 2)
	ws_sb.shadow_color = Color(0, 0, 0, 0.72)
	ws_sb.shadow_size = 12
	ws_sb.shadow_offset = Vector2(0, 6)
	panel.add_theme_stylebox_override("panel", ws_sb)
	shop_root.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)

	# Header
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	vb.add_child(top)

	title_lbl = Label.new()
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_size_override("font_size", 21)
	title_lbl.add_theme_color_override("font_color", UITheme.AMBER)
	if UITheme.bold_font():
		title_lbl.add_theme_font_override("font", UITheme.bold_font())
	top.add_child(title_lbl)

	var scrap_pill := PanelContainer.new()
	scrap_pill.name = "ShopScrapPill"
	scrap_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var scrap_sb := StyleBoxFlat.new()
	scrap_sb.bg_color = Color("#231A0B")
	scrap_sb.border_color = Color("#F59E0B")
	scrap_sb.set_border_width_all(2)
	scrap_sb.set_corner_radius_all(4)
	scrap_sb.content_margin_left = 10
	scrap_sb.content_margin_right = 10
	scrap_sb.content_margin_top = 4
	scrap_sb.content_margin_bottom = 4
	scrap_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	scrap_sb.shadow_size = 3
	scrap_sb.shadow_offset = Vector2(0, 2)
	scrap_pill.add_theme_stylebox_override("panel", scrap_sb)
	top.add_child(scrap_pill)

	gold_lbl = Label.new()
	gold_lbl.add_theme_font_size_override("font_size", 15)
	gold_lbl.add_theme_color_override("font_color", UITheme.AMBER)
	if UITheme.bold_font():
		gold_lbl.add_theme_font_override("font", UITheme.bold_font())
	scrap_pill.add_child(gold_lbl)

	reroll_btn = Button.new()
	reroll_btn.custom_minimum_size = Vector2(180, 42)
	reroll_btn.add_theme_font_size_override("font_size", 13)
	if UITheme.bold_font():
		reroll_btn.add_theme_font_override("font", UITheme.bold_font())
	UITheme.style_button(reroll_btn, Color("#143B52"), Color("#7DD3FC"), Color("#E0F2FE"))
	for state: String in ["normal", "hover", "pressed"]:
		var r_sb: StyleBoxFlat = reroll_btn.get_theme_stylebox(state) as StyleBoxFlat
		if r_sb:
			if state == "hover":
				r_sb.bg_color = Color("#1B4D6B")
				r_sb.border_color = Color("#7DD3FC")
			r_sb.set_border_width_all(2)
			r_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.40)
			r_sb.shadow_size = 3
	reroll_btn.pressed.connect(_on_reroll)
	top.add_child(reroll_btn)

	# Equipped Guns Bar (Click to Merge or Sell)
	arsenal_box = HBoxContainer.new()
	arsenal_box.add_theme_constant_override("separation", 6)
	vb.add_child(arsenal_box)

	# Four compact radio-smuggler offers.
	offers_grid = GridContainer.new()
	offers_grid.columns = 4
	offers_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	offers_grid.add_theme_constant_override("h_separation", 8)
	offers_grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(offers_grid)

	# Footer Actions
	var bot := HBoxContainer.new()
	bot.add_theme_constant_override("separation", 18)
	vb.add_child(bot)

	repair_btn = Button.new()
	repair_btn.custom_minimum_size = Vector2(226, 44)
	UITheme.style_button(repair_btn, Color("#B91C47"), Color("#FFE4E6"), Color("#FFF1F2"))
	for st: String in ["normal", "hover", "pressed"]:
		var rps: StyleBoxFlat = repair_btn.get_theme_stylebox(st) as StyleBoxFlat
		if rps:
			if st == "hover":
				rps.bg_color = Color("#D62454")
				rps.border_color = Color("#FFE4E6")
			rps.set_border_width_all(2)
			rps.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
			rps.shadow_size = 3
			rps.shadow_offset = Vector2(0, 2)
	repair_btn.pressed.connect(_on_repair)
	bot.add_child(repair_btn)

	craft_btn = Button.new()
	craft_btn.custom_minimum_size = Vector2(134, 44)
	UITheme.style_button(craft_btn, Color("#132234"), Color("#38BDF8", 0.72), Color("#BAE6FD"))
	for st: String in ["normal", "hover", "pressed"]:
		var crs: StyleBoxFlat = craft_btn.get_theme_stylebox(st) as StyleBoxFlat
		if crs:
			crs.set_border_width_all(2)
			crs.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
			crs.shadow_size = 3
			crs.shadow_offset = Vector2(0, 2)
	craft_btn.pressed.connect(open_craft_panel)
	bot.add_child(craft_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot.add_child(spacer)

	next_btn = Button.new()
	next_btn.custom_minimum_size = Vector2(260, 42)
	UITheme.style_button(next_btn, UITheme.AMBER, Color("#B45309"), Color("#080B10"))
	for st: String in ["normal", "hover", "pressed"]:
		var nsb: StyleBoxFlat = next_btn.get_theme_stylebox(st) as StyleBoxFlat
		if nsb:
			nsb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
			nsb.shadow_size = 3
			nsb.shadow_offset = Vector2(0, 2)
	next_btn.pressed.connect(_on_next_wave)
	bot.add_child(next_btn)
	_build_draft_ui()
	_build_craft_panel()

func open_shop(is_mid_wave: bool = false) -> void:
	mid_wave = is_mid_wave
	shop_root.visible = true
	draft_root.visible = false
	craft_panel.visible = false
	if not is_mid_wave:
		if reroll_wave != GameData.current_wave:
			reroll_wave = GameData.current_wave
			reroll_cost = 15
		_roll_offers(true)
	elif offers.is_empty():
		_roll_offers(false)
	visible = true
	get_tree().paused = true
	AdManager.notify_gameplay_stop()
	_refresh()
	if is_instance_valid(next_btn):
		next_btn.grab_focus()

func open_craft_panel() -> void:
	if not visible or draft_root.visible:
		open_shop(false)
		shop_root.visible = true
		draft_root.visible = false
	craft_panel.visible = true
	_refresh_craft()

func _build_craft_panel() -> void:
	craft_panel = PanelContainer.new()
	craft_panel.set_anchors_preset(Control.PRESET_CENTER)
	craft_panel.offset_left = -310
	craft_panel.offset_right = 310
	craft_panel.offset_top = -222
	craft_panel.offset_bottom = 222
	craft_panel.custom_minimum_size = Vector2(620, 444)
	craft_panel.visible = false
	var craft_sb: StyleBoxFlat = UITheme.make_panel(UITheme.PANEL_BG, UITheme.CYAN, 10, 2)
	craft_sb.content_margin_top = 8
	craft_sb.content_margin_bottom = 8
	craft_panel.add_theme_stylebox_override("panel", craft_sb)
	shop_root.add_child(craft_panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 5)
	craft_panel.add_child(content)
	craft_title_lbl = Label.new()
	craft_title_lbl.text = GameData.t("SAFEHOUSE CRAFTING", "CHẾ TẠO NHÀ AN TOÀN")
	craft_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	craft_title_lbl.add_theme_font_size_override("font_size", 18)
	craft_title_lbl.add_theme_color_override("font_color", UITheme.CYAN)
	if UITheme.bold_font():
		craft_title_lbl.add_theme_font_override("font", UITheme.bold_font())
	content.add_child(craft_title_lbl)
	materials_lbl = Label.new()
	materials_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	materials_lbl.add_theme_font_size_override("font_size", 12)
	materials_lbl.add_theme_color_override("font_color", UITheme.TEXT)
	content.add_child(materials_lbl)
	var recipe_scroll := ScrollContainer.new()
	recipe_scroll.name = "CraftRecipeScroll"
	recipe_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	recipe_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	recipe_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(recipe_scroll)
	var recipe_list := VBoxContainer.new()
	recipe_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	recipe_list.add_theme_constant_override("separation", 5)
	recipe_scroll.add_child(recipe_list)
	craft_recipe_btns.clear()
	for recipe: Dictionary in [
		{"id": "weapon", "label_en": "Weapon + random modifier — 2 Parts + Powder / 40 Scrap", "label_vi": "Vũ khí + hiệu ứng — 2 Linh kiện + Thuốc súng / 40 Phế"},
		{"id": "gadget", "label_en": "Random throwable + charges — 2 Powder / 25 Scrap", "label_vi": "Vật ném ngẫu nhiên + lượt dùng — 2 Thuốc súng / 25 Phế"},
		{"id": "cryo_canister", "label_en": "Cryo Canister — Med Chem + Powder / 20 Scrap", "label_vi": "Bình Đạn Băng — Y tế + Thuốc súng / 20 Phế"},
		{"id": "stim", "label_en": "Survival Stim — Med Chemicals + Rations / 20 Scrap", "label_vi": "Thuốc sinh tồn — Hóa chất y tế + Lương thực / 20 Phế"},
		{"id": "barricade_kit", "label_en": "Barricade Kit — 3 Planks / 15 Scrap; repairs nearest door", "label_vi": "Bộ Chắn — 3 Ván / 15 Phế; sửa cửa gần nhất"},
		{"id": "suppressor_mod", "label_en": "Suppressor Mod — 1 Powder / 10 Scrap; -30 Noise", "label_vi": "Nòng Giảm Thanh — 1 Thuốc súng / 10 Phế; -30 Tiếng động"},
		{"id": "antibiotic_pack", "label_en": "Antibiotic Pack — 2 Med + 1 Ration / 20 Scrap", "label_vi": "Bộ Kháng Sinh — 2 Y tế + 1 Lương thực / 20 Phế"},
		{"id": "emp_mine", "label_en": "Proximity Arc Mine — 1 Part + 1 Powder / 24 Scrap", "label_vi": "Mìn Xung Điện — 1 Linh kiện + 1 Thuốc súng / 24 Phế"},
		{"id": "reforge_mod", "label_en": "Reforge Weapon Mod — 1 Part / 18 Scrap", "label_vi": "Đổi Mod Vũ Khí — 1 Linh kiện / 18 Phế"},
		{"id": "ammo_crate", "label_en": "Field Ammo Press — 1 Powder / 14 Scrap; crafts active gun ammo", "label_vi": "Ép Đạn Dã Chiến — 1 Thuốc súng / 14 Phế; đạn súng đang dùng"},
		{"id": "med_patch", "label_en": "Trauma Dressing — 1 Med Chem / 12 Scrap; +2 Bandages", "label_vi": "Băng Cầm Máu — 1 Y tế / 12 Phế; +2 Băng gạc"}
	]:
		var recipe_button := Button.new()
		recipe_button.custom_minimum_size = Vector2(0, 34)
		recipe_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		recipe_button.clip_text = true
		recipe_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		recipe_button.text = GameData.t(str(recipe["label_en"]), str(recipe["label_vi"]))
		recipe_button.add_theme_font_size_override("font_size", 12)
		UITheme.style_button(recipe_button, UITheme.CARD_BG, UITheme.BORDER, UITheme.TEXT)
		var recipe_id: String = str(recipe["id"])
		recipe_button.pressed.connect(func(): _craft_recipe(recipe_id))
		recipe_list.add_child(recipe_button)
		craft_recipe_btns.append(recipe_button)
	craft_close_btn = Button.new()
	craft_close_btn.text = GameData.t("BACK TO WORKBENCH", "QUAY LẠI BÀN CHẾ TẠO")
	craft_close_btn.custom_minimum_size = Vector2(0, 32)
	UITheme.style_button(craft_close_btn, UITheme.CARD_BG, UITheme.BORDER, UITheme.TEXT)
	craft_close_btn.pressed.connect(func(): craft_panel.visible = false)
	content.add_child(craft_close_btn)

func _craft_recipe(recipe_id: String) -> void:
	match recipe_id:
		"weapon":
			var result: Dictionary = GameData.craft_random_weapon()
			if result.is_empty():
				SoundFX.play("deny")
			else:
				SoundFX.play("level_up")
				var wid: String = str(result.get("id", ""))
				var w_entry: Dictionary = GameData.WEAPONS.get(wid, {}) as Dictionary
				var w_name: String = GameData.t(str(w_entry.get("name_en", wid)), str(w_entry.get("name_vi", wid))).to_upper()
				var mod_id: String = str(result.get("modifier", ""))
				var mod_pair: Array = MODIFIER_LABELS.get(mod_id, [mod_id.to_upper(), mod_id.to_upper()]) as Array
				var mod_name: String = GameData.t(str(mod_pair[0]), str(mod_pair[1])).to_upper()
				FloatingText.spawn(Vector2(480, 250), "%s • %s" % [w_name, mod_name], UITheme.AMBER, 16)
		"gadget":
			if GameData.craft_gadget():
				SoundFX.play("shop_buy")
			else:
				SoundFX.play("deny")
		"cryo_canister":
			if GameData.craft_cryo_canister():
				SoundFX.play("powerup")
			else:
				SoundFX.play("deny")
		"stim":
			if GameData.craft_survival_stim():
				SoundFX.play("powerup")
			else:
				SoundFX.play("deny")
		"barricade_kit":
			if GameData.craft_barricade_kit():
				SoundFX.play("shop_buy")
			else:
				SoundFX.play("deny")
		"suppressor_mod":
			if GameData.craft_suppressor_mod():
				SoundFX.play("reload")
			else:
				SoundFX.play("deny")
		"antibiotic_pack":
			if GameData.craft_antibiotic_pack():
				SoundFX.play("powerup")
			else:
				SoundFX.play("deny")
		"emp_mine":
			if GameData.has_method("craft_emp_mine") and bool(GameData.call("craft_emp_mine")):
				SoundFX.play("powerup")
			else:
				SoundFX.play("deny")
		"reforge_mod":
			var reforge_res: Dictionary = {}
			if GameData.has_method("reforge_weapon_modifier"):
				var res_v: Variant = GameData.call("reforge_weapon_modifier")
				if res_v is Dictionary:
					reforge_res = res_v as Dictionary
			if reforge_res.is_empty():
				SoundFX.play("deny")
			else:
				SoundFX.play("level_up")
				var r_wid: String = str(reforge_res.get("id", ""))
				var r_w_entry: Dictionary = GameData.WEAPONS.get(r_wid, {}) as Dictionary
				var r_w_name: String = GameData.t(str(r_w_entry.get("name_en", r_wid)), str(r_w_entry.get("name_vi", r_wid))).to_upper()
				var r_mod_id: String = str(reforge_res.get("modifier", ""))
				var r_mod_pair: Array = MODIFIER_LABELS.get(r_mod_id, [r_mod_id.to_upper(), r_mod_id.to_upper()]) as Array
				var r_mod_name: String = GameData.t(str(r_mod_pair[0]), str(r_mod_pair[1])).to_upper()
				FloatingText.spawn(
					Vector2(480, 250),
					GameData.t("REFORGED: %s • %s", "ĐÃ ĐỔI MOD: %s • %s") % [r_w_name, r_mod_name],
					UITheme.AMBER,
					16
				)
		"ammo_crate":
			var ammo_res: Dictionary = {}
			if GameData.has_method("craft_ammo_crate"):
				var a_res_v: Variant = GameData.call("craft_ammo_crate")
				if a_res_v is Dictionary:
					ammo_res = a_res_v as Dictionary
			if ammo_res.is_empty():
				SoundFX.play("deny")
			else:
				SoundFX.play("powerup")
				FloatingText.spawn(
					Vector2(480, 250),
					GameData.t("+%d %s AMMO", "+%d ĐẠN %s") % [int(ammo_res.get("amount", 0)), str(ammo_res.get("ammo_type", "9mm")).to_upper()],
					UITheme.CYAN,
					15
				)
		"med_patch":
			var crafted_bd: int = int(GameData.call("craft_bandage_pack")) if GameData.has_method("craft_bandage_pack") else 0
			if crafted_bd <= 0:
				SoundFX.play("deny")
			else:
				SoundFX.play("powerup")
				FloatingText.spawn(
					Vector2(480, 250),
					GameData.t("+%d BANDAGES", "+%d BĂNG GẠC") % crafted_bd,
					UITheme.EMERALD,
					15
				)
	_refresh()
	_refresh_craft()

func _wb_cost(base_cost: int) -> int:
	if GameData.has_method("get_workbench_cost"):
		return int(GameData.call("get_workbench_cost", base_cost))
	return base_cost

func _refresh_craft() -> void:
	if not is_instance_valid(materials_lbl):
		return
	if is_instance_valid(craft_title_lbl):
		craft_title_lbl.text = GameData.t("SAFEHOUSE CRAFTING", "CHẾ TẠO NHÀ AN TOÀN")
	if is_instance_valid(craft_close_btn):
		craft_close_btn.text = GameData.t("BACK TO WORKBENCH", "QUAY LẠI BÀN CHẾ TẠO")
	var recipe_labels: Array[String] = [
		GameData.t("Weapon + random modifier — 2 Parts + Powder / %d Scrap", "Vũ khí + hiệu ứng — 2 Linh kiện + Thuốc súng / %d Phế") % _wb_cost(40),
		GameData.t("Random throwable + charges — 2 Powder / %d Scrap", "Vật ném ngẫu nhiên + lượt dùng — 2 Thuốc súng / %d Phế") % _wb_cost(25),
		GameData.t("Cryo Canister — Med Chem + Powder / %d Scrap", "Bình Đạn Băng — Y tế + Thuốc súng / %d Phế") % _wb_cost(20),
		GameData.t("Survival Stim — Med Chemicals + Rations / %d Scrap", "Thuốc sinh tồn — Hóa chất y tế + Lương thực / %d Phế") % _wb_cost(20),
		GameData.t("Barricade Kit — 3 Planks / %d Scrap; repairs nearest door", "Bộ Chắn — 3 Ván / %d Phế; sửa cửa gần nhất") % _wb_cost(15),
		GameData.t("Suppressor Mod — 1 Powder / %d Scrap; -30 Noise", "Nòng Giảm Thanh — 1 Thuốc súng / %d Phế; -30 Tiếng động") % _wb_cost(10),
		GameData.t("Antibiotic Pack — 2 Med + 1 Ration / %d Scrap", "Bộ Kháng Sinh — 2 Y tế + 1 Lương thực / %d Phế") % _wb_cost(20),
		GameData.t("Proximity Arc Mine — 1 Part + 1 Powder / %d Scrap", "Mìn Xung Điện — 1 Linh kiện + 1 Thuốc súng / %d Phế") % _wb_cost(24),
		GameData.t("Reforge Weapon Mod — 1 Part / %d Scrap", "Đổi Mod Vũ Khí — 1 Linh kiện / %d Phế") % _wb_cost(18),
		GameData.t("Field Ammo Press — 1 Powder / %d Scrap; crafts active gun ammo", "Ép Đạn Dã Chiến — 1 Thuốc súng / %d Phế; đạn súng đang dùng") % _wb_cost(14),
		GameData.t("Trauma Dressing — 1 Med Chem / %d Scrap; +2 Bandages", "Băng Cầm Máu — 1 Y tế / %d Phế; +2 Băng gạc") % _wb_cost(12)
	]
	for i in range(mini(recipe_labels.size(), craft_recipe_btns.size())):
		craft_recipe_btns[i].text = recipe_labels[i]
	materials_lbl.text = GameData.t(
		"PARTS %d  •  POWDER %d  •  MED %d  •  RATIONS %d  •  SCRAP %d",
		"LINH KIỆN %d  •  THUỐC SÚNG %d  •  Y TẾ %d  •  LƯƠNG THỰC %d  •  PHẾ %d"
	) % [
		int(GameData.run_materials["gun_parts"]), int(GameData.run_materials["gunpowder"]),
		int(GameData.run_materials["med_chemicals"]), int(GameData.run_materials["food_rations"]), GameData.run_gold
	]
	if craft_recipe_btns.size() < 11:
		return
	craft_recipe_btns[0].disabled = not GameData.can_craft_weapon() or mid_wave
	craft_recipe_btns[1].disabled = not GameData.can_craft_gadget() or mid_wave
	craft_recipe_btns[2].disabled = not GameData.can_craft_cryo_canister() or mid_wave
	craft_recipe_btns[3].disabled = not GameData.can_craft_stim() or mid_wave
	craft_recipe_btns[4].disabled = not GameData.can_craft_barricade_kit() or mid_wave
	craft_recipe_btns[5].disabled = not GameData.can_craft_suppressor_mod() or mid_wave
	craft_recipe_btns[6].disabled = not GameData.can_craft_antibiotic_pack() or mid_wave
	var can_emp: bool = GameData.has_method("can_craft_emp_mine") and bool(GameData.call("can_craft_emp_mine"))
	craft_recipe_btns[7].disabled = not can_emp or mid_wave
	var can_reforge: bool = GameData.has_method("can_reforge_weapon") and bool(GameData.call("can_reforge_weapon"))
	craft_recipe_btns[8].disabled = not can_reforge or mid_wave
	var can_ammo: bool = GameData.has_method("can_craft_ammo_crate") and bool(GameData.call("can_craft_ammo_crate"))
	craft_recipe_btns[9].disabled = not can_ammo or mid_wave
	var can_bd: bool = GameData.has_method("can_craft_bandage_pack") and bool(GameData.call("can_craft_bandage_pack"))
	craft_recipe_btns[10].disabled = not can_bd or mid_wave

func open_scavenged_draft() -> void:
	if not GameData.has_scavenged_draft():
		open_shop(false)
		return
	mid_wave = false
	visible = true
	get_tree().paused = true
	shop_root.visible = false
	draft_root.visible = true
	_build_draft_cards()

func _build_draft_ui() -> void:
	draft_root = Control.new()
	draft_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	draft_root.visible = false
	add_child(draft_root)

	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.01, 0.02, 0.035, 0.9)
	draft_root.add_child(shade)

	var draft_panel := PanelContainer.new()
	draft_panel.set_anchors_preset(Control.PRESET_CENTER)
	draft_panel.offset_left = -440
	draft_panel.offset_right = 440
	draft_panel.offset_top = -220
	draft_panel.offset_bottom = 220
	draft_panel.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.PANEL_BG, UITheme.CYAN, 12, 2))
	draft_root.add_child(draft_panel)

	var draft_vb := VBoxContainer.new()
	draft_vb.add_theme_constant_override("separation", 10)
	draft_panel.add_child(draft_vb)

	draft_heading_lbl = Label.new()
	draft_heading_lbl.text = GameData.t("SCAVENGED LOOT", "CHIẾN LỢI PHẨM")
	draft_heading_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	draft_heading_lbl.add_theme_font_size_override("font_size", 23)
	draft_heading_lbl.add_theme_color_override("font_color", UITheme.CYAN)
	if UITheme.bold_font():
		draft_heading_lbl.add_theme_font_override("font", UITheme.bold_font())
	draft_vb.add_child(draft_heading_lbl)

	draft_instruction_lbl = Label.new()
	draft_instruction_lbl.text = GameData.t("Choose one free field upgrade before using the workbench.", "Chọn một nâng cấp miễn phí trước khi dùng bàn chế tạo.")
	draft_instruction_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	draft_instruction_lbl.add_theme_font_size_override("font_size", 14)
	draft_instruction_lbl.add_theme_color_override("font_color", UITheme.TEXT)
	draft_vb.add_child(draft_instruction_lbl)

	draft_cards = HBoxContainer.new()
	draft_cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	draft_cards.add_theme_constant_override("separation", 10)
	draft_vb.add_child(draft_cards)

func _build_draft_cards() -> void:
	if is_instance_valid(draft_heading_lbl):
		draft_heading_lbl.text = GameData.t("SCAVENGED LOOT", "CHIẾN LỢI PHẨM")
	if is_instance_valid(draft_instruction_lbl):
		draft_instruction_lbl.text = GameData.t("Choose one free field upgrade before using the workbench.", "Chọn một nâng cấp miễn phí trước khi dùng bàn chế tạo.")
	for child in draft_cards.get_children():
		draft_cards.remove_child(child)
		child.queue_free()
	var item_pool: Array[Dictionary] = GameData.SHOP_ITEMS.duplicate()
	item_pool.shuffle()
	var perk_pool: Array[Dictionary] = GameData.get_unowned_perks()
	perk_pool.shuffle()
	var choices: Array[Dictionary] = []
	var weapon_choice := _draft_weapon_choice()
	if perk_pool.size() >= 2:
		choices.append({"type": "perk", "data": perk_pool[0]})
		choices.append({"type": "perk", "data": perk_pool[1]})
		if not weapon_choice.is_empty():
			choices.append(weapon_choice)
		else:
			choices.append({"type": "scrap"})
	elif perk_pool.size() == 1:
		choices.append({"type": "perk", "data": perk_pool[0]})
		if not weapon_choice.is_empty():
			choices.append(weapon_choice)
		else:
			choices.append({"type": "item", "data": item_pool[0]})
		choices.append({"type": "scrap"})
	else:
		if not weapon_choice.is_empty():
			choices.append(weapon_choice)
			choices.append({"type": "item", "data": item_pool[0]})
		else:
			choices.append({"type": "item", "data": item_pool[0]})
			choices.append({"type": "item", "data": item_pool[1]})
		choices.append({"type": "scrap"})
	choices.shuffle()
	for i in range(choices.size()):
		var choice: Dictionary = choices[i]
		var is_perk_card: bool = choice["type"] == "perk"
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", UITheme.make_panel(Color("#1A1328") if is_perk_card else UITheme.CARD_BG, Color("#C084FC") if is_perk_card else UITheme.BORDER, 8, 2 if is_perk_card else 1))
		draft_cards.add_child(card)

		var content := VBoxContainer.new()
		content.alignment = BoxContainer.ALIGNMENT_CENTER
		content.add_theme_constant_override("separation", 6)
		card.add_child(content)
		if is_perk_card:
			var badge := Label.new()
			var raw_tag: String = str((choice["data"] as Dictionary).get("tag", "PERK"))
			badge.text = GameData.t("SYNERGY • %s" % raw_tag, "CỘNG HƯỞNG • %s" % _localize_perk_tag(raw_tag))
			badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			badge.add_theme_font_size_override("font_size", 11)
			badge.add_theme_color_override("font_color", UITheme.AMBER)
			content.add_child(badge)
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(64, 64)
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var title := ""
		var description := ""
		var accent := UITheme.CYAN
		if is_perk_card:
			var perk: Dictionary = choice["data"]
			var p_icon := _perk_icon_path(perk)
			if ResourceLoader.exists(p_icon):
				icon.texture = UITheme.cropped_icon_texture(load(p_icon) as Texture2D)
			title = GameData.t(str(perk["name_en"]), str(perk["name_vi"]))
			description = GameData.t(str(perk["desc_en"]), str(perk["desc_vi"]))
			accent = Color("#C084FC")
		elif choice["type"] == "scrap":
			icon.texture = UITheme.cropped_icon_texture(load("res://assets/textures/coin.png") as Texture2D)
			title = GameData.t("Field Salvage", "Phế Liệu")
			description = GameData.t("+20 Scrap", "+20 Phế Liệu")
			accent = UITheme.AMBER
		elif choice["type"] == "weapon":
			var weapon_data: Dictionary = GameData.WEAPONS[choice["id"]]
			var texture_path: String = weapon_data["texture"]
			if ResourceLoader.exists(texture_path):
				icon.texture = UITheme.cropped_icon_texture(load(texture_path) as Texture2D)
			var weapon_name := GameData.t(weapon_data["name_en"], weapon_data["name_vi"])
			title = "%s T%d" % [weapon_name, int(choice["tier"])]
			description = GameData.t("Merge a matching tier or fill an open slot.", "Ghép cùng cấp hoặc thêm vào ô trống.")
			accent = UITheme.TIER_COLORS[clampi(int(choice["tier"]) - 1, 0, UITheme.TIER_COLORS.size() - 1)]
		else:
			var item: Dictionary = choice["data"]
			var icon_path := _gear_icon_path(item)
			if ResourceLoader.exists(icon_path):
				icon.texture = UITheme.cropped_icon_texture(load(icon_path) as Texture2D)
			title = GameData.t(item["name_en"], item["name_vi"])
			description = GameData.t(item["desc_en"], item["desc_vi"])
		content.add_child(icon)
		var title_lbl := Label.new()
		title_lbl.text = title
		title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title_lbl.add_theme_font_size_override("font_size", 15)
		title_lbl.add_theme_color_override("font_color", accent)
		title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		content.add_child(title_lbl)
		var desc_lbl := Label.new()
		desc_lbl.text = description
		desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		desc_lbl.add_theme_font_size_override("font_size", 13)
		desc_lbl.add_theme_color_override("font_color", UITheme.MUTED)
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		content.add_child(desc_lbl)
		var choose_btn := Button.new()
		choose_btn.text = GameData.t("TAKE FREE", "NHẬN MIỄN PHÍ")
		choose_btn.custom_minimum_size = Vector2(0, 40)
		UITheme.style_button(choose_btn, UITheme.GREEN, Color("#15803D"), Color("#052E16"))
		choose_btn.pressed.connect(func(): _choose_draft_offer(choice))
		content.add_child(choose_btn)

func _draft_weapon_choice() -> Dictionary:
	var weapon_id: String
	var tier := 1
	if GameData.equipped_weapons.size() >= GameData.MAX_WEAPON_SLOTS:
		var mergeable: Array[Dictionary] = []
		for owned in GameData.equipped_weapons:
			if int(owned["tier"]) < GameData.MAX_WEAPON_TIER:
				mergeable.append(owned)
		if mergeable.is_empty():
			return {}
		var selected: Dictionary = mergeable[randi() % mergeable.size()]
		weapon_id = str(selected["id"])
		tier = int(selected["tier"])
	else:
		var weapon_keys := GameData.get_shop_weapon_ids()
		weapon_id = str(weapon_keys[randi() % weapon_keys.size()])
	return {"type": "weapon", "id": weapon_id, "tier": tier}

func _choose_draft_offer(choice: Dictionary) -> void:
	if choice["type"] == "perk":
		var perk: Dictionary = choice["data"]
		GameData.grant_perk(str(perk["id"]))
		FloatingText.spawn(Vector2(480, 220), GameData.t("SYNERGY: %s!" % str(perk["name_en"]).to_upper(), "CỘNG HƯỞNG: %s!" % str(perk["name_vi"]).to_upper()), Color("#C084FC"), 17)
	elif choice["type"] == "scrap":
		GameData.run_gold += 20
		GameData.emit_signal("gold_updated", GameData.total_gold, GameData.run_gold)
	elif choice["type"] == "weapon":
		var result := GameData.loot_weapon(str(choice["id"]), int(choice["tier"]))
		if result == 0:
			SoundFX.play("deny")
			return
		SoundFX.play("level_up" if result == 2 else "shop_buy")
	else:
		GameData.apply_gear_item(choice["data"])
	GameData.consume_scavenged_draft()
	SoundFX.play("level_up")
	open_shop(false)

func _perk_icon_path(perk: Dictionary) -> String:
	var filename := "bio_vial.png"
	match str(perk.get("icon_hint", "")):
		"gun":
			filename = "icon_ammo_dmg.png"
		"shield":
			filename = "riot_shield.png"
		"bomb":
			filename = "frag_grenade.png"
		"food":
			filename = "food_burger.png"
		"magnet":
			filename = "super_magnet.png"
		"boot":
			filename = "icon_boot.png"
		"medkit":
			filename = "medkit_food.png"
		"blade":
			filename = "melee_knife.png"
		_:
			filename = "bio_vial.png"
	return "res://assets/textures/" + filename

func _gear_icon_path(item: Dictionary) -> String:
	var filename := "medkit_food.png"
	match str(item.get("stat", "")):
		"armor", "composite_armor":
			filename = "riot_shield.png"
		"hp":
			filename = "medkit_food.png"
		"lifesteal", "stamina", "hazmat_filter":
			filename = "bio_vial.png"
		"healing":
			filename = "medkit_food.png"
		"magnet":
			filename = "super_magnet.png"
		"damage", "fire_rate", "crit", "tactical_rig":
			filename = "icon_ammo_dmg.png"
		"speed", "kinetic_boots":
			filename = "icon_boot.png"
	return "res://assets/textures/" + filename

func _roll_offers(respect_locks: bool = true) -> void:
	offers.resize(4)
	var weapon_keys := GameData.WEAPONS.keys()
	var perk_pool := GameData.get_unowned_perks()
	perk_pool.shuffle()
	var used_perk_ids: Dictionary = {}
	var has_perk_offer := false
	for i in range(4):
		if respect_locks and locked[i] and not offers[i].is_empty():
			if offers[i].get("type", "") == "perk":
				var locked_pid := str(offers[i]["data"]["id"])
				if not GameData.has_perk(locked_pid):
					used_perk_ids[locked_pid] = true
					has_perk_offer = true
			continue
		if i % 2 == 0:
			var wid: String = weapon_keys[randi() % weapon_keys.size()]
			var w: Dictionary = GameData.WEAPONS[wid]
			var roll := randf()
			var tier := 1 if roll < 0.58 else (2 if roll < 0.86 else (3 if roll < 0.97 else 4))
			var price := int(round(float(w["price"]) * pow(1.55, float(tier - 1))))
			offers[i] = {"type": "weapon", "id": wid, "tier": tier, "price": price}
		else:
			var picked_perk := {}
			if not has_perk_offer or randf() < 0.35:
				for p in perk_pool:
					var pid := str(p["id"])
					if not used_perk_ids.has(pid):
						picked_perk = p
						used_perk_ids[pid] = true
						has_perk_offer = true
						break
			if not picked_perk.is_empty():
				offers[i] = {"type": "perk", "data": picked_perk, "tier": 3, "price": int(picked_perk["price"])}
			elif randf() < 0.35:
				var bim_pool: Array[String] = []
				if GameData.selected_district == "quarantine_lab":
					bim_pool = ["cryo_grenade", "cryo_grenade", "molotov", "nail_bomb", "emp_mine"]
				elif GameData.selected_district == "industrial_yard":
					bim_pool = ["emp_mine", "emp_mine", "nail_bomb", "molotov", "cryo_grenade"]
				else:
					bim_pool = ["molotov", "nail_bomb", "firecracker", "cryo_grenade", "emp_mine"]
				var bid: String = bim_pool[randi() % bim_pool.size()]
				if not GameData.BIMS.has(bid):
					bid = "molotov"
				var bdata: Dictionary = GameData.BIMS[bid] as Dictionary
				offers[i] = {"type": "bim", "id": bid, "tier": 2, "price": int(bdata.get("price", 32))}
			else:
				var item: Dictionary = GameData.SHOP_ITEMS[randi() % GameData.SHOP_ITEMS.size()]
				offers[i] = {"type": "item", "data": item, "tier": 1, "price": int(item["price"])}
	if not has_perk_offer and not perk_pool.is_empty():
		for i in range(3, -1, -1):
			if respect_locks and locked[i] and not offers[i].is_empty():
				continue
			var fp: Dictionary = perk_pool[0]
			offers[i] = {"type": "perk", "data": fp, "tier": 3, "price": int(fp["price"])}
			break

func _on_reroll() -> void:
	var eff_reroll_cost: int = _wb_cost(reroll_cost)
	if GameData.run_gold < eff_reroll_cost:
		SoundFX.play("deny")
		return
	GameData.run_gold -= eff_reroll_cost
	reroll_cost += 5
	GameData.emit_signal("gold_updated", GameData.total_gold, GameData.run_gold)
	_roll_offers(true)
	SoundFX.play("shop_buy")
	_refresh()

func _on_repair() -> void:
	if GameData.run_gold < 25:
		SoundFX.play("deny")
		return
	GameData.run_gold -= 25
	GameData.emit_signal("gold_updated", GameData.total_gold, GameData.run_gold)
	var pl := get_tree().get_first_node_in_group("player")
	if is_instance_valid(pl) and pl.has_method("heal"):
		pl.heal(35.0)
	SoundFX.play("shop_buy")
	_refresh()

func _on_next_wave() -> void:
	SoundFX.play("click")
	visible = false
	get_tree().paused = false
	AdManager.notify_gameplay_start()
	if not mid_wave:
		emit_signal("wave_continue")

func _make_framed_icon(tex: Texture2D, accent: Color, box_size: Vector2) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.name = "IconFrame"
	frame.custom_minimum_size = box_size
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#0B111A")
	sb.border_color = Color(accent.r, accent.g, accent.b, 0.78)
	sb.set_border_width_all(1)
	sb.border_width_bottom = 2
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(5)
	frame.add_theme_stylebox_override("panel", sb)

	var stack := Control.new()
	stack.custom_minimum_size = box_size - Vector2(10.0, 10.0)
	frame.add_child(stack)

	var glow := TextureRect.new()
	glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	glow.texture = UITheme.radial_light_texture()
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.modulate = Color(accent.r, accent.g, accent.b, 0.28)
	stack.add_child(glow)

	var icon := TextureRect.new()
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon.texture = UITheme.cropped_icon_texture(tex)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	stack.add_child(icon)
	return frame

func _refresh() -> void:
	title_lbl.text = GameData.t("SAFEHOUSE WORKBENCH — WAVE %d", "BÀN CHẾ TẠO — ĐỢT %d") % GameData.current_wave
	gold_lbl.text = GameData.t("SCRAP: %d", "PHẾ LIỆU: %d") % GameData.run_gold
	var eff_reroll: int = _wb_cost(reroll_cost)
	reroll_btn.text = GameData.t("REROLL (%d SCRAP)", "ĐỔI (%d PHẾ)") % eff_reroll
	reroll_btn.disabled = GameData.run_gold < eff_reroll
	repair_btn.text = GameData.t("REPAIR +35 HP (25 SCRAP)", "HỒI +35 MÁU (25 PHẾ)")
	repair_btn.disabled = GameData.run_gold < 25
	craft_btn.text = GameData.t("CRAFT", "CHẾ TẠO")
	craft_btn.disabled = mid_wave
	next_btn.text = GameData.t("BEGIN HORDE NIGHT", "BẮT ĐẦU ĐÊM BẦY ĐÀN")

	# Refresh Arsenal Slots
	for c in arsenal_box.get_children():
		arsenal_box.remove_child(c)
		c.queue_free()
	for i in range(GameData.MAX_WEAPON_SLOTS):
		var slot := PanelContainer.new()
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.custom_minimum_size = Vector2(0, 62)
		var has_w := i < GameData.equipped_weapons.size()
		var tier := int(GameData.equipped_weapons[i]["tier"]) if has_w else 1
		var bcol := UITheme.TIER_COLORS[clampi(tier - 1, 0, 3)] if has_w else UITheme.BORDER
		slot.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.CARD_BG, bcol, 6, 1))
		arsenal_box.add_child(slot)

		var svb := VBoxContainer.new()
		svb.alignment = BoxContainer.ALIGNMENT_CENTER
		svb.add_theme_constant_override("separation", 4)
		slot.add_child(svb)

		if has_w:
			var wid: String = GameData.equipped_weapons[i]["id"]
			var wdata: Dictionary = GameData.WEAPONS[wid]
			var w_tex: Texture2D = load(wdata["texture"]) if ResourceLoader.exists(wdata["texture"]) else null
			svb.add_child(_make_framed_icon(w_tex, bcol, Vector2(46, 36)))
			var lbl := Label.new()
			lbl.text = "%s T%d" % [GameData.t(wdata["name_en"], wdata["name_vi"]), tier]
			lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lbl.add_theme_font_size_override("font_size", 11)
			lbl.add_theme_color_override("font_color", bcol)
			svb.add_child(lbl)

			var btns := HBoxContainer.new()
			btns.alignment = BoxContainer.ALIGNMENT_CENTER
			btns.add_theme_constant_override("separation", 4)
			svb.add_child(btns)

			if GameData.can_merge_weapon(wid, tier):
				var merge_btn := Button.new()
				merge_btn.custom_minimum_size = Vector2(82, 24)
				merge_btn.text = GameData.t("MERGE", "GHÉP")
				merge_btn.add_theme_font_size_override("font_size", 11)
				UITheme.style_button(merge_btn, Color("#1E3A8A"), UITheme.CYAN, UITheme.TEXT)
				merge_btn.pressed.connect(func():
					if GameData.merge_weapons(wid, tier):
						SoundFX.play("level_up")
						_refresh()
				)
				btns.add_child(merge_btn)

			if GameData.equipped_weapons.size() > 1:
				var idx := i
				var parts_yield: int = int(GameData.call("get_salvage_parts_yield", tier)) if GameData.has_method("get_salvage_parts_yield") else (2 if tier >= 3 else 1)
				var sell_btn := Button.new()
				sell_btn.custom_minimum_size = Vector2(82, 24)
				sell_btn.text = GameData.t("SALVAGE (+%dP)", "THÁO (+%dLK)") % parts_yield
				sell_btn.add_theme_font_size_override("font_size", 11)
				UITheme.style_button(sell_btn, Color("#3F1D1D"), UITheme.CRIMSON, UITheme.TEXT)
				sell_btn.pressed.connect(func():
					GameData.salvage_weapon(idx)
					SoundFX.play("gold")
					_refresh()
				)
				btns.add_child(sell_btn)
		else:
			var empty := Label.new()
			empty.text = GameData.t("EMPTY SLOT", "Ô TRỐNG")
			empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			empty.add_theme_font_size_override("font_size", 11)
			empty.add_theme_color_override("font_color", UITheme.MUTED)
			svb.add_child(empty)

	# Refresh four Radio Smuggler offers.
	for c in offers_grid.get_children():
		offers_grid.remove_child(c)
		c.queue_free()
	for i in range(offers.size()):
		var offer := offers[i]
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.clip_contents = true
		var tier := int(offer.get("tier", 1))
		var is_perk := str(offer.get("type", "")) == "perk"
		var rarity_color := Color("#C084FC") if is_perk else UITheme.TIER_COLORS[clampi(tier - 1, 0, UITheme.TIER_COLORS.size() - 1)]
		var card_sb := UITheme.make_panel(Color("#1A1328") if is_perk else UITheme.CARD_BG, UITheme.CYAN if locked[i] else rarity_color, 8, 2)
		card_sb.set_content_margin_all(8)
		card.add_theme_stylebox_override("panel", card_sb)
		offers_grid.add_child(card)

		var cvb := VBoxContainer.new()
		cvb.add_theme_constant_override("separation", 4)
		card.add_child(cvb)

		var is_bought: bool = bool(offer.get("bought", false))
		if is_bought:
			var sold_lbl := Label.new()
			sold_lbl.text = GameData.t("PURCHASED", "ĐÃ MUA")
			sold_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			sold_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			sold_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
			sold_lbl.add_theme_color_override("font_color", UITheme.GREEN)
			cvb.add_child(sold_lbl)
			continue

		var name_lbl := Label.new()
		name_lbl.add_theme_font_size_override("font_size", 13)
		name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if UITheme.bold_font():
			name_lbl.add_theme_font_override("font", UITheme.bold_font())
		var rarity_lbl := Label.new()
		rarity_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rarity_lbl.clip_text = true
		rarity_lbl.add_theme_font_size_override("font_size", 10)
		rarity_lbl.add_theme_color_override("font_color", rarity_color)
		rarity_lbl.text = _rarity_label(tier)
		var desc_lbl := Label.new()
		desc_lbl.add_theme_font_size_override("font_size", 12)
		desc_lbl.add_theme_color_override("font_color", Color("#E2E8F0"))
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		desc_lbl.custom_minimum_size = Vector2(150, 0)
		var offer_tex: Texture2D = null
		var is_synergy := false

		if offer["type"] == "weapon":
			var w: Dictionary = GameData.WEAPONS[offer["id"]] as Dictionary
			offer_tex = load(w["texture"]) if ResourceLoader.exists(w["texture"]) else null
			name_lbl.text = "%s (T%d)" % [GameData.t(w["name_en"], w["name_vi"]), tier]
			name_lbl.add_theme_color_override("font_color", rarity_color)
			var rof: float = 1.0 / maxf(0.05, float(w["cooldown"]))
			desc_lbl.add_theme_font_size_override("font_size", 13)
			if UITheme.bold_font():
				desc_lbl.add_theme_font_override("font", UITheme.bold_font())
			desc_lbl.text = GameData.t("%d DMG • %.1f/s • %d PIERCE", "%d ST • %.1f/s • XUYÊN %d") % [
				int(w["damage"]) * int(w["pellets"]), rof, int(w["pierce"])
			]
		elif offer["type"] == "perk":
			is_synergy = true
			var perk: Dictionary = offer["data"]
			var p_icon := _perk_icon_path(perk)
			offer_tex = load(p_icon) if ResourceLoader.exists(p_icon) else null
			var raw_offer_tag: String = str(perk.get("tag", "PERK"))
			rarity_lbl.text = GameData.t("SYNERGY • %s" % raw_offer_tag, "CỘNG HƯỞNG • %s" % _localize_perk_tag(raw_offer_tag))
			rarity_lbl.add_theme_color_override("font_color", Color("#FDE047"))
			name_lbl.text = GameData.t(str(perk["name_en"]), str(perk["name_vi"]))
			name_lbl.add_theme_color_override("font_color", Color("#D8B4FE"))
			desc_lbl.add_theme_font_size_override("font_size", 11)
			desc_lbl.add_theme_constant_override("line_spacing", -1)
			desc_lbl.text = GameData.t(str(perk["desc_en"]), str(perk["desc_vi"]))
		elif offer["type"] == "bim":
			var bid: String = str(offer["id"])
			var b: Dictionary = GameData.BIMS.get(bid, GameData.BIMS["molotov"]) as Dictionary
			var b_icon: String = UITheme.bim_icon_path(bid)
			offer_tex = load(b_icon) if ResourceLoader.exists(b_icon) else null
			name_lbl.text = "%s (+1 MAX)" % GameData.t(b["name_en"], b["name_vi"])
			var bim_col: Color = Color("#A855F7") if bid == "emp_mine" else (Color("#22D3EE") if bid == "cryo_grenade" else UITheme.CRIMSON)
			name_lbl.add_theme_color_override("font_color", bim_col)
			desc_lbl.text = GameData.t(b["desc_en"], b["desc_vi"])
		else:
			var item: Dictionary = offer["data"]
			var icon_path := _gear_icon_path(item)
			offer_tex = load(icon_path) if ResourceLoader.exists(icon_path) else null
			name_lbl.text = GameData.t(item["name_en"], item["name_vi"])
			name_lbl.add_theme_color_override("font_color", rarity_color)
			desc_lbl.text = GameData.t(item["desc_en"], item["desc_vi"])

		cvb.add_child(_make_framed_icon(offer_tex, rarity_color, Vector2(56, 44)))
		if is_synergy:
			var tag_pill := PanelContainer.new()
			tag_pill.name = "SynergyTagPill"
			var pill_sb := StyleBoxFlat.new()
			pill_sb.bg_color = Color("#2E1065", 0.85)
			pill_sb.border_color = Color("#A855F7")
			pill_sb.set_border_width_all(1)
			pill_sb.set_corner_radius_all(4)
			pill_sb.content_margin_left = 6
			pill_sb.content_margin_right = 6
			pill_sb.content_margin_top = 1
			pill_sb.content_margin_bottom = 1
			tag_pill.add_theme_stylebox_override("panel", pill_sb)
			tag_pill.add_child(rarity_lbl)
			cvb.add_child(tag_pill)
		else:
			cvb.add_child(rarity_lbl)
		cvb.add_child(name_lbl)
		var desc_box := PanelContainer.new()
		desc_box.name = "OfferDescBox"
		desc_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		desc_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		desc_box.clip_contents = true
		var db_sb := StyleBoxFlat.new()
		db_sb.bg_color = Color(0.04, 0.06, 0.10, 0.86)
		db_sb.border_color = Color(rarity_color.r, rarity_color.g, rarity_color.b, 0.38)
		db_sb.set_border_width_all(1)
		db_sb.set_corner_radius_all(5)
		db_sb.content_margin_left = 6
		db_sb.content_margin_right = 6
		db_sb.content_margin_top = 4
		db_sb.content_margin_bottom = 4
		desc_box.add_theme_stylebox_override("panel", db_sb)
		desc_box.add_child(desc_lbl)
		cvb.add_child(desc_box)

		var act_div := ColorRect.new()
		act_div.custom_minimum_size = Vector2(0, 1)
		act_div.color = Color("#334155")
		cvb.add_child(act_div)

		var act_hb := HBoxContainer.new()
		act_hb.add_theme_constant_override("separation", 6)
		cvb.add_child(act_hb)

		var idx := i
		var price := int(offer["price"])
		var buy_btn := Button.new()
		buy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buy_btn.add_theme_font_size_override("font_size", 11)
		buy_btn.text = GameData.t("BUY (%d)", "MUA (%d)") % price
		buy_btn.disabled = GameData.run_gold < price
		UITheme.style_button(buy_btn, UITheme.GREEN if not buy_btn.disabled else UITheme.CARD_BG, Color("#15803D"), Color("#052E16") if not buy_btn.disabled else UITheme.MUTED)
		buy_btn.pressed.connect(func():
			var ok := false
			if offer["type"] == "weapon":
				ok = GameData.buy_weapon(offer["id"], price, int(offer.get("tier", 1)))
			elif offer["type"] == "perk":
				var pid := str(offer["data"]["id"])
				ok = GameData.buy_perk(pid, price)
				if ok:
					FloatingText.spawn(Vector2(480, 220), GameData.t("SYNERGY UNLOCKED!", "MỞ KHÓA CỘNG HƯỞNG!"), Color("#C084FC"), 16)
			elif offer["type"] == "bim":
				if GameData.run_gold >= price:
					GameData.run_gold -= price
					GameData.equipped_bim = offer["id"]
					GameData.bim_max_charges += 1
					GameData.bim_charges = GameData.bim_max_charges
					GameData.emit_signal("bim_updated", GameData.equipped_bim, GameData.bim_charges, GameData.bim_max_charges)
					GameData.emit_signal("gold_updated", GameData.total_gold, GameData.run_gold)
					ok = true
			else:
				ok = GameData.apply_shop_item(offer["data"])
			if ok:
				offers[idx]["bought"] = true
				locked[idx] = false
				SoundFX.play("shop_buy")
				_refresh()
			else:
				SoundFX.play("hit")
		)
		act_hb.add_child(buy_btn)

		var lock_btn := Button.new()
		lock_btn.add_theme_font_size_override("font_size", 11)
		lock_btn.text = GameData.t("LOCKED", "ĐÃ KHÓA") if locked[i] else GameData.t("LOCK", "KHÓA")
		UITheme.style_button(lock_btn, UITheme.CARD_BG, UITheme.CYAN if locked[i] else UITheme.BORDER, UITheme.CYAN if locked[i] else UITheme.TEXT)
		lock_btn.pressed.connect(func():
			locked[idx] = not locked[idx]
			SoundFX.play("click")
			_refresh()
		)
		act_hb.add_child(lock_btn)
	_refresh_craft()

func _rarity_label(tier: int) -> String:
	var names := [
		GameData.t("COMMON", "THƯỜNG"),
		GameData.t("RARE", "HIẾM"),
		GameData.t("EPIC", "SỬ THI"),
		GameData.t("LEGENDARY", "HUYỀN THOẠI")
	]
	return "%s • T%d" % [names[clampi(tier - 1, 0, names.size() - 1)], tier]
