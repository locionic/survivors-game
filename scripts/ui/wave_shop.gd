class_name WaveShop
extends CanvasLayer

signal wave_continue

var panel: PanelContainer
var title_lbl: Label
var gold_lbl: Label
var arsenal_box: HBoxContainer
var offers_grid: GridContainer
var reroll_btn: Button
var next_btn: Button

var offers: Array[Dictionary] = []
var locked: Array[bool] = [false, false, false, false]
var reroll_cost: int = 8
var mid_wave: bool = false

func _ready() -> void:
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build_ui()
	GameData.locale_changed.connect(func(_l): if visible: _refresh())

func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.72)
	add_child(dim)

	panel = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -460
	panel.offset_right = 460
	panel.offset_top = -280
	panel.offset_bottom = 280
	panel.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.PANEL_BG, UITheme.AMBER, 12, 2))
	dim.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	# Header
	var top := HBoxContainer.new()
	vb.add_child(top)

	title_lbl = Label.new()
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_size_override("font_size", 24)
	title_lbl.add_theme_color_override("font_color", UITheme.AMBER)
	if UITheme.bold_font():
		title_lbl.add_theme_font_override("font", UITheme.bold_font())
	top.add_child(title_lbl)

	gold_lbl = Label.new()
	gold_lbl.add_theme_font_size_override("font_size", 20)
	gold_lbl.add_theme_color_override("font_color", UITheme.AMBER)
	if UITheme.bold_font():
		gold_lbl.add_theme_font_override("font", UITheme.bold_font())
	top.add_child(gold_lbl)

	# Equipped Guns Bar (Click to Merge or Sell)
	arsenal_box = HBoxContainer.new()
	arsenal_box.add_theme_constant_override("separation", 8)
	vb.add_child(arsenal_box)

	# 4 Shop Offers
	offers_grid = GridContainer.new()
	offers_grid.columns = 2
	offers_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	offers_grid.add_theme_constant_override("h_separation", 12)
	offers_grid.add_theme_constant_override("v_separation", 12)
	vb.add_child(offers_grid)

	# Footer Actions
	var bot := HBoxContainer.new()
	bot.add_theme_constant_override("separation", 12)
	vb.add_child(bot)

	reroll_btn = Button.new()
	reroll_btn.custom_minimum_size = Vector2(200, 48)
	UITheme.style_button(reroll_btn, UITheme.CARD_BG, UITheme.CYAN, UITheme.CYAN)
	reroll_btn.pressed.connect(_on_reroll)
	bot.add_child(reroll_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot.add_child(spacer)

	next_btn = Button.new()
	next_btn.custom_minimum_size = Vector2(260, 48)
	UITheme.style_button(next_btn, UITheme.GREEN, Color("#15803D"), Color("#052E16"))
	next_btn.pressed.connect(_on_next_wave)
	bot.add_child(next_btn)

func open_shop(is_mid_wave: bool = false) -> void:
	mid_wave = is_mid_wave
	reroll_cost = 6 + GameData.current_wave * 2
	if not is_mid_wave:
		_roll_offers(true)
	elif offers.is_empty():
		_roll_offers(false)
	visible = true
	get_tree().paused = true
	_refresh()

func _roll_offers(respect_locks: bool = true) -> void:
	if offers.is_empty():
		offers.resize(4)
	var weapon_keys := GameData.WEAPONS.keys()
	var bim_keys := GameData.BIMS.keys()
	for i in range(4):
		if respect_locks and locked[i] and not offers[i].is_empty():
			continue
		if i == 3:
			var bid: String = bim_keys[randi() % bim_keys.size()]
			var b: Dictionary = GameData.BIMS[bid]
			offers[i] = {"type": "bim", "id": bid, "price": int(b["price"])}
		elif i < 2 or randf() < 0.55:
			var wid: String = weapon_keys[randi() % weapon_keys.size()]
			var w: Dictionary = GameData.WEAPONS[wid]
			offers[i] = {"type": "weapon", "id": wid, "price": int(w["price"])}
		else:
			var item: Dictionary = GameData.SHOP_ITEMS[randi() % GameData.SHOP_ITEMS.size()]
			offers[i] = {"type": "item", "data": item, "price": int(item["price"])}

func _on_reroll() -> void:
	if GameData.run_gold < reroll_cost:
		SoundFX.play("hit")
		return
	GameData.run_gold -= reroll_cost
	reroll_cost += 3
	GameData.emit_signal("gold_updated", GameData.total_gold, GameData.run_gold)
	SoundFX.play("click")
	_roll_offers(true)
	_refresh()

func _on_next_wave() -> void:
	SoundFX.play("click")
	visible = false
	get_tree().paused = false
	if not mid_wave:
		emit_signal("wave_continue")

func _refresh() -> void:
	title_lbl.text = GameData.t("ARMORY SHOP — WAVE %d", "CỬA HÀNG VŨ KHÍ — ĐỢT %d") % GameData.current_wave
	gold_lbl.text = GameData.t("GOLD: %d", "VÀNG: %d") % GameData.run_gold
	reroll_btn.text = GameData.t("REROLL (%d G)", "ĐỔI MỚI (%d G)") % reroll_cost
	reroll_btn.disabled = GameData.run_gold < reroll_cost
	next_btn.text = GameData.t("RESUME WAVE", "TIẾP TỤC ĐỢT") if mid_wave else GameData.t("START NEXT WAVE", "BẮT ĐẦU ĐỢT TIẾP")

	# Refresh Arsenal Slots
	for c in arsenal_box.get_children():
		c.queue_free()
	for i in range(GameData.MAX_WEAPON_SLOTS):
		var slot := PanelContainer.new()
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.custom_minimum_size = Vector2(0, 72)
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

	# Refresh 4 Shop Cards
	for c in offers_grid.get_children():
		c.queue_free()
	for i in range(4):
		var offer := offers[i]
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.CARD_BG, UITheme.CYAN if locked[i] else UITheme.BORDER, 8, 2))
		offers_grid.add_child(card)

		var cvb := VBoxContainer.new()
		cvb.add_theme_constant_override("separation", 6)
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
		name_lbl.add_theme_font_size_override("font_size", 16)
		if UITheme.bold_font():
			name_lbl.add_theme_font_override("font", UITheme.bold_font())
		var desc_lbl := Label.new()
		desc_lbl.add_theme_font_size_override("font_size", 13)
		desc_lbl.add_theme_color_override("font_color", UITheme.MUTED)
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL

		if offer["type"] == "weapon":
			var w: Dictionary = GameData.WEAPONS[offer["id"]]
			name_lbl.text = "%s (T1)" % GameData.t(w["name_en"], w["name_vi"])
			name_lbl.add_theme_color_override("font_color", UITheme.AMBER)
			var rof := 1.0 / maxf(0.05, float(w["cooldown"]))
			var dps := float(w["damage"]) * float(w["pellets"]) * rof
			desc_lbl.text = "%s\nDMG %d  |  ROF %.1f/s  |  DPS %d  |  PIERCE %d" % [
				GameData.t(w["desc_en"], w["desc_vi"]),
				int(w["damage"]) * int(w["pellets"]),
				rof,
				int(round(dps)),
				int(w["pierce"])
			]
		elif offer["type"] == "bim":
			var b: Dictionary = GameData.BIMS[offer["id"]]
			name_lbl.text = "%s (+1 MAX)" % GameData.t(b["name_en"], b["name_vi"])
			name_lbl.add_theme_color_override("font_color", UITheme.CRIMSON)
			desc_lbl.text = GameData.t(b["desc_en"], b["desc_vi"])
		else:
			var item: Dictionary = offer["data"]
			name_lbl.text = GameData.t(item["name_en"], item["name_vi"])
			name_lbl.add_theme_color_override("font_color", UITheme.CYAN)
			desc_lbl.text = GameData.t(item["desc_en"], item["desc_vi"])

		cvb.add_child(name_lbl)
		cvb.add_child(desc_lbl)

		var act_hb := HBoxContainer.new()
		act_hb.add_theme_constant_override("separation", 8)
		cvb.add_child(act_hb)

		var idx := i
		var price := int(offer["price"])
		var buy_btn := Button.new()
		buy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buy_btn.text = GameData.t("BUY (%d G)", "MUA (%d G)") % price
		buy_btn.disabled = GameData.run_gold < price
		UITheme.style_button(buy_btn, UITheme.GREEN if not buy_btn.disabled else UITheme.CARD_BG, Color("#15803D"), Color("#052E16") if not buy_btn.disabled else UITheme.MUTED)
		buy_btn.pressed.connect(func():
			var ok := false
			if offer["type"] == "weapon":
				ok = GameData.buy_weapon(offer["id"], price)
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
