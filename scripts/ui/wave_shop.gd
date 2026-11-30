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
var next_btn: Button
var shop_root: Control
var draft_root: Control
var draft_cards: HBoxContainer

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
	GameData.locale_changed.connect(func(_l): if visible: _refresh())

func _build_ui() -> void:
	shop_root = ColorRect.new()
	shop_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	shop_root.color = Color(0, 0, 0, 0.72)
	add_child(shop_root)

	panel = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -460
	panel.offset_right = 460
	panel.offset_top = -245
	panel.offset_bottom = 245
	panel.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.PANEL_BG, UITheme.AMBER, 12, 2))
	shop_root.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)

	# Header
	var top := HBoxContainer.new()
	vb.add_child(top)

	title_lbl = Label.new()
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_size_override("font_size", 21)
	title_lbl.add_theme_color_override("font_color", UITheme.AMBER)
	if UITheme.bold_font():
		title_lbl.add_theme_font_override("font", UITheme.bold_font())
	top.add_child(title_lbl)

	gold_lbl = Label.new()
	gold_lbl.add_theme_font_size_override("font_size", 16)
	gold_lbl.add_theme_color_override("font_color", UITheme.AMBER)
	if UITheme.bold_font():
		gold_lbl.add_theme_font_override("font", UITheme.bold_font())
	top.add_child(gold_lbl)

	reroll_btn = Button.new()
	reroll_btn.custom_minimum_size = Vector2(158, 38)
	reroll_btn.add_theme_font_size_override("font_size", 13)
	UITheme.style_button(reroll_btn, UITheme.CARD_BG, UITheme.CYAN, UITheme.CYAN)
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
	bot.add_theme_constant_override("separation", 10)
	vb.add_child(bot)

	repair_btn = Button.new()
	repair_btn.custom_minimum_size = Vector2(220, 42)
	UITheme.style_button(repair_btn, UITheme.CARD_BG, UITheme.GREEN, UITheme.GREEN)
	repair_btn.pressed.connect(_on_repair)
	bot.add_child(repair_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot.add_child(spacer)

	next_btn = Button.new()
	next_btn.custom_minimum_size = Vector2(260, 42)
	UITheme.style_button(next_btn, UITheme.GREEN, Color("#15803D"), Color("#052E16"))
	next_btn.pressed.connect(_on_next_wave)
	bot.add_child(next_btn)
	_build_draft_ui()

func open_shop(is_mid_wave: bool = false) -> void:
	mid_wave = is_mid_wave
	shop_root.visible = true
	draft_root.visible = false
	if not is_mid_wave:
		if reroll_wave != GameData.current_wave:
			reroll_wave = GameData.current_wave
			reroll_cost = 15
		_roll_offers(true)
	elif offers.is_empty():
		_roll_offers(false)
	visible = true
	get_tree().paused = true
	_refresh()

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

	var heading := Label.new()
	heading.text = GameData.t("SCAVENGED LOOT", "CHIẾN LỢI PHẨM")
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 23)
	heading.add_theme_color_override("font_color", UITheme.CYAN)
	if UITheme.bold_font():
		heading.add_theme_font_override("font", UITheme.bold_font())
	draft_vb.add_child(heading)

	var instruction := Label.new()
	instruction.text = GameData.t("Choose one free field upgrade before using the workbench.", "Chọn một nâng cấp miễn phí trước khi dùng bàn chế tạo.")
	instruction.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	instruction.add_theme_font_size_override("font_size", 14)
	instruction.add_theme_color_override("font_color", UITheme.TEXT)
	draft_vb.add_child(instruction)

	draft_cards = HBoxContainer.new()
	draft_cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	draft_cards.add_theme_constant_override("separation", 10)
	draft_vb.add_child(draft_cards)

func _build_draft_cards() -> void:
	for child in draft_cards.get_children():
		child.queue_free()
	var item_pool: Array[Dictionary] = GameData.SHOP_ITEMS.duplicate()
	item_pool.shuffle()
	var choices: Array[Dictionary] = [
		{"type": "item", "data": item_pool[0]},
		{"type": "item", "data": item_pool[1]},
		{"type": "scrap"}
	]
	choices.shuffle()
	for i in range(choices.size()):
		var choice: Dictionary = choices[i]
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.CARD_BG, UITheme.BORDER, 8, 1))
		draft_cards.add_child(card)

		var content := VBoxContainer.new()
		content.alignment = BoxContainer.ALIGNMENT_CENTER
		content.add_theme_constant_override("separation", 8)
		card.add_child(content)
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(68, 68)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var title := ""
		var description := ""
		var accent := UITheme.CYAN
		if choice["type"] == "scrap":
			icon.texture = load("res://assets/textures/coin.png")
			title = GameData.t("Field Salvage", "Phế Liệu")
			description = GameData.t("+20 Scrap", "+20 Phế Liệu")
			accent = UITheme.AMBER
		else:
			var item: Dictionary = choice["data"]
			var icon_path := _gear_icon_path(item)
			if ResourceLoader.exists(icon_path):
				icon.texture = load(icon_path)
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

func _choose_draft_offer(choice: Dictionary) -> void:
	if choice["type"] == "scrap":
		GameData.run_gold += 20
		GameData.emit_signal("gold_updated", GameData.total_gold, GameData.run_gold)
	else:
		GameData.apply_gear_item(choice["data"])
	GameData.consume_scavenged_draft()
	SoundFX.play("level_up")
	open_shop(false)

func _gear_icon_path(item: Dictionary) -> String:
	var filename := "medkit_food.png"
	match item.get("stat", ""):
		"armor":
			filename = "riot_shield.png"
		"hp":
			filename = "medkit_food.png"
		"lifesteal":
			filename = "bio_vial.png"
		"healing":
			filename = "medkit_food.png"
		"magnet":
			filename = "super_magnet.png"
		"damage", "fire_rate", "crit":
			filename = "tactical_gun.png"
		"speed":
			filename = "food_burger.png"
	return "res://assets/textures/" + filename

func _roll_offers(respect_locks: bool = true) -> void:
	offers.resize(4)
	var weapon_keys := GameData.WEAPONS.keys()
	for i in range(4):
		if respect_locks and locked[i] and not offers[i].is_empty():
			continue
		if i % 2 == 0:
			var wid: String = weapon_keys[randi() % weapon_keys.size()]
			var w: Dictionary = GameData.WEAPONS[wid]
			var roll := randf()
			var tier := 1 if roll < 0.58 else (2 if roll < 0.86 else (3 if roll < 0.97 else 4))
			var price := int(round(float(w["price"]) * pow(1.55, float(tier - 1))))
			offers[i] = {"type": "weapon", "id": wid, "tier": tier, "price": price}
		else:
			var item: Dictionary = GameData.SHOP_ITEMS[randi() % GameData.SHOP_ITEMS.size()]
			offers[i] = {"type": "item", "data": item, "tier": 1, "price": int(item["price"])}

func _on_reroll() -> void:
	if GameData.run_gold < reroll_cost:
		SoundFX.play("deny")
		return
	GameData.run_gold -= reroll_cost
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
	if not mid_wave:
		emit_signal("wave_continue")

func _refresh() -> void:
	title_lbl.text = GameData.t("SAFEHOUSE WORKBENCH — WAVE %d", "BÀN CHẾ TẠO — ĐỢT %d") % GameData.current_wave
	gold_lbl.text = GameData.t("SCRAP: %d", "PHẾ LIỆU: %d") % GameData.run_gold
	reroll_btn.text = GameData.t("REROLL (%d SCRAP)", "ĐỔI (%d PHẾ)") % reroll_cost
	reroll_btn.disabled = GameData.run_gold < reroll_cost
	repair_btn.text = GameData.t("REPAIR +35 HP (25 SCRAP)", "HỒI +35 MÁU (25 PHẾ)")
	repair_btn.disabled = GameData.run_gold < 25
	next_btn.text = GameData.t("BEGIN HORDE NIGHT", "BẮT ĐẦU ĐÊM BẦY ĐÀN")

	# Refresh Arsenal Slots
	for c in arsenal_box.get_children():
		c.queue_free()
	for i in range(GameData.MAX_WEAPON_SLOTS):
		var slot := PanelContainer.new()
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.custom_minimum_size = Vector2(0, 62)
		var has_w := i < GameData.equipped_weapons.size()
		var tier := int(GameData.equipped_weapons[i]["tier"]) if has_w else 1
		var bcol := UITheme.TIER_COLORS[clampi(tier - 1, 0, 3)] if has_w else UITheme.BORDER
		slot.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.CARD_BG, bcol, 8, 2))
		arsenal_box.add_child(slot)

		var svb := VBoxContainer.new()
		svb.alignment = BoxContainer.ALIGNMENT_CENTER
		svb.add_theme_constant_override("separation", 4)
		slot.add_child(svb)

		if has_w:
			var wid: String = GameData.equipped_weapons[i]["id"]
			var wdata: Dictionary = GameData.WEAPONS[wid]
			var icon := TextureRect.new()
			icon.custom_minimum_size = Vector2(36, 30)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			icon.texture = load(wdata["texture"]) if ResourceLoader.exists(wdata["texture"]) else null
			svb.add_child(icon)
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
				merge_btn.text = GameData.t("MERGE", "GHÉP")
				merge_btn.add_theme_font_size_override("font_size", 10)
				UITheme.style_button(merge_btn, Color("#1E3A8A"), UITheme.CYAN, UITheme.TEXT)
				merge_btn.pressed.connect(func():
					if GameData.merge_weapons(wid, tier):
						SoundFX.play("level_up")
						_refresh()
				)
				btns.add_child(merge_btn)

			if GameData.equipped_weapons.size() > 1:
				var idx := i
				var sell_btn := Button.new()
				sell_btn.text = GameData.t("SELL", "BÁN")
				sell_btn.add_theme_font_size_override("font_size", 10)
				UITheme.style_button(sell_btn, Color("#3F1D1D"), UITheme.CRIMSON, UITheme.TEXT)
				sell_btn.pressed.connect(func():
					GameData.sell_weapon(idx)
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
		c.queue_free()
	for i in range(offers.size()):
		var offer := offers[i]
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var tier := int(offer.get("tier", 1))
		var rarity_color := UITheme.TIER_COLORS[clampi(tier - 1, 0, UITheme.TIER_COLORS.size() - 1)]
		card.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.CARD_BG, UITheme.CYAN if locked[i] else rarity_color, 8, 2))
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
		name_lbl.add_theme_font_size_override("font_size", 14)
		if UITheme.bold_font():
			name_lbl.add_theme_font_override("font", UITheme.bold_font())
		var rarity_lbl := Label.new()
		rarity_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rarity_lbl.add_theme_font_size_override("font_size", 10)
		rarity_lbl.add_theme_color_override("font_color", rarity_color)
		rarity_lbl.text = _rarity_label(tier)
		var desc_lbl := Label.new()
		desc_lbl.add_theme_font_size_override("font_size", 12)
		desc_lbl.add_theme_color_override("font_color", UITheme.MUTED)
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var offer_icon := TextureRect.new()
		offer_icon.custom_minimum_size = Vector2(48, 44)
		offer_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		offer_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

		if offer["type"] == "weapon":
			var w: Dictionary = GameData.WEAPONS[offer["id"]]
			offer_icon.texture = load(w["texture"]) if ResourceLoader.exists(w["texture"]) else null
			name_lbl.text = "%s (T%d)" % [GameData.t(w["name_en"], w["name_vi"]), tier]
			name_lbl.add_theme_color_override("font_color", rarity_color)
			var rof := 1.0 / maxf(0.05, float(w["cooldown"]))
			desc_lbl.text = "%d DMG • %.1f/s • %d PIERCE" % [
				int(w["damage"]) * int(w["pellets"]), rof, int(w["pierce"])
			]
		elif offer["type"] == "bim":
			var b: Dictionary = GameData.BIMS[offer["id"]]
			name_lbl.text = "%s (+1 MAX)" % GameData.t(b["name_en"], b["name_vi"])
			name_lbl.add_theme_color_override("font_color", UITheme.CRIMSON)
			desc_lbl.text = GameData.t(b["desc_en"], b["desc_vi"])
		else:
			var item: Dictionary = offer["data"]
			var icon_path := _gear_icon_path(item)
			offer_icon.texture = load(icon_path) if ResourceLoader.exists(icon_path) else null
			name_lbl.text = GameData.t(item["name_en"], item["name_vi"])
			name_lbl.add_theme_color_override("font_color", rarity_color)
			desc_lbl.text = GameData.t(item["desc_en"], item["desc_vi"])

		offer_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cvb.add_child(offer_icon)
		cvb.add_child(rarity_lbl)
		cvb.add_child(name_lbl)
		cvb.add_child(desc_lbl)

		var act_hb := HBoxContainer.new()
		act_hb.add_theme_constant_override("separation", 8)
		cvb.add_child(act_hb)

		var idx := i
		var price := int(offer["price"])
		var buy_btn := Button.new()
		buy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buy_btn.text = GameData.t("BUY (%d SCRAP)", "MUA (%d PHẾ)") % price
		buy_btn.disabled = GameData.run_gold < price
		UITheme.style_button(buy_btn, UITheme.GREEN if not buy_btn.disabled else UITheme.CARD_BG, Color("#15803D"), Color("#052E16") if not buy_btn.disabled else UITheme.MUTED)
		buy_btn.pressed.connect(func():
			var ok := false
			if offer["type"] == "weapon":
				ok = GameData.buy_weapon(offer["id"], price, int(offer.get("tier", 1)))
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
		lock_btn.text = GameData.t("LOCKED", "ĐÃ KHÓA") if locked[i] else GameData.t("LOCK", "KHÓA")
		UITheme.style_button(lock_btn, UITheme.CARD_BG, UITheme.CYAN if locked[i] else UITheme.BORDER, UITheme.CYAN if locked[i] else UITheme.TEXT)
		lock_btn.pressed.connect(func():
			locked[idx] = not locked[idx]
			SoundFX.play("click")
			_refresh()
		)
		act_hb.add_child(lock_btn)

func _rarity_label(tier: int) -> String:
	var names := [
		GameData.t("COMMON", "THƯỜNG"),
		GameData.t("RARE", "HIẾM"),
		GameData.t("EPIC", "SỬ THI"),
		GameData.t("LEGENDARY", "HUYỀN THOẠI")
	]
	return "%s • T%d" % [names[clampi(tier - 1, 0, names.size() - 1)], tier]
