class_name HouseBuilding
extends Node2D

## Enterable survivor house/shelter with solid walls, doorway chokepoint, interior floor, and Project Zomboid-style roof fade.

signal workbench_requested
signal craft_requested
signal door_opened

const BARRICADE_SCRIPT: Script = preload("res://scripts/door_barricade.gd")
const WINDOW_HEIGHT: float = 52.0
const WINDOW_BARRICADE_HP: float = 80.0
const WINDOW_BARRICADE_PLANKS: int = 2
const WINDOW_BARRICADE_SCRAP: int = 8
const GEN_REFUEL_SCRAP: int = 10
const GEN_REFUEL_AMOUNT: float = 45.0
const GEN_FUEL_BURN_RATE: float = 2.2

@export var house_size: Vector2 = Vector2(280, 220)
@export var house_label: String = "SAFEHOUSE"
@export var house_theme: String = ""
@export var loot_hint: String = "WORKBENCH & SCRAP"
@export var roof_color: Color = Color("#2B2623")
@export var accent_color: Color = Color("#64748B")
@export var floor_color: Color = Color("#2C241E")

var _roof_node: Node2D
var _roof_alpha: float = 1.0
var _player_inside: bool = false
var workbench_enabled: bool = false
var _door_prompt: WorldInteractionPrompt
var _bench_prompt: WorldInteractionPrompt
var _title_label: Label
var _hint_label: Label
var _interior_plaque_node: Node2D
var _interior_title_label: Label
var _interior_hint_label: Label
var _barricade: StaticBody2D
var _barricade_build_progress: float = 0.0
var _building_barricade: bool = false
var _workbench_position: Vector2 = Vector2(-55.0, 24.0)
var door_open: bool = false
var door_hp: float = 90.0
var _door_body: StaticBody2D
var _door_shape: CollisionShape2D
var _door_leaf: Node2D
var _door_leaf_rest_pos: Vector2 = Vector2(-34.0, 0.0)
var _dark_occlusion: ColorRect
var _windows: Array[Dictionary] = []
var _window_textures: Dictionary = {}
var generator_running: bool = false
var generator_fuel: float = 55.0
var _generator_position: Vector2 = Vector2(72.0, -4.0)
var _generator_sprite: Sprite2D = null
var _generator_light: PointLight2D = null
var _generator_prompt: WorldInteractionPrompt = null
var _generator_hum_cd: float = 0.0
var _generator_vib_t: float = 0.0
var _generator_emp_cd: float = 2.0
var _neon_glow_sprite: Sprite2D = null
var _neon_clock: float = 0.0
var _indoor_lights: Array[PointLight2D] = []
var _doorway_light: PointLight2D = null
var _last_drawn_barricade_prog: float = -1.0
var _last_drawn_win_prog: float = -1.0
var _last_drawn_gen_fuel: float = -1.0
var _last_drawn_gen_running: bool = false
var _last_drawn_gen_vis: bool = false

func _ready() -> void:
	add_to_group("houses")
	if is_safehouse():
		generator_fuel = 0.55 * get_generator_max_fuel()
	_build_house()
	GameData.locale_changed.connect(func(_locale): _refresh_house_labels())

func _build_house() -> void:
	_indoor_lights.clear()
	_doorway_light = null
	var hw := house_size.x * 0.5
	var hh := house_size.y * 0.5
	var wall_t := 16.0
	var door_w := 68.0

	var building_shadow := ColorRect.new()
	building_shadow.name = "BuildingDropShadow"
	building_shadow.position = Vector2(-hw - 6.0, -hh - 2.0)
	building_shadow.size = house_size + Vector2(30.0, 32.0)
	building_shadow.color = Color(0.02, 0.03, 0.05, 0.44)
	building_shadow.z_index = -9
	add_child(building_shadow)

	var sidewalk_tex_path := "res://assets/textures/env/sidewalk_tile.png"
	if ResourceLoader.exists(sidewalk_tex_path):
		var sidewalk_sp := Sprite2D.new()
		sidewalk_sp.name = "Sidewalk"
		sidewalk_sp.texture = UITheme.load_lit_texture(sidewalk_tex_path, true)
		sidewalk_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sidewalk_sp.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		sidewalk_sp.region_enabled = true
		sidewalk_sp.region_rect = Rect2(0, 0, house_size.x + 32.0, house_size.y + 32.0)
		sidewalk_sp.modulate = Color(0.96, 0.98, 1.0, 1.0)
		sidewalk_sp.z_index = -8
		add_child(sidewalk_sp)
	else:
		var sidewalk := ColorRect.new()
		sidewalk.name = "Sidewalk"
		sidewalk.position = Vector2(-hw - 16.0, -hh - 16.0)
		sidewalk.size = house_size + Vector2(32.0, 32.0)
		sidewalk.color = Color("#4A5357")
		sidewalk.z_index = -8
		add_child(sidewalk)

	var curb := Line2D.new()
	curb.name = "ConcreteCurb"
	curb.points = PackedVector2Array([
		Vector2(-hw - 15.0, -hh - 15.0),
		Vector2(hw + 15.0, -hh - 15.0),
		Vector2(hw + 15.0, hh + 15.0),
		Vector2(-hw - 15.0, hh + 15.0),
		Vector2(-hw - 15.0, -hh - 15.0)
	])
	curb.width = 3.0
	curb.default_color = Color("#8C969C", 0.72)
	curb.z_index = -7
	add_child(curb)

	# Interior themed 16-bit floor (clinic tile, industrial concrete, or warm wooden floorboards)
	var floor_theme := _resolved_theme()
	var floor_tex_path := "res://assets/textures/env/floor_wood_pixel.png"
	var floor_tint := Color(0.92, 0.88, 0.82)
	if floor_theme in ["clinic"]:
		floor_tex_path = "res://assets/textures/env/floor_clinic_tile.png"
		floor_tint = Color(0.94, 0.98, 0.98)
	elif floor_theme in ["cryo", "lab"]:
		floor_tex_path = "res://assets/textures/env/floor_lab_tile.png"
		floor_tint = Color(0.88, 0.96, 1.02)
	elif floor_theme in ["hardware", "warehouse", "power", "police"]:
		floor_tex_path = "res://assets/textures/env/floor_industrial_concrete.png"
		floor_tint = Color(0.88, 0.91, 0.95)
	if not ResourceLoader.exists(floor_tex_path):
		floor_tex_path = "res://assets/textures/wood_floor.webp"
		floor_tint = Color(0.68, 0.64, 0.58)
	if ResourceLoader.exists(floor_tex_path):
		var floor_sp := Sprite2D.new()
		floor_sp.name = "InteriorFloor"
		floor_sp.texture = UITheme.load_lit_texture(floor_tex_path, true)
		floor_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		floor_sp.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		floor_sp.region_enabled = true
		floor_sp.region_rect = Rect2(0, 0, house_size.x, house_size.y)
		floor_sp.modulate = floor_tint
		floor_sp.z_index = -6
		add_child(floor_sp)
	else:
		var floor_rect := ColorRect.new()
		floor_rect.position = Vector2(-hw, -hh)
		floor_rect.size = house_size
		floor_rect.color = floor_color.lightened(0.12)
		floor_rect.z_index = -6
		add_child(floor_rect)
		for y in range(int(-hh) + 22, int(hh), 24):
			var plank := ColorRect.new()
			plank.position = Vector2(-hw + 8, float(y))
			plank.size = Vector2(house_size.x - 16, 2)
			plank.color = floor_color.darkened(0.25)
			plank.z_index = -5
			add_child(plank)

	_add_doorway_highlight(hh)
	_add_thematic_props(hw, hh)

	if is_safehouse():
		_add_workbench()

	var interior_light: PointLight2D = PointLight2D.new()
	interior_light.texture = UITheme.radial_light_texture()
	interior_light.color = Color("#FFB454") if is_safehouse() else _house_accent_color()
	interior_light.energy = 0.52 if is_safehouse() else 0.62
	interior_light.height = 76.0
	interior_light.texture_scale = 2.1 if is_safehouse() else 1.9
	interior_light.z_index = -2
	interior_light.enabled = false
	add_child(interior_light)
	_indoor_lights.append(interior_light)

	# Solid Walls with South Doorway Chokepoint
	# North Wall
	_add_wall(Vector2(0, -hh), Vector2(house_size.x, wall_t))
	# West Wall (split with centered interactive window)
	_add_side_wall_with_window(-hw, hh, wall_t, WINDOW_HEIGHT)
	# East Wall (split with centered interactive window)
	_add_side_wall_with_window(hw, hh, wall_t, WINDOW_HEIGHT)
	# South Wall (left & right of doorway)
	var side_w := (house_size.x - door_w) * 0.5
	_add_wall(Vector2(-hw + side_w * 0.5, hh), Vector2(side_w, wall_t))
	_add_wall(Vector2(hw - side_w * 0.5, hh), Vector2(side_w, wall_t))
	_add_front_facade(hw, hh, side_w, door_w)
	_add_interactive_door(Vector2(0.0, hh), door_w, wall_t)

	# Interior Trigger Area for Roof-Fade
	var area := Area2D.new()
	area.collision_layer = 0
	area.collision_mask = 1 # Player layer
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = house_size - Vector2(20, 20)
	cs.shape = rect
	area.add_child(cs)
	area.body_entered.connect(func(b):
		if b.is_in_group("player"):
			_player_inside = true
			wake_sleepers(b.global_position)
	)
	area.body_exited.connect(func(b):
		if b.is_in_group("player"):
			_player_inside = false
	)
	add_child(area)

	# Roof Layer (fades out smoothly when player enters)
	_roof_node = Node2D.new()
	_roof_node.z_index = 12
	add_child(_roof_node)

	_dark_occlusion = ColorRect.new()
	_dark_occlusion.position = Vector2(-hw + 8.0, -hh + 8.0)
	_dark_occlusion.size = house_size - Vector2(16.0, 16.0)
	_dark_occlusion.color = Color(0.03, 0.04, 0.06, 1.0)
	_roof_node.add_child(_dark_occlusion)

	var roof_tex_path := "res://assets/textures/house_roof_pixel.png" if ResourceLoader.exists("res://assets/textures/house_roof_pixel.png") else "res://assets/textures/house_roof.webp"
	if ResourceLoader.exists(roof_tex_path):
		var roof_sp := Sprite2D.new()
		roof_sp.name = "RoofSurface"
		roof_sp.texture = UITheme.load_lit_texture(roof_tex_path, true)
		roof_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		roof_sp.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		roof_sp.region_enabled = true
		roof_sp.region_rect = Rect2(0, 0, house_size.x + 12, house_size.y + 12)
		roof_sp.modulate = roof_color.lightened(0.62)
		_roof_node.add_child(roof_sp)
	else:
		var roof_rect := ColorRect.new()
		roof_rect.position = Vector2(-hw - 6, -hh - 6)
		roof_rect.size = house_size + Vector2(12, 12)
		roof_rect.color = roof_color
		_roof_node.add_child(roof_rect)

	_add_roof_architecture(hw, hh, door_w)
	_add_roof_cracks(hw, hh)

	_title_label = Label.new()
	var label_y := 94.0 if is_safehouse() else -22.0
	var hint_y := 116.0 if is_safehouse() else 1.0
	_title_label.position = Vector2(-hw + 8.0, label_y)
	_title_label.custom_minimum_size = Vector2(house_size.x - 16.0, 20.0)
	_title_label.size = Vector2(house_size.x - 16.0, 20.0)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 15)
	_title_label.add_theme_color_override("font_color", Color("#F8FAFC"))
	_title_label.add_theme_color_override("font_outline_color", Color("#080B10"))
	_title_label.add_theme_constant_override("outline_size", 5)
	_roof_node.add_child(_title_label)

	_hint_label = Label.new()
	_hint_label.position = Vector2(-hw + 8.0, hint_y)
	_hint_label.custom_minimum_size = Vector2(house_size.x - 16.0, 19.0)
	_hint_label.size = Vector2(house_size.x - 16.0, 19.0)
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_font_size_override("font_size", 13)
	_hint_label.add_theme_color_override("font_color", Color("#FDE68A"))
	_hint_label.add_theme_color_override("font_outline_color", Color("#080B10"))
	_hint_label.add_theme_constant_override("outline_size", 5)
	_roof_node.add_child(_hint_label)
	_refresh_house_labels()

	var ik_init: String = GameData.prompt_key("interact")
	var bk_init: String = GameData.prompt_key("barricade")
	_door_prompt = _make_prompt(GameData.t("[HOLD %s] BARRICADE (3 PLANKS + 15 SCRAP)" % bk_init, "[GIỮ %s] ĐÓNG VÁN (3 TẤM GỖ + 15 PHẾ LIỆU)" % bk_init), Vector2(-140.0, hh + 15.0))
	_door_prompt.visible = false
	add_child(_door_prompt)

	if is_safehouse():
		_bench_prompt = _make_prompt(GameData.t("[%s] OPEN WORKBENCH" % ik_init, "[%s] MỞ BÀN CHẾ TẠO" % ik_init), _workbench_position + Vector2(-95.0, -35.0))
		_bench_prompt.visible = false
		add_child(_bench_prompt)
		_generator_prompt = _make_prompt(GameData.t("[%s] START GENERATOR" % ik_init, "[%s] BẬT MÁY PHÁT" % ik_init), _generator_position + Vector2(-120.0, -44.0), 320.0)
		_generator_prompt.visible = false
		add_child(_generator_prompt)

func _add_roof_architecture(hw: float, hh: float, door_w: float) -> void:
	# Lower roof slope shading for 3/4 depth
	var lower_slope := ColorRect.new()
	lower_slope.position = Vector2(-hw - 6, 0)
	lower_slope.size = Vector2(hw * 2.0 + 12, hh + 6)
	lower_slope.color = Color(0.03, 0.04, 0.06, 0.18)
	_roof_node.add_child(lower_slope)

	# Eaves border + inner bevel
	var eaves_outer := ReferenceRect.new()
	eaves_outer.position = Vector2(-hw - 6, -hh - 6)
	eaves_outer.size = Vector2(hw * 2.0 + 12, hh * 2.0 + 12)
	eaves_outer.border_color = Color("#1B212A", 0.85)
	eaves_outer.border_width = 2.0
	eaves_outer.editor_only = false
	_roof_node.add_child(eaves_outer)

	var eaves_inner := ReferenceRect.new()
	eaves_inner.position = Vector2(-hw - 3, -hh - 3)
	eaves_inner.size = Vector2(hw * 2.0 + 6, hh * 2.0 + 6)
	eaves_inner.border_color = Color(0.85, 0.88, 0.94, 0.16)
	eaves_inner.border_width = 1.0
	eaves_inner.editor_only = false
	_roof_node.add_child(eaves_inner)

	# Metal ridge cap with highlight
	var ridge := ColorRect.new()
	ridge.position = Vector2(-hw - 6, -4)
	ridge.size = Vector2(hw * 2.0 + 12, 8)
	ridge.color = Color("#242A32")
	_roof_node.add_child(ridge)
	var ridge_hi := ColorRect.new()
	ridge_hi.position = Vector2(-hw - 4, -2)
	ridge_hi.size = Vector2(hw * 2.0 + 8, 2)
	ridge_hi.color = Color("#64748B", 0.55)
	_roof_node.add_child(ridge_hi)

	# Rooftop HVAC Unit (left upper quadrant)
	if ResourceLoader.exists("res://assets/textures/env/roof_hvac.png"):
		var hvac_sp := Sprite2D.new()
		hvac_sp.name = "RoofHVAC"
		hvac_sp.texture = UITheme.load_lit_texture("res://assets/textures/env/roof_hvac.png")
		hvac_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		hvac_sp.position = Vector2(-hw + 44.0, -hh + 36.0)
		_roof_node.add_child(hvac_sp)
	else:
		var hvac := Node2D.new()
		hvac.position = Vector2(-hw + 44.0, -hh + 36.0)
		var hvac_sh := ColorRect.new()
		hvac_sh.position = Vector2(-18, -12)
		hvac_sh.size = Vector2(40, 28)
		hvac_sh.color = Color(0.02, 0.02, 0.04, 0.45)
		hvac.add_child(hvac_sh)
		var hvac_box := ColorRect.new()
		hvac_box.position = Vector2(-20, -14)
		hvac_box.size = Vector2(38, 26)
		hvac_box.color = Color("#64748B")
		hvac.add_child(hvac_box)
		var hvac_top := ColorRect.new()
		hvac_top.position = Vector2(-18, -12)
		hvac_top.size = Vector2(34, 22)
		hvac_top.color = Color("#475569")
		hvac.add_child(hvac_top)
		var fan_ring := ColorRect.new()
		fan_ring.position = Vector2(-11, -8)
		fan_ring.size = Vector2(16, 14)
		fan_ring.color = Color("#1E293B")
		hvac.add_child(fan_ring)
		for slat_y in [-5, -1, 3]:
			var slat := ColorRect.new()
			slat.position = Vector2(-9, slat_y)
			slat.size = Vector2(12, 2)
			slat.color = Color("#334155")
			hvac.add_child(slat)
		_roof_node.add_child(hvac)

	# Skylight / Roof Hatch (right upper quadrant)
	if ResourceLoader.exists("res://assets/textures/env/roof_skylight.png"):
		var sky_sp := Sprite2D.new()
		sky_sp.name = "RoofSkylight"
		sky_sp.texture = UITheme.load_lit_texture("res://assets/textures/env/roof_skylight.png")
		sky_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sky_sp.position = Vector2(hw - 48.0, -hh + 36.0)
		_roof_node.add_child(sky_sp)
	else:
		var sky := Node2D.new()
		sky.position = Vector2(hw - 48.0, -hh + 36.0)
		var sky_frame := ColorRect.new()
		sky_frame.position = Vector2(-20, -14)
		sky_frame.size = Vector2(40, 28)
		sky_frame.color = Color("#1E293B")
		sky.add_child(sky_frame)
		var sky_glass := ColorRect.new()
		sky_glass.position = Vector2(-16, -10)
		sky_glass.size = Vector2(32, 20)
		sky_glass.color = Color("#0F293A")
		sky.add_child(sky_glass)
		var sky_glint := ColorRect.new()
		sky_glint.position = Vector2(-13, -7)
		sky_glint.size = Vector2(12, 4)
		sky_glint.color = Color("#38BDF8", 0.35)
		sky.add_child(sky_glint)
		_roof_node.add_child(sky)

	# Exhaust Vent Pipe (lower right quadrant)
	if ResourceLoader.exists("res://assets/textures/env/roof_vent.png"):
		var vent_sp := Sprite2D.new()
		vent_sp.name = "RoofVent"
		vent_sp.texture = UITheme.load_lit_texture("res://assets/textures/env/roof_vent.png")
		vent_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		vent_sp.position = Vector2(hw - 34.0, hh - 38.0)
		_roof_node.add_child(vent_sp)
	else:
		var vent := Node2D.new()
		vent.position = Vector2(hw - 34.0, hh - 38.0)
		var v_base := ColorRect.new()
		v_base.position = Vector2(-8, -8)
		v_base.size = Vector2(16, 16)
		v_base.color = Color("#334155")
		vent.add_child(v_base)
		var v_hole := ColorRect.new()
		v_hole.position = Vector2(-4, -4)
		v_hole.size = Vector2(8, 8)
		v_hole.color = Color("#0F172A")
		vent.add_child(v_hole)
		_roof_node.add_child(vent)

	# Accent strip above front doorway eaves
	if ResourceLoader.exists("res://assets/textures/env/door_awning.png"):
		var awning_sp := Sprite2D.new()
		awning_sp.name = "DoorAwning"
		awning_sp.texture = UITheme.load_lit_texture("res://assets/textures/env/door_awning.png")
		awning_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		awning_sp.position = Vector2(0.0, hh + 3.0)
		awning_sp.modulate = _house_accent_color().lightened(0.08)
		_roof_node.add_child(awning_sp)
	else:
		var awning := ColorRect.new()
		awning.position = Vector2(-door_w * 0.5 - 8.0, hh - 2.0)
		awning.size = Vector2(door_w + 16.0, 10.0)
		awning.color = _house_accent_color().darkened(0.35)
		_roof_node.add_child(awning)

	_add_neon_signage(hh)

func _add_neon_signage(hh: float) -> void:
	var theme_key := _resolved_theme()
	var sign_path := "res://assets/textures/env/sign_neon_industrial.png"
	var glow_col := Color("#F59E0B")
	match theme_key:
		"clinic":
			sign_path = "res://assets/textures/env/sign_neon_clinic.png"
			glow_col = Color("#4ADE80")
		"cryo":
			sign_path = "res://assets/textures/env/sign_neon_clinic.png"
			glow_col = Color("#22D3EE")
		"lab":
			sign_path = "res://assets/textures/env/sign_neon_industrial.png"
			glow_col = Color("#38BDF8")
		"diner":
			sign_path = "res://assets/textures/env/sign_neon_diner.png"
			glow_col = Color("#FB7185")
		"hardware":
			sign_path = "res://assets/textures/env/sign_neon_hardware.png"
			glow_col = Color("#38BDF8")
		"police":
			sign_path = "res://assets/textures/env/sign_neon_police.png"
			glow_col = Color("#60A5FA")
		"safehouse":
			sign_path = "res://assets/textures/env/sign_neon_safehouse.png"
			glow_col = Color("#FBBF24")
	if not ResourceLoader.exists(sign_path):
		return
	var sign_pos := Vector2(0.0, hh - 9.0)
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var glow_sp := Sprite2D.new()
	glow_sp.name = "BuildingNeonGlow"
	glow_sp.texture = UITheme.radial_light_texture()
	glow_sp.material = add_mat
	glow_sp.position = sign_pos + Vector2(0.0, 2.0)
	glow_sp.scale = Vector2(0.68, 0.30)
	glow_sp.modulate = Color(glow_col.r, glow_col.g, glow_col.b, 0.24)
	glow_sp.z_index = 2
	_roof_node.add_child(glow_sp)
	_neon_glow_sprite = glow_sp

	var sign_sp := Sprite2D.new()
	sign_sp.name = "BuildingNeonSign"
	sign_sp.texture = load(sign_path) as Texture2D
	sign_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sign_sp.position = sign_pos
	sign_sp.z_index = 3
	_roof_node.add_child(sign_sp)

func _facade_texture_path() -> String:
	match _resolved_theme():
		"safehouse": return "res://assets/textures/env/facade_safehouse.png"
		"clinic": return "res://assets/textures/env/facade_clinic.png"
		"diner": return "res://assets/textures/env/facade_diner.png"
		"hardware": return "res://assets/textures/env/facade_hardware.png"
		"police": return "res://assets/textures/env/facade_police.png"
		_: return "res://assets/textures/env/facade_industrial.png"

func _add_front_facade(hw: float, hh: float, side_w: float, door_w: float) -> void:
	## 3/4 top-down exterior front wall facade sitting below the roof eaves (hh + 2..22).
	var facade := Node2D.new()
	facade.name = "FrontFacade"
	facade.z_index = 4
	add_child(facade)

	# Concrete entry step outside doorway
	var step_tex := UITheme.load_lit_texture("res://assets/textures/env/facade_step_concrete.png")
	if step_tex != null:
		var step_sp := Sprite2D.new()
		step_sp.name = "FacadeEntryStep"
		step_sp.texture = step_tex
		step_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		step_sp.position = Vector2(0.0, hh + 25.0)
		facade.add_child(step_sp)
	else:
		var step := ColorRect.new()
		step.position = Vector2(-door_w * 0.5 - 4.0, hh + 20.0)
		step.size = Vector2(door_w + 8.0, 9.0)
		step.color = Color("#717D8E", 0.92)
		facade.add_child(step)
		var step_hi := ColorRect.new()
		step_hi.position = Vector2(-door_w * 0.5 - 4.0, hh + 20.0)
		step_hi.size = Vector2(door_w + 8.0, 2.0)
		step_hi.color = Color("#A8B4C4", 0.55)
		facade.add_child(step_hi)

	# Left & Right front wall faces + boarded storefront windows
	var facade_tex := UITheme.load_lit_texture(_facade_texture_path(), true)
	var win_tex := UITheme.load_lit_texture("res://assets/textures/env/facade_window_boarded.png")
	for side_dir in [-1.0, 1.0]:
		var side_tag := "Left" if side_dir < 0.0 else "Right"
		var cx: float = side_dir * (door_w * 0.5 + side_w * 0.5)
		if facade_tex != null:
			var wall_sp := Sprite2D.new()
			wall_sp.name = "FacadeWall%s" % side_tag
			wall_sp.texture = facade_tex
			wall_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			wall_sp.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
			wall_sp.region_enabled = true
			wall_sp.region_rect = Rect2(0.0, 0.0, side_w, 20.0)
			wall_sp.position = Vector2(cx, hh + 12.0)
			facade.add_child(wall_sp)
		else:
			var wall_face := ColorRect.new()
			wall_face.position = Vector2(cx - side_w * 0.5, hh + 4.0)
			wall_face.size = Vector2(side_w, 16.0)
			wall_face.color = Color("#484441")
			facade.add_child(wall_face)
			var trim := ColorRect.new()
			trim.position = Vector2(cx - side_w * 0.5, hh + 17.0)
			trim.size = Vector2(side_w, 3.0)
			trim.color = Color("#262D36")
			facade.add_child(trim)

		if side_w >= 54.0:
			if win_tex != null:
				var win_sp := Sprite2D.new()
				win_sp.name = "FacadeWindow%s" % side_tag
				win_sp.texture = win_tex
				win_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				win_sp.position = Vector2(cx, hh + 12.0)
				win_sp.z_index = 1
				facade.add_child(win_sp)
			else:
				var win_bg := ColorRect.new()
				win_bg.position = Vector2(cx - 17.0, hh + 6.0)
				win_bg.size = Vector2(34.0, 11.0)
				win_bg.color = Color("#161D29")
				facade.add_child(win_bg)
				var win_glass := ColorRect.new()
				win_glass.position = Vector2(cx - 15.0, hh + 8.0)
				win_glass.size = Vector2(30.0, 6.0)
				win_glass.color = Color("#2A4D75", 0.85)
				facade.add_child(win_glass)
				var win_sill := ColorRect.new()
				win_sill.position = Vector2(cx - 18.0, hh + 15.0)
				win_sill.size = Vector2(36.0, 2.0)
				win_sill.color = Color("#7A8492", 0.78)
				facade.add_child(win_sill)
				var plank := ColorRect.new()
				plank.position = Vector2(cx - 15.0, hh + 10.0)
				plank.size = Vector2(30.0, 3.0)
				plank.color = Color("#9B6B3B")
				facade.add_child(plank)

	# Doorway jambs framing the entrance
	var jamb_tex := UITheme.load_lit_texture("res://assets/textures/env/facade_jamb.png")
	for side_dir in [-1.0, 1.0]:
		var side_tag := "Left" if side_dir < 0.0 else "Right"
		if jamb_tex != null:
			var jamb_sp := Sprite2D.new()
			jamb_sp.name = "FacadeJamb%s" % side_tag
			jamb_sp.texture = jamb_tex
			jamb_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			jamb_sp.position = Vector2(side_dir * (door_w * 0.5 + 2.0), hh + 12.0)
			jamb_sp.z_index = 1
			facade.add_child(jamb_sp)
		else:
			var jamb := ColorRect.new()
			jamb.position = Vector2((-door_w * 0.5 - 4.0) if side_dir < 0.0 else door_w * 0.5, hh + 4.0)
			jamb.size = Vector2(4.0, 17.0)
			jamb.color = Color("#543A28")
			facade.add_child(jamb)

func _add_roof_cracks(hw: float, hh: float) -> void:
	var crack_sets := [
		PackedVector2Array([Vector2(-hw + 24.0, -hh + 28.0), Vector2(-hw + 32.0, -hh + 34.0), Vector2(-hw + 29.0, -hh + 42.0)]),
		PackedVector2Array([Vector2(hw - 38.0, hh - 48.0), Vector2(hw - 46.0, hh - 40.0), Vector2(hw - 41.0, hh - 31.0)]),
		PackedVector2Array([Vector2(hw - 30.0, -hh + 44.0), Vector2(hw - 38.0, -hh + 52.0), Vector2(hw - 34.0, -hh + 59.0)])
	]
	for points in crack_sets:
		var crack := Line2D.new()
		crack.points = points
		crack.width = 1.5
		crack.default_color = Color("#111518", 0.58)
		crack.z_index = 1
		_roof_node.add_child(crack)

func _add_workbench() -> void:
	var station := Node2D.new()
	station.position = _workbench_position
	station.z_index = 1
	add_child(station)

	var glow := Polygon2D.new()
	var points := PackedVector2Array()
	for i in range(20):
		points.append(Vector2.from_angle(TAU * float(i) / 20.0) * 32.0)
	glow.polygon = points
	glow.color = Color(1.0, 0.71, 0.33, 0.20)
	station.add_child(glow)

	var bench_tex_path := "res://assets/textures/env/prop_workbench.png"
	if ResourceLoader.exists(bench_tex_path):
		var workmat := Panel.new()
		workmat.name = "WorkbenchMat"
		workmat.mouse_filter = Control.MOUSE_FILTER_IGNORE
		workmat.position = Vector2(-34.0, -15.0)
		workmat.size = Vector2(68.0, 34.0)
		workmat.z_as_relative = false
		workmat.z_index = -5
		var mat_sb := StyleBoxFlat.new()
		mat_sb.bg_color = Color("#1A1715", 0.85)
		mat_sb.border_color = Color("#78350F", 0.65)
		mat_sb.set_border_width_all(1)
		mat_sb.set_corner_radius_all(2)
		workmat.add_theme_stylebox_override("panel", mat_sb)
		station.add_child(workmat)
		var bench_sh := UITheme.make_ground_shadow(Vector2(30.0, 9.0), 12.0, 0.42)
		bench_sh.position = Vector2(0.0, 14.0)
		station.add_child(bench_sh)
		var bench_sp := Sprite2D.new()
		bench_sp.name = "WorkbenchSprite"
		bench_sp.texture = UITheme.load_lit_texture(bench_tex_path)
		bench_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bench_sp.z_index = 1
		station.add_child(bench_sp)
	else:
		var bench := ColorRect.new()
		bench.position = Vector2(-24.0, -10.0)
		bench.size = Vector2(48.0, 20.0)
		bench.color = Color("#5A4631")
		station.add_child(bench)
		var toolbox := ColorRect.new()
		toolbox.position = Vector2(31, -8)
		toolbox.size = Vector2(18, 14)
		toolbox.color = Color("#64748B")
		toolbox.z_index = 2
		station.add_child(toolbox)

	var light: PointLight2D = PointLight2D.new()
	light.texture = UITheme.radial_light_texture()
	light.color = Color("#FFB454")
	light.energy = 0.72
	light.height = 64.0
	light.texture_scale = 2.3
	light.enabled = false
	station.add_child(light)
	_indoor_lights.append(light)

	var lantern_glow: PointLight2D = PointLight2D.new()
	lantern_glow.texture = UITheme.radial_light_texture()
	lantern_glow.color = Color("#F59E0B")
	lantern_glow.energy = 0.8
	lantern_glow.height = 42.0
	lantern_glow.texture_scale = 0.65
	lantern_glow.position = Vector2(7, -11)
	lantern_glow.enabled = false
	station.add_child(lantern_glow)
	_indoor_lights.append(lantern_glow)

func _localized_house_label() -> String:
	var names := {
		"SAFEHOUSE": ["SAFEHOUSE", "NHÀ AN TOÀN"],
		"CLINIC": ["CLINIC", "PHÒNG KHÁM"],
		"DINER": ["DINER", "QUÁN ĂN"],
		"HARDWARE": ["HARDWARE", "CỬA HÀNG ĐỒ NGHỀ"],
		"POLICE POST": ["POLICE POST", "ĐỒN CẢNH SÁT"],
		"WAREHOUSE": ["WAREHOUSE", "KHO HÀNG"],
		"HARDWARE DEPOT": ["HARDWARE DEPOT", "KHO CƠ KHÍ"],
		"POWER STATION": ["POWER STATION", "TRẠM ĐIỆN"],
		"CRYO BAY": ["CRYO BAY", "KHO ĐÔNG LẠNH"],
		"KHO ĐÔNG LẠNH": ["CRYO BAY", "KHO ĐÔNG LẠNH"],
		"RESEARCH LAB": ["RESEARCH LAB", "VIỆN NGHIÊN CỨU"],
		"VIỆN NGHIÊN CỨU": ["RESEARCH LAB", "VIỆN NGHIÊN CỨU"],
		"REACTOR CORE": ["REACTOR CORE", "LÕI PHẢN ỨNG"],
		"LÕI PHẢN ỨNG": ["REACTOR CORE", "LÕI PHẢN ỨNG"]
	}
	var localized: Array = names.get(house_label, [house_label, house_label])
	return GameData.t(localized[0], localized[1])

func _localized_loot_hint() -> String:
	var hints := {
		"SAFEHOUSE": ["WORKBENCH & SCRAP", "BÀN CHẾ TẠO & PHẾ LIỆU"],
		"CLINIC": ["MEDKITS & STIMS", "TÚI CỨU THƯƠNG & THUỐC"],
		"DINER": ["FOOD & SPEED", "THỨC ĂN & TỐC ĐỘ"],
		"HARDWARE": ["BOMBS & HEAVY", "BOM & VŨ KHÍ NẶNG"],
		"POLICE POST": ["GUNS & ARMOR", "SÚNG & GIÁP"],
		"WAREHOUSE": ["SCRAP & PLANKS", "PHẾ LIỆU & VÁN GỖ"],
		"HARDWARE DEPOT": ["BIMs & EXPLOSIVES", "BIM & CHẤT NỔ"],
		"POWER STATION": ["GENERATORS & AMMO", "MÁY PHÁT & ĐẠN"],
		"CRYO BAY": ["MEDS & ANTIBIOTICS", "THUỐC & KHÁNG SINH"],
		"KHO ĐÔNG LẠNH": ["MEDS & ANTIBIOTICS", "THUỐC & KHÁNG SINH"],
		"RESEARCH LAB": ["CHEMS & PLASMA TECH", "HÓA CHẤT & VŨ KHÍ"],
		"VIỆN NGHIÊN CỨU": ["CHEMS & PLASMA TECH", "HÓA CHẤT & VŨ KHÍ"],
		"REACTOR CORE": ["AMMO & FUEL CELLS", "ĐẠN & PIN NĂNG LƯỢNG"],
		"LÕI PHẢN ỨNG": ["AMMO & FUEL CELLS", "ĐẠN & PIN NĂNG LƯỢNG"]
	}
	var localized: Array = hints.get(house_label, [loot_hint, loot_hint])
	return GameData.t(localized[0], localized[1])

func _refresh_house_labels() -> void:
	if is_instance_valid(_title_label):
		_title_label.text = _localized_house_label()
	if is_instance_valid(_hint_label):
		_hint_label.text = _localized_loot_hint()
	if is_instance_valid(_interior_title_label):
		_interior_title_label.text = _localized_house_label()
	if is_instance_valid(_interior_hint_label):
		_interior_hint_label.text = _localized_loot_hint()

func _house_accent_color() -> Color:
	match house_label:
		"CLINIC": return Color("#86EFAC")
		"DINER": return Color("#FDA4AF")
		"HARDWARE": return Color("#7DD3FC")
		"HARDWARE DEPOT": return Color("#E6A85C")
		"WAREHOUSE": return Color("#B87333")
		"POWER STATION": return Color("#67A6B8")
		"CRYO BAY", "KHO ĐÔNG LẠNH": return Color("#22D3EE")
		"RESEARCH LAB", "VIỆN NGHIÊN CỨU": return Color("#38BDF8")
		"REACTOR CORE", "LÕI PHẢN ỨNG": return Color("#67E8F9")
		_: return accent_color if accent_color != Color("#64748B") else Color("#FFB86B")

func _add_doorway_highlight(house_half_height: float) -> void:
	if house_label != "POLICE POST":
		var glow := ColorRect.new()
		glow.name = "DoorwayGlow"
		glow.position = Vector2(-31.0, house_half_height - 10.0)
		glow.size = Vector2(62.0, 16.0)
		var accent := _house_accent_color().lightened(0.22)
		glow.color = Color(accent.r, accent.g, accent.b, 0.26)
		glow.z_index = -4
		add_child(glow)

	var highlight := ColorRect.new()
	highlight.name = "DoorwayThreshold"
	highlight.position = Vector2(-24.0, house_half_height - 5.0)
	highlight.size = Vector2(48.0, 7.0)
	var thresh_col := _house_accent_color().lightened(0.28)
	highlight.color = Color(thresh_col.r, thresh_col.g, thresh_col.b, 0.85)
	highlight.z_index = -3
	add_child(highlight)

	_interior_plaque_node = Node2D.new()
	_interior_plaque_node.name = "InteriorPlaque"
	_interior_plaque_node.modulate.a = 0.90
	add_child(_interior_plaque_node)

	var plaque_w: float = 118.0
	var plaque_x: float = minf(22.0, house_size.x * 0.5 - plaque_w - 14.0)
	var plaque_pos: Vector2 = Vector2(plaque_x, house_half_height - 34.0)
	if is_safehouse():
		var plaque_panel: Panel = Panel.new()
		plaque_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plaque_panel.position = plaque_pos
		plaque_panel.size = Vector2(plaque_w, 24.0)
		var plaque_sb: StyleBoxFlat = StyleBoxFlat.new()
		plaque_sb.bg_color = Color(0.12, 0.09, 0.065, 0.54)
		plaque_sb.border_color = Color(0.55, 0.39, 0.25, 0.56)
		plaque_sb.set_border_width_all(1)
		plaque_sb.border_width_bottom = 2
		plaque_sb.set_corner_radius_all(2)
		plaque_panel.add_theme_stylebox_override("panel", plaque_sb)
		plaque_panel.z_index = -4
		_interior_plaque_node.add_child(plaque_panel)
	else:
		var plaque: ColorRect = ColorRect.new()
		plaque.position = plaque_pos
		plaque.size = Vector2(plaque_w, 24.0)
		plaque.color = Color(0.025, 0.04, 0.06, 0.56)
		plaque.z_index = -4
		_interior_plaque_node.add_child(plaque)

	_interior_title_label = Label.new()
	_interior_title_label.position = plaque_pos + Vector2(3.0, 1.0)
	_interior_title_label.size = Vector2(plaque_w - 6.0, 11.0)
	_interior_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_interior_title_label.add_theme_font_size_override("font_size", 9)
	_interior_title_label.add_theme_color_override("font_color", Color("#F5E6D3") if is_safehouse() else Color("#F8FAFC"))
	_interior_title_label.add_theme_color_override("font_outline_color", Color("#080B10"))
	_interior_title_label.add_theme_constant_override("outline_size", 3)
	_interior_title_label.z_index = -3
	_interior_plaque_node.add_child(_interior_title_label)

	_interior_hint_label = Label.new()
	_interior_hint_label.position = plaque_pos + Vector2(3.0, 12.0)
	_interior_hint_label.size = Vector2(plaque_w - 6.0, 10.0)
	_interior_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_interior_hint_label.add_theme_font_size_override("font_size", 8)
	var accent: Color = _house_accent_color()
	_interior_hint_label.add_theme_color_override("font_color", Color("#E2C08D") if is_safehouse() else accent.lightened(0.22))
	_interior_hint_label.add_theme_color_override("font_outline_color", Color("#080B10"))
	_interior_hint_label.add_theme_constant_override("outline_size", 3)
	_interior_hint_label.z_index = -3
	_interior_plaque_node.add_child(_interior_hint_label)

	if house_label != "POLICE POST":
		var threshold_light: PointLight2D = PointLight2D.new()
		threshold_light.name = "DoorwayLight"
		threshold_light.texture = UITheme.radial_light_texture()
		threshold_light.color = _house_accent_color()
		threshold_light.energy = 0.45
		threshold_light.height = 56.0
		threshold_light.texture_scale = 0.8
		threshold_light.position = Vector2(0.0, house_half_height - 16.0)
		threshold_light.z_index = -1
		add_child(threshold_light)
		_doorway_light = threshold_light

func _resolved_theme() -> String:
	if not house_theme.is_empty():
		return house_theme.to_lower()
	match house_label:
		"SAFEHOUSE", "NHÀ AN TOÀN": return "safehouse"
		"CLINIC", "PHÒNG KHÁM": return "clinic"
		"DINER", "QUÁN ĂN": return "diner"
		"HARDWARE", "HARDWARE DEPOT", "CỬA HÀNG ĐỒ NGHỀ", "PHÂN PHỐI CƠ KHÍ", "KHO CƠ KHÍ": return "hardware"
		"WAREHOUSE", "KHO HÀNG": return "warehouse"
		"POWER STATION", "REACTOR CORE", "TRẠM ĐIỆN", "TRẠM ĐiỆN", "LÕI PHẢN ỨNG": return "power"
		"CRYO BAY", "KHO ĐÔNG LẠNH": return "cryo"
		"RESEARCH LAB", "VIỆN NGHIÊN CỨU": return "lab"
		"POLICE POST", "ĐỒN CẢNH SÁT": return "police"
		_: return ""

func _add_sprite_prop(tex_path: String, prop_center: Vector2, prop_scale: Vector2 = Vector2.ONE, z: int = -3, prop_name: String = "") -> Sprite2D:
	if not ResourceLoader.exists(tex_path):
		return null
	var tex := UITheme.load_lit_texture(tex_path)
	if tex == null:
		return null
	var sz := tex.get_size() * prop_scale
	var sh := UITheme.make_ground_shadow(Vector2(sz.x * 0.44, maxf(6.0, sz.y * 0.22)), 10.0, 0.36)
	sh.position = prop_center + Vector2(0.0, sz.y * 0.34)
	sh.z_index = z - 1
	add_child(sh)
	var sp := Sprite2D.new()
	if not prop_name.is_empty():
		sp.name = prop_name
	sp.texture = tex
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.position = prop_center
	sp.scale = prop_scale
	sp.z_index = z
	add_child(sp)
	return sp

func _add_thematic_props(hw: float, hh: float) -> void:
	match _resolved_theme():
		"safehouse":
			_add_sprite_prop("res://assets/textures/env/prop_cot_bed.png", Vector2(-hw + 54.0, -hh + 44.0), Vector2.ONE, -3, "SafehouseCot")
			_add_sprite_prop("res://assets/textures/env/prop_metal_shelf.png", Vector2(hw - 56.0, -hh + 38.0), Vector2.ONE, -3, "SafehouseRack")
			_add_sprite_prop("res://assets/textures/env/prop_table.png", Vector2(hw - 56.0, hh - 56.0), Vector2(0.95, 0.95), -3, "SafehouseTable")
			_generator_sprite = _add_sprite_prop("res://assets/textures/env/prop_generator.png", _generator_position, Vector2(1.02, 1.02), -2, "SafehouseGenerator")
			_generator_light = PointLight2D.new()
			_generator_light.name = "GeneratorFloodlight"
			_generator_light.texture = UITheme.radial_light_texture()
			_generator_light.color = Color("#FFCA62")
			_generator_light.energy = 0.0
			_generator_light.height = 88.0
			_generator_light.texture_scale = 3.2
			_generator_light.position = _generator_position
			_generator_light.z_index = -1
			_generator_light.enabled = false
			add_child(_generator_light)
		"clinic":
			_add_sprite_prop("res://assets/textures/env/prop_clinic_gurney.png", Vector2(-hw + 62.0, -hh + 52.0), Vector2.ONE, -3, "ClinicGurney")
			_add_sprite_prop("res://assets/textures/env/prop_med_cabinet.png", Vector2(hw - 42.0, -hh + 46.0), Vector2.ONE, -3, "ClinicMedCabinet")
			_add_sprite_prop("res://assets/textures/env/prop_table.png", Vector2(hw - 58.0, hh - 54.0), Vector2(0.9, 0.9), -3, "ClinicDesk")
			var cross := Polygon2D.new()
			cross.polygon = PackedVector2Array([
				Vector2(-5, -15), Vector2(5, -15), Vector2(5, -5), Vector2(15, -5),
				Vector2(15, 5), Vector2(5, 5), Vector2(5, 15), Vector2(-5, 15),
				Vector2(-5, 5), Vector2(-15, 5), Vector2(-15, -5), Vector2(-5, -5)
			])
			cross.position = Vector2(-hw + 44, hh - 40)
			cross.color = Color("#22C55E", 0.55)
			cross.z_index = -4
			add_child(cross)
			var cabinet_light: PointLight2D = PointLight2D.new()
			cabinet_light.texture = UITheme.radial_light_texture()
			cabinet_light.color = Color("#4ADE80")
			cabinet_light.energy = 0.52
			cabinet_light.height = 46.0
			cabinet_light.texture_scale = 0.7
			cabinet_light.position = Vector2(hw - 42, -hh + 52)
			cabinet_light.enabled = false
			add_child(cabinet_light)
			_indoor_lights.append(cabinet_light)
		"diner":
			_add_sprite_prop("res://assets/textures/env/prop_diner_counter.png", Vector2(0.0, -hh + 42.0), Vector2.ONE, -3, "DinerCounter")
			_add_sprite_prop("res://assets/textures/env/prop_diner_booth.png", Vector2(-hw + 56.0, 12.0), Vector2.ONE, -3, "DinerBoothLeft")
			_add_sprite_prop("res://assets/textures/env/prop_diner_booth.png", Vector2(hw - 56.0, 12.0), Vector2.ONE, -3, "DinerBoothRight")
			for ix in range(4):
				for iy in range(2):
					var tile := ColorRect.new()
					tile.position = Vector2(-hw + 18.0 + ix * 12.0, hh - 48.0 + iy * 12.0)
					tile.size = Vector2(12, 12)
					tile.color = Color("#E2E8F0", 0.65) if (ix + iy) % 2 == 0 else Color("#475569", 0.65)
					tile.z_index = -4
					add_child(tile)
			var neon: PointLight2D = PointLight2D.new()
			neon.texture = UITheme.radial_light_texture()
			neon.color = Color("#FB7185")
			neon.energy = 0.58
			neon.height = 54.0
			neon.texture_scale = 1.0
			neon.position = Vector2(0, -hh + 30)
			neon.enabled = false
			add_child(neon)
			_indoor_lights.append(neon)
		"hardware":
			_add_sprite_prop("res://assets/textures/env/prop_metal_shelf.png", Vector2(-hw + 56.0, -hh + 40.0), Vector2.ONE, -3, "HardwareShelfTop")
			_add_sprite_prop("res://assets/textures/env/prop_metal_shelf.png", Vector2(hw - 56.0, -hh + 40.0), Vector2.ONE, -3, "HardwareShelfRight")
			_add_sprite_prop("res://assets/textures/env/prop_generator.png", Vector2(hw - 52.0, hh - 52.0), Vector2.ONE, -3, "HardwareGenerator")
			_add_sprite_prop("res://assets/textures/env/prop_table.png", Vector2(-hw + 56.0, hh - 54.0), Vector2(0.95, 0.95), -3, "HardwareBench")
		"warehouse":
			_add_sprite_prop("res://assets/textures/env/prop_metal_shelf.png", Vector2(-hw + 58.0, -hh + 40.0), Vector2.ONE, -3, "WarehouseRackLeft")
			_add_sprite_prop("res://assets/textures/env/prop_metal_shelf.png", Vector2(hw - 58.0, -hh + 40.0), Vector2.ONE, -3, "WarehouseRackRight")
			_add_sprite_prop("res://assets/textures/env/prop_generator.png", Vector2(-hw + 56.0, hh - 52.0), Vector2.ONE, -3, "WarehouseGenerator")
			_add_sprite_prop("res://assets/textures/env/prop_table.png", Vector2(hw - 62.0, hh - 54.0), Vector2.ONE, -3, "WarehouseDesk")
		"power":
			_add_sprite_prop("res://assets/textures/env/prop_generator.png", Vector2(-hw + 56.0, -hh + 48.0), Vector2(1.08, 1.08), -3, "PowerGenLeft")
			_add_sprite_prop("res://assets/textures/env/prop_generator.png", Vector2(hw - 56.0, -hh + 48.0), Vector2(1.08, 1.08), -3, "PowerGenRight")
			_add_sprite_prop("res://assets/textures/env/prop_metal_shelf.png", Vector2(hw - 58.0, hh - 52.0), Vector2.ONE, -3, "PowerControlRack")
			var gen_glow: PointLight2D = PointLight2D.new()
			gen_glow.texture = UITheme.radial_light_texture()
			gen_glow.color = Color("#38BDF8")
			gen_glow.energy = 0.55
			gen_glow.height = 60.0
			gen_glow.texture_scale = 1.1
			gen_glow.position = Vector2(0.0, -hh + 48.0)
			gen_glow.enabled = false
			add_child(gen_glow)
			_indoor_lights.append(gen_glow)
		"police":
			_add_sprite_prop("res://assets/textures/env/prop_metal_shelf.png", Vector2(-hw + 56.0, -hh + 40.0), Vector2.ONE, -3, "PoliceArmoryRack")
			_add_sprite_prop("res://assets/textures/env/prop_table.png", Vector2(hw - 58.0, -hh + 44.0), Vector2.ONE, -3, "PoliceDispatchDesk")
			_add_sprite_prop("res://assets/textures/env/prop_cot_bed.png", Vector2(-hw + 56.0, hh - 52.0), Vector2.ONE, -3, "PoliceCot")
		"cryo":
			_add_sprite_prop("res://assets/textures/env/prop_clinic_gurney.png", Vector2(-hw + 62.0, -hh + 52.0), Vector2.ONE, -3, "CryoPodGurney")
			_add_sprite_prop("res://assets/textures/env/prop_med_cabinet.png", Vector2(hw - 42.0, -hh + 46.0), Vector2.ONE, -3, "CryoMedCabinet")
			_add_sprite_prop("res://assets/textures/env/prop_metal_shelf.png", Vector2(-hw + 58.0, hh - 50.0), Vector2.ONE, -3, "CryoTankRack")
			var cryo_glow: PointLight2D = PointLight2D.new()
			cryo_glow.texture = UITheme.radial_light_texture()
			cryo_glow.color = Color("#22D3EE")
			cryo_glow.energy = 0.65
			cryo_glow.height = 60.0
			cryo_glow.texture_scale = 1.15
			cryo_glow.position = Vector2(0.0, -hh + 54.0)
			cryo_glow.enabled = false
			add_child(cryo_glow)
			_indoor_lights.append(cryo_glow)
		"lab":
			_add_sprite_prop("res://assets/textures/env/prop_metal_shelf.png", Vector2(-hw + 58.0, -hh + 42.0), Vector2.ONE, -3, "LabReagentRack")
			_add_sprite_prop("res://assets/textures/env/prop_table.png", Vector2(hw - 58.0, -hh + 46.0), Vector2.ONE, -3, "LabAnalysisBench")
			_add_sprite_prop("res://assets/textures/env/prop_med_cabinet.png", Vector2(-hw + 44.0, hh - 52.0), Vector2.ONE, -3, "LabBioLocker")
			_add_sprite_prop("res://assets/textures/env/prop_generator.png", Vector2(hw - 56.0, hh - 52.0), Vector2.ONE, -3, "LabSeparator")
			var lab_glow: PointLight2D = PointLight2D.new()
			lab_glow.texture = UITheme.radial_light_texture()
			lab_glow.color = Color("#38BDF8")
			lab_glow.energy = 0.58
			lab_glow.height = 58.0
			lab_glow.texture_scale = 1.1
			lab_glow.position = Vector2(0.0, 0.0)
			lab_glow.enabled = false
			add_child(lab_glow)
			_indoor_lights.append(lab_glow)
		_:
			_add_sprite_prop("res://assets/textures/env/prop_table.png", Vector2(-hw + 54.0, -hh + 44.0), Vector2.ONE, -3, "InteriorTable")

func _add_hardware_shelf(prop_position: Vector2) -> void:
	var shelf := ColorRect.new()
	shelf.position = prop_position
	shelf.size = Vector2(65, 16)
	shelf.color = Color("#263746")
	shelf.z_index = -3
	add_child(shelf)

	var top_rail := ColorRect.new()
	top_rail.position = prop_position + Vector2(0, 1)
	top_rail.size = Vector2(65, 2)
	top_rail.color = Color("#647B88")
	top_rail.z_index = -2
	add_child(top_rail)

	for stripe_index in range(4):
		var stripe := Polygon2D.new()
		stripe.polygon = PackedVector2Array([
			Vector2(0, 0), Vector2(5, 0), Vector2(-1, 11), Vector2(-6, 11)
		])
		stripe.position = prop_position + Vector2(12 + stripe_index * 13, 4)
		stripe.color = Color("#D6A53D")
		stripe.z_index = -1
		add_child(stripe)

func _add_hardware_crate(prop_position: Vector2) -> void:
	var body := ColorRect.new()
	body.position = prop_position
	body.size = Vector2(34, 30)
	body.color = Color("#563E2B")
	body.z_index = -3
	add_child(body)

	var slat := ColorRect.new()
	slat.position = prop_position + Vector2(3, 5)
	slat.size = Vector2(28, 3)
	slat.color = Color("#846342")
	slat.z_index = -2
	add_child(slat)
	var cross := Polygon2D.new()
	cross.polygon = PackedVector2Array([
		Vector2(-2, 0), Vector2(2, 0), Vector2(25, 21), Vector2(21, 21)
	])
	cross.position = prop_position + Vector2(5, 5)
	cross.color = Color("#755638")
	cross.z_index = -1
	add_child(cross)
	var label_plate := ColorRect.new()
	label_plate.position = prop_position + Vector2(12, 12)
	label_plate.size = Vector2(10, 6)
	label_plate.color = Color("#D6A53D")
	label_plate.z_index = 0
	add_child(label_plate)

func _add_hardware_anvil(prop_position: Vector2) -> void:
	var anvil := Polygon2D.new()
	anvil.polygon = PackedVector2Array([
		Vector2(-10, -5), Vector2(-4, -10), Vector2(12, -10), Vector2(17, -6),
		Vector2(11, 0), Vector2(6, 2), Vector2(8, 15), Vector2(12, 20),
		Vector2(-12, 20), Vector2(-8, 15), Vector2(-5, 2), Vector2(-15, 0)
	])
	anvil.position = prop_position
	anvil.color = Color("#536471")
	anvil.z_index = -2
	add_child(anvil)

	var anvil_edge := Polygon2D.new()
	anvil_edge.polygon = PackedVector2Array([
		Vector2(-14, -1), Vector2(-10, -5), Vector2(13, -5), Vector2(9, -1), Vector2(-6, 1)
	])
	anvil_edge.position = prop_position + Vector2(0, -5)
	anvil_edge.color = Color("#A9BAC2")
	anvil_edge.z_index = -1
	add_child(anvil_edge)

func _add_rect_prop(prop_position: Vector2, prop_size: Vector2, prop_color: Color) -> void:
	var prop := ColorRect.new()
	prop.position = prop_position
	prop.size = prop_size
	prop.color = prop_color
	prop.z_index = -3
	add_child(prop)

func _make_prompt(text: String, prompt_position: Vector2, width: float = 300.0) -> WorldInteractionPrompt:
	var prompt := WorldInteractionPrompt.new()
	prompt.position = prompt_position + Vector2(width * 0.5, 12.0)
	prompt.configure(text, width)
	return prompt

func set_workbench_enabled(enabled: bool) -> void:
	workbench_enabled = enabled

func _add_interactive_door(center: Vector2, door_w: float, wall_t: float) -> void:
	_door_body = StaticBody2D.new()
	_door_body.position = center
	# Bit 2 blocks physics bodies/bullets; bit 16 isolates solid building walls/closed doors for sight occlusion.
	_door_body.collision_layer = 2 | 16
	_door_body.collision_mask = 0
	_door_shape = CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(door_w, wall_t)
	_door_shape.shape = sh
	_door_shape.disabled = door_open
	_door_body.add_child(_door_shape)

	_door_leaf_rest_pos = Vector2(-door_w * 0.5, 0.0)
	_door_leaf = Node2D.new()
	_door_leaf.name = "DoorLeafPivot"
	_door_leaf.position = _door_leaf_rest_pos
	_door_leaf.z_index = 3
	if ResourceLoader.exists("res://assets/textures/env/door_leaf.png"):
		var leaf_sp := Sprite2D.new()
		leaf_sp.name = "DoorLeafSprite"
		leaf_sp.texture = UITheme.load_lit_texture("res://assets/textures/env/door_leaf.png")
		leaf_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		leaf_sp.centered = false
		leaf_sp.position = Vector2(0.0, -7.0)
		_door_leaf.add_child(leaf_sp)
	else:
		var leaf_rect := ColorRect.new()
		leaf_rect.position = Vector2(0.0, -5.0)
		leaf_rect.size = Vector2(door_w, 10.0)
		leaf_rect.color = Color("#78350F")
		_door_leaf.add_child(leaf_rect)
	_door_body.add_child(_door_leaf)
	add_child(_door_body)

func toggle_door() -> void:
	door_open = not door_open
	if is_instance_valid(_door_shape):
		_door_shape.set_deferred("disabled", door_open)
	if is_instance_valid(_door_leaf):
		var tw := create_tween()
		tw.tween_property(_door_leaf, "rotation", -PI * 0.48 if door_open else 0.0, 0.16)
	SoundFX.play("door_creak", 0.08, -6.0)
	if door_open:
		emit_signal("door_opened")
		var pl := get_tree().get_first_node_in_group("player") as Node2D
		wake_sleepers(pl.global_position if is_instance_valid(pl) else get_door_center())
	if not door_open and is_player_inside():
		var rect := get_interior_rect()
		for node in get_tree().get_nodes_in_group("survivors"):
			if is_instance_valid(node) and str(node.get("state")) == SurvivorRescue.STATE_FOLLOWING:
				if not rect.has_point(node.global_position):
					var sid := str(node.get("survivor_id"))
					if not (sid in GameData.abandoned_survivor_ids):
						GameData.abandoned_survivor_ids.append(sid)
					if node.has_method("speak"):
						node.speak("WAIT—DON'T LEAVE ME!", "CHỜ ĐÃ—ĐỪNG BỎ TÔI!", UITheme.CRIMSON, 2.4)

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if not is_instance_valid(player):
		return
	if event.keycode == KEY_F:
		var door_position := to_global(Vector2(0.0, house_size.y * 0.5))
		if player.global_position.distance_to(door_position) <= 62.0 and not is_instance_valid(_barricade):
			toggle_door()
			get_viewport().set_input_as_handled()
			return
		if interact_nearest_window(player):
			get_viewport().set_input_as_handled()
			return
	if is_safehouse() and event.keycode == KEY_F:
		if interact_generator(player):
			get_viewport().set_input_as_handled()
			return
	if is_safehouse() and workbench_enabled:
		if event.keycode == KEY_F and player.global_position.distance_to(to_global(_workbench_position)) <= 64.0:
			emit_signal("workbench_requested")
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_C and is_player_inside():
			emit_signal("craft_requested")
			get_viewport().set_input_as_handled()

func is_generator_powered() -> bool:
	return is_safehouse() and generator_running and generator_fuel > 0.0

func get_generator_max_fuel() -> float:
	var rank: int = GameData.get_active_safehouse_rank("field_generator")
	return 100.0 * (1.0 + 0.15 * float(rank))

func get_generator_world_pos() -> Vector2:
	return to_global(_generator_position)

func reset_safehouse_generator() -> void:
	if not is_safehouse():
		return
	generator_running = false
	generator_fuel = 0.55 * get_generator_max_fuel()
	_generator_hum_cd = 0.0
	if is_instance_valid(_generator_light):
		_generator_light.energy = 0.0
		_generator_light.enabled = false
	if is_instance_valid(_generator_sprite):
		_generator_sprite.position = _generator_position
		_generator_sprite.modulate = Color.WHITE
	_maybe_queue_redraw()

func refuel_generator(consume_scrap: bool = true) -> bool:
	if not is_safehouse():
		return false
	var max_fuel: float = get_generator_max_fuel()
	if generator_fuel >= max_fuel - 0.5:
		return false
	if consume_scrap:
		if GameData.run_gold < GEN_REFUEL_SCRAP:
			SoundFX.play("deny", 0.05, -6.0)
			FloatingText.spawn(get_generator_world_pos() + Vector2(0, -24), GameData.t("NEED 10 SCRAP FOR FUEL", "CẦN 10 PHẾ LIỆU ĐỔ XĂNG"), UITheme.CRIMSON, 13)
			return false
		GameData.run_gold -= GEN_REFUEL_SCRAP
		GameData.emit_signal("gold_updated", GameData.total_gold, GameData.run_gold)
	generator_fuel = minf(max_fuel, generator_fuel + GEN_REFUEL_AMOUNT)
	var pct: float = clampf((generator_fuel / maxf(1.0, max_fuel)) * 100.0, 0.0, 100.0)
	SoundFX.play("shop_buy", 0.06, -6.0)
	FloatingText.spawn(get_generator_world_pos() + Vector2(0, -24), GameData.t("GENERATOR FUELED (%.0f%%)", "ĐÃ ĐỔ XĂNG MÁY PHÁT (%.0f%%)") % pct, UITheme.GREEN, 13)
	if GameData.has_perk("bastion_pulse") and get_tree():
		var pl: Node = get_tree().get_first_node_in_group("player")
		if is_instance_valid(pl) and pl.has_method("heal"):
			pl.call("heal", 18.0)
		FloatingText.spawn(get_generator_world_pos() + Vector2(0.0, -44.0), GameData.t("BASTION SURGE! +18 HP", "XUNG PHÁO ĐÀI! +18 MÁU"), Color("#38BDF8"), 13)
	_maybe_queue_redraw()
	return true

func set_generator_running(active: bool) -> bool:
	if not is_safehouse():
		return false
	if active:
		if generator_fuel <= 0.0:
			return false
		if not generator_running:
			generator_running = true
			_generator_hum_cd = 1.5
			SoundFX.play("generator_start", 0.04, -4.0)
			var arena := _get_arena_node()
			if arena and arena.has_method("emit_noise"):
				arena.emit_noise(get_generator_world_pos(), 480.0, 2)
			FloatingText.spawn(get_generator_world_pos() + Vector2(0, -28), GameData.t("GENERATOR ONLINE — FLOODLIGHTS ON!", "MÁY PHÁT ĐÃ BẬT — ĐÈN PHA SÁNG!"), UITheme.AMBER, 14)
	else:
		if generator_running:
			generator_running = false
			SoundFX.play("click", 0.06, -5.0)
			FloatingText.spawn(get_generator_world_pos() + Vector2(0, -24), GameData.t("GENERATOR SHUT DOWN", "ĐÃ TẮT MÁY PHÁT"), UITheme.MUTED, 13)
		if is_instance_valid(_generator_light):
			_generator_light.energy = 0.0
			_generator_light.enabled = false
		if is_instance_valid(_generator_sprite):
			_generator_sprite.position = _generator_position
			_generator_sprite.modulate = Color.WHITE
	_maybe_queue_redraw()
	return true

func interact_generator(player: Node2D) -> bool:
	if not is_safehouse() or not is_instance_valid(player):
		return false
	if player.global_position.distance_to(get_generator_world_pos()) > 64.0:
		return false
	if not generator_running:
		if generator_fuel <= 5.0:
			if not refuel_generator(true):
				return true
		set_generator_running(true)
		return true
	var max_fuel: float = get_generator_max_fuel()
	if generator_fuel < max_fuel * 0.80 and GameData.run_gold >= GEN_REFUEL_SCRAP:
		refuel_generator(true)
		return true
	set_generator_running(false)
	return true

func _add_wall(center: Vector2, sz: Vector2) -> void:
	var body := StaticBody2D.new()
	body.position = center
	body.collision_layer = 2 | 16 # Bit 2 blocks movement/bullets; bit 16 marks solid vision occluders.
	body.collision_mask = 0
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = sz
	cs.shape = shape
	body.add_child(cs)

	var cap_tex := UITheme.load_lit_texture("res://assets/textures/env/facade_wall_cap.png", true)
	if cap_tex != null:
		var wall_sp := Sprite2D.new()
		wall_sp.name = "WallCap"
		wall_sp.texture = cap_tex
		wall_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		wall_sp.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		wall_sp.region_enabled = true
		wall_sp.region_rect = Rect2(0.0, 0.0, sz.x, sz.y)
		wall_sp.z_index = 2
		body.add_child(wall_sp)
	else:
		var vis := ColorRect.new()
		vis.position = -sz * 0.5
		vis.size = sz
		vis.color = Color("#475569")
		vis.z_index = 2
		body.add_child(vis)
	add_child(body)

func _add_side_wall_with_window(side_x: float, hh: float, wall_t: float, win_h: float = WINDOW_HEIGHT) -> void:
	var seg_h := (house_size.y - win_h) * 0.5
	if seg_h > 0.0:
		_add_wall(Vector2(side_x, -hh + seg_h * 0.5), Vector2(wall_t, seg_h))
		_add_wall(Vector2(side_x, hh - seg_h * 0.5), Vector2(wall_t, seg_h))
	_add_interactive_window(Vector2(side_x, 0.0), -1.0 if side_x < 0.0 else 1.0, win_h, wall_t)

func _add_interactive_window(center: Vector2, side: float, win_h: float, wall_t: float) -> void:
	var idx := _windows.size()
	var body := StaticBody2D.new()
	body.name = "HouseWindow_%d" % idx
	body.position = center
	# Bit 2 blocks walking; omit bit 16 so flashlight & sightlines pass through unbarricaded windows.
	body.collision_layer = 2
	body.collision_mask = 0
	body.add_to_group("house_windows")
	body.set_meta("house_window", {"house": self, "index": idx})

	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(wall_t, win_h)
	cs.shape = shape
	body.add_child(cs)

	# Window sill caps
	for cap_y in [-win_h * 0.5, win_h * 0.5 - 4.0]:
		var cap := ColorRect.new()
		cap.position = Vector2(-wall_t * 0.5 - 1.0, cap_y)
		cap.size = Vector2(wall_t + 2.0, 4.0)
		cap.color = Color("#64748B")
		cap.z_index = 2
		body.add_child(cap)

	var glass_rect := ColorRect.new()
	glass_rect.position = Vector2(-3.0, -win_h * 0.5 + 4.0)
	glass_rect.size = Vector2(6.0, win_h - 8.0)
	glass_rect.color = Color(0.56, 0.86, 0.98, 0.65)
	glass_rect.z_index = 2
	body.add_child(glass_rect)

	var shard_visuals := Node2D.new()
	shard_visuals.visible = false
	shard_visuals.z_index = 2
	for sy in [-win_h * 0.36, -win_h * 0.10, win_h * 0.14, win_h * 0.34]:
		var shard := Polygon2D.new()
		shard.polygon = PackedVector2Array([
			Vector2(-4.0, sy - 4.0),
			Vector2(4.0, sy - 1.0),
			Vector2(-2.0, sy + 4.0),
		])
		shard.color = Color(0.75, 0.92, 1.0, 0.80)
		shard_visuals.add_child(shard)
	body.add_child(shard_visuals)

	if _window_textures.is_empty():
		for st_key in ["closed", "open", "broken", "cleared"]:
			var tp := "res://assets/textures/env/win_%s.png" % st_key
			if ResourceLoader.exists(tp):
				_window_textures[st_key] = UITheme.load_lit_texture(tp)

	var win_sprite: Sprite2D = null
	if _window_textures.has("closed"):
		win_sprite = Sprite2D.new()
		win_sprite.name = "WindowSprite"
		win_sprite.texture = _window_textures["closed"]
		win_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		win_sprite.z_index = 2
		body.add_child(win_sprite)
		glass_rect.visible = false
		for child in body.get_children():
			if child is ColorRect and child != glass_rect:
				(child as ColorRect).visible = false

	add_child(body)

	var prompt := _make_prompt("", center + Vector2(side * 28.0, -28.0), 270.0)
	prompt.visible = false
	add_child(prompt)

	_windows.append({
		"id": idx,
		"side": side,
		"local_pos": center,
		"state": "closed",
		"hp": 40.0,
		"body": body,
		"shape": cs,
		"glass_rect": glass_rect,
		"shard_visuals": shard_visuals,
		"win_sprite": win_sprite,
		"barricade": null,
		"prompt": prompt,
		"build_progress": 0.0,
		"win_h": win_h,
	})

func _sync_window_visual(win: Dictionary) -> void:
	var st := str(win.get("state", "closed"))
	var wsp: Sprite2D = win.get("win_sprite")
	var glass: ColorRect = win.get("glass_rect")
	var shards: Node2D = win.get("shard_visuals")
	if is_instance_valid(wsp) and _window_textures.has(st):
		wsp.texture = _window_textures[st]
		wsp.visible = true
		if is_instance_valid(glass):
			glass.visible = false
		if is_instance_valid(shards):
			shards.visible = false
		return
	if is_instance_valid(glass):
		glass.visible = (st == "closed" or st == "open")
		if st == "open":
			var win_h := float(win["win_h"])
			glass.size.y = 10.0
			glass.position.y = -win_h * 0.5 + 4.0
			glass.modulate.a = 0.35
	if is_instance_valid(shards):
		shards.visible = (st == "broken")

func interact_nearest_window(player: Node2D) -> bool:
	if not is_instance_valid(player):
		return false
	if bool(player.get_meta("window_vaulting", false)):
		return false
	var best_idx := -1
	var best_dist := 56.0
	for i in range(_windows.size()):
		var win: Dictionary = _windows[i]
		if is_instance_valid(win.get("barricade")):
			continue
		var d := player.global_position.distance_to(to_global(win["local_pos"]))
		if d <= best_dist:
			best_dist = d
			best_idx = i
	if best_idx < 0:
		return false
	var target_win: Dictionary = _windows[best_idx]
	var st := str(target_win["state"])
	if st == "closed":
		target_win["state"] = "open"
		SoundFX.play("click", 0.08, -6.0)
		var glass: ColorRect = target_win["glass_rect"]
		if is_instance_valid(glass) and not is_instance_valid(target_win.get("win_sprite")):
			var win_h := float(target_win["win_h"])
			var tw := create_tween()
			tw.tween_property(glass, "size:y", 10.0, 0.14)
			tw.parallel().tween_property(glass, "position:y", -win_h * 0.5 + 4.0, 0.14)
			tw.parallel().tween_property(glass, "modulate:a", 0.35, 0.14)
		else:
			_sync_window_visual(target_win)
		wake_sleepers(to_global(target_win["local_pos"]))
		return true
	if st == "open" or st == "broken" or st == "cleared":
		_vault_player_through_window(player, target_win)
		return true
	return false

func clear_window_glass(idx: int) -> bool:
	if idx < 0 or idx >= _windows.size():
		return false
	var win: Dictionary = _windows[idx]
	if is_instance_valid(win.get("barricade")) or str(win.get("state", "")) != "broken":
		return false
	win["state"] = "cleared"
	_sync_window_visual(win)
	var win_pos := to_global(win["local_pos"])
	SoundFX.play("click", 0.08, -4.0, 1.35)
	_spawn_glass_shards(win_pos, Vector2(float(win["side"]), 0.0))
	FloatingText.spawn(win_pos, GameData.t("GLASS CLEARED", "ĐÃ DỌN KÍNH"), UITheme.CYAN, 12)
	return true

func _vault_player_through_window(player: Node2D, win: Dictionary) -> void:
	var win_global: Vector2 = to_global(win["local_pos"])
	var side := float(win["side"])
	var outside_pt := win_global + Vector2(side * 36.0, 0.0)
	var inside_pt := win_global + Vector2(-side * 36.0, 0.0)
	var on_outside := (player.global_position.x - win_global.x) * side >= 0.0
	var dest_pt := inside_pt if on_outside else outside_pt

	if "stamina" in player:
		player.stamina = maxf(0.0, float(player.stamina) - 10.0)
		if "max_stamina" in player:
			player.emit_signal("stamina_changed", player.stamina, player.max_stamina)

	var win_body: StaticBody2D = win["body"]
	if is_instance_valid(win_body) and player is PhysicsBody2D:
		player.add_collision_exception_with(win_body)
	player.set_meta("window_vaulting", true)
	SoundFX.play("window_vault", 0.08, -5.0)

	if "_squash_scale" in player:
		player.set("_squash_scale", Vector2(1.18, 0.82))

	var tw := player.create_tween()
	tw.tween_property(player, "global_position", dest_pt, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		if is_instance_valid(player):
			player.set_meta("window_vaulting", false)
			if is_instance_valid(win_body) and player is PhysicsBody2D:
				player.remove_collision_exception_with(win_body)
			if player.has_method("trigger_vault_surge"):
				player.call("trigger_vault_surge", dest_pt)
	)

	if str(win["state"]) == "broken" and randf() < 0.25:
		if "bleeding_time" in player:
			player.bleeding_time = maxf(float(player.bleeding_time), 6.0)
		if player.has_method("add_panic_spike"):
			player.add_panic_spike(0.18)
		FloatingText.spawn(dest_pt + Vector2(0, -24), GameData.t("CUT ON GLASS!", "ĐỨT TAY VÌ KÍNH!"), UITheme.CRIMSON, 13)
	wake_sleepers(dest_pt)

func barricade_window(idx: int, consume_resources: bool = true) -> bool:
	if idx < 0 or idx >= _windows.size():
		return false
	var win: Dictionary = _windows[idx]
	if is_instance_valid(win.get("barricade")):
		return false
	if consume_resources:
		if GameData.run_gold < WINDOW_BARRICADE_SCRAP or int(GameData.run_materials.get("wood_planks", 0)) < WINDOW_BARRICADE_PLANKS:
			return false
		GameData.run_gold -= WINDOW_BARRICADE_SCRAP
		GameData.run_materials["wood_planks"] = int(GameData.run_materials["wood_planks"]) - WINDOW_BARRICADE_PLANKS
		GameData.emit_signal("gold_updated", GameData.total_gold, GameData.run_gold)
		GameData.emit_signal("materials_updated", GameData.run_materials)
		GameData.emit_signal("survival_resources_updated")
		GameData.record_barricade_built()

	var barricade := BARRICADE_SCRIPT.new() as StaticBody2D
	if barricade.has_method("configure"):
		var win_hp: float = WINDOW_BARRICADE_HP * GameData.get_barricade_hp_multiplier()
		barricade.configure(win_hp, true, float(win["win_h"]))
	barricade.position = win["local_pos"]
	add_child(barricade)
	win["barricade"] = barricade
	win["build_progress"] = 0.0

	var win_body: StaticBody2D = win["body"]
	if is_instance_valid(win_body):
		win_body.collision_layer = 2 | 16
	if barricade.has_signal("destroyed"):
		barricade.destroyed.connect(func():
			win["barricade"] = null
			if is_instance_valid(win_body):
				win_body.collision_layer = 2
		)

	SoundFX.play("barricade_build", 0.06, -5.0)
	FloatingText.spawn(to_global(win["local_pos"]), GameData.t("BARRICADE BUILT", "ĐÃ DỰNG BARRICADE"), UITheme.AMBER, 14)
	return true

func damage_window(idx: int, amount: float, from_pos: Vector2 = Vector2.ZERO, attacker: Node = null) -> void:
	if idx < 0 or idx >= _windows.size():
		return
	var win: Dictionary = _windows[idx]
	var barricade: Node = win.get("barricade")
	if is_instance_valid(barricade) and barricade.has_method("take_damage"):
		barricade.take_damage(amount, attacker)
		return
	if str(win["state"]) != "closed":
		return
	if is_instance_valid(attacker) and not bool(attacker.get("is_dead")):
		if GameData.get_active_safehouse_rank("perimeter_wire") > 0 and attacker.has_method("apply_emp_slow"):
			attacker.apply_emp_slow(1.5)
		if GameData.has_perk("barricade_thorns"):
			if attacker.has_method("apply_bleed"):
				attacker.apply_bleed(4.0, 8.0)
			if attacker.has_method("take_damage"):
				attacker.take_damage(36.0, to_global(win["local_pos"]), false, 60.0, 2, false)
	win["hp"] = float(win["hp"]) - amount
	if float(win["hp"]) <= 0.0:
		win["hp"] = 0.0
		win["state"] = "broken"
		_sync_window_visual(win)
		var win_pos := to_global(win["local_pos"])
		SoundFX.play("glass_shatter", 0.10, -4.5)
		var burst_dir := (win_pos - from_pos).normalized() if from_pos != Vector2.ZERO else Vector2(float(win["side"]), 0.0)
		_spawn_glass_shards(win_pos, burst_dir)
		if GameData.has_perk("shatter_shrapnel"):
			_trigger_shatter_shrapnel(win_pos)
		var arena := _get_arena_node()
		if arena and arena.has_method("emit_noise"):
			arena.emit_noise(win_pos, 420.0, 3)
		var hud := get_tree().get_first_node_in_group("game_hud")
		if is_instance_valid(hud) and hud.has_method("add_sound_ripple"):
			hud.add_sound_ripple(win_pos, UITheme.AMBER)
		FloatingText.spawn(win_pos, GameData.t("GLASS SHATTERED!", "VỠ KÍNH!"), UITheme.CYAN, 13)

func _trigger_shatter_shrapnel(origin: Vector2) -> void:
	for z in get_tree().get_nodes_in_group("zombies"):
		if is_instance_valid(z) and not z.get("is_dead") and (z as Node2D).global_position.distance_to(origin) <= 115.0:
			if z.has_method("apply_bleed"):
				z.apply_bleed(4.0, 4.0)
			if z.has_method("take_damage"):
				z.take_damage(45.0, origin, true, 220.0)
	var scene := get_tree().current_scene
	if is_instance_valid(scene):
		var ring := Polygon2D.new()
		var rpts := PackedVector2Array()
		for i in range(16):
			rpts.append(Vector2.from_angle((TAU / 16.0) * float(i)) * 115.0)
		ring.polygon = rpts
		ring.color = Color(0.56, 0.88, 1.0, 0.48)
		ring.global_position = origin
		ring.scale = Vector2(0.2, 0.2)
		ring.z_index = 6
		scene.add_child(ring)
		var rtw := ring.create_tween()
		rtw.tween_property(ring, "scale", Vector2.ONE, 0.18)
		rtw.parallel().tween_property(ring, "modulate:a", 0.0, 0.22)
		rtw.tween_callback(ring.queue_free)
	if randf() < 0.50:
		GameData.add_wood_planks(1)
		FloatingText.spawn(origin + Vector2(0, -40), GameData.t("+1 PLANK SALVAGED", "+1 VÁN THU HỒI"), UITheme.AMBER, 12)
	FloatingText.spawn(origin + Vector2(0, -24), GameData.t("RAZOR SHRAPNEL!", "MẢNH VỠ SẮC!"), UITheme.CYAN, 13)

func _get_arena_node() -> Node:
	var cur := get_tree().current_scene
	if is_instance_valid(cur) and cur.has_method("emit_noise"):
		return cur
	var p := get_parent()
	while is_instance_valid(p):
		if p.has_method("emit_noise"):
			return p
		p = p.get_parent()
	return cur

func _spawn_glass_shards(pos: Vector2, dir: Vector2) -> void:
	var arena := _get_arena_node()
	var parent_layer: Node = arena.get("props_layer") if arena and "props_layer" in arena else get_parent()
	if not is_instance_valid(parent_layer):
		return
	var base_dir := dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	for _i in range(8):
		var sp := ColorRect.new()
		sp.size = Vector2(randf_range(3.0, 6.0), randf_range(2.0, 4.0))
		sp.color = Color(0.76, 0.93, 1.0, 0.9)
		sp.position = pos + Vector2(randf_range(-6.0, 6.0), randf_range(-12.0, 12.0))
		sp.rotation = randf_range(0.0, TAU)
		sp.z_index = 6
		parent_layer.add_child(sp)
		var vel := base_dir.rotated(randf_range(-0.9, 0.9)) * randf_range(22.0, 56.0)
		var tw := sp.create_tween()
		tw.tween_property(sp, "position", sp.position + vel, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(sp, "rotation", sp.rotation + randf_range(-3.0, 3.0), 0.25)
		tw.parallel().tween_property(sp, "modulate:a", 0.0, 0.28)
		tw.tween_callback(sp.queue_free)

func get_windows() -> Array[Dictionary]:
	return _windows

func get_window_approach_points(idx: int) -> Dictionary:
	if idx < 0 or idx >= _windows.size():
		return {}
	var win: Dictionary = _windows[idx]
	var center := to_global(win["local_pos"])
	var side := float(win["side"])
	var is_barricaded := is_instance_valid(win.get("barricade"))
	var st := str(win["state"])
	return {
		"center": center,
		"outside": center + Vector2(side * 36.0, 0.0),
		"inside": center + Vector2(-side * 36.0, 0.0),
		"passable": (st == "open" or st == "broken" or st == "cleared") and not is_barricaded,
		"barricaded": is_barricaded,
		"state": st,
	}

func _process(delta: float) -> void:
	_neon_clock += delta
	if is_instance_valid(_neon_glow_sprite):
		var pulse := 0.20 + 0.06 * sin(_neon_clock * 3.4 + position.x * 0.02)
		_neon_glow_sprite.modulate.a = pulse
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if _roof_node:
		var peeking_window := false
		if not _player_inside and not door_open and is_instance_valid(player):
			for win in _windows:
				if is_instance_valid(win.get("barricade")):
					continue
				if player.global_position.distance_to(to_global(win["local_pos"])) <= 92.0:
					peeking_window = true
					break
		var near_open_door: bool = door_open and is_instance_valid(player) and get_interior_rect().grow(120.0).has_point(player.global_position)
		var revealed := _player_inside or near_open_door or peeking_window
		var target_a := 0.06 if revealed else 1.0
		_roof_alpha = lerpf(_roof_alpha, target_a, clampf(10.0 * delta, 0.0, 1.0))
		_roof_node.modulate.a = _roof_alpha
	if is_instance_valid(_interior_plaque_node):
		var target_plaque_a: float = (0.22 if is_safehouse() else 0.28) if _player_inside else 0.90
		_interior_plaque_node.modulate.a = lerpf(_interior_plaque_node.modulate.a, target_plaque_a, clampf(10.0 * delta, 0.0, 1.0))
	if _player_inside and GameData.has_perk("steel_bracing"):
		var repair_amount: float = 8.0 * delta
		if is_instance_valid(_barricade) and _barricade.has_method("repair"):
			_barricade.call("repair", repair_amount)
		for win: Dictionary in _windows:
			var win_barricade: Node = win.get("barricade") as Node
			if is_instance_valid(win_barricade) and win_barricade.has_method("repair"):
				win_barricade.call("repair", repair_amount)
	var within_cam_range: bool = (global_position.distance_squared_to(player.global_position) <= 420.0 * 420.0) if is_instance_valid(player) else true
	var indoor_lights_on: bool = (_roof_alpha < 0.96) and within_cam_range
	for l: PointLight2D in _indoor_lights:
		if is_instance_valid(l):
			l.enabled = indoor_lights_on
	var arena_for_light: Node = _get_arena_node()
	var blackout_on: bool = is_instance_valid(arena_for_light) and bool(arena_for_light.get("_blackout_active"))
	var night_or_horde: bool = GameData.is_night_time() or (is_instance_valid(arena_for_light) and str(arena_for_light.get("phase")) == "horde")
	if is_instance_valid(_doorway_light):
		var doorway_radius: float = 380.0 if GameData.get("low_fx_mode") == true else 520.0
		var doorway_in_range: bool = (global_position.distance_squared_to(player.global_position) <= doorway_radius * doorway_radius) if is_instance_valid(player) else true
		_doorway_light.enabled = night_or_horde and (not blackout_on) and doorway_in_range
	if is_instance_valid(_generator_light):
		_generator_light.enabled = generator_running and generator_fuel > 0.0 and (_roof_alpha < 0.96 or blackout_on)
	_update_world_label_visibility()

	if not is_instance_valid(player):
		if _door_prompt:
			_door_prompt.visible = false
		if _bench_prompt:
			_bench_prompt.visible = false
		if _generator_prompt:
			_generator_prompt.visible = false
		for win in _windows:
			if is_instance_valid(win.get("prompt")):
				win["prompt"].visible = false
		_maybe_queue_redraw()
		return
	if get_interior_rect().has_point(player.global_position):
		wake_sleepers(player.global_position)
	var any_window_building := false
	for i in range(_windows.size()):
		var win: Dictionary = _windows[i]
		var w_prompt: WorldInteractionPrompt = win.get("prompt")
		if not is_instance_valid(w_prompt):
			continue
		var win_pos := to_global(win["local_pos"])
		var is_barricaded := is_instance_valid(win.get("barricade"))
		var near_win := not is_barricaded and player.global_position.distance_to(win_pos) <= 56.0
		w_prompt.visible = near_win
		if near_win and GameData.is_barricade_held():
			any_window_building = true
			if GameData.run_gold < WINDOW_BARRICADE_SCRAP or int(GameData.run_materials.get("wood_planks", 0)) < WINDOW_BARRICADE_PLANKS:
				win["build_progress"] = 0.0
				w_prompt.set_prompt(GameData.t("NEED 2 PLANKS + 8 SCRAP", "CẦN 2 TẤM GỖ + 8 PHẾ LIỆU"), UITheme.CRIMSON)
			else:
				win["build_progress"] = minf(1.0, float(win["build_progress"]) + delta / 0.85)
				w_prompt.set_prompt(GameData.t("BARRICADING... %.0f%%", "ĐANG ĐÓNG VÁN... %.0f%%") % (float(win["build_progress"]) * 100.0), UITheme.AMBER)
				if player.has_method("set_searching"):
					player.set_searching(true)
				if float(win["build_progress"]) >= 1.0:
					if barricade_window(i, true) and player.has_method("set_searching"):
						player.set_searching(false)
		else:
			win["build_progress"] = 0.0
			if near_win:
				var st: String = str(win["state"])
				var ik: String = GameData.prompt_key("interact")
				var bk: String = GameData.prompt_key("barricade")
				var w_act: String = GameData.t("[%s] OPEN" % ik, "[%s] MỞ" % ik)
				if st == "open" or st == "cleared":
					w_act = GameData.t("[%s] VAULT" % ik, "[%s] TRÈO QUA" % ik)
				elif st == "broken":
					w_act = GameData.t("[%s] VAULT (GLASS!)  |  [MELEE] CLEAR" % ik, "[%s] TRÈO QUA (KÍNH!)  |  [CẬN CHIẾN] DỌN" % ik)
				w_prompt.set_prompt("%s  |  %s" % [w_act, GameData.t("[HOLD %s] BARRICADE (2+8)" % bk, "[GIỮ %s] ĐÓNG VÁN (2+8)" % bk)])
	if _door_prompt:
		var door_position := to_global(Vector2(0.0, house_size.y * 0.5))
		_door_prompt.visible = (
			not is_instance_valid(_barricade)
			and player.global_position.distance_to(door_position) <= 62.0
		)
		_building_barricade = _door_prompt.visible and GameData.is_barricade_held()
		if _building_barricade:
			if GameData.run_gold < 15 or int(GameData.run_materials.get("wood_planks", 0)) < 3:
				_barricade_build_progress = 0.0
				_door_prompt.set_prompt(GameData.t("NEED 3 PLANKS + 15 SCRAP", "CẦN 3 TẤM GỖ + 15 PHẾ LIỆU"), UITheme.CRIMSON)
			else:
				_barricade_build_progress = minf(1.0, _barricade_build_progress + delta)
				_door_prompt.set_prompt(GameData.t("BARRICADING... %.0f%%", "ĐANG ĐÓNG VÁN... %.0f%%") % (_barricade_build_progress * 100.0), UITheme.AMBER)
				if is_instance_valid(player) and player.has_method("set_searching"):
					player.set_searching(true)
				if _barricade_build_progress >= 1.0 and GameData.consume_barricade_resources():
					_barricade = BARRICADE_SCRIPT.new() as StaticBody2D
					var door_bar_hp: float = 120.0 * GameData.get_barricade_hp_multiplier()
					if not is_equal_approx(door_bar_hp, 120.0) and _barricade.has_method("configure"):
						_barricade.configure(door_bar_hp, false, 68.0)
					_barricade.position = Vector2(0.0, house_size.y * 0.5 - 8.0)
					add_child(_barricade)
					GameData.record_barricade_built()
					_barricade_build_progress = 0.0
					SoundFX.play("barricade_build", 0.06, -5.0)
					FloatingText.spawn(door_position, GameData.t("BARRICADE BUILT", "ĐÃ DỰNG BARRICADE"), UITheme.AMBER, 14)
					if player.has_method("set_searching"):
						player.set_searching(false)
		else:
			_barricade_build_progress = 0.0
			if not any_window_building and player.has_method("set_searching") and bool(player.get("is_searching")) and not GameData.is_interact_held():
				player.set_searching(false)
			if _door_prompt.visible:
				var ik_d: String = GameData.prompt_key("interact")
				var bk_d: String = GameData.prompt_key("barricade")
				var door_act: String = GameData.t("[%s] CLOSE DOOR" % ik_d, "[%s] ĐÓNG CỬA" % ik_d) if door_open else GameData.t("[%s] OPEN DOOR" % ik_d, "[%s] MỞ CỬA" % ik_d)
				_door_prompt.set_prompt("%s  |  %s" % [door_act, GameData.t("[HOLD %s] BARRICADE (3 PLANKS + 15 SCRAP)" % bk_d, "[GIỮ %s] ĐÓNG VÁN (3 GỖ + 15 PHẾ LIỆU)" % bk_d)])
	if _bench_prompt:
		_bench_prompt.visible = workbench_enabled and player.global_position.distance_to(to_global(_workbench_position)) <= 64.0
		if _bench_prompt.visible:
			var ik_b: String = GameData.prompt_key("interact")
			_bench_prompt.set_prompt(GameData.t("[%s] OPEN WORKBENCH" % ik_b, "[%s] MỞ BÀN CHẾ TẠO" % ik_b))
	if is_safehouse():
		_update_safehouse_generator(delta, player)
	_maybe_queue_redraw()

func _maybe_queue_redraw() -> void:
	var win_prog: float = 0.0
	for win: Dictionary in _windows:
		win_prog += float(win.get("build_progress", 0.0))
	var gen_vis: bool = is_safehouse() and _roof_alpha < 0.75
	var dirty: bool = (
		not is_equal_approx(_barricade_build_progress, _last_drawn_barricade_prog)
		or not is_equal_approx(win_prog, _last_drawn_win_prog)
		or gen_vis != _last_drawn_gen_vis
		or (gen_vis and (not is_equal_approx(generator_fuel, _last_drawn_gen_fuel) or generator_running != _last_drawn_gen_running))
	)
	if dirty:
		_last_drawn_barricade_prog = _barricade_build_progress
		_last_drawn_win_prog = win_prog
		_last_drawn_gen_vis = gen_vis
		if gen_vis:
			_last_drawn_gen_fuel = generator_fuel
			_last_drawn_gen_running = generator_running
		queue_redraw()

func _update_safehouse_generator(delta: float, player: Node2D) -> void:
	var max_fuel: float = get_generator_max_fuel()
	if generator_running:
		_generator_vib_t += delta * 36.0
		var gen_rank: int = GameData.get_active_safehouse_rank("field_generator")
		var burn_mult: float = maxf(0.55, 1.0 - 0.12 * float(gen_rank))
		generator_fuel = maxf(0.0, generator_fuel - GEN_FUEL_BURN_RATE * burn_mult * delta)
		if is_instance_valid(_generator_sprite):
			_generator_sprite.position = _generator_position + Vector2(sin(_generator_vib_t) * 0.7, cos(_generator_vib_t * 1.3) * 0.5)
			_generator_sprite.modulate = Color(1.12, 1.06, 0.96)
		if is_instance_valid(_generator_light):
			_generator_light.energy = 0.95 + 0.08 * sin(_generator_vib_t * 0.25)
			_generator_light.texture_scale = 4.48 if GameData.has_perk("overclocked_gen") else 3.2
		if GameData.has_perk("overclocked_gen"):
			_generator_emp_cd -= delta
			if _generator_emp_cd <= 0.0:
				_generator_emp_cd = 2.0
				_pulse_generator_emp()
		if _player_inside and is_instance_valid(player):
			if player.has_method("heal") and float(player.get("hp")) < float(player.get("max_hp")):
				player.heal(1.8 * delta)
			if player.has_method("restore_stamina"):
				player.restore_stamina(10.0 * delta)
			if "panic_level" in player:
				player.panic_level = maxf(0.0, float(player.panic_level) - 0.22 * delta)
		if door_hp < 90.0:
			door_hp = minf(90.0, door_hp + 4.0 * delta)
		_generator_hum_cd -= delta
		if _generator_hum_cd <= 0.0:
			_generator_hum_cd = 4.5
			var arena := _get_arena_node()
			if arena and arena.has_method("emit_noise"):
				arena.emit_noise(get_generator_world_pos(), 460.0, 2)
			GameData.add_noise(2.0)
		if generator_fuel <= 0.0:
			generator_running = false
			if is_instance_valid(_generator_light):
				_generator_light.energy = 0.0
				_generator_light.enabled = false
			if is_instance_valid(_generator_sprite):
				_generator_sprite.position = _generator_position
				_generator_sprite.modulate = Color.WHITE
			SoundFX.play("blackout", 0.06, -5.0)
			FloatingText.spawn(get_generator_world_pos() + Vector2(0, -28), GameData.t("GENERATOR STALLED — NO FUEL!", "MÁY PHÁT HẾT XĂNG!"), UITheme.CRIMSON, 14)
	else:
		if is_instance_valid(_generator_light):
			_generator_light.energy = 0.0
			_generator_light.enabled = false
	if is_instance_valid(_generator_prompt):
		var near_gen := is_instance_valid(player) and player.global_position.distance_to(get_generator_world_pos()) <= 64.0
		_generator_prompt.visible = near_gen
		if near_gen:
			var pct: int = int(round(clampf((generator_fuel / maxf(1.0, max_fuel)) * 100.0, 0.0, 100.0)))
			var ik_g: String = GameData.prompt_key("interact")
			if not generator_running:
				if generator_fuel <= 5.0:
					_generator_prompt.set_prompt(GameData.t("[%s] FUEL & START GEN (10 SCRAP)" % ik_g, "[%s] ĐỔ XĂNG & BẬT MÁY PHÁT (10 PL)" % ik_g), UITheme.AMBER)
				else:
					_generator_prompt.set_prompt(GameData.t("[%s] START GENERATOR (%d%% FUEL)" % [ik_g, pct], "[%s] BẬT MÁY PHÁT (%d%% XĂNG)" % [ik_g, pct]), UITheme.GREEN)
			elif generator_fuel < max_fuel * 0.80:
				_generator_prompt.set_prompt(GameData.t("[%s] REFUEL GEN (%d%% • 10 SCRAP)" % [ik_g, pct], "[%s] NẠP XĂNG MÁY PHÁT (%d%% • 10 PL)" % [ik_g, pct]), UITheme.CYAN)
			else:
				_generator_prompt.set_prompt(GameData.t("[%s] STOP GENERATOR (%d%% ON)" % [ik_g, pct], "[%s] TẮT MÁY PHÁT (%d%% ĐANG BẬT)" % [ik_g, pct]), UITheme.AMBER)

func _draw() -> void:
	if is_safehouse() and _roof_alpha < 0.75:
		var bar_pos: Vector2 = _generator_position + Vector2(-18.0, -26.0)
		draw_rect(Rect2(bar_pos, Vector2(36.0, 5.0)), Color("#0F172A", 0.88))
		var max_fuel: float = get_generator_max_fuel()
		var fill_w: float = 34.0 * clampf(generator_fuel / maxf(1.0, max_fuel), 0.0, 1.0)
		var fuel_col: Color = UITheme.GREEN if generator_running else (UITheme.AMBER if generator_fuel > max_fuel * 0.20 else UITheme.CRIMSON)
		if fill_w > 0.5:
			draw_rect(Rect2(bar_pos + Vector2(1.0, 1.0), Vector2(fill_w, 3.0)), fuel_col)
	if _barricade_build_progress > 0.0:
		var center := Vector2(0.0, house_size.y * 0.5 + 2.0)
		draw_arc(center, 20.0, -PI * 0.5, -PI * 0.5 + TAU * _barricade_build_progress, 24, UITheme.AMBER, 2.0)
	for win in _windows:
		var prog := float(win.get("build_progress", 0.0))
		if prog > 0.0:
			draw_arc(win["local_pos"], 20.0, -PI * 0.5, -PI * 0.5 + TAU * prog, 24, UITheme.AMBER, 2.0)

func _update_world_label_visibility() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var in_sight: bool = is_instance_valid(player) and (not player.has_method("is_world_position_visible") or bool(player.is_world_position_visible(global_position)))
	_title_label.visible = in_sight and _world_label_fits_viewport(_title_label)
	_hint_label.visible = in_sight and _world_label_fits_viewport(_hint_label)

func _world_label_fits_viewport(label: Control) -> bool:
	var label_rect := Rect2(label.get_global_transform_with_canvas().origin, label.size)
	if not get_viewport().get_visible_rect().encloses(label_rect):
		return false
	if label_rect.position.y < 64.0:
		return false
	# Hide world-space building signage when it scrolls behind top HUD panels
	if Rect2(0.0, 0.0, 250.0, 145.0).intersects(label_rect):
		return false
	if Rect2(295.0, 0.0, 290.0, 88.0).intersects(label_rect):
		return false
	if Rect2(660.0, 0.0, 300.0, 92.0).intersects(label_rect):
		return false
	return true

func get_interior_rect() -> Rect2:
	return Rect2(global_position - house_size * 0.5, house_size)

func get_door_center() -> Vector2:
	return to_global(Vector2(0.0, house_size.y * 0.5))

func get_outside_approach_point() -> Vector2:
	return to_global(Vector2(0.0, house_size.y * 0.5 + 42.0))

func get_inside_approach_point() -> Vector2:
	return to_global(Vector2(0.0, house_size.y * 0.5 - 42.0))

func is_door_passable() -> bool:
	return door_open and not is_instance_valid(_barricade)

func _pulse_generator_emp() -> void:
	var gp := get_generator_world_pos()
	for z in get_tree().get_nodes_in_group("zombies"):
		if is_instance_valid(z) and not z.get("is_dead") and (z as Node2D).global_position.distance_to(gp) <= 240.0:
			if z.has_method("apply_emp_slow"):
				z.apply_emp_slow(2.2)
	var scene := get_tree().current_scene
	if is_instance_valid(scene):
		var ring := Line2D.new()
		ring.width = 3.5
		ring.default_color = Color(0.22, 0.85, 0.98, 0.72)
		ring.closed = true
		var pts := PackedVector2Array()
		for i in range(24):
			pts.append(Vector2.from_angle((TAU / 24.0) * float(i)) * 240.0)
		ring.points = pts
		ring.global_position = gp
		ring.scale = Vector2(0.15, 0.15)
		ring.z_index = 4
		scene.add_child(ring)
		var tw := ring.create_tween()
		tw.tween_property(ring, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(ring, "modulate:a", 0.0, 0.38)
		tw.tween_callback(ring.queue_free)

func take_door_damage(amount: float, attacker: Node = null) -> void:
	if is_instance_valid(_barricade) and _barricade.has_method("take_damage"):
		_barricade.take_damage(amount, attacker)
		return
	if door_open:
		return
	if is_instance_valid(attacker) and not bool(attacker.get("is_dead")):
		if GameData.get_active_safehouse_rank("perimeter_wire") > 0 and attacker.has_method("apply_emp_slow"):
			attacker.apply_emp_slow(1.5)
		if GameData.has_perk("barricade_thorns"):
			if attacker.has_method("apply_bleed"):
				attacker.apply_bleed(4.0, 8.0)
			if attacker.has_method("take_damage"):
				attacker.take_damage(36.0, get_door_center(), false, 60.0, 2, false)
			FloatingText.spawn(get_door_center() + Vector2(0, -24), GameData.t("THORNS!", "GAI NHỌN!"), UITheme.AMBER, 12)
	door_hp -= amount
	SoundFX.play("zombie_hit", 0.12, -5.0)
	if is_instance_valid(_door_leaf):
		_door_leaf.position = _door_leaf_rest_pos + Vector2(randf_range(-2.5, 2.5), randf_range(-1.5, 1.5))
		var tw := create_tween()
		tw.tween_property(_door_leaf, "position", _door_leaf_rest_pos, 0.1)
	var arena := get_tree().current_scene
	if arena and arena.has_method("spawn_wood_splinters"):
		arena.spawn_wood_splinters(get_door_center(), Vector2.DOWN, 5)
	var hud := get_tree().get_first_node_in_group("game_hud")
	if is_instance_valid(hud) and hud.has_method("add_sound_ripple"):
		hud.add_sound_ripple(get_door_center(), UITheme.AMBER)
	if door_hp <= 0.0:
		door_hp = 90.0
		if arena and arena.has_method("spawn_wood_splinters"):
			arena.spawn_wood_splinters(get_door_center(), Vector2.DOWN, 14)
		if GameData.has_perk("shatter_shrapnel"):
			_trigger_shatter_shrapnel(get_door_center())
		toggle_door()
		FloatingText.spawn(get_door_center(), GameData.t("DOOR BROKEN!", "CỬA BỊ PHÁ!"), UITheme.CRIMSON, 14)

func repair_door() -> void:
	door_hp = 90.0
	if is_instance_valid(_barricade):
		_barricade.queue_free()
		_barricade = null
	if door_open:
		toggle_door()
	SoundFX.play("barricade_build", 0.08, -5.0)
	FloatingText.spawn(get_door_center(), GameData.t("DOOR REPAIRED", "CỬA ĐÃ SỬA"), UITheme.GREEN, 14)

func is_player_inside() -> bool:
	return _player_inside

func is_safehouse() -> bool:
	return _resolved_theme() == "safehouse"

func wake_sleepers(target_pos: Vector2 = Vector2.ZERO) -> void:
	if not get_tree():
		return
	var wake_target := target_pos if target_pos != Vector2.ZERO else get_door_center()
	var interior := get_interior_rect()
	for z in get_tree().get_nodes_in_group("zombies"):
		if not is_instance_valid(z) or not bool(z.get("is_sleeper")):
			continue
		if z.get("sleeper_house") == self or interior.has_point((z as Node2D).global_position):
			if z.has_method("wake_sleeper"):
				z.wake_sleeper(wake_target)
