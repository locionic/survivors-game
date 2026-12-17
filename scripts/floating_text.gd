extends Node2D

## Floating damage & pickup text spawner (throttled for AoE blasts to prevent WebGL font stalls).

const BOLD_FONT: Font = preload("res://assets/fonts/BeVietnamPro-Bold.ttf")
const MAX_ACTIVE_LABELS: int = 18
const MAX_NUMERIC_PER_FRAME: int = 5

var _last_frame_id: int = -1
var _numeric_this_frame: int = 0

func spawn(world_pos: Vector2, text_val: String, color: Color = Color.WHITE, font_size: int = 15) -> void:
	var tree: SceneTree = get_tree()
	if not tree or not tree.current_scene:
		return
	var cur_frame: int = Engine.get_process_frames()
	if cur_frame != _last_frame_id:
		_last_frame_id = cur_frame
		_numeric_this_frame = 0
	var is_numeric: bool = text_val.length() <= 5 and text_val.is_valid_int() or (text_val.ends_with("!") and text_val.left(text_val.length() - 1).is_valid_int())
	if is_numeric:
		if _numeric_this_frame >= MAX_NUMERIC_PER_FRAME:
			return
		_numeric_this_frame += 1
	var existing: Array = tree.get_nodes_in_group("floating_texts")
	if existing.size() >= MAX_ACTIVE_LABELS:
		if is_numeric:
			return
		var oldest: Node = existing[0] as Node
		if is_instance_valid(oldest):
			oldest.remove_from_group("floating_texts")
			oldest.queue_free()

	var lbl := Label.new()
	lbl.add_to_group("floating_texts")
	lbl.text = text_val
	lbl.z_index = 900
	var pos := world_pos + Vector2(randf_range(-12, 12), -10)
	var cam := get_viewport().get_camera_2d()
	if is_instance_valid(cam):
		var c := cam.global_position
		pos.x = clampf(pos.x, c.x - 420.0, c.x + 360.0)
		pos.y = clampf(pos.y, c.y - 220.0, c.y + 220.0)
	lbl.global_position = pos
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 1)
	lbl.scale = Vector2(1.2, 1.2)
	if BOLD_FONT:
		lbl.add_theme_font_override("font", BOLD_FONT)
	tree.current_scene.add_child(lbl)

	var tw := lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "position:y", lbl.position.y - 32.0, 0.55).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.55).set_delay(0.15)
	tw.chain().tween_callback(lbl.queue_free)
