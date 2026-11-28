class_name UITheme
extends RefCounted

## Tactical Zombie Roguelite design tokens (physical bevels, ballistic slate, clean typography).

const BG_DARK: Color = Color("#080B10")
const PANEL_BG: Color = Color("#0F141D")
const CARD_BG: Color = Color("#131A26")
const BORDER: Color = Color("#243044")
const GREEN: Color = Color("#22C55E")
const AMBER: Color = Color("#F59E0B")
const CYAN: Color = Color("#38BDF8")
const CRIMSON: Color = Color("#EF4444")
const TEXT: Color = Color("#F8FAFC")
const MUTED: Color = Color("#94A3B8")

const TIER_COLORS: Array[Color] = [
	Color("#94A3B8"), # T1 Standard
	Color("#38BDF8"), # T2 Tactical
	Color("#A855F7"), # T3 Spec-Ops
	Color("#F59E0B")  # T4 Prototype
]

static var _bold_font: Font = null
static var _reg_font: Font = null

static func bold_font() -> Font:
	if _bold_font == null and ResourceLoader.exists("res://assets/fonts/BeVietnamPro-Bold.ttf"):
		_bold_font = load("res://assets/fonts/BeVietnamPro-Bold.ttf")
	return _bold_font

static func reg_font() -> Font:
	if _reg_font == null and ResourceLoader.exists("res://assets/fonts/BeVietnamPro-Regular.ttf"):
		_reg_font = load("res://assets/fonts/BeVietnamPro-Regular.ttf")
	return _reg_font

static func make_panel(bg: Color = PANEL_BG, border: Color = BORDER, radius: int = 10, bw: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 4)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	return sb

static func make_btn(bg: Color = CARD_BG, border: Color = BORDER, radius: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 4
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb

static func style_button(btn: Button, bg: Color = CARD_BG, border: Color = BORDER, txt: Color = TEXT) -> void:
	if not btn:
		return
	if bold_font():
		btn.add_theme_font_override("font", bold_font())
	btn.add_theme_color_override("font_color", txt)
	btn.add_theme_color_override("font_hover_color", txt)
	btn.add_theme_color_override("font_pressed_color", txt)
	btn.add_theme_stylebox_override("normal", make_btn(bg, border))
	btn.add_theme_stylebox_override("hover", make_btn(bg.lightened(0.12), border.lightened(0.2)))
	var pressed := make_btn(bg.darkened(0.15), border)
	pressed.border_width_bottom = 2
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", make_btn(Color("#0A0D12"), Color("#1E293B")))
	btn.add_theme_color_override("font_disabled_color", Color("#475569"))
