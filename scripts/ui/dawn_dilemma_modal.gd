class_name DawnDilemmaModal
extends CanvasLayer

signal dilemma_resolved

var title_lbl: Label
var ration_lbl: Label
var body_lbl: Label
var btn_a: Button
var btn_b: Button
var _dilemma_idx: int = 0

const DILEMMAS: Array[Dictionary] = [
	{
		"title_en": "DAWN AT SAFEHOUSE — WOUNDED NEWCOMER",
		"title_vi": "BÌNH MINH — NGƯỜI BỊ THƯƠNG NGOÀI CỔNG",
		"body_en": "A wounded scavenger knocks on the Safehouse gate begging for food and shelter.",
		"body_vi": "Một người sống sót bị thương gõ cửa Safehouse xin thức ăn và nơi trú ẩn.",
		"a_en": "Share Food (-2 FOOD -> +25 SCRAP, +10 MAX HP)",
		"a_vi": "Chia Thức Ăn (-2 THỨC ĂN -> +25 PHẾ LIỆU, +10 MÁU TỐI ĐA)",
		"b_en": "Turn Away (Conserve Food)",
		"b_vi": "Từ Chối (Giữ Thức Ăn)"
	},
	{
		"title_en": "DAWN AT SAFEHOUSE — GENERATOR REPAIR",
		"title_vi": "BÌNH MINH — SỬA MÁY PHÁT ĐIỆN",
		"body_en": "The backup generator can power Safehouse floodlights, but testing it will draw walkers.",
		"body_vi": "Máy phát dự phòng có thể thắp sáng Safehouse ban đêm, nhưng tiếng nổ sẽ thu hút zombie.",
		"a_en": "Fire Up Generator (+40 NOISE -> +30 SCRAP, +15 HP)",
		"a_vi": "Chạy Máy Phát (+40 TIẾNG ĐỘNG -> +30 PHẾ LIỆU, +15 HP)",
		"b_en": "Stay Silent in the Dark (0 Noise)",
		"b_vi": "Giữ Im Lặng Trong Bóng Tối (0 Tiếng Động)"
	},
	{
		"title_en": "DAWN AT SAFEHOUSE — RADIO TRADE CONVOY",
		"title_vi": "BÌNH MINH — ĐOÀN TRAO ĐỔI RADIO",
		"body_en": "A passing convoy offers medical antibiotics and canned food in exchange for barricade planks.",
		"body_vi": "Đoàn xe đi ngang đề nghị đổi thuốc kháng sinh và đồ hộp lấy ván gỗ đóng cửa.",
		"a_en": "Trade Planks (-2 PLANKS -> +2 FOOD, +1 ANTIBIOTICS)",
		"a_vi": "Đổi Ván Gỗ (-2 VÁN -> +2 THỨC ĂN, +1 KHÁNG SINH)",
		"b_en": "Keep Barricades Intact",
		"b_vi": "Giữ Lại Ván Gỗ"
	}
]

func _ready() -> void:
	layer = 18
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build_ui()

func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.05, 0.78)
	add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -330
	panel.offset_right = 330
	panel.offset_top = -170
	panel.offset_bottom = 170
	panel.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.PANEL_BG, UITheme.AMBER, 10, 2))
	dim.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	title_lbl = Label.new()
	title_lbl.add_theme_font_size_override("font_size", 18)
	title_lbl.add_theme_color_override("font_color", UITheme.AMBER)
	if UITheme.bold_font():
		title_lbl.add_theme_font_override("font", UITheme.bold_font())
	vb.add_child(title_lbl)

	ration_lbl = Label.new()
	ration_lbl.add_theme_font_size_override("font_size", 13)
	ration_lbl.add_theme_color_override("font_color", UITheme.CYAN)
	vb.add_child(ration_lbl)

	body_lbl = Label.new()
	body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_lbl.add_theme_font_size_override("font_size", 14)
	body_lbl.add_theme_color_override("font_color", UITheme.TEXT)
	vb.add_child(body_lbl)

	btn_a = Button.new()
	btn_a.custom_minimum_size = Vector2(0, 44)
	UITheme.style_button(btn_a, UITheme.CARD_BG, UITheme.AMBER, UITheme.TEXT)
	btn_a.pressed.connect(func(): _choose(true))
	vb.add_child(btn_a)

	btn_b = Button.new()
	btn_b.custom_minimum_size = Vector2(0, 44)
	UITheme.style_button(btn_b, UITheme.CARD_BG, UITheme.BORDER, UITheme.MUTED)
	btn_b.pressed.connect(func(): _choose(false))
	vb.add_child(btn_b)

func open_dilemma(ration_report: Dictionary) -> void:
	_dilemma_idx = (GameData.day_count - 2) % DILEMMAS.size()
	if _dilemma_idx < 0:
		_dilemma_idx = 0
	var d: Dictionary = DILEMMAS[_dilemma_idx]
	title_lbl.text = GameData.t(d["title_en"], d["title_vi"])
	var starved := int(ration_report.get("starved", 0))
	var consumed := int(ration_report.get("consumed", 0))
	var surv := int(ration_report.get("survivors", 1))
	if starved > 0:
		ration_lbl.text = GameData.t("DAWN RATIONS: %d/%d FED • HUNGER: -%d MAX HP!", "KHẨU PHẦN SÁNG: %d/%d NO • ĐÓI: -%d MÁU TỐI ĐA!") % [consumed, surv, starved * 10]
		ration_lbl.add_theme_color_override("font_color", UITheme.CRIMSON)
	else:
		ration_lbl.text = GameData.t("DAWN RATIONS: -%d FOOD (%d SURVIVORS FED)", "KHẨU PHẦN SÁNG: -%d THỨC ĂN (%d NGƯỜI ĐÃ ĂN)") % [consumed, surv]
		ration_lbl.add_theme_color_override("font_color", UITheme.GREEN)
	body_lbl.text = GameData.t(d["body_en"], d["body_vi"])
	btn_a.text = GameData.t(d["a_en"], d["a_vi"])
	btn_b.text = GameData.t(d["b_en"], d["b_vi"])
	visible = true
	get_tree().paused = true

func _choose(take_risk: bool) -> void:
	if take_risk:
		match _dilemma_idx:
			0:
				var f := int(GameData.run_materials.get("food_rations", 0))
				if f >= 2:
					GameData.run_materials["food_rations"] = f - 2
					GameData.add_gold(25)
					GameData.run_bonuses["max_hp_bonus"] += 10.0
					GameData.emit_signal("stats_updated")
					GameData.emit_signal("survival_resources_updated")
			1:
				GameData.add_noise(40.0)
				GameData.add_gold(30)
				var pl := get_tree().get_first_node_in_group("player")
				if is_instance_valid(pl) and pl.has_method("heal"):
					pl.heal(15.0)
			2:
				var p := int(GameData.run_materials.get("wood_planks", 0))
				if p >= 2:
					GameData.run_materials["wood_planks"] = p - 2
					GameData.add_craft_material("food_rations", 2)
					GameData.add_antibiotics(1)
					GameData.emit_signal("survival_resources_updated")
	SoundFX.play("click")
	visible = false
	get_tree().paused = false
	emit_signal("dilemma_resolved")
