extends Node2D

## Main Quarantine Street Arena: Wave director, destructible crates/barrels, camera shake, UI wiring.

const PLAYER_SCENE: PackedScene = preload("res://scenes/player.tscn")
const ZOMBIE_SCENE: PackedScene = preload("res://scenes/zombie.tscn")
const CRATE_SCENE: PackedScene = preload("res://scenes/destructible_crate.tscn")
const HOUSE_SCENE: PackedScene = preload("res://scenes/house_building.tscn")
const SEARCHABLE_CONTAINER_SCRIPT: Script = preload("res://scripts/searchable_container.gd")
const SCAVENGE_DURATION: float = 15.0
const WAVE1_SCAVENGE_DURATION: float = 25.0
const MAX_ACTIVE_ZOMBIES: int = 40
const ZOMBIE_SPATIAL_CELL_SIZE: float = 72.0
const SIGHT_AURA_RADIUS: float = 180.0
const SIGHT_CONE_RANGE_DAY: float = 460.0
const SIGHT_CONE_RANGE_NIGHT: float = 260.0
const SIGHT_CONE_HALF_ANGLE_RAD: float = 0.663225 # 38 deg
const BARREL_LIGHT_RADIUS: float = 160.0
const VISION_WALL_MASK: int = 16
const BASE_CAM_ZOOM: Vector2 = Vector2(1.12, 1.12)
const KILL_CAM_ZOOM: Vector2 = Vector2(1.26, 1.26)

var world_layer: Node2D
var props_layer: Node2D
var player: CharacterBody2D
var cam: Camera2D

var lobby: TitleLobby
var hud: GameHUD
var wave_shop: WaveShop
var dawn_modal: DawnDilemmaModal
var debug_pin_tool: DebugPinTool = null

var wave_time_left: float = 25.0
var phase: String = "scavenge"
var phase_time_left: float = SCAVENGE_DURATION
var spawn_timer: float = 0.0
var airdrop_timer: float = 12.0
var surge_triggered: bool = false
var shake_strength: float = 0.0
var boss_spawned_for_wave: int = 0
var _extraction_active: bool = false
var _extraction_timer: float = 8.0
var _lz_node: Node2D = null
var _chopper_node: Node2D = null
var _chopper_rotor: Sprite2D = null
var _chopper_shadow: Polygon2D = null
var _chopper_wash_t: float = 0.0
var _lz_pad_tag: Label = null
var _transit_gate_node: Node2D = null
var _transit_gate_beacon: Polygon2D = null
var _sector7_landmarks_node: Node2D = null
var _sector9_landmarks_node: Node2D = null
var _sector12_landmarks_node: Node2D = null
var _boss_craters: Array[Node2D] = []
var _sector12_sludge_spots: Array[Vector2] = []
var _sector12_frost_spots: Array[Vector2] = []
var _sector12_hazard_timer: float = 0.0
var active_decoys: Array = []
var rescued_survivor_ids: Array[String] = []
var second_wind_used: bool = false
var cam_recoil: Vector2 = Vector2.ZERO
const MAX_SHELL_CASINGS: int = 36
const ARENA_PLAYABLE_RECT: Rect2 = Rect2(Vector2(-1756.0, -1006.0), Vector2(3512.0, 1812.0))
var _blood_decals: Array[Node2D] = []
var _shell_casings: Array[ColorRect] = []
var _kill_streak: int = 0
var _kill_streak_timer: float = 0.0
var _boss_kill_cam_active: bool = false
var _hitstop_cd: float = 0.0
var _streetlamp_lights: Array[PointLight2D] = []
var _light_clock: float = 0.0
var _houses: Array[HouseBuilding] = []
var _canvas_modulate: CanvasModulate
var _rain_particles: CPUParticles2D
var _rain_ripple_node: Node2D
var _rain_ripples: Array[Dictionary] = []
var _puddle_glints: Array[Dictionary] = []
var _fog_overlay: TextureRect
var _fog_material: ShaderMaterial
var _fog_viewport: SubViewport
var _fog_update_timer: float = 0.0
var _rain_ripple_draw_timer: float = 0.0
var _rain_base_amount: int = 75
var _hud_sync_timer: float = 0.0
var _radio_obj_timer: float = 0.0
var _cached_burning_barrels: Array[Node] = []
var _barrel_cache_timer: float = 0.0
var _visibility_update_timer: float = 0.0
var _zombie_spawn_queue: Array[Dictionary] = []
var _zombie_spatial_cells: Dictionary = {}
var _zombie_spatial_timer: float = 0.0
var _rescue_hud_timer: float = 0.0
var _hitstop_active: bool = false
var _noise_horde_triggered: bool = false
var _qa_visual_mode: bool = false
var _qa_visual_state_timer: float = 0.0
var _blackout_active: bool = false
var _blackout_pending: bool = false
var _blackout_delay_timer: float = 0.0
var _blackout_timer: float = 0.0
var _lightning_timer: float = 0.0
var _lightning_flash_timer: float = 0.0
var _lightning_flash_rect: ColorRect = null
var _victory_pending: bool = false
var _onboarding_active: bool = false
var _onboarding_steps_done: Array[bool] = [false, false, false]
var _onboarding_start_containers: int = 0
var _onboarding_start_barricades: int = 0
var _onboarding_entered_safehouse: bool = false
var _onboarding_indicator: Polygon2D = null
var _house_defs: Array[Dictionary] = [
	{"pos": Vector2(-340, -260), "size": Vector2(280, 220), "label": "SAFEHOUSE", "hint": "WORKBENCH & SCRAP", "theme": "safehouse", "roof": Color("#2B2523")},
	{"pos": Vector2(380, -240), "size": Vector2(260, 200), "label": "CLINIC", "hint": "MEDKITS & STIMS", "theme": "clinic", "roof": Color("#242B30")},
	{"pos": Vector2(-360, 310), "size": Vector2(270, 210), "label": "DINER", "hint": "FOOD & SPEED", "theme": "diner", "roof": Color("#302522")},
	{"pos": Vector2(390, 320), "size": Vector2(290, 220), "label": "HARDWARE", "hint": "BOMBS & HEAVY", "theme": "hardware", "roof": Color("#25282C")},
	{"pos": Vector2(0, -560), "size": Vector2(310, 220), "label": "POLICE POST", "hint": "GUNS & ARMOR", "theme": "police", "roof": Color("#1E2430")}
]

func _ready() -> void:
	if OS.has_feature("web"):
		_qa_visual_mode = bool(JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('qa_visual') === '1'"))
		if _qa_visual_mode:
			Engine.max_fps = 30
	_apply_district_layout()
	world_layer = Node2D.new()
	world_layer.name = "WorldLayer"
	add_child(world_layer)

	props_layer = Node2D.new()
	props_layer.name = "PropsLayer"
	world_layer.add_child(props_layer)

	cam = Camera2D.new()
	cam.zoom = BASE_CAM_ZOOM
	add_child(cam)

	_build_street_background()

	lobby = TitleLobby.new()
	lobby.start_requested.connect(_start_run)
	add_child(lobby)

	hud = GameHUD.new()
	hud.visible = false
	hud.shop_pressed.connect(func():
		pass
	)
	hud.pause_pressed.connect(_toggle_pause)
	hud.aim_mode_toggled.connect(func():
		if is_instance_valid(player):
			player.toggle_aim_mode()
	)
	hud.weapon_drop_requested.connect(func(slot_index: int):
		if is_instance_valid(player):
			player.drop_weapon_slot(slot_index)
	)
	hud.bim_pressed.connect(func():
		if is_instance_valid(player):
			player.throw_bim()
	)
	hud.tool_pressed.connect(func():
		if is_instance_valid(player):
			player.throw_bim()
	)
	hud.heal_pressed.connect(func():
		if is_instance_valid(player):
			player.use_bandage()
	)
	hud.weapon_selected.connect(func(slot_index: int):
		if is_instance_valid(player):
			player.select_weapon_slot(slot_index)
			hud.set_active_weapon_slot(slot_index)
	)
	GameData.survival_resources_updated.connect(hud.update_survival_resources)
	hud.retry_pressed.connect(func():
		AdManager.request_interstitial_break(func(): _start_run())
	)
	hud.second_wind_pressed.connect(_on_second_wind_pressed)
	hud.endless_mode_requested.connect(_start_endless_mode)
	hud.intel_log_requested.connect(func():
		if is_instance_valid(lobby) and is_instance_valid(lobby.story_modal):
			lobby.story_modal.show_intel_codex(true)
	)
	hud.touch_interact_pressed.connect(_on_touch_interact_pressed)
	hud.touch_reload_pressed.connect(func():
		if is_instance_valid(player):
			player.reload_weapons()
	)
	hud.touch_crouch_pressed.connect(func():
		if is_instance_valid(player):
			player.toggle_crouch()
	)
	hud.touch_shove_pressed.connect(func():
		if is_instance_valid(player):
			player.trigger_shove()
	)
	hud.return_lobby_pressed.connect(_return_to_lobby)
	GameData.medal_unlocked.connect(_on_medal_unlocked)
	if GameData.has_signal("bounty_updated") and hud.has_method("update_bounty"):
		GameData.connect("bounty_updated", Callable(hud, "update_bounty"))
	if GameData.has_signal("bounty_completed"):
		GameData.connect("bounty_completed", Callable(self, "_on_bounty_completed"))
	if GameData.has_signal("night_condition_changed") and hud.has_method("update_night_condition"):
		GameData.connect("night_condition_changed", Callable(hud, "update_night_condition"))
	if GameData.has_signal("perf_settings_changed"):
		GameData.connect("perf_settings_changed", Callable(self, "_on_perf_settings_changed"))
	add_child(hud)
	hud.add_to_group("game_hud")
	_build_fog_of_war()
	_on_perf_settings_changed()

	wave_shop = WaveShop.new()
	wave_shop.wave_continue.connect(_begin_horde_phase)
	add_child(wave_shop)

	dawn_modal = DawnDilemmaModal.new()
	dawn_modal.dilemma_resolved.connect(func():
		if is_instance_valid(player):
			player.refresh_stats()
	)
	add_child(dawn_modal)

	if OS.is_debug_build():
		debug_pin_tool = DebugPinTool.new()
		debug_pin_tool.setup(self)
		add_child(debug_pin_tool)

func _apply_district_layout() -> void:
	var district := GameData.get_district_data()
	_house_defs.clear()
	for raw in district["houses"]:
		var pos_raw: Array = raw["pos"]
		var size_raw: Array = raw["size"]
		_house_defs.append({
			"pos": Vector2(float(pos_raw[0]), float(pos_raw[1])) ,
			"size": Vector2(float(size_raw[0]), float(size_raw[1])) ,
			"label": GameData.t(str(raw["label_en"]), str(raw["label_vi"])),
			"hint": GameData.t(str(raw["hint_en"]), str(raw["hint_vi"])),
			"theme": str(raw["theme"]),
			"roof": Color(str(raw["roof"]))
		})

func _rebuild_district_layout() -> void:
	_apply_district_layout()
	for house in _houses:
		if is_instance_valid(house):
			house.queue_free()
	_houses.clear()
	for hd in _house_defs:
		var h: HouseBuilding = HOUSE_SCENE.instantiate() as HouseBuilding
		h.position = hd["pos"]
		h.house_size = hd["size"]
		h.house_label = hd["label"]
		h.house_theme = str(hd["theme"])
		h.loot_hint = hd["hint"]
		h.roof_color = hd["roof"]
		match str(hd["theme"]):
			"warehouse": h.accent_color = Color("#B87333")
			"power": h.accent_color = Color("#67A6B8")
			"hardware": h.accent_color = Color("#9A7B4F")
			"clinic": h.accent_color = Color("#74A59A")
			"cryo": h.accent_color = Color("#22D3EE")
			"lab": h.accent_color = Color("#38BDF8")
			"police": h.accent_color = Color("#5B7797")
			"diner": h.accent_color = Color("#A66B50")
			_: h.accent_color = Color("#64748B")
		world_layer.add_child(h)
		h.workbench_requested.connect(_open_workbench)
		h.craft_requested.connect(_open_craft)
		_houses.append(h)
	for barrel in get_tree().get_nodes_in_group("burning_barrels"):
		if is_instance_valid(barrel):
			barrel.queue_free()
	if is_instance_valid(_lz_pad_tag):
		_lz_pad_tag.text = GameData.get_district_lz_label()
	_spawn_random_street_props()
	_spawn_street_debris()
	_spawn_burning_barrels()
	_refresh_burning_barrels_cache()
	_build_puddle_glints()
	_sync_district_landmarks()

func _build_street_background() -> void:
	# Gritty dusk survival atmosphere (bright enough for crisp sprite readability)
	_canvas_modulate = CanvasModulate.new()
	var district := GameData.get_district_data()
	_canvas_modulate.color = Color(0.46, 0.52, 0.64) if GameData.selected_district == "sector_7" else (Color(0.40, 0.50, 0.62) if GameData.selected_district == "quarantine_lab" else Color(0.44, 0.48, 0.56))
	add_child(_canvas_modulate)

	# Asphalt road base (AI-generated seamless wet asphalt tile with 2D normal map)
	if ResourceLoader.exists("res://assets/textures/street_tile.png"):
		var road_sp := Sprite2D.new()
		road_sp.name = "StreetRoad"
		road_sp.texture = UITheme.load_lit_texture("res://assets/textures/street_tile.png", true)
		road_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		road_sp.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		road_sp.region_enabled = true
		road_sp.region_rect = Rect2(0, 0, 3600, 3600)
		road_sp.modulate = Color(str(district["road_tint"]))
		road_sp.z_index = -10
		world_layer.add_child(road_sp)
	else:
		var road := ColorRect.new()
		road.position = Vector2(-1800, -1800)
		road.size = Vector2(3600, 3600)
		road.color = Color("#12151B")
		road.z_index = -10
		world_layer.add_child(road)

	_spawn_road_markings()
	_add_streetlamps()

	# 5 Enterable Houses / Shelters with solid walls, doorways, and roof fade!
	for hd in _house_defs:
		var h: HouseBuilding = HOUSE_SCENE.instantiate() as HouseBuilding
		h.position = hd["pos"]
		h.house_size = hd["size"]
		h.house_label = hd["label"]
		h.house_theme = str(hd["theme"])
		h.loot_hint = hd["hint"]
		h.roof_color = hd["roof"]
		match str(hd["theme"]):
			"warehouse": h.accent_color = Color("#B87333")
			"power": h.accent_color = Color("#67A6B8")
			"hardware": h.accent_color = Color("#9A7B4F")
			"clinic": h.accent_color = Color("#74A59A")
			"cryo": h.accent_color = Color("#22D3EE")
			"lab": h.accent_color = Color("#38BDF8")
			"police": h.accent_color = Color("#5B7797")
			"diner": h.accent_color = Color("#A66B50")
			_: h.accent_color = Color("#64748B")
		world_layer.add_child(h)
		h.workbench_requested.connect(_open_workbench)
		h.craft_requested.connect(_open_craft)
		_houses.append(h)

	_spawn_street_debris()

	# Urban boulevard perimeter (3600x1900 corridor enclosing Sector 7 & North Transit Gate)
	for edge in [
		[Vector2(0, -1050), Vector2(3640, 40)],
		[Vector2(0, 850), Vector2(3640, 40)],
		[Vector2(-1800, -100), Vector2(40, 1940)],
		[Vector2(1800, -100), Vector2(40, 1940)]
	]:
		var bound := StaticBody2D.new()
		bound.position = edge[0]
		bound.collision_layer = 2
		bound.collision_mask = 0
		var bcs := CollisionShape2D.new()
		var bshape := RectangleShape2D.new()
		bshape.size = edge[1]
		bcs.shape = bshape
		bound.add_child(bcs)
		world_layer.add_child(bound)

	# Rain streaks for gritty survival tension
	_rain_particles = CPUParticles2D.new()
	_rain_base_amount = 75
	_rain_particles.amount = 75
	_rain_particles.lifetime = 0.55
	_rain_particles.texture = _make_rain_streak_texture()
	_rain_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_rain_particles.emission_rect_extents = Vector2(720, 440)
	_rain_particles.direction = Vector2(-0.28, 1.0)
	_rain_particles.spread = 3.0
	_rain_particles.initial_velocity_min = 460.0
	_rain_particles.initial_velocity_max = 580.0
	_rain_particles.gravity = Vector2.ZERO
	_rain_particles.angle_min = -15.5
	_rain_particles.angle_max = -15.5
	_rain_particles.scale_amount_min = 0.85
	_rain_particles.scale_amount_max = 1.25
	_rain_particles.color = Color(0.68, 0.80, 0.96, 0.24)
	_rain_particles.z_index = 20
	cam.add_child(_rain_particles)
	_apply_rain_amount()

	_rain_ripple_node = Node2D.new()
	_rain_ripple_node.name = "RainRipples"
	_rain_ripple_node.z_index = -7
	_rain_ripple_node.draw.connect(_draw_rain_ripples)
	world_layer.add_child(_rain_ripple_node)
	_rain_ripples.clear()
	for _ri in range(10):
		var init_pos: Vector2 = Vector2(randf_range(-420.0, 420.0), randf_range(-240.0, 240.0))
		_rain_ripples.append({
			"pos": init_pos,
			"age": randf_range(0.0, 0.45),
			"max_age": randf_range(0.35, 0.55),
			"radius": randf_range(7.0, 12.0),
			"inside": _inside_any_house(init_pos, 8.0),
			"base_col": Color(0.55, 0.72, 0.92, 0.07)
		})

	# Atmospheric street props (avoiding house footprints & entryways)
	_spawn_random_street_props()
	_spawn_sector_landmarks()
	_spawn_burning_barrels()
	_build_puddle_glints()

func _blocks_any_house_entry(pos: Vector2, prop_half: Vector2 = Vector2(44.0, 24.0)) -> bool:
	if _inside_any_house(pos, 96.0):
		return true
	var prop_rect := Rect2(pos - prop_half, prop_half * 2.0)
	for hd in _house_defs:
		var h_pos: Vector2 = hd["pos"]
		var h_sz: Vector2 = hd["size"]
		var door_pos := h_pos + Vector2(0.0, h_sz.y * 0.5)
		if Rect2(door_pos - Vector2(54.0, 36.0), Vector2(108.0, 78.0)).intersects(prop_rect):
			return true
		for side in [-1.0, 1.0]:
			var win_pos := h_pos + Vector2(side * h_sz.x * 0.5, 0.0)
			if Rect2(win_pos - Vector2(42.0, 42.0), Vector2(84.0, 84.0)).intersects(prop_rect):
				return true
	return false

func _spawn_random_street_props() -> void:
	for old_prop in get_tree().get_nodes_in_group("random_street_props"):
		if is_instance_valid(old_prop):
			if old_prop.get_parent():
				old_prop.get_parent().remove_child(old_prop)
			old_prop.queue_free()
	var car_tex: Texture2D = UITheme.load_lit_texture("res://assets/textures/abandoned_car.png")
	var cruiser_tex: Texture2D = UITheme.load_lit_texture("res://assets/textures/env/wrecked_police_cruiser.png")
	var ambulance_tex: Texture2D = UITheme.load_lit_texture("res://assets/textures/env/wrecked_ambulance.png")
	var dumpster_tex: Texture2D = UITheme.load_lit_texture("res://assets/textures/env/dumpster.png")
	var vend_tex: Texture2D = UITheme.load_lit_texture("res://assets/textures/supply_vending.png")
	var placed_positions: Array[Vector2] = []
	var district := GameData.get_district_data()
	var barrel_pts: Array = district.get("barrel_spots", [])
	for i in range(18):
		var prop_pos := Vector2.ZERO
		for _try in range(20):
			var candidate := Vector2.from_angle(randf() * TAU) * randf_range(260.0, 1300.0)
			if _blocks_any_house_entry(candidate):
				continue
			if candidate.distance_to(Vector2(0.0, 60.0)) < 175.0:
				continue
			var hits_barrel := false
			for bp in barrel_pts:
				if candidate.distance_to(Vector2(float(bp[0]), float(bp[1]))) < 98.0:
					hits_barrel = true
					break
			if hits_barrel:
				continue
			var too_close := false
			for prev_p in placed_positions:
				if candidate.distance_to(prev_p) < 88.0:
					too_close = true
					break
			if too_close:
				continue
			prop_pos = candidate
			break
		if prop_pos == Vector2.ZERO:
			continue
		placed_positions.append(prop_pos)
		if i % 4 == 0 and dumpster_tex:
			var dump_body := _spawn_solid_street_prop(dumpster_tex, prop_pos, Vector2(54.0, 28.0), Vector2.ONE, "StreetDumpster_%d" % i)
			dump_body.add_to_group("random_street_props")
			continue
		var sp := Sprite2D.new()
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if i % 4 == 1 and vend_tex:
			sp.position = prop_pos
			sp.texture = vend_tex
			sp.scale = Vector2(1.05, 1.05)
			sp.add_to_group("random_street_props")
		elif car_tex or cruiser_tex or ambulance_tex:
			var car := CarAlarm.new()
			car.position = prop_pos
			var car_collision := CollisionShape2D.new()
			var car_shape := RectangleShape2D.new()
			car_shape.size = Vector2(86.0, 42.0)
			car_collision.shape = car_shape
			car.add_child(car_collision)
			var use_cruiser := (i % 5 == 2 and cruiser_tex != null)
			var use_amb := (i % 6 == 3 and ambulance_tex != null)
			if use_cruiser:
				car.setup_vehicle("police")
				sp.texture = cruiser_tex
				sp.scale = Vector2(1.08, 1.08)
			elif use_amb:
				car.setup_vehicle("ambulance")
				sp.texture = ambulance_tex
				sp.scale = Vector2(1.05, 1.05)
			else:
				car.setup_vehicle("sedan")
				sp.texture = car_tex
				sp.scale = Vector2(1.06, 1.06)
			sp.rotation = randf_range(-0.26, 0.26)
			var car_sh := UITheme.make_ground_shadow(Vector2(44.0, 18.0), 12.0, 0.36)
			car_sh.position = Vector2(0.0, 14.0)
			car_sh.z_index = -6
			car.add_child(car_sh)
			sp.z_index = -4
			car.add_child(sp)
			car.add_to_group("random_street_props")
			props_layer.add_child(car)
			continue
		else:
			continue
		sp.modulate = Color(0.85, 0.85, 0.9, 0.85)
		sp.z_index = -5
		props_layer.add_child(sp)

func _spawn_road_markings() -> void:
	## Places weathered 16-bit crosswalk decals, dashed center-line lane markings, and iron manhole covers.
	var cw_tex: Texture2D = UITheme.load_lit_texture("res://assets/textures/env/road_crosswalk.png")
	var crosswalk_centers: Array[Vector2] = []
	var crosswalk_defs := [
		[Vector2(0.0, -76.0), 0.0],
		[Vector2(0.0, 196.0), 0.0],
		[Vector2(-136.0, 60.0), PI * 0.5],
		[Vector2(136.0, 60.0), PI * 0.5],
		[Vector2(0.0, -640.0 + 78.0), 0.0],
		[Vector2(0.0, 640.0 - 78.0), 0.0],
		[Vector2(-640.0, 0.0), PI * 0.5],
		[Vector2(640.0, 0.0), PI * 0.5],
	]
	for cw in crosswalk_defs:
		var cpos: Vector2 = cw[0]
		if _inside_any_house(cpos, 26.0):
			continue
		crosswalk_centers.append(cpos)
		if cw_tex:
			var sp := Sprite2D.new()
			sp.name = "RoadCrosswalk"
			sp.texture = cw_tex
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sp.position = cpos
			sp.rotation = float(cw[1])
			sp.modulate = Color(0.95, 0.94, 0.88, 0.82)
			sp.z_index = -8
			world_layer.add_child(sp)
	var lz_center := Vector2(0.0, 60.0)
	# North-South weathered center-line dashes (x = 0.0)
	for y in range(-1120, 1121, 68):
		_try_spawn_road_dash(Vector2(0.0, float(y)), lz_center, crosswalk_centers, true)
	# East-West weathered center-line dashes (y = 60.0, -640.0, 640.0)
	for road_y in [60.0, -640.0, 640.0]:
		for x in range(-1120, 1121, 68):
			_try_spawn_road_dash(Vector2(float(x), road_y), lz_center, crosswalk_centers, false)
	var mh_tex: Texture2D = UITheme.load_lit_texture("res://assets/textures/env/manhole_cover.png")
	if mh_tex:
		for mpos in [
			Vector2(-78.0, -148.0), Vector2(92.0, 224.0), Vector2(-240.0, 64.0),
			Vector2(252.0, 52.0), Vector2(-640.0, -280.0), Vector2(640.0, 290.0),
			Vector2(0.0, -340.0), Vector2(0.0, 440.0)
		]:
			if _inside_any_house(mpos, 24.0):
				continue
			var mh := Sprite2D.new()
			mh.name = "ManholeCover"
			mh.texture = mh_tex
			mh.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			mh.position = mpos
			mh.modulate = Color(0.92, 0.94, 0.96, 0.90)
			mh.z_index = -8
			world_layer.add_child(mh)

func _try_spawn_road_dash(pos: Vector2, lz_center: Vector2, crosswalk_centers: Array[Vector2], is_vertical: bool) -> void:
	## Spawns one weathered center-line road dash if clear of houses, LZ, intersections, and crosswalks.
	if _inside_any_house(pos, 24.0) or pos.distance_to(lz_center) < 112.0:
		return
	if is_vertical:
		if absf(pos.y - 60.0) < 96.0 or absf(absf(pos.y) - 640.0) < 96.0:
			return
	elif absf(pos.x) < 96.0:
		return
	for cw_pos in crosswalk_centers:
		if pos.distance_to(cw_pos) < 44.0:
			return
	var seed_val := (pos.x * 0.137 + pos.y * 0.293) if is_vertical else (pos.x * 0.193 + pos.y * 0.117)
	var h := absf(sin(seed_val))
	var dash_len := 26.0 + 6.0 * h
	var dash := ColorRect.new()
	dash.name = "RoadLaneDash"
	dash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dash.size = Vector2(4.0, dash_len) if is_vertical else Vector2(dash_len, 4.0)
	dash.position = pos - dash.size * 0.5
	dash.color = Color("#C4A04A", lerpf(0.26, 0.44, h))
	dash.z_index = -8
	world_layer.add_child(dash)

func _spawn_solid_street_prop(tex: Texture2D, prop_pos: Vector2, col_size: Vector2, prop_scale: Vector2 = Vector2.ONE, prop_name: String = "StreetProp", rot: float = 0.0, parent_node: Node = null) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = prop_name
	body.position = prop_pos
	body.collision_layer = 1
	body.collision_mask = 0
	var b_shape := CollisionShape2D.new()
	var rect_s := RectangleShape2D.new()
	rect_s.size = col_size
	b_shape.shape = rect_s
	body.add_child(b_shape)
	var sz := tex.get_size() * prop_scale
	var sh := UITheme.make_ground_shadow(Vector2(sz.x * 0.46, maxf(6.0, sz.y * 0.24)), 10.0, 0.38)
	sh.position = Vector2(0.0, sz.y * 0.34)
	sh.z_index = -5
	body.add_child(sh)
	var sp := Sprite2D.new()
	sp.texture = tex
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.scale = prop_scale
	sp.rotation = rot
	sp.z_index = -4
	body.add_child(sp)
	var target_parent: Node = parent_node if parent_node != null else props_layer
	target_parent.add_child(body)
	return body

func _spawn_sector_landmarks() -> void:
	## Adds recognizable Sector 7 district props, roadblock barriers, and the central Evacuation Helipad LZ.
	var lz_pad := Node2D.new()
	lz_pad.name = "Sector7LZPad"
	lz_pad.position = Vector2(0, 60)
	lz_pad.z_index = -7
	var lz_tex_path := "res://assets/textures/env/helipad_lz.png"
	if ResourceLoader.exists(lz_tex_path):
		var lz_sp := Sprite2D.new()
		lz_sp.name = "HelipadSprite"
		lz_sp.texture = UITheme.load_lit_texture(lz_tex_path)
		lz_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		lz_sp.modulate = Color(1.0, 1.0, 1.0, 0.88)
		lz_pad.add_child(lz_sp)
	else:
		var outer_ring := Line2D.new()
		outer_ring.width = 3.0
		outer_ring.default_color = Color(0.92, 0.72, 0.24, 0.16)
		for i in range(33):
			outer_ring.add_point(Vector2.from_angle((TAU / 32.0) * float(i)) * 86.0)
		lz_pad.add_child(outer_ring)
		for rect_def in [
			[Vector2(-24, -28), Vector2(10, 56)],
			[Vector2(14, -28), Vector2(10, 56)],
			[Vector2(-24, -5), Vector2(48, 10)],
		]:
			var bar := ColorRect.new()
			bar.position = rect_def[0]
			bar.size = rect_def[1]
			bar.color = Color(0.92, 0.72, 0.24, 0.24)
			bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			lz_pad.add_child(bar)
	_lz_pad_tag = Label.new()
	_lz_pad_tag.text = GameData.get_district_lz_label()
	_lz_pad_tag.position = Vector2(-60, 42)
	_lz_pad_tag.custom_minimum_size = Vector2(120, 18)
	_lz_pad_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lz_pad_tag.add_theme_font_size_override("font_size", 10)
	_lz_pad_tag.add_theme_color_override("font_color", Color(0.92, 0.72, 0.24, 0.42))
	lz_pad.add_child(_lz_pad_tag)
	props_layer.add_child(lz_pad)

	# Concrete quarantine jersey barriers flanking Police Post, Safehouse & North Gate approaches
	var barrier_tex: Texture2D = UITheme.load_lit_texture("res://assets/textures/env/jersey_barrier.png")
	for barrier_pos in [Vector2(-108, -420), Vector2(108, -420), Vector2(-190, -130), Vector2(-88, -720), Vector2(88, -720)]:
		if _inside_any_house(barrier_pos, 18.0):
			continue
		if barrier_tex:
			_spawn_solid_street_prop(barrier_tex, barrier_pos, Vector2(58.0, 18.0), Vector2.ONE, "JerseyBarrier")
		else:
			var jb := StaticBody2D.new()
			jb.position = barrier_pos
			jb.collision_layer = 1
			jb.collision_mask = 0
			var b_shape := CollisionShape2D.new()
			var rect_s := RectangleShape2D.new()
			rect_s.size = Vector2(56, 14)
			b_shape.shape = rect_s
			jb.add_child(b_shape)
			var base := ColorRect.new()
			base.position = Vector2(-28, -7)
			base.size = Vector2(56, 14)
			base.color = Color("#545B64")
			base.z_index = -4
			jb.add_child(base)
			for sx in [-22, -6, 10]:
				var stripe := ColorRect.new()
				stripe.position = Vector2(sx, -7)
				stripe.size = Vector2(8, 5)
				stripe.color = Color("#EAB308")
				stripe.z_index = -3
				jb.add_child(stripe)
			props_layer.add_child(jb)

	# Defensive sandbag walls around Safehouse & Clinic approaches
	var sandbag_tex: Texture2D = UITheme.load_lit_texture("res://assets/textures/env/sandbag_wall.png")
	if sandbag_tex:
		for sb_pos in [Vector2(-436.0, -92.0), Vector2(-248.0, -92.0), Vector2(268.0, -64.0)]:
			if not _inside_any_house(sb_pos, 26.0):
				_spawn_solid_street_prop(sandbag_tex, sb_pos, Vector2(56.0, 18.0), Vector2.ONE, "SandbagWall")

	# District-specific exterior landmarks
	_sector7_landmarks_node = Node2D.new()
	_sector7_landmarks_node.name = "Sector7Landmarks"
	props_layer.add_child(_sector7_landmarks_node)

	_sector9_landmarks_node = Node2D.new()
	_sector9_landmarks_node.name = "Sector9Landmarks"
	props_layer.add_child(_sector9_landmarks_node)

	_sector12_landmarks_node = Node2D.new()
	_sector12_landmarks_node.name = "Sector12Landmarks"
	props_layer.add_child(_sector12_landmarks_node)

	# 1. Safehouse rescue pad (shared across both districts)
	var sh_pad_tex: Texture2D = UITheme.load_lit_texture("res://assets/textures/env/pad_safehouse.png")
	if sh_pad_tex:
		var sh_pad_sp := Sprite2D.new()
		sh_pad_sp.name = "SafehouseRescuePad"
		sh_pad_sp.texture = sh_pad_tex
		sh_pad_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sh_pad_sp.position = Vector2(-340, -260) + Vector2(-55, 25)
		sh_pad_sp.modulate = Color(1.0, 1.0, 1.0, 0.92)
		sh_pad_sp.z_index = -7
		props_layer.add_child(sh_pad_sp)
	else:
		var sh_pad := ColorRect.new()
		sh_pad.position = Vector2(-340, -260) + Vector2(-92, 4)
		sh_pad.size = Vector2(74, 42)
		sh_pad.color = Color(0.13, 0.55, 0.28, 0.20)
		sh_pad.z_index = -7
		props_layer.add_child(sh_pad)

	# 2. Clinic triage red-cross mat + parked wrecked ambulance outside entrance (Sector 7 only)
	var clinic_pad_tex: Texture2D = UITheme.load_lit_texture("res://assets/textures/env/pad_clinic_triage.png")
	if clinic_pad_tex:
		var clinic_pad_sp := Sprite2D.new()
		clinic_pad_sp.name = "ClinicTriagePad"
		clinic_pad_sp.texture = clinic_pad_tex
		clinic_pad_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		clinic_pad_sp.position = Vector2(380, -240) + Vector2(-58, 126)
		clinic_pad_sp.modulate = Color(1.0, 1.0, 1.0, 0.94)
		clinic_pad_sp.z_index = -6
		_sector7_landmarks_node.add_child(clinic_pad_sp)
	else:
		var clinic_mat := Node2D.new()
		clinic_mat.position = Vector2(380, -240) + Vector2(-58, 126)
		clinic_mat.z_index = -6
		var mat_bg := ColorRect.new()
		mat_bg.position = Vector2(-24, -14)
		mat_bg.size = Vector2(48, 28)
		mat_bg.color = Color(0.85, 0.90, 0.94, 0.25)
		clinic_mat.add_child(mat_bg)
		for cross_def in [[Vector2(-3, -9), Vector2(6, 18)], [Vector2(-9, -3), Vector2(18, 6)]]:
			var cr := ColorRect.new()
			cr.position = cross_def[0]
			cr.size = cross_def[1]
			cr.color = Color(0.86, 0.16, 0.16, 0.65)
			clinic_mat.add_child(cr)
		_sector7_landmarks_node.add_child(clinic_mat)
	var amb_landmark_tex: Texture2D = UITheme.load_lit_texture("res://assets/textures/env/wrecked_ambulance.png")
	if amb_landmark_tex and not _inside_any_house(Vector2(598.0, -48.0), 36.0):
		_spawn_landmark_vehicle(amb_landmark_tex, Vector2(598.0, -48.0), Vector2(92.0, 44.0), Vector2(1.04, 1.04), "ClinicWreckedAmbulance", "ambulance", -0.14, _sector7_landmarks_node)

	# 3. Diner patio booth outside Diner (Sector 7 only)
	var patio_tex: Texture2D = UITheme.load_lit_texture("res://assets/textures/env/prop_diner_booth.png")
	if patio_tex:
		var diner_patio := Sprite2D.new()
		diner_patio.name = "DinerPatioBooth"
		diner_patio.texture = patio_tex
		diner_patio.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		diner_patio.position = Vector2(-360, 310) + Vector2(64, -132)
		diner_patio.scale = Vector2(0.85, 0.85)
		diner_patio.z_index = -5
		_sector7_landmarks_node.add_child(diner_patio)
	else:
		var diner_table := Node2D.new()
		diner_table.position = Vector2(-360, 310) + Vector2(64, -126)
		diner_table.z_index = -5
		var tbl := ColorRect.new()
		tbl.position = Vector2(-18, -10)
		tbl.size = Vector2(36, 20)
		tbl.color = Color("#7C4A2D")
		diner_table.add_child(tbl)
		var cloth := ColorRect.new()
		cloth.position = Vector2(-14, -7)
		cloth.size = Vector2(28, 14)
		cloth.color = Color("#DC2626", 0.55)
		diner_table.add_child(cloth)
		_sector7_landmarks_node.add_child(diner_table)

	# 4. Hardware loading bay caution pad (Sector 7 only) + shared alley dumpsters
	var hw_pad_tex: Texture2D = UITheme.load_lit_texture("res://assets/textures/env/pad_hardware_caution.png")
	if hw_pad_tex:
		var hw_pad_sp := Sprite2D.new()
		hw_pad_sp.name = "HardwareCautionPad"
		hw_pad_sp.texture = hw_pad_tex
		hw_pad_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		hw_pad_sp.position = Vector2(390, 320) + Vector2(-50, -119)
		hw_pad_sp.modulate = Color(1.0, 1.0, 1.0, 0.92)
		hw_pad_sp.z_index = -7
		_sector7_landmarks_node.add_child(hw_pad_sp)
	else:
		var hw_pad := ColorRect.new()
		hw_pad.position = Vector2(390, 320) + Vector2(-86, -130)
		hw_pad.size = Vector2(72, 22)
		hw_pad.color = Color(0.92, 0.68, 0.12, 0.22)
		hw_pad.z_index = -7
		_sector7_landmarks_node.add_child(hw_pad)
	var alley_dump_tex: Texture2D = UITheme.load_lit_texture("res://assets/textures/env/dumpster.png")
	if alley_dump_tex:
		for d_pos in [Vector2(-536.0, 240.0), Vector2(564.0, 248.0)]:
			if not _inside_any_house(d_pos, 18.0):
				_spawn_solid_street_prop(alley_dump_tex, d_pos, Vector2(54.0, 28.0), Vector2.ONE, "AlleyDumpster")

	# 5. Police Post patrol beacon strip + wrecked police cruiser (Sector 7 only)
	var pd_strip_tex: Texture2D = UITheme.load_lit_texture("res://assets/textures/env/pad_police_beacon.png")
	if pd_strip_tex:
		var pd_strip_sp := Sprite2D.new()
		pd_strip_sp.name = "PoliceBeaconStrip"
		pd_strip_sp.texture = pd_strip_tex
		pd_strip_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pd_strip_sp.position = Vector2(0, -560) + Vector2(0, 126)
		pd_strip_sp.z_index = -5
		var pd_add_mat := CanvasItemMaterial.new()
		pd_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		for glow_def in [[Vector2(-20.0, 0.0), Color(0.22, 0.56, 1.0, 0.28)], [Vector2(20.0, 0.0), Color(1.0, 0.24, 0.30, 0.28)]]:
			var gsp := Sprite2D.new()
			gsp.texture = UITheme.radial_light_texture()
			gsp.material = pd_add_mat
			gsp.position = glow_def[0]
			gsp.scale = Vector2(0.32, 0.24)
			gsp.modulate = glow_def[1]
			gsp.z_index = -1
			pd_strip_sp.add_child(gsp)
		_sector7_landmarks_node.add_child(pd_strip_sp)
	else:
		var pd_strip := Node2D.new()
		pd_strip.position = Vector2(0, -560) + Vector2(0, 126)
		pd_strip.z_index = -5
		for b_def in [[Vector2(-24, -4), Color("#2563EB")], [Vector2(14, -4), Color("#DC2626")]]:
			var b_rect := ColorRect.new()
			b_rect.position = b_def[0]
			b_rect.size = Vector2(10, 6)
			b_rect.color = b_def[1]
			pd_strip.add_child(b_rect)
		_sector7_landmarks_node.add_child(pd_strip)
	var pd_cruiser_tex: Texture2D = UITheme.load_lit_texture("res://assets/textures/env/wrecked_police_cruiser.png")
	if pd_cruiser_tex and not _inside_any_house(Vector2(-128.0, -398.0), 18.0):
		_spawn_landmark_vehicle(pd_cruiser_tex, Vector2(-128.0, -398.0), Vector2(86.0, 42.0), Vector2(1.06, 1.06), "PoliceWreckedCruiser", "police", 0.18, _sector7_landmarks_node)

	# 6. Sector 9 (Industrial Yard) dedicated caution pads, dumpsters & security barriers
	if hw_pad_tex:
		for s9_pad in [
			["WarehouseCautionPad", Vector2(350.0, -260.0) + Vector2(-40.0, 128.0)],
			["DepotCautionPad", Vector2(-350.0, 300.0) + Vector2(40.0, -124.0)],
			["PowerStationCautionPad", Vector2(360.0, 310.0) + Vector2(-36.0, -122.0)],
		]:
			var pad_sp := Sprite2D.new()
			pad_sp.name = str(s9_pad[0])
			pad_sp.texture = hw_pad_tex
			pad_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			pad_sp.position = s9_pad[1]
			pad_sp.modulate = Color(1.0, 1.0, 1.0, 0.92)
			pad_sp.z_index = -7
			_sector9_landmarks_node.add_child(pad_sp)
	if alley_dump_tex:
		var dump_idx := 0
		for ind_dpos in [Vector2(555.0, -220.0), Vector2(-555.0, 290.0), Vector2(540.0, 290.0)]:
			_spawn_solid_street_prop(alley_dump_tex, ind_dpos, Vector2(54.0, 28.0), Vector2.ONE, "IndustrialDumpster_%d" % dump_idx, 0.0, _sector9_landmarks_node)
			dump_idx += 1
	if barrier_tex:
		for ind_bpos in [Vector2(265.0, -88.0), Vector2(435.0, -88.0), Vector2(275.0, 468.0), Vector2(445.0, 468.0)]:
			_spawn_solid_street_prop(barrier_tex, ind_bpos, Vector2(58.0, 18.0), Vector2.ONE, "JerseyBarrier", 0.0, _sector9_landmarks_node)

	# 7. Sector 12 (Cryo Containment Lab) dedicated cryo pads, bio-sludge leaks, frost clusters & barriers
	var bio_sludge_tex: Texture2D = UITheme.load_lit_texture("res://assets/textures/env/decal_bio_sludge.png")
	var cryo_frost_tex: Texture2D = UITheme.load_lit_texture("res://assets/textures/env/decal_cryo_frost.png")
	var clinic_mat_tex_s12: Texture2D = UITheme.load_lit_texture("res://assets/textures/env/pad_clinic_triage.png")
	if clinic_mat_tex_s12:
		for s12_pad in [
			["CryoBayPad", Vector2(360.0, -250.0) + Vector2(-42.0, 124.0)],
			["ResearchLabPad", Vector2(-350.0, 300.0) + Vector2(42.0, -124.0)],
			["ReactorCorePad", Vector2(360.0, 300.0) + Vector2(-36.0, -122.0)],
		]:
			var s12_sp := Sprite2D.new()
			s12_sp.name = str(s12_pad[0])
			s12_sp.texture = clinic_mat_tex_s12
			s12_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			s12_sp.position = s12_pad[1]
			s12_sp.modulate = Color(0.84, 0.96, 1.0, 0.92)
			s12_sp.z_index = -7
			_sector12_landmarks_node.add_child(s12_sp)
	_sector12_sludge_spots.clear()
	_sector12_frost_spots.clear()
	if bio_sludge_tex:
		var s_idx: int = 0
		var sl_glow_mat: CanvasItemMaterial = CanvasItemMaterial.new()
		sl_glow_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		for sp_pos in [Vector2(180.0, -120.0), Vector2(-195.0, 145.0), Vector2(215.0, 175.0)]:
			_sector12_sludge_spots.append(sp_pos)
			var sl_sp: Sprite2D = Sprite2D.new()
			sl_sp.name = "CryoSludgePool_%d" % s_idx
			sl_sp.texture = bio_sludge_tex
			sl_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sl_sp.position = sp_pos
			sl_sp.z_index = -7
			_sector12_landmarks_node.add_child(sl_sp)
			var sl_glow: Sprite2D = Sprite2D.new()
			sl_glow.name = "CryoSludgeGlow_%d" % s_idx
			sl_glow.texture = UITheme.radial_light_texture()
			sl_glow.material = sl_glow_mat
			sl_glow.modulate = Color(0.133, 0.827, 0.933, 0.36)
			sl_glow.scale = Vector2(0.55, 0.55)
			sl_glow.position = sp_pos
			sl_glow.z_index = -6
			_sector12_landmarks_node.add_child(sl_glow)
			s_idx += 1
	if cryo_frost_tex:
		var f_idx := 0
		for fr_pos in [Vector2(285.0, -110.0), Vector2(-245.0, 170.0), Vector2(260.0, 150.0)]:
			_sector12_frost_spots.append(fr_pos)
			var fr_sp := Sprite2D.new()
			fr_sp.name = "CryoFrostCluster_%d" % f_idx
			fr_sp.texture = cryo_frost_tex
			fr_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			fr_sp.position = fr_pos
			fr_sp.z_index = -6
			_sector12_landmarks_node.add_child(fr_sp)
			f_idx += 1
	if barrier_tex:
		for s12_bpos in [Vector2(270.0, -90.0), Vector2(-270.0, 466.0), Vector2(275.0, 466.0)]:
			_spawn_solid_street_prop(barrier_tex, s12_bpos, Vector2(58.0, 18.0), Vector2.ONE, "JerseyBarrier", 0.0, _sector12_landmarks_node)

	# Sector 4 Rail Yard overlay (tiled weathered steel tracks, bumper stops & freight boxcars)
	var rail_yard_node := Node2D.new()
	rail_yard_node.name = "Sector4RailTracks"
	rail_yard_node.z_index = -7
	var s4_active := (GameData.selected_sector == "sector4")
	rail_yard_node.visible = s4_active
	var rail_tex: Texture2D = UITheme.load_lit_texture("res://assets/textures/env/rail_track_tile.png", true)
	var buf_tex: Texture2D = UITheme.load_lit_texture("res://assets/textures/env/rail_buffer_stop.png")
	var boxcar_tex: Texture2D = UITheme.load_lit_texture("res://assets/textures/env/rail_boxcar.png")
	for track_y in [-38.0, 152.0]:
		if rail_tex:
			var track_sp := Sprite2D.new()
			track_sp.texture = rail_tex
			track_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			track_sp.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
			track_sp.region_enabled = true
			track_sp.region_rect = Rect2(0, 0, 2880, 36)
			track_sp.position = Vector2(0.0, track_y)
			rail_yard_node.add_child(track_sp)
		else:
			for tie_x in range(-1400, 1440, 36):
				var tie := ColorRect.new()
				tie.position = Vector2(tie_x, track_y - 14.0)
				tie.size = Vector2(8, 28)
				tie.color = Color("#3F2E22", 0.55)
				rail_yard_node.add_child(tie)
			for rail_dy in [-9.0, 7.0]:
				var rail := ColorRect.new()
				rail.position = Vector2(-1450, track_y + rail_dy)
				rail.size = Vector2(2900, 3)
				rail.color = Color("#71717A", 0.72)
				rail_yard_node.add_child(rail)
		if buf_tex:
			for end_x in [-1360.0, 1360.0]:
				var buf_sp := Sprite2D.new()
				buf_sp.texture = buf_tex
				buf_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				buf_sp.position = Vector2(end_x, track_y)
				buf_sp.flip_h = end_x > 0.0
				buf_sp.z_index = 2
				rail_yard_node.add_child(buf_sp)
	if boxcar_tex:
		for bc_pos in [Vector2(-580.0, -38.0), Vector2(610.0, 152.0)]:
			if not _blocks_any_house_entry(bc_pos, Vector2(72.0, 34.0)):
				var bc_body := StaticBody2D.new()
				bc_body.name = "Sector4Boxcar"
				bc_body.position = bc_pos
				bc_body.collision_layer = 1 if s4_active else 0
				bc_body.collision_mask = 0
				bc_body.add_to_group("sector4_boxcars")
				var bc_cs := CollisionShape2D.new()
				var bc_sh := RectangleShape2D.new()
				bc_sh.size = Vector2(124.0, 56.0)
				bc_cs.shape = bc_sh
				bc_body.add_child(bc_cs)
				var bc_sp := Sprite2D.new()
				bc_sp.texture = boxcar_tex
				bc_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				bc_sp.z_index = 3
				bc_body.add_child(bc_sp)
				rail_yard_node.add_child(bc_body)
	props_layer.add_child(rail_yard_node)

	# North Highway Transit Gate -> Sector 4 Rail Yard
	_transit_gate_node = Node2D.new()
	_transit_gate_node.position = Vector2(0, -760)
	_transit_gate_node.z_index = -3
	var gate_pillar_tex: Texture2D = UITheme.load_lit_texture("res://assets/textures/env/transit_gate_pillar.png")
	for gx in [-62.0, 62.0]:
		if gate_pillar_tex:
			var p_sh := UITheme.make_ground_shadow(Vector2(14.0, 6.0), 10.0, 0.42)
			p_sh.position = Vector2(gx, 14.0)
			p_sh.z_index = -1
			_transit_gate_node.add_child(p_sh)
			var p_sp := Sprite2D.new()
			p_sp.name = "TransitGatePillar"
			p_sp.texture = gate_pillar_tex
			p_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			p_sp.position = Vector2(gx, 0.0)
			_transit_gate_node.add_child(p_sp)
		else:
			var pillar := ColorRect.new()
			pillar.position = Vector2(gx - 10.0, -16.0)
			pillar.size = Vector2(20.0, 32.0)
			pillar.color = Color("#475569")
			_transit_gate_node.add_child(pillar)
	_transit_gate_beacon = Polygon2D.new()
	var g_pts := PackedVector2Array()
	for i in range(20):
		g_pts.append(Vector2.from_angle((TAU / 20.0) * float(i)) * 46.0)
	_transit_gate_beacon.polygon = g_pts
	_transit_gate_beacon.color = Color(0.92, 0.25, 0.25, 0.20)
	_transit_gate_node.add_child(_transit_gate_beacon)
	var gate_lbl := Label.new()
	gate_lbl.name = "GateLbl"
	gate_lbl.text = "%s (%s)" % [GameData.get_north_gate_short_label(), GameData.t("LOCKED", "ĐÃ KHÓA")]
	gate_lbl.position = Vector2(-110, -34)
	gate_lbl.custom_minimum_size = Vector2(220, 18)
	gate_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gate_lbl.add_theme_font_size_override("font_size", 11)
	gate_lbl.add_theme_color_override("font_color", UITheme.AMBER)
	_transit_gate_node.add_child(gate_lbl)
	props_layer.add_child(_transit_gate_node)
	_sync_district_landmarks()

func _spawn_street_debris() -> void:
	for old_d in get_tree().get_nodes_in_group("street_debris"):
		if is_instance_valid(old_d):
			if old_d.get_parent():
				old_d.get_parent().remove_child(old_d)
			old_d.queue_free()
	var is_lab_dist := (GameData.selected_district == "quarantine_lab")
	var industrial := (GameData.selected_district == "industrial_yard") or is_lab_dist
	var crack_tex: Texture2D = UITheme.load_lit_texture("res://assets/textures/env/asphalt_crack.png")
	var oil_tex: Texture2D = UITheme.load_lit_texture("res://assets/textures/env/decal_oil_stain.png")
	var rubble_tex: Texture2D = UITheme.load_lit_texture("res://assets/textures/env/decal_rubble_pile.png")
	var foliage_tex: Texture2D = UITheme.load_lit_texture("res://assets/textures/env/decal_street_foliage.png")
	var trash_tex: Texture2D = UITheme.load_lit_texture("res://assets/textures/env/decal_trash_scatter.png")
	var puddle_tex: Texture2D = UITheme.load_lit_texture("res://assets/textures/env/decal_wet_puddle.png")
	var tar_tex: Texture2D = UITheme.load_lit_texture("res://assets/textures/env/decal_tar_patch.png")
	var lab_sludge_tex: Texture2D = UITheme.load_lit_texture("res://assets/textures/env/decal_bio_sludge.png") if is_lab_dist else null
	var lab_frost_tex: Texture2D = UITheme.load_lit_texture("res://assets/textures/env/decal_cryo_frost.png") if is_lab_dist else null

	# 1. Curbside foliage, rubble, and grime hugging building perimeters for organic color pop
	var idx_corner := 0
	for hd in _house_defs:
		var hpos: Vector2 = hd["pos"]
		var hhalf: Vector2 = hd["size"] * 0.5
		var corner_offsets := [
			Vector2(-hhalf.x - 24.0, -hhalf.y - 20.0),
			Vector2(hhalf.x + 24.0, -hhalf.y - 18.0),
			Vector2(-hhalf.x - 26.0, hhalf.y + 18.0),
			Vector2(hhalf.x + 26.0, hhalf.y + 18.0),
		]
		for ci in range(corner_offsets.size()):
			var cpos: Vector2 = hpos + corner_offsets[ci]
			if _inside_any_house(cpos, 10.0):
				continue
			var pick_tex: Texture2D = null
			var pick_name := "StreetDecal"
			if (ci + idx_corner) % 3 == 0 and foliage_tex:
				pick_tex = foliage_tex
				pick_name = "StreetFoliage_%d_%d" % [idx_corner, ci]
			elif (ci + idx_corner) % 3 == 1 and rubble_tex:
				pick_tex = rubble_tex
				pick_name = "StreetRubble_%d_%d" % [idx_corner, ci]
			elif trash_tex:
				pick_tex = trash_tex
				pick_name = "StreetTrash_%d_%d" % [idx_corner, ci]
			if pick_tex:
				var dsp := Sprite2D.new()
				dsp.name = pick_name
				dsp.texture = pick_tex
				dsp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				dsp.position = cpos
				dsp.flip_h = ((ci + idx_corner) % 2 == 1)
				dsp.modulate = Color(1.0, 1.0, 1.0, 0.90)
				dsp.z_index = -6
				dsp.add_to_group("street_debris")
				props_layer.add_child(dsp)
		idx_corner += 1

	# 2. Mid-street weathered cracks, oil slicks, rubble, weeds & trash scatter
	var total_decals := 42 if not industrial else 52
	for i in range(total_decals):
		var debris_pos := Vector2.ZERO
		for _try in range(12):
			var candidate := Vector2.from_angle(randf() * TAU) * randf_range(160.0, 1450.0)
			if not _inside_any_house(candidate, 46.0):
				debris_pos = candidate
				break
		if debris_pos == Vector2.ZERO:
			continue
		var tex: Texture2D = null
		var dname := "StreetDecal_%d" % i
		var z_val := -8
		var alpha := 0.86
		var bucket := i % 6
		if bucket in [0, 1] and crack_tex:
			tex = lab_frost_tex if (is_lab_dist and lab_frost_tex and i % 2 == 0) else crack_tex
			dname = ("LabFrost_%d" if (is_lab_dist and lab_frost_tex and i % 2 == 0) else "AsphaltCrack_%d") % i
			alpha = 0.84
		elif bucket == 2 and oil_tex:
			tex = lab_sludge_tex if (is_lab_dist and lab_sludge_tex) else oil_tex
			dname = ("LabSludge_%d" if (is_lab_dist and lab_sludge_tex) else "StreetOilStain_%d") % i
			alpha = 0.86
		elif bucket == 3 and rubble_tex:
			tex = rubble_tex
			dname = "StreetRubble_%d" % i
			z_val = -6
			alpha = 0.92
		elif bucket == 4 and foliage_tex:
			tex = foliage_tex
			dname = "StreetFoliage_%d" % i
			z_val = -6
			alpha = 0.92
		elif trash_tex:
			tex = trash_tex
			dname = "StreetTrash_%d" % i
			z_val = -7
			alpha = 0.88
		elif crack_tex:
			tex = crack_tex
			dname = "AsphaltCrack_%d" % i
		if tex:
			var sp := Sprite2D.new()
			sp.name = dname
			sp.texture = tex
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sp.position = debris_pos
			if tex == crack_tex or tex == oil_tex:
				sp.rotation = float(randi() % 4) * (PI * 0.5)
			else:
				sp.flip_h = (randi() % 2 == 1)
			var sc := randf_range(0.90, 1.25)
			sp.scale = Vector2(sc, sc)
			sp.modulate = Color(1.0, 1.0, 1.0, alpha)
			sp.z_index = z_val
			sp.add_to_group("street_debris")
			props_layer.add_child(sp)

	# 3. Curated rain-slicked wet puddles and bitumen tar patches along open avenues & streetlamps
	if puddle_tex or tar_tex:
		var lz_center := Vector2(0.0, 60.0)
		var surface_spots: Array[Vector2] = [
			Vector2(-210.0, -135.0), Vector2(205.0, -125.0),
			Vector2(-295.0, 195.0), Vector2(185.0, 185.0),
			Vector2(-320.0, 62.0), Vector2(315.0, 56.0),
			Vector2(-590.0, 26.0), Vector2(590.0, -22.0),
			Vector2(38.0, -330.0), Vector2(-46.0, 325.0),
			Vector2(-585.0, -595.0), Vector2(585.0, -590.0),
			Vector2(-585.0, 595.0), Vector2(585.0, 595.0),
			Vector2(32.0, -595.0), Vector2(-32.0, 595.0),
			Vector2(-440.0, 62.0), Vector2(440.0, 62.0),
		]
		var placed_surfaces := 0
		for si in range(surface_spots.size()):
			if placed_surfaces >= 16:
				break
			var spos: Vector2 = surface_spots[si]
			if _inside_any_house(spos, 26.0) or spos.distance_to(lz_center) < 110.0:
				continue
			var use_puddle: bool = (si % 2 == 0 and puddle_tex != null) or tar_tex == null
			var stex: Texture2D = puddle_tex if use_puddle else tar_tex
			if not stex:
				continue
			var ssp := Sprite2D.new()
			ssp.name = ("StreetWetPuddle_%d" if use_puddle else "StreetTarPatch_%d") % placed_surfaces
			ssp.texture = stex
			ssp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			ssp.position = spos
			ssp.flip_h = (si % 3 == 1)
			var h := absf(sin(spos.x * 0.11 + spos.y * 0.17))
			var sc := lerpf(0.92, 1.16, h)
			ssp.scale = Vector2(sc, sc)
			ssp.modulate = Color(1.0, 1.0, 1.0, lerpf(0.78, 0.88, h))
			ssp.z_index = -8
			ssp.add_to_group("street_debris")
			props_layer.add_child(ssp)
			placed_surfaces += 1

	# 4. Center-corridor & intersection ground detail (deterministic, non-colliding, <= 35 nodes)
	var center_lz: Vector2 = Vector2(0.0, 60.0)
	var near_center_spots: Array[Vector2] = [
		center_lz + Vector2(-95.0, -78.0),
		center_lz + Vector2(108.0, -86.0),
		center_lz + Vector2(-130.0, 68.0),
		center_lz + Vector2(124.0, 74.0),
		center_lz + Vector2(-42.0, -142.0),
		center_lz + Vector2(54.0, 148.0),
		center_lz + Vector2(-218.0, -24.0),
		center_lz + Vector2(212.0, 18.0),
		center_lz + Vector2(-186.0, 162.0),
		center_lz + Vector2(194.0, -154.0),
		center_lz + Vector2(-28.0, 265.0),
	]
	var near_pool: Array[Texture2D] = []
	if crack_tex:
		near_pool.append(crack_tex)
	if tar_tex:
		near_pool.append(tar_tex)
	if puddle_tex:
		near_pool.append(puddle_tex)
	if is_lab_dist:
		if lab_frost_tex:
			near_pool.append(lab_frost_tex)
		if lab_sludge_tex:
			near_pool.append(lab_sludge_tex)
	if not near_pool.is_empty():
		for ni in range(near_center_spots.size()):
			var npos: Vector2 = near_center_spots[ni]
			if _inside_any_house(npos, 20.0):
				continue
			var ntex: Texture2D = near_pool[ni % near_pool.size()]
			var nsp: Sprite2D = Sprite2D.new()
			nsp.name = "CenterGroundDetail_%d" % ni
			nsp.texture = ntex
			nsp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			nsp.position = npos
			var nh: float = absf(sin(float(ni) * 1.93 + npos.x * 0.031))
			var nsc: float = lerpf(0.75, 1.20, nh)
			nsp.scale = Vector2(nsc, nsc)
			nsp.rotation = float(ni % 4) * (PI * 0.5) + lerpf(-0.18, 0.18, nh)
			nsp.flip_h = (ni % 2 == 1)
			nsp.modulate = Color(1.0, 1.0, 1.0, lerpf(0.76, 0.90, nh))
			nsp.z_index = -7 if (is_lab_dist and (ntex == lab_frost_tex or ntex == lab_sludge_tex)) else -8
			nsp.add_to_group("street_debris")
			props_layer.add_child(nsp)

	var detail_root: Node2D = Node2D.new()
	detail_root.name = "CenterRoadDetailRoot"
	detail_root.z_index = -8
	detail_root.add_to_group("street_debris")
	props_layer.add_child(detail_root)

	if is_lab_dist:
		# Crisp lab expansion-joint grid lines flanking the central intersection
		var joint_defs: Array = [
			[Vector2(-240.0, -48.0), Vector2(240.0, -48.0), Color("#38BDF8", 0.22)],
			[Vector2(-240.0, 168.0), Vector2(240.0, 168.0), Color("#38BDF8", 0.22)],
			[Vector2(-108.0, -210.0), Vector2(-108.0, 320.0), Color("#1E3A5F", 0.24)],
			[Vector2(108.0, -210.0), Vector2(108.0, 320.0), Color("#1E3A5F", 0.24)],
		]
		for ji in range(joint_defs.size()):
			var jdef: Array = joint_defs[ji]
			var jline: Line2D = Line2D.new()
			jline.name = "LabExpansionJoint_%d" % ji
			jline.width = 2.0
			jline.default_color = jdef[2] as Color
			jline.add_point(jdef[0] as Vector2)
			jline.add_point(jdef[1] as Vector2)
			detail_root.add_child(jline)

		# 2 yellow-black hazard chevron plates near Cryo Bay / Reactor approaches
		var plate_centers: Array[Vector2] = [Vector2(-188.0, 60.0), Vector2(188.0, 60.0)]
		for pi in range(plate_centers.size()):
			var ppos: Vector2 = plate_centers[pi]
			if _inside_any_house(ppos, 18.0):
				continue
			var plate_bg: Polygon2D = Polygon2D.new()
			plate_bg.name = "LabHazardPlateBg_%d" % pi
			plate_bg.position = ppos
			plate_bg.color = Color("#0F172A", 0.42)
			plate_bg.polygon = PackedVector2Array([
				Vector2(-18.0, -34.0), Vector2(18.0, -34.0),
				Vector2(18.0, 34.0), Vector2(-18.0, 34.0),
			])
			detail_root.add_child(plate_bg)
			var chevron: Polygon2D = Polygon2D.new()
			chevron.name = "LabHazardChevron_%d" % pi
			chevron.position = ppos
			chevron.color = Color("#F59E0B", 0.30)
			chevron.polygon = PackedVector2Array([
				Vector2(-14.0, -24.0), Vector2(-4.0, -24.0), Vector2(14.0, 0.0),
				Vector2(-4.0, 24.0), Vector2(-14.0, 24.0), Vector2(4.0, 0.0),
			])
			detail_root.add_child(chevron)
	else:
		# 4 weathered crosswalk / lane-threshold bars flanking the central intersection
		var bar_defs: Array = [
			[Vector2(0.0, -104.0), 0.0, Color("#CBD5E1", 0.25)],
			[Vector2(0.0, 224.0), 0.0, Color("#CBD5E1", 0.24)],
			[Vector2(-164.0, 60.0), PI * 0.5, Color("#D97706", 0.25)],
			[Vector2(164.0, 60.0), PI * 0.5, Color("#D97706", 0.23)],
		]
		for bi in range(bar_defs.size()):
			var bdef: Array = bar_defs[bi]
			var bpos: Vector2 = bdef[0] as Vector2
			if _inside_any_house(bpos, 18.0):
				continue
			var bar_poly: Polygon2D = Polygon2D.new()
			bar_poly.name = "WeatheredLaneBar_%d" % bi
			bar_poly.position = bpos
			bar_poly.rotation = float(bdef[1])
			bar_poly.color = bdef[2] as Color
			bar_poly.polygon = PackedVector2Array([
				Vector2(-52.0, -5.0), Vector2(-12.0, -5.5), Vector2(-6.0, -2.0),
				Vector2(10.0, -5.0), Vector2(50.0, -4.5), Vector2(52.0, 4.5),
				Vector2(14.0, 5.0), Vector2(4.0, 2.0), Vector2(-16.0, 5.5),
				Vector2(-50.0, 4.0),
			])
			detail_root.add_child(bar_poly)

	# 4 recessed storm-drain grates near road edges (3 lightweight nodes each)
	var drain_spots: Array[Vector2] = [
		Vector2(-72.0, -122.0),
		Vector2(72.0, -122.0),
		Vector2(-72.0, 242.0),
		Vector2(72.0, 242.0),
	]
	for di in range(drain_spots.size()):
		var dpos: Vector2 = drain_spots[di]
		if _inside_any_house(dpos, 16.0):
			continue
		var frame: Polygon2D = Polygon2D.new()
		frame.name = "StormDrainFrame_%d" % di
		frame.position = dpos
		frame.color = Color("#1E293B", 0.88)
		frame.polygon = PackedVector2Array([
			Vector2(-13.0, -9.0), Vector2(13.0, -9.0),
			Vector2(13.0, 9.0), Vector2(-13.0, 9.0),
		])
		detail_root.add_child(frame)
		var slats: Line2D = Line2D.new()
		slats.name = "StormDrainSlats_%d" % di
		slats.position = dpos
		slats.width = 2.0
		slats.default_color = Color("#090D14", 0.85)
		slats.points = PackedVector2Array([
			Vector2(-9.5, -5.0), Vector2(9.5, -5.0),
			Vector2(9.5, 0.0), Vector2(-9.5, 0.0),
			Vector2(-9.5, 5.0), Vector2(9.5, 5.0),
		])
		detail_root.add_child(slats)
		var rim: Line2D = Line2D.new()
		rim.name = "StormDrainRim_%d" % di
		rim.position = dpos
		rim.width = 1.4
		rim.closed = true
		rim.default_color = Color("#64748B", 0.55)
		rim.points = PackedVector2Array([
			Vector2(-13.0, -9.0), Vector2(13.0, -9.0),
			Vector2(13.0, 9.0), Vector2(-13.0, 9.0),
		])
		detail_root.add_child(rim)

	# 3 curved rubber tire skid arcs near the central road approaches
	var skid_arcs: Array = [
		PackedVector2Array([
			Vector2(-245.0, 32.0), Vector2(-205.0, 36.0), Vector2(-168.0, 48.0), Vector2(-138.0, 68.0),
		]),
		PackedVector2Array([
			Vector2(248.0, 92.0), Vector2(210.0, 86.0), Vector2(174.0, 72.0), Vector2(146.0, 50.0),
		]),
		PackedVector2Array([
			Vector2(-22.0, -238.0), Vector2(-14.0, -198.0), Vector2(2.0, -162.0), Vector2(24.0, -134.0),
		]),
	]
	for ski in range(skid_arcs.size()):
		var skid: Line2D = Line2D.new()
		skid.name = "TireSkidArc_%d" % ski
		skid.width = 4.0
		skid.default_color = Color("#090D14", 0.26)
		skid.points = skid_arcs[ski] as PackedVector2Array
		detail_root.add_child(skid)

func _spawn_burning_barrels() -> void:
	var barrel_sf_path := "res://assets/textures/custom/burning_barrel_spriteframes.tres"
	if not ResourceLoader.exists(barrel_sf_path):
		return
	var barrel_sf := load(barrel_sf_path) as SpriteFrames
	var spots: Array[Vector2] = []
	var district := GameData.get_district_data()
	for raw_spot in district["barrel_spots"]:
		spots.append(Vector2(float(raw_spot[0]), float(raw_spot[1])))
	for i in range(spots.size()):
		var bpos: Vector2 = spots[i]
		if _inside_any_house(bpos, 45.0):
			for _try in range(10):
				var cand := bpos + Vector2.from_angle(randf() * TAU) * 90.0
				if not _inside_any_house(cand, 45.0):
					bpos = cand
					break
		var node := Node2D.new()
		node.name = "BurningBarrel_%d" % i
		node.position = bpos
		node.z_index = -2
		node.add_to_group("burning_barrels")
		var sh := UITheme.make_ground_shadow(Vector2(18.0, 7.0), 14.0, 0.44)
		sh.position = Vector2(0.0, 4.0)
		node.add_child(sh)
		var asp := AnimatedSprite2D.new()
		asp.sprite_frames = barrel_sf
		asp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		asp.scale = Vector2(0.85, 0.85)
		asp.position = Vector2(0.0, -24.0)
		asp.visible = true
		asp.play("default")
		asp.frame = i % 4
		node.add_child(asp)
		var glow := PointLight2D.new()
		glow.name = "FireGlow"
		glow.texture = UITheme.radial_light_texture()
		glow.texture_scale = 2.4
		glow.color = Color("#FF7A18")
		glow.energy = 0.38
		glow.height = 48.0
		glow.blend_mode = Light2D.BLEND_MODE_ADD
		glow.range_z_min = -20
		glow.range_z_max = 250
		glow.position = Vector2(0.0, -28.0)
		node.add_child(glow)
		var ground_glow := Sprite2D.new()
		ground_glow.name = "FireGroundGlow"
		ground_glow.texture = UITheme.radial_light_texture()
		ground_glow.scale = Vector2(2.4, 1.9)
		ground_glow.modulate = Color(1.0, 0.48, 0.14, 0.14)
		var glow_mat := CanvasItemMaterial.new()
		glow_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		ground_glow.material = glow_mat
		ground_glow.z_index = -3
		node.add_child(ground_glow)
		var flame_core := Sprite2D.new()
		flame_core.name = "FlameCore"
		flame_core.texture = UITheme.radial_light_texture()
		flame_core.scale = Vector2(0.28, 0.28)
		flame_core.position = Vector2(0.0, -34.0)
		flame_core.modulate = Color(1.0, 0.65, 0.18, 0.85)
		flame_core.material = glow_mat
		flame_core.z_index = 2
		node.add_child(flame_core)
		props_layer.add_child(node)
	_refresh_burning_barrels_cache()

func _make_rain_streak_texture() -> ImageTexture:
	var img := Image.create(3, 18, false, Image.FORMAT_RGBA8)
	for y in range(18):
		var t := float(y) / 17.0
		var alpha := sin(t * PI) * 0.9
		img.set_pixel(0, y, Color(0.75, 0.86, 1.0, alpha * 0.35))
		img.set_pixel(1, y, Color(0.88, 0.95, 1.0, alpha))
		img.set_pixel(2, y, Color(0.75, 0.86, 1.0, alpha * 0.35))
	return ImageTexture.create_from_image(img)

func _build_puddle_glints() -> void:
	for pg in _puddle_glints:
		var sp: Sprite2D = pg.get("sprite")
		if is_instance_valid(sp):
			sp.queue_free()
	_puddle_glints.clear()
	if not is_instance_valid(world_layer):
		return
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var tex := UITheme.radial_light_texture()
	for lamp in _streetlamp_lights:
		if not is_instance_valid(lamp):
			continue
		var p_pos := lamp.position + Vector2(randf_range(-28.0, 28.0), randf_range(16.0, 42.0))
		if _inside_any_house(p_pos, 24.0):
			continue
		var sp := Sprite2D.new()
		sp.texture = tex
		sp.material = add_mat
		sp.position = p_pos
		sp.scale = Vector2(1.05, 0.42)
		sp.modulate = Color(1.0, 0.84, 0.56, 0.09)
		sp.z_index = -7
		world_layer.add_child(sp)
		_puddle_glints.append({"sprite": sp, "base_alpha": 0.09, "base_color": Color(1.0, 0.84, 0.56), "kind": "lamp"})
	for barrel in get_tree().get_nodes_in_group("burning_barrels"):
		if not is_instance_valid(barrel):
			continue
		var b_pos := (barrel as Node2D).position + Vector2(randf_range(-34.0, 34.0), randf_range(14.0, 34.0))
		if _inside_any_house(b_pos, 24.0):
			continue
		var sp := Sprite2D.new()
		sp.texture = tex
		sp.material = add_mat
		sp.position = b_pos
		sp.scale = Vector2(0.95, 0.40)
		sp.modulate = Color(1.0, 0.52, 0.20, 0.11)
		sp.z_index = -7
		world_layer.add_child(sp)
		_puddle_glints.append({"sprite": sp, "base_alpha": 0.11, "base_color": Color(1.0, 0.52, 0.20), "kind": "barrel"})

func _is_low_fx_mode() -> bool:
	return GameData.get("low_fx_mode") == true

func _apply_rain_amount() -> void:
	if not is_instance_valid(_rain_particles):
		return
	var target_amt: int = maxi(1, int(round(float(_rain_base_amount) * 0.45))) if _is_low_fx_mode() else maxi(1, _rain_base_amount)
	if _rain_particles.amount != target_amt:
		_rain_particles.amount = target_amt

func _on_perf_settings_changed() -> void:
	_resize_fog_viewport()
	_fog_update_timer = 0.0
	_apply_rain_amount()
	if is_instance_valid(_rain_ripple_node):
		_rain_ripple_node.visible = not _is_low_fx_mode()

func _refresh_burning_barrels_cache() -> void:
	_cached_burning_barrels.clear()
	if not is_inside_tree():
		return
	for b in get_tree().get_nodes_in_group("burning_barrels"):
		if is_instance_valid(b):
			_cached_burning_barrels.append(b)

func _count_active_point_lights(root_node: Node) -> int:
	var count: int = 0
	for child in root_node.get_children():
		if child is PointLight2D:
			var light: PointLight2D = child as PointLight2D
			if light.enabled and light.is_visible_in_tree() and light.energy > 0.01:
				count += 1
		if child.get_child_count() > 0:
			count += _count_active_point_lights(child)
	return count

func get_active_point_light_count() -> int:
	return _count_active_point_lights(self)

func _compute_rain_ripple_color(pos: Vector2) -> Color:
	var col: Color = Color(0.55, 0.72, 0.92, 0.07)
	if not _blackout_active:
		for lamp in _streetlamp_lights:
			if is_instance_valid(lamp) and pos.distance_squared_to(lamp.position) <= 180.0 * 180.0:
				col = Color(1.0, 0.85, 0.56, 0.24)
				break
	for b in _cached_burning_barrels:
		if is_instance_valid(b) and pos.distance_squared_to((b as Node2D).global_position) <= 165.0 * 165.0:
			var b_alpha: float = 0.14 if _blackout_active else 0.26
			col = Color(1.0, 0.58, 0.24, b_alpha)
			break
	if is_inside_tree():
		for fl in get_tree().get_nodes_in_group("flare_lights"):
			if is_instance_valid(fl) and pos.distance_squared_to((fl as Node2D).global_position) <= 170.0 * 170.0:
				col = Color(0.98, 0.44, 0.52, 0.28)
				break
	return col

func _update_rain_ripples(delta: float) -> void:
	if not is_instance_valid(_rain_ripple_node) or not is_instance_valid(cam):
		return
	if _is_low_fx_mode():
		_rain_ripple_node.visible = false
		return
	_rain_ripple_node.visible = true
	var center: Vector2 = cam.global_position
	for r in _rain_ripples:
		r["age"] = float(r["age"]) + delta
		if float(r["age"]) >= float(r["max_age"]):
			r["age"] = 0.0
			r["max_age"] = randf_range(0.32, 0.52)
			r["radius"] = randf_range(7.0, 12.0)
			var cand: Vector2 = center + Vector2(randf_range(-440.0, 440.0), randf_range(-250.0, 250.0))
			r["pos"] = cand
			r["inside"] = _inside_any_house(cand, 8.0)
			r["base_col"] = _compute_rain_ripple_color(cand)
	_rain_ripple_draw_timer -= delta
	if _rain_ripple_draw_timer <= 0.0:
		_rain_ripple_draw_timer = 0.05
		_rain_ripple_node.queue_redraw()

func _draw_rain_ripples() -> void:
	if not is_instance_valid(_rain_ripple_node):
		return
	var flash_boost: float = clampf(_lightning_flash_timer / 0.18, 0.0, 1.0)
	for r in _rain_ripples:
		if bool(r.get("inside", false)):
			continue
		var pos: Vector2 = r["pos"]
		var t: float = clampf(float(r["age"]) / maxf(0.01, float(r["max_age"])), 0.0, 1.0)
		var fade: float = 1.0 - t
		var base_col_v: Variant = r.get("base_col", Color(0.55, 0.72, 0.92, 0.07))
		var base_col: Color = base_col_v as Color if base_col_v is Color else Color(0.55, 0.72, 0.92, 0.07)
		var col: Color = Color(base_col.r, base_col.g, base_col.b, base_col.a * fade)
		if flash_boost > 0.01:
			col = col.lerp(Color(0.86, 0.94, 1.0, 0.36 * fade), flash_boost)
		_rain_ripple_node.draw_arc(pos, lerpf(1.5, float(r["radius"]), t), 0.0, TAU, 14, col, 1.1)

func _build_fog_of_war() -> void:
	var fog_layer := CanvasLayer.new()
	fog_layer.layer = 5
	add_child(fog_layer)
	_fog_viewport = SubViewport.new()
	_fog_viewport.transparent_bg = true
	_fog_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_fog_viewport.size = Vector2i(320, 180) if _is_low_fx_mode() else Vector2i(480, 270)
	fog_layer.add_child(_fog_viewport)
	var fog_canvas := ColorRect.new()
	fog_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	fog_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fog_viewport.add_child(fog_canvas)
	_fog_overlay = TextureRect.new()
	_fog_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fog_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fog_overlay.texture = _fog_viewport.get_texture()
	_fog_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var fog_shader := Shader.new()
	fog_shader.code = """
shader_type canvas_item;
uniform vec2 viewport_size = vec2(960.0, 540.0);
uniform vec2 player_screen = vec2(480.0, 270.0);
uniform vec2 flashlight_direction = vec2(1.0, 0.0);
uniform float fog_max_alpha = 0.42;
uniform float aura_inner = 58.0;
uniform float aura_outer = 228.0;
uniform float cone_range = 260.0;
uniform float cone_cos_inner = 0.89;
uniform float cone_cos_outer = 0.73;
uniform int barrel_count = 0;
uniform vec2 barrel_screens[8];
uniform float barrel_radius = 128.0;
uniform int house_count = 0;
uniform vec4 house_rects[6];
void fragment() {
	vec2 pixel = UV * viewport_size;
	vec2 to_pixel = pixel - player_screen;
	float distance_to_player = length(to_pixel);
	float awareness = 0.96 * pow(1.0 - smoothstep(aura_inner, aura_outer, distance_to_player), 1.15);
	vec2 direction = distance_to_player > 0.001 ? (to_pixel / distance_to_player) : normalize(flashlight_direction);
	float cone_dot = dot(direction, normalize(flashlight_direction));
	float cone_base = smoothstep(8.0, 84.0, distance_to_player);
	float cone = cone_base * smoothstep(cone_cos_outer, cone_cos_inner, cone_dot) * pow(1.0 - smoothstep(cone_range * 0.45, cone_range, distance_to_player), 1.25);
	float barrel_vis = 0.0;
	for (int b = 0; b < 8; b++) {
		if (b < barrel_count) {
			float bd = length(pixel - barrel_screens[b]);
			barrel_vis = max(barrel_vis, 0.78 * (1.0 - smoothstep(barrel_radius * 0.25, barrel_radius, bd)));
		}
	}
	float visible = clamp(max(awareness + cone * (1.0 - awareness * 0.55), barrel_vis), 0.0, 1.0);
	if (fog_max_alpha > 0.7) {
		for (int h = 0; h < 6; h++) {
			if (h < house_count) {
				vec4 hr = house_rects[h];
				bool pl_in = player_screen.x >= hr.x && player_screen.x <= hr.z && player_screen.y >= hr.y && player_screen.y <= hr.w;
				if (!pl_in) {
					float dx = max(hr.x - pixel.x, pixel.x - hr.z);
					float dy = max(hr.y - pixel.y, pixel.y - hr.w);
					float inside_dist = -max(dx, dy);
					if (inside_dist > 14.0) {
						visible *= (1.0 - smoothstep(14.0, 42.0, inside_dist));
					}
				}
			}
		}
	}
	float dither = (fract(sin(dot(pixel, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) * 1.5 / 255.0;
	float darkness = clamp(fog_max_alpha * (1.0 - clamp(visible, 0.0, 1.0)) + dither, 0.0, 1.0);
	COLOR = vec4(vec3(0.042, 0.060, 0.102), darkness);
}
"""
	_fog_material = ShaderMaterial.new()
	_fog_material.shader = fog_shader
	fog_canvas.material = _fog_material
	_fog_overlay.visible = false
	fog_layer.add_child(_fog_overlay)
	_lightning_flash_rect = ColorRect.new()
	_lightning_flash_rect.name = "LightningFlashOverlay"
	_lightning_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lightning_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lightning_flash_rect.color = Color(0.88, 0.94, 1.0, 0.0)
	_lightning_flash_rect.visible = false
	fog_layer.add_child(_lightning_flash_rect)
	get_viewport().size_changed.connect(_resize_fog_viewport)
	_resize_fog_viewport()

func _resize_fog_viewport() -> void:
	if not is_instance_valid(_fog_viewport):
		return
	_fog_viewport.size = Vector2i(320, 180) if _is_low_fx_mode() else Vector2i(480, 270)

func _open_workbench() -> void:
	if GameData.is_run_active and phase == "scavenge" and not wave_shop.visible:
		wave_shop.open_craft_panel()

func _open_craft() -> void:
	if GameData.is_run_active and phase == "scavenge":
		wave_shop.open_craft_panel()

func _on_touch_interact_pressed() -> void:
	if not is_instance_valid(player) or get_tree().paused:
		return
	for s in get_tree().get_nodes_in_group("survivors"):
		if is_instance_valid(s) and s.has_method("interact_rescue") and s.interact_rescue(player):
			return
	for h in _houses:
		if not is_instance_valid(h):
			continue
		var door_pos: Vector2 = h.to_global(Vector2(0.0, h.house_size.y * 0.5))
		if player.global_position.distance_to(door_pos) <= 62.0 and not is_instance_valid(h._barricade):
			h.toggle_door()
			return
		if h.has_method("interact_nearest_window") and h.interact_nearest_window(player):
			return
		if h.is_safehouse() and h.has_method("interact_generator") and h.interact_generator(player):
			return
		if h.is_safehouse() and h.workbench_enabled and player.global_position.distance_to(h.to_global(h._workbench_position)) <= 64.0:
			_open_workbench()
			return

func _add_streetlamps() -> void:
	var lamp_tex: Texture2D = UITheme.load_lit_texture("res://assets/textures/env/streetlamp.png")
	var positions := [
		Vector2(-640, -640), Vector2(0, -640), Vector2(640, -640),
		Vector2(-640, 0), Vector2(640, 0),
		Vector2(-640, 640), Vector2(0, 640), Vector2(640, 640)
	]
	for lamp_pos in positions:
		if _inside_any_house(lamp_pos):
			continue
		var light := PointLight2D.new()
		light.texture = UITheme.radial_light_texture()
		light.color = Color("#FFC672")
		light.energy = 0.68
		light.height = 96.0
		light.texture_scale = 2.05
		light.position = lamp_pos
		world_layer.add_child(light)
		_streetlamp_lights.append(light)
		if lamp_tex:
			var post := StaticBody2D.new()
			post.name = "StreetlampPost"
			post.position = lamp_pos + Vector2(-8.0, 34.0)
			post.collision_layer = 1
			post.collision_mask = 0
			var cs := CollisionShape2D.new()
			var sh_col := RectangleShape2D.new()
			sh_col.size = Vector2(10.0, 8.0)
			cs.shape = sh_col
			post.add_child(cs)
			var g_shadow := UITheme.make_ground_shadow(Vector2(14.0, 6.0), 10.0, 0.40)
			g_shadow.position = Vector2(0.0, 2.0)
			g_shadow.z_index = -5
			post.add_child(g_shadow)
			var sp := Sprite2D.new()
			sp.texture = lamp_tex
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sp.position = Vector2(0.0, -34.0)
			sp.z_index = 2
			post.add_child(sp)
			props_layer.add_child(post)

func _inside_any_house(pos: Vector2, pad: float = 0.0) -> bool:
	for hd in _house_defs:
		var half: Vector2 = hd["size"] * 0.5 + Vector2(pad, pad)
		var d: Vector2 = pos - hd["pos"]
		if absf(d.x) <= half.x and absf(d.y) <= half.y:
			return true
	return false

func _clear_entities() -> void:
	for grp in ["zombies", "bullets", "pickups", "crates", "airdrops", "barricades", "searchable_containers", "mutator_cars", "napalm_pools"]:
		for n in get_tree().get_nodes_in_group(grp):
			n.queue_free()
	for shell in _shell_casings:
		if is_instance_valid(shell):
			shell.queue_free()
	_shell_casings.clear()
	for crater in _boss_craters:
		if is_instance_valid(crater):
			crater.queue_free()
	_boss_craters.clear()
	for decal in _blood_decals:
		if is_instance_valid(decal):
			decal.queue_free()
	_blood_decals.clear()
	_kill_streak = 0
	_kill_streak_timer = 0.0
	_boss_kill_cam_active = false
	_hitstop_cd = 0.0
	_fog_update_timer = 0.0
	_hud_sync_timer = 0.0
	_radio_obj_timer = 0.0
	if is_instance_valid(_fog_overlay):
		_fog_overlay.visible = false
	if is_instance_valid(_fog_viewport):
		_fog_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if is_instance_valid(hud) and hud.has_method("update_cryo_chill"):
		hud.update_cryo_chill(0.0)
	Engine.time_scale = 1.0
	for survivor in get_tree().get_nodes_in_group("survivors"):
		survivor.queue_free()
	if is_instance_valid(player):
		player.queue_free()
		player = null
	if is_instance_valid(_lz_node):
		_lz_node.queue_free()
		_lz_node = null
	_clear_extraction_chopper()
	_extraction_active = false
	for h in _houses:
		if is_instance_valid(h) and h.has_method("reset_safehouse_generator"):
			h.reset_safehouse_generator()
	_zombie_spawn_queue.clear()
	_zombie_spatial_cells.clear()

func _set_container_collision_active(container: Node2D, active: bool) -> void:
	if not is_instance_valid(container):
		return
	container.visible = active
	for child in container.get_children():
		if child is StaticBody2D:
			var body := child as StaticBody2D
			if not body.has_meta("orig_collision_layer"):
				body.set_meta("orig_collision_layer", body.collision_layer)
			var orig_layer: int = int(body.get_meta("orig_collision_layer"))
			body.collision_layer = orig_layer if active else 0
			body.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED

func _sync_district_landmarks() -> void:
	var cur_dist := GameData.selected_district
	_set_container_collision_active(_sector7_landmarks_node, cur_dist == "sector_7")
	_set_container_collision_active(_sector9_landmarks_node, cur_dist == "industrial_yard")
	_set_container_collision_active(_sector12_landmarks_node, cur_dist == "quarantine_lab")
	var district := GameData.get_district_data()
	var street_road := world_layer.get_node_or_null("StreetRoad") as Sprite2D
	if is_instance_valid(street_road):
		street_road.modulate = Color(str(district["road_tint"]))
	if is_instance_valid(_canvas_modulate):
		if cur_dist == "industrial_yard":
			_canvas_modulate.color = Color(0.44, 0.48, 0.56)
		elif cur_dist == "quarantine_lab":
			_canvas_modulate.color = Color(0.40, 0.50, 0.62)
		else:
			_canvas_modulate.color = Color(0.46, 0.52, 0.64)

func _set_sector4_active(active: bool) -> void:
	var rail_tracks := props_layer.get_node_or_null("Sector4RailTracks")
	if is_instance_valid(rail_tracks):
		rail_tracks.visible = active
	for bc in get_tree().get_nodes_in_group("sector4_boxcars"):
		if is_instance_valid(bc) and bc is StaticBody2D:
			(bc as StaticBody2D).collision_layer = 1 if active else 0

func _start_run() -> void:
	get_tree().paused = false
	if is_instance_valid(lobby):
		lobby.visible = false
	AdManager.notify_gameplay_start()
	if is_instance_valid(hud):
		hud.set_pause_menu_visible(false)
	if OS.has_feature("web"):
		var qa_dist := str(JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('qa_district') || ''"))
		if qa_dist in ["industrial_yard", "sector_7", "quarantine_lab"]:
			GameData.selected_district = qa_dist
	_clear_entities()
	_rebuild_district_layout()
	GameData.start_new_run()
	if GameData.selected_district == "industrial_yard":
		GameData.run_gold = int(round(float(GameData.run_gold) + 12.0))
		GameData.add_wood_planks(2)
	elif GameData.selected_district == "quarantine_lab":
		GameData.run_gold = int(round(float(GameData.run_gold) + 15.0))
		GameData.add_antibiotics(1)
		GameData.add_craft_material("med_chemicals", 1)
	if GameData.selected_sector == "sector4":
		GameData.run_bonuses["scrap_mult"] = float(GameData.run_bonuses.get("scrap_mult", 1.0)) + 0.15
	_set_sector4_active(GameData.selected_sector == "sector4")
	if OS.has_feature("web"):
		_qa_visual_mode = bool(JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('qa_visual') === '1'"))
		if bool(JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('qa_night') === '1'")):
			GameData.time_of_day = 19.0
	_noise_horde_triggered = false
	_end_grid_blackout()

	player = PLAYER_SCENE.instantiate()
	player.position = Vector2.ZERO
	player.add_to_group("player")
	world_layer.add_child(player)
	player.apply_operator()
	if _qa_visual_mode:
		_spawn_qa_cast()

	player.hp_changed.connect(hud.update_hp)
	player.xp_changed.connect(hud.update_xp)
	player.stamina_changed.connect(hud.update_stamina)
	player.survival_state_changed.connect(hud.update_survival_state)
	player.weapon_status_changed.connect(hud.update_weapon_status)
	player.died.connect(_on_player_died)
	player.active_weapon_changed.connect(hud.set_active_weapon_slot)
	player.aim_mode_changed.connect(hud.update_aim_mode)
	player.panic_changed.connect(hud.update_panic)
	player.cryo_chill_changed.connect(hud.update_cryo_chill)
	hud.update_aim_mode(player.is_mouse_aim_enabled())
	hud.update_panic(0.0, 0.0)
	hud.update_cryo_chill(0.0)

	# Supplies are tucked into themed buildings and vehicle trunks rather than scattered as street drops.
	for hd in _house_defs:
		var container_name := _container_name_for_theme(str(hd["theme"]))
		_spawn_searchable_container(str(hd["theme"]), container_name, hd["pos"] + Vector2(35, -20))
	for car in get_tree().get_nodes_in_group("cars"):
		if is_instance_valid(car) and car.process_mode != Node.PROCESS_MODE_DISABLED:
			var trunk_theme: String = car.get_trunk_theme() if car.has_method("get_trunk_theme") else "car"
			var trunk_name: String = car.get_trunk_name() if car.has_method("get_trunk_name") else "CAR TRUNK"
			_spawn_searchable_container(trunk_theme, trunk_name, car.global_position + Vector2(38, 4), car)
	rescued_survivor_ids.clear()
	second_wind_used = false
	_spawn_rescue_survivors()

	if is_instance_valid(_canvas_modulate):
		_canvas_modulate.color = Color(0.96, 0.94, 0.89)
	hud.visible = true
	hud.hide_end_screen()
	hud.update_hp(player.hp, player.max_hp)
	hud.update_xp(player.xp, player.xp_req, player.level)
	hud.update_stamina(player.stamina, player.max_stamina)
	hud.update_kills(0)
	hud.update_gold(GameData.run_gold)
	hud.update_guns(GameData.equipped_weapons)
	hud.update_survival_resources()
	hud.update_survival_state(
		false,
		int(player._gun_slots[1].get("ammo", GameData.starting_magazine_rounds)),
		int(GameData.ammo_reserve.get(str(player._gun_slots[1].get("ammo_type", "")), 0)),
		player.melee_durability
	)
	hud.set_active_weapon_slot(0)
	hud.update_radio_objective()

	boss_spawned_for_wave = 0
	_init_onboarding()
	_begin_wave(1)
	if GameData.has_mutator("volatile_streets") and not GameData.is_daily_outbreak:
		_spawn_mutator_vehicles()
	if not _qa_visual_mode and DisplayServer.get_name() != "headless" and GameData.best_wave > 0:
		_spawn_opening_ambush()
	if OS.has_feature("web") and _qa_visual_mode:
		_apply_qa_visual_state()

func _spawn_mutator_vehicles() -> void:
	var car_tex: Texture2D = load("res://assets/textures/abandoned_car.png") if ResourceLoader.exists("res://assets/textures/abandoned_car.png") else null
	if not car_tex:
		return
	for pos in [Vector2(-150.0, 48.0), Vector2(180.0, -76.0)]:
		if not _blocks_any_house_entry(pos, Vector2(46.0, 26.0)):
			var mcar := _spawn_landmark_vehicle(car_tex, pos, Vector2(82.0, 40.0), Vector2(1.06, 1.06), "MutatorCar", "sedan", randf_range(-0.2, 0.2))
			mcar.add_to_group("mutator_cars")
			_spawn_searchable_container("car", "CAR TRUNK", mcar.global_position + Vector2(38, 4), mcar)

func _spawn_opening_ambush() -> void:
	var ambush_offsets := [
		Vector2(210.0, 12.0),
		Vector2(235.0, -48.0),
		Vector2(-205.0, 32.0),
	]
	for off in ambush_offsets:
		var z: Zombie = ZOMBIE_SCENE.instantiate() as Zombie
		z.global_position = _resolve_valid_spawn_pos(player.global_position + off, player.global_position, off.length())
		world_layer.add_child(z)
		z.setup("walker", 1, GameData.danger_level)
		z.enter_investigate(player.global_position, 2, 10.0, false)
	if is_instance_valid(hud) and hud.has_method("show_event_banner"):
		hud.show_event_banner(
			GameData.t(
				"PERIMETER BREACHED — CLEAR THE STREET & REACH SAFEHOUSE",
				"VÀNH ĐAI VỠ — DỌN ĐƯỜNG & VÀO NHÀ AN TOÀN"
			),
			UITheme.AMBER,
			3.5
		)

func _apply_qa_visual_state() -> void:
	var qa_state := str(JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('qa_state') || ''"))
	match qa_state:
		"safehouse":
			for h in _houses:
				if is_instance_valid(h) and h.is_safehouse():
					if not h.door_open:
						h.toggle_door()
					h._player_inside = true
					player.global_position = h.global_position + Vector2(-24.0, 24.0)
					cam.global_position = player.global_position
					break
		"night_combat":
			GameData.time_of_day = 21.0
			_begin_horde_phase()
			player.select_weapon_slot(1)
			hud.set_active_weapon_slot(1)
			for i in range(3):
				_spawn_zombie("walker" if i < 2 else "runner", 130.0 + float(i) * 32.0)
		"wave_shop":
			wave_shop.open_shop()
		"dawn_dilemma":
			dawn_modal.open_dilemma({"day": 2, "food_before": 4, "food_consumed": 1, "food_left": 3, "starving": false})
		"demo_alarm":
			player.set_god_mode(true)
			GameData.grant_perk("arc_alarm")
			GameData.grant_perk("chain_barrel")
			player.select_weapon_slot(1)
			hud.set_active_weapon_slot(1)
			var cruiser := props_layer.find_child("PoliceWreckedCruiser", true, false) as CarAlarm
			if is_instance_valid(cruiser):
				cruiser.hp = 64.0
				player.global_position = cruiser.global_position + Vector2(-78.0, 56.0)
				cam.global_position = player.global_position
				cruiser.trigger_alarm()
				for i in range(8):
					var ang := deg_to_rad(float(i) * 45.0 - 15.0)
					var zpos := cruiser.global_position + Vector2(cos(ang), sin(ang)) * randf_range(105.0, 170.0)
					_spawn_demo_zombie("runner" if i % 2 == 0 else "walker", zpos)
		"demo_window_stomp":
			player.set_god_mode(true)
			GameData.grant_perk("shockwave_stomp")
			GameData.grant_perk("executioner_boot")
			GameData.grant_perk("adrenaline_reload")
			for h in _houses:
				if is_instance_valid(h) and h.is_safehouse():
					var winfo: Dictionary = h.get_window_approach_points(0)
					if not winfo.is_empty():
						h.damage_window(0, 60.0, winfo["outside"])
						h.clear_window_glass(0)
						player.global_position = winfo["inside"] + Vector2(36.0, 0.0)
						cam.global_position = h.global_position + Vector2(-60.0, 0.0)
						h._player_inside = true
						for i in range(2):
							var z := _spawn_demo_zombie("runner", winfo["outside"] + Vector2(-18.0 - float(i) * 38.0, float(i) * 14.0))
							z.enter_chase(player.global_position, false)
						for j in range(4):
							var w_off := Vector2(34.0 + float(j % 2) * 34.0, -34.0 + float(j) * 22.0)
							var wz := _spawn_demo_zombie("walker", winfo["inside"] + w_off)
							wz.enter_chase(player.global_position, false)
					break
		"demo_blackout_gen":
			player.set_god_mode(true)
			GameData.grant_perk("overclocked_gen")
			GameData.grant_perk("incendiary_rounds")
			GameData.grant_perk("barricade_thorns")
			GameData.time_of_day = 21.5
			_begin_horde_phase()
			player.select_weapon_slot(1)
			hud.set_active_weapon_slot(1)
			for h in _houses:
				if is_instance_valid(h) and h.is_safehouse():
					h._player_inside = true
					player.global_position = h.get_generator_world_pos() + Vector2(-28.0, 12.0)
					cam.global_position = h.global_position
					trigger_grid_blackout(24.0)
					h.generator_fuel = 85.0
					h.set_generator_running(true)
					for i in range(5):
						var z := _spawn_demo_zombie("breacher" if i == 0 else "walker", h.get_outside_approach_point() + Vector2(float(i - 2) * 30.0, 28.0))
						z.enter_chase(player.global_position, false)
					break
		"demo_extraction":
			player.set_god_mode(true)
			GameData.grant_perk("incendiary_rounds")
			GameData.grant_perk("corpse_detonation")
			GameData.grant_perk("ricochet_slugs")
			GameData.time_of_day = 22.0
			GameData.current_wave = GameData.MAX_WAVES
			player.select_weapon_slot(1)
			hud.set_active_weapon_slot(1)
			player.global_position = Vector2(-28.0, 74.0)
			cam.global_position = Vector2(0.0, 48.0)
			_start_extraction_lz()
			_extraction_timer = 7.2
			for i in range(7):
				var ang := deg_to_rad(float(i) * 51.0 + 10.0)
				var z := _spawn_demo_zombie("runner" if i % 2 == 0 else "walker", Vector2(0.0, 60.0) + Vector2(cos(ang), sin(ang)) * randf_range(145.0, 195.0))
				z.enter_chase(player.global_position, false)
		"sector9_boss":
			player.set_god_mode(true)
			for existing_z in get_tree().get_nodes_in_group("zombies"):
				if existing_z is Zombie and (existing_z as Zombie).kind == "boss":
					existing_z.remove_from_group("zombies")
					existing_z.queue_free()
			GameData.current_wave = GameData.MAX_WAVES
			boss_spawned_for_wave = GameData.MAX_WAVES
			GameData.time_of_day = 21.5
			_begin_horde_phase()
			player.select_weapon_slot(1)
			hud.set_active_weapon_slot(1)
			if is_instance_valid(_canvas_modulate):
				_canvas_modulate.color = Color(0.40, 0.46, 0.58)
			var jboss := _spawn_demo_zombie("juggernaut_boss", player.global_position + Vector2(148.0, -24.0))
			jboss.enter_chase(player.global_position, false)
			var s9_b := _spawn_demo_zombie("breacher", player.global_position + Vector2(185.0, 62.0))
			s9_b.enter_chase(player.global_position, false)
			var s9_r := _spawn_demo_zombie("runner", player.global_position + Vector2(-152.0, -48.0))
			s9_r.enter_chase(player.global_position, false)
			_sync_boss_and_nav_hud()
		"sector12_boss":
			player.set_god_mode(true)
			for existing_z in get_tree().get_nodes_in_group("zombies"):
				if existing_z is Zombie and (existing_z as Zombie).kind == "boss":
					existing_z.remove_from_group("zombies")
					existing_z.queue_free()
			GameData.current_wave = GameData.MAX_WAVES
			boss_spawned_for_wave = GameData.MAX_WAVES
			GameData.time_of_day = 21.5
			_begin_horde_phase()
			player.select_weapon_slot(1)
			hud.set_active_weapon_slot(1)
			if is_instance_valid(_canvas_modulate):
				_canvas_modulate.color = Color(0.36, 0.50, 0.64)
			var cboss := _spawn_demo_zombie("cryo_boss", player.global_position + Vector2(142.0, -18.0))
			cboss.enter_chase(player.global_position, false)
			var s12_sp := _spawn_demo_zombie("spitter", player.global_position + Vector2(178.0, 58.0))
			s12_sp.enter_chase(player.global_position, false)
			var s12_w := _spawn_demo_zombie("walker", player.global_position + Vector2(-148.0, -42.0))
			s12_w.enter_chase(player.global_position, false)
			spawn_boss_slam_vfx(cboss.global_position, 165.0, Color("#22D3EE"), true)
			_sync_boss_and_nav_hud()
		"codex_medals":
			for sample_mid: String in ["first_blood", "barricade_eng", "cryo_hunter"]:
				if not (sample_mid in GameData.unlocked_medals):
					GameData.unlocked_medals.append(sample_mid)
			get_tree().paused = true
			if is_instance_valid(lobby) and is_instance_valid(lobby.story_modal):
				lobby.story_modal.show_intel_codex(false, "medals")
		"pause_perks":
			GameData.grant_perk("shockwave_stomp")
			GameData.grant_perk("incendiary_rounds")
			GameData.grant_perk("ricochet_slugs")
			GameData.equipped_bim = "cryo_grenade"
			GameData.bim_charges = 2
			GameData.bim_max_charges = 2
			GameData.emit_signal("bim_updated", GameData.equipped_bim, GameData.bim_charges, GameData.bim_max_charges)
			get_tree().paused = true
			hud.set_pause_menu_visible(true)

func _spawn_demo_zombie(kind: String, pos: Vector2) -> Zombie:
	var z: Zombie = ZOMBIE_SCENE.instantiate() as Zombie
	z.global_position = clamp_to_playable_arena(pos)
	world_layer.add_child(z)
	z.setup(kind, maxi(1, GameData.current_wave), GameData.danger_level)
	return z

func get_playable_rect() -> Rect2:
	return ARENA_PLAYABLE_RECT

func clamp_to_playable_arena(pos: Vector2, margin: float = 0.0) -> Vector2:
	var r: Rect2 = ARENA_PLAYABLE_RECT.grow(-margin)
	return Vector2(
		clampf(pos.x, r.position.x, r.end.x),
		clampf(pos.y, r.position.y, r.end.y)
	)

func _resolve_valid_spawn_pos(desired_pos: Vector2, origin_pos: Vector2, dist: float) -> Vector2:
	var r := ARENA_PLAYABLE_RECT
	var delta := desired_pos - origin_pos
	var adjusted := desired_pos
	if adjusted.x < r.position.x or adjusted.x > r.end.x:
		adjusted.x = origin_pos.x - delta.x
	if adjusted.y < r.position.y or adjusted.y > r.end.y:
		adjusted.y = origin_pos.y - delta.y
	adjusted = clamp_to_playable_arena(adjusted)
	if not _inside_any_house(adjusted, 20.0):
		return adjusted
	var base_angle := (adjusted - origin_pos).angle() if adjusted.distance_squared_to(origin_pos) > 1.0 else 0.0
	for step_i in range(1, 13):
		var try_ang := base_angle + (TAU / 12.0) * float(step_i)
		var cand := origin_pos + Vector2.from_angle(try_ang) * maxf(180.0, dist)
		var c_delta := cand - origin_pos
		if cand.x < r.position.x or cand.x > r.end.x:
			cand.x = origin_pos.x - c_delta.x
		if cand.y < r.position.y or cand.y > r.end.y:
			cand.y = origin_pos.y - c_delta.y
		cand = clamp_to_playable_arena(cand)
		if not _inside_any_house(cand, 20.0):
			return cand
	return adjusted

func _begin_wave(wave_num: int, announce_survival: bool = false, survived_wave: int = 0) -> void:
	GameData.current_wave = wave_num
	GameData.check_field_medals()
	if is_instance_valid(player) and player.has_method("reset_wave_passives"):
		player.call("reset_wave_passives")
	if GameData.has_method("roll_wave_bounty"):
		if wave_num >= 2 and not _qa_visual_mode:
			GameData.call("roll_wave_bounty", GameData.current_wave)
		else:
			GameData.call("roll_wave_bounty", 1)
	if not _qa_visual_mode:
		_spawn_crates_and_barrels(10 + wave_num)
	_begin_scavenge_phase(announce_survival, survived_wave)
	if wave_num >= 2 and not _qa_visual_mode:
		_deliver_specialist_wave_support()
	if not _qa_visual_mode:
		_trigger_wave_story_dispatch(wave_num)

func _deliver_specialist_wave_support() -> void:
	if not is_instance_valid(player):
		return
	if bool(GameData.rescued_survivors.get("vance", false)):
		if player.has_method("heal"):
			player.heal(12.0)
		GameData.add_fever(-8.0)
		FloatingText.spawn(player.global_position + Vector2(-28.0, -48.0), GameData.t("VANCE: +12 HP", "VANCE: +12 MÁU"), Color("#38BDF8"), 13)
	if bool(GameData.rescued_survivors.get("ash", false)):
		var ash_mat: String = "gun_parts" if randf() < 0.5 else "gunpowder"
		GameData.add_craft_material(ash_mat, 1)
		GameData.add_wood_planks(1)
		FloatingText.spawn(player.global_position + Vector2(28.0, -48.0), GameData.t("ASH: +1 MAT +1 PLANK", "ASH: +1 NL +1 VÁN"), Color("#F59E0B"), 13)
	if bool(GameData.rescued_survivors.get("kuro", false)):
		if GameData.bim_charges < GameData.bim_max_charges:
			GameData.bim_charges = mini(GameData.bim_max_charges, GameData.bim_charges + 1)
			GameData.emit_signal("bim_updated", GameData.equipped_bim, GameData.bim_charges, GameData.bim_max_charges)
			FloatingText.spawn(player.global_position + Vector2(0.0, -64.0), GameData.t("KURO: +1 TOOL", "KURO: +1 NÉM"), Color("#C084FC"), 13)
		else:
			GameData.add_gold(12)
			FloatingText.spawn(player.global_position + Vector2(0.0, -64.0), GameData.t("KURO: +12 SCRAP", "KURO: +12 PHẾ"), Color("#C084FC"), 13)

func _trigger_wave_story_dispatch(wave_num: int) -> void:
	if not is_instance_valid(hud) or not hud.has_method("show_radio_dispatch"):
		return
	var is_industrial := GameData.selected_district == "industrial_yard"
	var is_lab := GameData.selected_district == "quarantine_lab"
	var district_tag := GameData.get_district_short_name()
	var lz_tag := GameData.get_district_lz_label()
	match wave_num:
		1:
			var op_id := GameData.selected_operator
			var sector_tag := GameData.t("Sector 4 Rail Yard", "Bãi Tàu Khu 4") if GameData.selected_sector == "sector4" else district_tag
			var op_lines := (
				{
					"swat": GameData.t("Ballistic team on deck in %s. Lock down Cryo Bay & Reactor Core before 19:00." % sector_tag, "Đội SWAT đổ bộ %s. Kiểm soát Kho Đông Lạnh & Lõi Phản Ứng trước 19:00." % sector_tag),
					"scout": GameData.t("Ghost moving silent through %s cryo fog. Sweep med-chems fast." % sector_tag, "Ghost di chuyển qua sương lạnh %s. Gom hóa chất nhanh gọn." % sector_tag),
					"pyro": GameData.t("Blaze ready in %s. Burn through frozen mutants around Research Lab!" % sector_tag, "Blaze sẵn sàng tại %s. Thiêu rụi lũ quái băng quanh Viện Nghiên Cứu!" % sector_tag),
					"medic": GameData.t("Dr. Hayes deployed in %s. Secure Cryo Bay antibiotics and rescue survivors." % sector_tag, "Bác sĩ Hayes có mặt tại %s. Thu hồi kháng sinh Kho Đông Lạnh và cứu người." % sector_tag),
				}
				if is_lab else (
				{
					"swat": GameData.t("Ballistic team on deck in %s. Lock down the Warehouse & Power Station before 19:00." % sector_tag, "Đội SWAT đã đổ bộ %s. Kiểm soát Kho Hàng & Trạm Điện trước 19:00." % sector_tag),
					"scout": GameData.t("Ghost moving silent through %s alleys. Sweep scrap caches fast and avoid Breachers." % sector_tag, "Ghost di chuyển im lặng qua các hẻm %s. Gom phế liệu nhanh và tránh đám Breacher." % sector_tag),
					"pyro": GameData.t("Blaze ready in %s. Raid the Hardware Depot and turn these tight alleys into fire traps!" % sector_tag, "Blaze sẵn sàng tại %s. Đột kích Kho Cơ Khí và biến các hẻm hẹp thành bẫy lửa!" % sector_tag),
					"medic": GameData.t("Dr. Hayes deployed in %s. Patch up trapped survivors and get them back to the Safehouse." % sector_tag, "Bác sĩ Hayes có mặt tại %s. Ưu tiên cứu người sống sót và đưa về Nhà An Toàn." % sector_tag),
				}
				if is_industrial else
				{
					"swat": GameData.t("Ballistic team on deck in %s. Secure the Clinic & Police Post before 19:00." % sector_tag, "Đội SWAT đã đổ bộ %s. Chiếm Phòng Khám & Đồn Cảnh Sát trước 19:00." % sector_tag),
					"scout": GameData.t("Ghost moving silent in %s. Sweep containers fast and stay off the zombie radar." % sector_tag, "Ghost di chuyển im lặng tại %s. Lục soát nhanh và tránh gây tiếng động." % sector_tag),
					"pyro": GameData.t("Blaze ready in %s. Grab gunpowder at Hardware and burn the choke points!" % sector_tag, "Blaze sẵn sàng tại %s. Gom thuốc súng ở Tiệm Sửa Chữa và đốt điểm nghẽn!" % sector_tag),
					"medic": GameData.t("Dr. Hayes deployed in %s. Prioritize the Clinic and bring survivors back alive." % sector_tag, "Bác sĩ Hayes có mặt tại %s. Ưu tiên Phòng Khám và đưa người sống sót về an toàn." % sector_tag),
				}
			))
			hud.show_radio_dispatch(
				"VANGUARD-01",
				str(op_lines.get(op_id, op_lines["swat"])),
				UITheme.AMBER
			)
		3:
			hud.show_radio_dispatch(
				"VANGUARD-01",
				(
					GameData.t(
						"Coolant sensors spiking beneath Sector 12 Cryo Bay. Craft Molotovs or incendiary gear to melt frost armor.",
						"Cảm biến đông lạnh tăng vọt dưới Kho Đông Lạnh Khu 12. Hãy chế tạo Molotov hoặc vũ khí lửa để phá giáp băng."
					)
					if is_lab else (
					GameData.t(
						"Substation seismic sensors spiking under Sector 9. Craft nail bombs at the Safehouse workbench.",
						"Cảm biến địa chấn Trạm Điện tăng vọt dưới Khu 9. Hãy chế tạo bom đinh tại bàn chế tạo Nhà An Toàn."
					)
					if is_industrial else
					GameData.t(
						"Recon detects heavy seismic movement beneath the central plaza. Craft explosives at the Safehouse.",
						"Trinh sát phát hiện rung chấn lớn dưới quảng trường trung tâm. Hãy chế tạo chất nổ tại Safehouse."
					)
				)),
				UITheme.AMBER
			)
		5:
			var mid_boss := GameData.get_final_boss_name()
			hud.show_radio_dispatch(
				"OVERWATCH",
				GameData.t(
					"Midpoint alert: %s activity converging on %s tonight. Watch the Safehouse flank!" % [mid_boss, district_tag],
					"Cảnh báo giữa chiến dịch: %s đang tiến vào %s đêm nay!" % [mid_boss, district_tag]
				),
				UITheme.CRIMSON
			)
		7:
			hud.show_radio_dispatch(
				"VANGUARD-01",
				GameData.t(
					"Extraction bird fueling at Relay Bravo for %s. Three nights left—keep rescued survivors safe." % lz_tag,
					"Trực thăng giải cứu đang nạp nhiên liệu tại Trạm Bravo hướng tới %s. Còn 3 đêm nữa—hãy bảo vệ người sống sót." % lz_tag
				),
				UITheme.CYAN
			)
		10:
			hud.show_radio_dispatch(
				"EXTRACTION",
				GameData.t(
					"Final night! Survive until 06:00 and reach the %s helipad in the central plaza." % lz_tag,
					"Đêm cuối cùng! Sống sót tới 06:00 và chạy tới bãi đáp %s ở quảng trường trung tâm." % lz_tag
				),
				UITheme.GREEN
			)

func on_survivor_rescued_story(survivor_id: String) -> void:
	if survivor_id == "vance" and GameData.story_quest_stage < 2:
		GameData.story_quest_stage = 2
	if is_instance_valid(hud):
		hud.update_radio_objective()
	if not is_instance_valid(hud) or not hud.has_method("show_radio_dispatch"):
		return
	match survivor_id:
		"vance":
			SoundFX.play_radio_voice("radio_vance_saved")
			hud.show_radio_dispatch(
				"DR. VANCE",
				GameData.t("Back at the Safehouse—I've set up triage. Your medkits and HP recovery are boosted.", "Đã về Safehouse—tôi đã lập trạm y tế. Hồi máu và băng gạc của bạn đã được tăng cường."),
				UITheme.GREEN
			)
		"ash":
			SoundFX.play_radio_voice("radio_ash_saved")
			hud.show_radio_dispatch(
				"ASH",
				GameData.t("Safehouse perimeter locked down. I'm routing extra ammo and armor to your stash.", "Vành đai Safehouse đã khóa chặt. Tôi đang tiếp tế thêm đạn và giáp cho bạn."),
				UITheme.GREEN
			)
		"kuro":
			SoundFX.play_radio_voice("radio_kuro_saved")
			hud.show_radio_dispatch(
				"KURO",
				GameData.t("Made it inside! Patching Vanguard salvage beacons—more scrap and drops inbound.", "Vào trong an toàn rồi! Đang kết nối trạm thu hồi Vanguard—nhiều phế liệu và tiếp tế hơn sắp tới."),
				UITheme.GREEN
			)

func show_intel_log_dispatch(entry: Dictionary) -> void:
	if not is_instance_valid(hud) or not hud.has_method("show_radio_dispatch"):
		return
	var title := GameData.t(str(entry.get("title_en", "INTEL")), str(entry.get("title_vi", "TÌNH BÁO")))
	var body := GameData.t(str(entry.get("body_en", "")), str(entry.get("body_vi", "")))
	hud.show_radio_dispatch(str(entry.get("speaker", "INTEL")), "%s: %s" % [title, body], UITheme.CYAN)

func on_story_container_searched() -> void:
	if is_instance_valid(hud):
		hud.update_radio_objective()
		if GameData.story_quest_stage == 1 and GameData.story_containers_run == 2 and hud.has_method("show_radio_dispatch"):
			var vance_spot := GameData.t("Cryo Bay", "Kho Đông Lạnh") if GameData.selected_district == "quarantine_lab" else (GameData.t("Warehouse", "Kho Hàng") if GameData.selected_district == "industrial_yard" else GameData.t("Clinic", "Phòng Khám"))
			hud.show_radio_dispatch(
				"VANGUARD-01",
				GameData.t("Keycard & intel recovered! Next: rescue Dr. Vance at the %s." % vance_spot, "Đã thu hồi thẻ khóa & tình báo! Tiếp theo: giải cứu BS. Vance tại %s." % vance_spot),
				UITheme.GREEN
			)

func _get_scavenge_duration() -> float:
	if GameData.current_wave <= 1:
		return WAVE1_SCAVENGE_DURATION
	return maxf(18.0, 25.0 - float(GameData.current_wave - 1) * 2.0)

func _begin_scavenge_phase(announce_survival: bool, survived_wave: int = 0) -> void:
	_end_grid_blackout()
	if GameData.has_method("roll_night_condition"):
		GameData.call("roll_night_condition", 1)
	phase = "scavenge"
	phase_time_left = _get_scavenge_duration()
	wave_time_left = phase_time_left
	var first_run_breather: bool = (GameData.current_wave == 1 and GameData.best_wave == 0)
	spawn_timer = 10.0 if first_run_breather else 5.0
	airdrop_timer = 11.0
	surge_triggered = false
	_set_phase_environment(false)
	for house in _houses:
		house.set_workbench_enabled(true)

	if GameData.current_wave > 1 and GameData.current_wave % 2 == 0:
		var definition: Dictionary = _house_defs[randi() % _house_defs.size()]
		_spawn_searchable_container(str(definition["theme"]), _container_name_for_theme(str(definition["theme"])), definition["pos"] + Vector2(randf_range(-52.0, 52.0), randf_range(-32.0, 28.0)))

	if not _qa_visual_mode and not first_run_breather:
		for _i in range(2):
			_spawn_zombie("runner", randf_range(360.0, 440.0))
		if GameData.current_wave >= 2:
			_spawn_house_sleepers()
	if announce_survival and is_instance_valid(player):
		var scav_secs: int = int(round(phase_time_left))
		FloatingText.spawn(
			player.global_position + Vector2(0, -70),
			GameData.t(
				"NIGHT %d SURVIVED — SCAVENGE & REGROUP (%ds)" % [survived_wave, scav_secs],
				"ĐÃ SỐNG SÓT ĐÊM %d — LỤC SOÁT & TẬP HỢP (%ds)" % [survived_wave, scav_secs]
			),
			UITheme.CYAN,
			19
		)
	hud.update_phase("scavenge", GameData.current_wave, phase_time_left)

func _announce_night_condition(cond_id: String) -> void:
	if cond_id == "clear_storm" or cond_id.is_empty():
		return
	if not is_instance_valid(hud) or not hud.has_method("show_event_banner"):
		return
	match cond_id:
		"blood_moon":
			hud.show_event_banner(
				GameData.t("BLOOD MOON — +15% CRIT & +25% SCRAP", "TRĂNG MÁU — +15% CHÍ MẠNG & +25% PHẾ"),
				Color("#EF4444"),
				4.0
			)
		"acid_rain":
			hud.show_event_banner(
				GameData.t("ACID RAIN — +15% BURN DMG", "MƯA AXIT — +15% SÁT THƯƠNG LỬA"),
				Color("#84CC16"),
				4.0
			)
		"dense_fog":
			hud.show_event_banner(
				GameData.t("CRYO FOG — -20% VISION & STEALTH CRIT", "SƯƠNG MÙ ĐẶC — -20% TẦM NHÌN & CHÍ MẠNG ẨN"),
				Color("#94A3B8"),
				4.0
			)
		"emp_storm":
			hud.show_event_banner(
				GameData.t("ION STORM — +35% EMP & +15% RELOAD", "BÃO ION — +35% EMP & +15% NẠP ĐẠN"),
				Color("#A855F7"),
				4.0
			)

func _begin_horde_phase() -> void:
	if not GameData.is_run_active or phase != "scavenge":
		return
	phase = "horde"
	if not GameData.is_night_time():
		GameData.time_of_day = 19.5
	if not GameData.is_daily_outbreak and GameData.has_mutator("mutant_strain"):
		GameData.add_fever(8.0)
	phase_time_left = clampf(30.0 + float(GameData.current_wave) * 1.5, 30.0, 45.0)
	wave_time_left = phase_time_left
	spawn_timer = 0.2
	surge_triggered = false
	for house in _houses:
		house.set_workbench_enabled(false)
	_set_phase_environment(true)
	SoundFX.play("boss_alarm", 0.0, -1.0)
	hud.update_phase("horde", GameData.current_wave, phase_time_left)
	if not _qa_visual_mode and GameData.has_method("roll_night_condition"):
		var cond_id: String = str(GameData.call("roll_night_condition", GameData.current_wave))
		_announce_night_condition(cond_id)
	var blackout_chance: float = 1.0 if (not GameData.is_daily_outbreak and GameData.has_mutator("cryo_blackout")) else (0.42 if GameData.current_wave == 2 else 0.52)
	if GameData.current_wave >= 2 and randf() < blackout_chance:
		_blackout_pending = true
		_blackout_delay_timer = randf_range(3.5, 7.0)

func trigger_grid_blackout(duration: float = -1.0) -> void:
	_blackout_active = true
	_blackout_pending = false
	var blk_dur := duration if duration > 0.0 else randf_range(16.0, 20.0)
	if not GameData.is_daily_outbreak and GameData.has_mutator("cryo_blackout"):
		blk_dur *= 1.45
	_blackout_timer = blk_dur
	_lightning_timer = randf_range(2.0, 3.8)
	for i in range(_streetlamp_lights.size()):
		if is_instance_valid(_streetlamp_lights[i]):
			_streetlamp_lights[i].energy = 0.0
			_streetlamp_lights[i].enabled = false
	if is_instance_valid(_canvas_modulate):
		_canvas_modulate.color = Color(0.24, 0.31, 0.44)
	if is_instance_valid(_rain_particles):
		_rain_base_amount = 165
		_apply_rain_amount()
		_rain_particles.initial_velocity_min = 560.0
		_rain_particles.initial_velocity_max = 690.0
		_rain_particles.color = Color(0.74, 0.84, 0.98, 0.36)
	_fog_update_timer = 0.0
	SoundFX.play("blackout", 0.05, -2.0)
	if is_instance_valid(hud) and hud.has_method("show_event_banner"):
		hud.show_event_banner(
			GameData.t("⚡ GRID BLACKOUT — STAY IN THE LIGHT", "⚡ MẤT ĐIỆN TOÀN KHU — GIỮ ÁNH ĐÈN"),
			UITheme.AMBER,
			4.0
		)

func trigger_lightning_flash() -> void:
	_lightning_flash_timer = 0.18
	_visibility_update_timer = 0.0
	_fog_update_timer = 0.0
	SoundFX.play_thunder()
	add_screen_shake(4.5)
	if is_instance_valid(_lightning_flash_rect):
		_lightning_flash_rect.visible = true
		_lightning_flash_rect.color = Color(0.88, 0.94, 1.0, 0.42)

func _end_grid_blackout() -> void:
	var was_active := _blackout_active or _blackout_pending
	_blackout_active = false
	_blackout_pending = false
	_blackout_delay_timer = 0.0
	_blackout_timer = 0.0
	_lightning_timer = 0.0
	_lightning_flash_timer = 0.0
	_fog_update_timer = 0.0
	if is_instance_valid(_lightning_flash_rect):
		_lightning_flash_rect.visible = false
		_lightning_flash_rect.color.a = 0.0
	if was_active:
		_set_phase_environment(phase == "horde" or GameData.is_night_time())
	else:
		var target_energy := 0.72 if (phase == "horde" or GameData.is_night_time()) else 0.58
		for i in range(_streetlamp_lights.size()):
			if is_instance_valid(_streetlamp_lights[i]):
				_streetlamp_lights[i].energy = target_energy

func _set_phase_environment(horde_night: bool) -> void:
	if _canvas_modulate:
		var target := Color(0.46, 0.54, 0.70) if (horde_night or GameData.is_night_time()) else Color(1.06, 1.04, 0.99)
		var transition := create_tween()
		transition.tween_property(_canvas_modulate, "color", target, 1.0)
	if _rain_particles:
		if _blackout_active:
			_rain_base_amount = 165
			_apply_rain_amount()
			_rain_particles.initial_velocity_min = 560.0
			_rain_particles.initial_velocity_max = 690.0
			_rain_particles.color = Color(0.74, 0.84, 0.98, 0.36)
		else:
			_rain_base_amount = 130 if horde_night else 75
			_apply_rain_amount()
			_rain_particles.initial_velocity_min = 520.0 if horde_night else 380.0
			_rain_particles.initial_velocity_max = 640.0 if horde_night else 460.0
			_rain_particles.color = Color(0.72, 0.82, 0.96, 0.32 if horde_night else 0.20)
	_fog_update_timer = 0.0
	for i in range(_streetlamp_lights.size()):
		if is_instance_valid(_streetlamp_lights[i]):
			_streetlamp_lights[i].energy = 0.72 if horde_night else 0.58

func _spawn_crates_and_barrels(count: int) -> void:
	var existing := get_tree().get_nodes_in_group("explosive_barrels").size()
	var to_spawn := maxi(0, int(ceil(float(count) / 5.0)) - existing)
	var origin := player.global_position if is_instance_valid(player) else Vector2.ZERO
	for i in range(to_spawn):
		var spawn_pos := Vector2.ZERO
		var found_position := false
		for _attempt in range(20):
			var angle := randf() * TAU
			var dist := randf_range(160.0, 620.0)
			spawn_pos = origin + Vector2.from_angle(angle) * dist
			if not _inside_any_house(spawn_pos, 24.0):
				found_position = true
				break
		if not found_position:
			continue
		var c: DestructibleCrate = CRATE_SCENE.instantiate()
		c.is_barrel = true
		c.global_position = spawn_pos
		world_layer.add_child(c)

func _container_name_for_theme(theme: String) -> String:
	match theme:
		"police":
			return "POLICE LOCKER"
		"clinic":
			return "CLINIC CABINET"
		"diner":
			return "DINER COUNTER"
		"hardware":
			return "HARDWARE CACHE"
		_:
			return "SUPPLY CRATE"

func _spawn_landmark_vehicle(tex: Texture2D, pos: Vector2, box_size: Vector2, sp_scale: Vector2, node_name: String, vehicle_kind: String, rot_rad: float = 0.0, parent_node: Node = null) -> CarAlarm:
	var car := CarAlarm.new()
	car.name = node_name
	car.position = pos
	car.setup_vehicle(vehicle_kind)
	var car_collision := CollisionShape2D.new()
	var car_shape := RectangleShape2D.new()
	car_shape.size = box_size
	car_collision.shape = car_shape
	car.add_child(car_collision)
	var car_sh := UITheme.make_ground_shadow(Vector2(box_size.x * 0.52, box_size.y * 0.44), 12.0, 0.36)
	car_sh.position = Vector2(0.0, 14.0)
	car_sh.z_index = -6
	car.add_child(car_sh)
	var sp := Sprite2D.new()
	sp.texture = tex
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.scale = sp_scale
	sp.rotation = rot_rad
	sp.z_index = -4
	car.add_child(sp)
	var target_parent: Node = parent_node if parent_node != null else props_layer
	target_parent.add_child(car)
	return car

func _spawn_searchable_container(theme: String, container_name: String, spawn_position: Vector2, linked_vehicle: Node = null) -> void:
	var container := SEARCHABLE_CONTAINER_SCRIPT.new() as SearchableContainer
	container.setup(theme, container_name, linked_vehicle)
	container.position = spawn_position
	world_layer.add_child(container)

func _spawn_qa_cast() -> void:
	var kinds := ["walker", "runner", "bloater", "spitter"]
	var test_positions := [
		Vector2(-56.0, -46.0),
		Vector2(56.0, -46.0),
		Vector2(-56.0, 46.0),
		Vector2(56.0, 46.0)
	]
	for index in range(kinds.size()):
		var test_zombie := ZOMBIE_SCENE.instantiate() as Zombie
		test_zombie.setup(kinds[index], 1, 0)
		test_zombie.position = player.position + test_positions[index]
		world_layer.add_child(test_zombie)
		test_zombie.set_physics_process(false)
	if GameData.time_of_day >= 19.0:
		_spawn_qa_boss()

func _spawn_qa_boss() -> void:
	for existing in get_tree().get_nodes_in_group("zombies"):
		if existing is Zombie and (existing as Zombie).kind == "boss":
			return
	var test_boss := ZOMBIE_SCENE.instantiate() as Zombie
	test_boss.setup("boss", 1, 0)
	test_boss.position = player.position + Vector2(0.0, 88.0)
	world_layer.add_child(test_boss)
	test_boss.set_physics_process(false)

func _publish_qa_cast_state() -> void:
	var zombies: Array[Dictionary] = []
	for node in get_tree().get_nodes_in_group("zombies"):
		if not node is Zombie or node.global_position.distance_to(player.global_position) > 140.0:
			continue
		var animated := (node as Zombie).sprite
		if not is_instance_valid(animated) or animated.sprite_frames == null:
			continue
		zombies.append({
			"kind": (node as Zombie).kind,
			"resource": animated.sprite_frames.resource_path,
			"animation": animated.animation,
			"frame": animated.frame,
			"fps": animated.sprite_frames.get_animation_speed(animated.animation),
			"playing": animated.is_playing(),
			"visible": animated.is_visible_in_tree()
		})
	var barrels: Array[Dictionary] = []
	for node in get_tree().get_nodes_in_group("burning_barrels"):
		var animated := node.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
		if not is_instance_valid(animated) or animated.sprite_frames == null:
			continue
		barrels.append({
			"resource": animated.sprite_frames.resource_path,
			"animation": animated.animation,
			"frame": animated.frame,
			"fps": animated.sprite_frames.get_animation_speed(animated.animation),
			"playing": animated.is_playing(),
			"visible": animated.is_visible_in_tree()
		})
	JavaScriptBridge.eval("window.__zSurvivorCast = " + JSON.stringify({"zombies": zombies, "barrels": barrels}))

func _process(delta: float) -> void:
	if not GameData.is_run_active:
		if is_instance_valid(_fog_overlay):
			_fog_overlay.visible = false
		if is_instance_valid(_fog_viewport):
			_fog_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	if get_tree().paused:
		return
	if not is_instance_valid(player):
		return
	if OS.has_feature("web") and Engine.has_singleton("JavaScriptBridge"):
		if bool(JavaScriptBridge.eval("try { Boolean(window.__zSurvivorBlurRequested); } catch(e) { false; }")):
			JavaScriptBridge.eval("try { window.__zSurvivorBlurRequested = false; } catch(e) {}")
			handle_focus_lost()
			if get_tree().paused:
				return
	if _qa_visual_mode:
		_qa_visual_state_timer -= delta
		if _qa_visual_state_timer <= 0.0:
			_qa_visual_state_timer = 0.1
			_publish_qa_cast_state()
	_update_zombie_spatial_index(delta)
	GameData.tick_noise(delta)
	var stealthing: bool = player.has_method("is_stealthing") and player.is_stealthing()
	hud.update_noise(GameData.noiseRating, stealthing)
	if _onboarding_active:
		_update_onboarding()
	if GameData.noiseRating < 75.0:
		_noise_horde_triggered = false
	elif GameData.noiseRating >= 100.0 and not _noise_horde_triggered:
		_noise_horde_triggered = true
		GameData.set_noise(68.0)
		FloatingText.spawn(player.global_position + Vector2(0, -72), GameData.t("HORDE DRAWN!", "BẦY ĐÀN BỊ HÚT TỚI!"), UITheme.CRIMSON, 22)
		for _i in range(12 + GameData.current_wave):
			_spawn_zombie("walker", randf_range(500.0, 660.0))

	_light_clock += delta
	if _hitstop_cd > 0.0:
		_hitstop_cd = maxf(0.0, _hitstop_cd - delta)
	if _blackout_pending and phase == "horde":
		_blackout_delay_timer -= delta
		if _blackout_delay_timer <= 0.0:
			trigger_grid_blackout()
	if _blackout_active:
		_blackout_timer -= delta
		_lightning_timer -= delta
		if _lightning_timer <= 0.0:
			trigger_lightning_flash()
			_lightning_timer = randf_range(3.5, 5.5)
		if _blackout_timer <= 0.0:
			_end_grid_blackout()
	if _lightning_flash_timer > 0.0:
		_lightning_flash_timer = maxf(0.0, _lightning_flash_timer - delta)
		if is_instance_valid(_lightning_flash_rect):
			_lightning_flash_rect.color.a = 0.42 * (_lightning_flash_timer / 0.18)
			if _lightning_flash_timer <= 0.0:
				_lightning_flash_rect.visible = false
	var flash_t := clampf(_lightning_flash_timer / 0.18, 0.0, 1.0)
	if is_instance_valid(_rain_particles):
		_rain_particles.modulate = Color.WHITE.lerp(Color(1.65, 1.8, 2.0, 1.0), flash_t)
	_update_rain_ripples(delta)
	for pg in _puddle_glints:
		var pg_sp: Sprite2D = pg.get("sprite")
		if not is_instance_valid(pg_sp):
			continue
		var base_col: Color = pg.get("base_color", Color.WHITE)
		var base_a: float = float(pg.get("base_alpha", 0.09))
		if _blackout_active and str(pg.get("kind", "")) == "lamp":
			base_a = 0.0
		elif _blackout_active and str(pg.get("kind", "")) == "barrel":
			base_a *= 0.55
		var shimmer := 0.88 + 0.12 * sin(_light_clock * 3.2 + pg_sp.position.x * 0.03)
		var lit_col := base_col.lerp(Color(0.84, 0.93, 1.0), flash_t)
		pg_sp.modulate = Color(lit_col.r, lit_col.g, lit_col.b, minf(0.32, base_a * shimmer + flash_t * 0.14))
	var low_fx: bool = _is_low_fx_mode()
	var is_night_lights: bool = GameData.is_night_time()
	var cam_pos_lights: Vector2 = cam.global_position if is_instance_valid(cam) else player.global_position
	var light_cull_sq: float = (580.0 * 580.0) if (is_night_lights or phase == "horde") else (640.0 * 640.0)
	var low_fx_barrel_sq: float = 420.0 * 420.0
	_barrel_cache_timer -= delta
	if _barrel_cache_timer <= 0.0:
		_barrel_cache_timer = 0.5
		_refresh_burning_barrels_cache()
	for b_node in _cached_burning_barrels:
		if is_instance_valid(b_node):
			var b2d: Node2D = b_node as Node2D
			var fg: PointLight2D = b_node.get_node_or_null("FireGlow") as PointLight2D
			if is_instance_valid(fg):
				var b_dist_sq: float = b2d.global_position.distance_squared_to(cam_pos_lights)
				var barrel_light_on: bool = b_dist_sq <= light_cull_sq and (not low_fx or is_night_lights or phase == "horde" or b_dist_sq <= low_fx_barrel_sq)
				fg.enabled = barrel_light_on
				if barrel_light_on:
					fg.energy = (0.22 if _blackout_active else 0.38) + 0.03 * sin(_light_clock * 7.5 + b2d.position.x * 0.05)
	for i in range(_streetlamp_lights.size()):
		var lamp: PointLight2D = _streetlamp_lights[i]
		if is_instance_valid(lamp):
			var lamp_dist_sq: float = lamp.global_position.distance_squared_to(cam_pos_lights)
			var lamp_on: bool = (not _blackout_active) and (lamp_dist_sq <= light_cull_sq) and not (not is_night_lights and phase != "horde" and low_fx)
			lamp.enabled = lamp_on
			if lamp_on:
				var lamp_base: float = 0.72 if phase == "horde" or phase == "clear" else 0.58
				lamp.energy = lamp_base + 0.04 * sin(_light_clock * (5.0 + float(i) * 0.4) + float(i))
			elif _blackout_active:
				lamp.energy = 0.0

	# Sync virtual joystick
	player.virtual_joy = hud.joy_vector
	if _kill_streak_timer > 0.0:
		_kill_streak_timer = maxf(0.0, _kill_streak_timer - delta)
		if _kill_streak_timer <= 0.0:
			_kill_streak = 0

	# Camera follow + shake + directional recoil
	shake_strength = maxf(0.0, shake_strength - 28.0 * delta)
	cam_recoil = cam_recoil.lerp(Vector2.ZERO, clampf(16.0 * delta, 0.0, 1.0))
	var shake_off := Vector2(randf_range(-shake_strength, shake_strength), randf_range(-shake_strength, shake_strength))
	cam.global_position = cam.global_position.lerp(player.global_position, clampf(10.0 * delta, 0.0, 1.0)) + shake_off + cam_recoil
	_update_fog_and_visibility(delta)

	# 24-Hour Day/Night Survival Clock
	GameData.run_time += delta
	var prev_hour := GameData.time_of_day
	GameData.time_of_day += delta * 0.28
	if GameData.time_of_day >= 24.0:
		GameData.time_of_day -= 24.0
	var is_night := GameData.is_night_time()
	var lz_pad := props_layer.get_node_or_null("Sector7LZPad") as Node2D
	if is_instance_valid(lz_pad):
		lz_pad.modulate.a = 0.0 if (is_night and not _extraction_active) else 1.0
	SoundFX.set_day_night_bgm(is_night)
	var player_indoors := false
	for h in _houses:
		if is_instance_valid(h) and h.has_method("is_player_inside") and h.is_player_inside():
			player_indoors = true
			break
	SoundFX.set_rain_ambience(1.0 if _blackout_active else (0.78 if is_night else 0.35), player_indoors)
	if prev_hour < 6.0 and GameData.time_of_day >= 6.0:
		GameData.day_count += 1
		var report := GameData.consume_dawn_rations()
		if DisplayServer.get_name() != "headless" and not dawn_modal.visible:
			dawn_modal.open_dilemma(report)
	var active_cond_var: Variant = GameData.get("active_night_condition")
	var active_cond: String = str(active_cond_var) if active_cond_var != null else "clear_storm"
	if is_instance_valid(_canvas_modulate):
		var cur_dist: String = GameData.selected_district
		var target_mod: Color = (
			(Color(0.24, 0.36, 0.46) if _blackout_active else (Color(0.36, 0.50, 0.64) if is_night else Color(0.95, 1.01, 1.06)))
			if cur_dist == "quarantine_lab" else (
			(Color(0.28, 0.34, 0.44) if _blackout_active else (Color(0.40, 0.46, 0.58) if is_night else Color(0.98, 1.00, 1.04)))
			if cur_dist == "industrial_yard" else
			(Color(0.30, 0.38, 0.52) if _blackout_active else (Color(0.46, 0.54, 0.70) if is_night else Color(1.06, 1.04, 0.99)))
		))
		if is_night or phase == "horde":
			match active_cond:
				"blood_moon":
					target_mod = target_mod.lerp(Color(0.62, 0.28, 0.34), 0.35)
				"acid_rain":
					target_mod = target_mod.lerp(Color(0.38, 0.56, 0.34), 0.32)
				"dense_fog":
					target_mod = target_mod.lerp(Color(0.48, 0.58, 0.68), 0.32)
				"emp_storm":
					target_mod = target_mod.lerp(Color(0.38, 0.34, 0.66), 0.34)
		_canvas_modulate.color = _canvas_modulate.color.lerp(target_mod, clampf(1.5 * delta, 0.0, 1.0))
	if is_instance_valid(_rain_particles):
		var target_rain: Color = Color(0.74, 0.84, 0.98, 0.36) if _blackout_active else Color(0.72, 0.82, 0.96, 0.32 if (is_night or phase == "horde") else 0.20)
		if is_night or phase == "horde":
			match active_cond:
				"blood_moon":
					target_rain = Color(0.94, 0.36, 0.40, 0.36)
				"acid_rain":
					target_rain = Color(0.56, 0.88, 0.26, 0.38)
				"dense_fog":
					target_rain = Color(0.68, 0.82, 0.90, 0.34)
				"emp_storm":
					target_rain = Color(0.70, 0.50, 0.98, 0.38)
		_rain_particles.color = _rain_particles.color.lerp(target_rain, clampf(2.0 * delta, 0.0, 1.0))

	if GameData.selected_district == "quarantine_lab" and is_instance_valid(player) and player.hp > 0.0:
		_sector12_hazard_timer -= delta
		if _sector12_hazard_timer <= 0.0:
			_sector12_hazard_timer = 0.25
			var now_sec: float = float(Time.get_ticks_msec()) * 0.001
			if GameData.selected_operator != "pyro":
				for fr_pos in _sector12_frost_spots:
					if player.global_position.distance_to(fr_pos) <= 44.0:
						if player.has_method("apply_cryo_chill"):
							player.apply_cryo_chill(0.9)
						break
			for sl_pos in _sector12_sludge_spots:
				if player.global_position.distance_to(sl_pos) <= 44.0:
					var last_pl_sl: float = float(player.get_meta("sludge_tick_t", -9.0))
					if now_sec - last_pl_sl >= 0.75:
						player.set_meta("sludge_tick_t", now_sec)
						if player.has_method("take_damage"):
							player.take_damage(3.0, false)
						GameData.add_fever(2.0 if GameData.selected_operator == "medic" else 4.0)
					break
			for z in get_tree().get_nodes_in_group("zombies"):
				if not is_instance_valid(z) or bool(z.get("is_dead")):
					continue
				var z_node: Node2D = z as Node2D
				var zpos: Vector2 = z_node.global_position
				var z_kind_str: String = str(z.get("kind"))
				if z_kind_str != "cryo_boss":
					for fr_pos in _sector12_frost_spots:
						if zpos.distance_to(fr_pos) <= 44.0:
							if z.has_method("apply_emp_slow"):
								z.apply_emp_slow(0.6)
							break
				if bool(z.get("is_boss")) or z_kind_str == "bloater":
					continue
				for sl_pos in _sector12_sludge_spots:
					if zpos.distance_to(sl_pos) <= 44.0:
						var last_sl: float = float(z.get_meta("sludge_tick_t", -9.0))
						if now_sec - last_sl >= 0.60:
							z.set_meta("sludge_tick_t", now_sec)
							if z.has_method("take_damage"):
								z.take_damage(6.0, sl_pos, false, 0.0, 99, true)
						break

	var scav_secs: int = int(ceil(maxf(0.0, phase_time_left))) if (phase == "scavenge" and not is_night) else -1
	hud.update_clock(GameData.day_count, GameData.time_of_day, is_night, scav_secs)
	hud.update_kills(GameData.run_kills)
	var can_stomp := player.get_stomp_target() != null
	hud.update_dash(player.dash_cd, 0.65, can_stomp)
	_radio_obj_timer -= delta
	if _radio_obj_timer <= 0.0:
		_radio_obj_timer = 0.25
		hud.update_radio_objective()
	_update_rescue_hud(delta)
	_hud_sync_timer -= delta
	if _hud_sync_timer <= 0.0:
		_hud_sync_timer = 0.083
		_sync_boss_and_nav_hud()

	if _extraction_active:
		var inside := is_instance_valid(_lz_node) and player.global_position.distance_to(_lz_node.global_position) <= 96.0
		if inside:
			_extraction_timer -= delta
		_update_extraction_chopper(delta)
		hud.update_extraction(_extraction_timer, inside)
		spawn_timer -= delta
		if spawn_timer <= 0.0:
			spawn_timer = 0.75
			_spawn_zombie("runner", randf_range(380.0, 500.0))
		if _extraction_timer <= 0.0:
			_extraction_active = false
			_on_victory()
		return

	if phase == "scavenge":
		phase_time_left = maxf(0.0, phase_time_left - delta)
		wave_time_left = phase_time_left
		spawn_timer -= delta
		if spawn_timer <= 0.0 and phase_time_left > 0.0:
			spawn_timer = 7.0 / (1.25 if GameData.noiseRating > 50.0 else 1.0)
			_spawn_zombie("runner", randf_range(360.0, 440.0))
		_process_airdrop_timer(delta)
		if phase_time_left <= 0.0:
			_begin_horde_phase()
		return

	if phase == "horde":
		phase_time_left = maxf(0.0, phase_time_left - delta)
		wave_time_left = phase_time_left
		if phase_time_left > 0.0:
			spawn_timer -= delta
			if spawn_timer <= 0.0:
				var noise_spawn_mult := 1.25 if GameData.noiseRating > 50.0 else 1.0
				var endless_scale := 1.35 if GameData.endless_mode else 1.0
				var mut_scale: float = 1.35 if (GameData.has_mutator("horde_surge") and not GameData.is_daily_outbreak) else 1.0
				var dist_data: Dictionary = GameData.get_district_data()
				var dist_threat: float = lerpf(1.0, float(dist_data.get("threat_pressure", 1.0)), 0.55)
				spawn_timer = maxf(0.14, (0.58 - float(GameData.current_wave) * 0.04) / (noise_spawn_mult * endless_scale * mut_scale * dist_threat))
				var batch: int = 2 + int(GameData.current_wave / 2)
				if GameData.endless_mode:
					batch += 1 + int(GameData.current_wave / 5)
				for _b in range(batch):
					_spawn_zombie()

			if not surge_triggered and phase_time_left < 12.0:
				surge_triggered = true
				FloatingText.spawn(player.global_position + Vector2(0, -56), GameData.t("HORDE SURGE!", "BẦY ZOMBIE TRÀN TỚI!"), UITheme.AMBER, 20)
				for _s in range(6 + GameData.current_wave):
					_spawn_zombie("runner" if randf() < 0.6 else "", randf_range(360.0, 480.0))

			if GameData.current_wave == 1 and boss_spawned_for_wave < 1 and phase_time_left < 16.0:
				boss_spawned_for_wave = 1
				if GameData.story_quest_stage < 2:
					GameData.story_quest_stage = 2
					hud.update_radio_objective()
				_spawn_zombie("alpha")
				SoundFX.play("boss_alarm", 0.0, 0.0)
				SoundFX.play_boss_bgm()
				SoundFX.play_radio_voice("radio_vanguard_alpha")
				FloatingText.spawn(player.global_position + Vector2(0, -60), GameData.t("NIGHT 1 ALPHA BRUTE!", "TRÙM ALPHA ĐÊM 1!"), UITheme.AMBER, 22)
				if is_instance_valid(hud) and hud.has_method("show_radio_dispatch"):
					var gate_name := GameData.get_north_gate_short_label()
					hud.show_radio_dispatch("SENSOR", GameData.t("Perimeter Alpha Brute inbound! Slay it to unlock %s!" % gate_name, "Trùm Alpha đang tràn vào! Tiêu diệt nó để mở %s!" % gate_name), UITheme.CRIMSON)
				add_screen_shake(6.0)
			if (GameData.current_wave == 5 or GameData.current_wave == 10) and boss_spawned_for_wave < GameData.current_wave and phase_time_left < 18.0:
				boss_spawned_for_wave = GameData.current_wave
				var boss_kind := "cryo_boss" if GameData.selected_district == "quarantine_lab" else ("juggernaut_boss" if GameData.selected_district == "industrial_yard" else "boss")
				_spawn_zombie(boss_kind)
				SoundFX.play("boss_alarm", 0.0, 0.0)
				SoundFX.play_boss_bgm()
				SoundFX.play_radio_voice("radio_sensor_boss")
				FloatingText.spawn(player.global_position + Vector2(0, -60), GameData.t("%s INBOUND!" % GameData.get_final_boss_name().to_upper(), "TRÙM %s ĐANG TỚI!" % GameData.get_final_boss_name().to_upper()), UITheme.CRIMSON, 22)
				if is_instance_valid(hud) and hud.has_method("show_radio_dispatch"):
					var breach_zone := GameData.get_district_short_name()
					hud.show_radio_dispatch("SENSOR", GameData.t("Apex %s breached %s! Keep out of its slam radius!" % [GameData.get_final_boss_name(), breach_zone], "%s đã phá vỡ vành đai %s! Tránh vòng giậm địa chấn!" % [GameData.get_final_boss_name(), breach_zone]), UITheme.CRIMSON)
				add_screen_shake(8.0)
			if GameData.endless_mode and GameData.current_wave % 3 == 0 and boss_spawned_for_wave < GameData.current_wave and phase_time_left < 20.0:
				boss_spawned_for_wave = GameData.current_wave
				var endless_boss_kind := "cryo_boss" if GameData.selected_district == "quarantine_lab" else ("juggernaut_boss" if GameData.selected_district == "industrial_yard" or GameData.current_wave % 6 == 0 else "boss")
				_spawn_zombie(endless_boss_kind)
				SoundFX.play("boss_alarm", 0.0, 0.0)
				SoundFX.play_boss_bgm()
				FloatingText.spawn(player.global_position + Vector2(0, -60), GameData.t("ENDLESS APEX INBOUND!", "TRÙM VÔ TẬN ĐANG TỚI!"), UITheme.CRIMSON, 22)
				add_screen_shake(10.0)
			_process_airdrop_timer(delta)
			return

		phase = "clear"
		if not is_instance_valid(_get_live_boss()):
			hud.update_boss_bar(false, 0.0, 1.0)
			SoundFX.stop_boss_bgm()

	if phase == "clear":
		var remaining := get_total_remaining_zombie_count()
		if remaining == 0:
			_complete_night()

func has_unobstructed_sight(from_pos: Vector2, to_pos: Vector2) -> bool:
	## Returns true when no solid building wall or closed door lies between two world points.
	if from_pos.distance_squared_to(to_pos) <= 4.0:
		return true
	var space := get_world_2d().direct_space_state if get_world_2d() else null
	if space == null:
		return true
	var query := PhysicsRayQueryParameters2D.create(from_pos, to_pos, VISION_WALL_MASK)
	return space.intersect_ray(query).is_empty()

func is_world_point_visible_to_player(world_pos: Vector2) -> bool:
	## Unified visibility test shared by night/day culling and enemy reveal (aura + sight cone + barrels + lightning).
	if not is_instance_valid(player):
		return false
	if _lightning_flash_timer > 0.0:
		return true
	var p_pos := player.global_position
	var offset := world_pos - p_pos
	var dist := offset.length()
	var panic := clampf(float(player.get("panic_level")), 0.0, 1.0)
	var aura_radius := lerpf(SIGHT_AURA_RADIUS, 138.0, panic)
	if dist <= aura_radius:
		if has_unobstructed_sight(p_pos, world_pos):
			return true
	var vision_mult := float(GameData.run_bonuses.get("vision_range_mult", 1.0))
	var sight_range := (SIGHT_CONE_RANGE_NIGHT if GameData.is_night_time() else SIGHT_CONE_RANGE_DAY) * vision_mult * lerpf(1.0, 0.82, panic)
	var half_angle := SIGHT_CONE_HALF_ANGLE_RAD * lerpf(1.0, 0.76, panic)
	if dist <= sight_range and dist > 0.001:
		var aim_dir: Vector2 = player.get_aim_direction() if player.has_method("get_aim_direction") else Vector2.RIGHT
		if offset.normalized().dot(aim_dir.normalized()) >= cos(half_angle):
			if has_unobstructed_sight(p_pos, world_pos):
				return true
	for barrel in get_tree().get_nodes_in_group("burning_barrels"):
		if is_instance_valid(barrel) and (barrel as Node2D).visible:
			var b_pos := (barrel as Node2D).global_position
			if b_pos.distance_to(world_pos) <= BARREL_LIGHT_RADIUS and has_unobstructed_sight(b_pos, world_pos):
				return true
	for fl in get_tree().get_nodes_in_group("flare_lights"):
		if is_instance_valid(fl):
			var fl_pos := (fl as Node2D).global_position
			if fl_pos.distance_to(world_pos) <= BARREL_LIGHT_RADIUS and has_unobstructed_sight(fl_pos, world_pos):
				return true
	for h in _houses:
		if is_instance_valid(h) and h.has_method("is_generator_powered") and h.is_generator_powered():
			var g_pos: Vector2 = h.get_generator_world_pos()
			if g_pos.distance_to(world_pos) <= 190.0:
				return true
	return false

func emit_noise(noise_pos: Vector2, radius: float, priority: int = 1) -> void:
	## Broadcasts an audible disturbance to zombies within radius and renders subtle HUD ripples for loud events.
	if radius <= 0.0:
		return
	var r_sq := radius * radius
	for z in get_tree().get_nodes_in_group("zombies"):
		if not is_instance_valid(z) or z.get("is_dead") or not z.is_physics_processing():
			continue
		if z.global_position.distance_squared_to(noise_pos) <= r_sq and z.has_method("hear_noise"):
			z.hear_noise(noise_pos, radius, priority)
	if priority >= 3 and is_instance_valid(hud):
		if hud.has_method("add_sound_ripple"):
			hud.add_sound_ripple(noise_pos, UITheme.CRIMSON if priority >= 4 else UITheme.AMBER)
		if hud.has_method("pulse_noise_meter"):
			hud.pulse_noise_meter(1.35 if priority >= 4 else 1.0)

func _update_fog_and_visibility(delta: float) -> void:
	if not is_instance_valid(_fog_material) or not is_instance_valid(player):
		return
	var is_night: bool = GameData.is_night_time()
	var lz_pad: Node2D = props_layer.get_node_or_null("Sector7LZPad") as Node2D
	if is_instance_valid(lz_pad):
		lz_pad.modulate.a = 0.0 if (is_night and not _extraction_active) else 1.0
	var dusk_fog: float = 0.0
	if is_night:
		dusk_fog = 0.90 if _blackout_active else 0.78
	elif GameData.time_of_day >= 17.0:
		dusk_fog = lerpf(0.0, 0.45, clampf((GameData.time_of_day - 17.0) / 2.0, 0.0, 1.0))
	if _blackout_active and dusk_fog < 0.94:
		dusk_fog = maxf(dusk_fog, 0.92)
	if _lightning_flash_timer > 0.0:
		dusk_fog = 0.12
	var xform: Transform2D = get_viewport().get_canvas_transform()
	if not GameData.is_run_active or dusk_fog <= 0.005:
		if is_instance_valid(_fog_overlay):
			_fog_overlay.visible = false
		if is_instance_valid(_fog_viewport):
			_fog_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		if GameData.is_run_active:
			_update_entity_visibility(delta, xform, is_night)
		return
	if is_instance_valid(_fog_overlay):
		_fog_overlay.visible = true
	_fog_update_timer -= delta
	if _fog_update_timer <= 0.0:
		_fog_update_timer = 0.066 if _is_low_fx_mode() else 0.033
		var player_screen: Vector2 = xform * (player.global_position + Vector2(0.0, -14.0))
		var vision_mult: float = float(GameData.run_bonuses.get("vision_range_mult", 1.0))
		var panic: float = clampf(float(player.get("panic_level")), 0.0, 1.0)
		var cone_range: float = (SIGHT_CONE_RANGE_NIGHT if is_night else SIGHT_CONE_RANGE_DAY) * vision_mult * lerpf(1.0, 0.82, panic)
		_fog_material.set_shader_parameter("viewport_size", get_viewport_rect().size)
		_fog_material.set_shader_parameter("player_screen", player_screen)
		_fog_material.set_shader_parameter("flashlight_direction", player.get_aim_direction())
		_fog_material.set_shader_parameter("fog_max_alpha", dusk_fog)
		_fog_material.set_shader_parameter("cone_range", cone_range)
		_fog_material.set_shader_parameter("cone_cos_inner", lerpf(0.89, 0.945, panic))
		_fog_material.set_shader_parameter("cone_cos_outer", lerpf(0.73, 0.84, panic))
		_fog_material.set_shader_parameter("aura_outer", lerpf(228.0, 168.0, panic))
		var vp_rect: Rect2 = Rect2(Vector2.ZERO, get_viewport_rect().size).grow(180.0)
		var barrel_screens: PackedVector2Array = PackedVector2Array()
		var barrel_idx: int = 0
		for barrel in _cached_burning_barrels:
			if is_instance_valid(barrel) and barrel_idx < 8:
				var b_screen: Vector2 = xform * (barrel as Node2D).global_position
				if vp_rect.has_point(b_screen):
					barrel_screens.append(b_screen)
					barrel_idx += 1
		for h in _houses:
			if is_instance_valid(h) and barrel_idx < 8 and h.has_method("is_generator_powered") and h.is_generator_powered():
				var g_screen: Vector2 = xform * h.get_generator_world_pos()
				if vp_rect.has_point(g_screen):
					barrel_screens.append(g_screen)
					barrel_idx += 1
		if is_instance_valid(_chopper_node) and barrel_idx < 8:
			var c_screen: Vector2 = xform * _chopper_node.global_position
			if vp_rect.has_point(c_screen):
				barrel_screens.append(c_screen)
				barrel_idx += 1
		_fog_material.set_shader_parameter("barrel_count", barrel_idx)
		while barrel_screens.size() < 8:
			barrel_screens.append(Vector2(-9999.0, -9999.0))
		_fog_material.set_shader_parameter("barrel_screens", barrel_screens)
		var h_rects: Array[Vector4] = []
		for hd in _house_defs:
			if h_rects.size() >= 6:
				break
			var h_pos: Vector2 = hd["pos"]
			var h_half: Vector2 = hd["size"] * 0.5
			var tl: Vector2 = xform * (h_pos - h_half - Vector2(8.0, 8.0))
			var br: Vector2 = xform * (h_pos + h_half + Vector2(8.0, 18.0))
			h_rects.append(Vector4(tl.x, tl.y, br.x, br.y))
		_fog_material.set_shader_parameter("house_count", h_rects.size())
		while h_rects.size() < 6:
			h_rects.append(Vector4(-9999.0, -9999.0, -9999.0, -9999.0))
		_fog_material.set_shader_parameter("house_rects", h_rects)
		if is_instance_valid(_fog_viewport):
			_fog_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_update_entity_visibility(delta, xform, is_night)

func _update_entity_visibility(delta: float, xform: Transform2D, is_night: bool) -> void:
	_visibility_update_timer -= delta
	if _visibility_update_timer > 0.0:
		return
	_visibility_update_timer = 0.14
	var vis_rect: Rect2 = Rect2(Vector2.ZERO, get_viewport_rect().size).grow(48.0)
	for group in ["pickups", "searchable_containers", "crates", "burning_barrels"]:
		for entity in get_tree().get_nodes_in_group(group):
			if is_instance_valid(entity):
				var entity_2d: Node2D = entity as Node2D
				var screen_position: Vector2 = xform * entity_2d.global_position
				var on_screen: bool = vis_rect.has_point(screen_position)
				if group == "burning_barrels":
					entity_2d.visible = on_screen and (not is_night or is_world_point_visible_to_player(entity_2d.global_position))
				else:
					entity_2d.visible = on_screen and is_world_point_visible_to_player(entity_2d.global_position)

func _update_rescue_hud(delta: float) -> void:
	_rescue_hud_timer -= delta
	if _rescue_hud_timer > 0.0:
		return
	_rescue_hud_timer = 0.35
	var nearest_name := ""
	var nearest_accent: Color = UITheme.AMBER
	var nearest_distance := INF
	for survivor in get_tree().get_nodes_in_group("survivors"):
		if not is_instance_valid(survivor) or not survivor.is_active_rescue():
			continue
		var distance: float = player.global_position.distance_to(survivor.get_marker_position())
		if distance >= nearest_distance:
			continue
		nearest_distance = distance
		var display_names := {
			"vance": ["DR. VANCE", "BS. VANCE"],
			"ash": ["ASH", "ASH"],
			"kuro": ["KURO", "KURO"]
		}
		var localized: Array = display_names.get(survivor.survivor_id, ["SURVIVOR", "NGƯỜI SỐNG SÓT"])
		nearest_name = GameData.t(str(localized[0]), str(localized[1]))
		nearest_accent = UITheme.GREEN if str(survivor.get("state")) == SurvivorRescue.STATE_FOLLOWING else survivor.get_role_color()
	hud.update_rescue_objective(nearest_name, nearest_accent)

func _process_airdrop_timer(delta: float) -> void:
	airdrop_timer -= delta
	if airdrop_timer <= 0.0:
		airdrop_timer = 13.0
		_spawn_supply_airdrop()

func _get_live_zombie_count() -> int:
	var count := 0
	for zombie in get_tree().get_nodes_in_group("zombies"):
		if is_instance_valid(zombie) and not zombie.get("is_dead"):
			count += 1
	return count

func get_total_remaining_zombie_count() -> int:
	return _get_live_zombie_count() + _zombie_spawn_queue.size()

func _update_zombie_spatial_index(delta: float) -> void:
	_zombie_spatial_timer -= delta
	if _zombie_spatial_timer > 0.0:
		return
	_zombie_spatial_timer = 0.1
	_zombie_spatial_cells.clear()
	for zombie in get_tree().get_nodes_in_group("zombies"):
		if not is_instance_valid(zombie) or zombie.get("is_dead"):
			continue
		var cell := Vector2i(
			floori(zombie.global_position.x / ZOMBIE_SPATIAL_CELL_SIZE),
			floori(zombie.global_position.y / ZOMBIE_SPATIAL_CELL_SIZE)
		)
		if not _zombie_spatial_cells.has(cell):
			_zombie_spatial_cells[cell] = []
		_zombie_spatial_cells[cell].append(zombie)

func get_zombie_separation(position: Vector2, source: Node2D) -> Vector2:
	var cell := Vector2i(
		floori(position.x / ZOMBIE_SPATIAL_CELL_SIZE),
		floori(position.y / ZOMBIE_SPATIAL_CELL_SIZE)
	)
	var separation := Vector2.ZERO
	for x in range(-1, 2):
		for y in range(-1, 2):
			for other in _zombie_spatial_cells.get(cell + Vector2i(x, y), []):
				if other == source or not is_instance_valid(other) or other.get("is_dead"):
					continue
				var offset: Vector2 = position - other.global_position
				var distance_squared := offset.length_squared()
				if distance_squared > 0.0 and distance_squared < 38.0 * 38.0:
					var distance := sqrt(distance_squared)
					separation += offset / distance * (1.0 - distance / 38.0)
	return separation

func _on_stomp_killed() -> void:
	if GameData.has_method("record_stomp_kill"):
		GameData.call("record_stomp_kill")

func _on_zombie_killed() -> void:
	_kill_streak += 1
	var has_momentum: bool = GameData.has_perk("momentum_rush")
	_kill_streak_timer = 3.2 if has_momentum else 2.2
	if GameData.has_method("record_kill_streak"):
		GameData.call("record_kill_streak", _kill_streak)
	elif _kill_streak > GameData.best_kill_streak:
		GameData.best_kill_streak = _kill_streak
	GameData.check_field_medals()
	if GameData.has_method("report_bounty_event"):
		GameData.call("report_bounty_event", "streak", _kill_streak, true)
	var streak_title := ""
	var bonus_scrap := 0
	if _kill_streak == 3:
		streak_title = GameData.t("TRIPLE KILL", "HẠ BA LIÊN TIẾP")
		bonus_scrap = 5
	elif _kill_streak == 5:
		streak_title = GameData.t("MASSACRE x5", "TÀN SÁT x5")
		bonus_scrap = 8
	elif _kill_streak == 8:
		streak_title = GameData.t("CARNAGE x8", "CUỒNG SÁT x8")
		bonus_scrap = 12
	elif _kill_streak >= 12 and (_kill_streak - 12) % 4 == 0:
		streak_title = GameData.t("OUTBREAK BREAKER x%d", "PHÁ VÂY x%d") % _kill_streak
		bonus_scrap = 15
	if not streak_title.is_empty():
		GameData.add_gold(bonus_scrap)
		if is_instance_valid(hud) and hud.has_method("show_streak_callout"):
			hud.show_streak_callout(streak_title, bonus_scrap)
	if has_momentum and (_kill_streak == 5 or _kill_streak == 8 or (_kill_streak >= 12 and (_kill_streak - 12) % 4 == 0)) and is_instance_valid(player):
		if player.has_method("restore_stamina"):
			player.call("restore_stamina", 15.0)
		if player.has_method("refill_active_magazine"):
			player.call("refill_active_magazine", 0.25)
		FloatingText.spawn(player.global_position + Vector2(0.0, -46.0), GameData.t("MOMENTUM! +15 STAM +MAG", "XUNG NHỊP! +15 TL +ĐẠN"), Color("#38BDF8"), 13)
	var max_active: int = _get_max_active_zombies()
	while not _zombie_spawn_queue.is_empty() and _get_live_zombie_count() < max_active:
		var next_spawn: Dictionary = _zombie_spawn_queue.pop_front()
		_spawn_zombie(str(next_spawn["kind"]), float(next_spawn["distance"]), true)

func _complete_night() -> void:
	hud.update_boss_bar(false, 0.0, 1.0)
	SoundFX.stop_boss_bgm()
	var survived_cond_var: Variant = GameData.get("active_night_condition")
	var survived_cond: String = str(survived_cond_var) if survived_cond_var != null else "clear_storm"
	if survived_cond != "clear_storm" and not survived_cond.is_empty() and GameData.has_method("record_storm_survived"):
		GameData.call("record_storm_survived")
	if GameData.endless_mode:
		var next_endless_wave: int = GameData.current_wave + 1
		GameData.current_wave = next_endless_wave
		GameData.check_field_medals()
		if is_instance_valid(player) and player.has_method("reset_wave_passives"):
			player.call("reset_wave_passives")
		if not _qa_visual_mode:
			_deliver_specialist_wave_support()
		if GameData.has_method("roll_wave_bounty"):
			GameData.call("roll_wave_bounty", GameData.current_wave)
		_begin_horde_phase()
		if not _qa_visual_mode and GameData.has_method("roll_night_condition"):
			var endless_cond: String = str(GameData.call("roll_night_condition", GameData.current_wave))
			_announce_night_condition(endless_cond)
		phase_time_left = clampf(42.0 + float(next_endless_wave - 11) * 1.5, 42.0, 60.0)
		wave_time_left = phase_time_left
		boss_spawned_for_wave = 0
		hud.update_phase("horde", next_endless_wave, phase_time_left)
		FloatingText.spawn(player.global_position + Vector2(0, -58), GameData.t("ENDLESS — WAVE %d", "VÔ TẬN — ĐỢT %d") % next_endless_wave, UITheme.CRIMSON, 20)
		if GameData.has_method("award_endless_milestone"):
			var milestone_bonus: int = int(GameData.call("award_endless_milestone", next_endless_wave))
			if milestone_bonus > 0:
				if is_instance_valid(hud) and hud.has_method("show_event_banner"):
					hud.show_event_banner(
						GameData.t(
							"ENDLESS MILESTONE W%d — +%d META SCRAP" % [next_endless_wave, milestone_bonus],
							"MỐC VÔ TẬN ĐỢT %d — +%d PHẾ TRẠI" % [next_endless_wave, milestone_bonus]
						),
						UITheme.AMBER,
						4.2
					)
				_spawn_endless_milestone_elites()
		return
	if GameData.current_wave >= GameData.MAX_WAVES:
		_start_extraction_lz()
		return
	var survived_wave := GameData.current_wave
	var next_wave := survived_wave + 1
	GameData.time_of_day = 6.5
	var should_trigger_dawn := GameData.day_count < next_wave
	if should_trigger_dawn:
		GameData.day_count = next_wave
	_begin_wave(next_wave, true, survived_wave)
	if should_trigger_dawn:
		var report := GameData.consume_dawn_rations()
		if DisplayServer.get_name() != "headless" and is_instance_valid(dawn_modal) and not dawn_modal.visible:
			dawn_modal.open_dilemma(report)

func _start_extraction_lz() -> void:
	_extraction_active = true
	_extraction_timer = 8.0
	spawn_timer = 0.4
	_lz_node = Node2D.new()
	_lz_node.global_position = Vector2(0, 60)
	_lz_node.z_index = -2
	var poly := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(28):
		pts.append(Vector2.from_angle((TAU / 28.0) * float(i)) * 96.0)
	poly.polygon = pts
	poly.color = Color(0.13, 0.77, 0.37, 0.32)
	_lz_node.add_child(poly)
	var lz_lbl := Label.new()
	lz_lbl.text = "EXTRACTION LZ"
	lz_lbl.position = Vector2(-70, -14)
	lz_lbl.custom_minimum_size = Vector2(140, 28)
	lz_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lz_lbl.add_theme_color_override("font_color", UITheme.GREEN)
	_lz_node.add_child(lz_lbl)
	world_layer.add_child(_lz_node)
	_spawn_extraction_chopper()
	SoundFX.play("boss_alarm", 0.0, -2.0)
	SoundFX.play_radio_voice("radio_vanguard_extract")
	SoundFX.set_chopper_audio(true, 0.25)
	FloatingText.spawn(player.global_position + Vector2(0, -56), GameData.t("CHOPPER INBOUND — REACH LZ!", "TRỰC THĂNG TỚI — CHẠY RA LZ!"), UITheme.GREEN, 20)

func _spawn_extraction_chopper() -> void:
	_clear_extraction_chopper()
	if not is_instance_valid(_lz_node):
		return
	_chopper_wash_t = 0.0
	_chopper_node = Node2D.new()
	_chopper_node.name = "ExtractionChopper"
	_chopper_node.global_position = _lz_node.global_position + Vector2(340.0, -240.0)
	_chopper_node.z_index = 26

	_chopper_shadow = UITheme.make_ground_shadow(Vector2(76.0, 34.0), 92.0, 0.28)
	_chopper_shadow.z_index = -2
	_chopper_node.add_child(_chopper_shadow)

	var hull_path := "res://assets/textures/env/extraction_chopper_hull.png"
	if ResourceLoader.exists(hull_path):
		var hull_sp := Sprite2D.new()
		hull_sp.name = "ChopperHull"
		hull_sp.texture = UITheme.load_lit_texture(hull_path)
		hull_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		hull_sp.z_index = 1
		_chopper_node.add_child(hull_sp)
	else:
		var fb := ColorRect.new()
		fb.position = Vector2(-60, -24)
		fb.size = Vector2(120, 48)
		fb.color = Color("#344A40")
		_chopper_node.add_child(fb)

	var rotor_path := "res://assets/textures/env/extraction_chopper_rotor.png"
	if ResourceLoader.exists(rotor_path):
		_chopper_rotor = Sprite2D.new()
		_chopper_rotor.name = "ChopperRotor"
		_chopper_rotor.texture = UITheme.load_lit_texture(rotor_path)
		_chopper_rotor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_chopper_rotor.position = Vector2(-10.0, -14.0)
		_chopper_rotor.z_index = 2
		_chopper_node.add_child(_chopper_rotor)

	var spotlight := PointLight2D.new()
	spotlight.name = "ChopperSearchlight"
	spotlight.texture = UITheme.radial_light_texture()
	spotlight.color = Color("#FEF08A")
	spotlight.energy = 0.92
	spotlight.height = 120.0
	spotlight.texture_scale = 2.6
	spotlight.position = Vector2(-56.0, 14.0)
	_chopper_node.add_child(spotlight)

	world_layer.add_child(_chopper_node)

func _update_extraction_chopper(delta: float) -> void:
	if not is_instance_valid(_chopper_node) or not is_instance_valid(_lz_node):
		return
	var progress := clampf(1.0 - (_extraction_timer / 8.0), 0.0, 1.0)
	var ease_t := 1.0 - pow(1.0 - progress, 2.2)
	var start_pos := _lz_node.global_position + Vector2(340.0, -240.0)
	var land_pos := _lz_node.global_position + Vector2(10.0, -22.0)
	var hover_bob := sin(float(Time.get_ticks_msec()) * 0.006) * lerpf(5.0, 1.2, ease_t)
	_chopper_node.global_position = start_pos.lerp(land_pos, ease_t) + Vector2(0.0, hover_bob)
	var alt_scale := lerpf(1.26, 1.0, ease_t)
	_chopper_node.scale = Vector2(alt_scale, alt_scale)
	if is_instance_valid(_chopper_shadow):
		_chopper_shadow.position = Vector2(0.0, lerpf(92.0, 26.0, ease_t))
		var sh_s := lerpf(0.72, 1.08, ease_t)
		_chopper_shadow.scale = Vector2(sh_s, sh_s)
		_chopper_shadow.color.a = lerpf(0.22, 0.48, ease_t)
	if is_instance_valid(_chopper_rotor):
		_chopper_rotor.rotation += delta * 24.0
	SoundFX.set_chopper_audio(true, lerpf(0.25, 1.0, ease_t))
	_chopper_wash_t -= delta
	if _chopper_wash_t <= 0.0 and progress >= 0.25:
		_chopper_wash_t = 0.42
		var wash := Polygon2D.new()
		var wpts := PackedVector2Array()
		for i in range(20):
			var a := TAU * float(i) / 20.0
			wpts.append(Vector2(cos(a) * 38.0, sin(a) * 20.0))
		wash.polygon = wpts
		wash.color = Color(0.86, 0.92, 0.98, 0.24)
		wash.global_position = _lz_node.global_position
		wash.scale = Vector2(0.45, 0.45)
		wash.z_index = -1
		world_layer.add_child(wash)
		var tw := wash.create_tween()
		tw.tween_property(wash, "scale", Vector2(2.6, 2.6), 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(wash, "modulate:a", 0.0, 0.48)
		tw.tween_callback(wash.queue_free)
		if progress >= 0.6:
			add_screen_shake(0.8)

func _clear_extraction_chopper() -> void:
	if is_instance_valid(_chopper_node):
		_chopper_node.queue_free()
	_chopper_node = null
	_chopper_rotor = null
	_chopper_shadow = null
	SoundFX.set_chopper_audio(false, 0.0)

func _transition_to_sector4() -> void:
	if GameData.story_sector4_entered:
		return
	GameData.selected_sector = "sector4"
	GameData.story_sector4_entered = true
	GameData.story_quest_stage = 4
	GameData.run_bonuses["scrap_mult"] = float(GameData.run_bonuses.get("scrap_mult", 1.0)) + 0.15
	GameData.add_gold(50)
	_set_sector4_active(true)
	for z in get_tree().get_nodes_in_group("zombies"):
		if is_instance_valid(z):
			z.queue_free()
	var zone_name := GameData.get_escalation_zone_name()
	var boss_name := GameData.get_final_boss_name()
	if is_instance_valid(player):
		player.global_position = Vector2(0, 220)
		player.heal(30.0)
		FloatingText.spawn(player.global_position + Vector2(0, -64), GameData.t("ENTERED %s (+50 SCRAP)" % zone_name.to_upper(), "ĐÃ TỚI %s (+50 PHẾ LIỆU)" % zone_name.to_upper()), UITheme.CYAN, 20)
	if is_instance_valid(hud):
		hud.update_radio_objective()
		if hud.has_method("show_radio_dispatch"):
			hud.show_radio_dispatch(
				"VANGUARD-01",
				GameData.t("%s reached! Hold the yard and destroy the %s to extract!" % [zone_name, boss_name], "Đã tới %s! Trụ vững và tiêu diệt %s để rút quân!" % [zone_name, boss_name]),
				UITheme.CYAN
			)
	SoundFX.play("shop_buy", 0.0, -2.0)

func _get_live_boss() -> Zombie:
	for z in get_tree().get_nodes_in_group("zombies"):
		if is_instance_valid(z) and z.get("is_boss") and not z.get("is_dead"):
			return z as Zombie
	return null

func _sync_boss_and_nav_hud() -> void:
	var live_boss := _get_live_boss()
	if is_instance_valid(live_boss):
		hud.update_boss_bar(true, live_boss.hp, live_boss.max_hp, str(live_boss.get("kind")))
	else:
		if hud.boss_panel and hud.boss_panel.visible:
			hud.update_boss_bar(false, 0.0, 1.0)
			SoundFX.stop_boss_bgm()
			if GameData.current_wave == 1 and boss_spawned_for_wave == 1 and not GameData.story_alpha_slain:
				GameData.story_alpha_slain = true
				GameData.story_quest_stage = maxi(GameData.story_quest_stage, 3)
				hud.update_radio_objective()
				if hud.has_method("show_radio_dispatch"):
					SoundFX.play_radio_voice("radio_vanguard_gate")
					var zone_name := GameData.get_escalation_zone_name()
					hud.show_radio_dispatch("VANGUARD-01", GameData.t("Alpha Brute down! North Gate to %s is now OPEN!" % zone_name, "Đã hạ Trùm Alpha! Cổng Bắc tới %s đã MỞ!" % zone_name), UITheme.GREEN)
			if phase == "horde" and GameData.current_wave >= GameData.MAX_WAVES and boss_spawned_for_wave == GameData.current_wave:
				phase_time_left = 0.0
				wave_time_left = 0.0

	var markers: Array[Dictionary] = []
	var vp_half := get_viewport_rect().size * 0.5
	var primary_added := false
	if is_instance_valid(_transit_gate_node) and is_instance_valid(player):
		var gate_open: bool = (GameData.story_quest_stage >= 3 and not GameData.story_sector4_entered)
		_transit_gate_node.visible = (not GameData.story_sector4_entered)
		if is_instance_valid(_transit_gate_beacon):
			_transit_gate_beacon.color = Color(0.13, 0.77, 0.37, 0.38) if gate_open else Color(0.92, 0.25, 0.25, 0.18)
		var g_lbl := _transit_gate_node.get_node_or_null("GateLbl") as Label
		var gate_short := GameData.get_north_gate_short_label()
		if is_instance_valid(g_lbl):
			g_lbl.text = GameData.t("%s — ENTER" % gate_short, "%s — ĐI VÀO" % gate_short) if gate_open else GameData.t("%s (LOCKED)" % gate_short, "%s (ĐÃ KHÓA)" % gate_short)
			g_lbl.add_theme_color_override("font_color", UITheme.GREEN if gate_open else UITheme.AMBER)
		if gate_open:
			if player.global_position.distance_to(_transit_gate_node.global_position) <= 76.0:
				_transition_to_sector4()
			else:
				var gd: Vector2 = _transit_gate_node.global_position - cam.global_position
				if absf(gd.x) > vp_half.x * 0.85 or absf(gd.y) > vp_half.y * 0.85:
					markers.append({
						"dir": gd.normalized(),
						"color": UITheme.GREEN,
						"label": gate_short,
						"kind": "lz",
						"dist_m": int(round(gd.length() / 24.0))
					})
					primary_added = true
	if is_instance_valid(_lz_node):
		var ld: Vector2 = _lz_node.global_position - cam.global_position
		if absf(ld.x) > vp_half.x * 0.9 or absf(ld.y) > vp_half.y * 0.9:
			markers.append({"dir": ld.normalized(), "color": UITheme.GREEN, "label": "EXTRACT", "dist_m": int(round(ld.length() / 24.0))})
			primary_added = true
	if not primary_added:
		for a in get_tree().get_nodes_in_group("airdrops"):
			if is_instance_valid(a) and not a.get("is_broken") and is_world_point_visible_to_player(a.global_position):
				var d: Vector2 = a.global_position - cam.global_position
				if absf(d.x) > vp_half.x * 0.9 or absf(d.y) > vp_half.y * 0.9:
					markers.append({"dir": d.normalized(), "color": UITheme.GREEN, "label": "DROP", "dist_m": int(round(d.length() / 24.0))})
					primary_added = true
					break
	if not primary_added:
		var nearest_house: Node2D = null
		var best_hd := 1e9
		for h in get_tree().get_nodes_in_group("houses"):
			if is_instance_valid(h):
				var dist := player.global_position.distance_to(h.global_position)
				if dist < best_hd:
					best_hd = dist
					nearest_house = h
		if is_instance_valid(nearest_house):
			var hd: Vector2 = nearest_house.global_position - cam.global_position
			if absf(hd.x) > vp_half.x * 0.9 or absf(hd.y) > vp_half.y * 0.9:
				markers.append({"dir": hd.normalized(), "color": UITheme.CYAN, "label": str(nearest_house.get("house_label")), "dist_m": int(round(hd.length() / 24.0))})
	var nearest_survivor: Node = null
	var nearest_sd := 1e9
	for survivor in get_tree().get_nodes_in_group("survivors"):
		if is_instance_valid(survivor) and survivor.is_active_rescue():
			var sd: Vector2 = survivor.get_marker_position() - cam.global_position
			if absf(sd.x) > vp_half.x * 0.9 or absf(sd.y) > vp_half.y * 0.9:
				var d_len := sd.length()
				if d_len < nearest_sd:
					nearest_sd = d_len
					nearest_survivor = survivor
	if is_instance_valid(nearest_survivor):
		var sd: Vector2 = nearest_survivor.get_marker_position() - cam.global_position
		var role_color: Color = UITheme.GREEN if nearest_survivor.get("state") == SurvivorRescue.STATE_FOLLOWING else (nearest_survivor.get_role_color() if nearest_survivor.has_method("get_role_color") else UITheme.AMBER)
		markers.append({
			"dir": sd.normalized(),
			"color": role_color,
			"label": nearest_survivor.get_marker_label(),
			"kind": "rescue",
			"dist_m": int(round(sd.length() / 24.0))
		})
	hud.update_nav_markers(markers)
	if is_instance_valid(player) and hud.has_method("update_minimap"):
		var mm_houses: Array[Dictionary] = []
		for h in _houses:
			if is_instance_valid(h):
				mm_houses.append({
					"pos": h.global_position,
					"size": h.house_size,
					"is_safehouse": h.is_safehouse(),
					"accent": h.accent_color
				})
		var mm_survivors: Array[Dictionary] = []
		for s in get_tree().get_nodes_in_group("survivors"):
			if is_instance_valid(s) and s.is_active_rescue():
				var s_role_col: Color = s.get_role_color() if s.has_method("get_role_color") else UITheme.AMBER
				mm_survivors.append({
					"pos": s.global_position,
					"following": str(s.get("state")) == SurvivorRescue.STATE_FOLLOWING,
					"color": s_role_col
				})
		var mm_airdrops: Array[Vector2] = []
		for a in get_tree().get_nodes_in_group("airdrops"):
			if is_instance_valid(a) and not a.get("is_broken"):
				mm_airdrops.append((a as Node2D).global_position)
		var mm_elites: Array[Dictionary] = []
		for z_node in get_tree().get_nodes_in_group("zombies"):
			if is_instance_valid(z_node) and not bool(z_node.get("is_dead")) and bool(z_node.get("is_elite")):
				var z2d: Node2D = z_node as Node2D
				if is_instance_valid(z2d):
					var e_col: Color = z_node.get_elite_affix_color() if z_node.has_method("get_elite_affix_color") else UITheme.AMBER
					mm_elites.append({"pos": z2d.global_position, "color": e_col})
		var gate_visible := is_instance_valid(_transit_gate_node) and _transit_gate_node.visible
		var gate_open_flag := gate_visible and GameData.story_quest_stage >= 3 and not GameData.story_sector4_entered
		hud.update_minimap({
			"player_pos": player.global_position,
			"aim_dir": player.get_aim_direction(),
			"houses": mm_houses,
			"lz_pos": Vector2.ZERO,
			"lz_active": is_instance_valid(_lz_node),
			"gate_pos": _transit_gate_node.global_position if is_instance_valid(_transit_gate_node) else Vector2(0.0, -760.0),
			"gate_visible": gate_visible,
			"gate_open": gate_open_flag,
			"survivors": mm_survivors,
			"airdrops": mm_airdrops,
			"elites": mm_elites,
			"sludge_spots": _sector12_sludge_spots if GameData.selected_district == "quarantine_lab" else [],
			"frost_spots": _sector12_frost_spots if GameData.selected_district == "quarantine_lab" else [],
			"boss_pos": live_boss.global_position if is_instance_valid(live_boss) else Vector2.INF,
			"district_tag": "SEC-12" if GameData.selected_district == "quarantine_lab" else ("SEC-9" if GameData.selected_district == "industrial_yard" else ("SEC-4" if GameData.story_sector4_entered else "SEC-7"))
		})

func _spawn_supply_airdrop() -> void:
	if not is_instance_valid(player):
		return
	var is_night_flare := GameData.current_wave >= 3 and phase == "horde"
	var drop_pos := player.global_position + Vector2.from_angle(randf() * TAU) * randf_range(240.0, 380.0)
	for _attempt in range(16):
		var candidate := player.global_position + Vector2.from_angle(randf() * TAU) * randf_range(240.0, 420.0)
		if not _inside_any_house(candidate, 36.0):
			drop_pos = candidate
			break
	var flare := Polygon2D.new()
	flare.polygon = PackedVector2Array([
		Vector2(-24, 0), Vector2(-17, -17), Vector2(0, -24), Vector2(17, -17),
		Vector2(24, 0), Vector2(17, 17), Vector2(0, 24), Vector2(-17, 17)
	])
	flare.color = Color(0.98, 0.25, 0.35, 0.65) if is_night_flare else Color(0.13, 0.77, 0.37, 0.45)
	flare.global_position = drop_pos
	flare.z_index = -2
	world_layer.add_child(flare)
	FloatingText.spawn(
		drop_pos + Vector2(0, -24),
		GameData.t("FLARE CRATE!", "THÙNG PHÁO SÁNG!") if is_night_flare else GameData.t("SUPPLY DROP!", "TIẾP TẾ RƠI!"),
		UITheme.CRIMSON if is_night_flare else UITheme.GREEN,
		18
	)
	if is_night_flare and is_instance_valid(hud) and hud.has_method("show_event_banner"):
		hud.show_event_banner(
			GameData.t("🔥 EMERGENCY FLARE DROP — HIGH RISK LOOT", "🔥 THÙNG PHÁO SÁNG KHẨN CẤP — RỦI RO CAO"),
			UITheme.CRIMSON,
			3.8
		)

	var tw := flare.create_tween()
	tw.tween_property(flare, "scale", Vector2(1.4, 1.4), 0.35)
	tw.tween_property(flare, "scale", Vector2(0.8, 0.8), 0.35)
	tw.tween_callback(func():
		if is_instance_valid(flare):
			flare.queue_free()
		var c: DestructibleCrate = CRATE_SCENE.instantiate()
		c.is_barrel = false
		c.is_airdrop = true
		c.is_flare_airdrop = is_night_flare
		c.global_position = drop_pos
		world_layer.add_child(c)
		if is_night_flare:
			emit_noise(drop_pos, 520.0, 4)
		add_screen_shake(4.0)
	)

func _spawn_house_sleepers() -> Array[Zombie]:
	var spawned: Array[Zombie] = []
	if GameData.current_wave < 2:
		return spawned
	var candidates: Array[HouseBuilding] = []
	for h in _houses:
		if is_instance_valid(h) and not h.is_safehouse():
			candidates.append(h)
	if candidates.is_empty():
		return spawned
	var chosen: HouseBuilding = candidates[randi() % candidates.size()]
	var interior: Rect2 = chosen.get_interior_rect().grow(-40.0)
	var count: int = 1 if GameData.current_wave == 2 else randi_range(1, 2)
	for _i in range(count):
		var z: Zombie = ZOMBIE_SCENE.instantiate() as Zombie
		var pos := Vector2(
			randf_range(interior.position.x, interior.end.x),
			randf_range(interior.position.y, interior.end.y)
		)
		var kind := "runner" if (GameData.current_wave >= 3 and randf() < 0.35) else "walker"
		z.global_position = pos
		world_layer.add_child(z)
		z.setup(kind, GameData.current_wave, GameData.danger_level)
		z.set_dormant_sleeper(chosen)
		spawned.append(z)
	return spawned

func _get_max_active_zombies() -> int:
	var base_cap: int = 44 if GameData.selected_district == "industrial_yard" else (40 if GameData.selected_district == "quarantine_lab" else 38)
	if not GameData.is_daily_outbreak and GameData.has_mutator("horde_surge"):
		base_cap += 8
	return base_cap

func _spawn_zombie(forced_kind: String = "", forced_dist: float = -1.0, from_queue: bool = false) -> void:
	var kind: String = forced_kind
	if kind == "":
		var r: float = randf()
		var industrial: bool = GameData.selected_district == "industrial_yard"
		var is_lab: bool = GameData.selected_district == "quarantine_lab"
		var endless_breacher: float = 0.10 if GameData.endless_mode else 0.0
		var endless_screamer: float = 0.10 if GameData.endless_mode else 0.0
		if GameData.current_wave >= 4 and r < ((0.22 if industrial else (0.08 if is_lab else 0.10)) + endless_breacher):
			kind = "breacher"
		elif GameData.current_wave >= 3 and r < ((0.38 if industrial else (0.20 if is_lab else 0.22)) + endless_screamer):
			kind = "screamer"
		elif GameData.current_wave >= 4 and r < (0.56 if industrial else (0.40 if is_lab else 0.40)):
			kind = "bloater"
		elif GameData.current_wave >= 3 and r < (0.64 if industrial else (0.64 if is_lab else 0.54)):
			kind = "spitter"
		elif GameData.current_wave >= 2 and r < (0.80 if industrial else (0.86 if is_lab else 0.74)):
			kind = "runner"
		else:
			kind = "walker"
		if kind == "walker" and GameData.current_wave >= 2 and (GameData.active_night_condition == "acid_rain" or (not GameData.is_daily_outbreak and GameData.has_mutator("caustic_front"))):
			if randf() < 0.12:
				kind = "spitter"

	var is_boss_kind: bool = kind in ["alpha", "boss", "juggernaut_boss", "cryo_boss"]
	if not is_boss_kind and _get_live_zombie_count() >= _get_max_active_zombies():
		if not from_queue:
			_zombie_spawn_queue.append({"kind": kind, "distance": forced_dist})
		return
	var z: Zombie = ZOMBIE_SCENE.instantiate() as Zombie
	var angle: float = randf() * TAU
	var dist: float = forced_dist if forced_dist > 0.0 else randf_range(440.0, 600.0)
	var raw_pos: Vector2 = player.global_position + Vector2.from_angle(angle) * dist
	z.global_position = _resolve_valid_spawn_pos(raw_pos, player.global_position, dist)
	world_layer.add_child(z)
	z.setup(kind, GameData.current_wave, GameData.danger_level)
	if not is_boss_kind and (GameData.current_wave >= 3 or GameData.endless_mode):
		var elite_chance: float = 0.16 if (GameData.current_wave >= 7 or GameData.endless_mode) else 0.10
		if not GameData.is_daily_outbreak and GameData.has_mutator("elite_horde"):
			elite_chance *= 2.0
		if randf() < elite_chance and z.has_method("apply_elite_variant"):
			z.apply_elite_variant()
	if (phase == "horde" or phase == "clear" or _extraction_active or is_boss_kind) and z.has_method("set_horde_sector_alert"):
		z.set_horde_sector_alert(player.global_position)

func _spawn_endless_milestone_elites() -> void:
	if not is_instance_valid(player) or not is_instance_valid(world_layer):
		return
	var affixes: Array[String] = ["cryo_shell", "volatile"]
	for i in range(affixes.size()):
		var z: Zombie = ZOMBIE_SCENE.instantiate() as Zombie
		var angle: float = randf() * TAU
		var dist: float = randf_range(400.0, 520.0)
		var raw_pos: Vector2 = player.global_position + Vector2.from_angle(angle) * dist
		z.global_position = _resolve_valid_spawn_pos(raw_pos, player.global_position, dist)
		world_layer.add_child(z)
		z.setup("runner" if i == 0 else "walker", GameData.current_wave, GameData.danger_level)
		if z.has_method("apply_elite_variant"):
			z.call("apply_elite_variant", affixes[i])
		if z.has_method("set_horde_sector_alert"):
			z.set_horde_sector_alert(player.global_position)

func _spawn_rescue_survivors() -> void:
	var existing_ids: Dictionary = {}
	for node in get_tree().get_nodes_in_group("survivors"):
		if is_instance_valid(node):
			existing_ids[str(node.get("survivor_id"))] = true
	var definitions: Array[Dictionary] = []
	var safehouse_pad := Vector2(-340.0, -260.0) + Vector2(-55.0, 24.0)
	match GameData.selected_district:
		"industrial_yard":
			definitions = [
				{"id": "vance", "name": "Dr. Vance", "building": Vector2(350.0, -260.0)},
				{"id": "ash", "name": "Ash", "building": Vector2(-350.0, 300.0)},
				{"id": "kuro", "name": "Kuro", "building": Vector2(360.0, 310.0)}
			]
			safehouse_pad = Vector2(-330.0, -250.0) + Vector2(-55.0, 24.0)
		"quarantine_lab":
			definitions = [
				{"id": "vance", "name": "Dr. Vance", "building": Vector2(360.0, -250.0)},
				{"id": "ash", "name": "Ash", "building": Vector2(-350.0, 300.0)},
				{"id": "kuro", "name": "Kuro", "building": Vector2(360.0, 300.0)}
			]
			safehouse_pad = Vector2(-340.0, -260.0) + Vector2(-55.0, 24.0)
		_:
			definitions = [
				{"id": "vance", "name": "Dr. Vance", "building": Vector2(380.0, -240.0)},
				{"id": "ash", "name": "Ash", "building": Vector2(0.0, -560.0)},
				{"id": "kuro", "name": "Kuro", "building": Vector2(390.0, 320.0)}
			]
	for definition in definitions:
		var sid := str(definition["id"])
		if sid in rescued_survivor_ids or bool(GameData.rescued_survivors.get(sid, false)) or existing_ids.has(sid):
			continue
		var building_pos: Vector2 = definition["building"]
		var survivor := SurvivorRescue.new()
		survivor.setup(
			sid,
			str(definition["name"]),
			"",
			building_pos + Vector2(24, 6),
			safehouse_pad
		)
		world_layer.add_child(survivor)
		existing_ids[sid] = true

func add_screen_shake(amount: float) -> void:
	if not GameData.screen_shake_enabled:
		return
	shake_strength = maxf(shake_strength, amount)

func add_camera_recoil(kick: Vector2) -> void:
	if not GameData.screen_shake_enabled:
		return
	cam_recoil += kick

func spawn_boss_slam_vfx(pos: Vector2, radius: float, ring_col: Color, is_cryo: bool = false) -> void:
	## Spawns multi-ring shockwave, debris/frost ember bursts, and a persistent blast crater on boss slam impact.
	if not is_instance_valid(props_layer):
		return
	if is_cryo:
		var back_ring: Line2D = Line2D.new()
		back_ring.name = "CryoSlamContrastRing"
		back_ring.width = 8.0
		back_ring.default_color = Color(0.02, 0.06, 0.12, 0.85)
		back_ring.closed = true
		for i in range(32):
			back_ring.add_point(Vector2.from_angle((TAU / 32.0) * float(i)) * (radius * 0.45))
		back_ring.global_position = pos
		back_ring.z_index = 3
		world_layer.add_child(back_ring)
		var btw: Tween = back_ring.create_tween()
		btw.tween_property(back_ring, "scale", Vector2(2.35, 2.35), 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		btw.parallel().tween_property(back_ring, "modulate:a", 0.0, 0.34)
		btw.tween_callback(back_ring.queue_free)
	var wave_ring: Line2D = Line2D.new()
	wave_ring.width = 5.2 if is_cryo else 4.0
	wave_ring.default_color = Color("#67E8F9", 0.98) if is_cryo else Color(ring_col.r, ring_col.g, ring_col.b, 0.92)
	wave_ring.closed = true
	for i in range(32):
		wave_ring.add_point(Vector2.from_angle((TAU / 32.0) * float(i)) * (radius * 0.45))
	wave_ring.global_position = pos
	wave_ring.z_index = 4
	world_layer.add_child(wave_ring)
	var wtw: Tween = wave_ring.create_tween()
	wtw.tween_property(wave_ring, "scale", Vector2(2.35, 2.35), 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	wtw.parallel().tween_property(wave_ring, "modulate:a", 0.0, 0.34)
	wtw.tween_callback(wave_ring.queue_free)

	if is_cryo:
		var inner_flash: Line2D = Line2D.new()
		inner_flash.width = 2.6
		inner_flash.default_color = Color("#E0F2FE", 0.95)
		inner_flash.closed = true
		for i in range(28):
			inner_flash.add_point(Vector2.from_angle((TAU / 28.0) * float(i)) * (radius * 0.28))
		inner_flash.global_position = pos
		inner_flash.z_index = 5
		world_layer.add_child(inner_flash)
		var itw: Tween = inner_flash.create_tween()
		itw.tween_property(inner_flash, "scale", Vector2(1.95, 1.95), 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		itw.parallel().tween_property(inner_flash, "modulate:a", 0.0, 0.26)
		itw.tween_callback(inner_flash.queue_free)

		# Jagged crystalline outer ring expanding with wave_ring
		var jagged_ring: Line2D = Line2D.new()
		jagged_ring.name = "CryoJaggedRing"
		jagged_ring.width = 2.4
		jagged_ring.default_color = Color("#E0F2FE", 0.95)
		jagged_ring.closed = true
		for ji in range(36):
			var spike_r: float = radius * (0.52 if ji % 2 == 0 else 0.42)
			jagged_ring.add_point(Vector2.from_angle((TAU / 36.0) * float(ji)) * spike_r)
		jagged_ring.global_position = pos
		jagged_ring.z_index = 5
		world_layer.add_child(jagged_ring)
		var jtw: Tween = jagged_ring.create_tween()
		jtw.tween_property(jagged_ring, "scale", Vector2(2.35, 2.35), 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		jtw.parallel().tween_property(jagged_ring, "modulate:a", 0.0, 0.34)
		jtw.tween_callback(jagged_ring.queue_free)

		# 8 radial ice-shard faceted wedges expanding & rotating outward
		var shard_burst: Node2D = Node2D.new()
		shard_burst.name = "CryoShardBurst"
		shard_burst.global_position = pos
		shard_burst.scale = Vector2(0.6, 0.6)
		shard_burst.z_index = 5
		var shard_inner: float = radius * 0.26
		var shard_outer: float = radius * 0.56
		for si in range(8):
			var ang: float = (TAU / 8.0) * float(si)
			var wedge: Polygon2D = Polygon2D.new()
			wedge.name = "CryoIceShard_%d" % si
			wedge.color = Color("#BAE6FD", 0.84) if si % 2 == 0 else Color("#38BDF8", 0.78)
			wedge.polygon = PackedVector2Array([
				Vector2.from_angle(ang - 0.11) * shard_inner,
				Vector2.from_angle(ang) * shard_outer,
				Vector2.from_angle(ang + 0.11) * shard_inner,
			])
			shard_burst.add_child(wedge)
		world_layer.add_child(shard_burst)
		var stw: Tween = shard_burst.create_tween()
		stw.tween_property(shard_burst, "scale", Vector2(2.35, 2.35), 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		stw.parallel().tween_property(shard_burst, "rotation", 0.18, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		stw.parallel().tween_property(shard_burst, "modulate:a", 0.0, 0.36)
		stw.tween_callback(shard_burst.queue_free)

		# Subtle rotating cryo frost decal pulse inside the expanding wave
		var frost_pulse_path: String = "res://assets/textures/env/decal_cryo_frost.png"
		if ResourceLoader.exists(frost_pulse_path):
			var frost_sp: Sprite2D = Sprite2D.new()
			frost_sp.name = "CryoFrostWaveDecal"
			frost_sp.texture = UITheme.load_lit_texture(frost_pulse_path)
			frost_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			frost_sp.global_position = pos
			frost_sp.scale = Vector2(1.05, 1.05)
			frost_sp.rotation = randf() * TAU
			frost_sp.modulate = Color(0.80, 0.96, 1.0, 0.55)
			frost_sp.z_index = 3
			world_layer.add_child(frost_sp)
			var ftw: Tween = frost_sp.create_tween()
			ftw.tween_property(frost_sp, "scale", Vector2(2.35, 2.35), 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			ftw.parallel().tween_property(frost_sp, "rotation", frost_sp.rotation + 0.42, 0.34)
			ftw.parallel().tween_property(frost_sp, "modulate:a", 0.0, 0.34)
			ftw.tween_callback(frost_sp.queue_free)

		if not _is_low_fx_mode():
			var frost_pulse: PointLight2D = PointLight2D.new()
			frost_pulse.name = "CryoSlamPulse"
			frost_pulse.texture = UITheme.radial_light_texture()
			frost_pulse.color = Color("#67E8F9")
			frost_pulse.energy = 0.85
			frost_pulse.height = 48.0
			frost_pulse.texture_scale = clampf((radius * 2.1) / 128.0, 1.8, 3.2)
			frost_pulse.blend_mode = Light2D.BLEND_MODE_ADD
			frost_pulse.global_position = pos
			world_layer.add_child(frost_pulse)
			var ptw: Tween = frost_pulse.create_tween()
			ptw.tween_property(frost_pulse, "energy", 0.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			ptw.tween_callback(frost_pulse.queue_free)

	spawn_impact_sparks(pos, Vector2.UP, Color("#7DD3FC") if is_cryo else Color("#FB923C"), 10)

	var crater: Node2D = Node2D.new()
	crater.global_position = pos
	crater.z_index = -5
	var rim: Polygon2D = Polygon2D.new()
	var cpts: PackedVector2Array = PackedVector2Array()
	var cr_r: float = minf(66.0, radius * 0.36)
	for ci in range(24):
		var jitter: float = 0.92 + 0.08 * sin(float(ci) * 1.7)
		cpts.append(Vector2.from_angle((TAU / 24.0) * float(ci)) * (cr_r * jitter))
	rim.polygon = cpts
	rim.color = Color(0.07, 0.24, 0.34, 0.56) if is_cryo else Color(0.10, 0.08, 0.08, 0.58)
	crater.add_child(rim)
	var inner: Polygon2D = Polygon2D.new()
	var ipts: PackedVector2Array = PackedVector2Array()
	for ci in range(20):
		ipts.append(Vector2.from_angle((TAU / 20.0) * float(ci)) * (cr_r * 0.62))
	inner.polygon = ipts
	inner.color = Color(0.24, 0.82, 0.96, 0.42) if is_cryo else Color(0.90, 0.34, 0.10, 0.28)
	crater.add_child(inner)
	var edge_ring: Line2D = Line2D.new()
	edge_ring.width = 2.6 if is_cryo else 2.0
	edge_ring.closed = true
	edge_ring.default_color = Color("#67E8F9", 0.92) if is_cryo else Color(0.98, 0.56, 0.22, 0.58)
	for pt in cpts:
		edge_ring.add_point(pt)
	crater.add_child(edge_ring)
	var decal_path := "res://assets/textures/env/decal_cryo_frost.png" if is_cryo else "res://assets/textures/env/asphalt_crack.png"
	if ResourceLoader.exists(decal_path):
		var decal_sp := Sprite2D.new()
		decal_sp.name = "CraterDecal"
		decal_sp.texture = UITheme.load_lit_texture(decal_path)
		decal_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		decal_sp.scale = Vector2(1.45, 1.45)
		decal_sp.rotation = randf() * TAU
		decal_sp.modulate = Color(0.88, 0.98, 1.0, 0.85) if is_cryo else Color(1.0, 0.82, 0.70, 0.78)
		crater.add_child(decal_sp)
	if is_cryo:
		var inner_rim: Line2D = Line2D.new()
		inner_rim.name = "CryoInnerRim"
		inner_rim.width = 1.6
		inner_rim.closed = true
		inner_rim.default_color = Color("#E0F2FE", 0.95)
		inner_rim.z_index = 1
		for pt in ipts:
			inner_rim.add_point(pt)
		crater.add_child(inner_rim)
	props_layer.add_child(crater)
	_boss_craters.append(crater)
	while _boss_craters.size() > 14:
		var old_c := _boss_craters.pop_front() as Node2D
		if is_instance_valid(old_c):
			old_c.queue_free()

func spawn_blood_decal(pos: Vector2, dir: Vector2) -> void:
	if not is_instance_valid(props_layer):
		return
	var decal := Polygon2D.new()
	var r := randf_range(5.5, 10.5)
	decal.polygon = PackedVector2Array([
		Vector2(-r, -r * 0.4), Vector2(0, -r * 0.7), Vector2(r * 1.1, -r * 0.2),
		Vector2(r * 0.8, r * 0.6), Vector2(-r * 0.5, r * 0.5)
	])
	decal.position = pos + dir * randf_range(2.0, 8.0)
	decal.rotation = randf_range(0.0, TAU)
	decal.color = Color(0.28, 0.03, 0.03, 0.66)
	decal.z_index = -4
	props_layer.add_child(decal)
	_blood_decals.append(decal)
	for drop_i in range(2):
		var drop := Polygon2D.new()
		var dr := randf_range(2.0, 3.6)
		drop.polygon = PackedVector2Array([Vector2(-dr, 0), Vector2(0, -dr), Vector2(dr, 0), Vector2(0, dr)])
		drop.position = decal.position + Vector2.from_angle(randf() * TAU) * randf_range(6.0, 14.0)
		drop.color = Color(0.36, 0.04, 0.04, 0.58)
		drop.z_index = -4
		props_layer.add_child(drop)
		_blood_decals.append(drop)
	while _blood_decals.size() > 75:
		var oldest := _blood_decals.pop_front() as Node2D
		if is_instance_valid(oldest):
			oldest.queue_free()

func spawn_wood_splinters(pos: Vector2, dir: Vector2, count: int = 5) -> void:
	if not is_instance_valid(props_layer):
		return
	var base_dir := dir.normalized() if dir.length_squared() > 0.001 else Vector2.DOWN
	var wood_palette := [Color("#B27B46"), Color("#8D5B32"), Color("#D49B64")]
	for i in range(count):
		var sp := ColorRect.new()
		sp.size = Vector2(randf_range(4.0, 7.5), randf_range(1.6, 2.6))
		sp.color = wood_palette[i % wood_palette.size()]
		sp.position = pos + Vector2(randf_range(-10.0, 10.0), randf_range(-6.0, 6.0))
		sp.rotation = base_dir.angle() + randf_range(-0.7, 0.7)
		sp.z_index = 5
		props_layer.add_child(sp)
		var vel := base_dir.rotated(randf_range(-0.95, 0.95)) * randf_range(18.0, 44.0)
		var tw := sp.create_tween()
		tw.tween_property(sp, "position", sp.position + vel, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(sp, "rotation", sp.rotation + randf_range(-2.2, 2.2), 0.24)
		tw.parallel().tween_property(sp, "modulate:a", 0.0, 0.28)
		tw.tween_callback(sp.queue_free)

func spawn_impact_sparks(pos: Vector2, dir: Vector2, col: Color = Color("#FFD166"), count: int = 4) -> void:
	if not is_instance_valid(props_layer):
		return
	var base_dir := (-dir).normalized() if dir.length_squared() > 0.001 else Vector2.UP
	for _i in range(count):
		var spark := ColorRect.new()
		spark.size = Vector2(randf_range(2.5, 4.5), 2.0)
		spark.color = col
		spark.position = pos
		spark.rotation = base_dir.angle() + randf_range(-0.85, 0.85)
		spark.z_index = 6
		props_layer.add_child(spark)
		var vel := base_dir.rotated(randf_range(-0.9, 0.9)) * randf_range(14.0, 34.0)
		var tw := spark.create_tween()
		tw.tween_property(spark, "position", pos + vel, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(spark, "modulate:a", 0.0, 0.16)
		tw.tween_callback(spark.queue_free)

func spawn_shell_casing(pos: Vector2, eject_dir: Vector2, is_shotgun: bool = false) -> void:
	if not is_instance_valid(props_layer):
		return
	var shell := ColorRect.new()
	shell.size = Vector2(4.0, 2.0) if is_shotgun else Vector2(3.0, 2.0)
	shell.color = Color("#EF4444") if is_shotgun else Color("#FACC15")
	shell.position = pos
	shell.z_index = -2
	props_layer.add_child(shell)
	_shell_casings.append(shell)
	while _shell_casings.size() > MAX_SHELL_CASINGS:
		var oldest := _shell_casings.pop_front() as ColorRect
		if is_instance_valid(oldest):
			oldest.queue_free()
	var base := eject_dir.normalized() if eject_dir.length_squared() > 0.001 else Vector2.RIGHT
	var side := base.rotated(PI * 0.5 * (1.0 if randf() > 0.5 else -1.0))
	var hop_pos := pos + side * randf_range(12.0, 22.0) + Vector2(0.0, -6.0)
	var land_pos := pos + side * randf_range(18.0, 32.0) + Vector2(randf_range(-4.0, 4.0), randf_range(2.0, 8.0))
	var tw := shell.create_tween()
	tw.tween_property(shell, "position", hop_pos, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(shell, "rotation", randf_range(-4.5, 4.5), 0.12)
	tw.tween_property(shell, "position", land_pos, 0.14).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_interval(6.0)
	tw.tween_property(shell, "modulate:a", 0.0, 0.4)
	tw.tween_callback(func():
		_shell_casings.erase(shell)
		if is_instance_valid(shell):
			shell.queue_free()
	)

func spawn_napalm_pools(center: Vector2, count: int = 3, duration: float = 4.5) -> void:
	if not is_instance_valid(props_layer):
		return
	var ticks := maxi(1, int(round(duration / 0.5)))
	for i in range(count):
		var offset := Vector2.from_angle((TAU / float(maxi(1, count))) * float(i) + randf_range(-0.25, 0.25)) * randf_range(34.0, 56.0)
		var pool := Node2D.new()
		pool.add_to_group("napalm_pools")
		pool.global_position = center + offset
		pool.z_index = -3
		var scorch := Polygon2D.new()
		var spts := PackedVector2Array()
		for si in range(14):
			spts.append(Vector2.from_angle((TAU / 14.0) * float(si)) * 42.0)
		scorch.polygon = spts
		scorch.color = Color(0.18, 0.06, 0.03, 0.52)
		pool.add_child(scorch)
		var flames := CPUParticles2D.new()
		flames.amount = 14
		flames.lifetime = 0.45
		flames.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
		flames.emission_sphere_radius = 28.0
		flames.direction = Vector2.UP
		flames.spread = 30.0
		flames.gravity = Vector2(0, -35)
		flames.initial_velocity_min = 10.0
		flames.initial_velocity_max = 26.0
		flames.scale_amount_min = 3.0
		flames.scale_amount_max = 5.5
		flames.color = Color("#FB923C")
		pool.add_child(flames)
		props_layer.add_child(pool)
		for t_i in range(ticks):
			var tm := get_tree().create_timer(0.5 * float(t_i + 1))
			tm.timeout.connect(func():
				if not is_instance_valid(pool):
					return
				for z in get_tree().get_nodes_in_group("zombies"):
					if is_instance_valid(z) and not z.get("is_dead") and (z as Node2D).global_position.distance_to(pool.global_position) <= 46.0:
						if z.has_method("apply_burn"):
							z.apply_burn(3.0, 10.0)
						if z.has_method("take_damage"):
							z.take_damage(8.0, pool.global_position, false, 0.0)
			)
		var ftw := pool.create_tween()
		ftw.tween_interval(duration)
		ftw.tween_property(pool, "modulate:a", 0.0, 0.35)
		ftw.tween_callback(pool.queue_free)

func trigger_boss_kill_cam(boss_pos: Vector2) -> void:
	if DisplayServer.get_name() == "headless" or get_tree().paused or _boss_kill_cam_active:
		return
	_boss_kill_cam_active = true
	Engine.time_scale = 0.28
	add_screen_shake(8.0)
	if is_instance_valid(cam):
		cam.zoom = KILL_CAM_ZOOM
		var ztw := cam.create_tween()
		ztw.set_speed_scale(1.0 / 0.28)
		ztw.tween_property(cam, "zoom", BASE_CAM_ZOOM, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var flash := Polygon2D.new()
	var fpts := PackedVector2Array()
	for i in range(18):
		fpts.append(Vector2.from_angle((TAU / 18.0) * float(i)) * 130.0)
	flash.polygon = fpts
	flash.color = Color(1.0, 0.98, 0.90, 0.72)
	flash.global_position = boss_pos
	flash.scale = Vector2(0.25, 0.25)
	flash.z_index = 18
	world_layer.add_child(flash)
	var ftw := flash.create_tween()
	ftw.set_speed_scale(1.0 / 0.28)
	ftw.tween_property(flash, "scale", Vector2(1.4, 1.4), 0.35)
	ftw.parallel().tween_property(flash, "modulate:a", 0.0, 0.35)
	ftw.tween_callback(flash.queue_free)
	var timer := get_tree().create_timer(0.55, true, false, true)
	timer.timeout.connect(func():
		Engine.time_scale = 1.0
		_boss_kill_cam_active = false
		if is_instance_valid(cam):
			cam.zoom = BASE_CAM_ZOOM
	)

func trigger_hitstop(duration: float = 0.028) -> void:
	if DisplayServer.get_name() == "headless" or _boss_kill_cam_active:
		return
	if _hitstop_cd > 0.0 or Engine.time_scale < 0.1:
		return
	_hitstop_cd = 0.15
	var clamped_duration: float = clampf(duration, 0.020, 0.035)
	var previous_scale: float = Engine.time_scale
	Engine.time_scale = 0.08
	var timer: SceneTreeTimer = get_tree().create_timer(clamped_duration, true, false, true)
	timer.timeout.connect(func(): Engine.time_scale = previous_scale)

func _init_onboarding() -> void:
	_onboarding_active = (GameData.best_wave == 0 and not _qa_visual_mode)
	_onboarding_steps_done = [false, false, false]
	_onboarding_start_containers = GameData.total_containers_searched
	_onboarding_start_barricades = GameData.total_barricades_built
	_onboarding_entered_safehouse = false
	if is_instance_valid(_onboarding_indicator):
		_onboarding_indicator.queue_free()
		_onboarding_indicator = null
	if _onboarding_active:
		_onboarding_indicator = Polygon2D.new()
		_onboarding_indicator.polygon = PackedVector2Array([
			Vector2(10.0, 0.0), Vector2(-5.0, -6.0), Vector2(-2.0, 0.0), Vector2(-5.0, 6.0)
		])
		_onboarding_indicator.color = UITheme.AMBER
		_onboarding_indicator.z_index = 12
		_onboarding_indicator.visible = false
		world_layer.add_child(_onboarding_indicator)
	if is_instance_valid(hud) and hud.has_method("setup_onboarding"):
		hud.setup_onboarding(_onboarding_active)

func _get_safehouse() -> HouseBuilding:
	for h in _houses:
		if is_instance_valid(h) and str(h.get("house_theme")) == "safehouse":
			return h
	return _houses[0] if not _houses.is_empty() and is_instance_valid(_houses[0]) else null

func _get_onboarding_target_pos() -> Variant:
	if not _onboarding_steps_done[0]:
		var best_dist := 1e9
		var best_pos: Variant = null
		for c in get_tree().get_nodes_in_group("searchable_containers"):
			if is_instance_valid(c) and not bool(c.get("_searched")):
				var d := player.global_position.distance_squared_to(c.global_position)
				if d < best_dist:
					best_dist = d
					best_pos = c.global_position
		return best_pos
	if not _onboarding_steps_done[1]:
		var safehouse := _get_safehouse()
		if is_instance_valid(safehouse):
			return safehouse.get_door_center()
	if not _onboarding_steps_done[2]:
		var safehouse := _get_safehouse()
		if is_instance_valid(safehouse) and not safehouse.is_player_inside():
			return safehouse.get_door_center()
	return null

func _update_onboarding() -> void:
	if not is_instance_valid(player):
		return
	if not _onboarding_steps_done[0] and GameData.total_containers_searched > _onboarding_start_containers:
		_complete_onboarding_step(0)
	var safehouse := _get_safehouse()
	if is_instance_valid(safehouse) and safehouse.is_player_inside():
		_onboarding_entered_safehouse = true
	if not _onboarding_steps_done[1] and _onboarding_entered_safehouse and GameData.total_barricades_built > _onboarding_start_barricades:
		_complete_onboarding_step(1)
	if not _onboarding_steps_done[2] and GameData.current_wave >= 2:
		_complete_onboarding_step(2)
	if is_instance_valid(_onboarding_indicator):
		var target: Variant = _get_onboarding_target_pos()
		if target is Vector2 and player.global_position.distance_to(target) > 46.0:
			var dir: Vector2 = (target - player.global_position).normalized()
			_onboarding_indicator.visible = true
			_onboarding_indicator.global_position = player.global_position + dir * 40.0
			_onboarding_indicator.rotation = dir.angle()
			_onboarding_indicator.modulate.a = 0.65 + 0.35 * sin(_light_clock * 6.0)
			_onboarding_indicator.color = UITheme.CYAN if not _onboarding_steps_done[0] else UITheme.AMBER
		else:
			_onboarding_indicator.visible = false

func _complete_onboarding_step(step_idx: int) -> void:
	if step_idx < 0 or step_idx >= 3 or _onboarding_steps_done[step_idx]:
		return
	_onboarding_steps_done[step_idx] = true
	SoundFX.play("gem", 0.04, -5.0)
	if is_instance_valid(hud) and hud.has_method("complete_onboarding_step"):
		hud.complete_onboarding_step(step_idx)
	if _onboarding_steps_done[0] and _onboarding_steps_done[1] and _onboarding_steps_done[2]:
		_onboarding_active = false
		if is_instance_valid(_onboarding_indicator):
			_onboarding_indicator.visible = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		handle_focus_lost()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		SoundFX.set_tab_hidden(false)

func handle_focus_lost() -> void:
	if _qa_visual_mode or AdManager.ad_active:
		return
	if not GameData.is_run_active or get_tree().paused:
		return
	if is_instance_valid(wave_shop) and wave_shop.visible:
		return
	if is_instance_valid(dawn_modal) and dawn_modal.visible:
		return
	if is_instance_valid(lobby) and is_instance_valid(lobby.story_modal) and lobby.story_modal.visible:
		return
	if is_instance_valid(hud) and is_instance_valid(hud.end_overlay) and hud.end_overlay.visible:
		return
	get_tree().paused = true
	if is_instance_valid(hud):
		hud.set_pause_menu_visible(true)
	AdManager.notify_gameplay_stop()

func _on_medal_unlocked(medal_id: String, reward_scrap: int) -> void:
	if not is_instance_valid(hud) or not hud.has_method("show_medal_toast"):
		return
	var medal: Dictionary = GameData.get_medal_data(medal_id)
	var title: String = GameData.t(str(medal.get("title_en", medal_id)), str(medal.get("title_vi", medal_id)))
	hud.show_medal_toast(title, reward_scrap)

func _on_bounty_completed(bounty: Dictionary, reward_run: int, reward_meta: int) -> void:
	if not is_instance_valid(hud) or not hud.has_method("show_bounty_completed_toast"):
		return
	var title: String = GameData.t(str(bounty.get("title_en", "")), str(bounty.get("title_vi", "")))
	hud.show_bounty_completed_toast(title, reward_run, reward_meta)

func _unhandled_input(event: InputEvent) -> void:
	if not GameData.is_run_active:
		return
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_START:
			if not (is_instance_valid(hud) and is_instance_valid(hud.end_overlay) and hud.end_overlay.visible):
				_toggle_pause()
				get_viewport().set_input_as_handled()
		elif event.button_index == JOY_BUTTON_BACK and not get_tree().paused:
			if is_instance_valid(hud) and hud.has_method("toggle_minimap"):
				hud.toggle_minimap()
				get_viewport().set_input_as_handled()

func _toggle_pause() -> void:
	if not GameData.is_run_active or wave_shop.visible or (is_instance_valid(dawn_modal) and dawn_modal.visible):
		return
	if is_instance_valid(hud) and is_instance_valid(hud.end_overlay) and hud.end_overlay.visible:
		return
	var next_paused := not get_tree().paused
	get_tree().paused = next_paused
	hud.set_pause_menu_visible(next_paused)
	if next_paused:
		AdManager.notify_gameplay_stop()
	else:
		AdManager.notify_gameplay_start()

func _on_player_died() -> void:
	var loc_en := "THE STREETS"
	var loc_vi := "ĐƯỜNG PHỐ"
	for h in _houses:
		if is_instance_valid(h) and h.is_player_inside():
			loc_en = "THE " + str(h.house_label)
			loc_vi = h._localized_house_label()
			break
	var h_int := int(floorf(GameData.time_of_day)) % 24
	var m_int := int(floorf((GameData.time_of_day - floorf(GameData.time_of_day)) * 60.0)) % 60
	var phase_en := "NIGHT %d" % GameData.day_count if GameData.is_night_time() else "DAY %d" % GameData.day_count
	var phase_vi := "ĐÊM %d" % GameData.day_count if GameData.is_night_time() else "NGÀY %d" % GameData.day_count
	GameData.run_cause_of_death = GameData.t(
		"OVERRUN AT %s • %s • %02d:%02d" % [loc_en, phase_en, h_int, m_int],
		"BỊ VÂY TẠI %s • %s • %02d:%02d" % [loc_vi, phase_vi, h_int, m_int]
	)
	GameData.end_run(false)
	get_tree().paused = true
	AdManager.notify_gameplay_stop()
	var can_revive: bool = not second_wind_used
	if not GameData.is_daily_outbreak and GameData.has_mutator("iron_man"):
		can_revive = false
	hud.show_end_screen(false, can_revive)

func _on_second_wind_pressed() -> void:
	if second_wind_used or not is_instance_valid(player):
		return
	if not GameData.is_daily_outbreak and GameData.has_mutator("iron_man"):
		return
	AdManager.request_rewarded_revive(func():
		second_wind_used = true
		GameData.is_run_active = true
		player.hp = player.max_hp * 0.5
		player.invuln_timer = 2.0
		if player.has_method("reset_panic"):
			player.reset_panic()
		hud.update_panic(0.0, 0.0)
		GameData.ammo_reserve["shells"] = int(GameData.ammo_reserve.get("shells", 0)) + 4
		GameData.emit_signal("survival_resources_updated")
		player.emit_signal("hp_changed", player.hp, player.max_hp)
		hud.hide_end_screen()
		get_tree().paused = false
		AdManager.notify_gameplay_start()
		FloatingText.spawn(player.global_position + Vector2(0, -34), GameData.t("SECOND WIND! +50% HP +4 SHELLS", "HỒI SINH! +50% MÁU +4 ĐẠN"), UITheme.GREEN, 16)
	)

func _start_endless_mode() -> void:
	if not _victory_pending:
		return
	_victory_pending = false
	GameData.endless_mode = true
	GameData.is_run_active = true
	GameData.current_wave = 11
	GameData.check_field_medals()
	if is_instance_valid(player) and player.has_method("reset_wave_passives"):
		player.call("reset_wave_passives")
	if GameData.has_method("roll_wave_bounty"):
		GameData.call("roll_wave_bounty", GameData.current_wave)
	boss_spawned_for_wave = 0
	if is_instance_valid(_lz_node):
		_lz_node.queue_free()
		_lz_node = null
	_clear_extraction_chopper()
	_extraction_active = false
	hud.hide_end_screen()
	get_tree().paused = false
	phase = "horde"
	phase_time_left = 45.0
	wave_time_left = 45.0
	spawn_timer = 0.15
	_set_phase_environment(true)
	hud.update_phase("horde", GameData.current_wave, phase_time_left)
	AdManager.notify_happytime()
	AdManager.notify_gameplay_start()
	FloatingText.spawn(player.global_position + Vector2(0, -60), GameData.t("ENDLESS MODE — HOLD THE LINE", "CHẾ ĐỘ VÔ TẬN — GIỮ PHỐ"), UITheme.CRIMSON, 22)

func _exit_tree() -> void:
	Engine.time_scale = 1.0
	_boss_kill_cam_active = false

func _on_victory() -> void:
	Engine.time_scale = 1.0
	_boss_kill_cam_active = false
	_victory_pending = true
	SoundFX.set_chopper_audio(false, 0.0)
	GameData.run_cause_of_death = GameData.t(
		"EXTRACTED AT DAWN • DAY %d" % GameData.day_count,
		"GIẢI CỨU LÚC BÌNH MINH • NGÀY %d" % GameData.day_count
	)
	get_tree().paused = true
	SoundFX.play("level_up")
	AdManager.notify_happytime()
	AdManager.notify_gameplay_stop()
	hud.show_end_screen(true, false)
	if lobby and lobby.story_modal and DisplayServer.get_name() != "headless":
		lobby.story_modal.show_epilogue()

func _return_to_lobby() -> void:
	Engine.time_scale = 1.0
	_boss_kill_cam_active = false
	get_tree().paused = false
	if GameData.is_run_active:
		GameData.end_run(_victory_pending)
	_victory_pending = false
	GameData.is_run_active = false
	_clear_entities()
	hud.set_pause_menu_visible(false)
	hud.hide_end_screen()
	hud.update_panic(0.0, 0.0)
	hud.visible = false
	lobby.visible = true
	lobby._refresh()
	AdManager.notify_gameplay_stop()
