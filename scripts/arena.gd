extends Node2D

## Main Quarantine Street Arena: Wave director, destructible crates/barrels, camera shake, UI wiring.

const PLAYER_SCENE: PackedScene = preload("res://scenes/player.tscn")
const ZOMBIE_SCENE: PackedScene = preload("res://scenes/zombie.tscn")
const CRATE_SCENE: PackedScene = preload("res://scenes/destructible_crate.tscn")
const HOUSE_SCENE: PackedScene = preload("res://scenes/house_building.tscn")

var world_layer: Node2D
var props_layer: Node2D
var player: CharacterBody2D
var cam: Camera2D

var lobby: TitleLobby
var hud: GameHUD
var wave_shop: WaveShop
var level_modal: LevelUpModal

var wave_time_left: float = 25.0
var spawn_timer: float = 0.0
var airdrop_timer: float = 12.0
var surge_triggered: bool = false
var shake_strength: float = 0.0
var boss_spawned_for_wave: int = 0
var _combo_count: int = 0
var _combo_timer: float = 0.0
var _last_kills: int = 0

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
		if GameData.is_run_active and not wave_shop.visible and not level_modal.visible:
			wave_shop.open_shop()
	)
	hud.pause_pressed.connect(_toggle_pause)
	hud.bim_pressed.connect(func():
		if is_instance_valid(player):
			player.throw_bim()
	)
	hud.retry_pressed.connect(_start_run)
	hud.return_lobby_pressed.connect(_return_to_lobby)
	add_child(hud)

	wave_shop = WaveShop.new()
	wave_shop.wave_continue.connect(_start_next_wave)
	add_child(wave_shop)

	level_modal = LevelUpModal.new()
	level_modal.upgrade_chosen.connect(func():
		if is_instance_valid(player):
			player.refresh_stats()
			if GameData.run_bonuses["max_hp_bonus"] > 0:
				player.heal(25.0)
	)
	add_child(level_modal)

func _build_street_background() -> void:
	# Gritty dusk survival atmosphere (bright enough for crisp sprite readability)
	var mod := CanvasModulate.new()
	mod.color = Color(0.75, 0.78, 0.84)
	add_child(mod)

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

	# 5 Enterable Houses / Shelters with solid walls, doorways, and roof fade!
	var house_defs := [
		{"pos": Vector2(-340, -260), "size": Vector2(280, 220), "label": "SAFEHOUSE", "roof": Color("#2B2523")},
		{"pos": Vector2(380, -240), "size": Vector2(260, 200), "label": "CLINIC", "roof": Color("#242B30")},
		{"pos": Vector2(-360, 310), "size": Vector2(270, 210), "label": "DINER", "roof": Color("#302522")},
		{"pos": Vector2(390, 320), "size": Vector2(290, 220), "label": "HARDWARE", "roof": Color("#25282C")},
		{"pos": Vector2(0, -560), "size": Vector2(310, 220), "label": "POLICE POST", "roof": Color("#1E2430")}
	]
	for hd in house_defs:
		var h: HouseBuilding = HOUSE_SCENE.instantiate() as HouseBuilding
		h.position = hd["pos"]
		h.house_size = hd["size"]
		h.house_label = hd["label"]
		h.roof_color = hd["roof"]
		world_layer.add_child(h)

		# Guarantee indoor loot crate inside each house
		var indoor_crate: DestructibleCrate = CRATE_SCENE.instantiate() as DestructibleCrate
		indoor_crate.is_barrel = false
		indoor_crate.position = hd["pos"] + Vector2(35, -20)
		world_layer.add_child(indoor_crate)

	# Rain streaks for gritty survival tension
	var rain := CPUParticles2D.new()
	rain.amount = 90
	rain.lifetime = 0.7
	rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	rain.emission_rect_extents = Vector2(760, 460)
	rain.direction = Vector2(-0.25, 1.0)
	rain.spread = 4.0
	rain.initial_velocity_min = 420.0
	rain.initial_velocity_max = 520.0
	rain.gravity = Vector2.ZERO
	rain.scale_amount_min = 1.5
	rain.scale_amount_max = 2.5
	rain.color = Color(0.65, 0.75, 0.88, 0.22)
	rain.z_index = 20
	cam.add_child(rain)

	# Atmospheric street props (abandoned cars & supply vending machines)
	var car_tex: Texture2D = load("res://assets/textures/abandoned_car.png") if ResourceLoader.exists("res://assets/textures/abandoned_car.png") else null
	var vend_tex: Texture2D = load("res://assets/textures/supply_vending.png") if ResourceLoader.exists("res://assets/textures/supply_vending.png") else null
	for i in range(18):
		var sp := Sprite2D.new()
		var angle := randf() * TAU
		var dist := randf_range(260.0, 1300.0)
		sp.position = Vector2.from_angle(angle) * dist
		if i % 3 == 0 and vend_tex:
			sp.texture = vend_tex
			sp.scale = Vector2(1.4, 1.4)
		elif car_tex:
			sp.texture = car_tex
			sp.scale = Vector2(1.6, 1.6)
			sp.rotation = randf_range(-0.3, 0.3)
		sp.modulate = Color(0.85, 0.85, 0.9, 0.85)
		sp.z_index = -5
		props_layer.add_child(sp)

func _clear_entities() -> void:
	for grp in ["zombies", "bullets", "pickups", "crates"]:
		for n in get_tree().get_nodes_in_group(grp):
			n.queue_free()
	if is_instance_valid(player):
		player.queue_free()
		player = null

func _start_run() -> void:
	get_tree().paused = false
	_clear_entities()
	GameData.start_new_run()

	player = PLAYER_SCENE.instantiate()
	player.position = Vector2.ZERO
	player.add_to_group("player")
	world_layer.add_child(player)
	player.apply_operator()

	player.hp_changed.connect(hud.update_hp)
	player.xp_changed.connect(hud.update_xp)
	player.leveled_up.connect(func(lv): level_modal.open_modal(lv))
	player.died.connect(_on_player_died)

	hud.visible = true
	hud.hide_end_screen()
	hud.update_hp(player.hp, player.max_hp)
	hud.update_xp(player.xp, player.xp_req, player.level)
	hud.update_kills(0)
	hud.update_gold(GameData.run_gold)
	hud.update_guns(GameData.equipped_weapons)

	boss_spawned_for_wave = 0
	_begin_wave(1)

func _begin_wave(wave_num: int) -> void:
	GameData.current_wave = wave_num
	wave_time_left = 22.0 + float(wave_num) * 2.2
	spawn_timer = 0.20
	airdrop_timer = 11.0
	surge_triggered = false
	_last_kills = GameData.run_kills
	hud.update_wave(wave_num, wave_time_left)
	_spawn_crates_and_barrels(10 + wave_num)
	# Immediate ambush pack so action starts in <1 second!
	for _i in range(5 + wave_num):
		_spawn_zombie("", randf_range(300.0, 440.0))

func _start_next_wave() -> void:
	if GameData.current_wave >= GameData.MAX_WAVES:
		_on_victory()
		return
	if is_instance_valid(player):
		player.refresh_stats()
		player.heal(player.max_hp * 0.25)
	_begin_wave(GameData.current_wave + 1)

func _spawn_crates_and_barrels(count: int) -> void:
	var existing := get_tree().get_nodes_in_group("crates").size()
	var to_spawn := maxi(0, count - existing)
	var origin := player.global_position if is_instance_valid(player) else Vector2.ZERO
	for i in range(to_spawn):
		var c: DestructibleCrate = CRATE_SCENE.instantiate()
		c.is_barrel = (i % 3 == 0)
		var angle := randf() * TAU
		var dist := randf_range(160.0, 620.0)
		c.global_position = origin + Vector2.from_angle(angle) * dist
		world_layer.add_child(c)

func _process(delta: float) -> void:
	if not GameData.is_run_active or get_tree().paused:
		return
	if not is_instance_valid(player):
		return

	# Sync virtual joystick
	player.virtual_joy = hud.joy_vector

	# Camera follow + shake
	shake_strength = maxf(0.0, shake_strength - 28.0 * delta)
	var shake_off := Vector2(randf_range(-shake_strength, shake_strength), randf_range(-shake_strength, shake_strength))
	cam.global_position = cam.global_position.lerp(player.global_position, clampf(10.0 * delta, 0.0, 1.0)) + shake_off

	# Wave timer & Combo tracker
	GameData.run_time += delta
	wave_time_left -= delta
	hud.update_wave(GameData.current_wave, wave_time_left)
	hud.update_kills(GameData.run_kills)

	if GameData.run_kills > _last_kills:
		_combo_count += (GameData.run_kills - _last_kills)
		_last_kills = GameData.run_kills
		_combo_timer = 3.2
	elif _combo_timer > 0.0:
		_combo_timer -= delta
		if _combo_timer <= 0.0:
			_combo_count = 0
	hud.update_combo(_combo_count)

	if wave_time_left <= 0.0:
		# Clear remaining zombies cleanly when wave timer ends, then open Brotato-style Armory Shop!
		for z in get_tree().get_nodes_in_group("zombies"):
			z.queue_free()
		if GameData.current_wave >= GameData.MAX_WAVES:
			_on_victory()
		else:
			SoundFX.play("level_up")
			wave_shop.open_shop()
		return

	# Zombie wave spawning (fast, exciting cadence)
	spawn_timer -= delta
	if spawn_timer <= 0.0:
		var interval := maxf(0.18, 0.58 - float(GameData.current_wave) * 0.04)
		spawn_timer = interval
		var batch := 2 + int(GameData.current_wave / 2)
		for _b in range(batch):
			_spawn_zombie()

	# Mid-wave Horde Surge!
	if not surge_triggered and wave_time_left < 12.0:
		surge_triggered = true
		FloatingText.spawn(player.global_position + Vector2(0, -56), GameData.t("HORDE SURGE!", "BẦY ZOMBIE TRÀN TỚI!"), UITheme.AMBER, 20)
		for _s in range(6 + GameData.current_wave):
			_spawn_zombie("runner" if randf() < 0.6 else "", randf_range(360.0, 480.0))

	# Periodic Supply Airdrop Flare Event!
	airdrop_timer -= delta
	if airdrop_timer <= 0.0:
		airdrop_timer = 13.0
		_spawn_supply_airdrop()

	# Boss spawn on Waves 5 & 10
	if (GameData.current_wave == 5 or GameData.current_wave == 10) and boss_spawned_for_wave < GameData.current_wave and wave_time_left < 18.0:
		boss_spawned_for_wave = GameData.current_wave
		_spawn_zombie("boss")
		FloatingText.spawn(player.global_position + Vector2(0, -60), GameData.t("BOSS INBOUND!", "TRÙM XUẤT HIỆN!"), UITheme.CRIMSON, 22)
		add_screen_shake(8.0)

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
		c.global_position = drop_pos
		world_layer.add_child(c)
		add_screen_shake(4.0)
	)

func _spawn_zombie(forced_kind: String = "", forced_dist: float = -1.0) -> void:
	if get_tree().get_nodes_in_group("zombies").size() >= 130:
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

func add_screen_shake(amount: float) -> void:
	shake_strength = maxf(shake_strength, amount)

func _toggle_pause() -> void:
	if not GameData.is_run_active or wave_shop.visible or level_modal.visible:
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
		if event.keycode == KEY_B and GameData.is_run_active and not wave_shop.visible and not level_modal.visible:
			wave_shop.open_shop()
		elif event.keycode == KEY_ESCAPE:
			_toggle_pause()
