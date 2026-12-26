class_name DawnDilemmaModal
extends CanvasLayer

signal dilemma_resolved

var title_lbl: Label
var ration_pill: PanelContainer
var ration_lbl: Label
var body_lbl: Label
var btn_a: Button
var btn_b: Button
var _dilemma_idx: int = 0

const DILEMMAS: Array[Dictionary] = [
	{
		"id": "wounded_newcomer",
		"title_en": "DAWN AT SAFEHOUSE — WOUNDED NEWCOMER",
		"title_vi": "BÌNH MINH — NGƯỜI BỊ THƯƠNG NGOÀI CỔNG",
		"body_en": "A wounded scavenger knocks on the Safehouse gate begging for food and shelter.",
		"body_vi": "Một người sống sót bị thương gõ cửa Nhà An Toàn xin thức ăn và nơi trú ẩn.",
		"a_en": "Share Food (-2 FOOD -> +25 SCRAP, +10 MAX HP)",
		"a_vi": "Chia Thức Ăn (-2 THỨC ĂN -> +25 PHẾ LIỆU, +10 MÁU TỐI ĐA)",
		"b_en": "Turn Away (Conserve Food)",
		"b_vi": "Từ Chối (Giữ Thức Ăn)"
	},
	{
		"id": "generator_repair",
		"title_en": "DAWN AT SAFEHOUSE — GENERATOR REPAIR",
		"title_vi": "BÌNH MINH — SỬA MÁY PHÁT ĐIỆN",
		"body_en": "The backup generator can power Safehouse floodlights, but testing it will draw walkers.",
		"body_vi": "Máy phát dự phòng có thể thắp sáng Nhà An Toàn ban đêm, nhưng tiếng nổ sẽ thu hút zombie.",
		"a_en": "Fire Up Generator (+40 NOISE -> +30 SCRAP, +15 HP)",
		"a_vi": "Chạy Máy Phát (+40 TIẾNG ĐỘNG -> +30 PHẾ LIỆU, +15 MÁU)",
		"b_en": "Stay Silent in the Dark (0 Noise)",
		"b_vi": "Giữ Im Lặng Trong Bóng Tối (0 Tiếng Động)"
	},
	{
		"id": "radio_convoy",
		"title_en": "DAWN AT SAFEHOUSE — RADIO TRADE CONVOY",
		"title_vi": "BÌNH MINH — ĐOÀN TRAO ĐỔI RADIO",
		"body_en": "A passing convoy offers medical antibiotics and canned food in exchange for barricade planks.",
		"body_vi": "Đoàn xe đi ngang đề nghị đổi thuốc kháng sinh và đồ hộp lấy ván gỗ đóng cửa.",
		"a_en": "Trade Planks (-2 PLANKS -> +2 FOOD, +1 ANTIBIOTICS)",
		"a_vi": "Đổi Ván Gỗ (-2 VÁN -> +2 THỨC ĂN, +1 KHÁNG SINH)",
		"b_en": "Keep Barricades Intact",
		"b_vi": "Giữ Lại Ván Gỗ"
	},
	{
		"id": "clinic_surgery",
		"title_en": "DAWN AT CLINIC — MAKE THE CUT",
		"title_vi": "BÌNH MINH TẠI PHÒNG KHÁM — MỞ LỐI SINH TỒN",
		"body_en": "Fever is spreading behind the barricades. The operating room is stocked, but it will consume your last bandages.",
		"body_vi": "Sốt đang lan sau chướng ngại. Phòng mổ còn vật tư, nhưng sẽ tiêu tốn băng gạc cuối cùng.",
		"a_en": "Triage the Sick (-2 BANDAGES -> -25 FEVER, +1 ANTIBIOTIC)",
		"a_vi": "Sơ Cứu Người Ốm (-2 BĂNG GẠC -> -25 SỐT, +1 KHÁNG SINH)",
		"b_en": "Save Supplies (Keep Fever)",
		"b_vi": "Giữ Vật Tư (Mặc Kệ Cơn Sốt)"
	},
	{
		"id": "burned_bus",
		"title_en": "DAWN — BURNING BUS CACHE",
		"title_vi": "BÌNH MINH — KHO ĐỒ TRÊN XE CHÁY",
		"body_en": "A transit bus is loaded with ammunition, but cutting it open will startle the whole street.",
		"body_vi": "Một xe buýt có kho đạn, nhưng cắt khoang xe sẽ khiến cả phố cảnh giác.",
		"a_en": "Cut the Cache (+16 AMMO -> +20 NOISE)",
		"a_vi": "Cắt Xe Để Lấy Kho (+16 ĐẠN -> +20 TIẾNG ĐỘNG)",
		"b_en": "Leave It Sealed (+1 ANTIBIOTIC)",
		"b_vi": "Để Nguyên (+1 KHÁNG SINH)"
	},
	{
		"id": "storm_rations",
		"title_en": "DAWN — COLD-RATION FIRE",
		"title_vi": "BÌNH MINH — LÒ NƯỚNG KHẨU PHẦN",
		"body_en": "The clinic kitchen is freezing. Burning the ration crates warms survivors but destroys emergency calories.",
		"body_vi": "Bếp của phòng khám đang rét. Đốt thùng khẩu phần sẽ giữ ấm người sống sót nhưng mất đi đồ ăn dự trữ.",
		"a_en": "Light the Stove (+10 MAX HP -> -2 FOOD)",
		"a_vi": "Đốt Lò Sưởi (+10 MÁU TỐI ĐA -> -2 THỨC ĂN)",
		"b_en": "Hoard Rations (+2 FOOD)",
		"b_vi": "Dành Đồ Ăn (+2 THỨC ĂN)"
	},
	{
		"id": "alarm_test",
		"title_en": "DAWN — TEST THE DOOR ALARM",
		"title_vi": "BÌNH MINH — THỬ CHUÔNG CỬA",
		"body_en": "The perimeter alarm can reveal a supply drop route, but a test blast will echo across Sector 7.",
		"body_vi": "Chuông chu vi có thể chỉ ra tuyến tiếp tế, nhưng tiếng thử sẽ vang khắp Khu 7.",
		"a_en": "Test the Siren (+35 SCRAP -> +30 NOISE)",
		"a_vi": "Thử Còi (+35 PHẾ LIỆU -> +30 TIẾNG ĐỘNG)",
		"b_en": "Map it by Hand (+2 PLANKS)",
		"b_vi": "Định Tuyến Thủ Công (+2 VÁN)"
	},
	{
		"id": "pharmacy_trade",
		"title_en": "DAWN — PHARMACY NIGHT WINDOW",
		"title_vi": "BÌNH MINH — CỬA SỔ HIỆU THUỐC",
		"body_en": "A pharmacist offers antibiotics for a barrel of ammunition, but the exchange may expose the clinic.",
		"body_vi": "Dược sĩ đề nghị đổi kháng sinh lấy đạn, nhưng cuộc trao đổi có thể lộ phòng khám.",
		"a_en": "Trade Ammo (-12 AMMO -> +2 ANTIBIOTICS)",
		"a_vi": "Đổi Đạn (-12 ĐẠN -> +2 KHÁNG SINH)",
		"b_en": "Keep the Ammo (+1 BANDAGE)",
		"b_vi": "Giữ Đạn (+1 BĂNG GẠC)"
	},
	{
		"id": "diner_brew",
		"title_en": "DAWN — DINER FIELD MEDICINE",
		"title_vi": "BÌNH MINH — THUỐC TRONG QUÁN ĂN",
		"body_en": "The diner has clean water and herbs. Brewing a fever tonic means losing rations for the patients.",
		"body_vi": "Quán ăn có nước sạch và thảo mộc. Chế thuốc hạ sốt đồng nghĩa phải mất khẩu phần bệnh nhân.",
		"a_en": "Brew Tonic (-2 FOOD -> -20 FEVER)",
		"a_vi": "Pha Thuốc (-2 THỨC ĂN -> -20 SỐT)",
		"b_en": "Serve Rations (+2 FOOD)",
		"b_vi": "Phát Khẩu Phần (+2 THỨC ĂN)"
	},
	{
		"id": "silent_recon",
		"title_en": "DAWN — SCOUT THE NORTH GATE",
		"title_vi": "BÌNH MINH — TRINH SÁT CỔNG BẮC",
		"body_en": "A scout can mark a quiet path through the next street or stay in reserve and guard the door.",
		"body_vi": "Một lính trinh sát có thể đánh dấu đường yên tĩnh sang khu phố kế hoặc ở lại canh cửa.",
		"a_en": "Send Scout (+10% SPEED -> -1 BANDAGE)",
		"a_vi": "Cử Trinh Sát (+10% TỐC ĐỘ -> -1 BĂNG GẠC)",
		"b_en": "Hold the Gate (+2 PLANKS, -15 SCRAP)",
		"b_vi": "Cố Thủ Cổng (+2 VÁN, -15 PHẾ LIỆU)"
	},
	{
		"id": "police_armory",
		"title_en": "DAWN — POLICE ARMORY LOCK",
		"title_vi": "BÌNH MINH — KHÓA KHO VŨ KHÍ CẢNH SÁT",
		"body_en": "The armory lock is intact. Breaking it may yield shells and parts, but will increase the horde's awareness.",
		"body_vi": "Ổ khóa kho cảnh sát vẫn nguyên. Đập khóa có thể lấy vỏ đạn và linh kiện, nhưng sẽ khiến bầy xác sống cảnh giác hơn.",
		"a_en": "Breach It (+12 AMMO, +2 GUN PARTS -> +15 NOISE)",
		"a_vi": "Đập Cửa (+12 ĐẠN, +2 LINH KIỆN -> +15 TIẾNG ĐỘNG)",
		"b_en": "Mark and Move On (+20 SCRAP)",
		"b_vi": "Ghi Lại Rồi Đi (+20 PHẾ LIỆU)"
	},
	{
		"id": "cryo_vault",
		"title_en": "DAWN — CRYO VAULT SEAL",
		"title_vi": "BÌNH MINH — NIÊM PHONG KHO LẠNH",
		"body_en": "Emergency freezer latches jammed with medical stores inside. Prying the frost-welded seal costs bandages.",
		"body_vi": "Chốt tủ đông khẩn cấp bị kẹt với thuốc bên trong. Cậy niêm phong đóng băng sẽ tốn băng gạc.",
		"a_en": "Crack Cryo Vault (-1 BANDAGE -> +2 ANTIBIOTICS, +25 SCRAP, +15 NOISE)",
		"a_vi": "Cậy Kho Lạnh (-1 BĂNG GẠC -> +2 KHÁNG SINH, +25 PHẾ LIỆU, +15 TIẾNG ĐỘNG)",
		"b_en": "Salvage Med-Chems (+2 MED CHEMS)",
		"b_vi": "Gom Hóa Chất Y Tế (+2 HÓA CHẤT)"
	},
	{
		"id": "reactor_coolant",
		"title_en": "DAWN — REACTOR COOLANT FLUSH",
		"title_vi": "BÌNH MINH — XẢ LÀM MÁT LÕI PHẢN ỨNG",
		"body_en": "Venting coolant steam clears the Reactor Core munition rack, but the hiss will echo across Sector 12.",
		"body_vi": "Xả hơi làm mát mở giá đạn Lõi Phản Ứng, nhưng tiếng rít sẽ vang khắp Khu 12.",
		"a_en": "Flush Coolant Vents (+25 NOISE -> +14 AMMO, +2 GUN PARTS)",
		"a_vi": "Xả Van Làm Mát (+25 TIẾNG ĐỘNG -> +14 ĐẠN, +2 LINH KIỆN)",
		"b_en": "Reinforce Safehouse (+2 PLANKS)",
		"b_vi": "Gia Cố Nhà An Toàn (+2 VÁN GỖ)"
	},
	{
		"id": "freight_crane",
		"title_en": "DAWN — FREIGHT CRANE RIG",
		"title_vi": "BÌNH MINH — CẦN CẨU KHO HÀNG",
		"body_en": "A suspended cargo crate hangs above the Sector 9 freight crane. Bracing the gantry with planks drops heavy salvage.",
		"body_vi": "Một thùng hàng đang treo trên cần cẩu Khu 9. Chống giàn bằng ván gỗ sẽ hạ được lượng lớn phế liệu và linh kiện.",
		"a_en": "Brace Gantry (-2 PLANKS -> +45 SCRAP, +1 GUN PARTS)",
		"a_vi": "Chống Giàn Cẩu (-2 VÁN -> +45 PHẾ LIỆU, +1 LINH KIỆN)",
		"b_en": "Salvage Cables (+10 AMMO)",
		"b_vi": "Tháo Cáp Dự Phòng (+10 ĐẠN)"
	},
	{
		"id": "substation_surge",
		"title_en": "DAWN — SUBSTATION CAPACITOR",
		"title_vi": "BÌNH MINH — TỤ ĐIỆN TRẠM BIẾN ÁP",
		"body_en": "The Power Station capacitor bank still holds a charge. Tapping the grid unlocks the cryo locker, but the arc will wake the yard.",
		"body_vi": "Dàn tụ điện Trạm Điện vẫn còn năng lượng. Đấu lưới sẽ mở tủ đông lạnh nhưng tiếng hồ quang sẽ đánh thức cả bãi.",
		"a_en": "Tap Grid (+35 NOISE -> +2 CRYO CANISTERS, +10 MAX HP)",
		"a_vi": "Đấu Lưới Điện (+35 TIẾNG ĐỘNG -> +2 BÌNH ĐẠN BĂNG, +10 MÁU TỐI ĐA)",
		"b_en": "Bypass Safely (+20 SCRAP)",
		"b_vi": "Ngắt Mạch An Toàn (+20 PHẾ LIỆU)"
	},
	{
		"id": "armored_convoy",
		"title_en": "DAWN — ARMORED CONVOY",
		"title_vi": "BÌNH MINH — ĐOÀN XE BỌC THÉP",
		"body_en": "An overturned National Guard MRAP sits half-buried in barricades. Blowing the jammed hatch yields military ordnance, but the blast will echo down the avenue.",
		"body_vi": "Một xe bọc thép Vệ Binh bị lật giữa đống chướng ngại. Phá khóa nắp xe sẽ lấy được khí tài quân sự, nhưng tiếng nổ sẽ vang khắp đại lộ.",
		"a_en": "Breach Hatch (+30 NOISE -> +2 GUN PARTS, +1 GUNPOWDER, +20 SCRAP)",
		"a_vi": "Phá Nắp Xe (+30 TIẾNG ĐỘNG -> +2 LINH KIỆN, +1 THUỐC SÚNG, +20 PHẾ LIỆU)",
		"b_en": "Strip Med Pouch (+2 BANDAGES, +1 ANTIBIOTICS)",
		"b_vi": "Lấy Túi Quân Y (+2 BĂNG GẠC, +1 KHÁNG SINH)"
	},
	{
		"id": "signal_tower",
		"title_en": "DAWN — SIGNAL RELAY TOWER",
		"title_vi": "BÌNH MINH — THÁP PHÁT TÍN HIỆU",
		"body_en": "An automated quarantine relay is broadcasting an encrypted blackbox ping from the rooftop. Decoding the beacon reveals evacuation telemetry, but the power draw will trip nearby sirens.",
		"body_vi": "Trạm phát cách ly đang phát tín hiệu hộp đen mã hóa trên mái nhà. Giải mã tín hiệu sẽ mở dữ liệu tình báo và thưởng lớn, nhưng dòng điện sẽ kích hoạt còi gần đó.",
		"a_en": "Decode Blackbox (+25 NOISE -> +35 SCRAP, +1 MED CHEM, INTEL)",
		"a_vi": "Giải Mã Hộp Đen (+25 TIẾNG ĐỘNG -> +35 PHẾ, +1 Y TẾ, TÌNH BÁO)",
		"b_en": "Salvage Battery (+15 SCRAP, +1 BANDAGE)",
		"b_vi": "Tháo Pin Dự Phòng (+15 PHẾ, +1 BĂNG GẠC)"
	}
]

func _ready() -> void:
	layer = 18
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build_ui()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var is_esc: bool = event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE)
	var is_pad_cancel: bool = event is InputEventJoypadButton and event.pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B
	if is_esc or is_pad_cancel:
		_choose(false)
		get_viewport().set_input_as_handled()

func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.016, 0.028, 0.88)
	add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -352
	panel.offset_right = 352
	panel.offset_top = -148
	panel.offset_bottom = 148
	var modal_sb := UITheme.make_panel(Color(0.055, 0.075, 0.11, 0.97), Color("#D97706", 0.88), 10, 2)
	modal_sb.shadow_color = Color(0, 0, 0, 0.72)
	modal_sb.shadow_size = 12
	modal_sb.shadow_offset = Vector2(0, 6)
	panel.add_theme_stylebox_override("panel", modal_sb)
	dim.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)

	title_lbl = Label.new()
	title_lbl.add_theme_font_size_override("font_size", 18)
	title_lbl.add_theme_color_override("font_color", Color("#FCD34D"))
	if UITheme.bold_font():
		title_lbl.add_theme_font_override("font", UITheme.bold_font())
	vb.add_child(title_lbl)

	ration_pill = PanelContainer.new()
	ration_pill.name = "DawnRationPill"
	ration_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var ration_sb := StyleBoxFlat.new()
	ration_sb.bg_color = Color(0.08, 0.12, 0.19, 0.90)
	ration_sb.border_color = Color("#38BDF8")
	ration_sb.set_border_width_all(1)
	ration_sb.set_corner_radius_all(4)
	ration_sb.content_margin_left = 10
	ration_sb.content_margin_right = 10
	ration_sb.content_margin_top = 4
	ration_sb.content_margin_bottom = 4
	ration_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	ration_sb.shadow_size = 3
	ration_sb.shadow_offset = Vector2(0, 2)
	ration_pill.add_theme_stylebox_override("panel", ration_sb)
	vb.add_child(ration_pill)

	ration_lbl = Label.new()
	ration_lbl.add_theme_font_size_override("font_size", 14)
	ration_lbl.add_theme_color_override("font_color", Color("#BAE6FD"))
	var ration_lbl_sb := StyleBoxFlat.new()
	ration_lbl_sb.bg_color = Color(0.08, 0.12, 0.19, 0.90)
	ration_lbl_sb.border_color = Color("#38BDF8")
	ration_lbl_sb.set_border_width_all(1)
	ration_lbl_sb.set_corner_radius_all(4)
	ration_lbl_sb.content_margin_left = 6
	ration_lbl_sb.content_margin_right = 6
	ration_lbl_sb.content_margin_top = 2
	ration_lbl_sb.content_margin_bottom = 2
	ration_lbl_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	ration_lbl_sb.shadow_size = 3
	ration_lbl_sb.shadow_offset = Vector2(0, 2)
	ration_lbl.add_theme_stylebox_override("normal", ration_lbl_sb)
	if UITheme.bold_font():
		ration_lbl.add_theme_font_override("font", UITheme.bold_font())
	ration_pill.add_child(ration_lbl)

	var ration_gap := Control.new()
	ration_gap.name = "DawnRationGap"
	ration_gap.custom_minimum_size = Vector2(0, 4)
	ration_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(ration_gap)

	body_lbl = Label.new()
	body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_lbl.add_theme_font_size_override("font_size", 15)
	body_lbl.add_theme_color_override("font_color", Color("#F8FAFC"))
	vb.add_child(body_lbl)

	btn_a = Button.new()
	btn_a.custom_minimum_size = Vector2(0, 46)
	btn_a.clip_text = true
	btn_a.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	btn_a.add_theme_font_size_override("font_size", 13)
	UITheme.style_button(btn_a, Color("#8C3414"), Color("#FDE047"), Color("#FFFBEB"))
	for st: String in ["normal", "hover", "pressed"]:
		var sb_a: StyleBoxFlat = btn_a.get_theme_stylebox(st) as StyleBoxFlat
		if sb_a:
			sb_a.set_border_width_all(2)
			sb_a.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
			sb_a.shadow_size = 3
			sb_a.shadow_offset = Vector2(0, 2)
			if st == "normal":
				sb_a.border_width_bottom = 3
	btn_a.pressed.connect(func(): _choose(true))
	vb.add_child(btn_a)

	btn_b = Button.new()
	btn_b.custom_minimum_size = Vector2(0, 46)
	btn_b.clip_text = true
	btn_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	btn_b.add_theme_font_size_override("font_size", 13)
	UITheme.style_button(btn_b, Color("#3872A8"), Color("#DBEAFE"), Color("#F8FAFC"))
	for st: String in ["normal", "hover", "pressed"]:
		var sb_b: StyleBoxFlat = btn_b.get_theme_stylebox(st) as StyleBoxFlat
		if sb_b:
			sb_b.set_border_width_all(2)
			sb_b.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
			sb_b.shadow_size = 3
			sb_b.shadow_offset = Vector2(0, 2)
			if st == "normal":
				sb_b.border_width_bottom = 3
	btn_b.pressed.connect(func(): _choose(false))
	vb.add_child(btn_b)

func open_dilemma(ration_report: Dictionary) -> void:
	var remaining: Array[Dictionary] = []
	for dilemma in DILEMMAS:
		var dilemma_id := str(dilemma["id"])
		if not dilemma_id in GameData.shown_dawn_dilemma_ids:
			remaining.append(dilemma)
	if remaining.is_empty():
		GameData.shown_dawn_dilemma_ids.clear()
		remaining = DILEMMAS.duplicate(true)
	var pool: Array[Dictionary] = remaining
	if GameData.selected_district == "quarantine_lab":
		var lab_priority: Array[Dictionary] = []
		for d_opt: Dictionary in remaining:
			var did: String = str(d_opt.get("id", ""))
			if did == "cryo_vault" or did == "reactor_coolant":
				lab_priority.append(d_opt)
		if not lab_priority.is_empty():
			pool = lab_priority
	elif GameData.selected_district == "industrial_yard":
		var ind_priority: Array[Dictionary] = []
		for d_opt: Dictionary in remaining:
			var did: String = str(d_opt.get("id", ""))
			if did == "freight_crane" or did == "substation_surge":
				ind_priority.append(d_opt)
		if not ind_priority.is_empty():
			pool = ind_priority
	var selected: Dictionary = pool[randi() % pool.size()]
	_dilemma_idx = DILEMMAS.find(selected)
	GameData.shown_dawn_dilemma_ids.append(str(selected["id"]))
	var d: Dictionary = DILEMMAS[_dilemma_idx]
	title_lbl.text = GameData.t(d["title_en"], d["title_vi"])
	var starved := int(ration_report.get("starved", 0))
	var consumed := int(ration_report.get("consumed", 0))
	var surv := int(ration_report.get("survivors", 1))
	var surv_word := "SURVIVOR" if surv == 1 else "SURVIVORS"
	var pill_sb: StyleBoxFlat = ration_pill.get_theme_stylebox("panel") as StyleBoxFlat if is_instance_valid(ration_pill) else null
	var lbl_sb: StyleBoxFlat = ration_lbl.get_theme_stylebox("normal") as StyleBoxFlat if is_instance_valid(ration_lbl) else null
	if starved > 0:
		ration_lbl.text = GameData.t("DAWN RATIONS: %d/%d FED • HUNGER: -%d MAX HP!", "KHẨU PHẦN SÁNG: %d/%d NO • ĐÓI: -%d MÁU TỐI ĐA!") % [consumed, surv, starved * 10]
		ration_lbl.add_theme_color_override("font_color", Color("#FCA5A5"))
		if pill_sb:
			pill_sb.bg_color = Color("#2A0F14")
			pill_sb.border_color = UITheme.CRIMSON
		if lbl_sb:
			lbl_sb.bg_color = Color("#2A0F14")
			lbl_sb.border_color = UITheme.CRIMSON
	elif consumed == 0:
		ration_lbl.text = GameData.t(
			"DAWN RATIONS: 0 FOOD USED (%d %s FED)" % [surv, surv_word],
			"KHẨU PHẦN SÁNG: 0 THỨC ĂN (%d NGƯỜI ĐÃ ĂN)" % [surv]
		)
		ration_lbl.add_theme_color_override("font_color", Color("#86EFAC"))
		if pill_sb:
			pill_sb.bg_color = Color(0.08, 0.12, 0.19, 0.90)
			pill_sb.border_color = Color("#38BDF8")
		if lbl_sb:
			lbl_sb.bg_color = Color(0.08, 0.12, 0.19, 0.90)
			lbl_sb.border_color = Color("#38BDF8")
	else:
		ration_lbl.text = GameData.t(
			"DAWN RATIONS: -%d FOOD (%d %s FED)" % [consumed, surv, surv_word],
			"KHẨU PHẦN SÁNG: -%d THỨC ĂN (%d NGƯỜI ĐÃ ĂN)" % [consumed, surv]
		)
		ration_lbl.add_theme_color_override("font_color", Color("#86EFAC"))
		if pill_sb:
			pill_sb.bg_color = Color(0.08, 0.12, 0.19, 0.90)
			pill_sb.border_color = Color("#38BDF8")
		if lbl_sb:
			lbl_sb.bg_color = Color(0.08, 0.12, 0.19, 0.90)
			lbl_sb.border_color = Color("#38BDF8")
	var body_text := GameData.t(d["body_en"], d["body_vi"])
	if str(d.get("id", "")) == "alarm_test":
		var district_name := GameData.get_district_short_name()
		body_text = GameData.t(
			"The perimeter alarm can reveal a supply drop route, but a test blast will echo across %s." % district_name,
			"Chuông chu vi có thể chỉ ra tuyến tiếp tế, nhưng tiếng thử sẽ vang khắp %s." % district_name
		)
	body_lbl.text = body_text
	btn_a.text = GameData.t("[RISK] ", "[MẠO HIỂM] ") + GameData.t(d["a_en"], d["a_vi"])
	btn_b.text = GameData.t("[SAFE] ", "[AN TOÀN] ") + GameData.t(d["b_en"], d["b_vi"])
	visible = true
	if is_instance_valid(btn_a):
		btn_a.grab_focus()
	get_tree().paused = true
	AdManager.notify_gameplay_stop()

func _choose(take_risk: bool) -> void:
	var dilemma_id := str(DILEMMAS[_dilemma_idx].get("id", ""))
	GameData.record_dawn_choice(dilemma_id, take_risk)
	if take_risk:
		match dilemma_id:
			"wounded_newcomer":
				var f := int(GameData.run_materials.get("food_rations", 0))
				if f >= 2:
					GameData.run_materials["food_rations"] = f - 2
					GameData.add_gold(25)
					GameData.run_bonuses["max_hp_bonus"] += 10.0
					GameData.emit_signal("stats_updated")
					GameData.emit_signal("survival_resources_updated")
			"generator_repair":
				GameData.add_noise(40.0)
				GameData.add_gold(30)
				var pl := get_tree().get_first_node_in_group("player")
				if is_instance_valid(pl) and pl.has_method("heal"):
					pl.heal(15.0)
				for h in get_tree().get_nodes_in_group("houses"):
					if is_instance_valid(h) and h.has_method("is_safehouse") and h.is_safehouse():
						h.generator_fuel = 100.0
						h.set_generator_running(true)
						break
			"radio_convoy":
				var p := int(GameData.run_materials.get("wood_planks", 0))
				if p >= 2:
					GameData.run_materials["wood_planks"] = p - 2
					GameData.add_craft_material("food_rations", 2)
					GameData.add_antibiotics(1)
					GameData.emit_signal("survival_resources_updated")
			"clinic_surgery":
				if GameData.bandage_count >= 2:
					GameData.bandage_count -= 2
					GameData.add_fever(-25.0)
					GameData.add_antibiotics(1)
			"burned_bus":
				var ammo_type := GameData.ammo_type_for_weapon(str(GameData.starting_firearm))
				GameData.add_ammo(ammo_type, 16)
				GameData.add_noise(20.0)
			"storm_rations":
				var f := int(GameData.run_materials.get("food_rations", 0))
				if f >= 2:
					GameData.run_materials["food_rations"] = f - 2
					GameData.run_bonuses["max_hp_bonus"] = float(GameData.run_bonuses.get("max_hp_bonus", 0.0)) + 10.0
					GameData.emit_signal("stats_updated")
					GameData.emit_signal("survival_resources_updated")
			"alarm_test":
				GameData.add_gold(35)
				GameData.add_noise(30.0)
			"pharmacy_trade":
				var ammo_type := GameData.ammo_type_for_weapon(str(GameData.starting_firearm))
				if int(GameData.ammo_reserve.get(ammo_type, 0)) >= 12:
					GameData.ammo_reserve[ammo_type] = int(GameData.ammo_reserve[ammo_type]) - 12
					GameData.add_antibiotics(2)
					GameData.emit_signal("survival_resources_updated")
			"diner_brew":
				var f := int(GameData.run_materials.get("food_rations", 0))
				if f >= 2:
					GameData.run_materials["food_rations"] = f - 2
					GameData.add_fever(-20.0)
					GameData.emit_signal("survival_resources_updated")
			"silent_recon":
				if GameData.bandage_count >= 1:
					GameData.bandage_count -= 1
					GameData.run_bonuses["speed_mult"] = float(GameData.run_bonuses.get("speed_mult", 1.0)) + 0.10
					GameData.emit_signal("stats_updated")
					GameData.emit_signal("survival_resources_updated")
			"police_armory":
				var ammo_type := GameData.ammo_type_for_weapon(str(GameData.starting_firearm))
				GameData.add_ammo(ammo_type, 12)
				GameData.add_craft_material("gun_parts", 2)
				GameData.add_noise(15.0)
			"cryo_vault":
				if GameData.bandage_count >= 1:
					GameData.bandage_count -= 1
					GameData.add_antibiotics(2)
					GameData.add_gold(25)
					GameData.add_noise(15.0)
					GameData.emit_signal("survival_resources_updated")
			"reactor_coolant":
				var ammo_type := GameData.ammo_type_for_weapon(str(GameData.starting_firearm))
				GameData.add_ammo(ammo_type, 14)
				GameData.add_craft_material("gun_parts", 2)
				GameData.add_noise(25.0)
			"freight_crane":
				var planks_have: int = int(GameData.run_materials.get("wood_planks", 0))
				if planks_have >= 2:
					GameData.run_materials["wood_planks"] = planks_have - 2
					GameData.add_gold(45)
					GameData.add_craft_material("gun_parts", 1)
					GameData.emit_signal("survival_resources_updated")
			"substation_surge":
				GameData.add_noise(35.0)
				if GameData.BIMS.has("cryo_grenade"):
					GameData.equipped_bim = "cryo_grenade"
					GameData.bim_max_charges = maxi(GameData.bim_max_charges, 2)
					GameData.bim_charges = mini(GameData.bim_max_charges, GameData.bim_charges + 2)
					GameData.emit_signal("bim_updated", GameData.equipped_bim, GameData.bim_charges, GameData.bim_max_charges)
				GameData.run_bonuses["max_hp_bonus"] = float(GameData.run_bonuses.get("max_hp_bonus", 0.0)) + 10.0
				GameData.emit_signal("stats_updated")
				GameData.emit_signal("survival_resources_updated")
			"armored_convoy":
				GameData.add_noise(30.0)
				GameData.add_craft_material("gun_parts", 2)
				GameData.add_craft_material("gunpowder", 1)
				GameData.add_gold(20)
				GameData.emit_signal("survival_resources_updated")
			"signal_tower":
				GameData.add_noise(25.0)
				GameData.add_gold(35)
				GameData.add_craft_material("med_chemicals", 1)
				GameData.unlock_intel_log("log_blackbox")
				GameData.emit_signal("survival_resources_updated")
	else:
		match dilemma_id:
			"wounded_newcomer":
				GameData.add_craft_material("food_rations", 1)
			"generator_repair":
				GameData.run_bonuses["noise_decay_bonus"] = float(GameData.run_bonuses.get("noise_decay_bonus", 0.0)) + 0.12
			"radio_convoy":
				GameData.add_craft_material("wood_planks", 1)
			"clinic_surgery":
				GameData.add_fever(5.0)
			"burned_bus":
				GameData.add_antibiotics(1)
			"storm_rations":
				GameData.add_craft_material("food_rations", 2)
			"alarm_test":
				GameData.add_wood_planks(2)
			"pharmacy_trade":
				GameData.add_bandages(1)
			"diner_brew":
				GameData.add_craft_material("food_rations", 2)
			"silent_recon":
				var cost := mini(15, int(GameData.run_gold))
				GameData.run_gold -= cost
				GameData.add_wood_planks(2)
				GameData.emit_signal("gold_updated", GameData.total_gold, GameData.run_gold)
			"police_armory":
				GameData.add_gold(20)
			"cryo_vault":
				GameData.add_craft_material("med_chemicals", 2)
			"reactor_coolant":
				GameData.add_wood_planks(2)
			"freight_crane":
				var crane_ammo: String = GameData.ammo_type_for_weapon(str(GameData.starting_firearm))
				GameData.add_ammo(crane_ammo, 10)
				GameData.emit_signal("survival_resources_updated")
			"substation_surge":
				GameData.add_gold(20)
			"armored_convoy":
				GameData.add_bandages(2)
				GameData.add_antibiotics(1)
				GameData.emit_signal("survival_resources_updated")
			"signal_tower":
				GameData.add_gold(15)
				GameData.add_bandages(1)
				GameData.emit_signal("survival_resources_updated")
	SoundFX.play("click")
	visible = false
	get_tree().paused = false
	emit_signal("dilemma_resolved")
	AdManager.notify_gameplay_start()
