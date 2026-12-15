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
var tab_bestiary_btn: Button
var tab_arsenal_btn: Button
var tab_medals_btn: Button
var story_box: VBoxContainer
var codex_box: VBoxContainer
var codex_list: VBoxContainer
var codex_detail_panel: PanelContainer
var codex_detail_title: Label
var codex_detail_body: Label
var codex_portrait_frame: PanelContainer
var codex_portrait: TextureRect
var medal_banner_box: PanelContainer
var medal_crest_canvas: Control
var medal_reward_lbl: Label
var _medal_crest_color: Color = UITheme.AMBER
var _medal_crest_unlocked: bool = false
var _medal_crest_id: String = ""

var _slides: Array[Dictionary] = []
var _idx: int = 0
var _is_intro: bool = false
var _from_pause: bool = false
var _mode: String = "story" # "story" | "codex" | "bestiary" | "arsenal" | "medals"
var _selected_log_idx: int = 0
var _selected_bestiary_idx: int = 0
var _selected_arsenal_idx: int = 0
var _selected_medal_idx: int = 0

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
		"body_vi": "Bầy zombie đang tràn tới trong mưa. Hãy chạy vào các địa điểm Khu 7 (Nhà An Toàn, Phòng Khám, Quán Ăn, Tiệm Sửa Chữa, Đồn Cảnh Sát) để chặn cửa, chế tạo đồ và ra bãi đáp LZ ở quảng trường vào Đêm 10."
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
		"title_vi": "CÒI MẤT ĐIỆN — KHU 9 XƯỞNG CÔNG NGHIỆP",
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

const INTRO_SLIDES_LAB: Array[Dictionary] = [
	{
		"title_en": "CRYO BREACH — SECTOR 12 CONTAINMENT LAB",
		"title_vi": "RÒ RỈ ĐÔNG LẠNH — KHU 12 PHÒNG THÍ NGHIỆM",
		"body_en": "Liquid nitrogen coolant ruptured deep inside Sector 12 during the blackout collapse.\n\nCryo-adapted mutants and an apex Cryo-Stalker now stalk the frosted corridors between Cryo Bay and Reactor Core.",
		"body_vi": "Đường ống nitơ lỏng đã vỡ sâu bên trong Khu 12 trong đêm mất điện.\n\nLũ đột biến thích nghi băng giá và quái vật Cryo-Stalker đang rình rập giữa Kho Đông Lạnh và Lõi Phản Ứng."
	},
	{
		"title_en": "CLEAR BIO-SLUDGE. SEAL CHOKES EARLY.",
		"title_vi": "TRÁNH CHẤT ĐỘC. CHẶN CỬA SỚM.",
		"body_en": "Search Cryo Bay for antibiotics, raid Research Lab for tech parts, and ignite incendiary traps to shatter frost-armored horrors before Night 10 Extraction.",
		"body_vi": "Tìm kháng sinh tại Kho Đông Lạnh, lấy linh kiện ở Viện Nghiên Cứu và dùng bẫy lửa phá giáp quái băng trước khi trực thăng tới vào Đêm 10."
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
	var is_esc: bool = event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE)
	var is_pad_cancel: bool = event is InputEventJoypadButton and event.pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B
	if is_esc or is_pad_cancel:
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
	tab_hb.add_theme_constant_override("separation", 5)
	root_vb.add_child(tab_hb)

	tab_story_btn = Button.new()
	tab_story_btn.custom_minimum_size = Vector2(0, 32)
	tab_story_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_story_btn.add_theme_font_size_override("font_size", 10)
	tab_story_btn.pressed.connect(func():
		SoundFX.play("click")
		_mode = "story"
		_render()
	)
	tab_hb.add_child(tab_story_btn)

	tab_intel_btn = Button.new()
	tab_intel_btn.custom_minimum_size = Vector2(0, 32)
	tab_intel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_intel_btn.add_theme_font_size_override("font_size", 10)
	tab_intel_btn.pressed.connect(func():
		SoundFX.play("click")
		_mode = "codex"
		_render()
	)
	tab_hb.add_child(tab_intel_btn)

	tab_bestiary_btn = Button.new()
	tab_bestiary_btn.custom_minimum_size = Vector2(0, 32)
	tab_bestiary_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_bestiary_btn.add_theme_font_size_override("font_size", 10)
	tab_bestiary_btn.pressed.connect(func():
		SoundFX.play("click")
		_mode = "bestiary"
		_render()
	)
	tab_hb.add_child(tab_bestiary_btn)

	tab_arsenal_btn = Button.new()
	tab_arsenal_btn.custom_minimum_size = Vector2(0, 32)
	tab_arsenal_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_arsenal_btn.add_theme_font_size_override("font_size", 10)
	tab_arsenal_btn.pressed.connect(func():
		SoundFX.play("click")
		_mode = "arsenal"
		_render()
	)
	tab_hb.add_child(tab_arsenal_btn)

	tab_medals_btn = Button.new()
	tab_medals_btn.custom_minimum_size = Vector2(0, 32)
	tab_medals_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_medals_btn.add_theme_font_size_override("font_size", 10)
	tab_medals_btn.pressed.connect(func():
		SoundFX.play("click")
		_mode = "medals"
		_render()
	)
	tab_hb.add_child(tab_medals_btn)

	var bold_f: Font = UITheme.bold_font()
	for tab_btn: Button in [tab_story_btn, tab_intel_btn, tab_bestiary_btn, tab_arsenal_btn, tab_medals_btn]:
		if bold_f:
			tab_btn.add_theme_font_override("font", bold_f)
		tab_btn.clip_text = true
		tab_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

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
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	codex_split.add_child(list_scroll)

	codex_list = VBoxContainer.new()
	codex_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	codex_list.add_theme_constant_override("separation", 6)
	list_scroll.add_child(codex_list)

	codex_detail_panel = PanelContainer.new()
	codex_detail_panel.name = "CodexDetailPanel"
	codex_detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	codex_detail_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var codex_detail_sb: StyleBoxFlat = UITheme.make_panel(Color(0.09, 0.13, 0.20, 0.99), Color("#38BDF8", 0.45), 6, 1)
	codex_detail_sb.shadow_size = 4
	codex_detail_panel.add_theme_stylebox_override("panel", codex_detail_sb)
	codex_split.add_child(codex_detail_panel)

	var detail_vb := VBoxContainer.new()
	detail_vb.add_theme_constant_override("separation", 8)
	codex_detail_panel.add_child(detail_vb)

	var detail_head := HBoxContainer.new()
	detail_head.add_theme_constant_override("separation", 10)
	detail_vb.add_child(detail_head)

	codex_portrait_frame = PanelContainer.new()
	codex_portrait_frame.custom_minimum_size = Vector2(56, 56)
	codex_portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var cp_sb := StyleBoxFlat.new()
	cp_sb.bg_color = Color("#0B111A")
	cp_sb.border_color = UITheme.CYAN
	cp_sb.set_border_width_all(1)
	cp_sb.set_corner_radius_all(6)
	cp_sb.set_content_margin_all(2)
	codex_portrait_frame.add_theme_stylebox_override("panel", cp_sb)
	detail_head.add_child(codex_portrait_frame)

	codex_portrait = TextureRect.new()
	codex_portrait.custom_minimum_size = Vector2(52, 52)
	codex_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	codex_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	codex_portrait_frame.add_child(codex_portrait)

	codex_detail_title = Label.new()
	codex_detail_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	codex_detail_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	codex_detail_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_label(codex_detail_title, true, 15, UITheme.CYAN)
	detail_head.add_child(codex_detail_title)

	medal_banner_box = PanelContainer.new()
	medal_banner_box.name = "MedalCrestBanner"
	medal_banner_box.visible = false
	var mb_sb := StyleBoxFlat.new()
	mb_sb.bg_color = Color(0.11, 0.09, 0.04, 0.92)
	mb_sb.border_color = UITheme.AMBER
	mb_sb.set_border_width_all(2)
	mb_sb.set_corner_radius_all(6)
	mb_sb.content_margin_left = 10
	mb_sb.content_margin_right = 10
	mb_sb.content_margin_top = 6
	mb_sb.content_margin_bottom = 6
	medal_banner_box.add_theme_stylebox_override("panel", mb_sb)
	detail_vb.add_child(medal_banner_box)

	var mb_hb := HBoxContainer.new()
	mb_hb.add_theme_constant_override("separation", 10)
	mb_hb.alignment = BoxContainer.ALIGNMENT_BEGIN
	medal_banner_box.add_child(mb_hb)

	medal_crest_canvas = Control.new()
	medal_crest_canvas.name = "MedalCrestCanvas"
	medal_crest_canvas.custom_minimum_size = Vector2(46, 48)
	medal_crest_canvas.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	medal_crest_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	medal_crest_canvas.draw.connect(_draw_medal_crest)
	mb_hb.add_child(medal_crest_canvas)

	medal_reward_lbl = Label.new()
	medal_reward_lbl.name = "MedalRewardHighlight"
	medal_reward_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	medal_reward_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	medal_reward_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_label(medal_reward_lbl, true, 17, Color("#FEF08A"))
	medal_reward_lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.07, 0.90))
	medal_reward_lbl.add_theme_constant_override("outline_size", 2)
	mb_hb.add_child(medal_reward_lbl)

	var detail_body_scroll := ScrollContainer.new()
	detail_body_scroll.name = "CodexDetailBodyScroll"
	detail_body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_body_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_body_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_vb.add_child(detail_body_scroll)

	codex_detail_body = Label.new()
	codex_detail_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	codex_detail_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	codex_detail_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_label(codex_detail_body, false, 15, UITheme.TEXT)
	detail_body_scroll.add_child(codex_detail_body)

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
	var is_lab := GameData.selected_district == "quarantine_lab"
	var zone_en: String = "Sector 12 Cryo Lab" if is_lab else ("Sector 9 Industrial Yard" if is_ind else "Sector 7")
	var zone_vi: String = "Khu 12 Phòng Thí Nghiệm" if is_lab else ("Khu 9 Xưởng Công Nghiệp" if is_ind else "Khu 7")
	var boss_en := "Cryo-Stalker Zero" if is_lab else ("Armored Juggernaut" if is_ind else "Apex Bio-Titan")
	var boss_vi := "Cryo-Stalker Số 0" if is_lab else ("Juggernaut Giáp Thép" if is_ind else "Quái Vật Bio-Titan")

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

func _intro_slides_for_district() -> Array[Dictionary]:
	if GameData.selected_district == "industrial_yard":
		return INTRO_SLIDES_INDUSTRIAL.duplicate()
	if GameData.selected_district == "quarantine_lab":
		return INTRO_SLIDES_LAB.duplicate()
	return INTRO_SLIDES_SECTOR_7.duplicate()

func show_intro() -> void:
	AdManager.notify_gameplay_stop()
	_is_intro = true
	_from_pause = false
	_mode = "story"
	_slides = _intro_slides_for_district()
	_idx = 0
	visible = true
	_render()
	if is_instance_valid(next_btn) and next_btn.visible:
		next_btn.grab_focus()
	elif is_instance_valid(skip_btn):
		skip_btn.grab_focus()

func show_intel_codex(from_pause: bool = false, start_mode: String = "codex") -> void:
	_is_intro = false
	_from_pause = from_pause
	_mode = start_mode if start_mode in ["codex", "bestiary", "arsenal", "medals"] else "codex"
	if _slides.is_empty():
		_slides = _intro_slides_for_district()
	_selected_log_idx = clampi(_selected_log_idx, 0, maxi(0, GameData.INTEL_LOGS.size() - 1))
	visible = true
	_render()
	if is_instance_valid(skip_btn):
		skip_btn.grab_focus()

func show_epilogue() -> void:
	AdManager.notify_gameplay_stop()
	_is_intro = false
	_from_pause = false
	_mode = "story"
	_slides = _build_epilogue_slides()
	_idx = 0
	visible = true
	_render()
	if is_instance_valid(next_btn) and next_btn.visible:
		next_btn.grab_focus()
	elif is_instance_valid(skip_btn):
		skip_btn.grab_focus()

func _render() -> void:
	var unlocked_count := GameData.unlocked_intel_logs.size()
	var total_count := GameData.INTEL_LOGS.size()
	tab_story_btn.text = GameData.t("BRIEFING", "TÓM TẮT")
	tab_intel_btn.text = GameData.t("INTEL (%d/%d)", "TÌNH BÁO (%d/%d)") % [unlocked_count, total_count]
	tab_bestiary_btn.text = GameData.t("BESTIARY (%d)", "QUÁI VẬT (%d)") % GameData.BESTIARY_DATA.size()
	tab_arsenal_btn.text = GameData.t("ARSENAL & CREW", "VŨ KHÍ & ĐỘI")
	tab_medals_btn.text = GameData.t("MEDALS (%d/%d)", "HUY CHƯƠNG (%d/%d)") % [GameData.unlocked_medals.size(), GameData.FIELD_MEDALS.size()]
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
	UITheme.style_button(
		tab_bestiary_btn,
		Color("#1E293B") if _mode == "bestiary" else UITheme.CARD_BG,
		UITheme.CRIMSON if _mode == "bestiary" else UITheme.BORDER,
		UITheme.CRIMSON if _mode == "bestiary" else UITheme.MUTED
	)
	UITheme.style_button(
		tab_arsenal_btn,
		Color("#1E293B") if _mode == "arsenal" else UITheme.CARD_BG,
		UITheme.GREEN if _mode == "arsenal" else UITheme.BORDER,
		UITheme.GREEN if _mode == "arsenal" else UITheme.MUTED
	)
	UITheme.style_button(
		tab_medals_btn,
		Color("#1E293B") if _mode == "medals" else UITheme.CARD_BG,
		UITheme.AMBER if _mode == "medals" else UITheme.BORDER,
		UITheme.AMBER if _mode == "medals" else UITheme.MUTED
	)
	var tab_bold_f: Font = UITheme.bold_font()
	for tab_btn: Button in [tab_story_btn, tab_intel_btn, tab_bestiary_btn, tab_arsenal_btn, tab_medals_btn]:
		if tab_bold_f:
			tab_btn.add_theme_font_override("font", tab_bold_f)
		_apply_compact_button_padding(tab_btn, 4)

	var in_codex_view := (_mode in ["codex", "bestiary", "arsenal", "medals"])
	story_box.visible = not in_codex_view
	codex_box.visible = in_codex_view

	if _mode == "codex":
		_render_codex()
		skip_btn.text = GameData.t("CLOSE", "ĐÓNG")
		next_btn.visible = false
		return
	if _mode == "bestiary":
		_render_bestiary()
		skip_btn.text = GameData.t("CLOSE", "ĐÓNG")
		next_btn.visible = false
		return
	if _mode == "arsenal":
		_render_arsenal()
		skip_btn.text = GameData.t("CLOSE", "ĐÓNG")
		next_btn.visible = false
		return
	if _mode == "medals":
		_render_medals()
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

func _apply_compact_button_padding(btn: Button, pad_x: int) -> void:
	if not is_instance_valid(btn):
		return
	for st: String in ["normal", "hover", "pressed", "disabled"]:
		var sb: StyleBoxFlat = btn.get_theme_stylebox(st) as StyleBoxFlat
		if sb:
			sb.content_margin_left = pad_x
			sb.content_margin_right = pad_x

func _style_codex_list_button(btn: Button) -> void:
	btn.clip_text = true
	btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_apply_compact_button_padding(btn, 8)

func _draw_medal_crest() -> void:
	if not is_instance_valid(medal_crest_canvas):
		return
	var sz: Vector2 = medal_crest_canvas.size
	var cx: float = sz.x * 0.5
	var cy_s: float = sz.y * 0.41
	var r: float = minf(sz.x * 0.44, sz.y * 0.37)
	var fill_col: Color = Color(_medal_crest_color.r * 0.28, _medal_crest_color.g * 0.26, _medal_crest_color.b * 0.20, 0.98) if _medal_crest_unlocked else Color(0.11, 0.15, 0.22, 0.94)
	var rim_col: Color = _medal_crest_color.lightened(0.18) if _medal_crest_unlocked else Color("#475569")
	var inner_rim_col: Color = Color("#FDE047", 0.78) if _medal_crest_unlocked else Color("#64748B", 0.60)
	var ribbon_base: Color = _medal_crest_color.darkened(0.24) if _medal_crest_unlocked else Color("#243041")
	var ribbon_stripe: Color = Color("#FDE047") if _medal_crest_unlocked else Color("#475569")
	var ribbon_edge: Color = _medal_crest_color.lightened(0.22) if _medal_crest_unlocked else Color("#475569")

	# Layered ribbon tails beneath the shield
	var bot_y: float = sz.y - 1.5
	var notch_y: float = sz.y - 6.0
	var left_ribbon := PackedVector2Array([
		Vector2(cx - r * 0.62, cy_s + r * 0.26),
		Vector2(cx - r * 0.12, cy_s + r * 0.46),
		Vector2(cx - r * 0.22, bot_y),
		Vector2(cx - r * 0.47, notch_y),
		Vector2(cx - r * 0.78, bot_y)
	])
	var right_ribbon := PackedVector2Array([
		Vector2(cx + r * 0.12, cy_s + r * 0.46),
		Vector2(cx + r * 0.62, cy_s + r * 0.26),
		Vector2(cx + r * 0.78, bot_y),
		Vector2(cx + r * 0.47, notch_y),
		Vector2(cx + r * 0.22, bot_y)
	])
	medal_crest_canvas.draw_colored_polygon(left_ribbon, ribbon_base)
	medal_crest_canvas.draw_colored_polygon(right_ribbon, ribbon_base)
	medal_crest_canvas.draw_line(Vector2(cx - r * 0.40, cy_s + r * 0.42), Vector2(cx - r * 0.48, notch_y - 1.0), ribbon_stripe, 2.0, true)
	medal_crest_canvas.draw_line(Vector2(cx + r * 0.40, cy_s + r * 0.42), Vector2(cx + r * 0.48, notch_y - 1.0), ribbon_stripe, 2.0, true)
	var closed_lr: PackedVector2Array = left_ribbon.duplicate()
	closed_lr.append(left_ribbon[0])
	medal_crest_canvas.draw_polyline(closed_lr, ribbon_edge, 1.2, true)
	var closed_rr: PackedVector2Array = right_ribbon.duplicate()
	closed_rr.append(right_ribbon[0])
	medal_crest_canvas.draw_polyline(closed_rr, ribbon_edge, 1.2, true)

	# Outer tactical shield crest + soft drop shadow
	var outer_pts := PackedVector2Array([
		Vector2(cx, cy_s - r),
		Vector2(cx + r * 0.80, cy_s - r * 0.48),
		Vector2(cx + r * 0.78, cy_s + r * 0.30),
		Vector2(cx, cy_s + r),
		Vector2(cx - r * 0.78, cy_s + r * 0.30),
		Vector2(cx - r * 0.80, cy_s - r * 0.48)
	])
	var shadow_off := Vector2(1.5, 2.0)
	var shadow_pts := PackedVector2Array()
	for pt: Vector2 in outer_pts:
		shadow_pts.append(pt + shadow_off)
	medal_crest_canvas.draw_colored_polygon(shadow_pts, Color(0.0, 0.0, 0.0, 0.45))

	medal_crest_canvas.draw_colored_polygon(outer_pts, fill_col)

	# Diagonal metallic sheen band across upper-left shield half
	var sheen_col: Color = Color(1.0, 1.0, 1.0, 0.14) if _medal_crest_unlocked else Color(1.0, 1.0, 1.0, 0.06)
	var sheen_pts := PackedVector2Array([
		Vector2(cx, cy_s - r * 0.92),
		Vector2(cx + r * 0.34, cy_s - r * 0.70),
		Vector2(cx - r * 0.70, cy_s + r * 0.24),
		Vector2(cx - r * 0.74, cy_s - r * 0.44)
	])
	medal_crest_canvas.draw_colored_polygon(sheen_pts, sheen_col)

	var closed_outer: PackedVector2Array = outer_pts.duplicate()
	closed_outer.append(outer_pts[0])
	medal_crest_canvas.draw_polyline(closed_outer, rim_col, 2.2, true)

	# Flanking laurel-wreath arc strokes on lower left/right rim of unlocked medals
	if _medal_crest_unlocked:
		var laurel_col := Color("#FDE047", 0.72)
		var laurel_r: float = r * 1.02
		medal_crest_canvas.draw_arc(Vector2(cx, cy_s + r * 0.04), laurel_r, deg_to_rad(118.0), deg_to_rad(172.0), 10, laurel_col, 1.5, true)
		medal_crest_canvas.draw_arc(Vector2(cx, cy_s + r * 0.04), laurel_r, deg_to_rad(8.0), deg_to_rad(62.0), 10, laurel_col, 1.5, true)
		for l_deg: float in [128.0, 146.0, 164.0]:
			var rad_l: float = deg_to_rad(l_deg)
			var base_l := Vector2(cx, cy_s + r * 0.04) + Vector2(cos(rad_l), sin(rad_l)) * laurel_r
			var tip_l := base_l + Vector2(cos(rad_l - 0.55), sin(rad_l - 0.55)) * 3.0
			medal_crest_canvas.draw_line(base_l, tip_l, laurel_col, 1.1, true)
		for r_deg: float in [16.0, 34.0, 52.0]:
			var rad_r: float = deg_to_rad(r_deg)
			var base_r := Vector2(cx, cy_s + r * 0.04) + Vector2(cos(rad_r), sin(rad_r)) * laurel_r
			var tip_r := base_r + Vector2(cos(rad_r + 0.55), sin(rad_r + 0.55)) * 3.0
			medal_crest_canvas.draw_line(base_r, tip_r, laurel_col, 1.1, true)

	var br: float = r * 0.78
	var bevel_pts := PackedVector2Array([
		Vector2(cx, cy_s - br),
		Vector2(cx + br * 0.78, cy_s - br * 0.46),
		Vector2(cx + br * 0.76, cy_s + br * 0.28),
		Vector2(cx, cy_s + br),
		Vector2(cx - br * 0.76, cy_s + br * 0.28),
		Vector2(cx - br * 0.78, cy_s - br * 0.46)
	])
	var closed_bevel: PackedVector2Array = bevel_pts.duplicate()
	closed_bevel.append(bevel_pts[0])
	medal_crest_canvas.draw_polyline(closed_bevel, inner_rim_col, 1.3, true)

	# Secondary inner bevel highlight ring for crisp crest depth
	var ir_ring: float = r * 0.67
	var inner_ring_pts := PackedVector2Array([
		Vector2(cx, cy_s - ir_ring),
		Vector2(cx + ir_ring * 0.77, cy_s - ir_ring * 0.45),
		Vector2(cx + ir_ring * 0.75, cy_s + ir_ring * 0.27),
		Vector2(cx, cy_s + ir_ring),
		Vector2(cx - ir_ring * 0.75, cy_s + ir_ring * 0.27),
		Vector2(cx - ir_ring * 0.77, cy_s - ir_ring * 0.45)
	])
	var closed_inner_ring: PackedVector2Array = inner_ring_pts.duplicate()
	closed_inner_ring.append(inner_ring_pts[0])
	var highlight_ring_col: Color = Color("#FFFBEB", 0.72) if _medal_crest_unlocked else Color("#94A3B8", 0.48)
	medal_crest_canvas.draw_polyline(closed_inner_ring, highlight_ring_col, 1.0, true)

	# 4 tiny metallic corner rivets at shield shoulders/flanks
	var rivet_col: Color = Color("#E2E8F0", 0.90) if _medal_crest_unlocked else Color("#64748B", 0.75)
	var rivet_hi: Color = Color("#FFFBEB", 0.95) if _medal_crest_unlocked else Color("#94A3B8", 0.65)
	var rivet_positions: Array[Vector2] = [
		Vector2(cx - r * 0.64, cy_s - r * 0.36),
		Vector2(cx + r * 0.64, cy_s - r * 0.36),
		Vector2(cx - r * 0.61, cy_s + r * 0.22),
		Vector2(cx + r * 0.61, cy_s + r * 0.22)
	]
	for rv: Vector2 in rivet_positions:
		medal_crest_canvas.draw_circle(rv, 1.35, rivet_col)
		medal_crest_canvas.draw_circle(rv + Vector2(-0.35, -0.35), 0.55, rivet_hi)

	# Category-specific central emblem based on _medal_crest_id
	var emb_hi: Color = Color("#FEF08A") if _medal_crest_unlocked else Color("#94A3B8")
	var emb_lo: Color = _medal_crest_color.lightened(0.08) if _medal_crest_unlocked else Color("#64748B")
	var emb_edge: Color = Color("#FFFBEB", 0.85) if _medal_crest_unlocked else Color("#CBD5E1", 0.55)
	var mid: String = _medal_crest_id

	if mid in ["first_blood", "streak_breaker", "elite_slayer", "stomp_master", "bounty_hunter", "master_operator"]:
		# Combat / Streak / Stomp: Crossed blades + tactical chevron
		var bl: float = r * 0.48
		medal_crest_canvas.draw_line(Vector2(cx - bl, cy_s - bl * 0.85), Vector2(cx + bl, cy_s + bl * 0.85), emb_lo, 2.4, true)
		medal_crest_canvas.draw_line(Vector2(cx + bl, cy_s - bl * 0.85), Vector2(cx - bl, cy_s + bl * 0.85), emb_hi, 2.4, true)
		medal_crest_canvas.draw_line(Vector2(cx - bl * 0.82, cy_s - bl * 0.72), Vector2(cx + bl * 0.82, cy_s + bl * 0.72), emb_edge, 1.0, true)
		medal_crest_canvas.draw_line(Vector2(cx + bl * 0.82, cy_s - bl * 0.72), Vector2(cx - bl * 0.82, cy_s + bl * 0.72), emb_edge, 1.0, true)
		var chev := PackedVector2Array([
			Vector2(cx - r * 0.34, cy_s + r * 0.36),
			Vector2(cx, cy_s + r * 0.08),
			Vector2(cx + r * 0.34, cy_s + r * 0.36)
		])
		medal_crest_canvas.draw_polyline(chev, emb_hi, 2.0, true)
		medal_crest_canvas.draw_circle(Vector2(cx, cy_s - r * 0.06), r * 0.14, emb_hi)
		medal_crest_canvas.draw_arc(Vector2(cx, cy_s - r * 0.06), r * 0.14, 0.0, TAU, 10, emb_edge, 0.9, true)
	elif mid in ["titan_slayer", "juggernaut_breaker", "cryo_hunter", "apex_conqueror", "dawn_survivor", "endless_legend"]:
		# Boss / Extraction / Conquest: 3-peak crown + faceted gem center
		var cw: float = r * 0.50
		var ch: float = r * 0.36
		var crown_pts := PackedVector2Array([
			Vector2(cx - cw * 0.82, cy_s + ch * 0.85),
			Vector2(cx - cw, cy_s - ch * 0.45),
			Vector2(cx - cw * 0.38, cy_s + ch * 0.08),
			Vector2(cx, cy_s - ch * 0.98),
			Vector2(cx + cw * 0.38, cy_s + ch * 0.08),
			Vector2(cx + cw, cy_s - ch * 0.45),
			Vector2(cx + cw * 0.82, cy_s + ch * 0.85)
		])
		medal_crest_canvas.draw_colored_polygon(crown_pts, emb_hi)
		var crown_band := PackedVector2Array([
			Vector2(cx - cw * 0.82, cy_s + ch * 0.85),
			Vector2(cx + cw * 0.82, cy_s + ch * 0.85),
			Vector2(cx + cw * 0.86, cy_s + ch * 0.42),
			Vector2(cx - cw * 0.86, cy_s + ch * 0.42)
		])
		medal_crest_canvas.draw_colored_polygon(crown_band, emb_lo)
		var closed_crown: PackedVector2Array = crown_pts.duplicate()
		closed_crown.append(crown_pts[0])
		medal_crest_canvas.draw_polyline(closed_crown, emb_edge, 1.1, true)
		var gem_r: float = r * 0.15
		var gem_pts := PackedVector2Array([
			Vector2(cx, cy_s + ch * 0.12 - gem_r),
			Vector2(cx + gem_r, cy_s + ch * 0.12),
			Vector2(cx, cy_s + ch * 0.12 + gem_r),
			Vector2(cx - gem_r, cy_s + ch * 0.12)
		])
		medal_crest_canvas.draw_colored_polygon(gem_pts, Color("#38BDF8") if _medal_crest_unlocked else Color("#CBD5E1"))
		var closed_gem: PackedVector2Array = gem_pts.duplicate()
		closed_gem.append(gem_pts[0])
		medal_crest_canvas.draw_polyline(closed_gem, emb_edge, 0.9, true)
	elif mid in ["barricade_eng", "squad_savior", "master_smith", "supply_raider"]:
		# Defense / Rescue / Supply / Craft: Crenellated fortress wall + tactical cross/diamond core
		var fw: float = r * 0.46
		var fh: float = r * 0.42
		var wall_pts := PackedVector2Array([
			Vector2(cx - fw, cy_s + fh * 0.88),
			Vector2(cx - fw, cy_s - fh * 0.65),
			Vector2(cx - fw * 0.48, cy_s - fh * 0.65),
			Vector2(cx - fw * 0.48, cy_s - fh * 0.22),
			Vector2(cx - fw * 0.20, cy_s - fh * 0.22),
			Vector2(cx - fw * 0.20, cy_s - fh * 0.65),
			Vector2(cx + fw * 0.20, cy_s - fh * 0.65),
			Vector2(cx + fw * 0.20, cy_s - fh * 0.22),
			Vector2(cx + fw * 0.48, cy_s - fh * 0.22),
			Vector2(cx + fw * 0.48, cy_s - fh * 0.65),
			Vector2(cx + fw, cy_s - fh * 0.65),
			Vector2(cx + fw, cy_s + fh * 0.88)
		])
		medal_crest_canvas.draw_colored_polygon(wall_pts, emb_lo)
		var closed_wall: PackedVector2Array = wall_pts.duplicate()
		closed_wall.append(wall_pts[0])
		medal_crest_canvas.draw_polyline(closed_wall, emb_edge, 1.1, true)
		var cross_r: float = r * 0.20
		var cross_cy: float = cy_s + fh * 0.28
		medal_crest_canvas.draw_line(Vector2(cx - cross_r, cross_cy), Vector2(cx + cross_r, cross_cy), emb_hi, 2.4, true)
		medal_crest_canvas.draw_line(Vector2(cx, cross_cy - cross_r), Vector2(cx, cross_cy + cross_r), emb_hi, 2.4, true)
	elif mid in ["acid_alchemist", "storm_walker", "thermal_alchemist", "thermal_master", "demolition_expert", "mutator_veteran", "trap_master"]:
		# Elemental / Hazard / Mutator / Demolition: Hazard diamond + lightning bolt
		var dr: float = r * 0.54
		var dia_pts := PackedVector2Array([
			Vector2(cx, cy_s - dr),
			Vector2(cx + dr * 0.86, cy_s),
			Vector2(cx, cy_s + dr),
			Vector2(cx - dr * 0.86, cy_s)
		])
		medal_crest_canvas.draw_colored_polygon(dia_pts, emb_lo.darkened(0.28))
		var closed_dia: PackedVector2Array = dia_pts.duplicate()
		closed_dia.append(dia_pts[0])
		medal_crest_canvas.draw_polyline(closed_dia, emb_edge, 1.2, true)
		var bolt_pts := PackedVector2Array([
			Vector2(cx + r * 0.14, cy_s - r * 0.44),
			Vector2(cx - r * 0.22, cy_s + r * 0.04),
			Vector2(cx + r * 0.04, cy_s + r * 0.04),
			Vector2(cx - r * 0.16, cy_s + r * 0.46),
			Vector2(cx + r * 0.24, cy_s - r * 0.06),
			Vector2(cx - r * 0.02, cy_s - r * 0.06)
		])
		medal_crest_canvas.draw_colored_polygon(bolt_pts, emb_hi)
		var closed_bolt: PackedVector2Array = bolt_pts.duplicate()
		closed_bolt.append(bolt_pts[0])
		medal_crest_canvas.draw_polyline(closed_bolt, emb_edge, 0.9, true)
	else:
		# Default fallback: Crisp inner beveled 4-point star emblem
		var sr: float = r * 0.60
		var ir: float = r * 0.22
		var center_pt := Vector2(cx, cy_s)
		var p_n := Vector2(cx, cy_s - sr)
		var p_ne := Vector2(cx + ir, cy_s - ir)
		var p_e := Vector2(cx + sr, cy_s)
		var p_se := Vector2(cx + ir, cy_s + ir)
		var p_s := Vector2(cx, cy_s + sr)
		var p_sw := Vector2(cx - ir, cy_s + ir)
		var p_w := Vector2(cx - sr, cy_s)
		var p_nw := Vector2(cx - ir, cy_s - ir)
		medal_crest_canvas.draw_colored_polygon(PackedVector2Array([center_pt, p_nw, p_n]), emb_hi)
		medal_crest_canvas.draw_colored_polygon(PackedVector2Array([center_pt, p_w, p_nw]), emb_hi)
		medal_crest_canvas.draw_colored_polygon(PackedVector2Array([center_pt, p_n, p_ne]), emb_hi.darkened(0.08))
		medal_crest_canvas.draw_colored_polygon(PackedVector2Array([center_pt, p_sw, p_w]), emb_hi.darkened(0.10))
		medal_crest_canvas.draw_colored_polygon(PackedVector2Array([center_pt, p_ne, p_e]), emb_lo)
		medal_crest_canvas.draw_colored_polygon(PackedVector2Array([center_pt, p_e, p_se]), emb_lo.darkened(0.16))
		medal_crest_canvas.draw_colored_polygon(PackedVector2Array([center_pt, p_se, p_s]), emb_lo.darkened(0.18))
		medal_crest_canvas.draw_colored_polygon(PackedVector2Array([center_pt, p_s, p_sw]), emb_lo)
		var star_outline := PackedVector2Array([p_n, p_ne, p_e, p_se, p_s, p_sw, p_w, p_nw, p_n])
		medal_crest_canvas.draw_polyline(star_outline, emb_edge, 1.0, true)

func _set_codex_detail_border(border_col: Color, bw: int = 1) -> void:
	if not is_instance_valid(codex_detail_panel):
		return
	var sb: StyleBoxFlat = codex_detail_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if sb != null:
		sb.border_color = border_col
		sb.set_border_width_all(bw)

func _render_codex() -> void:
	_set_codex_detail_border(UITheme.BORDER, 1)
	if is_instance_valid(medal_banner_box):
		medal_banner_box.visible = false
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
		_style_codex_list_button(btn)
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
		codex_detail_title.add_theme_color_override("font_color", UITheme.CYAN)
		codex_detail_body.text = GameData.t(str(active["body_en"]), str(active["body_vi"]))
		_set_codex_portrait_style(UITheme.CYAN, false)
		if is_instance_valid(codex_portrait):
			codex_portrait.texture = UITheme.get_codec_portrait(speaker)
			codex_portrait.modulate = Color.WHITE
	else:
		codex_detail_title.text = GameData.t("ENCRYPTED SIGNAL #%02d", "TÍN HIỆU MÃ HÓA #%02d") % (_selected_log_idx + 1)
		codex_detail_title.add_theme_color_override("font_color", UITheme.MUTED)
		var hint := GameData.t(str(active.get("hint_en", "Search landmark containers.")), str(active.get("hint_vi", "Lục soát thùng trong các địa điểm.")))
		codex_detail_body.text = GameData.t("Unlock condition: %s", "Cách mở khóa: %s") % hint
		_set_codex_portrait_style(UITheme.BORDER, false)
		if is_instance_valid(codex_portrait):
			codex_portrait.texture = UITheme.get_codec_portrait("vanguard")
			codex_portrait.modulate = Color(0.28, 0.34, 0.44, 0.65)

func _set_codex_portrait_style(border_col: Color, pixel_art: bool) -> void:
	if is_instance_valid(codex_portrait):
		codex_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if pixel_art else CanvasItem.TEXTURE_FILTER_LINEAR
		codex_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if pixel_art else TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if is_instance_valid(codex_portrait_frame):
		var sb := codex_portrait_frame.get_theme_stylebox("panel") as StyleBoxFlat
		if sb != null:
			sb.border_color = border_col

func _bestiary_portrait_texture(z_id: String) -> Texture2D:
	if z_id == "cryo_boss":
		var cryo_p := "res://assets/textures/custom/cryo_boss_spriteframes.tres"
		if ResourceLoader.exists(cryo_p):
			var sf := load(cryo_p) as SpriteFrames
			if sf != null:
				var anim := "walk_down" if sf.has_animation("walk_down") else ("walk_right" if sf.has_animation("walk_right") else "")
				if anim != "" and sf.get_frame_count(anim) > 0:
					return sf.get_frame_texture(anim, 0)
	elif z_id == "juggernaut_boss":
		var jugg_p := "res://assets/textures/juggernaut_boss.png"
		if ResourceLoader.exists(jugg_p):
			return load(jugg_p) as Texture2D
		var jugg_sf_p := "res://assets/textures/custom/juggernaut_boss_spriteframes.tres"
		if ResourceLoader.exists(jugg_sf_p):
			var sf := load(jugg_sf_p) as SpriteFrames
			if sf != null and sf.has_animation("walk_right") and sf.get_frame_count("walk_right") > 0:
				return sf.get_frame_texture("walk_right", 0)
	elif z_id in ["boss", "alpha"]:
		var nb_p := "res://assets/textures/night_boss.png"
		if ResourceLoader.exists(nb_p):
			return load(nb_p) as Texture2D
		var nb_sf_p := "res://assets/textures/custom/night_boss_spriteframes.tres"
		if ResourceLoader.exists(nb_sf_p):
			var sf := load(nb_sf_p) as SpriteFrames
			if sf != null and sf.has_animation("walk_right") and sf.get_frame_count("walk_right") > 0:
				return sf.get_frame_texture("walk_right", 0)
	var std_p := "res://assets/textures/zombie_%s.png" % z_id
	if ResourceLoader.exists(std_p):
		return load(std_p) as Texture2D
	return UITheme.get_codec_portrait("vanguard")

func _clear_codex_list() -> void:
	for child in codex_list.get_children():
		codex_list.remove_child(child)
		child.queue_free()

func _render_bestiary() -> void:
	_set_codex_detail_border(UITheme.BORDER, 1)
	if is_instance_valid(medal_banner_box):
		medal_banner_box.visible = false
	_clear_codex_list()
	_selected_bestiary_idx = clampi(_selected_bestiary_idx, 0, maxi(0, GameData.BESTIARY_DATA.size() - 1))
	for i in range(GameData.BESTIARY_DATA.size()):
		var entry: Dictionary = GameData.BESTIARY_DATA[i]
		var z_id := str(entry["id"])
		var kills := int(GameData.zombie_kills_by_kind.get(z_id, 0))
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 32)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", 11)
		btn.text = "%s  [%d]" % [GameData.t(str(entry["title_en"]), str(entry["title_vi"])), kills]
		var sel := (i == _selected_bestiary_idx)
		var accent := Color(str(entry.get("color", "#EF4444")))
		UITheme.style_button(btn, Color("#1E293B") if sel else UITheme.CARD_BG, accent if sel else UITheme.BORDER, accent if sel else UITheme.TEXT)
		_style_codex_list_button(btn)
		var cap_i := i
		btn.pressed.connect(func():
			SoundFX.play("click")
			_selected_bestiary_idx = cap_i
			_render_bestiary()
		)
		codex_list.add_child(btn)

	var active: Dictionary = GameData.BESTIARY_DATA[_selected_bestiary_idx]
	var aid := str(active["id"])
	var akills := int(GameData.zombie_kills_by_kind.get(aid, 0))
	var accent_c := Color(str(active.get("color", "#EF4444")))
	codex_detail_title.text = "%s — %s" % [GameData.t(str(active["title_en"]), str(active["title_vi"])), GameData.t(str(active["role_en"]), str(active["role_vi"]))]
	codex_detail_title.add_theme_color_override("font_color", accent_c)
	codex_detail_body.text = GameData.t(
		"HP: %d  |  SPEED: %d  |  DMG: %d  |  ELIMINATED: %d\n\nTACTICAL NOTE:\n%s",
		"MÁU: %d  |  TỐC ĐỘ: %d  |  SÁT THƯƠNG: %d  |  ĐÃ HẠ: %d\n\nCHIẾN THUẬT:\n%s"
	) % [int(active["hp"]), int(active["speed"]), int(active["dmg"]), akills, GameData.t(str(active["tip_en"]), str(active["tip_vi"]))]
	_set_codex_portrait_style(accent_c, true)
	if is_instance_valid(codex_portrait):
		codex_portrait.texture = _bestiary_portrait_texture(aid)
		codex_portrait.modulate = Color.WHITE

func _render_arsenal() -> void:
	_set_codex_detail_border(UITheme.BORDER, 1)
	if is_instance_valid(medal_banner_box):
		medal_banner_box.visible = false
	_clear_codex_list()
	var entries: Array[Dictionary] = []
	for wid in GameData.WEAPONS.keys():
		var w: Dictionary = GameData.WEAPONS[wid]
		entries.append({"kind": "weapon", "id": str(wid), "data": w})
	for sid in [
		{"id": "vance", "name_en": "CREW: DR. VANCE", "name_vi": "ĐỘI: BS. VANCE", "desc_en": "+2.0 HP/s indoor triage regen & +25% heal effectiveness.", "desc_vi": "+2.0 hồi máu/s trong nhà & +25% hiệu quả băng gạc.", "col": "#38BDF8"},
		{"id": "ash", "name_en": "CREW: ASH", "name_vi": "ĐỘI: ASH", "desc_en": "+20% firearm reload speed & +15% ballistic damage.", "desc_vi": "+20% tốc độ nạp đạn & +15% sát thương súng.", "col": "#F59E0B"},
		{"id": "kuro", "name_en": "CREW: KURO", "name_vi": "ĐỘI: KURO", "desc_en": "+30% melee & throwable power plus +20% scrap scavenge.", "desc_vi": "+30% cận chiến & chất nổ cùng +20% phế liệu.", "col": "#C084FC"},
	]:
		entries.append({"kind": "crew", "id": str(sid["id"]), "data": sid})
	for oid: String in ["swat", "scout", "pyro", "medic"]:
		var op_d: Dictionary = GameData.OPERATORS[oid] as Dictionary
		entries.append({"kind": "operator", "id": oid, "data": op_d})
	_selected_arsenal_idx = clampi(_selected_arsenal_idx, 0, maxi(0, entries.size() - 1))
	for i in range(entries.size()):
		var item := entries[i]
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 30)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", 11)
		if item["kind"] == "weapon":
			var w: Dictionary = item["data"]
			btn.text = GameData.t(str(w["name_en"]), str(w["name_vi"]))
		elif item["kind"] == "operator":
			var op_e: Dictionary = item["data"] as Dictionary
			var r_lbl: String = GameData.get_operator_rank_label(str(item["id"]))
			btn.text = "%s%s" % [GameData.t(str(op_e["role_en"]), str(op_e["role_vi"])), (" [R %s]" % r_lbl) if not r_lbl.is_empty() else ""]
		else:
			var c: Dictionary = item["data"]
			btn.text = GameData.t(str(c["name_en"]), str(c["name_vi"]))
		var sel := (i == _selected_arsenal_idx)
		var col := UITheme.GREEN if item["kind"] == "weapon" else (UITheme.AMBER if item["kind"] == "operator" else Color(str(item["data"]["col"])))
		UITheme.style_button(btn, Color("#1E293B") if sel else UITheme.CARD_BG, col if sel else UITheme.BORDER, col if sel else UITheme.TEXT)
		_style_codex_list_button(btn)
		var cap_i := i
		btn.pressed.connect(func():
			SoundFX.play("click")
			_selected_arsenal_idx = cap_i
			_render_arsenal()
		)
		codex_list.add_child(btn)

	var sel_item := entries[_selected_arsenal_idx]
	if sel_item["kind"] == "weapon":
		var w: Dictionary = sel_item["data"]
		var dmg := int(w["damage"]) * int(w.get("pellets", 1))
		var rof := 1.0 / maxf(0.05, float(w["cooldown"]))
		codex_detail_title.text = GameData.t(str(w["name_en"]), str(w["name_vi"])).to_upper()
		codex_detail_title.add_theme_color_override("font_color", UITheme.GREEN)
		var mode_raw: String = str(w.get("mode", "ranged")).to_lower()
		var mode_lbl: String = GameData.t("MELEE", "CẬN CHIẾN") if mode_raw == "melee" else GameData.t("RANGED", "TẦM XA")
		codex_detail_body.text = GameData.t(
			"TYPE: %s  |  DAMAGE: %d  |  FIRE RATE: %.1f/s  |  PIERCE: %d\nSHOP VALUE: %d SCRAP  |  AIRDROP EXCLUSIVE: %s",
			"LOẠI: %s  |  SÁT THƯƠNG: %d  |  TỐC ĐỘ BẮN: %.1f/s  |  XUYÊN: %d\nGIÁ TRỊ: %d PHẾ LIỆU  |  CHỈ RƠI TỪ THÙNG TIẾP TẾ: %s"
		) % [
			mode_lbl, dmg, rof, int(w.get("pierce", 1)),
			int(w.get("price", 0)), GameData.t("YES" if bool(w.get("airdrop_only", false)) else "NO", "CÓ" if bool(w.get("airdrop_only", false)) else "KHÔNG")
		]
		_set_codex_portrait_style(UITheme.GREEN, true)
		if is_instance_valid(codex_portrait):
			var wtex_p := str(w.get("texture", ""))
			codex_portrait.texture = load(wtex_p) if ResourceLoader.exists(wtex_p) else UITheme.get_codec_portrait("swat")
			codex_portrait.modulate = Color.WHITE
	elif sel_item["kind"] == "operator":
		var oid: String = str(sel_item["id"])
		var op_d: Dictionary = sel_item["data"] as Dictionary
		var st: Dictionary = GameData.ensure_operator_stats(oid)
		var op_rank_i: int = GameData.get_operator_mastery_rank(oid)
		var op_rank_s: String = GameData.get_operator_rank_label(oid)
		var rank_tag: String = ("RANK " + op_rank_s) if op_rank_i > 0 else GameData.t("UNRANKED", "CHƯA XẾP")
		codex_detail_title.text = "%s (%s)" % [str(op_d.get("name", oid.to_upper())).to_upper(), rank_tag]
		codex_detail_title.add_theme_color_override("font_color", UITheme.AMBER)
		codex_detail_body.text = GameData.t(
			"%s\nCAREER: RANK %d/5  |  KILLS: %d  |  BEST WAVE: %d  |  EXTRACTIONS: %d",
			"%s\nTHÀNH TÍCH: HẠNG %d/5  |  DIỆT: %d  |  ĐỢT CAO NHẤT: %d  |  THOÁT HIỂM: %d"
		) % [
			GameData.t(str(op_d["desc_en"]), str(op_d["desc_vi"])),
			op_rank_i,
			int(st.get("kills", 0)),
			int(st.get("best_wave", 0)),
			int(st.get("extractions", 0)),
		]
		if GameData.has_method("get_operator_mastery_bonus_text"):
			var mastery_txt: String = str(GameData.call("get_operator_mastery_bonus_text", oid))
			if not mastery_txt.is_empty():
				codex_detail_body.text += "\n" + GameData.t("MASTERY: %s", "TINH THÔNG: %s") % mastery_txt
		_set_codex_portrait_style(UITheme.AMBER, false)
		if is_instance_valid(codex_portrait):
			codex_portrait.texture = UITheme.get_codec_portrait(oid)
			codex_portrait.modulate = Color.WHITE
	else:
		var c: Dictionary = sel_item["data"]
		var saved_flag := bool(GameData.rescued_survivors.get(str(c["id"]), false))
		codex_detail_title.text = "%s (%s)" % [GameData.t(str(c["name_en"]), str(c["name_vi"])), GameData.t("RESCUED" if saved_flag else "FIELD RESCUE", "ĐÃ CỨU" if saved_flag else "CẦN GIẢI CỨU")]
		codex_detail_title.add_theme_color_override("font_color", Color(str(c["col"])))
		codex_detail_body.text = GameData.t(str(c["desc_en"]), str(c["desc_vi"]))
		_set_codex_portrait_style(Color(str(c["col"])), false)
		if is_instance_valid(codex_portrait):
			codex_portrait.texture = UITheme.get_codec_portrait(str(c["id"]))
			codex_portrait.modulate = Color.WHITE

func _render_medals() -> void:
	_clear_codex_list()
	if GameData.FIELD_MEDALS.is_empty():
		codex_detail_title.text = ""
		codex_detail_body.text = ""
		return
	_selected_medal_idx = clampi(_selected_medal_idx, 0, GameData.FIELD_MEDALS.size() - 1)
	for i in range(GameData.FIELD_MEDALS.size()):
		var medal: Dictionary = GameData.FIELD_MEDALS[i]
		var medal_id := str(medal["id"])
		var unlocked := medal_id in GameData.unlocked_medals
		var col := Color(str(medal.get("color", "#F59E0B")))
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 30)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", 11)
		if UITheme.bold_font():
			btn.add_theme_font_override("font", UITheme.bold_font())
		var badge: String = "[+] " if unlocked else "[-] "
		btn.text = badge + GameData.t(str(medal["title_en"]), str(medal["title_vi"]))
		var sel: bool = (i == _selected_medal_idx)
		var btn_bg: Color = Color("#1E293B") if sel else (Color(col.r * 0.14, col.g * 0.14, col.b * 0.14, 0.94) if unlocked else Color(0.10, 0.14, 0.21, 0.94))
		var btn_border: Color = col if sel else (col.darkened(0.25) if unlocked else Color("#334155"))
		var btn_fg: Color = UITheme.TEXT if sel else (col.lightened(0.32) if unlocked else Color("#CBD5E1"))
		UITheme.style_button(btn, btn_bg, btn_border, btn_fg)
		_style_codex_list_button(btn)
		var cap_i := i
		btn.pressed.connect(func():
			SoundFX.play("click")
			_selected_medal_idx = cap_i
			_render_medals()
		)
		codex_list.add_child(btn)

	var active: Dictionary = GameData.FIELD_MEDALS[_selected_medal_idx]
	var active_id: String = str(active["id"])
	var active_unlocked: bool = active_id in GameData.unlocked_medals
	var active_col: Color = Color(str(active.get("color", "#F59E0B")))
	var reward_val: int = int(active.get("reward", 20))
	var status_tag: String = GameData.t("EARNED", "ĐÃ ĐẠT") if active_unlocked else GameData.t("LOCKED", "CHƯA MỞ")
	_set_codex_detail_border(Color("#F59E0B", 0.78) if active_unlocked else Color("#38BDF8", 0.65), 2)
	codex_detail_title.text = "%s  [%s]" % [GameData.t(str(active["title_en"]), str(active["title_vi"])).to_upper(), status_tag]
	codex_detail_title.add_theme_color_override("font_color", active_col if active_unlocked else Color("#CBD5E1"))
	if is_instance_valid(medal_banner_box):
		medal_banner_box.visible = true
		var mb_sb: StyleBoxFlat = medal_banner_box.get_theme_stylebox("panel") as StyleBoxFlat
		if mb_sb:
			mb_sb.border_color = active_col if active_unlocked else Color("#475569")
			mb_sb.bg_color = Color(active_col.r * 0.16, active_col.g * 0.14, active_col.b * 0.08, 0.94) if active_unlocked else Color(0.10, 0.14, 0.21, 0.94)
		_medal_crest_id = active_id
		_medal_crest_color = active_col
		_medal_crest_unlocked = active_unlocked
		if is_instance_valid(medal_crest_canvas):
			medal_crest_canvas.queue_redraw()
		if is_instance_valid(medal_reward_lbl):
			var state_suffix: String = GameData.t("• CREDITED", "• ĐÃ NHẬN") if active_unlocked else GameData.t("• REWARD", "• THƯỞNG")
			medal_reward_lbl.text = GameData.t("+%d META SCRAP  %s", "+%d PHẾ TRẠI  %s") % [reward_val, state_suffix]
			medal_reward_lbl.add_theme_color_override("font_color", Color("#FEF08A") if active_unlocked else Color("#E2E8F0"))
	codex_detail_body.text = GameData.t(
		"OBJECTIVE: %s\nREWARD: +%d META SCRAP\nSTATUS: %s (%d / %d FIELD MEDALS EARNED)",
		"MỤC TIÊU: %s\nPHẦN THƯỞNG: +%d PHẾ TRẠI\nTRẠNG THÁI: %s (%d / %d HUY CHƯƠNG)"
	) % [
		GameData.t(str(active["desc_en"]), str(active["desc_vi"])),
		reward_val,
		GameData.t("CREDITED TO CAMP", "ĐÃ CỘNG VÀO TRẠI") if active_unlocked else GameData.t("INCOMPLETE", "CHƯA HOÀN THÀNH"),
		GameData.unlocked_medals.size(),
		GameData.FIELD_MEDALS.size()
	]
	_set_codex_portrait_style(active_col if active_unlocked else UITheme.BORDER, false)
	if is_instance_valid(codex_portrait):
		codex_portrait.texture = UITheme.get_codec_portrait(GameData.selected_operator if active_unlocked else "vanguard")
		codex_portrait.modulate = Color.WHITE if active_unlocked else Color(0.42, 0.48, 0.56, 0.78)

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
