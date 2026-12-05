class_name StoryModal
extends CanvasLayer

signal story_finished

var chapter_lbl: Label
var body_lbl: Label
var next_btn: Button
var skip_btn: Button

var _slides: Array[Dictionary] = []
var _idx: int = 0
var _is_intro: bool = false

const INTRO_SLIDES: Array[Dictionary] = [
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

const EPILOGUE_SLIDES: Array[Dictionary] = [
	{
		"title_en": "EXTRACTION CONFIRMED — DAWN OVER SECTOR 7",
		"title_vi": "GIẢI CỨU THÀNH CÔNG — BÌNH MINH KHU 7",
		"body_en": "The final bio-titan collapses in the rain. Over the roar of rotor blades, Vanguard Extraction locks onto your flare.\n\nYou made it out of Sector 7 alive.",
		"body_vi": "Quái vật đầu đàn gục ngã trong cơn mưa. Tiếng cánh quạt trực thăng vang lên khi Trạm Vanguard khóa trúng pháo sáng của bạn.\n\nBạn đã sống sót thoát khỏi Khu 7!"
	}
]

func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build_ui()

func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.04, 0.06, 0.88)
	add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -360
	panel.offset_right = 360
	panel.offset_top = -190
	panel.offset_bottom = 190
	panel.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.PANEL_BG, UITheme.AMBER, 12, 2))
	dim.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	panel.add_child(vb)

	chapter_lbl = Label.new()
	chapter_lbl.add_theme_font_size_override("font_size", 22)
	chapter_lbl.add_theme_color_override("font_color", UITheme.AMBER)
	if UITheme.bold_font():
		chapter_lbl.add_theme_font_override("font", UITheme.bold_font())
	vb.add_child(chapter_lbl)

	body_lbl = Label.new()
	body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_lbl.add_theme_font_size_override("font_size", 16)
	body_lbl.add_theme_color_override("font_color", UITheme.TEXT)
	vb.add_child(body_lbl)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	vb.add_child(hb)

	skip_btn = Button.new()
	skip_btn.custom_minimum_size = Vector2(120, 44)
	UITheme.style_button(skip_btn, UITheme.CARD_BG, UITheme.BORDER, UITheme.MUTED)
	skip_btn.pressed.connect(_close)
	hb.add_child(skip_btn)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(sp)

	next_btn = Button.new()
	next_btn.custom_minimum_size = Vector2(180, 44)
	UITheme.style_button(next_btn, UITheme.GREEN, Color("#15803D"), Color("#052E16"))
	next_btn.pressed.connect(_on_next)
	hb.add_child(next_btn)

func show_intro() -> void:
	AdManager.notify_gameplay_stop()
	_is_intro = true
	_slides = INTRO_SLIDES.duplicate()
	for log_entry in GameData.INTEL_LOGS:
		if str(log_entry.get("id", "")) in GameData.unlocked_intel_logs:
			_slides.append(log_entry)
	_idx = 0
	visible = true
	_render()

func show_epilogue() -> void:
	AdManager.notify_gameplay_stop()
	_is_intro = false
	_slides = EPILOGUE_SLIDES
	_idx = 0
	visible = true
	_render()

func _render() -> void:
	var s := _slides[_idx]
	chapter_lbl.text = GameData.t(s["title_en"], s["title_vi"])
	body_lbl.text = GameData.t(s["body_en"], s["body_vi"])
	skip_btn.text = GameData.t("SKIP", "BỎ QUA")
	var is_last := (_idx >= _slides.size() - 1)
	next_btn.text = GameData.t("ENTER SECTOR 7", "VÀO KHU 7") if is_last else GameData.t("NEXT", "TIẾP THEO")

func _on_next() -> void:
	SoundFX.play("powerup", 0.1, -8.0)
	if _idx < _slides.size() - 1:
		_idx += 1
		_render()
	else:
		_close()

func _close() -> void:
	visible = false
	GameData.intro_seen = true
	GameData.save_game()
	emit_signal("story_finished")
	if _is_intro:
		AdManager.notify_gameplay_start()
