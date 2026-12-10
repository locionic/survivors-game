class_name StoryModal
extends CanvasLayer

signal story_finished

var chapter_lbl: Label
var body_lbl: Label
var story_portrait: TextureRect
var next_btn: Button
var skip_btn: Button
var tab_story_btn: Button
var tab_intel_btn: Button
var story_box: VBoxContainer
var codex_box: VBoxContainer
var codex_list: VBoxContainer
var codex_detail_title: Label
var codex_detail_body: Label
var codex_portrait: TextureRect

var _slides: Array[Dictionary] = []
var _idx: int = 0
var _is_intro: bool = false
var _from_pause: bool = false
var _mode: String = "story" # "story" | "codex"
var _selected_log_idx: int = 0

const INTRO_SLIDES_SECTOR_7: Array[Dictionary] = [
	{
		"title_en": "DEAD SIGNAL — SECTOR 7",
		"title_vi": "TÍN HIỆU CHẾT — KHU 7",
		"body_en": "Three years after the quarantine collapse, the streets of Sector 7 are silent—until tonight.\n\nAn encrypted broadcast from Vanguard Extraction just broke through the static on your shortwave radio.",
		"body_vi": "Ba năm sau thảm họa cách ly, đường phố Khu 7 chìm trong im lặng—cho đến đêm nay.\n\nMột tín hiệu giải cứu mã hóa từ Trạm Vanguard vừa vang lên qua chiếc radio sóng ngắn của bạn."
	},
	{
		"title_en": "HIDE IN HOUSES. HOLD THE DOORWAYS.",
		"title_vi": "ẨN NẤP TRONG NHÀ. CHẶN LỐI VÀO.",
		"body_en": "The infected are swarming in the rain. Duck inside Sector 7 landmarks (Safehouse, Clinic, Diner, Hardware, Police Post) to hold doorways, craft at the workbench, and reach the central Helipad LZ on Night 10.",
		"body_vi": "Bầy zombie đang tràn tới trong mưa. Hãy chạy vào các địa điểm Khu 7 (Safehouse, Phòng Khám, Quán Ăn, Tiệm Sửa Chữa, Đồn Cảnh Sát) để chặn cửa, chế tạo đồ và ra bãi đáp LZ ở quảng trường vào Đêm 10."
	},
	{
		"title_en": "SURVIVAL WEAPONS & THROWABLES",
		"title_vi": "VŨ KHÍ SINH TỒN & VẬT NÉM",
		"body_en": "Use silent melee weapons and a hunting crossbow to stay quiet. Firearms draw attention; Molotovs burn, nail bombs blast, and firecrackers draw walkers away. Rescue survivors and escort them to the Safehouse.",
		"body_vi": "Dùng vũ khí cận chiến và nỏ săn im lặng để tránh gây chú ý. Súng sẽ thu hút zombie; Molotov đốt cháy, bom đinh phát nổ, pháo dụ chúng đi chỗ khác. Giải cứu người sống sót và hộ tống về Nhà An Toàn."
	}
]

const INTRO_SLIDES_INDUSTRIAL: Array[Dictionary] = [
	{
		"title_en": "BLACKOUT SIREN — SECTOR 9 INDUSTRIAL YARD",
		"title_vi": "CÒI MẤT ĐIỆN — KHU 9 KHU CÔNG NGHIỆP",
		"body_en": "Sector 9's freight yard and diesel power station were sealed off on Day 4 of the outbreak.\n\nRelay Bravo's transponder just sparked back online—drawing armored Breachers and a Juggernaut toward the central yard.",
		"body_vi": "Bãi hàng và trạm điện diesel Khu 9 đã bị phong tỏa từ Ngày 4 của dịch bệnh.\n\nMáy phát tín hiệu Trạm Bravo vừa bật sáng trở lại—kéo đám Breacher giáp dày và Juggernaut về trung tâm bãi."
	},
	{
		"title_en": "TIGHT ALLEYS. HEAVY SALVAGE.",
		"title_vi": "HẺM HẸP. NHIỀU PHẾ LIỆU.",
		"body_en": "Sweep the Safehouse, Warehouse, Hardware Depot, and Power Station for abundant planks, scrap, and fuel barrels. Barricade choke points before 19:00 and hold until Extraction on Night 10.",
		"body_vi": "Lục soát Nhà An Toàn, Kho Hàng, Kho Cơ Khí và Trạm Điện để gom ván gỗ, phế liệu và thùng xăng. Đóng chắn điểm nghẽn trước 19:00 và trụ đến Đêm 10."
	},
	{
		"title_en": "SURVIVAL WEAPONS & THROWABLES",
		"title_vi": "VŨ KHÍ SINH TỒN & VẬT NÉM",
		"body_en": "Use silent melee weapons and a hunting crossbow to stay quiet. Firearms draw attention; Molotovs burn, nail bombs blast, and firecrackers draw walkers away. Rescue survivors and escort them to the Safehouse.",
		"body_vi": "Dùng vũ khí cận chiến và nỏ săn im lặng để tránh gây chú ý. Súng sẽ thu hút zombie; Molotov đốt cháy, bom đinh phát nổ, pháo dụ chúng đi chỗ khác. Giải cứu người sống sót và hộ tống về Nhà An Toàn."
	}
]

func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build_ui()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_close()
		get_viewport().set_input_as_handled()

func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.04, 0.06, 0.88)
	add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -380
	panel.offset_right = 380
	panel.offset_top = -215
	panel.offset_bottom = 215
	panel.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.PANEL_BG, UITheme.AMBER, 12, 2))
	dim.add_child(panel)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 12)
	panel.add_child(root_vb)

	# Top Tab Switcher (Briefing / Intel Codex)
	var tab_hb := HBoxContainer.new()
	tab_hb.add_theme_constant_override("separation", 8)
	root_vb.add_child(tab_hb)

	tab_story_btn = Button.new()
	tab_story_btn.custom_minimum_size = Vector2(150, 32)
	tab_story_btn.pressed.connect(func():
		SoundFX.play("click")
		_mode = "story"
		_render()
	)
	tab_hb.add_child(tab_story_btn)

	tab_intel_btn = Button.new()
	tab_intel_btn.custom_minimum_size = Vector2(180, 32)
	tab_intel_btn.pressed.connect(func():
		SoundFX.play("click")
		_mode = "codex"
		_render()
	)
	tab_hb.add_child(tab_intel_btn)

	# Story Slide View
	story_box = VBoxContainer.new()
	story_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	story_box.add_theme_constant_override("separation", 14)
	root_vb.add_child(story_box)

	var story_head := HBoxContainer.new()
	story_head.add_theme_constant_override("separation", 12)
	story_box.add_child(story_head)

	var sp_frame := PanelContainer.new()
	sp_frame.custom_minimum_size = Vector2(72, 72)
	sp_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sp_sb := StyleBoxFlat.new()
	sp_sb.bg_color = Color("#0B111A")
	sp_sb.border_color = UITheme.AMBER
	sp_sb.set_border_width_all(1)
	sp_sb.set_corner_radius_all(6)
	sp_sb.set_content_margin_all(2)
	sp_frame.add_theme_stylebox_override("panel", sp_sb)
	story_head.add_child(sp_frame)

	story_portrait = TextureRect.new()
	story_portrait.custom_minimum_size = Vector2(68, 68)
	story_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	story_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	sp_frame.add_child(story_portrait)

	chapter_lbl = Label.new()
	chapter_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chapter_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chapter_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	chapter_lbl.add_theme_font_size_override("font_size", 21)
	chapter_lbl.add_theme_color_override("font_color", UITheme.AMBER)
	if UITheme.bold_font():
		chapter_lbl.add_theme_font_override("font", UITheme.bold_font())
	story_head.add_child(chapter_lbl)

	body_lbl = Label.new()
	body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_lbl.add_theme_font_size_override("font_size", 15)
	body_lbl.add_theme_color_override("font_color", UITheme.TEXT)
	story_box.add_child(body_lbl)

	# Intel Codex View
	codex_box = VBoxContainer.new()
	codex_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	codex_box.add_theme_constant_override("separation", 10)
	codex_box.visible = false
	root_vb.add_child(codex_box)

	var codex_split := HBoxContainer.new()
	codex_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	codex_split.add_theme_constant_override("separation", 10)
	codex_box.add_child(codex_split)

	var list_scroll := ScrollContainer.new()
	list_scroll.custom_minimum_size = Vector2(250, 0)
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	codex_split.add_child(list_scroll)

	codex_list = VBoxContainer.new()
	codex_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	codex_list.add_theme_constant_override("separation", 6)
	list_scroll.add_child(codex_list)

	var detail_panel := PanelContainer.new()
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_panel.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.CARD_BG, UITheme.BORDER, 6, 1))
	codex_split.add_child(detail_panel)

	var detail_vb := VBoxContainer.new()
	detail_vb.add_theme_constant_override("separation", 8)
	detail_panel.add_child(detail_vb)

	var detail_head := HBoxContainer.new()
	detail_head.add_theme_constant_override("separation", 10)
	detail_vb.add_child(detail_head)

	var cp_frame := PanelContainer.new()
	cp_frame.custom_minimum_size = Vector2(56, 56)
	cp_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var cp_sb := StyleBoxFlat.new()
	cp_sb.bg_color = Color("#0B111A")
	cp_sb.border_color = UITheme.CYAN
	cp_sb.set_border_width_all(1)
	cp_sb.set_corner_radius_all(6)
	cp_sb.set_content_margin_all(2)
	cp_frame.add_theme_stylebox_override("panel", cp_sb)
	detail_head.add_child(cp_frame)

	codex_portrait = TextureRect.new()
	codex_portrait.custom_minimum_size = Vector2(52, 52)
	codex_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	codex_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	cp_frame.add_child(codex_portrait)

	codex_detail_title = Label.new()
	codex_detail_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	codex_detail_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	codex_detail_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_label(codex_detail_title, true, 15, UITheme.CYAN)
	detail_head.add_child(codex_detail_title)

	codex_detail_body = Label.new()
	codex_detail_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	codex_detail_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_label(codex_detail_body, false, 14, UITheme.TEXT)
	detail_vb.add_child(codex_detail_body)

	# Bottom Buttons
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	root_vb.add_child(hb)

	skip_btn = Button.new()
	skip_btn.custom_minimum_size = Vector2(120, 42)
	UITheme.style_button(skip_btn, UITheme.CARD_BG, UITheme.BORDER, UITheme.MUTED)
	skip_btn.pressed.connect(_close)
	hb.add_child(skip_btn)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(sp)

	next_btn = Button.new()
	next_btn.custom_minimum_size = Vector2(190, 42)
	UITheme.style_button(next_btn, UITheme.GREEN, Color("#15803D"), Color("#052E16"))
	next_btn.pressed.connect(_on_next)
	hb.add_child(next_btn)

func _build_epilogue_slides() -> Array[Dictionary]:
	var is_ind := GameData.selected_district == "industrial_yard"
	var zone_en := "Sector 9 Industrial Yard" if is_ind else "Sector 7"
	var zone_vi := "Khu 9 Công Nghiệp" if is_ind else "Khu 7"
	var boss_en := "Armored Juggernaut" if is_ind else "Apex Bio-Titan"
	var boss_vi := "Juggernaut Giáp Thép" if is_ind else "Quái Vật Bio-Titan"

	var rescued_names_en: Array[String] = []
	var rescued_names_vi: Array[String] = []
	if bool(GameData.rescued_survivors.get("vance", false)):
		rescued_names_en.append("Dr. Vance")
		rescued_names_vi.append("BS. Vance")
	if bool(GameData.rescued_survivors.get("ash", false)):
		rescued_names_en.append("Ash")
		rescued_names_vi.append("Ash")
	if bool(GameData.rescued_survivors.get("kuro", false)):
		rescued_names_en.append("Kuro")
		rescued_names_vi.append("Kuro")

	var crew_en := ""
	var crew_vi := ""
	if rescued_names_en.size() == 3:
		crew_en = "All three survivors (%s) board the extraction bird beside you—their field notes and triage data will reshape the quarantine response." % ", ".join(rescued_names_en)
		crew_vi = "Cả ba người sống sót (%s) cùng lên trực thăng giải cứu—tài liệu y tế và tình báo của họ sẽ thay đổi cục diện vùng cách ly." % ", ".join(rescued_names_vi)
	elif rescued_names_en.size() > 0:
		crew_en = "You pull %s onto the ramp as rotor wash clears the rain." % ", ".join(rescued_names_en)
		crew_vi = "Bạn kéo %s lên khoang trực thăng giữa màn mưa xối xả." % ", ".join(rescued_names_vi)
	else:
		crew_en = "You climb aboard alone, carrying only the radio logs recovered from the dark streets below."
		crew_vi = "Bạn lên khoang một mình, mang theo những bản ghi radio thu thập được từ con phố tối."

	var ethos_en := ""
	var ethos_vi := ""
	if GameData.dawn_choices_compassion > GameData.dawn_choices_pragmatic:
		ethos_en = "Vanguard command commends your mercy under fire—the Safehouse remains a beacon for stragglers."
		ethos_vi = "Bộ chỉ huy Vanguard ghi nhận lòng nhân ái của bạn—Nhà An Toàn vẫn là ngọn hải đăng cho người còn sống."
	elif GameData.dawn_choices_pragmatic > GameData.dawn_choices_compassion:
		ethos_en = "Cold, disciplined survival calls kept the perimeter intact when softer squads would have folded."
		ethos_vi = "Những quyết định lạnh lùng và kỷ luật đã giữ vững vành đai trong đêm tối nhất."
	else:
		ethos_en = "Balanced judgment carried you through ten brutal nights."
		ethos_vi = "Sự cân bằng sáng suốt đã đưa bạn vượt qua mười đêm khắc nghiệt."

	return [
		{
			"title_en": "EXTRACTION CONFIRMED — DAWN OVER %s" % zone_en.to_upper(),
			"title_vi": "GIẢI CỨU THÀNH CÔNG — BÌNH MINH %s" % zone_vi.to_upper(),
			"body_en": "The %s collapses in the rain. Over the roar of rotor blades, Vanguard Extraction locks onto your flare at %s.\n\n%s\n\n%s" % [boss_en, GameData.get_district_lz_label(), crew_en, ethos_en],
			"body_vi": "%s gục ngã trong cơn mưa. Tiếng cánh quạt vang lên khi Trạm Vanguard khóa trúng pháo sáng tại %s.\n\n%s\n\n%s" % [boss_vi, GameData.get_district_lz_label(), crew_vi, ethos_vi]
		}
	]

func show_intro() -> void:
	AdManager.notify_gameplay_stop()
	_is_intro = true
	_from_pause = false
	_mode = "story"
	_slides = (INTRO_SLIDES_INDUSTRIAL if GameData.selected_district == "industrial_yard" else INTRO_SLIDES_SECTOR_7).duplicate()
	_idx = 0
	visible = true
	_render()

func show_intel_codex(from_pause: bool = false) -> void:
	_is_intro = false
	_from_pause = from_pause
	_mode = "codex"
	if _slides.is_empty():
		_slides = (INTRO_SLIDES_INDUSTRIAL if GameData.selected_district == "industrial_yard" else INTRO_SLIDES_SECTOR_7).duplicate()
	_selected_log_idx = clampi(_selected_log_idx, 0, maxi(0, GameData.INTEL_LOGS.size() - 1))
	visible = true
	_render()

func show_epilogue() -> void:
	AdManager.notify_gameplay_stop()
	_is_intro = false
	_from_pause = false
	_mode = "story"
	_slides = _build_epilogue_slides()
	_idx = 0
	visible = true
	_render()

func _render() -> void:
	var unlocked_count := GameData.unlocked_intel_logs.size()
	var total_count := GameData.INTEL_LOGS.size()
	tab_story_btn.text = GameData.t("BRIEFING", "TÓM TẮT")
	tab_intel_btn.text = GameData.t("INTEL CODEX (%d/%d)", "HỒ SƠ TÌNH BÁO (%d/%d)") % [unlocked_count, total_count]
	UITheme.style_button(
		tab_story_btn,
		Color("#1E293B") if _mode == "story" else UITheme.CARD_BG,
		UITheme.AMBER if _mode == "story" else UITheme.BORDER,
		UITheme.AMBER if _mode == "story" else UITheme.MUTED
	)
	UITheme.style_button(
		tab_intel_btn,
		Color("#1E293B") if _mode == "codex" else UITheme.CARD_BG,
		UITheme.CYAN if _mode == "codex" else UITheme.BORDER,
		UITheme.CYAN if _mode == "codex" else UITheme.MUTED
	)

	story_box.visible = (_mode == "story")
	codex_box.visible = (_mode == "codex")

	if _mode == "codex":
		_render_codex()
		skip_btn.text = GameData.t("CLOSE", "ĐÓNG")
		next_btn.visible = false
		return

	next_btn.visible = true
	if _slides.is_empty():
		_slides = INTRO_SLIDES_SECTOR_7.duplicate()
	_idx = clampi(_idx, 0, _slides.size() - 1)
	var s := _slides[_idx]
	if is_instance_valid(story_portrait):
		var slide_speaker := "vanguard" if _idx == 0 else GameData.selected_operator
		story_portrait.texture = UITheme.get_codec_portrait(slide_speaker)
	chapter_lbl.text = GameData.t(s["title_en"], s["title_vi"])
	body_lbl.text = GameData.t(s["body_en"], s["body_vi"])
	skip_btn.text = GameData.t("CLOSE", "ĐÓNG") if _from_pause else GameData.t("SKIP", "BỎ QUA")
	var is_last := (_idx >= _slides.size() - 1)
	var enter_lbl := GameData.t("ENTER %s" % GameData.get_district_short_name().to_upper(), "VÀO %s" % GameData.get_district_short_name().to_upper())
	next_btn.text = (GameData.t("CLOSE", "ĐÓNG") if _from_pause else enter_lbl) if is_last else GameData.t("NEXT", "TIẾP THEO")

func _render_codex() -> void:
	for child in codex_list.get_children():
		codex_list.remove_child(child)
		child.queue_free()
	for i in range(GameData.INTEL_LOGS.size()):
		var entry: Dictionary = GameData.INTEL_LOGS[i]
		var log_id := str(entry.get("id", ""))
		var unlocked := log_id in GameData.unlocked_intel_logs
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 34)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", 11)
		btn.text = GameData.t(str(entry["title_en"]), str(entry["title_vi"])) if unlocked else GameData.t("[LOCKED] INTEL #%02d", "[CHƯA MỞ] TÌNH BÁO #%02d") % (i + 1)
		var sel := (i == _selected_log_idx)
		UITheme.style_button(
			btn,
			Color("#1E293B") if sel else UITheme.CARD_BG,
			UITheme.CYAN if sel else (UITheme.BORDER if unlocked else Color("#1E293B")),
			UITheme.TEXT if unlocked else UITheme.MUTED
		)
		var captured_i := i
		btn.pressed.connect(func():
			SoundFX.play("click")
			_selected_log_idx = captured_i
			_render_codex()
		)
		codex_list.add_child(btn)

	if GameData.INTEL_LOGS.is_empty():
		codex_detail_title.text = ""
		codex_detail_body.text = ""
		return
	var active: Dictionary = GameData.INTEL_LOGS[clampi(_selected_log_idx, 0, GameData.INTEL_LOGS.size() - 1)]
	var active_id := str(active.get("id", ""))
	var is_unlocked := active_id in GameData.unlocked_intel_logs
	if is_unlocked:
		var speaker := str(active.get("speaker", "VANGUARD"))
		codex_detail_title.text = "%s  [%s]" % [GameData.t(str(active["title_en"]), str(active["title_vi"])), speaker]
		codex_detail_body.text = GameData.t(str(active["body_en"]), str(active["body_vi"]))
		if is_instance_valid(codex_portrait):
			codex_portrait.texture = UITheme.get_codec_portrait(speaker)
			codex_portrait.modulate = Color.WHITE
	else:
		codex_detail_title.text = GameData.t("ENCRYPTED SIGNAL #%02d", "TÍN HIỆU MÃ HÓA #%02d") % (_selected_log_idx + 1)
		var hint := GameData.t(str(active.get("hint_en", "Search landmark containers.")), str(active.get("hint_vi", "Lục soát thùng trong các địa điểm.")))
		codex_detail_body.text = GameData.t("Unlock condition: %s", "Cách mở khóa: %s") % hint
		if is_instance_valid(codex_portrait):
			codex_portrait.texture = UITheme.get_codec_portrait("vanguard")
			codex_portrait.modulate = Color(0.28, 0.34, 0.44, 0.65)

func _on_next() -> void:
	SoundFX.play("powerup", 0.1, -8.0)
	if _idx < _slides.size() - 1:
		_idx += 1
		_render()
	else:
		_close()

func _close() -> void:
	visible = false
	if not _from_pause:
		GameData.intro_seen = true
		GameData.save_game()
		emit_signal("story_finished")
		if _is_intro:
			AdManager.notify_gameplay_start()
	_from_pause = false
