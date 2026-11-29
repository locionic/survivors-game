class_name LevelUpModal
extends CanvasLayer

signal upgrade_chosen

var cards_box: HBoxContainer
var title_lbl: Label
var reroll_btn: Button
var current_choices: Array[Dictionary] = []

const PERKS: Array[Dictionary] = [
	{"id": "dmg", "name_en": "Hollow-Point Rounds", "name_vi": "Đạn Xuyên Giáp", "desc_en": "+20% All Gun Damage", "desc_vi": "+20% Sát Thương Mọi Súng", "stat": "damage", "val": 0.20},
	{"id": "rof", "name_en": "Rapid Cycling", "name_vi": "Thay Đạn Siêu Tốc", "desc_en": "+18% Fire Rate", "desc_vi": "+18% Tốc Độ Bắn", "stat": "fire_rate", "val": 0.18},
	{"id": "hp", "name_en": "Field Surgery", "name_vi": "Cấp Cứu Chiến Trường", "desc_en": "+25 Max HP & Full Heal", "desc_vi": "+25 Máu Tối Đa & Hồi Đầy", "stat": "hp", "val": 25.0},
	{"id": "spd", "name_en": "Adrenaline Shot", "name_vi": "Ống Tiêm Adrenaline", "desc_en": "+15% Move Speed", "desc_vi": "+15% Tốc Độ Chạy", "stat": "speed", "val": 0.15},
	{"id": "crit", "name_en": "Headshot Optics", "name_vi": "Ngắm Chí Mạng", "desc_en": "+12% Crit Chance", "desc_vi": "+12% Tỷ Lệ Chí Mạng", "stat": "crit", "val": 0.12},
	{"id": "multi", "name_en": "Dual Magazine", "name_vi": "Băng Đạn Kép", "desc_en": "+1 Extra Bullet per Shot", "desc_vi": "+1 Viên Đạn Mỗi Phát Bắn", "stat": "extra_proj", "val": 1.0},
	{"id": "armor", "name_en": "Ballistic Plate", "name_vi": "Tấm Giáp Chống Đạn", "desc_en": "+2 Armor", "desc_vi": "+2 Giáp", "stat": "armor", "val": 2.0},
	{"id": "magnet", "name_en": "Scavenger Coil", "name_vi": "Cuộn Hút Chiến Lợi", "desc_en": "+40% Pickup Radius", "desc_vi": "+40% Bán Kính Hút Đồ", "stat": "magnet", "val": 0.40}
]

func _ready() -> void:
	layer = 16
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build_ui()

func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.72)
	add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -380
	panel.offset_right = 380
	panel.offset_top = -200
	panel.offset_bottom = 200
	panel.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.PANEL_BG, UITheme.CYAN, 12, 2))
	dim.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	panel.add_child(vb)

	title_lbl = Label.new()
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 24)
	title_lbl.add_theme_color_override("font_color", UITheme.CYAN)
	if UITheme.bold_font():
		title_lbl.add_theme_font_override("font", UITheme.bold_font())
	vb.add_child(title_lbl)

	cards_box = HBoxContainer.new()
	cards_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards_box.add_theme_constant_override("separation", 12)
	vb.add_child(cards_box)

	reroll_btn = Button.new()
	reroll_btn.custom_minimum_size = Vector2(180, 40)
	reroll_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UITheme.style_button(reroll_btn, UITheme.CARD_BG, UITheme.AMBER, UITheme.AMBER)
	reroll_btn.pressed.connect(func():
		if GameData.run_gold >= 8:
			GameData.run_gold -= 8
			GameData.emit_signal("gold_updated", GameData.total_gold, GameData.run_gold)
			SoundFX.play("click")
			_roll_perks()
			_refresh()
	)
	vb.add_child(reroll_btn)

func open_modal(level: int) -> void:
	title_lbl.text = GameData.t("LEVEL %d — CHOOSE TACTICAL PERK", "CẤP %d — CHỌN KỸ NĂNG CHIẾN ĐẤU") % level
	_roll_perks()
	_refresh()
	visible = true
	get_tree().paused = true

func _roll_perks() -> void:
	var pool := PERKS.duplicate()
	pool.shuffle()
	current_choices = pool.slice(0, 3)

func _refresh() -> void:
	reroll_btn.text = GameData.t("REROLL (8 G)", "ĐỔI MỚI (8 G)")
	reroll_btn.disabled = GameData.run_gold < 8
	for c in cards_box.get_children():
		c.queue_free()
	for perk in current_choices:
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		btn.text = "%s\n\n%s" % [
			GameData.t(perk["name_en"], perk["name_vi"]),
			GameData.t(perk["desc_en"], perk["desc_vi"])
		]
		UITheme.style_button(btn, UITheme.CARD_BG, UITheme.CYAN, UITheme.TEXT)
		var p: Dictionary = perk
		btn.pressed.connect(func():
			_apply_perk(p)
			SoundFX.play("level_up")
			visible = false
			get_tree().paused = false
			emit_signal("upgrade_chosen")
		)
		cards_box.add_child(btn)

func _apply_perk(p: Dictionary) -> void:
	match p["stat"]:
		"damage":
			GameData.run_bonuses["damage_mult"] += float(p["val"])
		"fire_rate":
			GameData.run_bonuses["fire_rate_mult"] += float(p["val"])
		"hp":
			GameData.run_bonuses["max_hp_bonus"] += float(p["val"])
			var pl := get_tree().get_first_node_in_group("player")
			if is_instance_valid(pl):
				if pl.has_method("refresh_stats"):
					pl.refresh_stats()
				if pl.has_method("heal"):
					pl.heal(9999.0)
		"speed":
			GameData.run_bonuses["speed_mult"] += float(p["val"])
		"crit":
			GameData.run_bonuses["crit_chance"] = minf(0.85, float(GameData.run_bonuses["crit_chance"]) + float(p["val"]))
		"extra_proj":
			GameData.run_bonuses["extra_projectiles"] += int(p["val"])
		"armor":
			GameData.run_bonuses["armor_bonus"] += int(p["val"])
		"magnet":
			GameData.run_bonuses["magnet_mult"] += float(p["val"])
	GameData.emit_signal("stats_updated")
