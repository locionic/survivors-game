class_name CarAlarm
extends StaticBody2D

## Abandoned vehicle with lootable trunk gamble and triggerable 10s car alarm:
## flashing headlights, acoustic rings, noise spike, and zombie lure.

var vehicle_kind: String = "sedan" # "sedan", "police", "ambulance"
var alarm_active: bool = false
var alarm_triggered_once: bool = false
var alarm_timer: float = 0.0
var lure_radius: float = 420.0
var hp: float = 120.0
var max_hp: float = 120.0
var is_burning: bool = false
var is_destroyed: bool = false
var _burn_fuse: float = 2.2
var _burn_fx_t: float = 0.0
var _arc_cd: float = 1.2
var _pulse_t: float = 0.0
var _beep_t: float = 0.0
var _noise_pulse_t: float = 0.0
var _headlights: Array[Polygon2D] = []

func setup_vehicle(kind: String) -> void:
	vehicle_kind = kind if kind in ["sedan", "police", "ambulance"] else "sedan"

func get_trunk_theme() -> String:
	match vehicle_kind:
		"police":
			return "police_car"
		"ambulance":
			return "ambulance"
		_:
			return "car"

func get_trunk_name() -> String:
	match vehicle_kind:
		"police":
			return "CRUISER TRUNK"
		"ambulance":
			return "AMBULANCE BAY"
		_:
			return "CAR TRUNK"

func get_alarm_risk(is_stealthing: bool) -> float:
	if alarm_triggered_once or alarm_active or GameData.has_perk("hotwire_rig"):
		return 0.0
	var base := 0.35
	match vehicle_kind:
		"police":
			base = 0.55
		"ambulance":
			base = 0.45
	return base * (0.40 if is_stealthing else 1.0)

func on_trunk_pried(is_stealthing: bool, forced_roll: float = -1.0) -> bool:
	var risk := get_alarm_risk(is_stealthing)
	if risk <= 0.0:
		return false
	var roll := forced_roll if forced_roll >= 0.0 else randf()
	if roll < risk:
		trigger_alarm()
		return true
	return false

func _ready() -> void:
	add_to_group("cars")
	add_to_group("car_alarms")
	collision_layer = 2
	collision_mask = 0
	for side_y in [-8.0, 8.0]:
		var hl := Polygon2D.new()
		hl.position = Vector2(28.0, side_y)
		hl.polygon = PackedVector2Array([Vector2(0, -3), Vector2(24, -10), Vector2(24, 10), Vector2(0, 3)])
		hl.color = Color(0.94, 0.27, 0.27, 0.55)
		hl.visible = false
		hl.z_index = 4
		add_child(hl)
		_headlights.append(hl)

func trigger_alarm() -> void:
	if alarm_active or alarm_triggered_once or is_destroyed:
		return
	alarm_triggered_once = true
	alarm_active = true
	alarm_timer = 10.0
	_pulse_t = 0.0
	_beep_t = 0.0
	_noise_pulse_t = 0.0
	_arc_cd = 1.2
	add_to_group("decoys")
	GameData.car_alarms_triggered += 1
	GameData.add_noise(35.0)
	var arena := get_tree().current_scene if get_tree() else null
	if is_instance_valid(arena) and arena.has_method("emit_noise"):
		arena.emit_noise(global_position, 920.0, 4)
	SoundFX.play("car_alarm", 0.04, -5.0)
	FloatingText.spawn(global_position + Vector2(0, -32), GameData.t("CAR ALARM!", "CÒI XE BÁO ĐỘNG!"), UITheme.CRIMSON, 15)
	queue_redraw()

func take_damage(amount: float, _from_pos: Vector2 = Vector2.ZERO) -> void:
	if is_destroyed or amount <= 0.0:
		return
	hp = maxf(0.0, hp - amount)
	if not alarm_active and not alarm_triggered_once:
		trigger_alarm()
	if hp <= 0.0 and amount >= 100.0:
		_explode_vehicle()
		return
	for child in get_children():
		if child is Sprite2D:
			var sp := child as Sprite2D
			sp.modulate = Color(1.7, 1.3, 1.0)
			var tw := create_tween()
			tw.tween_property(sp, "modulate", Color(0.24, 0.22, 0.22) if is_destroyed else Color.WHITE, 0.09)
	if (hp <= max_hp * 0.40 or hp <= 0.0) and not is_burning:
		is_burning = true
		_burn_fuse = 2.2
		FloatingText.spawn(global_position + Vector2(0, -44), GameData.t("GAS TANK LEAKING!", "RÒ RỈ BÌNH XĂNG!"), UITheme.AMBER, 15)

func _fire_tesla_arcs() -> void:
	var targets: Array[Zombie] = []
	for z in get_tree().get_nodes_in_group("zombies"):
		if not is_instance_valid(z) or z.get("is_dead"):
			continue
		if (z as Node2D).global_position.distance_to(global_position) <= 155.0:
			targets.append(z as Zombie)
	targets.sort_custom(func(a: Zombie, b: Zombie) -> bool:
		return a.global_position.distance_squared_to(global_position) < b.global_position.distance_squared_to(global_position)
	)
	var parent_scene: Node = get_tree().current_scene if get_tree() else null
	var cond_var: Variant = GameData.get("active_night_condition")
	var arc_dmg: float = 26.0 * (1.20 if (cond_var != null and str(cond_var) == "emp_storm") else 1.0)
	for i in range(mini(3, targets.size())):
		var zb: Zombie = targets[i]
		if zb.has_method("take_damage"):
			zb.take_damage(arc_dmg, global_position, false, 60.0)
		if not zb.is_dead and zb.has_method("apply_shove"):
			zb.apply_shove(global_position, 0.8)
		if is_instance_valid(parent_scene):
			var arc := Line2D.new()
			arc.width = 2.8
			arc.default_color = Color("#38BDF8")
			arc.z_index = 8
			var mid := (global_position + zb.global_position) * 0.5 + Vector2(randf_range(-16.0, 16.0), randf_range(-16.0, 16.0))
			arc.points = PackedVector2Array([global_position, mid, zb.global_position])
			parent_scene.add_child(arc)
			var tw := arc.create_tween()
			tw.tween_property(arc, "modulate:a", 0.0, 0.15)
			tw.tween_callback(arc.queue_free)
	if not targets.is_empty():
		SoundFX.play("hit", 0.08, -7.0, 1.6)

func _explode_vehicle() -> void:
	if is_destroyed:
		return
	is_destroyed = true
	is_burning = false
	alarm_active = false
	alarm_timer = 0.0
	remove_from_group("decoys")
	for hl in _headlights:
		if is_instance_valid(hl):
			hl.visible = false
	for child in get_children():
		if child is Sprite2D:
			(child as Sprite2D).modulate = Color(0.24, 0.22, 0.22)
	for c in get_tree().get_nodes_in_group("searchable_containers"):
		if is_instance_valid(c) and c.get("linked_vehicle") == self:
			c.set("_searched", true)
			if is_instance_valid(c.get("_prompt")):
				c.get("_prompt").visible = false
			if c.has_method("_apply_searched_visual"):
				c._apply_searched_visual()
	SoundFX.play("explosion", 0.10, -1.0)
	var arena := get_tree().current_scene if get_tree() else null
	if is_instance_valid(arena):
		if arena.has_method("emit_noise"):
			arena.emit_noise(global_position, 960.0, 4)
		if arena.has_method("add_screen_shake"):
			arena.add_screen_shake(9.0)
		if arena.has_method("trigger_hitstop"):
			arena.trigger_hitstop(0.045)
		if GameData.has_perk("chain_barrel") and arena.has_method("spawn_napalm_pools"):
			arena.spawn_napalm_pools(global_position, 3, 4.5)
	var has_rig: bool = GameData.has_perk("hotwire_rig")
	var blast_r: float = 235.0 if has_rig else 190.0
	var blast_dmg: float = 225.0 if has_rig else 180.0
	for z in get_tree().get_nodes_in_group("zombies"):
		if not is_instance_valid(z) or bool(z.get("is_dead")):
			continue
		if (z as Node2D).global_position.distance_to(global_position) <= blast_r:
			if z.has_method("take_damage"):
				z.take_damage(blast_dmg, global_position, true, 220.0, 1, true)
			if not bool(z.get("is_dead")) and z.has_method("apply_knockdown"):
				z.apply_knockdown(global_position, 2.5)
	for cr in get_tree().get_nodes_in_group("crates"):
		if is_instance_valid(cr) and cr.global_position.distance_to(global_position) <= 180.0 and cr.has_method("take_damage"):
			cr.take_damage(120.0)
	for other_car in get_tree().get_nodes_in_group("cars"):
		if other_car != self and is_instance_valid(other_car) and not bool(other_car.get("is_destroyed")):
			if (other_car as Node2D).global_position.distance_to(global_position) <= 180.0 and other_car.has_method("take_damage"):
				other_car.take_damage(140.0, global_position)
	if has_rig:
		GameData.add_craft_material("gun_parts", 1)
		GameData.add_craft_material("gunpowder", 1)
		FloatingText.spawn(global_position + Vector2(0.0, -36.0), GameData.t("RIGGED BLAST! +2 MATS", "KÍP NỔ! +2 NL"), UITheme.AMBER, 14)
	if GameData.has_method("record_vehicle_detonated"):
		GameData.call("record_vehicle_detonated")
	elif GameData.has_method("report_bounty_event"):
		GameData.call("report_bounty_event", "car_explode", 1)
	var scene: Node = get_tree().current_scene if get_tree() else null
	if is_instance_valid(scene):
		var scorch := Polygon2D.new()
		scorch.add_to_group("napalm_pools")
		var spts := PackedVector2Array()
		for i in range(16):
			spts.append(Vector2.from_angle((TAU / 16.0) * float(i)) * randf_range(58.0, 74.0))
		scorch.polygon = spts
		scorch.color = Color(0.08, 0.07, 0.06, 0.58)
		scorch.global_position = global_position
		scorch.z_index = -5
		scene.add_child(scorch)
		var ring := Polygon2D.new()
		var rpts := PackedVector2Array()
		for i in range(20):
			rpts.append(Vector2.from_angle((TAU / 20.0) * float(i)) * blast_r)
		ring.polygon = rpts
		ring.color = Color(0.98, 0.45, 0.14, 0.55)
		ring.global_position = global_position
		ring.scale = Vector2(0.18, 0.18)
		ring.z_index = 6
		scene.add_child(ring)
		var rtw := ring.create_tween()
		rtw.tween_property(ring, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		rtw.parallel().tween_property(ring, "modulate:a", 0.0, 0.25)
		rtw.tween_callback(ring.queue_free)
		var fx := CPUParticles2D.new()
		fx.emitting = true
		fx.one_shot = true
		fx.explosiveness = 1.0
		fx.amount = 28
		fx.lifetime = 0.5
		fx.spread = 180.0
		fx.initial_velocity_min = 80.0
		fx.initial_velocity_max = 210.0
		fx.scale_amount_min = 4.0
		fx.scale_amount_max = 10.0
		fx.color = Color("#FB923C")
		fx.global_position = global_position
		scene.add_child(fx)
		get_tree().create_timer(0.6).timeout.connect(fx.queue_free)
	FloatingText.spawn(global_position + Vector2(0, -48), GameData.t("VEHICLE DETONATED!", "XE PHÁT NỔ!"), UITheme.CRIMSON, 16)
	queue_redraw()

func _process(delta: float) -> void:
	if is_destroyed:
		return
	if is_burning:
		_burn_fuse -= delta
		_burn_fx_t -= delta
		if _burn_fx_t <= 0.0:
			_burn_fx_t = 0.14
			var scene := get_tree().current_scene if get_tree() else null
			if is_instance_valid(scene):
				var ember := ColorRect.new()
				ember.size = Vector2(5.0, 5.0)
				ember.color = Color("#FB923C") if randf() > 0.35 else Color("#374151")
				ember.global_position = global_position + Vector2(randf_range(-18.0, 18.0), randf_range(-10.0, 6.0))
				ember.z_index = 5
				scene.add_child(ember)
				var etw := ember.create_tween()
				etw.tween_property(ember, "global_position:y", ember.global_position.y - randf_range(16.0, 28.0), 0.35)
				etw.parallel().tween_property(ember, "modulate:a", 0.0, 0.35)
				etw.tween_callback(ember.queue_free)
		if _burn_fuse <= 0.0:
			_explode_vehicle()
			return
	if not alarm_active:
		return
	if GameData.has_perk("arc_alarm"):
		_arc_cd -= delta
		if _arc_cd <= 0.0:
			_arc_cd = 1.2
			_fire_tesla_arcs()
	alarm_timer -= delta
	_pulse_t += delta
	_beep_t -= delta
	_noise_pulse_t -= delta
	if _noise_pulse_t <= 0.0:
		_noise_pulse_t = 1.25
		var arena := get_tree().current_scene if get_tree() else null
		if is_instance_valid(arena) and arena.has_method("emit_noise"):
			arena.emit_noise(global_position, 900.0, 4)
	if _beep_t <= 0.0:
		_beep_t = 1.65
		SoundFX.play("car_alarm", 0.03, -8.5)
	var flash_on := int(floorf(_pulse_t * 6.0)) % 2 == 0
	for i in range(_headlights.size()):
		var hl := _headlights[i]
		if is_instance_valid(hl):
			hl.visible = flash_on
			if vehicle_kind == "police":
				hl.color = Color(0.22, 0.51, 0.96, 0.62) if (int(floorf(_pulse_t * 4.0)) + i) % 2 == 0 else Color(0.94, 0.27, 0.27, 0.62)
			elif vehicle_kind == "ambulance":
				hl.color = Color(0.94, 0.27, 0.27, 0.62) if (int(floorf(_pulse_t * 4.0)) + i) % 2 == 0 else Color(0.96, 0.97, 1.0, 0.60)
			else:
				hl.color = Color(0.94, 0.27, 0.27, 0.55) if (int(floorf(_pulse_t * 3.0)) + i) % 2 == 0 else Color(0.96, 0.62, 0.04, 0.55)
	queue_redraw()
	if alarm_timer <= 0.0:
		alarm_active = false
		remove_from_group("decoys")
		for hl in _headlights:
			if is_instance_valid(hl):
				hl.visible = false
		queue_redraw()

func _draw() -> void:
	if not alarm_active:
		return
	var phase := fmod(_pulse_t * 1.8, 1.0)
	var r1 := 36.0 + phase * 145.0
	var r2 := 36.0 + fmod(phase + 0.5, 1.0) * 145.0
	draw_arc(Vector2.ZERO, r1, 0.0, TAU, 36, Color(0.94, 0.27, 0.27, (1.0 - phase) * 0.72), 2.5)
	draw_arc(Vector2.ZERO, r2, 0.0, TAU, 36, Color(0.96, 0.62, 0.04, (1.0 - fmod(phase + 0.5, 1.0)) * 0.65), 2.0)
