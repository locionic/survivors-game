extends Node2D

## Main Quarantine Street Arena: Wave director, destructible crates/barrels, camera shake, UI wiring.

const PLAYER_SCENE: PackedScene = preload("res://scenes/player.tscn")
const ZOMBIE_SCENE: PackedScene = preload("res://scenes/zombie.tscn")
const CRATE_SCENE: PackedScene = preload("res://scenes/destructible_crate.tscn")
const HOUSE_SCENE: PackedScene = preload("res://scenes/house_building.tscn")
const SCAVENGE_DURATION: float = 15.0

var world_layer: Node2D
var props_layer: Node2D
var player: CharacterBody2D
var cam: Camera2D

var lobby: TitleLobby
var hud: GameHUD
var wave_shop: WaveShop

var wave_time_left: float = 25.0
var phase: String = "scavenge"
var phase_time_left: float = SCAVENGE_DURATION
var spawn_timer: float = 0.0
var airdrop_timer: float = 12.0
var surge_triggered: bool = false
var shake_strength: float = 0.0
var boss_spawned_for_wave: int = 0
var _combo_count: int = 0
var _combo_timer: float = 0.0
var _last_kills: int = 0
var _extraction_active: bool = false
var _extraction_timer: float = 8.0
var _lz_node: Node2D = null
var _streetlamp_lights: Array[PointLight2D] = []
var _light_clock: float = 0.0
var _houses: Array[HouseBuilding] = []
var _canvas_modulate: CanvasModulate
var _rain_particles: CPUParticles2D
var _hitstop_active: bool = false
var _noise_horde_triggered: bool = false
var _house_defs: Array[Dictionary] = [
	{"pos": Vector2(-340, -260), "size": Vector2(280, 220), "label": "SAFEHOUSE", "hint": "WORKBENCH & SCRAP", "theme": "safehouse", "roof": Color("#2B2523")},
	{"pos": Vector2(380, -240), "size": Vector2(260, 200), "label": "CLINIC", "hint": "MEDKITS & STIMS", "theme": "clinic", "roof": Color("#242B30")},
	{"pos": Vector2(-360, 310), "size": Vector2(270, 210), "label": "DINER", "hint": "FOOD & SPEED", "theme": "diner", "roof": Color("#302522")},
	{"pos": Vector2(390, 320), "size": Vector2(290, 220), "label": "HARDWARE", "hint": "BOMBS & HEAVY", "theme": "hardware", "roof": Color("#25282C")},
	{"pos": Vector2(0, -560), "size": Vector2(310, 220), "label": "POLICE POST", "hint": "GUNS & ARMOR", "theme": "police", "roof": Color("#1E2430")}
]

func _ready() -> void:
	world_layer = Node2D.new()
	world_layer.name = "WorldLayer"
	add_child(world_layer)

	props_layer = Node2D.new()
	props_layer.name = "PropsLayer"
	world_layer.add_child(props_layer)

	cam = Camera2D.new()
	cam.zoom = Vector2(1.0, 1.0)
	add_child(cam)

	_build_street_background()

	lobby = TitleLobby.new()
	lobby.start_requested.connect(_start_run)
	add_child(lobby)

	hud = GameHUD.new()
	hud.visible = false
	hud.shop_pressed.connect(func():
		if GameData.is_run_active and not wave_shop.visible:
			wave_shop.open_shop(true)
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
	hud.retry_pressed.connect(_start_run)
	hud.return_lobby_pressed.connect(_return_to_lobby)
	add_child(hud)

	wave_shop = WaveShop.new()
	wave_shop.wave_continue.connect(_begin_horde_phase)
	add_child(wave_shop)

func _build_street_background() -> void:
	# Gritty dusk survival atmosphere (bright enough for crisp sprite readability)
	_canvas_modulate = CanvasModulate.new()
	_canvas_modulate.color = Color(0.28, 0.32, 0.42)
	add_child(_canvas_modulate)

	# Asphalt road base (AI-generated seamless wet asphalt tile)
	if ResourceLoader.exists("res://assets/textures/street_tile.png"):
		var road_sp := Sprite2D.new()
		road_sp.texture = load("res://assets/textures/street_tile.png")
		road_sp.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		road_sp.region_enabled = true
		road_sp.region_rect = Rect2(0, 0, 3600, 3600)
		road_sp.modulate = Color(0.75, 0.78, 0.85)
		road_sp.z_index = -10
		world_layer.add_child(road_sp)
	else:
		var road := ColorRect.new()
		road.position = Vector2(-1800, -1800)
		road.size = Vector2(3600, 3600)
		road.color = Color("#12151B")
		road.z_index = -10
		world_layer.add_child(road)

	# Road grid & dashed lane lines
	for x in range(-1600, 1601, 320):
		var lane := ColorRect.new()
		lane.position = Vector2(x - 4, -1800)
		lane.size = Vector2(8, 3600)
		lane.color = Color("#1E2430")
		lane.z_index = -9
		world_layer.add_child(lane)
	for y in range(-1600, 1601, 320):
		var cross := ColorRect.new()
		cross.position = Vector2(-1800, y - 4)
		cross.size = Vector2(3600, 8)
		cross.color = Color("#1E2430")
		cross.z_index = -9
		world_layer.add_child(cross)

	_add_streetlamps()

	# 5 Enterable Houses / Shelters with solid walls, doorways, and roof fade!
	for hd in _house_defs:
		var h: HouseBuilding = HOUSE_SCENE.instantiate() as HouseBuilding
		h.position = hd["pos"]
		h.house_size = hd["size"]
		h.house_label = hd["label"]
		h.loot_hint = hd["hint"]
		h.roof_color = hd["roof"]
		world_layer.add_child(h)
		h.workbench_requested.connect(_open_workbench)
		h.craft_requested.connect(_open_craft)
		_houses.append(h)

	# Invisible perimeter walls around 3600x3600 street
	for edge in [
		[Vector2(0, -1800), Vector2(3640, 40)],
		[Vector2(0, 1800), Vector2(3640, 40)],
		[Vector2(-1800, 0), Vector2(40, 3640)],
		[Vector2(1800, 0), Vector2(40, 3640)]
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
	_rain_particles.amount = 90
	_rain_particles.lifetime = 0.7
	_rain_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_rain_particles.emission_rect_extents = Vector2(760, 460)
	_rain_particles.direction = Vector2(-0.25, 1.0)
	_rain_particles.spread = 4.0
	_rain_particles.initial_velocity_min = 420.0
	_rain_particles.initial_velocity_max = 520.0
	_rain_particles.gravity = Vector2.ZERO
	_rain_particles.scale_amount_min = 1.5
	_rain_particles.scale_amount_max = 2.5
	_rain_particles.color = Color(0.65, 0.75, 0.88, 0.22)
	_rain_particles.z_index = 20
	cam.add_child(_rain_particles)

	# Atmospheric street props (avoiding house footprints)
	var car_tex: Texture2D = load("res://assets/textures/abandoned_car.png") if ResourceLoader.exists("res://assets/textures/abandoned_car.png") else null
	var vend_tex: Texture2D = load("res://assets/textures/supply_vending.png") if ResourceLoader.exists("res://assets/textures/supply_vending.png") else null
	for i in range(18):
		var prop_pos := Vector2.ZERO
		for _try in range(12):
			var candidate := Vector2.from_angle(randf() * TAU) * randf_range(260.0, 1300.0)
			if not _inside_any_house(candidate, 55.0):
				prop_pos = candidate
				break
		if prop_pos == Vector2.ZERO:
			continue
		var sp := Sprite2D.new()
		if i % 3 == 0 and vend_tex:
			sp.position = prop_pos
			sp.texture = vend_tex
			sp.scale = Vector2(1.4, 1.4)
		elif car_tex:
			var car := StaticBody2D.new()
			car.position = prop_pos
			car.collision_layer = 2
			car.collision_mask = 0
			car.add_to_group("cars")
			var car_collision := CollisionShape2D.new()
			var car_shape := RectangleShape2D.new()
			car_shape.size = Vector2(86.0, 42.0)
			car_collision.shape = car_shape
			car.add_child(car_collision)
			sp.texture = car_tex
			sp.scale = Vector2(1.6, 1.6)
			sp.rotation = randf_range(-0.3, 0.3)
			car.add_child(sp)
			props_layer.add_child(car)
			continue
		else:
			continue
		sp.modulate = Color(0.85, 0.85, 0.9, 0.85)
		sp.z_index = -5
		props_layer.add_child(sp)

func _open_workbench() -> void:
	if GameData.is_run_active and phase == "scavenge" and not wave_shop.visible:
		if GameData.has_scavenged_draft():
			wave_shop.open_scavenged_draft()
		else:
			wave_shop.open_shop(false)

func _open_craft() -> void:
	if GameData.is_run_active and phase == "scavenge":
		wave_shop.open_craft_panel()

func _add_streetlamps() -> void:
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
		light.color = Color("#FFD18A")
		light.energy = 0.46
		light.texture_scale = 1.7
		light.position = lamp_pos
		world_layer.add_child(light)
		_streetlamp_lights.append(light)

func _inside_any_house(pos: Vector2, pad: float = 0.0) -> bool:
	for hd in _house_defs:
		var half: Vector2 = hd["size"] * 0.5 + Vector2(pad, pad)
		var d: Vector2 = pos - hd["pos"]
		if absf(d.x) <= half.x and absf(d.y) <= half.y:
			return true
	return false

func _clear_entities() -> void:
	for grp in ["zombies", "bullets", "pickups", "crates", "airdrops", "barricades"]:
		for n in get_tree().get_nodes_in_group(grp):
			n.queue_free()
	for survivor in get_tree().get_nodes_in_group("survivors"):
		survivor.queue_free()
	if is_instance_valid(player):
		player.queue_free()
		player = null
	if is_instance_valid(_lz_node):
		_lz_node.queue_free()
		_lz_node = null
	_extraction_active = false

func _start_run() -> void:
	get_tree().paused = false
	_clear_entities()
	GameData.start_new_run()
	_noise_horde_triggered = false

	player = PLAYER_SCENE.instantiate()
	player.position = Vector2.ZERO
	player.add_to_group("player")
	world_layer.add_child(player)
	player.apply_operator()

	player.hp_changed.connect(hud.update_hp)
	player.xp_changed.connect(hud.update_xp)
	player.weapon_status_changed.connect(hud.update_weapon_status)
	player.died.connect(_on_player_died)
	player.aim_mode_changed.connect(hud.update_aim_mode)
	hud.update_aim_mode(player.is_mouse_aim_enabled())

	# Spawn themed indoor loot crate inside each house on every run!
	for hd in _house_defs:
		var indoor_crate: DestructibleCrate = CRATE_SCENE.instantiate() as DestructibleCrate
		indoor_crate.is_barrel = false
		indoor_crate.loot_theme = hd["theme"]
		indoor_crate.position = hd["pos"] + Vector2(35, -20)
		world_layer.add_child(indoor_crate)
	_spawn_rescue_survivors()

	hud.visible = true
	hud.hide_end_screen()
	hud.update_hp(player.hp, player.max_hp)
	hud.update_xp(player.xp, player.xp_req, player.level)
	hud.update_kills(0)
	hud.update_gold(GameData.run_gold)
	hud.update_guns(GameData.equipped_weapons)
	hud.update_radio_objective()

	boss_spawned_for_wave = 0
	_begin_wave(1)

func _begin_wave(wave_num: int, announce_survival: bool = false, survived_wave: int = 0) -> void:
	GameData.current_wave = wave_num
	_last_kills = GameData.run_kills
	_spawn_crates_and_barrels(10 + wave_num)
	_begin_scavenge_phase(announce_survival, survived_wave)

func _begin_scavenge_phase(announce_survival: bool, survived_wave: int = 0) -> void:
	phase = "scavenge"
	phase_time_left = SCAVENGE_DURATION
	wave_time_left = phase_time_left
	spawn_timer = 5.0
	airdrop_timer = 11.0
	surge_triggered = false
	_set_phase_environment(false)
	for house in _houses:
		house.set_workbench_enabled(true)

	var available_houses := _house_defs.duplicate()
	available_houses.shuffle()
	var crate_count := randi_range(1, 2)
	for i in range(crate_count):
		var definition: Dictionary = available_houses[i]
		var crate: DestructibleCrate = CRATE_SCENE.instantiate() as DestructibleCrate
		crate.is_barrel = false
		crate.loot_theme = definition["theme"]
		crate.position = definition["pos"] + Vector2(randf_range(-48.0, 48.0), randf_range(-32.0, 24.0))
		world_layer.add_child(crate)
		if is_instance_valid(player):
			FloatingText.spawn(player.global_position + Vector2(0, -48), GameData.t(
				"FRESH SUPPLIES SPOTTED IN %s!" % definition["label"],
				"TIẾP TẾ MỚI ĐƯỢC PHÁT HIỆN Ở %s!" % definition["label"]
			), UITheme.CYAN, 15)

	for _i in range(2):
		_spawn_zombie("runner", randf_range(360.0, 440.0))
	if announce_survival and is_instance_valid(player):
		FloatingText.spawn(
			player.global_position + Vector2(0, -70),
			GameData.t(
				"NIGHT %d SURVIVED — SCAVENGE & REGROUP (15s)" % survived_wave,
				"ĐÃ SỐNG SÓT ĐÊM %d — LỤC SOÁT & TẬP HỢP (15s)" % survived_wave
			),
			UITheme.CYAN,
			19
		)
	hud.update_phase("scavenge", GameData.current_wave, phase_time_left)

func _begin_horde_phase() -> void:
	if not GameData.is_run_active or phase != "scavenge":
		return
	phase = "horde"
	phase_time_left = clampf(30.0 + float(GameData.current_wave) * 1.5, 30.0, 45.0)
	wave_time_left = phase_time_left
	spawn_timer = 0.2
	surge_triggered = false
	for house in _houses:
		house.set_workbench_enabled(false)
	_set_phase_environment(true)
	SoundFX.play("boss_alarm", 0.0, -1.0)
	hud.update_phase("horde", GameData.current_wave, phase_time_left)

func _set_phase_environment(horde_night: bool) -> void:
	if _canvas_modulate:
		var target := Color(0.28, 0.32, 0.42) if horde_night else Color(0.44, 0.55, 0.72)
		var transition := create_tween()
		transition.tween_property(_canvas_modulate, "color", target, 1.2)
	if _rain_particles:
		_rain_particles.amount = 150 if horde_night else 65
		_rain_particles.initial_velocity_min = 520.0 if horde_night else 310.0
		_rain_particles.initial_velocity_max = 650.0 if horde_night else 390.0
		_rain_particles.color = Color(0.72, 0.80, 0.96, 0.34 if horde_night else 0.18)
	for i in range(_streetlamp_lights.size()):
		if is_instance_valid(_streetlamp_lights[i]):
			_streetlamp_lights[i].energy = 0.32 if horde_night else 0.5

func _spawn_crates_and_barrels(count: int) -> void:
	var existing := get_tree().get_nodes_in_group("crates").size()
	var to_spawn := maxi(0, count - existing)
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
		c.is_barrel = (i % 3 == 0)
		c.global_position = spawn_pos
		world_layer.add_child(c)

func _process(delta: float) -> void:
	if not GameData.is_run_active or get_tree().paused:
		return
	if not is_instance_valid(player):
		return
	GameData.tick_noise(delta)
	hud.update_noise(GameData.noiseRating)
	if GameData.noiseRating < 75.0:
		_noise_horde_triggered = false
	elif GameData.noiseRating >= 100.0 and not _noise_horde_triggered:
		_noise_horde_triggered = true
		GameData.set_noise(68.0)
		FloatingText.spawn(player.global_position + Vector2(0, -72), GameData.t("HORDE DRAWN!", "BẦY ĐÀN BỊ HÚT TỚI!"), UITheme.CRIMSON, 22)
		for _i in range(12 + GameData.current_wave):
			_spawn_zombie("walker", randf_range(500.0, 660.0))

	_light_clock += delta
	for i in range(_streetlamp_lights.size()):
		if is_instance_valid(_streetlamp_lights[i]):
			var lamp_base := 0.29 if phase == "horde" or phase == "clear" else 0.45
			_streetlamp_lights[i].energy = lamp_base + 0.04 * sin(_light_clock * (5.0 + float(i) * 0.4) + float(i))

	# Sync virtual joystick
	player.virtual_joy = hud.joy_vector

	# Camera follow + shake
	shake_strength = maxf(0.0, shake_strength - 28.0 * delta)
	var shake_off := Vector2(randf_range(-shake_strength, shake_strength), randf_range(-shake_strength, shake_strength))
	cam.global_position = cam.global_position.lerp(player.global_position, clampf(10.0 * delta, 0.0, 1.0)) + shake_off

	# Run clock and HUD
	GameData.run_time += delta
	hud.update_kills(GameData.run_kills)
	hud.update_dash(player.dash_cd, 1.8)
	hud.update_radio_objective()
	_sync_boss_and_nav_hud()

	if GameData.run_kills > _last_kills:
		_combo_count += (GameData.run_kills - _last_kills)
		_last_kills = GameData.run_kills
		_combo_timer = 3.2
	elif _combo_timer > 0.0:
		_combo_timer -= delta
		if _combo_timer <= 0.0:
			_combo_count = 0
	hud.update_combo(_combo_count, _combo_timer)

	if _extraction_active:
		var inside := is_instance_valid(_lz_node) and player.global_position.distance_to(_lz_node.global_position) <= 96.0
		if inside:
			_extraction_timer -= delta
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
		hud.update_phase("scavenge", GameData.current_wave, phase_time_left)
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
			hud.update_phase("horde", GameData.current_wave, phase_time_left)
			spawn_timer -= delta
			if spawn_timer <= 0.0:
				var noise_spawn_mult := 1.25 if GameData.noiseRating > 50.0 else 1.0
				spawn_timer = maxf(0.18, (0.58 - float(GameData.current_wave) * 0.04) / noise_spawn_mult)
				var batch := 2 + int(GameData.current_wave / 2)
				for _b in range(batch):
					_spawn_zombie()

			if not surge_triggered and phase_time_left < 12.0:
				surge_triggered = true
				FloatingText.spawn(player.global_position + Vector2(0, -56), GameData.t("HORDE SURGE!", "BẦY ZOMBIE TRÀN TỚI!"), UITheme.AMBER, 20)
				for _s in range(6 + GameData.current_wave):
					_spawn_zombie("runner" if randf() < 0.6 else "", randf_range(360.0, 480.0))

			if (GameData.current_wave == 5 or GameData.current_wave == 10) and boss_spawned_for_wave < GameData.current_wave and phase_time_left < 18.0:
				boss_spawned_for_wave = GameData.current_wave
				_spawn_zombie("boss")
				SoundFX.play("boss_alarm", 0.0, 0.0)
				SoundFX.play_boss_bgm()
				FloatingText.spawn(player.global_position + Vector2(0, -60), GameData.t("BIO-TITAN INBOUND!", "TRÙM BIO-TITAN!"), UITheme.CRIMSON, 22)
				add_screen_shake(8.0)
			_process_airdrop_timer(delta)
			return

		phase = "clear"
		if not is_instance_valid(_get_live_boss()):
			hud.update_boss_bar(false, 0.0, 1.0)
			SoundFX.stop_boss_bgm()

	if phase == "clear":
		var remaining := _get_live_zombie_count()
		hud.update_phase("clear", GameData.current_wave, float(remaining))
		if remaining == 0:
			_complete_night()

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

func _complete_night() -> void:
	hud.update_boss_bar(false, 0.0, 1.0)
	SoundFX.stop_boss_bgm()
	if GameData.current_wave >= GameData.MAX_WAVES:
		_start_extraction_lz()
		return
	var survived_wave := GameData.current_wave
	_begin_wave(survived_wave + 1, true, survived_wave)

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
	SoundFX.play("boss_alarm", 0.0, -2.0)
	FloatingText.spawn(player.global_position + Vector2(0, -56), GameData.t("CHOPPER INBOUND — REACH LZ!", "TRỰC THĂNG TỚI — CHẠY RA LZ!"), UITheme.GREEN, 20)

func _get_live_boss() -> Zombie:
	for z in get_tree().get_nodes_in_group("zombies"):
		if is_instance_valid(z) and z.get("is_boss") and not z.get("is_dead"):
			return z as Zombie
	return null

func _sync_boss_and_nav_hud() -> void:
	var live_boss := _get_live_boss()
	if is_instance_valid(live_boss):
		hud.update_boss_bar(true, live_boss.hp, live_boss.max_hp)
	else:
		if hud.boss_panel and hud.boss_panel.visible:
			hud.update_boss_bar(false, 0.0, 1.0)
			SoundFX.stop_boss_bgm()
			if phase == "horde" and GameData.current_wave >= GameData.MAX_WAVES and boss_spawned_for_wave == GameData.current_wave:
				phase_time_left = 0.0
				wave_time_left = 0.0

	var markers: Array[Dictionary] = []
	var vp_half := get_viewport_rect().size * 0.5
	for a in get_tree().get_nodes_in_group("airdrops"):
		if is_instance_valid(a) and not a.get("is_broken"):
			var d: Vector2 = a.global_position - cam.global_position
			if absf(d.x) > vp_half.x * 0.9 or absf(d.y) > vp_half.y * 0.9:
				markers.append({"dir": d.normalized(), "color": UITheme.GREEN, "label": "DROP"})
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
			markers.append({"dir": hd.normalized(), "color": UITheme.CYAN, "label": str(nearest_house.get("house_label"))})
	for survivor in get_tree().get_nodes_in_group("survivors"):
		if is_instance_valid(survivor) and survivor.is_active_rescue():
			var sd: Vector2 = survivor.get_marker_position() - cam.global_position
			if absf(sd.x) > vp_half.x * 0.9 or absf(sd.y) > vp_half.y * 0.9:
				markers.append({"dir": sd.normalized(), "color": UITheme.AMBER if survivor.get("state") != "following" else UITheme.GREEN, "label": survivor.get_marker_label(), "kind": "rescue"})
	if is_instance_valid(_lz_node):
		var ld: Vector2 = _lz_node.global_position - cam.global_position
		if absf(ld.x) > vp_half.x * 0.9 or absf(ld.y) > vp_half.y * 0.9:
			markers.append({"dir": ld.normalized(), "color": UITheme.GREEN, "label": "EXTRACT"})
	hud.update_nav_markers(markers)

func _spawn_supply_airdrop() -> void:
	if not is_instance_valid(player):
		return
	var drop_pos := player.global_position + Vector2.from_angle(randf() * TAU) * randf_range(200.0, 340.0)
	var flare := Polygon2D.new()
	flare.polygon = PackedVector2Array([
		Vector2(-24, 0), Vector2(-17, -17), Vector2(0, -24), Vector2(17, -17),
		Vector2(24, 0), Vector2(17, 17), Vector2(0, 24), Vector2(-17, 17)
	])
	flare.color = Color(0.13, 0.77, 0.37, 0.45)
	flare.global_position = drop_pos
	flare.z_index = -2
	world_layer.add_child(flare)
	FloatingText.spawn(drop_pos + Vector2(0, -24), GameData.t("SUPPLY DROP!", "TIẾP TẾ RƠI!"), UITheme.GREEN, 18)

	var tw := flare.create_tween()
	tw.tween_property(flare, "scale", Vector2(1.4, 1.4), 0.35)
	tw.tween_property(flare, "scale", Vector2(0.8, 0.8), 0.35)
	tw.tween_callback(func():
		if is_instance_valid(flare):
			flare.queue_free()
		var c: DestructibleCrate = CRATE_SCENE.instantiate()
		c.is_barrel = false
		c.is_airdrop = true
		c.global_position = drop_pos
		world_layer.add_child(c)
		add_screen_shake(4.0)
	)

func _spawn_zombie(forced_kind: String = "", forced_dist: float = -1.0) -> void:
	if get_tree().get_nodes_in_group("zombies").size() >= 130 and forced_kind != "boss":
		return
	var z: Zombie = ZOMBIE_SCENE.instantiate()
	var angle := randf() * TAU
	var dist := forced_dist if forced_dist > 0.0 else randf_range(440.0, 600.0)
	z.global_position = player.global_position + Vector2.from_angle(angle) * dist

	var kind := forced_kind
	if kind == "":
		var r := randf()
		if GameData.current_wave >= 4 and r < 0.14:
			kind = "bloater"
		elif GameData.current_wave >= 3 and r < 0.30:
			kind = "spitter"
		elif GameData.current_wave >= 2 and r < 0.56:
			kind = "runner"
		else:
			kind = "walker"

	z.setup(kind, GameData.current_wave, GameData.danger_level)
	world_layer.add_child(z)

func _spawn_rescue_survivors() -> void:
	var definitions := [
		{"id": "vance", "name": "Dr. Vance", "building": Vector2(380, -240)},
		{"id": "ash", "name": "Ash", "building": Vector2(0, -560)},
		{"id": "kuro", "name": "Kuro", "building": Vector2(390, 320)}
	]
	var safehouse_pad := Vector2(-340, -260) + Vector2(-55, 24)
	for definition in definitions:
		var building_pos: Vector2 = definition["building"]
		var survivor := SurvivorRescue.new()
		survivor.setup(
			str(definition["id"]),
			str(definition["name"]),
			"",
			building_pos + Vector2(24, 6),
			safehouse_pad
		)
		world_layer.add_child(survivor)

func add_screen_shake(amount: float) -> void:
	shake_strength = maxf(shake_strength, amount)

func trigger_hitstop(duration: float = 0.03) -> void:
	if Engine.time_scale < 0.1:
		return
	var previous_scale := Engine.time_scale
	Engine.time_scale = 0.08
	var timer := get_tree().create_timer(duration, true, false, true)
	timer.timeout.connect(func(): Engine.time_scale = previous_scale)

func _toggle_pause() -> void:
	if not GameData.is_run_active or wave_shop.visible:
		return
	get_tree().paused = not get_tree().paused
	hud._refresh_static_labels()

func _on_player_died() -> void:
	GameData.end_run(false)
	get_tree().paused = true
	hud.show_end_screen(false)

func _on_victory() -> void:
	GameData.end_run(true)
	get_tree().paused = true
	SoundFX.play("level_up")
	hud.show_end_screen(true)
	if lobby and lobby.story_modal and DisplayServer.get_name() != "headless":
		lobby.story_modal.show_epilogue()

func _return_to_lobby() -> void:
	get_tree().paused = false
	_clear_entities()
	hud.hide_end_screen()
	hud.visible = false
	lobby.visible = true
	lobby._refresh()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_toggle_pause()
