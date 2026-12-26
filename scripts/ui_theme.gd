class_name UITheme
extends RefCounted

## Tactical Zombie Roguelite design tokens (physical bevels, ballistic slate, clean typography).

const BG_DARK: Color = Color("#080B10")
const PANEL_BG: Color = Color(0.059, 0.078, 0.106, 0.92) # #0F141B @ 92% alpha
const CARD_BG: Color = Color("#18212C")
const BORDER: Color = Color("#2E3D4F")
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
static var _radial_light: Texture2D = null
static var _cone_light: Texture2D = null
static var _codec_portraits: Dictionary = {}
static var _lit_textures: Dictionary = {}
static var _cropped_icons: Dictionary = {}

# Precomputed tight crop rects so WebGL never calls Texture2D.get_image() (avoids synchronous glReadPixels GPU stalls).
const ICON_CROP_RECTS: Dictionary = {
	"res://assets/textures/axe.png": Rect2(3, 2, 57, 60),
	"res://assets/textures/combat_machete.png": Rect2(5, 2, 54, 60),
	"res://assets/textures/firecracker.png": Rect2(16, 1, 32, 62),
	"res://assets/textures/frag_grenade.png": Rect2(10, 5, 44, 57),
	"res://assets/textures/gun_crossbow.png": Rect2(2, 11, 60, 41),
	"res://assets/textures/gun_flamer.png": Rect2(2, 13, 60, 38),
	"res://assets/textures/gun_flare.png": Rect2(2, 10, 60, 43),
	"res://assets/textures/gun_pistol.png": Rect2(2, 10, 60, 43),
	"res://assets/textures/gun_rifle.png": Rect2(2, 17, 60, 29),
	"res://assets/textures/gun_rpg.png": Rect2(2, 20, 60, 23),
	"res://assets/textures/gun_sawblade.png": Rect2(2, 14, 60, 36),
	"res://assets/textures/gun_sawed_off.png": Rect2(2, 19, 60, 26),
	"res://assets/textures/gun_shotgun.png": Rect2(2, 23, 60, 18),
	"res://assets/textures/gun_smg.png": Rect2(2, 9, 60, 45),
	"res://assets/textures/icon_ammo_dmg.png": Rect2(10, 6, 48, 56),
	"res://assets/textures/icon_boot.png": Rect2(0, 6, 60, 54),
	"res://assets/textures/icon_cryo_canister.png": Rect2(14, 4, 36, 54),
	"res://assets/textures/icon_emp_mine.png": Rect2(4, 4, 56, 52),
	"res://assets/textures/medkit_food.png": Rect2(0, 6, 64, 52),
	"res://assets/textures/melee_baton.png": Rect2(2, 2, 59, 60),
	"res://assets/textures/melee_knife.png": Rect2(4, 2, 56, 60),
	"res://assets/textures/molotov.png": Rect2(9, 1, 45, 62),
	"res://assets/textures/riot_shield.png": Rect2(4, 2, 25, 46),
	"res://assets/textures/tactical_gun.png": Rect2(2, 2, 26, 12)
}

static func bim_icon_path(bim_id: String) -> String:
	match bim_id:
		"molotov":
			return "res://assets/textures/molotov.png"
		"firecracker":
			return "res://assets/textures/firecracker.png"
		"cryo_grenade":
			return "res://assets/textures/icon_cryo_canister.png"
		"emp_mine":
			return "res://assets/textures/icon_emp_mine.png"
		_:
			return "res://assets/textures/frag_grenade.png"

static func cropped_icon_texture(tex: Texture2D, _pad: int = 2) -> Texture2D:
	if tex == null:
		return null
	var path: String = tex.resource_path
	if path.is_empty() or not ICON_CROP_RECTS.has(path):
		return tex
	if _cropped_icons.has(path):
		return _cropped_icons[path] as Texture2D
	var atlas := AtlasTexture.new()
	atlas.atlas = tex
	atlas.region = ICON_CROP_RECTS[path] as Rect2
	atlas.filter_clip = true
	_cropped_icons[path] = atlas
	return atlas

static func resolve_codec_portrait_id(speaker_or_id: String) -> String:
	var key := speaker_or_id.strip_edges().to_lower()
	if key in ["swat", "scout", "pyro", "medic", "vance", "ash", "kuro", "vanguard"]:
		return key
	if "vance" in key:
		return "vance"
	if "ash" in key:
		return "ash"
	if "kuro" in key:
		return "kuro"
	if "reyes" in key or "swat" in key or "police" in key:
		return "swat"
	if "scout" in key or "ranger" in key:
		return "scout"
	if "pyro" in key:
		return "pyro"
	if "medic" in key:
		return "medic"
	return "vanguard"

static func get_codec_portrait(speaker_or_id: String) -> Texture2D:
	var pid := resolve_codec_portrait_id(speaker_or_id)
	if _codec_portraits.has(pid):
		return _codec_portraits[pid] as Texture2D
	var path := "res://assets/textures/portraits/portrait_%s.webp" % pid
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		_codec_portraits[pid] = tex
		return tex
	return null

static func resolve_normal_map_path(diffuse_path: String) -> String:
	const PREFIX := "res://assets/textures/"
	if not diffuse_path.begins_with(PREFIX) or not diffuse_path.ends_with(".png"):
		return ""
	var rel := diffuse_path.substr(PREFIX.length())
	var stem := rel.substr(0, rel.length() - 4)
	return "res://assets/textures/normals/%s_n.png" % stem

static func load_lit_texture(diffuse_path: String, repeat_enabled: bool = false) -> Texture2D:
	var cache_key := "%s|%d" % [diffuse_path, 1 if repeat_enabled else 0]
	if _lit_textures.has(cache_key):
		return _lit_textures[cache_key] as Texture2D
	if not ResourceLoader.exists(diffuse_path):
		return null
	var diff_tex := load(diffuse_path) as Texture2D
	if diff_tex == null:
		return null
	var normal_path := resolve_normal_map_path(diffuse_path)
	if normal_path.is_empty() or not ResourceLoader.exists(normal_path):
		_lit_textures[cache_key] = diff_tex
		return diff_tex
	var norm_tex := load(normal_path) as Texture2D
	if norm_tex == null:
		_lit_textures[cache_key] = diff_tex
		return diff_tex
	var ct := CanvasTexture.new()
	ct.diffuse_texture = diff_tex
	ct.normal_texture = norm_tex
	ct.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ct.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED if repeat_enabled else CanvasItem.TEXTURE_REPEAT_DISABLED
	_lit_textures[cache_key] = ct
	return ct

static func diffuse_resource_path(tex: Texture2D) -> String:
	if tex == null:
		return ""
	if tex is CanvasTexture and (tex as CanvasTexture).diffuse_texture != null:
		return (tex as CanvasTexture).diffuse_texture.resource_path
	return tex.resource_path

static func bold_font() -> Font:
	if _bold_font == null and ResourceLoader.exists("res://assets/fonts/BeVietnamPro-Bold.ttf"):
		_bold_font = load("res://assets/fonts/BeVietnamPro-Bold.ttf")
	return _bold_font

static func reg_font() -> Font:
	if _reg_font == null and ResourceLoader.exists("res://assets/fonts/BeVietnamPro-Regular.ttf"):
		_reg_font = load("res://assets/fonts/BeVietnamPro-Regular.ttf")
	return _reg_font

static func radial_light_texture() -> Texture2D:
	if _radial_light:
		return _radial_light
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.65), Color(1, 1, 1, 0.24), Color(1, 1, 1, 0.03), Color(1, 1, 1, 0)])
	gradient.offsets = PackedFloat32Array([0.0, 0.25, 0.58, 0.90, 1.0])
	var texture := GradientTexture2D.new()
	texture.width = 256
	texture.height = 256
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.gradient = gradient
	_radial_light = texture
	return _radial_light

static func cone_light_texture() -> Texture2D:
	if _cone_light:
		return _cone_light
	var image := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	var center := Vector2(128.0, 128.0)
	var inner_half := deg_to_rad(28.0)
	var outer_half := deg_to_rad(42.0)
	for y in range(256):
		for x in range(256):
			var offset := Vector2(float(x), float(y)) - center
			var distance := offset.length() / 128.0
			var angle := absf(offset.angle())
			if offset.x <= 0.0 or distance >= 0.92 or angle >= outer_half:
				continue
			var ang_t := clampf((angle - inner_half) / maxf(0.001, outer_half - inner_half), 0.0, 1.0)
			var edge_alpha := 1.0 - ang_t * ang_t * (3.0 - 2.0 * ang_t)
			var dist_t := clampf((distance - 0.14) / 0.78, 0.0, 1.0)
			var range_alpha := 1.0 - dist_t * dist_t * (3.0 - 2.0 * dist_t)
			var apex_blend := clampf((distance - 0.02) / 0.10, 0.0, 1.0)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, edge_alpha * range_alpha * apex_blend))
	_cone_light = ImageTexture.create_from_image(image)
	return _cone_light

static func make_ground_shadow(radii: Vector2, y_offset: float = 7.0, opacity: float = 0.3) -> Polygon2D:
	var shadow := Polygon2D.new()
	var points := PackedVector2Array()
	for i in range(24):
		var angle := TAU * float(i) / 24.0
		points.append(Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	shadow.polygon = points
	shadow.position = Vector2(0.0, y_offset)
	shadow.color = Color(0.0, 0.0, 0.0, opacity)
	shadow.z_index = -1
	return shadow

static func make_panel(bg: Color = PANEL_BG, border: Color = BORDER, radius: int = 6, bw: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 3)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	return sb

static func make_btn(bg: Color = CARD_BG, border: Color = BORDER, radius: int = 4) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 2
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb

static func apply_label(lbl: Label, is_bold: bool = false, font_size: int = 13, color: Color = TEXT) -> void:
	if not lbl:
		return
	var f := bold_font() if is_bold else reg_font()
	if f:
		lbl.add_theme_font_override("font", f)
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)

static func style_button(btn: Button, bg: Color = CARD_BG, border: Color = BORDER, txt: Color = TEXT) -> void:
	if not btn:
		return
	if bold_font():
		btn.add_theme_font_override("font", bold_font())
	btn.add_theme_color_override("font_color", txt)
	btn.add_theme_color_override("font_hover_color", txt.lightened(0.08))
	btn.add_theme_color_override("font_pressed_color", txt)
	btn.add_theme_stylebox_override("normal", make_btn(bg, border))
	btn.add_theme_stylebox_override("hover", make_btn(bg.lightened(0.14), border.lightened(0.24)))
	var pressed := make_btn(bg.darkened(0.14), border)
	pressed.border_width_bottom = 1
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", make_btn(Color("#0D1219"), Color("#1E293B")))
	btn.add_theme_color_override("font_disabled_color", Color("#7A8BA3"))
