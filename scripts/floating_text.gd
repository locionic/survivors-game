extends Node2D

## Pooled floating damage & pickup text spawner (zero per-hit Label/Tween allocation on WebGL).

const BOLD_FONT: Font = preload("res://assets/fonts/BeVietnamPro-Bold.ttf")
const MAX_ACTIVE_LABELS: int = 16
const MAX_NUMERIC_PER_FRAME: int = 3
const LIFE_SEC: float = 0.62

var _last_frame_id: int = -1
var _numeric_this_frame: int = 0
var _pool: Array[Dictionary] = []
var _active_count: int = 0

func _ready() -> void:
	z_index = 900
	set_process(false)

func _ensure_pool() -> void:
	if not _pool.is_empty():
		return
	for i in range(MAX_ACTIVE_LABELS):
		var lbl := Label.new()
		lbl.visible = false
		lbl.z_index = 900
		lbl.light_mask = 0
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_color_override("font_outline_color", Color.BLACK)
		lbl.add_theme_constant_override("outline_size", 1)
		if BOLD_FONT:
			lbl.add_theme_font_override("font", BOLD_FONT)
		add_child(lbl)
		_pool.append({
			"label": lbl,
			"active": false,
			"age": 0.0,
			"start_pos": Vector2.ZERO,
			"numeric": false
		})

func spawn(world_pos: Vector2, text_val: String, color: Color = Color.WHITE, font_size: int = 15) -> void:
	var tree: SceneTree = get_tree()
	if not tree or not tree.current_scene:
		return
	_ensure_pool()
	var cur_frame: int = Engine.get_process_frames()
	if cur_frame != _last_frame_id:
		_last_frame_id = cur_frame
		_numeric_this_frame = 0
	var is_numeric: bool = (text_val.length() <= 5 and text_val.is_valid_int()) or (text_val.ends_with("!") and text_val.left(text_val.length() - 1).is_valid_int())
	if is_numeric:
		if _numeric_this_frame >= MAX_NUMERIC_PER_FRAME:
			return
		_numeric_this_frame += 1

	var slot_idx: int = -1
	var oldest_idx: int = -1
	var oldest_age: float = -1.0
	for i in range(_pool.size()):
		var entry: Dictionary = _pool[i]
		if not bool(entry["active"]):
			slot_idx = i
			break
		if float(entry["age"]) > oldest_age:
			oldest_age = float(entry["age"])
			oldest_idx = i
	if slot_idx == -1:
		if is_numeric:
			return
		slot_idx = oldest_idx

	var entry: Dictionary = _pool[slot_idx]
	var lbl: Label = entry["label"] as Label
	if not bool(entry["active"]):
		_active_count += 1
		lbl.add_to_group("floating_texts")
	var pos := world_pos + Vector2(randf_range(-12.0, 12.0), -10.0)
	var cam := get_viewport().get_camera_2d()
	if is_instance_valid(cam):
		var c := cam.global_position
		pos.x = clampf(pos.x, c.x - 420.0, c.x + 360.0)
		pos.y = clampf(pos.y, c.y - 220.0, c.y + 220.0)
	lbl.text = text_val
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.global_position = pos
	lbl.scale = Vector2(1.18, 1.18)
	lbl.modulate = Color.WHITE
	lbl.visible = true
	entry["active"] = true
	entry["age"] = 0.0
	entry["start_pos"] = pos
	entry["numeric"] = is_numeric
	set_process(true)

func _process(delta: float) -> void:
	if _active_count <= 0:
		set_process(false)
		return
	for entry in _pool:
		if not bool(entry["active"]):
			continue
		var age: float = float(entry["age"]) + delta
		var lbl: Label = entry["label"] as Label
		if age >= LIFE_SEC:
			entry["active"] = false
			lbl.visible = false
			if lbl.is_in_group("floating_texts"):
				lbl.remove_from_group("floating_texts")
			_active_count = maxi(0, _active_count - 1)
			continue
		entry["age"] = age
		var t_pop: float = clampf(age / 0.12, 0.0, 1.0)
		var sc: float = lerpf(1.18, 1.0, t_pop)
		lbl.scale = Vector2(sc, sc)
		var t_rise: float = 1.0 - pow(1.0 - clampf(age / LIFE_SEC, 0.0, 1.0), 2.0)
		var sp: Vector2 = entry["start_pos"] as Vector2
		lbl.global_position = Vector2(sp.x, sp.y - 30.0 * t_rise)
		lbl.modulate.a = clampf(1.0 - maxf(0.0, (age - 0.16) / (LIFE_SEC - 0.16)), 0.0, 1.0)
	if _active_count <= 0:
		set_process(false)
