class_name CarAlarm
extends StaticBody2D

## Abandoned vehicle with triggerable 10s car alarm: flashing headlights, acoustic rings, noise spike, and zombie lure.

var alarm_active: bool = false
var alarm_triggered_once: bool = false
var alarm_timer: float = 0.0
var lure_radius: float = 420.0
var _pulse_t: float = 0.0
var _beep_t: float = 0.0
var _noise_pulse_t: float = 0.0
var _headlights: Array[Polygon2D] = []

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
	if alarm_active or alarm_triggered_once:
		return
	alarm_triggered_once = true
	alarm_active = true
	alarm_timer = 10.0
	_pulse_t = 0.0
	_beep_t = 0.0
	_noise_pulse_t = 0.0
	add_to_group("decoys")
	GameData.car_alarms_triggered += 1
	GameData.add_noise(35.0)
	var arena := get_tree().current_scene if get_tree() else null
	if is_instance_valid(arena) and arena.has_method("emit_noise"):
		arena.emit_noise(global_position, 920.0, 4)
	SoundFX.play("boss_alarm", 0.05, -8.0)
	FloatingText.spawn(global_position + Vector2(0, -32), GameData.t("CAR ALARM!", "CÒI XE BÁO ĐỘNG!"), UITheme.CRIMSON, 15)
	queue_redraw()

func _process(delta: float) -> void:
	if not alarm_active:
		return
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
		_beep_t = 0.55
		SoundFX.play("click", 0.04, -4.0)
	var flash_on := int(floorf(_pulse_t * 6.0)) % 2 == 0
	for i in range(_headlights.size()):
		var hl := _headlights[i]
		if is_instance_valid(hl):
			hl.visible = flash_on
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
